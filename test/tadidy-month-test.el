;;; tadidy-month-test.el --- Tests for the month view of tadidy  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of tadidy-month.el on a copy of the demo agenda, with
;; today set to Wednesday 2026-11-18.  Run with "make test" after
;; test/tadidy-test.el.  The timing tests write their measures in the
;; output, without a limit.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy-month)
(require 'tadidy-showcase)

(defconst tadidy-month-test--today '(11 18 2026) "Today in the tests: Wednesday.")

(defun tadidy-month-test--abs (month day year)
  "Return the absolute day of MONTH DAY YEAR."
  (calendar-absolute-from-gregorian (list month day year)))

(defmacro tadidy-month-test--with-demo (&rest body)
  "Run BODY on a copy of the demo with today `tadidy-month-test--today'.
The variable `file' is the copy, in `org-agenda-files'.  The cache is empty."
  (declare (indent 0))
  `(cl-letf (((symbol-function 'org-today)
              (lambda () (calendar-absolute-from-gregorian tadidy-month-test--today)))
             ((symbol-function 'calendar-current-date)
              (lambda (&rest _) tadidy-month-test--today)))
     (let* ((file (tadidy-showcase--copy))
            (org-agenda-files (list file))
            (tadidy-image-library (expand-file-name "images/" (file-name-directory file)))
            (rary-animate nil)
            (tadidy--need-graphic nil)
            (inhibit-message t))
       (clrhash tadidy-month--cache)
       (unwind-protect
           (progn ,@body)
         (dolist (name (list tadidy-month--buffer tadidy--buffer))
           (when (get-buffer name)
             (kill-buffer name)))
         (when-let* ((buf (find-buffer-visiting file)))
           (with-current-buffer buf
             (set-buffer-modified-p nil))
           (kill-buffer buf))
         (delete-directory (file-name-directory file) t)))))

(defun tadidy-month-test--summary (month day year)
  "Return the summary of the demo copy on MONTH DAY YEAR."
  (tadidy-month-summary
   (cdar (tadidy-month-entries (list (tadidy-month-test--abs month day year))))))

(ert-deftest tadidy-month-test-grid ()
  ;; 1 November 2026 is a Sunday: the grid starts on Monday 26 October.
  (should (equal (cons (tadidy-month-test--abs 10 26 2026) 6) (tadidy-month-grid '(11 18 2026))))
  ;; February 2027 starts on a Monday and has 4 weeks.
  (should (equal (cons (tadidy-month-test--abs 2 1 2027) 4) (tadidy-month-grid '(2 10 2027))))
  (tadidy-month-test--with-demo
    (with-current-buffer (tadidy-month '(11 18 2026))
      ;; 42 tiles: 30 tile nodes, the other days are decor.  42 numbers.
      (should (= 6 tadidy-month--rows))
      (should (= 30 (seq-count (lambda (n) (string-match-p "\\`d[0-9]+\\'" (rary-node-id n)))
                               (rary-nodes))))
      (should (= 42 (seq-count (lambda (n) (string-match-p "\\`n[0-9]+\\'" (rary-node-id n)))
                               (rary-nodes))))
      ;; Monday first, the 1st (a Sunday) in the last column.
      (should (string-match-p ">Lun<" (rary-node-text (rary-node "h0"))))
      (should (string-match-p ">Dim<" (rary-node-text (rary-node "h6"))))
      (let ((one (rary-node (format "d%d" (tadidy-month-test--abs 11 1 2026))))
            (step (+ (car tadidy-month--tile) tadidy-month--gap)))
        (should (= (* 6 step) (rary-node-x one)))
        (should (= 0 (rary-node-y one))))
      (should (equal "Novembre 2026" (caar rary--hud))))))

(ert-deftest tadidy-month-test-images ()
  ;; Done entries first, with their victory asset.  Then the monster,
  ;; then the appointments.  Three images at most.
  (let ((s (tadidy-month-summary
            (list '(:title "Réunion avec Zoé" :tags ("meeting") :kind timestamp :start 600)
                  '(:title "Gros chantier" :effort 180 :kind scheduled :todo "TODO")
                  '(:title "Déjeuner" :kind timestamp :start 750 :done t)
                  '(:title "Lire" :kind scheduled :done t)))))
    (should (equal '(restaurant-done task-done monster) (plist-get s :images))))
  (tadidy-month-test--with-demo
    ;; The demo: the done report and two habits done today.
    (should (equal '(task-done habit-water-done habit-meditation-done)
                   (plist-get (tadidy-month-test--summary 11 18 2026) :images)))
    (should (equal '(phone-done person) (plist-get (tadidy-month-test--summary 11 17 2026) :images)))
    (should (equal '(person)
                   (plist-get (tadidy-month-test--summary 11 19 2026) :images)))))

(ert-deftest tadidy-month-test-gauge ()
  (tadidy-month-test--with-demo
    (let ((s (tadidy-month-test--summary 11 18 2026)))
      (should (= 17 (plist-get s :total)))
      (should (= 3 (plist-get s :done)))
      (should (= 5 (plist-get s :meetings))))
    (with-current-buffer (tadidy-month '(11 18 2026))
      ;; The fill of the gauge of today is 3/17 of its track.
      (let* ((done (tadidy--color :done (tadidy--dark-p)))
             (gx0 (+ 16 (car (tadidy-month--xy (tadidy-month-test--abs 11 18 2026)))))
             (fill (seq-find (lambda (it) (and (eq (car it) 'front) (equal (nth 3 it) (list done 1.0))
                                               (= gx0 (nth 0 (nth 2 it)))
                                               (= (nth 1 (nth 2 it))
                                                  (+ (cdr (tadidy-month--xy (tadidy-month-test--abs 11 18 2026)))
                                                     (cdr tadidy-month--tile) -20))))
                             rary--decor))
             (track (seq-find (lambda (it) (and (eq (car it) 'front)
                                                (= (nth 0 (nth 2 it)) (nth 0 (nth 2 fill)))
                                                (not (eq it fill))))
                              rary--decor)))
        (should fill)
        (pcase-let ((`(,x0 ,_ ,x1) (nth 2 track))
                    (`(,f0 ,_ ,f1) (nth 2 fill)))
          (should (< (abs (- (/ (- f1 f0) (- x1 x0)) (/ 3.0 17))) 1e-6))))
      ;; The text of the popover.
      (should (equal "3/17 faits · 5 rendez-vous · charge lourde"
                     (tadidy-month--describe (tadidy-month-test--abs 11 18 2026)))))))

(ert-deftest tadidy-month-test-fade ()
  ;; Two days later, the 16 to the 19 are past days with open entries:
  ;; a veil fades them.  The 15 has no entry: no veil.
  (tadidy-month-test--with-demo
    (let ((today '(11 20 2026)))
      (cl-letf (((symbol-function 'org-today) (lambda () (calendar-absolute-from-gregorian today)))
                ((symbol-function 'calendar-current-date) (lambda (&rest _) today)))
        (with-current-buffer (tadidy-month today)
          (let ((veiled (mapcar (lambda (it) (take 2 (nth 2 it)))
                                (seq-filter (lambda (it) (and (eq (car it) 'front)
                                                              (= 0.45 (nth 1 (nth 3 it)))))
                                            rary--decor))))
            (should (equal (mapcar (lambda (d) (let ((xy (tadidy-month--xy (tadidy-month-test--abs 11 d 2026))))
                                                 (list (car xy) (cdr xy))))
                                   '(16 17 18 19))
                           veiled))))))))

(ert-deftest tadidy-month-test-weather ()
  (let ((tadidy-month-free-hours 8))
    (should-not (plist-get (tadidy-month-summary nil) :weather))
    (should (eq 'sun (plist-get (tadidy-month-summary '((:title "a" :effort 60))) :weather)))
    (should (eq 'cloud (plist-get (tadidy-month-summary '((:title "a" :effort 300))) :weather)))
    (should (eq 'storm (plist-get (tadidy-month-summary
                                   '((:title "a" :start 600 :end 900) (:title "b" :effort 200)))
                                  :weather))))
  (tadidy-month-test--with-demo
    ;; Today: 630 minutes for 8 hours (the duration of an entry wins
    ;; over its effort).  Tomorrow: 150 minutes.
    (should (= 630 (plist-get (tadidy-month-test--summary 11 18 2026) :load)))
    (should (eq 'storm (plist-get (tadidy-month-test--summary 11 18 2026) :weather)))
    (should (eq 'sun (plist-get (tadidy-month-test--summary 11 19 2026) :weather)))))

(ert-deftest tadidy-month-test-navigation ()
  (tadidy-month-test--with-demo
    (with-current-buffer (tadidy-month '(11 18 2026))
      (let ((opened nil))
        (tadidy-month-right)
        (should (equal '(11 19 2026) tadidy-month--date))
        (tadidy-month-down)
        (should (equal '(11 26 2026) tadidy-month--date))
        (tadidy-month-up)
        (tadidy-month-left)
        (should (equal '(11 18 2026) tadidy-month--date))
        ;; The halo follows the selection.
        (let ((xy (tadidy-month--xy (tadidy-month-test--abs 11 18 2026))))
          (should (= (- (car xy) tadidy-month--halo) (rary-node-x (rary-node "halo")))))
        ;; TAB: the next day with entries.
        (tadidy-month-next)
        (should (equal '(11 19 2026) tadidy-month--date))
        (tadidy-month-previous)
        (should (equal '(11 18 2026) tadidy-month--date))
        ;; Two weeks down: December.
        (tadidy-month-down)
        (tadidy-month-down)
        (should (equal '(12 2 2026) tadidy-month--date))
        (should (= (tadidy-month-test--abs 11 30 2026) tadidy-month--first))
        (tadidy-month-previous-month)
        (should (equal '(11 2 2026) tadidy-month--date))
        (tadidy-month-next-month)
        (tadidy-month-next-month)
        (should (equal '(1 2 2027) tadidy-month--date))
        (tadidy-month-this-month)
        (should (equal '(11 18 2026) tadidy-month--date))
        ;; The 31st becomes the last day of a short month.
        (tadidy-month--goto '(10 31 2026))
        (tadidy-month-next-month)
        (should (equal '(11 30 2026) tadidy-month--date))
        ;; RET opens the selected day in the game.
        (cl-letf (((symbol-function 'tadidy) (lambda (date) (setq opened date))))
          (execute-kbd-macro (kbd "RET"))
          (should (equal '(11 30 2026) opened))
          (tadidy-month--popover-click (format "d%d" (tadidy-month-test--abs 11 19 2026)) 'open)
          (should (equal '(11 19 2026) opened)))))))

(ert-deftest tadidy-month-test-open-from-road ()
  (tadidy-month-test--with-demo
    (with-current-buffer (get-buffer-create tadidy--buffer)
      (setq-local tadidy--date '(9 3 2026)))
    (with-current-buffer (tadidy-month-open-from-road)
      (should (equal '(9 3 2026) tadidy-month--date)))))

(ert-deftest tadidy-month-test-week ()
  ;; w and the week button: the week of the selected day, in the week view of
  ;; the game.  In the week view, m comes back to the month, RET opens the day.
  (tadidy-month-test--with-demo
    (should (eq 'tadidy-month-week (keymap-lookup tadidy-month-mode-map "w")))
    (with-current-buffer (tadidy-month '(11 18 2026))
      (should (equal "Semaine du jour choisi (w)"
                     (plist-get (seq-find (lambda (b) (eq 'week (plist-get b :key))) (cadr (rary-toolbar)))
                                :tip)))
      (should-not (get-buffer tadidy--buffer))
      (tadidy-month--select (tadidy-month-test--abs 11 20 2026))
      (execute-kbd-macro (kbd "w")))
    (with-current-buffer tadidy--buffer
      (should (eq (current-buffer) (window-buffer)))
      (should (eq 'open tadidy--week))
      (should (equal '(11 20 2026) (tadidy--k-date tadidy--week-day)))
      (should (equal '(11 16 2026) (tadidy--k-date tadidy--week-first)))
      (tadidy-week-next-day)
      (execute-kbd-macro (kbd "m")))
    (with-current-buffer tadidy-month--buffer
      (should (eq (current-buffer) (window-buffer)))
      (should (equal '(11 21 2026) tadidy-month--date))
      ;; The button, with the game in the week view: the week of the new day.
      (tadidy-month--select (tadidy-month-test--abs 11 3 2026))
      (run-hook-with-args 'rary-toolbar-functions 'week))
    (with-current-buffer tadidy--buffer
      (should (eq (current-buffer) (window-buffer)))
      (should (eq 'open tadidy--week))
      (should (equal '(11 3 2026) (tadidy--k-date tadidy--week-day)))
      (should (equal '(11 2 2026) (tadidy--k-date tadidy--week-first)))
      (execute-kbd-macro (kbd "RET"))
      (should-not tadidy--week)
      (should (equal '(11 3 2026) tadidy--date)))))

(ert-deftest tadidy-month-test-progressive ()
  ;; A budget of 0 reads one day, then the timer reads the others.
  (tadidy-month-test--with-demo
    (let ((tadidy-month--budget 0))
      (with-current-buffer (tadidy-month '(11 18 2026))
        (should (timerp tadidy-month--timer))
        (should (= 1 (hash-table-count tadidy-month--days)))
        (with-timeout (20 (error "The month does not fill"))
          (while tadidy-month--timer
            (accept-process-output nil 0.01)))
        (should (= 30 (hash-table-count tadidy-month--days)))
        (should (rary-node (format "d%d-i2" (tadidy-month-test--abs 11 18 2026))))
        (should (rary-node (format "d%d-w" (tadidy-month-test--abs 11 19 2026))))))))

(defun tadidy-month-test--time (fn)
  "Return the seconds that FN takes."
  (let ((start (float-time)))
    (funcall fn)
    (- (float-time) start)))

(defun tadidy-month-test--measure (name days)
  "Measure the read of DAYS and write it in the output with NAME.
The files are open before the measures.  Return (COLD . WARM) in seconds."
  (tadidy-day-entries (calendar-gregorian-from-absolute (car days)))
  (let* ((one-by-one (tadidy-month-test--time
                      (lambda () (dolist (abs days)
                                   (tadidy-day-entries (calendar-gregorian-from-absolute abs))))))
         (cold (progn (clrhash tadidy-month--cache)
                      (tadidy-month-test--time (lambda () (tadidy-month-entries days)))))
         (warm (tadidy-month-test--time (lambda () (tadidy-month-entries days)))))
    (let ((inhibit-message nil))
      (message "tadidy-month %s, %d jours : tadidy-day-entries %.0f ms, lecture groupée %.0f ms, avec cache %.1f ms"
               name (length days) (* 1000 one-by-one) (* 1000 cold) (* 1000 warm)))
    (cons cold warm)))

(ert-deftest tadidy-month-test-cache ()
  (tadidy-month-test--with-demo
    (let* ((days (number-sequence (tadidy-month-test--abs 11 1 2026) (tadidy-month-test--abs 11 30 2026)))
           (times (tadidy-month-test--measure "démo" days))
           (tomorrow (tadidy-month-test--abs 11 19 2026)))
      (should (< (cdr times) (car times)))
      (should (= 3 (length (cdar (tadidy-month-entries (list tomorrow))))))
      ;; A change of the buffer reads the day again.
      (with-current-buffer (find-buffer-visiting file)
        (goto-char (point-max))
        (insert "\n* TODO Nouvelle tâche\nSCHEDULED: <2026-11-19 Thu>\n"))
      (should (= 4 (length (cdar (tadidy-month-entries (list tomorrow)))))))))

(ert-deftest tadidy-month-test-timing-400 ()
  ;; A file of 400 headings in November: tasks, appointments, done tasks.
  (let* ((dir (make-temp-file "tadidy-month-" t))
         (file (expand-file-name "big.org" dir))
         (org-agenda-files (list file))
         (inhibit-message t))
    (cl-letf (((symbol-function 'org-today)
               (lambda () (calendar-absolute-from-gregorian tadidy-month-test--today))))
      (unwind-protect
          (progn
            (with-temp-file file
              (dotimes (i 400)
                (let ((stamp (format "2026-11-%02d" (1+ (% i 30))))
                      (hour (+ 8 (% i 10))))
                  (insert (pcase (% i 4)
                            (0 (format "* TODO Tâche %d\nSCHEDULED: <%s %02d:00>\n" i stamp hour))
                            (1 (format "* Réunion %d\n<%s %02d:00-%02d:30>\n" i stamp hour hour))
                            (2 (format "* DONE Fait %d\nSCHEDULED: <%s>\n" i stamp))
                            (_ (format "* TODO Lourde %d\nSCHEDULED: <%s>\n:PROPERTIES:\n:Effort: 2:00\n:END:\nTexte.\n"
                                       i stamp)))))))
            (clrhash tadidy-month--cache)
            (let ((days (number-sequence (tadidy-month-test--abs 11 1 2026)
                                         (tadidy-month-test--abs 11 30 2026))))
              (tadidy-month-test--measure "400 titres" days)
              (should (= 14 (length (cdar (tadidy-month-entries (list (tadidy-month-test--abs 11 1 2026)))))))))
        (when-let* ((buf (find-buffer-visiting file)))
          (kill-buffer buf))
        (delete-directory dir t)))))

(provide 'tadidy-month-test)
;;; tadidy-month-test.el ends here
