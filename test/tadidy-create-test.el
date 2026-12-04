;;; tadidy-create-test.el --- Tests of the creation panels and of the rooms made in the game  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the creation panel in the form of the sheet (two
;; columns, tiles with drawings, all the values written in one undo
;; step), of the menu of the day (Plus… then Autre…, Ranger,
;; Souterrain), of the new room panel
;; (tiles, Salle secrète) and of the
;; panel « Salle de l'entrée ».  Run with "make test", after
;; test/tadidy-test.el and test/tadidy-rooms-test.el: the tests use
;; their macros on the fixture.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defun tadidy-create-test--org ()
  "Return the text of the Org buffer of the fixture copy."
  (with-current-buffer (find-buffer-visiting (car org-agenda-files))
    (buffer-substring-no-properties (point-min) (point-max))))

(defun tadidy-create-test--section (label)
  "Return the section LABEL of the panel that shows."
  (seq-find (lambda (sec) (equal label (plist-get sec :label))) (plist-get (rary-panel) :sections)))

(defun tadidy-create-test--room-panel (title)
  "Show the panel « Salle de l'entrée » of the entry TITLE, by its menu."
  (tadidy-test--act title 'room)
  (should (equal "Salle de l'entrée" (plist-get (rary-panel) :title)))
  (should (equal title (plist-get (rary-panel) :subtitle))))

;;;; Creation panel

(ert-deftest tadidy-create-test-add-spec ()
  (tadidy-test--with-game
    (let ((inhibit-message t))
      (tadidy--add-panel 630)
      (let ((spec (rary-panel)))
        ;; Two columns, as the sheet.
        (should (= 2 (length (plist-get spec :columns))))
        (should (equal '("Type" "Habitude" "Mes images" "Taille" "Marque")
                       (delq nil (mapcar (lambda (sec) (and (eql 2 (plist-get sec :column)) (plist-get sec :label)))
                                         (plist-get spec :sections)))))
        (should (eq 'title (plist-get spec :focus))))
      ;; Each kind is a tile with a drawing on the disk.
      (dolist (key '(kind habit image))
        (dolist (option (plist-get (tadidy-test--item key) :options))
          (should (file-exists-p (plist-get option :image)))))
      (should (equal '("10:30" "11:00" "11:30" "Sans heure") (tadidy-test--labels 'when)))
      (should (equal '("15 min" "30 min" "1 h" "2 h" "Aucune") (tadidy-test--labels 'duration)))
      (should (eq 'none (plist-get (tadidy-test--item 'duration) :value)))
      ;; Quand gives the date, the time and the end.
      (tadidy-test--set 'duration 60)
      (should (string-suffix-p " · 10:30-11:30"
                               (plist-get (car (plist-get (tadidy-create-test--section "Quand") :items)) :text)))
      (rary-hide-panel)
      ;; Without a time: no chips of the time and no Durée.
      (tadidy--add-panel nil)
      (should-not (tadidy-test--item 'when))
      (should-not (tadidy-create-test--section "Durée"))
      (rary-hide-panel))))

(ert-deftest tadidy-create-test-add-all ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (x (tadidy-time-x 630))
          (before (tadidy-create-test--org)))
      ;; A bad tag: the error under its field, and nothing is written.
      (tadidy-test--add x -10 "Budget" "Rendez-vous" 'tags "a:b")
      (should (string-prefix-p "Étiquette invalide : a:b" (plist-get (tadidy-test--item 'tags) :error)))
      (should (eq 'tags (plist-get (rary-panel) :focus)))
      (should (equal before (tadidy-create-test--org)))
      ;; All the values: one capture.
      (tadidy-test--press 'create 'tags "travail" 'duration 60 'location "Salle B, 100% %t"
                          'priority ?A 'size 1.4 'mark 'star)
      (should (string-match-p
               (concat "^\\* \\[#A\\] Budget :meeting:travail:\nSCHEDULED: <2026-10-08 [^ >]+ 10:30-11:30>\n"
                       ":PROPERTIES:\n:LOCATION: Salle B, 100% %t\n:TADIDY_SCALE: 1.4\n:TADIDY_MARK: star\n:END:\n")
               (tadidy-create-test--org)))
      (let ((item (tadidy--item (tadidy-test--node-of "Budget"))))
        (should (= 1.4 (plist-get item :scale)))
        (should (eq 'star (plist-get item :mark))))
      (should (equal "Créée : Budget" (tadidy-test--toast)))
      ;; One undo step deletes it all.
      (tadidy-undo)
      (should (equal before (tadidy-create-test--org)))
      ;; Changer la date…: the date panel, then the panel again with the values.
      (tadidy--add-panel 630)
      (tadidy-test--press 'date 'title "Plus tard" 'location "Gare")
      (should (equal "Date de la nouvelle entrée" (plist-get (rary-panel) :title)))
      (tadidy-test--press 'ok 'text "2026-10-09")
      (should (equal "Nouvelle entrée" (plist-get (rary-panel) :title)))
      (should (equal "Plus tard" (plist-get (tadidy-test--item 'title) :value)))
      (tadidy-test--press 'create)
      (should (string-match-p "^\\* TODO Plus tard\nSCHEDULED: <2026-10-09 [^ >]+ 10:30>\n:PROPERTIES:\n:LOCATION: Gare\n"
                              (tadidy-create-test--org))))))

;;;; Rooms

(ert-deftest tadidy-create-test-day-menu ()
  (tadidy-rooms-test--with-game
    ;; Plus…, then the tile Autre…: the panel with tiles and the switch Salle secrète.
    (tadidy--menu nil 0 0)
    (should (equal '("Plus…" "Souterrain" "Ranger")
                   (mapcar (lambda (l) (car (member l (tadidy-test--labels 'do))))
                           '("Plus…" "Souterrain" "Ranger"))))
    (tadidy-test--press 'run 'do 'other)
    (should (equal "Créer" (plist-get (rary-panel) :title)))
    (let ((this-command 'rary-panel-click))
      (tadidy-test--set 'kind 'other))
    (should (equal "Nouvelle salle" (plist-get (rary-panel) :title)))
    (should (equal '("Palais de mémoire" "Quartier de projet" "Monde") (tadidy-test--labels 'kind)))
    (dolist (option (plist-get (tadidy-test--item 'kind) :options))
      (should (file-exists-p (plist-get option :image))))
    (should (tadidy-test--item 'secret))
    (tadidy-test--press 'create 'name "Grenier" 'secret t)
    (let ((file (expand-file-name "grenier.org" tadidy-rooms-directory)))
      ;; The first room is the room of the template « entree ».
      (should (string-prefix-p "#+TITLE: Grenier\n#+TADIDY_ROOM: palace\n#+TADIDY_SECRET: t\n* Entrée\n:PROPERTIES:\n"
                               (with-temp-buffer (insert-file-contents file) (buffer-string))))
      ;; The player is in the new room, in the cave; its crack is found.
      (should (equal '(palace "Grenier" cave)
                     (mapcar (lambda (k) (plist-get (car tadidy--places) k)) '(:kind :title :look))))
      (should (tadidy--found-p (abbreviate-file-name file))))
    (tadidy--to-road)
    ;; Souterrain: the sewer.
    (tadidy--menu nil 0 0)
    (tadidy-test--press 'run 'do 'sewer)
    (should (eq 'sewer (plist-get (car tadidy--places) :kind)))
    (should (= 1 (length tadidy--places)))))

(ert-deftest tadidy-create-test-entry-room ()
  (tadidy-rooms-test--with-game
    (let ((before (tadidy-create-test--org)))
      ;; Palais de mémoire: the name of the entry first, the file and TADIDY_ROOM.
      (tadidy-create-test--room-panel "Appeler Rado")
      (should (equal '("Atelier" "Palais de mémoire" "Quartier de projet") (tadidy-test--labels 'kind)))
      (dolist (option (plist-get (tadidy-test--item 'kind) :options))
        (should (file-exists-p (plist-get option :image))))
      (should (eq 'workshop (plist-get (tadidy-test--item 'kind) :value)))
      (should (tadidy-test--item 'subtask))
      (tadidy-test--set 'kind 'palace)
      (should-not (tadidy-test--item 'subtask))
      (should (equal "Appeler Rado" (plist-get (tadidy-test--item 'name) :value)))
      (tadidy-test--press 'create 'secret t)
      (let ((file (expand-file-name "appeler-rado.org" tadidy-rooms-directory)))
        (should (file-exists-p file))
        (should (string-search ":TADIDY_ROOM: appeler-rado.org\n:TADIDY_SECRET: t\n" (tadidy-create-test--org)))
        (should (equal "Salle ajoutée : Appeler Rado" (tadidy-test--toast)))
        ;; The player is in the room at once, and the hatch is found.
        (should (equal file (plist-get (car tadidy--places) :source)))
        (should (eq 'cave (plist-get (car tadidy--places) :look)))
        (should (tadidy--found-p (format "%s::Appeler Rado" (abbreviate-file-name (car org-agenda-files))))))
      (tadidy--to-road)
      ;; The undo removes the properties; the file stays.
      (tadidy-undo)
      (should (equal before (tadidy-create-test--org)))
      (should (file-exists-p (expand-file-name "appeler-rado.org" tadidy-rooms-directory)))
      ;; The same name again: an error under the field.
      (tadidy-create-test--room-panel "Appeler Rado")
      (tadidy-test--set 'kind 'district)
      (tadidy-test--press 'create)
      (should (equal "Une salle porte déjà ce nom : choisissez Salle existante"
                     (plist-get (tadidy-test--item 'name) :error)))
      (should (equal before (tadidy-create-test--org)))
      ;; Salle existante: the list of the files.
      (tadidy-test--set 'kind 'existing)
      (should (equal '("Appeler Rado") (tadidy-test--labels 'file)))
      (tadidy-test--press 'create)
      (should (string-search ":TADIDY_ROOM: appeler-rado.org\n" (tadidy-create-test--org)))
      (should-not (string-search "TADIDY_SECRET" (tadidy-create-test--org)))
      (tadidy--to-road)
      ;; An entry with a room: Salle, the kind Salle existante and Retirer la salle.
      (tadidy--menu (list 'node (tadidy-test--node-of "Appeler Rado") 'body) 0 0)
      (should (tadidy-test--option 'do "Salle"))
      (tadidy-test--press 'run 'do 'room)
      (should (eq 'existing (plist-get (tadidy-test--item 'kind) :value)))
      (tadidy-test--press 'remove)
      (should (equal before (tadidy-create-test--org)))
      (should (equal "Salle retirée : Appeler Rado" (tadidy-test--toast))))))

(ert-deftest tadidy-create-test-entry-workshop ()
  (tadidy-rooms-test--with-game
    (let ((before (tadidy-create-test--org)))
      ;; Atelier: the first subtask is needed.
      (tadidy-create-test--room-panel "Lire RFC")
      (tadidy-test--press 'create 'subtask " ")
      (should (equal "Écrivez une sous-tâche" (plist-get (tadidy-test--item 'subtask) :error)))
      (tadidy-test--press 'create 'subtask "Lire le résumé")
      (should (string-match-p "^\\* TODO Lire RFC\nSCHEDULED: <[^>]+>\n+\\*\\* TODO Lire le résumé$"
                              (tadidy-create-test--org)))
      (should (equal "Atelier ajouté : Lire RFC" (tadidy-test--toast)))
      (should (eq 'workshop (plist-get (car tadidy--places) :kind)))
      (should (equal '("Lire le résumé") (tadidy-rooms-test--floors)))
      (tadidy--to-road)
      (tadidy-undo)
      (should (equal before (tadidy-create-test--org)))
      ;; An entry with subheadings: no field, Créer opens its workshop.
      (tadidy-create-test--room-panel "Migration DB")
      (should-not (tadidy-test--item 'subtask))
      (tadidy-test--press 'create)
      (should (eq 'workshop (plist-get (car tadidy--places) :kind)))
      (should (equal before (tadidy-create-test--org))))))

(provide 'tadidy-create-test)
;;; tadidy-create-test.el ends here
