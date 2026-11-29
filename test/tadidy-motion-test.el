;;; tadidy-motion-test.el --- Tests for the motion engine of tadidy  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of tadidy-motion.el with simulated steps of 1/60 second,
;; and of the automatic control in the game buffer.  Run with "make test"
;; after test/tadidy-test.el.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy-motion)
(require 'tadidy-test)

(defconst tadidy-motion-test--world
  '(:surfaces ((-1.0e7 1.0e7 0) (100 300 -160) (500 650 -210))
    :ladders ((100 -160 0)))
  "A ground, a platform with a ladder at its left end, and a cloud.")

(defconst tadidy-motion-test--platform '(100 300 -160))

(defun tadidy-motion-test--run (state input seconds &optional check)
  "Return the state after SECONDS of steps of 1/60 second from STATE.
INPUT is a plist, or a function of the time and the state that
returns a plist.  CHECK, when non-nil, gets the time and the state
after each step."
  (let ((dt (/ 1.0 60)) (time 0.0))
    (while (< time seconds)
      (setq state (tadidy-motion-step state (if (functionp input) (funcall input time state) input)
                                      dt tadidy-motion-test--world)
            time (+ time dt))
      (when check
        (funcall check time state)))
    state))

(defun tadidy-motion-test--on (x surface)
  "Return a state at rest at X on SURFACE."
  (tadidy-motion-state-make :x (float x) :y (float (nth 2 surface)) :surface surface))

(defun tadidy-motion-test--standing-p (s)
  "Return non-nil when S on a surface has its feet on that surface."
  (or (not (eq (tadidy-motion-state-mode s) 'ground))
      (let ((sf (tadidy-motion-state-surface s)))
        (and (= (tadidy-motion-state-y s) (nth 2 sf))
             (<= (- (nth 0 sf) tadidy-motion-foot) (tadidy-motion-state-x s)
                 (+ (nth 1 sf) tadidy-motion-foot))))))

(ert-deftest tadidy-motion-test-walk-off-and-fall ()
  ;; Walk to the end of the platform: the player falls at once, and is
  ;; never on a surface with the feet out of it.
  (let* ((air-x nil)
         (s (tadidy-motion-test--run
             (tadidy-motion-test--on 250 tadidy-motion-test--platform) '(:move 1) 1.5
             (lambda (_ s)
               (should (tadidy-motion-test--standing-p s))
               (when (and (not air-x) (eq (tadidy-motion-state-mode s) 'air))
                 (setq air-x (tadidy-motion-state-x s)))))))
    (should (<= 300 air-x (+ 300 tadidy-motion-foot 6)))
    (should (eq 'ground (tadidy-motion-state-mode s)))
    (should (equal tadidy-motion-ground (tadidy-motion-state-surface s)))
    (should (= 0 (tadidy-motion-state-y s)))
    (should (> (tadidy-motion-state-x s) 400))))

(ert-deftest tadidy-motion-test-jump-lands-from-above ()
  ;; A run and a jump from the left of the platform: the player goes
  ;; through its side and lands on it when it falls.
  (let ((landed-vy nil)
        (prev nil))
    (let ((s (tadidy-motion-test--run
              (tadidy-motion-test--on 40 tadidy-motion-ground)
              (lambda (time _) (list :move (if (< time 0.45) 1 0) :jump (< time 0.2)))
              2.0
              (lambda (_ s)
                (when (and prev (eq 'air (tadidy-motion-state-mode prev))
                           (eq 'ground (tadidy-motion-state-mode s)))
                  (setq landed-vy (tadidy-motion-state-vy prev)))
                (setq prev s)))))
      (should (equal tadidy-motion-test--platform (tadidy-motion-state-surface s)))
      (should (= -160 (tadidy-motion-state-y s)))
      (should (> landed-vy 0)))))

(ert-deftest tadidy-motion-test-jump-through-from-below ()
  (let* ((top 0)
         (s (tadidy-motion-test--run
             (tadidy-motion-test--on 200 tadidy-motion-ground)
             (lambda (time _) (list :jump (< time 0.02)))
             2.0
             (lambda (_ s) (setq top (min top (tadidy-motion-state-y s)))))))
    (should (< top -160))
    (should (<= (- top) (+ tadidy-motion-jump-height 1)))
    (should (equal tadidy-motion-test--platform (tadidy-motion-state-surface s)))
    (should (= 200 (tadidy-motion-state-x s)))))

(ert-deftest tadidy-motion-test-ladder ()
  (let* ((laddered nil)
         (up (tadidy-motion-test--run
              (tadidy-motion-test--on 105 tadidy-motion-ground) '(:up t) 1.5
              (lambda (_ s) (when (eq 'ladder (tadidy-motion-state-mode s))
                              (setq laddered t)
                              (should (= 0 (tadidy-motion-state-vx s)))
                              (should (= 109 (tadidy-motion-state-x s))))))))
    (should laddered)
    (should (eq 'ground (tadidy-motion-state-mode up)))
    (should (equal tadidy-motion-test--platform (tadidy-motion-state-surface up)))
    (should (= -160 (tadidy-motion-state-y up)))
    ;; No gravity on the ladder: without a key, the player stays.
    (let ((mid (tadidy-motion-test--run (tadidy-motion-test--on 105 tadidy-motion-ground)
                                        '(:up t) 0.3)))
      (should (eq 'ladder (tadidy-motion-state-mode mid)))
      (should (= (tadidy-motion-state-y mid)
                 (tadidy-motion-state-y (tadidy-motion-test--run mid nil 0.5))))
      ;; A side key makes the player leave the ladder and fall.
      (let ((off (tadidy-motion-test--run mid '(:move 1) 1.0)))
        (should (equal tadidy-motion-ground (tadidy-motion-state-surface off)))))
    ;; Down from the top of the ladder to the ground.
    (let ((down (tadidy-motion-test--run up '(:down t) 1.5)))
      (should (eq 'ground (tadidy-motion-state-mode down)))
      (should (equal tadidy-motion-ground (tadidy-motion-state-surface down)))
      (should (= 109 (tadidy-motion-state-x down))))))

(ert-deftest tadidy-motion-test-down-through ()
  ;; Down on a platform or a cloud: the player goes through it.
  (dolist (start (list (tadidy-motion-test--on 220 tadidy-motion-test--platform)
                       (tadidy-motion-test--on 580 '(500 650 -210))))
    (let ((s (tadidy-motion-test--run start (lambda (time _) (list :down (< time 0.02))) 1.0)))
      (should (equal tadidy-motion-ground (tadidy-motion-state-surface s)))
      (should (= (tadidy-motion-state-x start) (tadidy-motion-state-x s)))))
  ;; Down on the ground does nothing.
  (let ((s (tadidy-motion-test--run (tadidy-motion-test--on 400 tadidy-motion-ground)
                                    '(:down t) 0.3)))
    (should (tadidy-motion-rest-p s))
    (should (= 0 (tadidy-motion-state-y s)))))

(defun tadidy-motion-test--jump-after-edge (wait)
  "Walk off the platform, jump WAIT seconds later; return the lowest vy after."
  (let ((left nil) (min-vy 0))
    (tadidy-motion-test--run
     (tadidy-motion-test--on 290 tadidy-motion-test--platform)
     (lambda (time s)
       (when (and (not left) (eq 'air (tadidy-motion-state-mode s)))
         (setq left time))
       (list :move 1 :jump (and left (<= (+ left wait) time (+ left wait 0.017)))))
     0.6
     (lambda (_ s) (when left (setq min-vy (min min-vy (tadidy-motion-state-vy s))))))
    min-vy))

(ert-deftest tadidy-motion-test-coyote-time ()
  ;; Just after the end of the platform, a jump still works.
  (should (< (tadidy-motion-test--jump-after-edge 0.03) -500))
  ;; Later than the coyote time, no jump.
  (should (= 0 (tadidy-motion-test--jump-after-edge (+ tadidy-motion-coyote-time 0.05)))))

(defun tadidy-motion-test--fall-and-jump (before)
  "Fall from 100 units, press jump BEFORE seconds before the landing.
Return the state 0.25 seconds after the landing time."
  (let* ((fall (sqrt (/ (* 2 100) tadidy-motion-gravity)))
         (press (- fall before)))
    (tadidy-motion-test--run
     (tadidy-motion-state-make :x 400.0 :y -100.0 :mode 'air :surface nil)
     (lambda (time _) (list :jump (<= press time (+ press 0.016))))
     (+ fall 0.25))))

(ert-deftest tadidy-motion-test-jump-buffer ()
  ;; A jump key a little before the landing makes the player jump at the landing.
  (should (eq 'air (tadidy-motion-state-mode (tadidy-motion-test--fall-and-jump 0.06))))
  ;; A jump key too early does nothing.
  (should (tadidy-motion-rest-p (tadidy-motion-test--fall-and-jump 0.2))))

(ert-deftest tadidy-motion-test-reach-fixture ()
  ;; Each surface of the fixture day is reachable by a jump from the
  ;; ground or from a lower surface.
  (let* ((world (tadidy--world-of (tadidy-layout (tadidy-test--entries))))
         (surfaces (cdr (plist-get world :surfaces)))
         (rise (/ (expt tadidy-motion-jump-speed 2) (* 2 tadidy-motion-gravity))))
    (should (= 3 (length surfaces)))
    (dolist (target surfaces)
      (let* ((chain (tadidy-motion--chain target world))
             (from (car (last chain 2)))
             (x (/ (+ (max (nth 0 from) (nth 0 target)) (min (nth 1 from) (nth 1 target))) 2.0))
             (tadidy-motion-test--world world)
             (s (tadidy-motion-test--run (tadidy-motion-test--on x from)
                                         (lambda (time _) (list :jump (< time 0.02))) 2.0)))
        (should chain)
        (should (> rise (- (nth 2 from) (nth 2 target))))
        (should (equal target (tadidy-motion-state-surface s)))))))

(ert-deftest tadidy-motion-test-images ()
  (let ((s (tadidy-motion-test--on 0 tadidy-motion-ground)))
    (should (eq 'player (tadidy-motion-image s)))
    (setf (tadidy-motion-state-vx s) 300.0)
    (should (equal '(player-walk1 player-walk2 player-walk1)
                   (mapcar (lambda (d) (setf (tadidy-motion-state-stride s) d)
                             (tadidy-motion-image s))
                           '(5.0 40.0 80.0))))
    (setf (tadidy-motion-state-mode s) 'air)
    (should (eq 'player-walk1 (tadidy-motion-image s)))))

;;;; Keyboard

(defun tadidy-motion-test--keys (events seconds)
  "Run the key EVENTS of `right' for SECONDS; return (DISTANCE . SPEEDS).
EVENTS is a list of times.  SPEEDS is a list of (TIME . VX)."
  (let ((keys nil) (speeds nil))
    (let ((s (tadidy-motion-test--run
              (tadidy-motion-test--on 0 tadidy-motion-ground)
              (lambda (time _)
                (while (and events (<= (car events) time))
                  (let* ((now (pop events))
                         (old (alist-get 'right keys))
                         (repeat (and old (tadidy-motion-held-p 'right keys now 0.45 0.12))))
                    (setf (alist-get 'right keys) (cons (if repeat (car old) now) now))))
                (list :move (tadidy-motion-keys-move keys time 0.45 0.12)))
              seconds
              (lambda (time s) (push (cons time (tadidy-motion-state-vx s)) speeds)))))
      (cons (tadidy-motion-state-x s) (nreverse speeds)))))

(ert-deftest tadidy-motion-test-short-press ()
  ;; One event: a small step, then a stop.
  (pcase-let ((`(,distance . ,speeds) (tadidy-motion-test--keys '(0.0) 2.0)))
    (should (< 20 distance 75))
    (should (= 0 (cdar (last speeds))))))

(ert-deftest tadidy-motion-test-long-press ()
  ;; A first event, then repeats every 0.04 s after the delay: the
  ;; speed never drops before the last repeat, and gets the run speed.
  (pcase-let ((`(,distance . ,speeds)
               (tadidy-motion-test--keys (cons 0.0 (number-sequence 0.45 1.5 0.04)) 2.5)))
    (let ((prev 0))
      (dolist (ts speeds)
        (when (< (car ts) 1.5)
          (should (>= (cdr ts) prev))
          (setq prev (cdr ts)))))
    (should (= tadidy-motion-run-speed (cdr (seq-find (lambda (ts) (>= (car ts) 1.2)) speeds))))
    (should (> distance 350))
    (should (= 0 (cdar (last speeds))))))

;;;; Automatic control

(ert-deftest tadidy-motion-test-auto-reaches-all ()
  ;; The control gets to each entry of the fixture day in less than
  ;; the maximum time, without a jump to the goal: the ground, the
  ;; platform, a cloud and the ground again.
  (tadidy-test--with-game
    (let ((ends nil)
          (done (symbol-function 'tadidy--goal-done)))
      (cl-letf (((symbol-function 'tadidy--goal-done)
                 (lambda (teleport)
                   (push (list (plist-get tadidy--goal :time) teleport) ends)
                   (funcall done teleport))))
        (dolist (title '("Appeler Rado" "MEETING with Zoé" "Lire RFC" "Envoyer devis client"
                         "MEETING with Zoé" "Rapport" "Sport"))
          (let ((id (tadidy-test--node-of title)))
            (setq ends nil)
            (tadidy--go id)
            (should (= 1 (length ends)))
            (should-not (nth 1 (car ends)))
            (should (< (car (car ends)) tadidy--auto-time))
            (should (tadidy-test--player-on id))
            (should (equal (list id) (rary-selected-nodes)))
            (should (tadidy-motion-rest-p tadidy--body))))))))

(ert-deftest tadidy-motion-test-auto-teleport ()
  ;; A goal without a path: after the maximum time, the player goes to
  ;; the goal at once and the echo area tells it.
  (tadidy-test--with-game
    (let* ((rado (tadidy-test--node-of "Appeler Rado"))
           (high '(2000 2100 -600)))
      (should-not (tadidy-motion--chain high tadidy--world))
      (setq tadidy--goal (list :id rado :x 2050.0 :side -1 :time 0.0 :limit 1.0 :surface high))
      (tadidy--motion-start)
      (should-not tadidy--goal)
      (should (= 2050 (tadidy-motion-state-x tadidy--body)))
      (should (equal high (tadidy-motion-state-surface tadidy--body)))
      (should (string-search "pas trouvé de chemin"
                             (with-current-buffer (messages-buffer) (buffer-string)))))))

(provide 'tadidy-motion-test)
;;; tadidy-motion-test.el ends here
