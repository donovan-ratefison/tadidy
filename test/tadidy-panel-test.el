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
         ;; The next Friday, or today on a Friday.
         (friday (funcall in (mod (- 5 (calendar-day-of-week (calendar-current-date))) 7))))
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
        (should (string-search "Jeudi 8 octobre 2026" (plist-get (tadidy-test--item 'text) :detail)))
        ;; A quick date: the detail shows it.
        (tadidy-test--set 'pick 'monday)
        (should (string-search "Lundi 7 décembre 2026" (plist-get (tadidy-test--item 'text) :detail)))
        ;; A text: the quick date goes, the detail shows the date of the text.
        (tadidy-test--set 'text "2027-01-15")
        (should-not (plist-get (tadidy-test--item 'pick) :value))
        (should (string-search "Vendredi 15 janvier 2027" (plist-get (tadidy-test--item 'text) :detail)))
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
            (should (member '(:type keys :rows (("RET" . "ouvrir le jour dans le jeu")))
                            (tadidy-test--items)))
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

(provide 'tadidy-panel-test)
;;; tadidy-panel-test.el ends here
