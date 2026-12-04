;;; tadidy-create-panel-test.el --- Tests of the panel « Créer »  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the panel « Créer »: its tiles in one panel, a task,
;; a project (a world of the template « Trois étapes » with its entry
;; of the day), the free sections and the templates of a world, the
;; errors of the field Nom, the tile Importer and its field Fichier,
;; the switch Salle secrète, the panel « Nouvelle section » of a
;; world, the templates of the user, the button « Nouvelle quête… » of
;; the quests, the key n and the toolbar buttons `capture' and
;; `quests'.  Run with "make test", after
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

(defun tadidy-create-panel-test--headings (file)
  "Return the headings of level 1 of FILE on the disk."
  (seq-filter (lambda (line) (string-prefix-p "* " line))
              (split-string (tadidy-create-panel-test--text file) "\n")))

(ert-deftest tadidy-create-panel-test-tiles ()
  (tadidy-rooms-test--with-game
    (tadidy--create-panel)
    (should (equal "Créer" (plist-get (rary-panel) :title)))
    (should-not (plist-get (rary-panel) :subtitle))
    (should-not (plist-get (rary-panel) :footer))
    (should (= 560 (plist-get (rary-panel) :width)))
    (should (eq 'name (plist-get (rary-panel) :focus)))
    ;; Seven tiles, each with its drawing.
    (should (equal '("Tâche" "Projet" "Article" "Présentation" "Palais" "Quartier" "Importer")
                   (tadidy-test--labels 'kind)))
    (should (equal '(task project article presentation palace district import)
                   (mapcar (lambda (o) (plist-get o :value)) (plist-get (tadidy-test--item 'kind) :options))))
    (should (equal '("menu-task" "menu-project" "menu-article" "menu-presentation" "menu-palace"
                     "menu-new-room" "menu-import")
                   (mapcar (lambda (o) (file-name-base (plist-get o :image)))
                           (plist-get (tadidy-test--item 'kind) :options))))
    (should (eq 'task (plist-get (tadidy-test--item 'kind) :value)))
    (should (equal '(("Annuler" . "Échap") ("Créer" . "RET"))
                   (mapcar (lambda (b) (cons (plist-get b :label) (plist-get b :hint)))
                           (plist-get (rary-panel) :buttons))))
    (should (equal "Appeler le garage" (plist-get (tadidy-test--item 'name) :placeholder)))
    (should (plist-get (tadidy-test--item 'name) :submit))
    ;; A task: the field Nom only.
    (should-not (tadidy-test--item 'sections))
    (should-not (tadidy-test--item 'template))
    (should-not (tadidy-test--item 'secret))
    ;; A new tile: its example, and the text of the user stays.
    (tadidy-test--set 'name "Mon site" 'kind 'project)
    (should (eq 'project (plist-get (tadidy-test--item 'kind) :value)))
    (should (equal "Lancer le site" (plist-get (tadidy-test--item 'name) :placeholder)))
    (should (equal "Mon site" (plist-get (tadidy-test--item 'name) :value)))
    ;; A project: Étapes, the chips Modèle and the switch Salle secrète.
    (should (equal "Étapes" (plist-get (tadidy-test--item 'sections) :label)))
    (should (equal "Maquette, Développement, Mise en ligne" (plist-get (tadidy-test--item 'sections) :placeholder)))
    (should (equal '("Libre" "Trois étapes") (tadidy-test--labels 'template)))
    (should (equal "Libre" (plist-get (tadidy-test--item 'template) :value)))
    (should (tadidy-test--item 'secret))
    (tadidy-test--set 'kind 'article)
    (should (equal "Sections" (plist-get (tadidy-test--item 'sections) :label)))
    (should (equal "Introduction, Méthode, Conclusion" (plist-get (tadidy-test--item 'sections) :placeholder)))
    (should (equal '("Libre" "Classique" "Récit") (tadidy-test--labels 'template)))
    (tadidy-test--set 'kind 'presentation)
    (should (equal '("Libre" "SCQA" "Récit") (tadidy-test--labels 'template)))
    ;; A palace and a district: Nom and Salle secrète, no section.
    (dolist (kind '(palace district))
      (tadidy-test--set 'kind kind)
      (should (tadidy-test--item 'secret))
      (should-not (tadidy-test--item 'sections)))
    (pcase-dolist (`(,kind ,text) '((article "Pourquoi Org") (presentation "Bilan du trimestre")
                                    (palace "Capitales d'Europe") (district "Rénovation")))
      (tadidy-test--set 'kind kind)
      (should (equal text (plist-get (tadidy-test--item 'name) :placeholder))))
    (rary-hide-panel)
    ;; KIND gives the tile.
    (tadidy--create-panel 'project)
    (should (eq 'project (plist-get (tadidy-test--item 'kind) :value)))
    (rary-hide-panel)))

(ert-deftest tadidy-create-panel-test-one-panel ()
  (tadidy-rooms-test--with-game
    (let ((org-directory dir))
      ;; A click on each tile changes the fields in the same panel.
      (tadidy--create-panel)
      (tadidy-test--set 'name "Atlas")
      (dolist (kind '(project article presentation palace district import task))
        (let ((this-command 'rary-panel-click))
          (tadidy-test--set 'kind kind))
        (should (rary-panel))
        (should (equal "Créer" (plist-get (rary-panel) :title)))
        (should (eq kind (plist-get (tadidy-test--item 'kind) :value)))
        (unless (eq kind 'import)
          (should (equal "Atlas" (plist-get (tadidy-test--item 'name) :value)))))
      (rary-hide-panel))))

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
      (tadidy-test--set 'template "Trois étapes")
      (should (equal "Définir le but, Première étape, Livrer" (plist-get (tadidy-test--item 'sections) :value)))
      (tadidy-test--press 'create 'name "Lancer le site")
      (should (string-prefix-p
               (concat "#+TITLE: Lancer le site\n#+TADIDY_ROOM: world\n#+TADIDY_KIND: project\n"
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
      (tadidy-test--set 'kind 'article 'template "Classique")
      (tadidy-test--press 'create 'name "Pourquoi Org")
      (should (string-prefix-p "#+TITLE: Pourquoi Org\n#+TADIDY_ROOM: world\n#+TADIDY_KIND: article\n* Accroche\n"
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

(ert-deftest tadidy-create-panel-test-import ()
  (tadidy-rooms-test--with-game
    (let* ((org-directory (expand-file-name "org/" dir))
           (deep (expand-file-name "a/b/c/d/loin.org" org-directory))
           (outside (expand-file-name "a/dehors.org" org-directory)))
      (make-directory (file-name-directory deep) t)
      (write-region "#+TITLE: Loin\n* Un\n" nil deep)
      (write-region "#+TITLE: Dehors\n* Un\n" nil outside)
      (tadidy--create-panel 'import)
      ;; The field Fichier, with the known Org files, and the button Importer.
      (should (equal "Créer" (plist-get (rary-panel) :title)))
      (should-not (tadidy-test--item 'name))
      (should (eq 'file (plist-get (rary-panel) :focus)))
      (should (equal '(("Annuler" . "Échap") ("Importer" . "RET"))
                     (mapcar (lambda (b) (cons (plist-get b :label) (plist-get b :hint)))
                             (plist-get (rary-panel) :buttons))))
      (let ((completions (plist-get (tadidy-test--item 'file) :completions)))
        (should (member (abbreviate-file-name file) completions))
        (should (member (abbreviate-file-name outside) completions))
        ;; Not too deep in `org-directory'.
        (should-not (member (abbreviate-file-name deep) completions))
        (should (equal completions (seq-uniq completions))))
      (tadidy-test--press 'create 'file (abbreviate-file-name outside))
      (should (tadidy--in-world-p))
      (should (equal "Dehors" (plist-get (car tadidy--places) :title)))
      (should (tadidy--world-file-p outside))
      (tadidy--to-road)
      (tadidy-create-panel-test--kill outside))))

(ert-deftest tadidy-create-panel-test-import-errors ()
  (tadidy-rooms-test--with-game
    (let ((org-directory dir))
      (tadidy--create-panel 'import)
      (tadidy-test--press 'create 'file "  ")
      (should (equal "Créer" (plist-get (rary-panel) :title)))
      (should (eq 'import (plist-get (tadidy-test--item 'kind) :value)))
      (should (equal "Choisissez un fichier Org" (plist-get (tadidy-test--item 'file) :error)))
      (tadidy-test--press 'create 'file (expand-file-name "absent.org" dir))
      (should (equal "Fichier introuvable" (plist-get (tadidy-test--item 'file) :error)))
      (tadidy-test--press 'create 'file dir)
      (should (equal "Fichier introuvable" (plist-get (tadidy-test--item 'file) :error)))
      (rary-hide-panel)
      (should-not tadidy--places))))

(ert-deftest tadidy-create-panel-test-free-sections ()
  (tadidy-rooms-test--with-game
    (let ((room (expand-file-name "notes.org" tadidy-rooms-directory)))
      ;; Libre: the titles of the user, each with the next drawing.
      (tadidy--enter (list :kind 'sewer))
      (tadidy--create-panel 'article)
      (tadidy-test--press 'create 'name "Notes" 'sections " A, B ,, C ")
      (should (equal '("* A" "* B" "* C") (tadidy-create-panel-test--headings room)))
      (should (string-search (format "* B\n:PROPERTIES:\n:TADIDY_X: 500\n:TADIDY_Y: 0\n:TADIDY_ASSET: %s\n"
                                     (nth 1 tadidy--section-drawings))
                             (tadidy-create-panel-test--text room)))
      (should (equal '("A" "B" "C") (tadidy-rooms2-test--objects)))
      (should (equal "Clic sur un objet : écrire sa section" (tadidy-test--toast)))
      (tadidy--to-road)
      (tadidy-create-panel-test--kill room))))

(ert-deftest tadidy-create-panel-test-template-fills ()
  (tadidy-rooms-test--with-game
    (let ((classique "Accroche, Problème, Idée, Preuve, Exemple, Appel à l'action"))
      (tadidy--create-panel 'article)
      (should (equal "" (plist-get (tadidy-test--item 'sections) :value)))
      ;; A template fills the field; Libre clears it.
      (tadidy-test--set 'template "Classique")
      (should (equal classique (plist-get (tadidy-test--item 'sections) :value)))
      (tadidy-test--set 'template "Libre")
      (should (equal "" (plist-get (tadidy-test--item 'sections) :value)))
      ;; Libre keeps the titles that the user changed.
      (tadidy-test--set 'template "Classique" 'sections "Accroche, Ma partie")
      (tadidy-test--set 'template "Libre")
      (should (equal "Accroche, Ma partie" (plist-get (tadidy-test--item 'sections) :value)))
      ;; A tile without the template: Libre, and the field is clear.
      (tadidy-test--set 'template "Classique")
      (tadidy-test--set 'kind 'project)
      (should (equal "Libre" (plist-get (tadidy-test--item 'template) :value)))
      (should (equal "" (plist-get (tadidy-test--item 'sections) :value)))
      ;; Récit is in Article and in Présentation: it stays.
      (tadidy-test--set 'kind 'article 'template "Récit")
      (tadidy-test--set 'kind 'presentation)
      (should (equal "Récit" (plist-get (tadidy-test--item 'template) :value)))
      (should (equal "Avant, Déclencheur, Épreuve, Changement, Après"
                     (plist-get (tadidy-test--item 'sections) :value)))
      (rary-hide-panel))))

(ert-deftest tadidy-create-panel-test-project-todo ()
  (tadidy-rooms-test--with-game
    (let ((room (expand-file-name "site.org" tadidy-rooms-directory)))
      (tadidy--enter (list :kind 'sewer))
      (tadidy--create-panel 'project)
      (tadidy-test--press 'create 'name "Site" 'sections "Maquette, Développement")
      (should (equal '("* TODO Maquette" "* TODO Développement") (tadidy-create-panel-test--headings room)))
      ;; A new section of a project is a TODO too.
      (tadidy-capture)
      (setf (alist-get 'title rary-panel--values) "Mise en ligne")
      (rary-panel--press 'add)
      (should (equal '("* TODO Maquette" "* TODO Développement" "* TODO Mise en ligne")
                     (tadidy-create-panel-test--headings room)))
      (rary-hide-panel)
      (tadidy--to-road)
      (tadidy-create-panel-test--kill room))))

(ert-deftest tadidy-create-panel-test-new-sections ()
  (tadidy-rooms-test--with-game
    (let ((room (expand-file-name "vide.org" tadidy-rooms-directory)))
      ;; An empty world, and its toast.
      (tadidy--enter (list :kind 'sewer))
      (tadidy--create-panel 'article)
      (tadidy-test--press 'create 'name "Vide")
      (should-not (tadidy-create-panel-test--headings room))
      (should (tadidy--in-world-p))
      (should (equal "c : ajouter une section" (tadidy-test--toast)))
      (let ((before (tadidy-create-panel-test--text room))
            (add (lambda (title)
                   (setf (alist-get 'title rary-panel--values) title)
                   (rary-panel--press 'add))))
        ;; c: the short panel.
        (tadidy-capture)
        (should (equal "Nouvelle section" (plist-get (rary-panel) :title)))
        (should (eq 'title (plist-get (rary-panel) :focus)))
        (should (plist-get (tadidy-test--item 'title) :submit))
        (should (equal '(("Terminer" . "Échap") ("Ajouter" . "RET"))
                       (mapcar (lambda (b) (cons (plist-get b :label) (plist-get b :hint)))
                               (plist-get (rary-panel) :buttons))))
        ;; Ajouter has :stay: rary calls the callback with the panel open.
        (should (plist-get (seq-find (lambda (b) (eq 'add (plist-get b :key))) (plist-get (rary-panel) :buttons))
                           :stay))
        (funcall add "  ")
        (should (equal "Écrivez un titre" (plist-get (tadidy-test--item 'title) :error)))
        ;; Ajouter: the section, and the same panel with an empty field.
        (funcall add "Intro")
        (should (equal "Nouvelle section" (plist-get (rary-panel) :title)))
        (should (equal "" (alist-get 'title (rary-panel-values))))
        (should-not (plist-get (tadidy-test--item 'title) :error))
        (should (string-search "Section ajoutée : Intro" (with-current-buffer (messages-buffer) (buffer-string))))
        (funcall add "Fin")
        (should (rary-panel))
        (should (equal '("* Intro" "* Fin") (tadidy-create-panel-test--headings room)))
        (should (equal '("Intro" "Fin") (tadidy-rooms2-test--objects)))
        (should (equal '(250 500) (mapcar #'tadidy-world-test--x '("Intro" "Fin"))))
        (should (string-search (format "* Fin\n:PROPERTIES:\n:TADIDY_X: 500\n:TADIDY_Y: 0\n:TADIDY_ASSET: %s\n"
                                       (nth 1 tadidy--section-drawings))
                               (tadidy-create-panel-test--text room)))
        ;; Terminer closes the panel.
        (tadidy-test--press 'back)
        (should-not (rary-panel))
        ;; One undo step for each section.
        (tadidy-undo)
        (should (equal '("* Intro") (tadidy-create-panel-test--headings room)))
        (tadidy-undo)
        (should (equal before (tadidy-create-panel-test--text room))))
      ;; The tile Section of the menu of the world shows the same panel.
      (tadidy--menu nil 0 0)
      (tadidy-test--press 'run 'do 'create)
      (should (equal "Nouvelle section" (plist-get (rary-panel) :title)))
      (rary-hide-panel)
      (tadidy--to-road)
      (tadidy-create-panel-test--kill room))))

(ert-deftest tadidy-create-panel-test-user-template ()
  (tadidy-rooms-test--with-game
    (let ((room (expand-file-name "plan.org" tadidy-rooms-directory)))
      (tadidy--enter (list :kind 'sewer))
      (tadidy--create-panel 'project)
      (tadidy-test--press 'create 'name "Plan" 'sections "Lire, Écrire")
      ;; The tile Modèle of the menu of the world.
      (tadidy--menu nil 0 0)
      (should (tadidy-test--option 'do "Modèle"))
      (tadidy-test--press 'run 'do 'template)
      (should (equal "Modèle" (plist-get (rary-panel) :title)))
      (should (equal "Plan" (plist-get (tadidy-test--item 'name) :value)))
      (tadidy-test--press 'save 'name "  ")
      (should (equal "Écrivez un nom" (plist-get (tadidy-test--item 'name) :error)))
      (tadidy-test--press 'save 'name "Mon plan")
      (should (equal "Modèle enregistré : Mon plan" (tadidy-test--toast)))
      ;; The titles, with no TODO keyword.
      (should (equal '(("Mon plan" "Lire" "Écrire")) (plist-get (tadidy--state) :world-templates)))
      ;; The same name replaces the template.
      (tadidy--world-template-panel)
      (tadidy-test--press 'save 'name "Mon plan")
      (should (equal '(("Mon plan" "Lire" "Écrire")) (plist-get (tadidy--state) :world-templates)))
      (tadidy--to-road)
      (tadidy-create-panel-test--kill room)
      ;; The chips Modèle show it after the built-in templates.
      (dolist (kind '(project article presentation))
        (tadidy--create-panel kind)
        (should (equal "Mon plan" (car (last (tadidy-test--labels 'template)))))
        (rary-hide-panel))
      (tadidy--create-panel 'article)
      (tadidy-test--set 'template "Mon plan")
      (should (equal "Lire, Écrire" (plist-get (tadidy-test--item 'sections) :value)))
      (rary-hide-panel))))

(ert-deftest tadidy-create-panel-test-secret ()
  (tadidy-rooms-test--with-game
    (let ((room (expand-file-name "cachette.org" tadidy-rooms-directory)))
      (tadidy--enter (list :kind 'sewer))
      (tadidy--create-panel 'article)
      (tadidy-test--press 'create 'name "Cachette" 'secret t)
      (should (string-prefix-p "#+TITLE: Cachette\n#+TADIDY_ROOM: world\n#+TADIDY_KIND: article\n#+TADIDY_SECRET: t\n"
                               (tadidy-create-panel-test--text room)))
      ;; The player is in the world, in the cave; its crack is found.
      (should (tadidy--in-world-p))
      (should (eq 'cave (plist-get (car tadidy--places) :look)))
      (should (tadidy--found-p (abbreviate-file-name room)))
      (tadidy--to-road)
      (tadidy-create-panel-test--kill room))))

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
