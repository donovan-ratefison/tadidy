;;; tadidy-world-test.el --- Tests of the worlds  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the worlds: an Org file as one room of the palace,
;; where each heading at any level is an object.  The reader, the
;; decor in the property drawer of the file, the place of a new
;; object, the list :worlds and the doors of the sewer, the templates,
;; the order of TAB and of the walk, RET and its indirect buffer, the
;; features of the palace that a world hides, and `tadidy-world' with
;; no agenda file.  Run with "make test", after test/tadidy-test.el,
;; test/tadidy-life-test.el, test/tadidy-rooms-test.el and
;; test/tadidy-rooms2-test.el: the tests use their macros.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defconst tadidy-world-test--text
  "#+TITLE: Atlas
#+TADIDY_ROOM: world
* Un
:PROPERTIES:
:TADIDY_X: 600
:TADIDY_Y: 0
:END:
Première ligne.
** Deux
:PROPERTIES:
:TADIDY_X: 200
:TADIDY_Y: 0
:END:
*** Trois
* Quatre
Texte de quatre.
"
  "The world of the tests: four headings on three levels, not in the order of x.")

(defun tadidy-world-test--enter (room)
  "Enter the world of the file ROOM from the road, by its kind in the file."
  (tadidy--enter (list :kind 'room :source room))
  (should (tadidy--in-world-p))
  (should (eq 'palace (plist-get (car tadidy--places) :kind))))

(defun tadidy-world-test--x (title)
  "Return the x of the center of the object TITLE from the left of the world."
  (- (car (tadidy-rooms2-test--foot (tadidy-rooms-test--item title)))
     (car (car (plist-get tadidy--place-layout :rooms)))))

(defun tadidy-world-test--doors ()
  "Return the titles of the doors of the sewer, in their order."
  (mapcar (lambda (it) (plist-get it :title))
          (seq-filter (lambda (it) (plist-get it :up)) (plist-get tadidy--place-layout :items))))

;;;; Reader

(ert-deftest tadidy-world-test-read ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-world-test--text
    (tadidy-world-test--enter room)
    (should (equal "Jeudi 8 octobre › Atlas" (car (nth 0 rary--hud))))
    ;; One room, the whole file; each heading at any level is an object, in the order of the file.
    (should (= 1 (length (plist-get tadidy--place-layout :rooms))))
    (should (equal '("Un" "Deux" "Trois" "Quatre") (tadidy-rooms2-test--objects)))
    ;; TADIDY_X gives the place; the others take the free places.
    (should (equal '(600 200 350 750) (mapcar #'tadidy-world-test--x '("Un" "Deux" "Trois" "Quatre"))))
    ;; The subtitle is the first line of the section, else « Section vide ».  No memory.
    (should (equal '("Première ligne." "Section vide" "Section vide" "Texte de quatre.")
                   (mapcar (lambda (title) (plist-get (tadidy--item (tadidy-rooms-test--item title)) :subtitle))
                           '("Un" "Deux" "Trois" "Quatre"))))
    (should-not (seq-some (lambda (it) (plist-get it :memory)) (plist-get tadidy--place-layout :items)))
    (should-not (tadidy--palace-object-p (tadidy--item (tadidy-rooms-test--item "Un"))))
    ;; The sign gives the progress: two sections with text of four.
    (should (equal "Monde · 2/4 complets" (plist-get (tadidy--item (tadidy-rooms-test--item "Atlas")) :subtitle)))
    ;; The read writes nothing.
    (should (equal tadidy-world-test--text (tadidy-rooms2-test--text room)))
    (should-not (buffer-modified-p (find-buffer-visiting room)))))

(ert-deftest tadidy-world-test-decor ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-world-test--text
    (tadidy-world-test--enter room)
    ;; The decor goes in the property drawer of the file, in one undo step.
    (let ((world (car (plist-get tadidy--place-layout :rooms))))
      (should-not (org-with-point-at (nth 2 world) (org-at-heading-p)))
      (tadidy--set-decor (nth 2 world) "Atlas" 'jade))
    (should (equal (concat ":PROPERTIES:\n:TADIDY_DECOR: jade\n:END:\n" tadidy-world-test--text)
                   (tadidy-rooms2-test--text room)))
    (should (eq 'jade (nth 4 (car (plist-get tadidy--place-layout :rooms)))))
    (should (equal "Décor changé : Atlas" (tadidy-test--toast)))
    ;; The width also goes there.
    (tadidy--room-width (car (plist-get tadidy--place-layout :rooms)) 3000)
    (should (string-prefix-p ":PROPERTIES:\n:TADIDY_DECOR: jade\n:TADIDY_WIDTH: 3000\n:END:\n#+TITLE"
                             (tadidy-rooms2-test--text room)))
    (tadidy-undo)
    (tadidy-undo)
    (should (equal tadidy-world-test--text (tadidy-rooms2-test--text room)))
    (should (eq 'lin (nth 4 (car (plist-get tadidy--place-layout :rooms)))))))

;;;; A world that starts with a heading

(defconst tadidy-world-test--bare
  "* Un
:PROPERTIES:
:TADIDY_DECOR: jade
:END:
* Deux
"
  "A world with no line before its first heading: its first object has a decor.")

(ert-deftest tadidy-world-test-bare ()
  (tadidy-rooms2-test--with-room "nu.org" tadidy-world-test--bare
    (tadidy--world-add room)
    (tadidy-world-test--enter room)
    ;; The drawer of the first object is not the drawer of the world.
    (should (eq 'lin (nth 4 (car (plist-get tadidy--place-layout :rooms)))))
    (should (equal tadidy-world-test--bare (tadidy-rooms2-test--text room)))
    ;; Tiles of a world.
    (tadidy--menu nil 0 0)
    (should (tadidy-test--option 'do "Décor"))
    (should (tadidy-test--option 'do "Agrandir"))
    (should (tadidy-test--option 'do "Section"))
    (should-not (tadidy-test--option 'do "Objet"))
    (rary-hide-panel)
    (tadidy--decor-panel (car (plist-get tadidy--place-layout :rooms)))
    (should (equal "Décor du monde" (plist-get (rary-panel) :title)))
    (rary-hide-panel)
    ;; The decor goes in a drawer of the file, after an empty line.
    (tadidy--set-decor (nth 2 (car (plist-get tadidy--place-layout :rooms))) "nu" 'ardoise)
    (should (equal (concat ":PROPERTIES:\n:TADIDY_DECOR: ardoise\n:END:\n\n" tadidy-world-test--bare)
                   (tadidy-rooms2-test--text room)))
    (should (eq 'ardoise (nth 4 (car (plist-get tadidy--place-layout :rooms)))))
    ;; The width too, with the toast of a world.
    (tadidy--room-wider (car (plist-get tadidy--place-layout :rooms)))
    (should (string-prefix-p "Monde agrandi : " (tadidy-test--toast)))
    (should (string-match-p "\\`:PROPERTIES:\n:TADIDY_DECOR: ardoise\n:TADIDY_WIDTH: [0-9]+\n:END:\n\n\\* Un"
                            (tadidy-rooms2-test--text room)))
    ;; One undo for each step: the drawer and the empty line go away.
    (tadidy-undo)
    (tadidy-undo)
    (should (equal tadidy-world-test--bare (tadidy-rooms2-test--text room)))
    ;; The default decor with no drawer writes nothing.
    (tadidy--set-decor (nth 2 (car (plist-get tadidy--place-layout :rooms))) "nu" 'default)
    (should (equal tadidy-world-test--bare (tadidy-rooms2-test--text room)))))

;;;; Move an object among its siblings

(ert-deftest tadidy-world-test-move ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-world-test--text
    (tadidy-world-test--enter room)
    ;; M-down on Un: it goes after Quatre, with its subtree.
    (rary-select (list (tadidy-rooms-test--item "Un")))
    (tadidy-move-down)
    (should (equal "Objet déplacé : Un" (tadidy-test--toast)))
    (should (string-search "* Quatre\nTexte de quatre.\n* Un\n" (tadidy-rooms2-test--text room)))
    (should (equal '("Quatre" "Un" "Deux" "Trois") (tadidy-rooms2-test--objects)))
    ;; TAB follows the new order.
    (setq tadidy--at nil)
    (rary-select nil)
    (tadidy-next)
    (should (equal "Quatre" (plist-get (tadidy--item tadidy--at) :title)))
    ;; No sibling after: a toast, no change, no error.
    (rary-select (list (tadidy-rooms-test--item "Un")))
    (let ((text (tadidy-rooms2-test--text room)))
      (tadidy-move-down)
      (should (equal "Aucun objet de même niveau après" (tadidy-test--toast)))
      (should (equal text (tadidy-rooms2-test--text room))))
    (rary-select (list (tadidy-rooms-test--item "Deux")))
    (tadidy-move-up)
    (should (equal "Aucun objet de même niveau avant" (tadidy-test--toast)))
    ;; One undo step gives back the file.
    (tadidy-undo)
    (should (equal tadidy-world-test--text (tadidy-rooms2-test--text room)))
    ;; No other room in a world.
    (should-error (tadidy-refile) :type 'user-error)))

;;;; New object

(ert-deftest tadidy-world-test-new-object ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-world-test--text
    (tadidy-world-test--enter room)
    (let ((x0 (car (car (plist-get tadidy--place-layout :rooms)))))
      ;; After the object with the largest x at the left of the click, at its level.
      (tadidy--object-create (+ x0 400) 0 "Cinq")
      (should (string-search "*** Trois\n*** Cinq\n:PROPERTIES:\n:TADIDY_X: 400\n:TADIDY_Y: 0\n:END:\n* Quatre"
                             (tadidy-rooms2-test--text room)))
      (should (equal "Objet créé : Cinq" (tadidy-test--toast)))
      (tadidy-undo)
      (should (equal tadidy-world-test--text (tadidy-rooms2-test--text room)))
      ;; After the whole subtree of that object.
      (tadidy--object-create (+ x0 700) 0 "Six")
      (should (string-search "*** Trois\n* Six\n:PROPERTIES:\n:TADIDY_X: 700\n" (tadidy-rooms2-test--text room)))
      (should (equal '("Un" "Deux" "Trois" "Six" "Quatre") (tadidy-rooms2-test--objects)))
      (tadidy-undo)
      ;; No object at the left: before the first heading, at level 1.
      (tadidy--object-create (+ x0 100) 0 "Zéro")
      (should (string-search "#+TADIDY_ROOM: world\n* Zéro\n:PROPERTIES:\n:TADIDY_X: 100\n:TADIDY_Y: 0\n:END:\n* Un"
                             (tadidy-rooms2-test--text room)))
      (tadidy-undo)
      (should (equal tadidy-world-test--text (tadidy-rooms2-test--text room))))
    ;; c: the panel of a new section.  The full panel stays for an object.
    (tadidy-capture)
    (should (equal "Nouvelle section" (plist-get (rary-panel) :title)))
    (rary-hide-panel)
    (tadidy--object-panel nil nil (tadidy-rooms-test--item "Un"))
    (should (equal "Modifier l'objet" (plist-get (rary-panel) :title)))
    (rary-hide-panel)))

;;;; The list :worlds and the sewer

(ert-deftest tadidy-world-test-sewer ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-world-test--text
    (let ((outside (expand-file-name "dehors.org" dir))
          (gone (expand-file-name "perdu.org" dir)))
      (with-temp-file outside
        (insert "#+TITLE: Dehors\n* Un\n"))
      (with-temp-file gone
        (insert "* Un\n"))
      ;; Each file once in the list.  A missing file shows no door.
      (dolist (f (list room outside gone outside))
        (tadidy--world-add f))
      (should (= 3 (length (plist-get (tadidy--state) :worlds))))
      (delete-file gone)
      (tadidy--enter (list :kind 'sewer))
      ;; The doors of the directory, then the other worlds, then the new room.
      (should (equal '("Atlas" "Dehors" "Nouvelle salle…") (tadidy-world-test--doors)))
      (let* ((id (tadidy-rooms-test--item "Dehors"))
             (door (tadidy--item id)))
        (should (equal "Monde" (plist-get door :subtitle)))
        (should (plist-get (plist-get door :up) :world))
        (should (equal outside (plist-get door :world-file)))
        ;; Its menu removes it from the list; the file stays.
        (tadidy--menu (list 'node id 'body) 0 0)
        (should (tadidy-test--option 'do "Retirer"))
        (should (equal "Retirer : le fichier reste à sa place" (plist-get (rary-panel) :footer)))
        (tadidy-test--press 'run 'do 'forget))
      (should (equal "Monde retiré : Dehors" (tadidy-test--toast)))
      (should (file-exists-p outside))
      (should-not (tadidy--world-file-p outside))
      (should (equal '("Atlas" "Nouvelle salle…") (tadidy-world-test--doors)))
      ;; The menu of the sewer imports an Org file as a world: the
      ;; panel « Créer » with the tile Importer.
      (tadidy--menu nil 0 0)
      (should (tadidy-test--option 'do "Importer"))
      (tadidy-test--press 'run 'do 'import)
      (should (equal "Créer" (plist-get (rary-panel) :title)))
      (should (eq 'import (plist-get (tadidy-test--item 'kind) :value)))
      (tadidy-test--press 'create 'file outside)
      (should (tadidy--in-world-p))
      (should (equal "Dehors" (plist-get (car tadidy--places) :title)))
      (should (tadidy--world-file-p outside))
      (should (equal "#+TITLE: Dehors\n* Un\n" (with-temp-buffer (insert-file-contents outside) (buffer-string))))
      (tadidy-leave)
      (should (equal '("Atlas" "Dehors" "Nouvelle salle…") (tadidy-world-test--doors)))
      (when-let* ((buf (find-buffer-visiting outside)))
        (kill-buffer buf)))))

;;;; Templates

(ert-deftest tadidy-world-test-templates ()
  (should (equal '("Trois étapes" "Classique" "SCQA" "Récit") (mapcar #'car tadidy--world-templates)))
  ;; Each drawing is in the catalogue: a section stands on the floor.
  (pcase-dolist (`(,_ ,_ . ,headings) tadidy--world-templates)
    (pcase-dolist (`(,_ ,asset) headings)
      (should (seq-some (lambda (c) (assq asset (mapcar #'cdr (cdr c)))) tadidy--palace-catalogue))
      (should (tadidy-asset-file asset))))
  (dolist (asset tadidy--section-drawings)
    (should (eq 'floor (car (tadidy--palace-place asset))))
    (should (tadidy-asset-file asset)))
  (should (equal "" (tadidy--world-text nil)))
  ;; A title of a template keeps its drawing; a free title takes the next one.
  (should (eq 'home-arbre (tadidy--section-asset "Avant" 7)))
  (should (eq (nth 1 tadidy--section-drawings) (tadidy--section-asset "Ma partie" 1)))
  (should (equal (concat "* TODO Avant\n:PROPERTIES:\n:TADIDY_X: 250\n:TADIDY_Y: 0\n:TADIDY_ASSET: home-arbre\n:END:\n"
                         "* TODO B\n:PROPERTIES:\n:TADIDY_X: 500\n:TADIDY_Y: 0\n:TADIDY_ASSET: "
                         (symbol-name (nth 1 tadidy--section-drawings)) "\n:END:\n")
                 (tadidy--world-text '("Avant" "B") t)))
  (should (equal '("Libre" "Classique" "Récit") (mapcar #'car (tadidy--world-models 'article))))
  (should (equal '("Libre" "SCQA" "Récit") (mapcar #'car (tadidy--world-models 'presentation))))
  (should (equal '("Libre" "Trois étapes") (mapcar #'car (tadidy--world-models 'project))))
  ;; The template Récit of a presentation: its sections in the order of the file.
  (tadidy-rooms-test--with-game
    (tadidy--create-panel 'presentation)
    (tadidy-test--set 'template "Récit")
    (tadidy-test--press 'create 'name "Mon récit")
    (let ((new (expand-file-name "mon-récit.org" tadidy-rooms-directory)))
      (should (string-prefix-p
               (concat "#+TITLE: Mon récit\n#+TADIDY_ROOM: world\n#+TADIDY_KIND: presentation\n"
                       "* Avant\n:PROPERTIES:\n:TADIDY_X: 250\n:TADIDY_Y: 0\n:TADIDY_ASSET: home-arbre\n:END:\n"
                       "* Déclencheur\n:PROPERTIES:\n:TADIDY_X: 500\n")
               (with-temp-buffer (insert-file-contents new) (buffer-string))))
      (should (tadidy--in-world-p))
      (should (equal '("Avant" "Déclencheur" "Épreuve" "Changement" "Après") (tadidy-rooms2-test--objects)))
      (should (equal '(250 500 750 1000 1250)
                     (mapcar #'tadidy-world-test--x (tadidy-rooms2-test--objects))))
      (tadidy--to-road)
      (kill-buffer (find-buffer-visiting new)))))

;;;; Hop, walk and write

(ert-deftest tadidy-world-test-tab ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-world-test--text
    (tadidy-world-test--enter room)
    (let (seen)
      (setq tadidy--at nil)
      (dotimes (_ 4)
        (tadidy-next)
        (push (plist-get (tadidy--item tadidy--at) :title) seen))
      ;; The order of the file, not the order of x.
      (should (equal '("Un" "Deux" "Trois" "Quatre") (reverse seen)))
      (tadidy-previous)
      (should (equal "Trois" (plist-get (tadidy--item tadidy--at) :title))))))

(ert-deftest tadidy-world-test-thread ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-world-test--text
    (tadidy-world-test--enter room)
    (let* ((items (plist-get tadidy--place-layout :items))
           (nums (seq-filter (lambda (n) (string-suffix-p "-num" (plist-get n :id)))
                             (car (tadidy--palace-path items "p" nil)))))
      ;; Each object has a number, with no memory: the path of the file.
      (should (= 4 (length nums))))))

(ert-deftest tadidy-world-test-walk ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-world-test--text
    (tadidy-world-test--enter room)
    (let (shown)
      ;; P plays the world: all the objects, in the order of the file.
      (tadidy-walk)
      (while tadidy--play
        (push (plist-get (tadidy--item (plist-get tadidy--play :id)) :title) shown)
        (tadidy-play-next))
      (rary-hide-panel)
      (should (equal '("Un" "Deux" "Trois" "Quatre") (reverse shown))))))

(ert-deftest tadidy-world-test-ret ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-world-test--text
    (tadidy-world-test--enter room)
    (let* ((game (current-buffer))
           (buf (save-current-buffer (tadidy--activate (tadidy-rooms-test--item "Un"))))
           (base (find-buffer-visiting room)))
      ;; An indirect buffer of the file, narrowed to the subtree of the object.
      (should (eq base (buffer-base-buffer buf)))
      (with-current-buffer buf
        (should (derived-mode-p 'org-mode))
        (should (buffer-narrowed-p))
        (should (equal "* Un" (buffer-substring-no-properties (point-min) (+ (point-min) 4))))
        (should (string-suffix-p "*** Trois\n" (buffer-string)))
        (should-not (string-search "Quatre" (buffer-string))))
      (should (eq buf (window-buffer (selected-window))))
      ;; A change there draws the world again.
      (when (timerp tadidy--live-timer)
        (cancel-timer tadidy--live-timer))
      (setq tadidy--live-timer nil)
      (with-current-buffer buf
        (goto-char (point-max))
        (insert "** Cinq\n"))
      (should (timerp tadidy--live-timer))
      (cancel-timer tadidy--live-timer)
      (setq tadidy--live-timer nil)
      (with-current-buffer game
        (tadidy--build)
        (should (equal '("Un" "Deux" "Trois" "Cinq" "Quatre") (tadidy-rooms2-test--objects))))
      ;; The editor of the next object replaces it.
      (let ((next (with-current-buffer game
                    (save-current-buffer (tadidy--activate (tadidy-rooms-test--item "Quatre"))))))
        (should-not (buffer-live-p buf))
        (with-current-buffer next
          (should (string-prefix-p "* Quatre" (buffer-substring-no-properties (point-min) (point-max)))))
        (kill-buffer next))
      (set-buffer game))))

;;;; Features of the palace that a world hides

(ert-deftest tadidy-world-test-hidden ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-world-test--text
    (tadidy-world-test--enter room)
    (tadidy--menu nil 0 0)
    (let ((labels (tadidy-test--labels 'do)))
      (should (member "Jouer" labels))
      (should (member "Section" labels))
      (should (member "Modèle" labels))
      (dolist (hidden '("Réviser" "Pièce" "Ordre" "Remplir" "Vider" "Du jour"))
        (should-not (member hidden labels))))
    (rary-hide-panel)
    (let ((help (tadidy--place-help-line)))
      (should (string-search "objet suivant" help))
      (should (string-search "ouvrir" help))
      (should-not (string-search "réviser" help))
      (should-not (string-search "souvenir" help)))
    (should-error (tadidy-revise) :type 'user-error)
    ;; The menu and the popover of an object: Ouvrir, its section, no memory.
    (let ((id (tadidy-rooms-test--item "Deux")))
      (tadidy--menu (list 'node id 'body) 0 0)
      (should (tadidy-test--option 'do "Ouvrir"))
      (should-not (tadidy-test--option 'do "Souvenir"))
      (rary-hide-panel)
      (tadidy--popover id)
      (should (equal id (rary-popover))))
    ;; The mode Construire works, with no Ordre.
    (tadidy-build)
    (should (tadidy--building-p))
    (tadidy--menu nil 0 0)
    (should-not (tadidy-test--option 'do "Ordre"))
    (rary-hide-panel)))

;;;; tadidy-world with no agenda file

(ert-deftest tadidy-world-test-command ()
  (let* ((dir (make-temp-file "tadidy-world-" t))
         (file (expand-file-name "plan.org" dir))
         (org-agenda-files nil)
         (tadidy-rooms-directory (expand-file-name "rooms/" dir))
         (tadidy--state-file (expand-file-name "state.eld" dir))
         (tadidy--state-cache nil)
         (tadidy-image-library (expand-file-name "images/" dir))
         (tadidy--need-graphic nil)
         (tadidy--undo-steps nil)
         (rary-animate nil)
         (inhibit-message t))
    (with-temp-file file
      (insert tadidy-world-test--text))
    (cl-letf (((symbol-function 'rary-run-transition) nil))
      (unwind-protect
          (progn
            ;; From the Org buffer of the file: no question.
            (with-current-buffer (find-file-noselect file)
              (with-current-buffer (call-interactively #'tadidy-world)
                (should (tadidy--in-world-p))
                (should (= 1 (length tadidy--places)))
                (should (equal "Atlas" (plist-get (car tadidy--places) :title)))
                (should (equal '("Un" "Deux" "Trois" "Quatre") (tadidy-rooms2-test--objects)))
                ;; The exit goes back to the road.
                (tadidy-leave)
                (should-not tadidy--places)))
            (should (tadidy--world-file-p file))
            (should (equal tadidy-world-test--text (with-temp-buffer (insert-file-contents file) (buffer-string))))
            (should-not (file-exists-p tadidy-rooms-directory)))
        (when (get-buffer tadidy--buffer)
          (kill-buffer tadidy--buffer))
        (when-let* ((buf (find-buffer-visiting file)))
          (kill-buffer buf))
        (delete-directory dir t)))))

;;; tadidy-world-test.el ends here
