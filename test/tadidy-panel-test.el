;;; tadidy-panel-test.el --- Tests of the toasts, the undo and the panels  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the toasts of the verbs, of `tadidy-undo', of the date
;; panel, of the help panels and of the keys of the game while a panel
;; shows.  Run with "make test", after test/tadidy-test.el: the tests
;; use its macros on the fixture.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)
(require 'tadidy-month)

;;;; Toasts

(ert-deftest tadidy-panel-test-toast ()
  (tadidy-test--with-game
    (let ((inhibit-message t))
      ;; The help line shows without a toast.
      (should (equal (tadidy--help-line) (car (nth 1 rary--hud))))
      ;; A verb: a toast with Annuler, and the key of Org in the echo area.
      (tadidy--done (tadidy-test--node-of "Lire RFC"))
      (should (equal "Fait : Lire RFC" (tadidy-test--toast)))
      (should (equal "Annuler" (plist-get rary-toast--props :action)))
      (should (equal "C-/" (plist-get rary-toast--props :hint)))
      (should (eq #'tadidy-undo (plist-get rary-toast--props :callback)))
      (should (string-search "Fait. Dans Org : C-c C-t"
                             (with-current-buffer (messages-buffer) (buffer-string))))
      ;; The help line hides under the toast, and comes back after it.
      (should-not (member (tadidy--help-line) (mapcar #'car rary--hud)))
      (should (timerp tadidy--toast-timer))
      (rary-hide-toast)
      (tadidy--toast-check (current-buffer))
      (should (member (tadidy--help-line) (mapcar #'car rary--hud)))
      (should-not tadidy--toast-timer)
      ;; A refusal: a toast without Annuler.
      (tadidy-refuse-edit)
      (should (equal "Tadidy modifie Org par ses verbes" (tadidy-test--toast)))
      (should-not (plist-get rary-toast--props :action)))))

;;;; Undo

(ert-deftest tadidy-panel-test-undo-verbs ()
  (tadidy-test--with-game
    (let* ((inhibit-message t)
           (original (tadidy-test--read file))
           (undo (lambda (label)
                   (tadidy-undo)
                   (should (equal (concat "Annulé : " label) (tadidy-test--toast)))
                   (should (equal original (tadidy-test--read file))))))
      ;; Nothing to undo.
      (tadidy-undo)
      (should (equal "Rien à annuler" (tadidy-test--toast)))
      ;; Done, then undo: the entry is open again, the file saved.
      (tadidy--done (tadidy-test--node-of "Lire RFC"))
      (should (string-search "* DONE Lire RFC" (tadidy-test--read file)))
      (funcall undo "Fait : Lire RFC")
      (should-not (plist-get (tadidy--item (tadidy-test--node-of "Lire RFC")) :done))
      ;; A drag, then undo: the old time.
      (tadidy-test--drag "Appeler Rado" 600)
      (should (string-match-p "SCHEDULED: <2026-10-08 [^ >]+ 10:00>" (tadidy-test--read file)))
      (funcall undo "Replanifié à 10:00")
      (should (= 540 (plist-get (tadidy--item (tadidy-test--node-of "Appeler Rado")) :start)))
      ;; Size and mark.
      (tadidy--set-scale (tadidy-test--node-of "Déjeuner") 1.4)
      (tadidy--set-mark (tadidy-test--node-of "Déjeuner") 'star)
      (tadidy-undo)
      (tadidy-undo)
      (should (equal original (tadidy-test--read file)))
      ;; Delete, then undo: the subtree comes back at its place.
      (tadidy--delete (tadidy-test--node-of "Migration DB"))
      (should-not (string-search "Migration DB" (tadidy-test--read file)))
      (funcall undo "Supprimé : Migration DB")
      (should (tadidy-test--node-of "Migration DB"))
      ;; The button Annuler of the toast runs the undo.
      (tadidy--done (tadidy-test--node-of "Appeler Rado"))
      (rary-toast--press)
      (should (equal original (tadidy-test--read file)))
      (should-not tadidy--undo-steps))))

(ert-deftest tadidy-panel-test-undo-create ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (original (tadidy-test--read file)))
      (tadidy-test--add (tadidy-time-x 630) -10 "Joindre la banque" "Appel")
      (should (string-search "Joindre la banque" (tadidy-add-test--org file)))
      (should (equal "Créée : Joindre la banque" (tadidy-test--toast)))
      (tadidy-undo)
      (should (equal "Annulé : Créée : Joindre la banque" (tadidy-test--toast)))
      (should (equal original (tadidy-add-test--org file)))
      (should-not (tadidy-test--node-of "Joindre la banque")))))

(ert-deftest tadidy-panel-test-undo-archive ()
  (tadidy-test--with-game
    (let* ((inhibit-message t)
           (original (tadidy-test--read file))
           (archive (concat file "_archive"))
           (archived (lambda () (with-current-buffer (find-file-noselect archive) (buffer-string)))))
      (unwind-protect
          (progn
            ;; Archive, then undo: the entry comes back, its copy goes.
            (tadidy--archive (tadidy-test--node-of "Lire RFC"))
            (should (string-search "* TODO Lire RFC" (funcall archived)))
            (tadidy-undo)
            (should (equal "Annulé : Archivé : Lire RFC" (tadidy-test--toast)))
            (should (equal original (tadidy-test--read file)))
            (should-not (string-search "Lire RFC" (funcall archived)))
            (should (tadidy-test--node-of "Lire RFC"))
            ;; The copy is not the last one: refused, nothing changes.
            (tadidy--archive (tadidy-test--node-of "Lire RFC"))
            (with-current-buffer (find-buffer-visiting archive)
              (goto-char (point-max))
              (insert "\n* TODO Lire RFC\n:PROPERTIES:\n:ARCHIVE_TIME: 2026-10-08 Thu 12:00\n:END:\n"))
            (let ((before (tadidy-test--read file)))
              (tadidy-undo)
              (should (equal "La copie archivée de « Lire RFC » a changé : rien n'est annulé"
                             (tadidy-test--toast)))
              (should (equal before (tadidy-test--read file)))))
        (when-let* ((buf (find-buffer-visiting archive)))
          (with-current-buffer buf (set-buffer-modified-p nil))
          (kill-buffer buf))))))

(ert-deftest tadidy-panel-test-undo-refused ()
  (tadidy-test--with-game
    (let ((inhibit-message t))
      ;; The entry changed in Org after the verb: nothing changes.
      (tadidy--done (tadidy-test--node-of "Lire RFC"))
      (with-current-buffer (find-buffer-visiting file)
        (goto-char (point-min))
        (search-forward "DONE Lire RFC")
        (insert " (relu)")
        (save-buffer))
      (let ((before (tadidy-test--read file)))
        (tadidy-undo)
        (should (equal "L'entrée a changé depuis : rien n'est annulé" (tadidy-test--toast)))
        (should (equal before (tadidy-test--read file))))
      ;; At most 50 steps.
      (dotimes (_ 60)
        (tadidy--set-scale (tadidy-test--node-of "Déjeuner") 1.4)
        (tadidy--set-scale (tadidy-test--node-of "Déjeuner") nil))
      (should (= tadidy--undo-limit (length tadidy--undo-steps))))))

;;;; Date panel

(ert-deftest tadidy-panel-test-parse-date ()
  (let* ((today (calendar-absolute-from-gregorian (calendar-current-date)))
         (in (lambda (n) (calendar-gregorian-from-absolute (+ today n))))
         ;; The next Friday: on a Friday, Org gives the Friday after.
         (friday (funcall in (1+ (mod (- 4 (calendar-day-of-week (calendar-current-date))) 7)))))
    (should (equal (funcall in 2) (tadidy--parse-date "+2d")))
    (should (equal friday (tadidy--parse-date "ven")))
    (should (equal friday (tadidy--parse-date "Vendredi")))
    (should (equal friday (tadidy--parse-date "fri")))
    (should (equal '(1 15 2027) (tadidy--parse-date "2027-01-15")))
    (should (equal (funcall in 1) (tadidy--parse-date "demain")))
    (should (equal (funcall in 0) (tadidy--parse-date "aujourd'hui")))
    (should-not (tadidy--parse-date "xyz"))
    (should-not (tadidy--parse-date ""))))

(ert-deftest tadidy-panel-test-date-panel ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (got nil))
      (cl-letf (((symbol-function 'calendar-current-date) (lambda (&rest _) '(12 2 2026))))
        (tadidy--read-date "Aller à une date" '(10 8 2026) (lambda (date) (setq got date)))
        (should (equal '("Aujourd'hui" "Demain" "Lundi prochain" "Dans une semaine")
                       (tadidy-test--labels 'pick)))
        (should (equal "Date : Jeudi 8 octobre 2026" (plist-get (tadidy-test--item 'text) :detail)))
        ;; A quick date: the detail shows it.
        (tadidy-test--set 'pick 'monday)
        (should (string-search "Lundi 7 décembre 2026" (plist-get (tadidy-test--item 'text) :detail)))
        ;; A text: the quick date goes, the detail shows the date of the text.
        (tadidy-test--set 'text "2027-01-15")
        (should-not (plist-get (tadidy-test--item 'pick) :value))
        (should (equal "Date : Vendredi 15 janvier 2027" (plist-get (tadidy-test--item 'text) :detail)))
        ;; A bad text: an error, and RET shows the panel again.
        (tadidy-test--set 'text "xyz")
        (should (plist-get (tadidy-test--item 'text) :error))
        (tadidy-test--press 'ok)
        (should (rary-panel))
        (should (plist-get (tadidy-test--item 'text) :error))
        (should-not got)
        ;; A new quick date clears the text.
        (tadidy-test--set 'pick 'tomorrow)
        (should (equal "" (plist-get (tadidy-test--item 'text) :value)))
        (tadidy-test--press 'ok)
        (should (equal '(12 3 2026) got))
        ;; RET without a choice: the default.
        (tadidy--read-date "Aller à une date" '(10 8 2026) (lambda (date) (setq got date)))
        (tadidy-test--press 'ok)
        (should (equal '(10 8 2026) got))
        ;; A cancel calls nothing.
        (setq got nil)
        (tadidy--read-date "Aller à une date" '(10 8 2026) (lambda (date) (setq got date)))
        (tadidy-test--press 'cancel)
        (should-not got)))))

(ert-deftest tadidy-panel-test-date-calendar ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (got nil))
      (cl-letf (((symbol-function 'calendar-current-date) (lambda (&rest _) '(12 2 2026))))
        (tadidy--read-date "Aller à une date" '(10 8 2026) (lambda (date) (setq got date)))
        ;; The calendar in French: the default date, today, and the days
        ;; of the month with an open entry.
        (let ((cal (tadidy-test--item 'day)))
          (should (eq 'calendar (plist-get cal :type)))
          (should (equal '(2026 10 8) (plist-get cal :value)))
          (should (equal '(2026 10) (plist-get cal :month)))
          (should (equal '(2026 12 2) (plist-get cal :today)))
          (should (= 1 (plist-get cal :first-day)))
          (should (equal '("L" "M" "M" "J" "V" "S" "D") (plist-get cal :day-names)))
          (should (equal "Janvier" (car (plist-get cal :month-names))))
          (should (member '(2026 10 8) (plist-get cal :marks)))
          (should (member '(2026 10 9) (plist-get cal :marks)))
          (should-not (member '(2026 10 20) (plist-get cal :marks))))
        (should (eq 'day (plist-get (rary-panel) :focus)))
        ;; A day of the calendar: the detail shows it.
        (tadidy-test--set 'day '(2026 10 20))
        (should (equal "Date : Mardi 20 octobre 2026" (plist-get (tadidy-test--item 'text) :detail)))
        ;; A quick date: the calendar selects it and shows its month.
        (tadidy-test--set 'pick 'tomorrow)
        (should (equal '(2026 12 3) (plist-get (tadidy-test--item 'day) :value)))
        (should (equal '(2026 12) (plist-get (tadidy-test--item 'day) :month)))
        ;; A text: the calendar selects its date.
        (tadidy-test--set 'text "2027-01-15")
        (should (equal '(2027 1 15) (plist-get (tadidy-test--item 'day) :value)))
        (should (equal '(2027 1) (plist-get (tadidy-test--item 'day) :month)))
        ;; A bad text keeps the day of the calendar.
        (tadidy-test--set 'text "xyz")
        (should (equal '(2027 1 15) (plist-get (tadidy-test--item 'day) :value)))
        ;; A new day clears the text and the quick date; RET chooses it.
        (tadidy-test--set 'day '(2027 1 20))
        (should (equal "" (plist-get (tadidy-test--item 'text) :value)))
        (should-not (plist-get (tadidy-test--item 'pick) :value))
        (should (equal "Date : Mercredi 20 janvier 2027" (plist-get (tadidy-test--item 'text) :detail)))
        (tadidy-test--press 'ok)
        (should (equal '(1 20 2027) got))
        ;; A double click on a day chooses it at once.  The grid of
        ;; October 2026 starts on Monday 28 September.
        (tadidy--read-date "Aller à une date" '(10 8 2026) (lambda (date) (setq got date)))
        (rary-panel--act (list "day" (cl-position 'day rary-panel--items
                                                  :key (lambda (i) (plist-get i :key)))
                               12)
                         t)
        (should-not (rary-panel))
        (should (equal '(10 10 2026) got))
        ;; The button ‹ shows October: the marks of October, the same day.
        (tadidy--read-date "Aller à une date" '(11 20 2026) #'ignore)
        (should-not (member '(2026 10 9) (plist-get (tadidy-test--item 'day) :marks)))
        (rary-panel--act (list "nav" (cl-position 'day rary-panel--items
                                                  :key (lambda (i) (plist-get i :key)))
                               0)
                         nil)
        (should (equal '(2026 10) (plist-get (tadidy-test--item 'day) :month)))
        (should (member '(2026 10 9) (plist-get (tadidy-test--item 'day) :marks)))
        (should (equal '(2026 11 20) (alist-get 'day (rary-panel-values))))
        (rary-hide-panel)))))

(ert-deftest tadidy-panel-test-goto-keys ()
  (tadidy-test--with-game
    (let ((inhibit-message t))
      ;; j in the game, in the week view and in the month: the date panel.
      (execute-kbd-macro "j")
      (should (equal "Aller à une date" (plist-get (rary-panel) :title)))
      (tadidy-test--press 'ok 'text "2026-10-09")
      (should (equal '(10 9 2026) (tadidy--seen-date)))
      (tadidy-week)
      (execute-kbd-macro "j")
      (should (equal "Aller à une semaine" (plist-get (rary-panel) :title)))
      (tadidy-test--press 'ok 'text "2026-10-14")
      (should (equal '(10 14 2026) (tadidy--k-date tadidy--week-day)))
      (with-current-buffer (tadidy-month tadidy-test--date)
        (unwind-protect
            (progn
              (execute-kbd-macro "j")
              (should (equal "Aller à un mois" (plist-get (rary-panel) :title)))
              (tadidy-test--press 'ok 'text "2026-12-03")
              (should (equal '(12 3 2026) tadidy-month--date)))
          (kill-buffer))))))

;;;; Help and keys

(ert-deftest tadidy-panel-test-month-help ()
  (tadidy-test--with-game
    (with-current-buffer (tadidy-month tadidy-test--date)
      (unwind-protect
          (progn
            (should (eq 'tadidy-month-help (key-binding "?")))
            (execute-kbd-macro "?")
            (should (equal "Tadidy mois : les touches" (plist-get (rary-panel) :title)))
            (should (member '("RET" . "ouvrir le jour · Org : d")
                            (apply #'append (mapcar (lambda (i) (plist-get i :rows)) (tadidy-test--items)))))
            (rary-hide-panel)
            (should (eq 'tadidy-month-context-menu (key-binding (kbd "<down-mouse-3>"))))
            (should (eq 'tadidy-undo (key-binding (kbd "C-/")))))
        (kill-buffer)))))

(ert-deftest tadidy-panel-test-keys-in-panel ()
  ;; While a panel shows, the keys that are down do not move the player.
  (tadidy-test--with-game
    (let ((tadidy--intent-function (lambda () '(right))))
      (should (equal '(right) (tadidy--intent)))
      (tadidy-help)
      (should (eq 'none (tadidy--intent)))
      (rary-hide-panel)
      (should (equal '(right) (tadidy--intent))))))

;;;; First start

(ert-deftest tadidy-panel-test-files ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (tadidy--missing nil)
          (gone (expand-file-name "parti.org" dir)))
      (should (equal (list file) (tadidy--files)))
      ;; A file that does not exist: left out with no question, a toast once.
      (let ((org-agenda-files (list file gone)))
        (cl-letf (((symbol-function 'yes-or-no-p) (lambda (&rest _) (error "No question")))
                  ((symbol-function 'read-char-exclusive) (lambda (&rest _) (error "No question"))))
          (should (equal (list file) (tadidy--files)))
          (should (equal "Fichier introuvable : parti.org" (tadidy-test--toast)))
          (rary-hide-toast)
          (should (equal (list file) (tadidy--files)))
          (should-not (tadidy-test--toast))
          (tadidy-refresh)
          (should (tadidy-test--node-of "Lire RFC"))))
      ;; The files of the game buffer win over the agenda files.
      (let ((demo (tadidy--demo-copy)))
        (unwind-protect
            (progn
              (tadidy--with-files (list demo))
              (should (equal (list demo) (tadidy--files)))
              (should (equal (list 'file demo) (tadidy--capture-target)))
              (should-not (tadidy-test--node-of "Lire RFC"))
              (should (equal (list file) org-agenda-files)))
          (setq tadidy--local-files nil)
          (when-let* ((buf (find-buffer-visiting demo)))
            (kill-buffer buf))
          (delete-directory (file-name-directory demo) t))))))

(ert-deftest tadidy-panel-test-welcome ()
  (let* ((dir (make-temp-file "tadidy-welcome-" t))
         (mine (expand-file-name "mien.org" dir))
         (org-agenda-files nil)
         (rary-animate nil)
         (inhibit-message t)
         (tadidy--need-graphic nil)
         (saved nil))
    (with-temp-file mine
      (insert "* TODO Arroser le jardin\nSCHEDULED: <2026-10-08 Thu 09:00>\n"))
    (cl-letf (((symbol-function 'customize-save-variable)
               (lambda (var value &rest _) (push (cons var value) saved) (set-default var value))))
      (unwind-protect
          (with-current-buffer (tadidy '(10 8 2026))
            ;; No file: the welcome panel.
            (should (equal "Bienvenue dans Tadidy" (plist-get (rary-panel) :title)))
            ;; The demo: a copy, read by the game buffer only.
            (tadidy-test--press 'demo)
            (should (string-prefix-p temporary-file-directory (car tadidy--local-files)))
            (should-not org-agenda-files)
            (should-not saved)
            (kill-buffer)
            ;; Choisir mes fichiers Org: the file goes in org-agenda-files.
            (with-current-buffer (tadidy '(10 8 2026))
              (should (rary-panel))
              (cl-letf (((symbol-function 'read-file-name) (lambda (&rest _) mine)))
                (tadidy-test--press 'choose))
              (should (equal (list mine) org-agenda-files))
              (should (equal (list mine) (alist-get 'org-agenda-files saved)))
              (should (tadidy-test--node-of "Arroser le jardin"))))
        (when (get-buffer tadidy--buffer)
          (kill-buffer tadidy--buffer))
        (when-let* ((buf (find-buffer-visiting mine)))
          (kill-buffer buf))
        (delete-directory dir t)))))

(ert-deftest tadidy-panel-test-target-out-of-files ()
  ;; A new entry in a file that Tadidy does not read: a panel asks a file first.
  (tadidy-test--with-game
    (let* ((inhibit-message t)
           (saved nil)
           (tadidy-capture-target (list 'file (expand-file-name "ailleurs.org" dir))))
      (cl-letf (((symbol-function 'customize-save-variable)
                 (lambda (var value &rest _) (push (cons var value) saved) (set var value))))
        (tadidy--create 600 nil (tadidy--kind-spec (assoc "Tâche" tadidy--kinds)) "Appeler la banque")
        (should (equal "Où créer les entrées ?" (plist-get (rary-panel) :title)))
        (should (equal (list (file-name-nondirectory file)) (tadidy-test--labels 'file)))
        (should-not (file-exists-p (expand-file-name "ailleurs.org" dir)))
        (tadidy-test--press 'ok)
        (should (equal (list 'file (abbreviate-file-name file)) (alist-get 'tadidy-capture-target saved)))
        (should (string-search "* TODO Appeler la banque" (tadidy-add-test--org file)))
        (should (tadidy-test--node-of "Appeler la banque"))))))

(ert-deftest tadidy-panel-test-tour ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (tadidy-tour-done nil)
          (saved nil))
      (cl-letf (((symbol-function 'customize-save-variable)
                 (lambda (var value &rest _) (push (cons var value) saved) (set var value))))
        ;; No tour in the batch mode, nor in the film.
        (should-not tadidy--tour)
        ;; The four steps, each one ends with its gesture.
        (tadidy-tour)
        (should (equal "Visite 1/4 : tenez ← ou → pour marcher" (tadidy-test--toast)))
        (should (equal "Passer" (plist-get rary-toast--props :action)))
        (tadidy--tour-step 'done)
        (should (= 4 (length tadidy--tour)))
        (tadidy-right)
        ;; The next step comes after a pause: the test does not wait.
        (tadidy--tour-next (current-buffer))
        (should (equal "Visite 2/4 : RET ouvre l'entrée, comme dans l'agenda d'Org" (tadidy-test--toast)))
        (with-current-buffer (tadidy--show (tadidy-test--node-of "Lire RFC"))
          (rary-text-edit-abort))
        (tadidy--tour-next (current-buffer))
        (should (equal "Visite 3/4 : t (Org : C-c C-t) marque l'entrée comme faite" (tadidy-test--toast)))
        (tadidy--done (tadidy-test--node-of "Lire RFC"))
        ;; During the pause, the toast of the verb shows.
        (should (equal "Fait : Lire RFC" (tadidy-test--toast)))
        (tadidy--tour-next (current-buffer))
        (should (equal "Visite 4/4 : glissez pour replanifier (Org : C-c C-s)" (tadidy-test--toast)))
        (tadidy-test--drag "Appeler Rado" 600)
        (should-not tadidy--tour)
        (tadidy--tour-next (current-buffer))
        (should (equal '((tadidy-tour-done . t)) saved))
        (should (string-prefix-p "Visite terminée" (tadidy-test--toast)))
        ;; The help panel shows it again; Escape ends it.
        (setq saved nil)
        (tadidy-help)
        (tadidy-test--press 'tour)
        (should (= 4 (length tadidy--tour)))
        (should (eq 'tadidy-escape (key-binding (kbd "<escape>"))))
        (tadidy-escape)
        (should-not tadidy--tour)
        (should (equal '((tadidy-tour-done . t)) saved))))))

;;;; Files changed out of Emacs

(ert-deftest tadidy-panel-test-file-watch ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (buf (find-buffer-visiting file)))
      ;; Each file has a watch.
      (should (assoc file tadidy--file-watches))
      (let ((desc (cdr (assoc file tadidy--file-watches)))
            (later (lambda (old new)
                     ;; A change on the disk, with a newer time than the buffer.
                     (with-temp-file file
                       (insert-file-contents file)
                       (goto-char (point-min))
                       (search-forward old)
                       (replace-match new t t))
                     (set-file-times file (time-add (current-time) 10)))))
        ;; A save of Tadidy is not a change: no revert, no toast.
        (tadidy--done (tadidy-test--node-of "Envoyer devis client"))
        (rary-hide-toast)
        (tadidy--file-event (list desc 'changed file))
        (should (timerp tadidy--file-timer))
        (tadidy--files-changed)
        (should-not (tadidy-test--toast))
        ;; The buffer has no change: it reverts, the day draws again.
        (funcall later "Lire RFC" "Lire la RFC 9110")
        (tadidy--file-event (list desc 'changed file))
        (tadidy--files-changed)
        (should (tadidy-test--node-of "Lire la RFC 9110"))
        (should (string-search "Lire la RFC 9110" (with-current-buffer buf (buffer-string))))
        ;; The buffer has changes: they stay, a toast tells.
        (with-current-buffer buf
          (goto-char (point-max))
          (insert "\n* Note\n"))
        (funcall later "Lire la RFC 9110" "Lire RFC")
        (tadidy--file-event (list desc 'changed file))
        (tadidy--files-changed)
        (should (equal "fixture.org modifié hors d'Emacs" (tadidy-test--toast)))
        (should (string-search "* Note" (with-current-buffer buf (buffer-string))))
        (with-current-buffer buf
          (set-buffer-modified-p nil)))
      ;; The watches go with the game buffer.
      (kill-buffer)
      (should-not tadidy--file-watches))))

;;;; Menus and toasts under a panel

(ert-deftest tadidy-panel-test-menu-click ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (click (lambda (key value)
                   (let ((this-command 'rary-panel-click))
                     (tadidy-test--set key value)))))
      ;; The arrows select a row: nothing runs.
      (tadidy--menu (list 'node (tadidy-test--node-of "Lire RFC") 'body) 0 0)
      (let ((this-command 'rary-panel-down))
        (tadidy-test--set 'do 'done))
      (should (rary-panel))
      (should-not (plist-get (tadidy--item (tadidy-test--node-of "Lire RFC")) :done))
      ;; RET in the panel runs the selected row.
      (should (eq 'tadidy-menu-run (key-binding (kbd "RET"))))
      (tadidy-menu-run)
      (should-not (rary-panel))
      (should (plist-get (tadidy--item (tadidy-test--node-of "Lire RFC")) :done))
      ;; A click on a row runs it at once, and the panel closes.
      (tadidy--menu (list 'node (tadidy-test--node-of "Appeler Rado") 'body) 0 0)
      (funcall click 'do 'done)
      (should-not (rary-panel))
      (should (plist-get (tadidy--item (tadidy-test--node-of "Appeler Rado")) :done))
      ;; On a done entry, the row is Rouvrir: a click opens the entry again.
      (tadidy--menu (list 'node (tadidy-test--node-of "Appeler Rado") 'body) 0 0)
      (funcall click 'do 'done)
      (should-not (rary-panel))
      (should-not (plist-get (tadidy--item (tadidy-test--node-of "Appeler Rado")) :done))
      ;; A click on a size or a mark applies it at once.
      (tadidy--menu (list 'node (tadidy-test--node-of "Déjeuner") 'body) 0 0)
      (funcall click 'size 1.4)
      (should-not (rary-panel))
      (should (= 1.4 (plist-get (tadidy--item (tadidy-test--node-of "Déjeuner")) :scale)))
      (tadidy--menu (list 'node (tadidy-test--node-of "Déjeuner") 'body) 0 0)
      (funcall click 'mark 'star)
      (should (eq 'star (plist-get (tadidy--item (tadidy-test--node-of "Déjeuner")) :mark)))
      ;; RET in another panel is the RET of rary.
      (tadidy-help)
      (should (eq 'rary-panel-accept (key-binding (kbd "RET"))))
      (rary-hide-panel))))

(ert-deftest tadidy-panel-test-toast-under-panel ()
  (tadidy-test--with-game
    (let ((inhibit-message t))
      ;; A panel hides the toast that shows.
      (tadidy--done (tadidy-test--node-of "Lire RFC"))
      (should (tadidy-test--toast))
      (tadidy-help)
      (should-not (tadidy-test--toast))
      ;; While a panel shows, no toast: the text goes to the echo area.
      (tadidy-refuse-edit)
      (should-not (tadidy-test--toast))
      (should (string-search "Tadidy modifie Org par ses verbes"
                             (with-current-buffer (messages-buffer) (buffer-string))))
      (rary-hide-panel)
      ;; At the close of the panel, the toast of the tour comes back.
      (tadidy-tour)
      (tadidy-help)
      (should-not (tadidy-test--toast))
      (rary-hide-panel)
      (should-not rary-panel--mode)
      (should (string-prefix-p "Visite 1/4" (tadidy-test--toast)))
      (setq tadidy--tour nil))))

(provide 'tadidy-panel-test)
;;; tadidy-panel-test.el ends here
