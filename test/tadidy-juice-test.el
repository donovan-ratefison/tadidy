;;; tadidy-juice-test.el --- Tests of the frames, the night and the rewards  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the animated frames of the items, the light of the
;; night, the growth under the pointer, the hop of the current item,
;; the accomplished day and the ring of the progress.  Run with "make
;; test", after test/tadidy-test.el and test/tadidy-life-test.el: the
;; tests use their macros.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)
(require 'tadidy-month)

(defun tadidy-juice-test--names (files)
  "Return the file names of FILES without their directory."
  (mapcar #'file-name-nondirectory files))

(defun tadidy-juice-test--scene (entries &optional now dark)
  "Return the scene of ENTRIES on the fixture day, with NOW and DARK."
  (tadidy-scene (tadidy-layout entries) tadidy-test--date dark now))

(defun tadidy-juice-test--node (title nodes)
  "Return the item node with TITLE in NODES."
  (seq-find (lambda (n) (equal title (plist-get (plist-get (plist-get n :data) :entry) :title))) nodes))

;;;; Frames

(ert-deftest tadidy-juice-test-frames ()
  (clrhash tadidy--frames-cache)
  ;; The frames in the order of their number, from the default assets.
  (should (equal '("habit-water-done@0.svg" "habit-water-done@1.svg" "habit-water-done@2.svg"
                   "habit-water-done@3.svg" "habit-water-done@4.svg" "habit-water-done@5.svg")
                 (tadidy-juice-test--names (tadidy-asset-frames 'habit-water-done))))
  (should (cl-every #'file-readable-p (tadidy-asset-frames 'habit-water-done)))
  ;; Dark: the dark frames when they exist, else the normal frames.
  (should (equal '("clinic-dark@0.svg" "clinic-dark@1.svg" "clinic-dark@2.svg" "clinic-dark@3.svg")
                 (tadidy-juice-test--names (tadidy-asset-frames 'clinic t))))
  (should (equal "monster@0.svg" (car (tadidy-juice-test--names (tadidy-asset-frames 'monster t)))))
  ;; No frames: an asset without a set, and an image of the user.
  (should-not (tadidy-asset-frames 'task))
  (should-not (tadidy-asset-frames 'mailbox-open))
  (should-not (tadidy-asset-frames (tadidy-asset-file 'person)))
  ;; The cache gives the same list.
  (should (eq (tadidy-asset-frames 'phone) (tadidy-asset-frames 'phone)))
  ;; A still file of the user hides the frames of the package.
  (let ((dir (make-temp-file "tadidy-juice-" t)))
    (unwind-protect
        (progn
          (write-region "<svg/>" nil (expand-file-name "phone.svg" dir))
          (let ((tadidy-asset-directories (list dir)))
            (should-not (tadidy-asset-frames 'phone))
            (should (tadidy-asset-frames 'clinic))))
      (delete-directory dir t)))
  ;; The rate of the set, and a phase that stays for the same ID.
  (let ((keys (tadidy--frame-keys 'habit-water-done nil "d0:e1")))
    (should (= 10 (plist-get keys :fps)))
    (should (= 6 (length (plist-get keys :frames))))
    (should (equal keys (tadidy--frame-keys 'habit-water-done nil "d0:e1")))
    (should (<= 0 (plist-get keys :phase) 2.5)))
  (should (= 12 (plist-get (tadidy--frame-keys 'phone-ring nil "a") :fps)))
  (should (= 8 (plist-get (tadidy--frame-keys 'monster nil "a") :fps)))
  (should (/= (plist-get (tadidy--frame-keys 'smoke nil "d0:e1-smoke") :phase)
              (plist-get (tadidy--frame-keys 'smoke nil "d0:e2-smoke") :phase))))

(ert-deftest tadidy-juice-test-scene-frames ()
  (let* ((image (expand-file-name "fixture-image.png" temporary-file-directory))
         (nodes (plist-get (tadidy-juice-test--scene
                            (list '(:title "Rapport" :todo "DONE" :done t :kind scheduled :start 600)
                                  '(:title "Lire" :todo "TODO" :kind scheduled :start 660)
                                  '(:title "Dentiste" :kind timestamp :start 720)
                                  (list :title "Photo" :todo "TODO" :kind 'scheduled :start 780 :image image)))
                           :nodes)))
    ;; A victory moves: 4 frames at 8 images per second.
    (let ((n (tadidy-juice-test--node "Rapport" nodes)))
      (should (= 4 (length (plist-get n :frames))))
      (should (= 8 (plist-get n :fps)))
      (should (equal (plist-get n :image) (tadidy-asset-file 'task-done))))
    ;; A task has no frames; an image of the user stays still.
    (should-not (plist-get (tadidy-juice-test--node "Lire" nodes) :frames))
    (should-not (plist-member (tadidy-juice-test--node "Photo" nodes) :frames))
    ;; The clinic has smoke above its roof.  The sky has 3 clouds that breathe.
    (let ((clinic (tadidy-juice-test--node "Dentiste" nodes))
          (smoke (seq-find (lambda (n) (string-suffix-p "-smoke" (plist-get n :id))) nodes)))
      (should smoke)
      (should (< (plist-get smoke :y) (plist-get clinic :y)))
      (should (= 6 (length (plist-get smoke :frames))))
      ;; The smoke belongs to its entry: a press on it drags the clinic.
      (should (equal (list :of (plist-get clinic :id)) (plist-get smoke :data))))
    (let ((clouds (seq-filter (lambda (n) (string-match-p "cloud[0-9]\\'" (plist-get n :id))) nodes)))
      (should (= 3 (length clouds)))
      (dolist (n clouds)
        (should (< (plist-get n :y) -400))
        (should (= 4 (length (plist-get n :frames))))
        (should (= 4 (plist-get n :fps)))))))

(ert-deftest tadidy-juice-test-reaction-frames ()
  (tadidy-test--with-game
    (let* ((rado (tadidy-test--node-of "Appeler Rado"))
           (still (rary-node-frames (rary-node rado))))
      (should (string-match-p "/phone\\(-dark\\)?@0\\.svg\\'" (car still)))
      ;; The phone rings with its own frames, fast.
      (tadidy--react rado)
      (should (string-match-p "/phone-ring\\(-dark\\)?@0\\.svg\\'" (car (rary-node-frames (rary-node rado)))))
      (should (= 12 (rary-node-fps (rary-node rado))))
      ;; Then it goes back to its frames.
      (tadidy--react nil)
      (should (equal still (rary-node-frames (rary-node rado))))
      (should (= 4 (rary-node-fps (rary-node rado))))
      ;; A reaction without frames removes them for its time.
      (let ((zoe (tadidy-test--node-of "MEETING with Zoé")))
        (tadidy--react zoe)
        (should (string-suffix-p "person-wave.svg" (rary-node-image (rary-node zoe))))
        (should-not (rary-node-frames (rary-node zoe)))
        (tadidy--react nil)
        (should (rary-node-frames (rary-node zoe)))))))

;;;; Night

(ert-deftest tadidy-juice-test-night ()
  (should (tadidy--night-p 1170))
  (should (tadidy--night-p 300))
  (should-not (tadidy--night-p 390))
  (should-not (tadidy--night-p 1169))
  (let* ((entries (list '(:title "Dîner" :tags ("restaurant") :kind timestamp :start 1230)
                        '(:title "Déjeuner" :tags ("restaurant") :kind timestamp :start 750)))
         (scene (tadidy-juice-test--scene entries))
         (night (tadidy--color :night))
         (veils (seq-filter (lambda (d) (and (eq 'front (car d)) (eq 'rect (nth 1 d))
                                             (eq 'linear (car (nth 3 d))) (equal night (nth 5 (nth 3 d)))))
                            (plist-get scene :decor)))
         (dinner (tadidy-juice-test--node "Dîner" (plist-get scene :nodes)))
         (lunch (tadidy-juice-test--node "Déjeuner" (plist-get scene :nodes))))
    ;; A veil after 19:30 and a veil before 6:30, in the front layer.
    (should (= 2 (length veils)))
    (let ((dusk (seq-find (lambda (d) (= (nth 2 (nth 2 d)) (tadidy--day-width))) veils)))
      (should dusk)
      (should (= (tadidy-time-x tadidy--dusk) (/ (+ (nth 1 (nth 3 dusk)) (nth 3 (nth 3 dusk))) 2))))
    ;; Stars in the sky of the night.
    (should (= 12 (seq-count (lambda (d) (and (eq 'front (car d)) (eq 'ellipse (nth 1 d))
                                              (< (nth 2 (nth 2 d)) 3)))
                             (plist-get scene :decor))))
    ;; The dinner is in the night: the dark images, also in the light theme.
    (should (plist-get (plist-get dinner :data) :night))
    (should (string-suffix-p "assets/restaurant-dark.svg" (plist-get dinner :image)))
    (should (string-match-p "/restaurant-dark@0\\.svg\\'" (car (plist-get dinner :frames))))
    (should-not (plist-get (plist-get lunch :data) :night))
    (should (string-suffix-p "assets/restaurant.svg" (plist-get lunch :image))))
  ;; The sun at day, the moon at night.
  (let ((disc (lambda (now) (seq-filter (lambda (d) (and (eq 'front (car d)) (eq 'ellipse (nth 1 d))
                                                         (memql (nth 2 (nth 2 d)) '(16 17))))
                                        (plist-get (tadidy-juice-test--scene nil (cons tadidy-test--date now))
                                                   :decor)))))
    (should (equal '(17) (mapcar (lambda (d) (nth 2 (nth 2 d))) (funcall disc 600))))
    (should (equal '(16) (mapcar (lambda (d) (nth 2 (nth 2 d))) (funcall disc 1290))))))

;;;; Pointer and current item

(ert-deftest tadidy-juice-test-hover ()
  (tadidy-test--with-game
    (let* ((id (tadidy-test--node-of "Lire RFC"))
           (n (gethash id tadidy--nodes))
           (bottom (lambda () (let ((node (rary-node id))) (+ (rary-node-y node) (rary-node-h node)))))
           (center (lambda () (let ((node (rary-node id))) (+ (rary-node-x node) (/ (rary-node-w node) 2.0))))))
      ;; The item grows on its feet, and its glow shows below it.
      (tadidy--hover (list 'node id 'body) 0 0)
      (should (equal id tadidy--hovered))
      (should (< (abs (- (rary-node-w (rary-node id)) (* tadidy--hover-scale (plist-get n :w)))) 1e-6))
      (should (< (abs (- (funcall bottom) (+ (plist-get n :y) (plist-get n :h)))) 1e-6))
      (should (< (abs (- (funcall center) (+ (plist-get n :x) (/ (plist-get n :w) 2.0)))) 1e-6))
      (let ((order (mapcar #'rary-node-id (rary-nodes))))
        (should (member "glow" order))
        (should (< (seq-position order "glow") (seq-position order id)))
        (should (equal "player" (car (last order)))))
      ;; The pointer goes: the item goes back to its size, the glow goes.
      (tadidy--hover nil 0 0)
      (should-not tadidy--hovered)
      (should-not (rary-node "glow"))
      (should (= (plist-get n :w) (rary-node-w (rary-node id))))
      (should (= (plist-get n :x) (rary-node-x (rary-node id))))
      ;; In 0.12 seconds, from the clock of rary.
      (tadidy-test--with-clock
        (tadidy--hover (list 'node id 'body) 0 0)
        (tadidy-life-test--run-anims 0.05)
        (let ((w (rary-node-w (rary-node id))))
          (should (< (plist-get n :w) w (* tadidy--hover-scale (plist-get n :w)))))
        (tadidy-life-test--run-anims 0.1)
        (should (< (abs (- (rary-node-w (rary-node id)) (* tadidy--hover-scale (plist-get n :w)))) 1e-6))
        (should-not (assoc 'tadidy-grow rary--anims))
        (tadidy--hover nil 0 0)
        (tadidy-life-test--run-anims 0.2)
        (should (= (plist-get n :w) (rary-node-w (rary-node id))))
        (should-not tadidy--grow)))))

(ert-deftest tadidy-juice-test-hop-and-greet ()
  (tadidy-test--with-game
    (let* ((id (tadidy-test--node-of "Rapport"))
           (n (gethash id tadidy--nodes))
           (small 0))
      (cl-letf* ((spawn (symbol-function 'tadidy--spawn))
                 ((symbol-function 'tadidy--spawn)
                  (lambda (x y kind) (when (eq kind 'small) (cl-incf small)) (funcall spawn x y kind))))
        ;; A victory near the player hops, and throws sparkles the first time.
        (tadidy--react id)
        (should (eq 'hop (plist-get tadidy--reacting :motion)))
        (should (= 1 small))
        (tadidy--react-step 0.17)
        (should (< (rary-node-y (rary-node id)) (- (plist-get n :y) 5)))
        (tadidy--react-step 0.3)
        (should (= (plist-get n :y) (rary-node-y (rary-node id))))
        (should-not (seq-some (lambda (id) (string-prefix-p "fx-" id)) (mapcar #'rary-node-id (rary-nodes))))
        (tadidy--react nil)
        (tadidy--react id)
        (should (= 1 small))
        (tadidy--react nil)
        ;; An open item without a reaction of its own hops too.
        (tadidy--react (tadidy-test--node-of "Lire RFC"))
        (should (eq 'hop (plist-get tadidy--reacting :motion)))
        (should (= 1 small))
        (tadidy--react nil)))))

;;;; Accomplished day

(ert-deftest tadidy-juice-test-accomplished-p ()
  (should-not (tadidy--accomplished-p nil))
  (should-not (tadidy--accomplished-p '((:title "a" :todo "DONE" :done t))))
  (should (tadidy--accomplished-p '((:title "a" :todo "DONE" :done t) (:title "b" :todo "DONE" :done t)
                                    (:title "Réunion" :kind timestamp))))
  (should-not (tadidy--accomplished-p '((:title "a" :todo "DONE" :done t) (:title "b" :todo "TODO")))))

(ert-deftest tadidy-juice-test-accomplished-day ()
  (tadidy-test--with-game
    (with-current-buffer (find-buffer-visiting file)
      (erase-buffer)
      (insert "* TODO Trier les factures\nSCHEDULED: <2026-10-08 Thu>\n"
              "* TODO Arroser le ficus\nSCHEDULED: <2026-10-08 Thu 09:00>\n"
              "* Réunion\n<2026-10-08 Thu 14:00>\n")
      (save-buffer))
    (tadidy-refresh)
    (let ((salvos 0) (banners 0) (gold (tadidy--color :gold)))
      (cl-letf* ((spawn (symbol-function 'tadidy--spawn))
                 ((symbol-function 'tadidy--spawn)
                  (lambda (x y kind) (when (eq kind 'firework) (cl-incf salvos)) (funcall spawn x y kind)))
                 (add (symbol-function 'rary-add-node))
                 ((symbol-function 'rary-add-node)
                  (lambda (&rest plist)
                    (when (equal "banner" (plist-get plist :id))
                      (cl-incf banners)
                      (should (string-match-p "Journée accomplie" (plist-get plist :text))))
                    (apply add plist))))
        ;; One of two: not yet.
        (tadidy--done (tadidy-test--node-of "Trier les factures"))
        (should (= 0 salvos))
        (should-not (member "★" (mapcar #'car rary--hud)))
        ;; Two of two: three salvos and the banner.  Without a screen they
        ;; end at once: no particle and no banner stay.
        (tadidy--done (tadidy-test--node-of "Arroser le ficus"))
        (should (= 3 salvos))
        (should (= 1 banners))
        (should-not (rary-node "banner"))
        (should-not (seq-some (lambda (id) (string-prefix-p "fx-" id)) (mapcar #'rary-node-id (rary-nodes))))
        (should-not (or tadidy--burst tadidy--salvos tadidy--banner)))
      ;; The gold light of the sky and the star of the HUD stay.
      (should (member "★" (mapcar #'car rary--hud)))
      (should (seq-find (lambda (d) (and (eq 'radial (car (nth 3 d))) (equal gold (nth 4 (nth 3 d)))
                                         (= (tadidy--color :gold-a (tadidy--dark-p)) (nth 5 (nth 3 d)))))
                        rary--decor))
      ;; A new read of the same day does not celebrate again.
      (let ((again 0))
        (cl-letf (((symbol-function 'tadidy--day-accomplished) (lambda (_) (cl-incf again))))
          (tadidy-refresh))
        (should (= 0 again)))
      ;; The week view: a crown and a gold frame.
      (let ((inhibit-message t))
        (tadidy-week)
        (should (rary-node "d0:crown"))
        (should-not (rary-node "d1:crown"))
        (should (= 4 (seq-count (lambda (d) (and (eq 'rect (nth 1 d)) (equal (list gold 0.95) (nth 3 d))))
                                rary--decor)))
        (tadidy-week))
      ;; The month view: a crown on the tile.
      (let ((abs (calendar-absolute-from-gregorian tadidy-test--date)))
        (unwind-protect
            (with-current-buffer (tadidy-month tadidy-test--date)
              (should (rary-node (format "d%d-crown" abs)))
              (should-not (rary-node (format "d%d-crown" (1+ abs)))))
          (when (get-buffer tadidy-month--buffer)
            (kill-buffer tadidy-month--buffer)))))))

(ert-deftest tadidy-juice-test-fireworks-in-time ()
  (tadidy-test--with-game
    (tadidy-test--with-clock
      (let ((before (copy-sequence timer-list)))
        (tadidy--day-accomplished 0)
        ;; The first salvo at once, the next ones later.
        (tadidy-life-test--run-anims (/ 1.0 60))
        (let ((n (length (tadidy-life-test--fx))))
          (should (< 0 n))
          (tadidy-life-test--run-anims 0.8)
          (should (< n (length (tadidy-life-test--fx)))))
        (should (rary-node "banner"))
        (tadidy-life-test--run-anims 2.0)
        (should (rary-node "banner"))
        ;; After 4 seconds, all is gone.
        (tadidy-life-test--run-anims 1.5)
        (should-not (rary-node "banner"))
        (should-not (tadidy-life-test--fx))
        (should-not (assoc 'tadidy-burst rary--anims))
        ;; No timer of Tadidy: the clock of rary moves all.  The toast has
        ;; its timers: its end, and the help line that comes back.
        (should (equal "Journée accomplie : toutes les entrées du jour sont faites" (tadidy-test--toast)))
        (should (cl-every (lambda (tm) (memq (timer--function tm)
                                             '(rary--tick tadidy--life-tick rary-toast--expire
                                                          tadidy--toast-check)))
                          (seq-difference timer-list before)))))))

;;;; Ring

(ert-deftest tadidy-juice-test-ring ()
  (tadidy-test--with-game
    (let ((ring (lambda () (plist-get (tadidy-life-test--button 'progress) :progress))))
      (pcase-let ((`(,done . ,total) (tadidy--progress)))
        (should (= (/ done (float total)) (funcall ring)))
        (tadidy-test--with-clock
          (plist-put (gethash 0 tadidy--days) :done (1+ done))
          (tadidy--update-toolbar)
          ;; It starts at the old value and moves to the new one in 0.4 s.
          (should (= (/ done (float total)) (funcall ring)))
          (tadidy-life-test--run-anims 0.15)
          (should (< (/ done (float total)) (funcall ring) (/ (1+ done) (float total))))
          (tadidy-life-test--run-anims 0.3)
          (should (= (/ (1+ done) (float total)) (funcall ring)))
          (should-not (assoc 'tadidy-ring rary--anims)))))))

;;;; Light and dark look

(ert-deftest tadidy-juice-test-appearance ()
  (unwind-protect
      (tadidy-test--with-game
        (let ((rado (lambda () (rary-node-image (rary-node (tadidy-test--node-of "Appeler Rado"))))))
          ;; Out of a board: the background of the frame.
          (with-temp-buffer
            (should (eq (and (tadidy--dark-p) t) (eq (frame-parameter nil 'background-mode) 'dark))))
          (rary-set-appearance 'light)
          (should-not (tadidy--dark-p))
          (should-not (string-search "-dark" (funcall rado)))
          ;; The sun and moon button of rary (the key T): the dark look.
          (rary-toggle-appearance)
          (should (rary-dark-p))
          (should (tadidy--dark-p))
          ;; The hook made the days again: the -dark files and the colors
          ;; of the night.
          (should (string-match-p "/phone\\(-ring\\)?-dark\\(@0\\)?\\.svg\\'" (funcall rado)))
          (should (= (tadidy--color :sky t) (nth 4 (car rary--backdrop))))
          (should (= (tadidy--color :hud t) (nth 5 (car rary--hud))))
          ;; The month view takes the dark look.
          (with-current-buffer (tadidy-month '(10 8 2026))
            (should (eq 'dark (rary-appearance)))
            (should (tadidy--dark-p))
            (should (= (plist-get (tadidy-month--colors t) :top) (nth 4 (car rary--backdrop))))
            ;; T in the month view: the game goes back to the light look.
            (rary-toggle-appearance)
            (should (= (plist-get (tadidy-month--colors nil) :top) (nth 4 (car rary--backdrop)))))
          (should (eq 'light (rary-appearance)))
          (should-not (tadidy--dark-p))
          (should-not (string-search "-dark" (funcall rado)))
          (should (= (tadidy--color :sky nil) (nth 4 (car rary--backdrop))))))
    (when (get-buffer tadidy-month--buffer)
      (kill-buffer tadidy-month--buffer))
    (setq tadidy--appearance nil)))

(provide 'tadidy-juice-test)
;;; tadidy-juice-test.el ends here
