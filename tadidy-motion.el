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
;; step.  The keyboard functions change the key events into an input.
;; `tadidy-motion-auto' gives the input that brings the player to a
;; goal: it moves the player as a person at the keyboard does.
;;
;; Units: world units (one hour is 120 units) and seconds.  The y axis
;; goes down, the ground is at y = 0.

;;; Code:

(require 'cl-lib)

;;;; Constants

(defconst tadidy-motion-run-speed 330.0
  "Run speed in world units per second: about 2.7 hours of the day each second.")

(defconst tadidy-motion-walk-speed 120.0
  "Speed while a key did not repeat yet, in world units per second.
A short key press thus gives a small step.  When the key repeats, the
player runs at `tadidy-motion-run-speed'.")

(defconst tadidy-motion-accel 2200.0
  "Acceleration to the run speed in world units per second squared.
The player gets the run speed in 0.15 seconds.")

(defconst tadidy-motion-brake 2600.0
  "Deceleration in world units per second squared.
From the run speed, the player stops in 0.13 seconds and 21 units.")

(defconst tadidy-motion-gravity 1900.0
  "Gravity in world units per second squared.")

(defconst tadidy-motion-jump-height 240.0
  "Height of a jump in world units.
A cloud is 210 units above the ground and a platform level is 160
units above the level below it: a jump gets to the two.")

(defconst tadidy-motion-jump-speed
  (sqrt (* 2 tadidy-motion-gravity tadidy-motion-jump-height))
  "Start speed of a jump in world units per second.")

(defconst tadidy-motion-max-fall 1100.0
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

(defconst tadidy-motion-stride 36.0
  "Length in world units of one walk image of the player.")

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
and `tadidy-motion-jump-buffer'.  STRIDE is the walked distance."
  (x 0.0) (y 0.0) (vx 0.0) (vy 0.0) (mode 'ground)
  (surface tadidy-motion-ground) ladder from (dir 1)
  (coyote 0.0) (buffer 0.0) (stride 0.0))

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
        (tadidy-motion-state-coyote s) 0.0))

(defun tadidy-motion--run (s move h)
  "Change the speed in x of state S to MOVE times the run speed, for time H."
  (let* ((vx (tadidy-motion-state-vx s))
         (target (* move tadidy-motion-run-speed))
         (faster (and (/= target 0) (>= (* target vx) 0) (> (abs target) (abs vx)))))
    (setf (tadidy-motion-state-vx s)
          (tadidy-motion--approach vx target (* h (if faster tadidy-motion-accel
                                                    tadidy-motion-brake))))))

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
            (tadidy-motion-state-coyote s) 0.0))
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
            (tadidy-motion-state-coyote s) 0.0))
     ((eq mode 'ground)
      (tadidy-motion--run s move h)
      (cond
       ((and (plist-get input :down) (not (equal surface tadidy-motion-ground)))
        ;; Go down through a one-way surface.
        (setf (tadidy-motion-state-y s) (+ y 0.5)
              (tadidy-motion-state-mode s) 'air
              (tadidy-motion-state-from s) surface
              (tadidy-motion-state-surface s) nil))
       ((> (tadidy-motion-state-buffer s) 0) (tadidy-motion--jump s))
       (t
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
      (when (and (> (tadidy-motion-state-buffer s) 0) (> (tadidy-motion-state-coyote s) 0))
        (tadidy-motion--jump s))
      (let ((vy (min tadidy-motion-max-fall
                     (+ (tadidy-motion-state-vy s) (* tadidy-motion-gravity h)))))
        (setf (tadidy-motion-state-vy s) vy
              (tadidy-motion-state-x s) (+ x (* (tadidy-motion-state-vx s) h))
              (tadidy-motion-state-y s) (+ y (* vy h)))
        (when (> vy 0)
          (tadidy-motion--land s y world)))))
    (setf (tadidy-motion-state-buffer s) (max 0.0 (- (tadidy-motion-state-buffer s) h))
          (tadidy-motion-state-coyote s) (max 0.0 (- (tadidy-motion-state-coyote s) h)))))

(defun tadidy-motion-step (state input dt world)
  "Return the state after STATE when INPUT stays for DT seconds in WORLD.
Do not change STATE.  INPUT is a plist: :move from -1 (run left) to
1 (run right), :jump non-nil for a new jump key, :up and :down non-nil
while these keys are down.  DT is at most `tadidy-motion-max-dt'.  The
step has sub-steps of `tadidy-motion-substep' at most, so the player
does not go through a surface."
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

(defun tadidy-motion-image (state)
  "Return the image symbol of the player in STATE.
At rest: `player'.  In the air: `player-walk1'.  On a surface or a
ladder: `player-walk1' and `player-walk2' in turn, one for each
`tadidy-motion-stride' units."
  (pcase (tadidy-motion-state-mode state)
    ('air 'player-walk1)
    ((and 'ground (guard (< (abs (tadidy-motion-state-vx state)) 1.0))) 'player)
    ((and 'ladder (guard (= 0 (tadidy-motion-state-vy state)))) 'player-walk1)
    (_ (if (zerop (mod (floor (tadidy-motion-state-stride state) tadidy-motion-stride) 2))
           'player-walk1
         'player-walk2))))

;;;; Keyboard

;; Emacs does not get the release of a key.  A key is down for a time
;; after each of its events: the repeat delay of the keyboard after the
;; first event, so a long press has no stop before the first repeat,
;; and HOLD after a repeat.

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
When the two keys are down, the key with the last event wins.  A key
that did not repeat yet gives the walk speed.  See
`tadidy-motion-held-p' for KEYS, DELAY and HOLD."
  (let ((best nil) (move 0))
    (dolist (key '(left right))
      (let ((times (alist-get key keys)))
        (when (and (tadidy-motion-held-p key keys now delay hold)
                   (or (not best) (> (cdr times) (cdr best))))
          (setq best times
                move (* (if (eq key 'left) -1 1)
                        (if (= (car times) (cdr times))
                            (/ tadidy-motion-walk-speed tadidy-motion-run-speed)
                          1.0))))))
    move))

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
