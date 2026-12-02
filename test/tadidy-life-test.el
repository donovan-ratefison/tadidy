;;; tadidy-life-test.el --- Tests of the living world of tadidy  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the assets of the habits and the reminders, the done
;; entries, the burst, the toolbar, the side views, the review of the
;; day, the reactions of proximity, the ambient life and the week
;; view.  Run with "make test", after test/tadidy-test.el: the tests
;; use its macros on the fixture.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)
(require 'tadidy-month)

(defmacro tadidy-life-test--run-anims (seconds)
  "Run all the animations of rary for SECONDS of frames of 1/60 second.
Use it in `tadidy-test--with-clock': the variable `clock' is the time."
  `(let ((end (+ clock ,seconds)))
     (while (< clock end)
       (setq clock (+ clock (/ 1.0 60)))
       (dolist (a rary--anims)
         (unless (funcall (cdr a) clock)
           (setq rary--anims (delq a rary--anims)))))))

(defun tadidy-life-test--only (buffer)
  "Show BUFFER in the only window of the frame."
  (let ((ignore-window-parameters t))
    (delete-other-windows))
  (switch-to-buffer buffer))

(defun tadidy-life-test--fx ()
  "Return the IDs of the particle nodes."
  (seq-filter (lambda (id) (string-prefix-p "fx-" id)) (mapcar #'rary-node-id (rary-nodes))))

;;;; Assets

(ert-deftest tadidy-life-test-habit-assets ()
  (pcase-dolist (`(,title ,asset)
                 '(("Sport" habit-exercise) ("Courir 5 km" habit-exercise) ("Yoga" habit-exercise)
                   ("Go to the gym" habit-exercise) ("Marche rapide" habit-exercise)
                   ("Arroser les plantes" habit-plants) ("Water the plants" habit-plants)
                   ("Jardin" habit-plants) ("Lecture" habit-reading) ("Lire 20 pages" habit-reading)
                   ("Read a book" habit-reading) ("Méditation" habit-meditation)
                   ("Méditer" habit-meditation) ("Respiration" habit-meditation)
                   ("Boire de l'eau" habit-water) ("Drink water" habit-water)
                   ("Hydratation" habit-water) ("Journal" habit-journal)
                   ("Écrire 3 gratitudes" habit-journal) ("Dormir 8 h" habit-sleep)
                   ("Se coucher tôt" habit-sleep) ("Sleep" habit-sleep) ("Ranger" routine)))
    (should (eq asset (tadidy-asset-for (list :title title :habit t :todo "TODO"))))
    (let ((done (tadidy-asset-for (list :title title :habit t :todo "TODO" :done t))))
      (should (eq done (if (eq asset 'routine) 'routine-grown (intern (format "%s-done" asset)))))))
  ;; The words of the habits are for the habits only.
  (should (eq 'task (tadidy-asset-for '(:title "Lire la RFC" :todo "TODO" :kind scheduled)))))

(ert-deftest tadidy-life-test-panel-assets ()
  ;; No TODO keyword and no time: a reminder.  A tag too.
  (should (eq 'panel (tadidy-asset-for '(:title "Anniversaire de Lova" :kind timestamp))))
  (should (eq 'panel (tadidy-asset-for '(:title "Pain" :todo "TODO" :tags ("rappel") :start 600))))
  (should (eq 'panel (tadidy-asset-for '(:title "Bread" :tags ("reminder") :kind timestamp :start 600))))
  (should (eq 'panel-done (tadidy-asset-for '(:title "Pain" :todo "DONE" :done t :tags ("note")))))
  ;; A time, or a TODO keyword: not a reminder.
  (should (eq 'person (tadidy-asset-for '(:title "Point" :kind timestamp :start 600))))
  (should (eq 'task (tadidy-asset-for '(:title "Trier" :todo "TODO" :kind scheduled))))
  ;; A word wins over the reminder.
  (should (eq 'clinic (tadidy-asset-for '(:title "Dentiste" :kind timestamp)))))

(ert-deftest tadidy-life-test-done-assets-and-sizes ()
  (pcase-dolist (`(,entry ,asset)
                 '(((:title "Point" :kind timestamp :start 600 :todo "DONE" :done t) person-done)
                   ((:title "Gros" :effort 180 :todo "DONE" :done t) monster-done)
                   ((:title "Appel" :links ("tel") :todo "DONE" :done t) phone-done)
                   ((:title "Rapport" :todo "DONE" :done t) task-done)))
    (should (eq asset (tadidy-asset-for entry))))
  ;; Each asset with a size has a file.  A size is half the viewBox.
  (dolist (a tadidy--asset-size)
    (unless (eq (car a) 'badge)
      (should (tadidy-asset-file (car a)))))
  (should (equal '(40 . 50) (tadidy--size 'habit-reading nil)))
  (should (equal '(45 . 55) (tadidy--size 'panel nil)))
  ;; A done entry is 1.25 times larger, and its image has a flag margin.
  (should (equal '(50 . 62) (tadidy--size 'habit-reading-done t)))
  (should (equal '(66 . 116) (tadidy--size 'person-done t)))
  ;; The feet of a routine stay at their place when it is done.
  (let* ((open (car (plist-get (tadidy-layout (list '(:title "Lecture" :habit t :todo "TODO"))) :items)))
         (done (car (plist-get (tadidy-layout (list '(:title "Lecture" :habit t :todo "DONE" :done t)))
                               :items)))
         (center (lambda (it) (+ (plist-get it :x) (/ (plist-get it :w) 2.0)))))
    (should (= (funcall center open) (funcall center done)))
    (should (= 0 (+ (plist-get done :y) (plist-get done :h))))
    (should (> (plist-get done :h) (plist-get open :h)))))

(ert-deftest tadidy-life-test-done-scene ()
  (let* ((scene (tadidy-test--scene))
         (nodes (plist-get scene :nodes))
         (rapport (tadidy-test--entry-node "Rapport" nodes))
         (sparkles (seq-filter (lambda (n) (and (equal (plist-get rapport :id) (plist-get (plist-get n :data) :of))
                                                (plist-get (plist-get n :data) :sparkle)))
                               nodes))
         (gold (tadidy--color :gold)))
    (should (string-suffix-p "assets/task-done.svg" (plist-get rapport :image)))
    (should (= 3 (length sparkles)))
    (dolist (n sparkles)
      (should (string-suffix-p "assets/fx-sparkle.svg" (plist-get n :image))))
    ;; The check is small.
    (should (< (plist-get (seq-find (lambda (n) (string-suffix-p "-badge-done" (plist-get n :id))) nodes) :w)
               (car (alist-get 'badge tadidy--asset-size))))
    ;; A gold glow on the ground, at the feet of the done entry.
    (should (seq-find (lambda (d) (and (eq 'ellipse (nth 1 d)) (eq 'radial (car (nth 3 d)))
                                       (equal gold (nth 4 (nth 3 d)))
                                       (= (nth 1 (nth 2 d)) (+ (plist-get rapport :y) (plist-get rapport :h)))))
                      (plist-get scene :decor)))))

(ert-deftest tadidy-life-test-past-fade ()
  (let* ((fade (lambda (title nodes) (plist-get (plist-get (tadidy-test--entry-node title nodes) :data) :fade)))
         (past (plist-get (tadidy-test--scene nil nil '((10 20 2026) . 600)) :nodes))
         (today (plist-get (tadidy-test--scene nil nil (cons tadidy-test--date 600)) :nodes)))
    ;; A past day: the open TODO entries fade, not the done ones nor the events.
    (should (= tadidy--past-opacity (funcall fade "Lire RFC" past)))
    (should-not (funcall fade "Rapport" past))
    (should-not (funcall fade "MEETING with Zoé" past))
    (should-not (funcall fade "Lire RFC" today)))
  ;; In the game, the day before today fades its open entries.
  (let ((faded nil))
    (cl-letf (((symbol-function 'rary-fade-node)
               (lambda (id _from to &optional _s)
                 (when (tadidy--id-day id) (push (cons id to) faded)))))
      (tadidy-test--with-game
        (should-not faded)
        (cl-letf (((symbol-function 'tadidy--now) (lambda () (cons '(10 9 2026) 600))))
          (tadidy-refresh))
        (should (equal tadidy--past-opacity
                       (alist-get (tadidy-test--node-of "Lire RFC") faded nil nil #'equal)))
        (should-not (assoc (tadidy-test--node-of "Rapport") faded))))))

;;;; Done: the burst, the hop and the sound

(ert-deftest tadidy-life-test-burst ()
  (tadidy-test--with-game
    (tadidy-test--with-clock
      (let ((lire (tadidy-test--node-of "Lire RFC"))
            (ys nil))
        (should (tadidy-motion-rest-p tadidy--body))
        (tadidy--done lire)
        (let ((n (length (tadidy-life-test--fx))))
          (should (<= 15 n 25))
          (should (= n (length tadidy--burst))))
        (should (seq-some (lambda (id) (string-suffix-p "fx-star.svg" (rary-node-image (rary-node id))))
                          (tadidy-life-test--fx)))
        ;; The particles go up, then fall.  The player hops.
        (let ((p (car tadidy--burst)) y0)
          (setq y0 (aref p 2))
          (tadidy-life-test--run-anims 0.2)
          (should (< (aref p 2) y0)))
        (tadidy-life-test--run-anims 0.3)
        (push (tadidy-motion-state-y tadidy--body) ys)
        ;; All the particles go away in 1.2 seconds.
        (tadidy-life-test--run-anims 0.7)
        (should-not (tadidy-life-test--fx))
        (should-not tadidy--burst)
        (should (eq 'ground (tadidy-motion-state-mode tadidy--body)))
        (should (= 0 (hash-table-count rary-fx--ghosts)))))))

(ert-deftest tadidy-life-test-hop-and-sound ()
  (tadidy-test--with-game
    (let ((dings 0) (procs nil))
      (cl-letf (((symbol-function 'ding) (lambda (&rest _) (cl-incf dings)))
                ((symbol-function 'start-process) (lambda (&rest args) (push args procs))))
        ;; Without `tadidy-sound': no sound.
        (let ((tadidy-sound nil))
          (tadidy--sound))
        (should (= 0 dings))
        (let ((tadidy-sound t))
          (cl-letf (((symbol-function 'executable-find) #'ignore))
            (tadidy--sound))
          (should (= 1 dings))
          (cl-letf (((symbol-function 'executable-find) (lambda (name) (concat "/usr/bin/" name)))
                    ((symbol-function 'file-readable-p) #'always))
            (tadidy--sound))
          (should (equal (list "tadidy-sound" nil "/usr/bin/paplay" tadidy--sound-file) (car procs))))))
    ;; The hop: a jump, back on the ground.
    (let ((jumps (tadidy-motion-state-jumps tadidy--body)))
      (tadidy--hop)
      (should (= (1+ jumps) (tadidy-motion-state-jumps tadidy--body)))
      (should (eq 'ground (tadidy-motion-state-mode tadidy--body))))))

;;;; Toolbar, side views, review

(defun tadidy-life-test--button (key)
  "Return the plist of the toolbar button KEY."
  (seq-find (lambda (b) (eq key (plist-get b :key))) (cadr (rary-toolbar))))

(ert-deftest tadidy-life-test-toolbar ()
  (tadidy-test--with-game
    (should (eq 'top-right (car (rary-toolbar))))
    (should (equal '(goto prev today next nil week month nil agenda outline capture review nil progress help)
                   (mapcar (lambda (b) (plist-get b :key)) (cadr (rary-toolbar)))))
    (dolist (b (cadr (rary-toolbar)))
      (when (plist-get b :key)
        (should (file-exists-p (plist-get b :icon)))))
    ;; The tips give the keys of the game and the keys of Org.
    (should (equal "Aller à un jour (j) · Dans Org : j dans l'agenda" (plist-get (tadidy-life-test--button 'goto) :tip)))
    (should (equal "Jour précédent (b) · Dans Org : b dans l'agenda" (plist-get (tadidy-life-test--button 'prev) :tip)))
    (should (equal "Semaine (w) · Dans Org : w dans l'agenda" (plist-get (tadidy-life-test--button 'week) :tip)))
    (should (string-prefix-p "Agenda du jour (a) · Dans Org : " (plist-get (tadidy-life-test--button 'agenda) :tip)))
    (should (equal "Rituel du jour (r)" (plist-get (tadidy-life-test--button 'review) :tip)))
    (should (equal "Aide (?)" (plist-get (tadidy-life-test--button 'help) :tip)))
    ;; A key of the user shows in the tip.
    (let ((tadidy-mode-map (copy-keymap tadidy-mode-map)))
      (keymap-set tadidy-mode-map "<f5>" #'tadidy-ritual)
      (keymap-set tadidy-mode-map "r" nil)
      (tadidy--toolbar-make)
      (tadidy--update-toolbar)
      (should (equal "Rituel du jour (<f5>)" (plist-get (tadidy-life-test--button 'review) :tip))))
    (tadidy--toolbar-make)
    (tadidy--update-toolbar)
    ;; The progress of the day: 1 of 9 entries.
    (let ((p (tadidy-life-test--button 'progress)))
      (should (equal "1/9" (plist-get p :badge)))
      (should (= (/ 1 9.0) (plist-get p :progress))))
    ;; t: the progress follows.
    (tadidy--go (tadidy-test--node-of "Lire RFC"))
    (tadidy-done)
    (should (equal "2/9" (plist-get (tadidy-life-test--button 'progress) :badge)))
    ;; A click runs the command.
    (run-hook-with-args 'rary-toolbar-functions 'next)
    (should (equal '(10 9 2026) tadidy--date))
    (should (equal "0/1" (plist-get (tadidy-life-test--button 'progress) :badge)))
    (run-hook-with-args 'rary-toolbar-functions 'prev)
    (should (equal '(10 8 2026) tadidy--date))
    ;; In the week view, the button is on, and next shows the next week.
    (run-hook-with-args 'rary-toolbar-functions 'week)
    (should (eq 'open tadidy--week))
    (should (eq 'on (plist-get (tadidy-life-test--button 'week) :state)))
    (run-hook-with-args 'rary-toolbar-functions 'next)
    (should (= 4 tadidy--week-first))
    (run-hook-with-args 'rary-toolbar-functions 'week)
    (should-not tadidy--week)
    (should-not (plist-get (tadidy-life-test--button 'week) :state))))

(defun tadidy-life-test--click (key)
  "Click the toolbar button KEY by the mouse binding of the selected window.
The press goes through the command of \=`<down-mouse-1>' of its buffer,
as a real click: `rary-hit' gives the button."
  (let ((posn (list (selected-window) nil '(5 . 5) 0)))
    (cl-letf (((symbol-function 'rary-hit) (lambda (&rest _) (list 'toolbar key)))
              ((symbol-function 'read-event) (lambda (&rest _) (list 'mouse-1 posn))))
      (with-current-buffer (window-buffer (selected-window))
        (funcall (key-binding [down-mouse-1]) (list 'down-mouse-1 posn))))))

(ert-deftest tadidy-life-test-toolbar-clicks ()
  ;; The week button, then the month button, then the week button of the month.
  (tadidy-test--with-game
    (unwind-protect
        (let ((inhibit-message t)
              (game (current-buffer)))
          (tadidy-life-test--click 'week)
          (should (eq 'open (buffer-local-value 'tadidy--week game)))
          (tadidy-life-test--click 'month)
          (should (equal tadidy-month--buffer (buffer-name (window-buffer))))
          (with-current-buffer tadidy-month--buffer
            (should (equal tadidy-test--date tadidy-month--date))
            (should (plist-get (seq-find (lambda (b) (eq 'week (plist-get b :key))) (cadr (rary-toolbar)))
                               :tip)))
          (tadidy-life-test--click 'week)
          (should (eq game (window-buffer)))
          (with-current-buffer game
            (should (eq 'open tadidy--week))
            (should (equal tadidy-test--date (tadidy--k-date tadidy--week-day))))
          ;; The week button of the week view goes back to the game.
          (tadidy-life-test--click 'week)
          (should-not (buffer-local-value 'tadidy--week game)))
      (when (get-buffer tadidy-month--buffer)
        (kill-buffer tadidy-month--buffer))))
  ;; Each button runs its command, in the game and in the week view.
  (tadidy-test--with-game
    (let* ((inhibit-message t)
           (ran nil)
           (game '((goto . tadidy-goto-date) (prev . tadidy-previous-day) (today . tadidy-today)
                   (next . tadidy-next-day) (week . tadidy-week) (month . tadidy-month-open-from-road)
                   (agenda . tadidy-agenda) (outline . tadidy-outline) (capture . tadidy-capture)
                   (review . tadidy-ritual) (progress . tadidy-review) (help . tadidy-help)))
           (week '((goto . tadidy-week-goto-date) (prev . tadidy-week-previous-week)
                   (today . tadidy-week-today) (next . tadidy-week-next-week) (week . tadidy-week)
                   (month . tadidy-month-open-from-road) (agenda . tadidy-agenda)
                   (outline . tadidy-outline) (capture . tadidy-week-ignore)
                   (review . tadidy-week-ignore) (progress . tadidy-week-ignore) (help . tadidy-help)))
           (commands (delete-dups (mapcar #'cdr (append game week)))))
      (should (equal (mapcar #'car game)
                     (delq nil (mapcar (lambda (b) (plist-get b :key)) (cadr (rary-toolbar))))))
      (dolist (state (list game week))
        (when (eq state week)
          (tadidy-week)
          (should (eq 'open tadidy--week)))
        (let ((saved (mapcar (lambda (c) (cons c (symbol-function c))) commands)))
          (unwind-protect
              (progn
                (dolist (c commands)
                  (fset c (lambda () (interactive) (push c ran))))
                (pcase-dolist (`(,key . ,command) state)
                  (setq ran nil)
                  (tadidy-life-test--click key)
                  (should (equal (list key (list command)) (list key ran)))))
            (pcase-dolist (`(,c . ,f) saved)
              (fset c f))))))))

(ert-deftest tadidy-life-test-side-views ()
  (tadidy-test--with-game
    ;; The agenda of Org, for the day of the game, beside the game.
    (let ((board (current-buffer)))
      (tadidy-agenda)
      (should (derived-mode-p 'org-agenda-mode))
      (should (= 2 (length (window-list))))
      (should (string-search "Appeler Rado" (buffer-string)))
      (should (eq board (window-buffer (next-window))))
      (tadidy-life-test--only board)
      ;; The outline: the headings of level 1 and 2, RET shows one.
      (tadidy-outline)
      (should (equal tadidy--outline-buffer (buffer-name)))
      (should (string-search "Migration DB" (buffer-string)))
      (goto-char (point-min))
      (search-forward "Migration DB")
      (push-button (1- (point)))
      (should (eq (find-buffer-visiting file) (current-buffer)))
      (should (looking-at-p "\\* TODO Migration DB"))
      (tadidy-life-test--only board)
      ;; The help: a panel on the board, in two columns, with the keys
      ;; of the game and of Org.  No side window.
      (tadidy-help)
      (should (eq board (current-buffer)))
      (should (= 1 (length (window-list))))
      (should (equal '("Se déplacer" "Agir sur l'entrée" "Voir" "Planifier" "Salles secrètes")
                     (mapcar (lambda (sec) (plist-get sec :label)) (plist-get (rary-panel) :sections))))
      ;; A group goes in the column with the fewer rows.
      (should (equal '(1 2 1 1 2)
                     (mapcar (lambda (sec) (plist-get sec :column)) (plist-get (rary-panel) :sections))))
      ;; 19 lines at most in a column (a title and its rows): no scroll at 1600 x 1000.
      (dolist (column '(1 2))
        (should (<= (apply #'+ (mapcar (lambda (sec)
                                         (if (eql column (plist-get sec :column))
                                             (1+ (length (plist-get (car (plist-get sec :items)) :rows)))
                                           0))
                                       (plist-get (rary-panel) :sections)))
                    19)))
      (should (equal '(440 440) (plist-get (rary-panel) :columns)))
      ;; One keys item for each group, the key of Org on the line of its action.
      (should (cl-every (lambda (i) (eq 'keys (plist-get i :type))) (tadidy-test--items)))
      (should (member '("t" . "marquer fait · Org : C-c C-t")
                      (apply #'append (mapcar (lambda (i) (plist-get i :rows)) (tadidy-test--items)))))
      (should (member '("clic droit" . "menu de l'entrée ou du jour")
                      (apply #'append (mapcar (lambda (i) (plist-get i :rows)) (tadidy-test--items)))))
      (rary-hide-panel))))

(ert-deftest tadidy-life-test-review ()
  (tadidy-test--with-game
    ;; Without a screen, the review goes to its end at once.
    (tadidy-review)
    (should-not tadidy--review)
    (should-not (rary-popover))
    (tadidy-test--with-clock
      (let ((x0 (car (rary-view)))
            (shown nil))
        (tadidy-review)
        (should tadidy--review)
        (dotimes (_ 30)
          (tadidy-life-test--run-anims 0.1)
          (push (rary-popover) shown))
        ;; The camera moved, and stopped on entries with their popover.
        (should (> (car (rary-view)) x0))
        (should (seq-some #'identity shown))
        ;; A key stops it.
        (let ((last-input-event ?x))
          (run-hooks 'pre-command-hook))
        (should-not tadidy--review)
        (should-not (assoc 'tadidy-review rary--anims))
        (should-not (rary-popover))
        ;; The full review takes about 6 seconds and a stop for each entry.
        (tadidy-review)
        (let ((start clock))
          (while (assoc 'tadidy-review rary--anims)
            (tadidy-life-test--run-anims 0.1))
          (should (< (+ 5.5 (* 9 tadidy--review-stop)) (- clock start)
                     (+ 7 (* 9 tadidy--review-stop)))))))))

;;;;; Reactions and ambient life

(defun tadidy-life-test--near (id)
  "Put the player on the ground beside item ID and run one motion step."
  (let ((b (tadidy-motion-state-copy tadidy--body))
        (it (tadidy--item id)))
    (setf (tadidy-motion-state-x b) (- (plist-get it :x) 25.0)
          (tadidy-motion-state-y b) (float (+ (plist-get it :y) (plist-get it :h)))
          (tadidy-motion-state-mode b) 'ground
          (tadidy-motion-state-surface b) (tadidy-motion-surface-at tadidy--world (- (plist-get it :x) 25.0)
                                                                     (+ (plist-get it :y) (plist-get it :h))))
    (setq tadidy--body b)
    (tadidy--motion-update nil 0.0)))

(ert-deftest tadidy-life-test-reactions ()
  (tadidy-test--with-game
    (let* ((rado (tadidy-test--node-of "Appeler Rado"))
           (monster (tadidy-test--node-of "Migration DB"))
           (shown nil)
           (show (symbol-function 'rary-show-popover)))
      (cl-letf (((symbol-function 'rary-show-popover)
                 (lambda (&rest args) (setq shown args) (apply show args))))
        ;; Near the phone: it rings, and a bubble gives the title and the time.
        (tadidy-life-test--near rado)
        (should (equal rado tadidy--at))
        (should (string-match-p "/phone-ring\\(-dark\\)?\\.svg" (rary-node-image (rary-node rado))))
        (should (equal rado (rary-popover)))
        (should (equal (list "Appeler Rado" "09:00" nil) (list (nth 1 shown) (nth 2 shown) (nth 4 shown))))
        (should (eq 'shake (plist-get tadidy--reacting :motion)))
        ;; The phone shakes, then stops at its place.
        (let ((n (gethash rado tadidy--nodes)) (moved nil))
          (dotimes (_ 30)
            (tadidy--react-step 0.05)
            (unless (= (plist-get n :x) (rary-node-x (rary-node rado))) (setq moved t)))
          (should moved)
          (should (= (plist-get n :x) (rary-node-x (rary-node rado)))))
        ;; Far: the normal image, no bubble.
        (let ((b (tadidy-motion-state-copy tadidy--body)))
          (setf (tadidy-motion-state-x b) 2000.0 (tadidy-motion-state-y b) 0.0
                (tadidy-motion-state-surface b) tadidy-motion-ground)
          (setq tadidy--body b))
        (tadidy--motion-update nil 0.0)
        (should-not tadidy--reacting)
        (should (string-match-p "/phone\\(-dark\\)?\\.svg" (rary-node-image (rary-node rado))))
        (should-not (rary-popover))
        ;; The monster growls and jumps.
        (tadidy--react monster)
        (should (string-suffix-p "monster-growl.svg" (rary-node-image (rary-node monster))))
        (tadidy--react-step 0.1)
        (should (< (rary-node-y (rary-node monster)) (plist-get (gethash monster tadidy--nodes) :y)))
        (tadidy--react nil)
        (should (string-suffix-p "assets/monster.svg" (rary-node-image (rary-node monster))))
        (should (= (rary-node-y (rary-node monster)) (plist-get (gethash monster tadidy--nodes) :y)))
        ;; A done entry: "Fait" and the time of the close.
        (with-current-buffer (find-buffer-visiting file)
          (goto-char (point-min))
          (re-search-forward "^\\* DONE Rapport\n")
          (insert "CLOSED: [2026-10-08 Thu 16:05]\n"))
        (tadidy--react (tadidy-test--node-of "Rapport"))
        (should (equal "Fait à 16:05" (nth 2 shown)))
        (should (string-suffix-p "task-done.svg" (rary-node-image (rary-node (tadidy-test--node-of "Rapport")))))
        ;; The mouse on an item: no bubble of the player.
        (tadidy--react nil)
        (setq shown nil)
        (cl-letf (((symbol-function 'rary-hovered) (lambda () (list 'node monster 'body))))
          (tadidy--react rado))
        (should-not shown)
        (tadidy--react nil)))))

(ert-deftest tadidy-life-test-panel-bubble ()
  (tadidy-test--with-game
    (with-current-buffer (find-buffer-visiting file)
      (goto-char (point-max))
      (insert "* Anniversaire de Lova\n<2026-10-08 Thu>\n:PROPERTIES:\n:LIEU: maison\n:END:\n"
              "Acheter un [[https://example.com][cadeau]].\n\n- une liste\n| une | table |\n"
              "Prévoir des fleurs pour le dîner du soir et les bougies du gâteau de Lova.\n"
              "Une troisième ligne.\n"))
    (tadidy-refresh)
    (let ((id (tadidy-test--node-of "Anniversaire de Lova"))
          (shown nil)
          (show (symbol-function 'rary-show-popover)))
      (should (eq 'panel (plist-get (tadidy--item id) :asset)))
      (cl-letf (((symbol-function 'rary-show-popover)
                 (lambda (&rest args) (setq shown args) (apply show args))))
        (tadidy--react id))
      (should (equal "Anniversaire de Lova" (nth 1 shown)))
      (should (equal "Acheter un cadeau. · Prévoir des fleurs pour le dîner du soir et les bougies du …"
                     (nth 2 shown))))))

(defmacro tadidy-life-test--with-life (&rest body)
  "Run BODY with the ambient life on, a visible window and the focus.
The variable `focus' is the focus state of the frame and `shown' the
window of the game, or nil when it is hidden."
  (declare (indent 0))
  `(let ((tadidy--life-enabled t)
         (focus t)
         (shown t)
         (window (symbol-function 'get-buffer-window)))
     (cl-letf (((symbol-function 'frame-focus-state) (lambda (&rest _) focus))
               ((symbol-function 'get-buffer-window)
                (lambda (&rest args) (and shown (apply window args)))))
       (unwind-protect
           (progn ,@body)
         (when (timerp tadidy--life-timer)
           (cancel-timer tadidy--life-timer))))))

(defun tadidy-life-test--timers ()
  "Return the number of timers of the ambient life."
  (seq-count (lambda (tm) (eq (timer--function tm) #'tadidy--life-tick)) timer-list))

(ert-deftest tadidy-life-test-timer ()
  (tadidy-test--with-game
    (tadidy-life-test--with-life
      ;; A key wakes the life: one timer, even after two keys.
      (tadidy--life-input)
      (should (timerp tadidy--life-timer))
      (tadidy--life-input)
      (should (= 1 (tadidy-life-test--timers)))
      ;; A frame plans the next one.
      (tadidy--life-tick (current-buffer))
      (should (= 1 (tadidy-life-test--timers)))
      ;; Without the focus: the timer stops, nothing runs.
      (setq focus nil)
      (tadidy--life-tick (current-buffer))
      (should-not tadidy--life-timer)
      (should (= 0 (tadidy-life-test--timers)))
      (tadidy--life-wake)
      (should-not tadidy--life-timer)
      ;; The focus comes back.
      (setq focus t)
      (tadidy--life-wake)
      (should (timerp tadidy--life-timer))
      ;; A hidden game: the timer stops.
      (setq shown nil)
      (tadidy--life-tick (current-buffer))
      (should-not tadidy--life-timer)
      (setq shown t)
      (tadidy--life-shown nil)
      (should (timerp tadidy--life-timer))
      ;; The motion loop moves the life: no timer while it runs.
      (tadidy-test--with-clock
        (tadidy-test--with-keys
          (setq keys '("Right"))
          (setq tadidy--next-birds 0.0)
          (tadidy-right)
          (should tadidy--running)
          (should-not tadidy--life-timer)
          (should (= 0 (tadidy-life-test--timers)))
          (tadidy-test--frames 0.3)
          (should tadidy--birds)
          (let ((x (aref (car tadidy--birds) 1)))
            (tadidy-test--frames 0.3)
            (should (/= x (aref (car tadidy--birds) 1))))
          (setq keys nil)
          (tadidy-test--frames 1.0)
          (should-not tadidy--running)
          ;; At the end of the loop, the timer takes the life again.
          (should (= 1 (tadidy-life-test--timers)))))
      ;; After 60 seconds without a key: no bird, no timer.
      (setq tadidy--last-input (- (float-time) 61))
      (tadidy--life-tick (current-buffer))
      (should-not tadidy--birds)
      (should-not (seq-some (lambda (n) (string-prefix-p "bird-" (rary-node-id n))) (rary-nodes)))
      (should-not tadidy--life-timer)
      (tadidy--life-wake)
      (should-not tadidy--life-timer)
      ;; The next key wakes it.
      (tadidy--life-input)
      (should (timerp tadidy--life-timer)))))

(ert-deftest tadidy-life-test-birds-and-butterflies ()
  (tadidy-test--with-game
    (tadidy-life-test--with-life
      (setq tadidy--last-input (float-time)
            tadidy--next-birds 0.0
            tadidy--next-fly 0.0)
      (should (= tadidy--life-fast (tadidy--life-step 0.05)))
      (let ((birds (seq-filter (lambda (n) (string-prefix-p "bird-" (rary-node-id n))) (rary-nodes))))
        (should (<= 2 (length birds) 3))
        ;; In the sky of the view.
        (dolist (b birds)
          (should (< (rary-node-y b) -200))))
      ;; A butterfly near the habit "Sport".
      (should (= 1 (length tadidy--flies)))
      (let ((sport (tadidy--item (tadidy-test--node-of "Sport")))
            (fly (rary-node (aref (car tadidy--flies) 0))))
        (should (< (abs (- (rary-node-x fly) (plist-get sport :x))) 80)))
      ;; The wings beat.
      (let ((images nil))
        (dotimes (_ 10)
          (tadidy--life-step 0.05)
          (cl-pushnew (rary-node-image (rary-node (aref (car tadidy--birds) 0))) images :test #'equal))
        (should (= 2 (length images))))
      ;; The butterfly goes after 10 seconds, the birds leave the view.
      (let ((fly (aref (car tadidy--flies) 0))
            (birds (mapcar (lambda (b) (aref b 0)) tadidy--birds)))
        (dotimes (_ 22)
          (tadidy--life-step 0.5))
        (should-not (rary-node fly))
        (dotimes (_ 40)
          (tadidy--life-step 0.5))
        (dolist (b birds)
          (should-not (rary-node b))))
      ;; The week view has no life.
      (setq tadidy--next-birds 0.0)
      (tadidy--life-step 0.05)
      (should tadidy--birds)
      (tadidy-week)
      (should-not tadidy--birds)
      (should-not (tadidy--life-live-p)))))

(ert-deftest tadidy-life-test-sparkles ()
  (tadidy-test--with-game
    (let ((sent nil))
      (cl-letf (((symbol-function 'rary-core-set-node-opacity)
                 (lambda (_board id alpha) (push (cons id alpha) sent))))
        ;; Rapport is done: its 3 sparkles twinkle, slowly, in the view.
        (rary-set-view 1300 -400 0.1)
        (should (= 3 (length (plist-get (gethash 0 tadidy--days) :sparkles))))
        (should (= tadidy--life-slow (tadidy--life-step 0.05)))
        (should (= 3 (length sent)))
        (dolist (_ (number-sequence 1 20))
          (tadidy--life-step 0.2))
        (let ((alphas (delete-dups (mapcar #'cdr sent))))
          (should (< 3 (length alphas)))
          (should (<= 0.3 (apply #'min alphas)))
          (should (<= (apply #'max alphas) 1.0)))))))

;;;; Week view

(ert-deftest tadidy-life-test-week ()
  (tadidy-test--with-game
    (let ((inhibit-message t))
      ;; Today is in the week of the fixture day.
      (cl-letf (((symbol-function 'calendar-current-date) (lambda (&rest _) '(10 7 2026))))
        (tadidy-week))
      (should (eq 'open tadidy--week))
      ;; A light level of detail: 8 nodes at most for each day.
      (dolist (k (tadidy--loaded))
        (should (<= (length (plist-get (gethash k tadidy--days) :ids)) 8)))
      ;; The weather of the load of the day 0, at the top, above the hills.
      (let ((weather (rary-node "d0:weather")))
        (should (string-match-p "/weather-\\(sun\\|cloud\\|storm\\)\\(-dark\\)?\\.svg" (rary-node-image weather)))
        (should (< (rary-node-y weather) -2600)))
      ;; A day without entry has no weather.
      (should (rary-node "d1:weather"))
      (should-not (rary-node "d3:weather"))
      ;; The done image is larger and has a gold glow.
      (should (= (* tadidy--done-grow tadidy--week-image) (rary-node-w (rary-node "d0:w0"))))
      (should (= tadidy--week-image (rary-node-w (rary-node "d0:w1"))))
      (let ((gold (tadidy--color :gold (tadidy--dark-p))))
        (should (seq-find (lambda (d) (and (eq 'radial (car (nth 3 d))) (equal gold (nth 4 (nth 3 d)))
                                           (= 0 (nth 1 (nth 2 d)))))
                          rary--decor))
        ;; Today (the day -1) has a gold pill behind its label.
        (should (seq-find (lambda (d) (and (eq 'rect (nth 1 d)) (equal (list gold 1.0) (nth 3 d))
                                           (<= (* -1 (tadidy--day-width)) (nth 0 (nth 2 d)) 0)))
                          rary--decor)))
      ;; Each day has its own hue.
      (let ((columns (seq-filter (lambda (d) (and (eq 'rect (nth 1 d)) (= 140 (nth 4 (nth 2 d)))
                                                  (= 0 (nth 3 (nth 2 d)))))
                                 rary--decor)))
        (should (= 7 (length columns)))
        (should (= 7 (length (delete-dups (mapcar (lambda (d) (car (nth 3 d))) columns))))))
      ;; The sky is a gradient to the horizon.
      (should (seq-find (lambda (r) (/= (nth 4 r) (nth 5 r))) rary--backdrop)))))

(provide 'tadidy-life-test)
;;; tadidy-life-test.el ends here
