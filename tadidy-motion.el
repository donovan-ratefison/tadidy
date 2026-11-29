;;; tadidy-motion.el --- Platform game motion for Tadidy  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Donovan

;; SPDX-License-Identifier: GPL-3.0-or-later

;; This file is not part of GNU Emacs.

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;;; Commentary:

;; The motion engine of the player, without side effects.  The world
;; has surfaces and ladders.  The ground is a surface without ends.
;; The top of a platform and the top of a cloud are one-way surfaces:
;; the player goes through them from below and from the sides, and
;; lands on them only when it falls on them.
;;
;; `tadidy-motion-step' gives the next state from an input and a time
;; step.  The keyboard functions change the keys into an input.
;; `tadidy-motion-auto' gives the input that brings the player to a
;; goal: it moves the player as a person at the keyboard does.
;; `tadidy-motion-animate', `tadidy-motion-pose' and
;; `tadidy-motion-scale' give the image and the squash of the sprite.
;;
;; Units: world units (one hour is 120 units) and seconds.  The y axis
;; goes down, the ground is at y = 0.

;;; Code:

(require 'cl-lib)

;;;; Constants

;; The values come from a test of the film at 60 frames per second.
;; Change them here to tune the feel of the game.

(defconst tadidy-motion-run-speed 360.0
  "Run speed in world units per second: three hours of the day each second.")

(defconst tadidy-motion-accel 4500.0
  "Acceleration on a surface in world units per second squared.
The player gets the run speed in 0.08 seconds: a start has no friction.")

(defconst tadidy-motion-brake 6000.0
  "Deceleration on a surface without a key, in world units per second squared.
From the run speed, the player stops in 0.06 seconds and 11 units.")

(defconst tadidy-motion-turn 2.0
  "Factor of `tadidy-motion-accel' when the key is opposite to the speed.
A turn is thus fast.")

(defconst tadidy-motion-air-control 0.65
  "Factor of the acceleration in the air.")

(defconst tadidy-motion-air-drag 0.3
  "Drag in the air without a key, a fraction of the speed in x per second.
The player keeps most of its speed until it lands.")

(defconst tadidy-motion-gravity 2600.0
  "Gravity while the player goes up, in world units per second squared.")

(defconst tadidy-motion-fall-factor 1.6
  "Factor of `tadidy-motion-gravity' while the player goes down.
The fall is faster than the rise: the arc of a jump is quick.")

(defconst tadidy-motion-jump-height 250.0
  "Height of a full jump in world units.
A cloud is 210 units above the ground and a platform level is 160
units above the level below it: a full jump gets to the two.")

(defconst tadidy-motion-jump-speed
  (sqrt (* 2 tadidy-motion-gravity tadidy-motion-jump-height))
  "Start speed of a jump in world units per second.")

(defconst tadidy-motion-jump-cut 0.45
  "Factor of the speed up when the jump key goes up during the rise.
A short press thus gives a low jump.")

(defconst tadidy-motion-jump-min-time 0.05
  "Minimum time in seconds before the jump key can cut the rise.
The lowest jump is thus about 90 units high.")

(defconst tadidy-motion-max-fall 1200.0
  "Maximum fall speed in world units per second.")

(defconst tadidy-motion-climb-speed 200.0
  "Speed on a ladder in world units per second.")

(defconst tadidy-motion-coyote-time 0.08
  "Time in seconds after the player walks off a surface when a jump still works.")

(defconst tadidy-motion-jump-buffer 0.1
  "Time in seconds that a jump key waits for the player to land.")

(defconst tadidy-motion-max-dt 0.05
  "Maximum time step in seconds.  A longer step becomes this step.")

(defconst tadidy-motion-substep (/ 1.0 120)
  "Maximum time of one sub-step in seconds.")

(defconst tadidy-motion-foot 8.0
  "Distance in world units from the center of the feet to the edge of a surface.
The player stands on a surface while the center of its feet is less
than this distance out of the surface.")

(defconst tadidy-motion-ladder-width 18
  "Width of a ladder in world units, as the scene draws it.")

(defconst tadidy-motion-ladder-reach 14.0
  "Maximum distance in x from the player to the center of a ladder to climb it.")

(defconst tadidy-motion-ground '(-1.0e7 1.0e7 0)
  "The ground surface: (X0 X1 Y).")

(defconst tadidy-motion-margin 20.0
  "Distance in world units from the ends of a surface to a jump.
The automatic control jumps at this distance from the ends at least.")

(defconst tadidy-motion-reach (- tadidy-motion-jump-height 15)
  "Maximum height in world units between two surfaces for the automatic control.
It is less than the jump height: the feet must be above the surface
before they fall on it.")

;;;; State

(cl-defstruct (tadidy-motion-state
               (:constructor tadidy-motion-state-make)
               (:copier tadidy-motion-state-copy))
  "State of the player.
X and Y are the center of the feet.  VX and VY are the speed.  MODE
is `ground', `air' or `ladder'.  SURFACE is the surface under the
feet in mode `ground', LADDER the ladder in mode `ladder'.  FROM is
the last surface under the feet.  DIR is 1 (right) or -1 (left).
COYOTE and BUFFER are the times left of `tadidy-motion-coyote-time'
and `tadidy-motion-jump-buffer'.  STRIDE is the walked distance.
JUMP is the time since the jump while the jump key can cut the rise,
else nil.  JUMPS is the count of jumps."
  (x 0.0) (y 0.0) (vx 0.0) (vy 0.0) (mode 'ground)
  (surface tadidy-motion-ground) ladder from (dir 1)
  (coyote 0.0) (buffer 0.0) (stride 0.0) jump (jumps 0))

;;;; World

(defun tadidy-motion--on-p (x surface)
  "Return non-nil when the feet at X stand on SURFACE in x."
  (<= (- (nth 0 surface) tadidy-motion-foot) x (+ (nth 1 surface) tadidy-motion-foot)))

(defun tadidy-motion-surface-at (world x y)
  "Return the surface of WORLD at height Y under the feet at X, or nil.
WORLD is (:surfaces SURFACES :ladders LADDERS).  Each surface is (X0
X1 Y), each ladder is (X Y-TOP Y-BOTTOM)."
  (seq-find (lambda (s) (and (= (nth 2 s) y) (tadidy-motion--on-p x s)))
            (plist-get world :surfaces)))

(defun tadidy-motion-surface-below (world x y)
  "Return the y of the highest surface of WORLD at Y or below, under X.
Return 0 (the ground) when no surface is there."
  (let ((best 0))
    (dolist (s (plist-get world :surfaces))
      (when (and (<= y (nth 2 s) best) (tadidy-motion--on-p x s))
        (setq best (nth 2 s))))
    best))

(defun tadidy-motion--ladder-center (ladder)
  "Return the x of the center of LADDER."
  (+ (car ladder) (/ tadidy-motion-ladder-width 2.0)))

(defun tadidy-motion--near-ladder (world x pred)
  "Return the ladder of WORLD near X for which PRED is non-nil, or nil."
  (seq-find (lambda (l) (and (<= (abs (- x (tadidy-motion--ladder-center l)))
                                 tadidy-motion-ladder-reach)
                             (funcall pred l)))
            (plist-get world :ladders)))

(defun tadidy-motion-ladder-up (world x y)
  "Return the ladder of WORLD that the feet at X, Y can climb up, or nil."
  (tadidy-motion--near-ladder world x (lambda (l) (< (nth 1 l) y (+ (nth 2 l) 1e-6)))))

(defun tadidy-motion--ladder-down (world x y)
  "Return the ladder of WORLD that starts at the feet at X, Y, or nil."
  (tadidy-motion--near-ladder world x (lambda (l) (= (nth 1 l) y))))

;;;; Step

(defun tadidy-motion--approach (v target step)
  "Return V changed by STEP at most in the direction of TARGET."
  (if (< v target) (min target (+ v step)) (max target (- v step))))

(defun tadidy-motion--jump (s)
  "Make the player in state S jump.  Change S."
  (setf (tadidy-motion-state-vy s) (- tadidy-motion-jump-speed)
        (tadidy-motion-state-from s) (or (tadidy-motion-state-surface s)
                                         (tadidy-motion-state-from s))
        (tadidy-motion-state-mode s) 'air
        (tadidy-motion-state-surface s) nil
        (tadidy-motion-state-ladder s) nil
        (tadidy-motion-state-buffer s) 0.0
        (tadidy-motion-state-coyote s) 0.0
        (tadidy-motion-state-jump s) 0.0)
  (cl-incf (tadidy-motion-state-jumps s)))

(defun tadidy-motion--run (s move h)
  "Change the speed in x of state S to MOVE times the run speed, for time H.
On a surface: `tadidy-motion-accel' to a higher speed in the same
direction, `tadidy-motion-turn' times more to the opposite direction,
`tadidy-motion-brake' to a lower speed.  In the air: the same times
`tadidy-motion-air-control', and only `tadidy-motion-air-drag' without
a key."
  (let* ((vx (tadidy-motion-state-vx s))
         (air (eq (tadidy-motion-state-mode s) 'air))
         (target (* move tadidy-motion-run-speed))
         (rate (cond ((= move 0) (and (not air) tadidy-motion-brake))
                     ((< (* target vx) 0) (* tadidy-motion-turn tadidy-motion-accel))
                     ((> (abs target) (abs vx)) tadidy-motion-accel)
                     (t tadidy-motion-brake))))
    (setf (tadidy-motion-state-vx s)
          (if rate
              (tadidy-motion--approach vx target (* h rate (if air tadidy-motion-air-control 1)))
            (* vx (max 0.0 (- 1 (* tadidy-motion-air-drag h))))))))

(defun tadidy-motion--land (s y0 world)
  "Put the player of state S on the highest surface it crossed from Y0 down.
Change S.  Return the surface, or nil."
  (let ((y (tadidy-motion-state-y s))
        (x (tadidy-motion-state-x s))
        best)
    (dolist (sf (plist-get world :surfaces))
      (when (and (<= y0 (nth 2 sf) y) (tadidy-motion--on-p x sf)
                 (or (not best) (< (nth 2 sf) (nth 2 best))))
        (setq best sf)))
    (when best
      (setf (tadidy-motion-state-y s) (float (nth 2 best))
            (tadidy-motion-state-vy s) 0.0
            (tadidy-motion-state-mode s) 'ground
            (tadidy-motion-state-surface s) best
            (tadidy-motion-state-coyote s) 0.0
            (tadidy-motion-state-jump s) nil))
    best))

(defun tadidy-motion--ladder-step (s input h world)
  "Move the player of state S on its ladder for time H with INPUT.  Change S."
  (let ((move (or (plist-get input :move) 0))
        (ladder (tadidy-motion-state-ladder s)))
    (cond
     ((> (tadidy-motion-state-buffer s) 0) (tadidy-motion--jump s))
     ((/= move 0)
      (setf (tadidy-motion-state-mode s) 'air
            (tadidy-motion-state-ladder s) nil))
     (t
      (let* ((vy (* tadidy-motion-climb-speed
                    (- (if (plist-get input :down) 1 0) (if (plist-get input :up) 1 0))))
             (y (+ (tadidy-motion-state-y s) (* vy h)))
             (x (tadidy-motion-state-x s))
             (exit (cond ((<= y (nth 1 ladder)) (nth 1 ladder))
                         ((>= y (nth 2 ladder)) (nth 2 ladder)))))
        (cl-incf (tadidy-motion-state-stride s) (abs (* vy h)))
        (setf (tadidy-motion-state-vy s) vy
              (tadidy-motion-state-y s) (float (or exit y)))
        (when exit
          (let ((surface (tadidy-motion-surface-at world x exit)))
            (setf (tadidy-motion-state-mode s) (if surface 'ground 'air)
                  (tadidy-motion-state-surface s) surface
                  (tadidy-motion-state-ladder s) nil
                  (tadidy-motion-state-vy s) 0.0))))))))

(defun tadidy-motion--air-step (s input h world)
  "Move the player of state S in the air for time H with INPUT.  Change S."
  (let ((x (tadidy-motion-state-x s))
        (y (tadidy-motion-state-y s)))
    (when (and (> (tadidy-motion-state-buffer s) 0) (> (tadidy-motion-state-coyote s) 0))
      (tadidy-motion--jump s))
    (when-let* ((jump (tadidy-motion-state-jump s)))
      (cond ((>= (tadidy-motion-state-vy s) 0)
             (setf (tadidy-motion-state-jump s) nil))
            ((and (plist-get input :release) (>= jump tadidy-motion-jump-min-time))
             (setf (tadidy-motion-state-vy s) (* tadidy-motion-jump-cut (tadidy-motion-state-vy s))
                   (tadidy-motion-state-jump s) nil))
            (t (setf (tadidy-motion-state-jump s) (+ jump h)))))
    (let* ((vy0 (tadidy-motion-state-vy s))
           (g (if (< vy0 0) tadidy-motion-gravity
                (* tadidy-motion-fall-factor tadidy-motion-gravity)))
           (vy (min tadidy-motion-max-fall (+ vy0 (* g h)))))
      (setf (tadidy-motion-state-vy s) vy
            (tadidy-motion-state-x s) (+ x (* (tadidy-motion-state-vx s) h))
            (tadidy-motion-state-y s) (+ y (* vy h)))
      (when (> vy 0)
        (tadidy-motion--land s y world)))))

(defun tadidy-motion--substep (s input h world)
  "Move the player of state S for the time H with INPUT in WORLD.  Change S."
  (let* ((move (or (plist-get input :move) 0))
         (x (tadidy-motion-state-x s))
         (y (tadidy-motion-state-y s))
         (mode (tadidy-motion-state-mode s))
         (surface (tadidy-motion-state-surface s))
         (ladder (and (not (eq mode 'ladder))
                      (or (and (plist-get input :up) (tadidy-motion-ladder-up world x y))
                          (and (plist-get input :down) (eq mode 'ground)
                               (tadidy-motion--ladder-down world x y))))))
    (unless (= move 0)
      (setf (tadidy-motion-state-dir s) (if (> move 0) 1 -1)))
    (cond
     ((eq mode 'ladder) (tadidy-motion--ladder-step s input h world))
     (ladder
      (setf (tadidy-motion-state-mode s) 'ladder
            (tadidy-motion-state-ladder s) ladder
            (tadidy-motion-state-x s) (tadidy-motion--ladder-center ladder)
            (tadidy-motion-state-vx s) 0.0
            (tadidy-motion-state-vy s) 0.0
            (tadidy-motion-state-surface s) nil
            (tadidy-motion-state-from s) nil
            (tadidy-motion-state-coyote s) 0.0
            (tadidy-motion-state-jump s) nil))
     ((eq mode 'ground)
      (cond
       ((and (plist-get input :down) (not (equal surface tadidy-motion-ground)))
        ;; Go down through a one-way surface.
        (tadidy-motion--run s move h)
        (setf (tadidy-motion-state-y s) (+ y 0.5)
              (tadidy-motion-state-mode s) 'air
              (tadidy-motion-state-from s) surface
              (tadidy-motion-state-surface s) nil))
       ;; A jump keeps the speed in x.
       ((> (tadidy-motion-state-buffer s) 0) (tadidy-motion--jump s))
       (t
        (tadidy-motion--run s move h)
        (let ((dx (* (tadidy-motion-state-vx s) h)))
          (setf (tadidy-motion-state-x s) (+ x dx))
          (cl-incf (tadidy-motion-state-stride s) (abs dx))
          (unless (tadidy-motion--on-p (+ x dx) surface)
            ;; Out of the surface: fall at once.
            (setf (tadidy-motion-state-mode s) 'air
                  (tadidy-motion-state-from s) surface
                  (tadidy-motion-state-surface s) nil
                  (tadidy-motion-state-coyote s) tadidy-motion-coyote-time))))))
     (t
      (tadidy-motion--run s move h)
      (tadidy-motion--air-step s input h world)))
    (setf (tadidy-motion-state-buffer s) (max 0.0 (- (tadidy-motion-state-buffer s) h))
          (tadidy-motion-state-coyote s) (max 0.0 (- (tadidy-motion-state-coyote s) h)))))

(defun tadidy-motion-step (state input dt world)
  "Return the state after STATE when INPUT stays for DT seconds in WORLD.
Do not change STATE.  INPUT is a plist: :move from -1 (run left) to
1 (run right), :jump non-nil for a new jump key, :release non-nil
while the jump key is up (only an input that sees the release of the
keys gives it), :up and :down non-nil while these keys are down.  DT
is at most `tadidy-motion-max-dt'.  The step has sub-steps of
`tadidy-motion-substep' at most, so the player does not go through a
surface."
  (let* ((s (tadidy-motion-state-copy state))
         (dt (min (max (float dt) 0.0) tadidy-motion-max-dt))
         (n (max 1 (ceiling dt tadidy-motion-substep))))
    (when (plist-get input :jump)
      (setf (tadidy-motion-state-buffer s) tadidy-motion-jump-buffer))
    (dotimes (_ n)
      (tadidy-motion--substep s input (/ dt n) world))
    s))

(defun tadidy-motion-rest-p (state)
  "Return non-nil when the player of STATE does not move and waits for no jump."
  (and (not (eq (tadidy-motion-state-mode state) 'air))
       (= 0 (tadidy-motion-state-vx state))
       (= 0 (tadidy-motion-state-vy state))
       (= 0 (tadidy-motion-state-buffer state))))

;;;; Animation

;; The animation of the player is a state machine over the motion
;; state: rest, run, rise, top, fall, land and ladder.  The squash is
;; a damped spring: the sprite is higher (squash > 0) or lower
;; (squash < 0) than its normal height, and keeps its area.

(defconst tadidy-run-stride 11.7
  "Run distance in world units for each of the 8 run images.
A foot of the run images moves 23.4 units of the 80 units of the
image for each image, so 11.7 world units for a sprite 40 units wide:
the feet do not slide.")

(defconst tadidy-motion-idle-time 0.4
  "Time in seconds of each rest image.")

(defconst tadidy-motion-idle-cycle [0 1 2 1 0 1 2 1 0 1 2 3]
  "Order of the rest images: a breath, and a blink (image 3) one time in three.")

(defconst tadidy-motion-land-time 0.08
  "Time in seconds of the land image after a landing.")

(defconst tadidy-motion-moving 15.0
  "Lowest speed in x in world units per second for the run images.")

(defconst tadidy-motion-top-speed 150.0
  "Speed in y in world units per second that limits the top of a jump.
Up faster: the rise image.  Down faster: the fall image.  Between:
the top image.")

(defconst tadidy-motion-stretch 0.12
  "Squash at the start of a jump: the sprite is 12% higher.")

(defconst tadidy-motion-stretch-time 0.08
  "Time in seconds of the stretch at the start of a jump.")

(defconst tadidy-motion-squash -0.18
  "Squash at a landing: the sprite is 18% lower.")

(defconst tadidy-motion-spring 30.0
  "Frequency of the squash spring in radians per second.
The sprite gets its normal height again in about 0.15 seconds.")

(defconst tadidy-motion-damping 0.5
  "Damping ratio of the squash spring.  Less than 1: a small bounce.")

(defconst tadidy-motion-bob 0.03
  "Squash of the run at the run speed, two times for each 8 run images.")

(defconst tadidy-motion--idle-poses
  (vconcat (mapcar (lambda (i) (intern (format "player-idle-%d" i))) (number-sequence 0 3)))
  "The rest images of the player: `player-idle-0' to `player-idle-3'.")

(defconst tadidy-motion--run-poses
  (vconcat (mapcar (lambda (i) (intern (format "player-run-%d" i))) (number-sequence 0 7)))
  "The run images of the player: `player-run-0' to `player-run-7'.")

(defconst tadidy-motion-poses
  (append '(player-jump-up player-jump-apex player-fall player-land player-walk1 player-walk2)
          tadidy-motion--idle-poses tadidy-motion--run-poses nil)
  "All the image symbols of the player that `tadidy-motion-pose' returns.")

(cl-defstruct (tadidy-motion-anim
               (:constructor tadidy-motion-anim-make)
               (:copier tadidy-motion-anim-copy))
  "State of the animation of the player.
IDLE is the time at rest.  LAND is the time left of the land image.
SQUASH and RATE are the value and the speed of the squash spring,
HOLD the time left before the spring moves.  EVENTS is the list of
the events of the last step: (land . VY) at a landing with the speed
VY, (start . DIR) at the start of a run and (turn . DIR) at a turn."
  (idle 0.0) (land 0.0) (squash 0.0) (rate 0.0) (hold 0.0) events)

(defun tadidy-motion--events (before after)
  "Return the animation events from the state BEFORE to the state AFTER."
  (let ((ground (eq (tadidy-motion-state-mode after) 'ground))
        (dir (tadidy-motion-state-dir after)))
    (delq nil
          (list (and ground (eq (tadidy-motion-state-mode before) 'air)
                     (cons 'land (tadidy-motion-state-vy before)))
                (and ground (eq (tadidy-motion-state-mode before) 'ground)
                     (cond ((/= dir (tadidy-motion-state-dir before)) (cons 'turn dir))
                           ((and (< (abs (tadidy-motion-state-vx before)) tadidy-motion-moving)
                                 (>= (abs (tadidy-motion-state-vx after)) tadidy-motion-moving))
                            (cons 'start dir))))))))

(defun tadidy-motion-animate (anim before after dt)
  "Return the animation after ANIM for a step of DT seconds.
BEFORE and AFTER are the motion states at the start and at the end of
the step.  Do not change ANIM."
  (let* ((a (tadidy-motion-anim-copy anim))
         (events (tadidy-motion--events before after))
         (n (max 1 (ceiling dt tadidy-motion-substep)))
         (h (/ dt n))
         (k (* tadidy-motion-spring tadidy-motion-spring))
         (c (* 2 tadidy-motion-damping tadidy-motion-spring)))
    (dotimes (_ n)
      (if (> (tadidy-motion-anim-hold a) 0)
          (cl-decf (tadidy-motion-anim-hold a) h)
        (cl-incf (tadidy-motion-anim-rate a)
                 (* h (- (+ (* k (tadidy-motion-anim-squash a)) (* c (tadidy-motion-anim-rate a))))))
        (cl-incf (tadidy-motion-anim-squash a) (* h (tadidy-motion-anim-rate a)))))
    (when (and (<= (tadidy-motion-anim-hold a) 0)
               (< (abs (tadidy-motion-anim-squash a)) 0.002)
               (< (abs (tadidy-motion-anim-rate a)) 0.05))
      (setf (tadidy-motion-anim-squash a) 0.0
            (tadidy-motion-anim-rate a) 0.0
            (tadidy-motion-anim-hold a) 0.0))
    (setf (tadidy-motion-anim-land a) (max 0.0 (- (tadidy-motion-anim-land a) dt))
          (tadidy-motion-anim-events a) events)
    (when (> (tadidy-motion-state-jumps after) (tadidy-motion-state-jumps before))
      (setf (tadidy-motion-anim-squash a) tadidy-motion-stretch
            (tadidy-motion-anim-rate a) 0.0
            (tadidy-motion-anim-hold a) tadidy-motion-stretch-time))
    (when (assq 'land events)
      (setf (tadidy-motion-anim-squash a) tadidy-motion-squash
            (tadidy-motion-anim-rate a) 0.0
            (tadidy-motion-anim-hold a) 0.0
            (tadidy-motion-anim-land a) tadidy-motion-land-time))
    (setf (tadidy-motion-anim-idle a)
          (if (eq 'idle (tadidy-motion--kind after a))
              (+ (tadidy-motion-anim-idle anim) dt)
            0.0))
    a))

(defun tadidy-motion-anim-active-p (anim)
  "Return non-nil while ANIM changes without a motion: a squash or a landing."
  (or (> (tadidy-motion-anim-land anim) 0)
      (/= 0 (tadidy-motion-anim-squash anim))
      (> (tadidy-motion-anim-hold anim) 0)))

(defun tadidy-motion--kind (state anim)
  "Return the kind of image of the player in STATE with ANIM.
The kind is `ladder', `rise', `top', `fall', `land', `run' or `idle'."
  (let ((vy (tadidy-motion-state-vy state)))
    (pcase (tadidy-motion-state-mode state)
      ('ladder 'ladder)
      ('air (cond ((< vy (- tadidy-motion-top-speed)) 'rise)
                  ((<= vy tadidy-motion-top-speed) 'top)
                  (t 'fall)))
      (_ (cond ((> (tadidy-motion-anim-land anim) 0) 'land)
               ((>= (abs (tadidy-motion-state-vx state)) tadidy-motion-moving) 'run)
               (t 'idle))))))

(defun tadidy-motion-pose (state anim)
  "Return the image symbol of the player in STATE with ANIM.
Rest: `player-idle-0' to `player-idle-3' in the order of
`tadidy-motion-idle-cycle', each for `tadidy-motion-idle-time'.
Run: `player-run-0' to `player-run-7', one for each
`tadidy-run-stride' units.  Air: `player-jump-up',
`player-jump-apex' or `player-fall'.  Landing: `player-land'.
Ladder: `player-walk1' and `player-walk2' in turn."
  (let ((stride (tadidy-motion-state-stride state)))
    (pcase (tadidy-motion--kind state anim)
      ('ladder (if (zerop (mod (floor stride 36) 2)) 'player-walk1 'player-walk2))
      ('rise 'player-jump-up)
      ('top 'player-jump-apex)
      ('fall 'player-fall)
      ('land 'player-land)
      ('run (aref tadidy-motion--run-poses (mod (floor stride tadidy-run-stride) 8)))
      (_ (aref tadidy-motion--idle-poses
               (aref tadidy-motion-idle-cycle
                     (mod (floor (tadidy-motion-anim-idle anim) tadidy-motion-idle-time)
                          (length tadidy-motion-idle-cycle))))))))

(defun tadidy-motion-old-pose (pose)
  "Return the image symbol of the first image set for POSE.
The first set has `player' (rest), `player-walk1' and
`player-walk2'.  A pose without its image file uses it."
  (let ((name (symbol-name pose)))
    (cond ((string-match "\\`player-run-\\([0-9]\\)\\'" name)
           (if (< (string-to-number (match-string 1 name)) 4) 'player-walk1 'player-walk2))
          ((or (string-prefix-p "player-idle-" name) (eq pose 'player-land)) 'player)
          ((memq pose '(player-jump-up player-jump-apex player-fall)) 'player-walk1)
          (t pose))))

(defun tadidy-motion-scale (state anim)
  "Return the scale (SX . SY) of the sprite of the player in STATE with ANIM.
SY is the squash plus a small bob of the run on a surface.  SX keeps
the area: SX = 1 / SY."
  (let* ((run (and (eq (tadidy-motion-state-mode state) 'ground)
                   (/ (abs (tadidy-motion-state-vx state)) tadidy-motion-run-speed)))
         (sy (+ 1 (tadidy-motion-anim-squash anim)
                (if run
                    (* tadidy-motion-bob run run
                       (sin (/ (* float-pi (tadidy-motion-state-stride state))
                               (* 2 tadidy-run-stride))))
                  0))))
    (cons (/ 1 sy) sy)))

;;;; Keyboard

;; Two sources give the keys.  When rary sees the keys go down and
;; up, `tadidy-motion-keys-of' gives the keys that are down.  Else
;; Emacs gets only the key events: a key is down for a time after each
;; of its events, the repeat delay of the keyboard after the first
;; event, so a long press has no stop before the first repeat, and
;; HOLD after a repeat.  The repeat of the keyboard repeats only the
;; last key: `tadidy-motion-latch' keeps the direction of a jump.

(defun tadidy-motion-keys-of (names)
  "Return the keys of the game for the key NAMES that are down.
NAMES are the GDK names of `rary-keys-down', for example \"Right\" or
\"space\".  The keys of the game are `left', `right', `jump', `up'
and `down'.  C-b, C-f, C-p and C-n are the arrows."
  (let ((ctrl (or (member "Control_L" names) (member "Control_R" names))))
    (cl-flet ((key (name letter) (or (member name names) (and ctrl (member letter names)))))
      (delq nil (list (and (key "Left" "b") 'left)
                      (and (key "Right" "f") 'right)
                      (and (member "space" names) 'jump)
                      (and (key "Up" "p") 'up)
                      (and (key "Down" "n") 'down))))))

(defun tadidy-motion-key-end (first last delay hold)
  "Return the time when a key stops to be down.
FIRST is the time of the first event of the press, LAST the time of
its last event.  DELAY is the repeat delay of the keyboard and HOLD the
time after a repeat, in seconds.  After the first event, the key is
down for DELAY plus a margin of 0.05 seconds, for the late repeats."
  (if (= first last) (+ first delay 0.05) (+ last hold)))

(defun tadidy-motion-held-p (key keys now delay hold)
  "Return non-nil when KEY is down at time NOW.
KEYS is an alist of key symbol to (FIRST . LAST), the times of the
first and the last event of the press.  See `tadidy-motion-key-end'
for DELAY and HOLD."
  (when-let* ((times (alist-get key keys)))
    (< now (tadidy-motion-key-end (car times) (cdr times) delay hold))))

(defun tadidy-motion-keys-move (keys now delay hold)
  "Return the input :move of the keys `left' and `right' in KEYS at NOW.
When the two keys are down, the key with the last event wins.  See
`tadidy-motion-held-p' for KEYS, DELAY and HOLD."
  (let ((best nil) (move 0))
    (dolist (key '(left right))
      (let ((times (alist-get key keys)))
        (when (and (tadidy-motion-held-p key keys now delay hold)
                   (or (not best) (> (cdr times) (cdr best))))
          (setq best times
                move (if (eq key 'left) -1 1)))))
    move))

(defun tadidy-motion-latch (move latch air now delay)
  "Return (MOVE . LATCH): the input :move with the direction of a jump.
MOVE is the input :move of the keys.  LATCH is nil, or (DIR . END):
DIR the direction at the jump key, END nil in the air, else the time
when DIR stops.  AIR is non-nil while the player is in the air.  In
the air, and for DELAY plus 0.05 seconds after the landing, DIR
replaces a MOVE of 0: the keyboard repeats the jump key, not the
arrow.  A MOVE to the other direction ends LATCH."
  (cond ((or (not latch) (and (/= move 0) (/= (cl-signum move) (car latch))))
         (cons move nil))
        (air (cons (if (= move 0) (car latch) move) (list (car latch))))
        (t (let ((end (or (cdr latch) (+ now delay 0.05))))
             (if (< now end)
                 (cons (if (= move 0) (car latch) move) (cons (car latch) end))
               (cons move nil))))))

;;;; Automatic control

(defun tadidy-motion--chain (target world)
  "Return the shortest list of surfaces of WORLD from the ground up to TARGET.
Each surface is lower than the next by `tadidy-motion-reach' at most,
and the two have a common part in x for a jump.  Return nil when no
list of jumps gets to TARGET."
  (if (equal target tadidy-motion-ground)
      (list target)
    (let (best)
      (dolist (s (plist-get world :surfaces))
        (when (and (< 0 (- (nth 2 s) (nth 2 target)) (1+ tadidy-motion-reach))
                   (>= (- (min (nth 1 s) (nth 1 target)) (max (nth 0 s) (nth 0 target)))
                       (* 2 tadidy-motion-margin)))
          (let ((chain (tadidy-motion--chain s world)))
            (when (and chain (or (not best) (< (length chain) (length best))))
              (setq best chain)))))
      (and best (append best (list target))))))

(defun tadidy-motion--toward (x goal)
  "Return the input :move that brings the feet at X to GOAL and stops there."
  (let ((dx (- goal x)))
    (if (< (abs dx) 0.01)
        0
      (* (if (> dx 0) 1 -1)
         (min 1.0 (/ (min (sqrt (* 1.6 tadidy-motion-brake (abs dx))) (* 12 (abs dx)))
                     tadidy-motion-run-speed))))))

(defun tadidy-motion--clamp (x lo hi)
  "Return X clamped to LO..HI."
  (min hi (max lo x)))

(defun tadidy-motion-auto (state goal world)
  "Return the input that brings the player of STATE to GOAL in WORLD.
GOAL is a plist: :x the x of the feet at the end, :surface the
surface at the end.  The control walks, jumps up to the next surface
of `tadidy-motion--chain', and goes down: it walks off the end of a
surface, or goes down through it when the goal is below it."
  (let* ((x (tadidy-motion-state-x state))
         (gx (plist-get goal :x))
         (target (plist-get goal :surface))
         (on (and (eq (tadidy-motion-state-mode state) 'ground)
                  (tadidy-motion-state-surface state)))
         (base (or on (tadidy-motion-state-from state)))
         (next (and base (cadr (member base (tadidy-motion--chain target world))))))
    (cond
     ((and base (equal base target)) (list :move (tadidy-motion--toward x gx)))
     (next
      (let ((lo (+ (max (nth 0 base) (nth 0 next)) tadidy-motion-margin))
            (hi (- (min (nth 1 base) (nth 1 next)) tadidy-motion-margin))
            (aim (tadidy-motion--clamp gx (+ (nth 0 next) tadidy-motion-margin)
                                       (- (nth 1 next) tadidy-motion-margin))))
        (cond ((not on) (list :move (tadidy-motion--toward x aim)))
              ((<= lo x hi) (list :move (tadidy-motion--toward x aim) :jump t))
              (t (list :move (if (< x lo) 1 -1))))))
     (on (list :move (tadidy-motion--toward x gx)
               :down (tadidy-motion--on-p gx on)))
     (t (list :move (tadidy-motion--toward x gx))))))

(defun tadidy-motion-arrived-p (state goal)
  "Return non-nil when the player of STATE is at GOAL and nearly stopped.
See `tadidy-motion-auto' for GOAL."
  (and (eq (tadidy-motion-state-mode state) 'ground)
       (equal (tadidy-motion-state-surface state) (plist-get goal :surface))
       (<= (abs (- (tadidy-motion-state-x state) (plist-get goal :x))) 1.0)
       (<= (abs (tadidy-motion-state-vx state)) 30.0)))

(provide 'tadidy-motion)
;;; tadidy-motion.el ends here
