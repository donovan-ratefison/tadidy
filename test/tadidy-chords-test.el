;;; tadidy-chords-test.el --- Tests of the Org keys in the game  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the Org keys of the boards: the keys of the Org
;; commands run the commands of Tadidy, except the keys that Tadidy
;; takes (see `tadidy--org-keys-set').  Run with "make test", after
;; test/tadidy-test.el and test/tadidy-rooms-test.el: the tests use
;; their macros on the fixture.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)
(require 'tadidy-month)

(declare-function rary-core-render "rary-core" (board canvas width height view-x view-y zoom))

(defun tadidy-chords-test--select (title)
  "Select the item TITLE and return its node ID."
  (let ((id (tadidy-test--node-of title))
        (tadidy--quiet t))
    (rary-select (list id))
    id))

(defun tadidy-chords-test--echo ()
  "Return the last line of the buffer *Messages*."
  (with-current-buffer (messages-buffer)
    (save-excursion
      (goto-char (point-max))
      (skip-chars-backward "\n")
      (buffer-substring-no-properties (line-beginning-position) (point)))))

(defun tadidy-chords-test--org-key (key)
  "Return the entry (KEY COMMAND ORG SET) of `tadidy--org-keys' for KEY, a key text."
  (assoc (key-parse key) tadidy--org-keys))

(ert-deftest tadidy-chords-test-done-and-echo ()
  (tadidy-test--with-game
    (let ((inhibit-message t))
      ;; C-c C-t marks done, as t; the echo tells that it works as in Org.
      (should (eq 'tadidy-org-key (key-binding (kbd "C-c C-t"))))
      (let ((id (tadidy-chords-test--select "Lire RFC")))
        (execute-kbd-macro (kbd "C-c C-t"))
        (should (plist-get (tadidy--item id) :done)))
      (should (equal "C-c C-t : comme dans Org" (tadidy-chords-test--echo)))
      (tadidy-undo)
      ;; The short key gives the Org key, which works here too.
      (tadidy-chords-test--select "Lire RFC")
      (execute-kbd-macro "t")
      (should (equal "Fait. Dans Org : C-c C-t (marche aussi ici)" (tadidy-chords-test--echo)))
      ;; The tip of a button follows the same rule.
      (should (equal "Replanifier · Dans Org : C-c C-s (marche aussi ici)"
                     (tadidy--tip "Replanifier" nil "\\<org-mode-map>\\[org-schedule]")))
      ;; An Org key that is the key of Tadidy needs no word.
      (should (eq 'same (nth 3 (tadidy-chords-test--org-key "j"))))
      (should (equal "Aller à un jour (j) · Dans Org : j dans l'agenda"
                     (tadidy--tip "Aller à un jour" 'tadidy-goto-date
                                  "\\<org-agenda-mode-map>\\[org-agenda-goto-date] dans l'agenda"))))))

(ert-deftest tadidy-chords-test-schedule-and-deadline ()
  (tadidy-test--with-game
    (let ((inhibit-message t))
      (tadidy-chords-test--select "Lire RFC")
      (execute-kbd-macro (kbd "C-c C-s"))
      (should (equal "Replanifier « Lire RFC »" (plist-get (rary-panel) :title)))
      (rary-hide-panel)
      ;; C-c C-d gives the entry a DEADLINE on the date of the panel.
      (let ((id (tadidy-chords-test--select "Lire RFC")))
        (execute-kbd-macro (kbd "C-c C-d"))
        (should (equal "Échéance de « Lire RFC »" (plist-get (rary-panel) :title)))
        (tadidy-test--set 'pick 'tomorrow)
        (tadidy-test--press 'ok)
        (should (string-match-p "^DEADLINE: <"
                                (org-with-point-at (plist-get (tadidy--item id) :marker)
                                  (forward-line 1)
                                  (buffer-substring (point) (line-end-position)))))))))

(ert-deftest tadidy-chords-test-user-key-and-conflict ()
  ;; A key that the user gives to an Org command before the start works.
  (keymap-set org-mode-map "C-c x" #'org-todo)
  (unwind-protect
      (tadidy-test--with-game
        (should (eq 'tadidy-org-key (key-binding (kbd "C-c x"))))
        (should (equal '(tadidy-done org-todo t) (cdr (tadidy-chords-test--org-key "C-c x"))))
        ;; r relit l'agenda in Org, but r is the ritual of Tadidy: a conflict.
        (should (eq 'tadidy-ritual (key-binding "r")))
        (should (equal '(tadidy-refresh org-agenda-redo nil) (cdr (tadidy-chords-test--org-key "r"))))
        (should-not (tadidy--org-key-set-p "r"))
        ;; A refused key of rary is free: C-c C-o opens the link.
        (should (eq 'tadidy-org-key (key-binding (kbd "C-c C-o"))))
        (tadidy-chords-test--select "Lire RFC")
        (let ((inhibit-message t))
          (execute-kbd-macro (kbd "C-c C-o")))
        (should (equal "Cette entrée n'a pas de lien" (tadidy-test--toast)))
        ;; While a panel shows, the Org keys do nothing.
        (tadidy-help)
        (should (eq 'ignore (key-binding (kbd "C-c C-t"))))
        (rary-hide-panel))
    (keymap-unset org-mode-map "C-c x" t)))

(ert-deftest tadidy-chords-test-help ()
  (tadidy-test--with-game
    (tadidy-help)
    (let ((rows (apply #'append (mapcar (lambda (i) (plist-get i :rows)) (tadidy-test--items)))))
      ;; The short key, and the Org key that works here too.
      (should (member '("t" . "marquer fait, rouvrir · Org : C-c C-t") rows))
      (should (member '("C-c C-s" . "replanifier · Org") rows))
      (should (member '("g" . "relire Org · Org : g") rows)))
    ;; The Org key that Tadidy takes: dim, « Org seulement ».
    (should (member '(:type text :face dim :text "Org seulement : r (relire Org)") (tadidy-test--items)))
    (should (equal "Les touches Org marchent aussi ici" (plist-get (rary-panel) :footer)))
    ;; No scroll in a canvas of 1600 x 1000.
    (when (fboundp 'rary-core-render)
      (rary-core-render rary--board (list 'image :type 'canvas :id 'tadidy-chords-test
                                          :data-width 1600 :data-height 1000)
                        1600 1000 0 0 1)
      (should (= 0 (nth 1 (rary-panel--body)))))
    (rary-hide-panel))
  ;; The month: r is free there, it reads the month again.
  (tadidy-test--with-game
    (with-current-buffer (tadidy-month tadidy-test--date)
      (unwind-protect
          (progn
            (should (eq 'tadidy-org-key (key-binding "r")))
            (tadidy-month-help)
            (should (member '("g" . "relire le mois · Org : r")
                            (apply #'append (mapcar (lambda (i) (plist-get i :rows)) (tadidy-test--items)))))
            (rary-hide-panel))
        (kill-buffer)))))

(ert-deftest tadidy-chords-test-workshop-move ()
  (tadidy-rooms-test--with-game
    (tadidy-rooms-test--enter-workshop)
    (should (equal '("Sauvegarde" "Schéma" "Bascule") (tadidy-rooms-test--floors)))
    ;; M-<up> takes the floor one floor up, M-<down> one floor down.
    (tadidy-chords-test--select "Sauvegarde")
    (execute-kbd-macro (kbd "M-<up>"))
    (should (equal '("Schéma" "Sauvegarde" "Bascule") (tadidy-rooms-test--floors)))
    (tadidy-chords-test--select "Sauvegarde")
    (execute-kbd-macro (kbd "M-<down>"))
    (should (equal '("Sauvegarde" "Schéma" "Bascule") (tadidy-rooms-test--floors)))
    ;; The floor at the bottom stays.
    (tadidy-chords-test--select "Sauvegarde")
    (should-error (tadidy-move-down) :type 'user-error)
    ;; C-c C-c toggles the check box.
    (tadidy-chords-test--select "Prévenir l'équipe")
    (execute-kbd-macro (kbd "C-c C-c"))
    (should (string-match-p "^- \\[X\\] Prévenir l'équipe" (tadidy-rooms-test--org)))))

(ert-deftest tadidy-chords-test-palace ()
  (tadidy-rooms2-test--with-room "palais.org" tadidy-rooms2-test--palace
    (tadidy-rooms2-test--enter room 'palace)
    (should (equal '("Clé de la cave" "Lettre" "Livre rouge") (tadidy-rooms2-test--objects)))
    ;; M-<up>: the object goes before the object before it, in the walk.
    (tadidy-chords-test--select "Lettre")
    (execute-kbd-macro (kbd "M-<up>"))
    (should (equal '("Lettre" "Clé de la cave" "Livre rouge") (tadidy-rooms2-test--objects)))
    ;; C-c C-w: a menu of the other rooms; the object goes to the room.
    (tadidy-chords-test--select "Lettre")
    (execute-kbd-macro (kbd "C-c C-w"))
    (should (equal '("Bibliothèque" "Grenier") (tadidy-test--labels 'do)))
    (tadidy-test--press 'run 'do 1)
    (should (equal '("Clé de la cave" "Livre rouge" "Lettre") (tadidy-rooms2-test--objects)))
    (should (string-match-p "^\\* Grenier\n\\*\\* Lettre\n" (tadidy-rooms2-test--text room)))
    ;; On the road, the keys of the places only tell it.
    (tadidy-escape)
    (tadidy-chords-test--select "Lire RFC")
    (should-error (tadidy-refile) :type 'user-error)))

(provide 'tadidy-chords-test)
;;; tadidy-chords-test.el ends here
