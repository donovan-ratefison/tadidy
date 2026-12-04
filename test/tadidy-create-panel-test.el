;;; tadidy-create-panel-test.el --- Tests of the panel « Créer »  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the panel « Créer »: its tiles, a task, a project (a
;; world of the template `projet' with its entry of the day), the
;; errors of the field Nom, the tiles Importer and Autre…, the button
;; « Nouvelle quête… » of the quests, the key n and the toolbar
;; buttons `capture' and `quests'.  Run with "make test", after
;; test/tadidy-test.el, test/tadidy-rooms-test.el and
;; test/tadidy-rooms2-test.el: the tests use their macros.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)
(require 'tadidy-month)

(defun tadidy-create-panel-test--text (file)
  "Return the text of FILE on the disk."
  (with-temp-buffer
    (insert-file-contents file)
    (buffer-string)))

(defun tadidy-create-panel-test--kill (file)
  "Kill the buffer of FILE, when there is one."
  (when-let* ((buf (find-buffer-visiting file)))
    (kill-buffer buf)))

(ert-deftest tadidy-create-panel-test-tiles ()
  (tadidy-rooms-test--with-game
    (tadidy--create-panel)
    (should (equal "Créer" (plist-get (rary-panel) :title)))
    (should-not (plist-get (rary-panel) :subtitle))
    (should-not (plist-get (rary-panel) :footer))
    (should (= 480 (plist-get (rary-panel) :width)))
    (should (eq 'name (plist-get (rary-panel) :focus)))
    ;; Seven tiles, each with its drawing menu-KIND.
    (should (equal '("Tâche" "Projet" "Article" "Présentation" "Palais" "Importer" "Autre…")
                   (tadidy-test--labels 'kind)))
    (should (equal '(task project article presentation palace import other)
                   (mapcar (lambda (o) (plist-get o :value)) (plist-get (tadidy-test--item 'kind) :options))))
    (should (equal '("menu-task" "menu-project" "menu-article" "menu-presentation" "menu-palace"
                     "menu-import" "menu-other")
                   (mapcar (lambda (o) (file-name-base (plist-get o :image)))
                           (plist-get (tadidy-test--item 'kind) :options))))
    (should (eq 'task (plist-get (tadidy-test--item 'kind) :value)))
    (should (equal '(("Annuler" . "Échap") ("Créer" . "RET"))
                   (mapcar (lambda (b) (cons (plist-get b :label) (plist-get b :hint)))
                           (plist-get (rary-panel) :buttons))))
    (should (equal "Appeler le garage" (plist-get (tadidy-test--item 'name) :placeholder)))
    (should (plist-get (tadidy-test--item 'name) :submit))
    ;; A new tile: its example, and the text of the user stays.
    (tadidy-test--set 'name "Mon site" 'kind 'project)
    (should (eq 'project (plist-get (tadidy-test--item 'kind) :value)))
    (should (equal "Lancer le site" (plist-get (tadidy-test--item 'name) :placeholder)))
    (should (equal "Mon site" (plist-get (tadidy-test--item 'name) :value)))
    (pcase-dolist (`(,kind ,text) '((article "Pourquoi Org") (presentation "Bilan du trimestre")
                                    (palace "Capitales d'Europe")))
      (tadidy-test--set 'kind kind)
      (should (equal text (plist-get (tadidy-test--item 'name) :placeholder))))
    (rary-hide-panel)
    ;; KIND gives the tile.
    (tadidy--create-panel 'project)
    (should (eq 'project (plist-get (tadidy-test--item 'kind) :value)))
    (rary-hide-panel)))

(ert-deftest tadidy-create-panel-test-task ()
  (tadidy-rooms-test--with-game
    (tadidy--create-panel nil 630 (list 10 8 2026))
    (tadidy-test--press 'create 'name "  Appeler le garage ")
    ;; An entry at once, with no capture buffer.
    (should-not (rary-panel))
    (should (string-match-p "^\\* TODO Appeler le garage\nSCHEDULED: <2026-10-08 [^ >]+ 10:30>\n"
                            (tadidy-rooms-test--org)))
    (should (equal "Créée : Appeler le garage" (tadidy-test--toast)))
    (should (tadidy-rooms-test--item "Appeler le garage"))))

(ert-deftest tadidy-create-panel-test-project ()
  (tadidy-rooms-test--with-game
    (let ((room (expand-file-name "lancer-le-site.org" tadidy-rooms-directory)))
      ;; On the road, with no date: the day and the time of the player.
      (tadidy--create-panel 'project)
      (tadidy-test--press 'create 'name "Lancer le site")
      (should (string-prefix-p
               (concat "#+TITLE: Lancer le site\n#+TADIDY_ROOM: world\n"
                       "* TODO Définir le but\n:PROPERTIES:\n:TADIDY_X: 250\n:TADIDY_Y: 0\n"
                       ":TADIDY_ASSET: palace-obj-cle\n:END:\n")
               (tadidy-create-panel-test--text room)))
      (should (equal '("* TODO Définir le but" "* TODO Première étape" "* TODO Livrer")
                     (seq-filter (lambda (line) (string-prefix-p "* " line))
                                 (split-string (tadidy-create-panel-test--text room) "\n"))))
      ;; The entry of the day opens the world: the herald of the quest is on the road.
      (should (string-match-p (concat "^\\* Lancer le site\nSCHEDULED: <2026-10-08 [^>]+>\n"
                                      ":PROPERTIES:\n:TADIDY_ROOM: lancer-le-site.org\n:END:\n")
                              (tadidy-rooms-test--org)))
      ;; The player is in the world, with its three tasks as objects, and a hint.
      (should (tadidy--in-world-p))
      (should (equal '("Définir le but" "Première étape" "Livrer") (tadidy-rooms2-test--objects)))
      (should (equal "Clic sur un objet : écrire sa section" (tadidy-test--toast)))
      ;; A done task is a complete object.
      (with-current-buffer (find-buffer-visiting room)
        (goto-char (point-min))
        (search-forward "TODO Définir")
        (replace-match "DONE Définir")
        (should (equal '(t nil nil)
                       (mapcar (lambda (o) (plist-get o :complete))
                               (plist-get (car (tadidy--palace-rooms (current-buffer) "Lancer le site"))
                                          :objects))))
        (set-buffer-modified-p nil))
      (tadidy--to-road)
      (should (tadidy--use (tadidy-rooms-test--item "Lancer le site")))
      (should (tadidy--in-world-p))
      (tadidy--to-road)
      (tadidy-create-panel-test--kill room)
      ;; Palais: a memory palace, with no hint.
      (rary-hide-toast)
      (tadidy--create-panel 'palace 630 (list 10 8 2026))
      (tadidy-test--press 'create 'name "Capitales")
      (let ((palace (expand-file-name "capitales.org" tadidy-rooms-directory)))
        (should (string-prefix-p "#+TITLE: Capitales\n#+TADIDY_ROOM: palace\n"
                                 (tadidy-create-panel-test--text palace)))
        (should (eq 'palace (plist-get (car tadidy--places) :kind)))
        (should-not (tadidy--in-world-p))
        (should-not (equal "Clic sur un objet : écrire sa section" (tadidy-test--toast)))
        (tadidy--to-road)
        (tadidy-create-panel-test--kill palace)))))

(ert-deftest tadidy-create-panel-test-sewer ()
  (tadidy-rooms-test--with-game
    (let ((before (tadidy-rooms-test--org))
          (room (expand-file-name "pourquoi-org.org" tadidy-rooms-directory)))
      ;; In the sewer: the room only, no entry.
      (tadidy--enter (list :kind 'sewer))
      (tadidy-create)
      (should (equal "Créer" (plist-get (rary-panel) :title)))
      (tadidy-test--press 'create 'kind 'article 'name "Pourquoi Org")
      (should (string-prefix-p "#+TITLE: Pourquoi Org\n#+TADIDY_ROOM: world\n* Accroche\n"
                               (tadidy-create-panel-test--text room)))
      (should (equal before (tadidy-rooms-test--org)))
      (should (tadidy--in-world-p))
      (should (equal "Clic sur un objet : écrire sa section" (tadidy-test--toast)))
      (tadidy--to-road)
      (tadidy-create-panel-test--kill room))))

(ert-deftest tadidy-create-panel-test-errors ()
  (tadidy-rooms-test--with-game
    (let ((before (tadidy-rooms-test--org)))
      ;; An empty name: the error under the field, and nothing is made.
      (dolist (kind '(task project palace))
        (tadidy--create-panel kind)
        (tadidy-test--press 'create 'name "   ")
        (should (equal "Créer" (plist-get (rary-panel) :title)))
        (should (equal "Écrivez un nom" (plist-get (tadidy-test--item 'name) :error)))
        (should (eq kind (plist-get (tadidy-test--item 'kind) :value)))
        (rary-hide-panel))
      (should (equal before (tadidy-rooms-test--org)))
      (should-not (file-exists-p tadidy-rooms-directory))
      ;; A room file that is already there.
      (make-directory tadidy-rooms-directory t)
      (write-region "#+TITLE: Atlas\n" nil (expand-file-name "atlas.org" tadidy-rooms-directory))
      (tadidy--create-panel 'project)
      (tadidy-test--press 'create 'name "Atlas")
      (should (equal "Une salle porte déjà ce nom" (plist-get (tadidy-test--item 'name) :error)))
      (should (equal "Atlas" (plist-get (tadidy-test--item 'name) :value)))
      (rary-hide-panel)
      (should (equal before (tadidy-rooms-test--org))))))

(ert-deftest tadidy-create-panel-test-import-other ()
  (tadidy-rooms-test--with-game
    (let ((imported 0))
      (cl-letf (((symbol-function 'tadidy--world-import) (lambda () (cl-incf imported))))
        ;; A click on Importer: no name, the panel closes.
        (tadidy--create-panel)
        (let ((this-command 'rary-panel-click))
          (tadidy-test--set 'kind 'import))
        (should-not (rary-panel))
        (should (= 1 imported))
        ;; The arrows only select; Créer then imports.
        (tadidy--create-panel)
        (tadidy-test--set 'kind 'import)
        (should (rary-panel))
        (tadidy-test--press 'create)
        (should (= 2 imported))))
    ;; A click on Autre…: the panel « Nouvelle salle », with the date.
    (tadidy--create-panel nil 630 (list 10 8 2026))
    (let ((this-command 'rary-panel-click))
      (tadidy-test--set 'kind 'other))
    (should (equal "Nouvelle salle" (plist-get (rary-panel) :title)))
    (should (equal '("Palais de mémoire" "Quartier de projet" "Monde") (tadidy-test--labels 'kind)))
    (tadidy-test--press 'create 'name "Grenier" 'kind 'district)
    (should (string-match-p (concat "^\\* Grenier\nSCHEDULED: <2026-10-08 [^ >]+ 10:30>\n"
                                    ":PROPERTIES:\n:TADIDY_ROOM: grenier.org\n")
                            (tadidy-rooms-test--org)))
    (tadidy--to-road)
    (tadidy-create-panel-test--kill (expand-file-name "grenier.org" tadidy-rooms-directory))))

(ert-deftest tadidy-create-panel-test-quests ()
  (tadidy-rooms-test--with-game
    ;; With a world: the rows and the button « Nouvelle quête… ».
    (make-directory tadidy-rooms-directory t)
    (write-region "#+TITLE: Atlas\n#+TADIDY_ROOM: world\n* Un\n" nil
                  (expand-file-name "atlas.org" tadidy-rooms-directory))
    (tadidy-quests)
    (should (equal '("Atlas") (tadidy-test--labels 'do)))
    (should (equal '(("Nouvelle quête…" . "n"))
                   (mapcar (lambda (b) (cons (plist-get b :label) (plist-get b :hint)))
                           (plist-get (rary-panel) :buttons))))
    (tadidy-test--press 'new)
    (should (equal "Créer" (plist-get (rary-panel) :title)))
    (should (eq 'project (plist-get (tadidy-test--item 'kind) :value)))
    (rary-hide-panel)
    ;; A cancel does nothing.
    (tadidy-quests)
    (tadidy-test--press 'cancel)
    (should-not (rary-panel))
    (should-not tadidy--places)))

(ert-deftest tadidy-create-panel-test-keys ()
  (tadidy-rooms-test--with-game
    (should (eq 'tadidy-create (key-binding (kbd "n"))))
    (should (eq 'tadidy-capture (key-binding (kbd "c"))))
    (should (eq 'tadidy-month-next-month (keymap-lookup tadidy-month-mode-map "n")))
    (tadidy-create)
    (should (equal "Créer" (plist-get (rary-panel) :title)))
    (rary-hide-panel)
    ;; In the palace, n makes an object, as c.
    (cl-letf (((symbol-function 'tadidy-capture) (lambda () (interactive) 'capture)))
      (let ((tadidy--places (list (list :kind 'palace))))
        (should (eq 'capture (tadidy-create)))))
    ;; The week view ignores it.
    (tadidy-week)
    (should (eq 'tadidy-week-ignore (command-remapping 'tadidy-create)))
    (tadidy-week)
    (should-not tadidy--week)))

(ert-deftest tadidy-create-panel-test-toolbar ()
  (tadidy-rooms-test--with-game
    (let ((button (lambda (key) (seq-find (lambda (b) (eq key (plist-get b :key))) (cadr (rary-toolbar))))))
      (should (string-prefix-p "Créer (n) · Dans Org : " (plist-get (funcall button 'capture) :tip)))
      (should (equal "tb-capture" (file-name-base (plist-get (funcall button 'capture) :icon))))
      (should (equal "Quêtes (Q)" (plist-get (funcall button 'quests) :tip)))
      (should (file-exists-p (plist-get (funcall button 'quests) :icon)))
      (tadidy--toolbar-click 'capture)
      (should (equal "Créer" (plist-get (rary-panel) :title)))
      (rary-hide-panel)
      (tadidy--toolbar-click 'quests)
      (should (equal "Quêtes" (plist-get (rary-panel) :title)))
      (should (equal "Aucune quête" (plist-get (car (tadidy-test--items)) :text)))
      (rary-hide-panel))))

(provide 'tadidy-create-panel-test)
;;; tadidy-create-panel-test.el ends here
