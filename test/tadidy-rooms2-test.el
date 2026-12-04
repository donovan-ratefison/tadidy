;;; tadidy-rooms2-test.el --- Tests of the memory palace and the project district  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of two kinds of rooms: the memory palace (its rooms and
;; objects, the place of an object, the drag in a room and to another
;; room, the walk of memory, the creation) and the project district
;; (the blocks of the TODO keywords, the houses, the drag that changes
;; the state).  Run with "make test", after test/tadidy-test.el,
;; test/tadidy-life-test.el and test/tadidy-rooms-test.el: the tests
;; use their macros.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defconst tadidy-rooms2-test--palace
  "#+TITLE: Mémoire
#+TADIDY_ROOM: palace
* Entrée
** Clé de la cave
Sous le pot de fleurs.
** Lettre
:PROPERTIES:
:TADIDY_X: 500
:TADIDY_Y: 0
:END:
* Bibliothèque
** Livre rouge
* Grenier
"
  "The palace of the tests: three rooms, the last one without object.")

(defconst tadidy-rooms2-test--district
  "#+TITLE: Atlas
#+TADIDY_ROOM: district
#+TODO: TODO NEXT WAIT | DONE CANCELLED
* TODO Maquette
* NEXT Schéma
** WAIT Retour client
* DONE Cahier des charges
* Notes
* TODO Recette
"
  "The district of the tests: five keywords, five houses, a heading without keyword.")

(defmacro tadidy-rooms2-test--with-room (name text &rest body)
  "Run BODY in the game of the fixture, with the room file NAME of TEXT.
See `tadidy-rooms-test--with-game'.  The variable `room' is the file."
  (declare (indent 2))
  `(tadidy-rooms-test--with-game
     (let ((room (expand-file-name ,name tadidy-rooms-directory)))
       (make-directory tadidy-rooms-directory t)
       (with-temp-file room
         (insert ,text))
       (unwind-protect
           (progn ,@body)
         (when-let* ((buf (find-buffer-visiting room)))
           (with-current-buffer buf
             (set-buffer-modified-p nil))
           (kill-buffer buf))))))

(defun tadidy-rooms2-test--enter (room kind)
  "Enter the place KIND of the file ROOM from the road."
  (tadidy--enter (list :kind kind :source room :title (car (tadidy--room-info room))))
  (should (eq kind (plist-get (car tadidy--places) :kind))))

(defun tadidy-rooms2-test--text (room)
  "Return the text of the buffer of the file ROOM."
  (with-current-buffer (find-buffer-visiting room)
    (buffer-substring-no-properties (point-min) (point-max))))

(defun tadidy-rooms2-test--objects ()
  "Return the titles of the objects of the palace, in the order of the layout."
  (mapcar (lambda (it) (plist-get it :title))
          (seq-filter (lambda (it) (plist-get it :object)) (plist-get tadidy--place-layout :items))))

(defun tadidy-rooms2-test--room (title)
  "Return the room (X0 X1 MARKER TITLE) of the palace with TITLE."
  (seq-find (lambda (r) (equal title (nth 3 r))) (plist-get tadidy--place-layout :rooms)))

(defun tadidy-rooms2-test--foot (id)
  "Return (CX . BOTTOM) of item ID: the center x, rounded, and the bottom of its sprite."
  (let ((it (tadidy--item id)))
    (cons (round (+ (plist-get it :x) (/ (plist-get it :w) 2.0))) (+ (plist-get it :y) (plist-get it :h)))))

(defun tadidy-rooms2-test--drag (id cx bottom)
  "Drag the node of item ID to the center x CX and the bottom BOTTOM, and drop it."
  (let ((n (rary-node id)))
    (rary-move-node id (- cx (/ (rary-node-w n) 2.0)) (- bottom (rary-node-h n)))
    (tadidy--place-drop id)))

;;;; Memory palace

(ert-deftest tadidy-rooms2-test-palace-read ()
  (tadidy-rooms2-test--with-room "memoire.org" tadidy-rooms2-test--palace
    (tadidy-rooms2-test--enter room 'palace)
    (should (equal "Jeudi 8 octobre › Mémoire" (car (nth 0 rary--hud))))
    (should (= (tadidy--scale (tadidy--place-color 'palace-home :lin (tadidy--dark-p)) 1.08)
               (nth 4 (car rary--backdrop))))
    ;; The rooms side by side in the order of the file, an arch between two.
    (let ((rooms (plist-get tadidy--place-layout :rooms))
          (arch (car (tadidy--room-size 'palace-arch))))
      (should (equal '("Entrée" "Bibliothèque" "Grenier") (mapcar (lambda (r) (nth 3 r)) rooms)))
      (should (= (+ (nth 1 (nth 0 rooms)) arch) (nth 0 (nth 1 rooms))))
      (should (= (+ (nth 1 (nth 1 rooms)) arch) (nth 0 (nth 2 rooms)))))
    ;; The objects in the order of the file; no drawing with a top: no platform.
    (should (equal '("Clé de la cave" "Lettre" "Livre rouge") (tadidy-rooms2-test--objects)))
    (should-not (plist-get tadidy--place-layout :platforms))
    ;; The sign of each room gives its title under the pointer.
    (should (tadidy-rooms-test--item "Grenier"))
    (let* ((entree (car (tadidy-rooms2-test--room "Entrée")))
           (biblio (car (tadidy-rooms2-test--room "Bibliothèque")))
           (key (tadidy-rooms-test--item "Clé de la cave")))
      ;; No place in Org: the first free place, on the floor.  With a place: at it.
      (should (equal (cons (+ entree 150) 0) (tadidy-rooms2-test--foot key)))
      (should (equal (cons (+ entree 500) 0) (tadidy-rooms2-test--foot (tadidy-rooms-test--item "Lettre"))))
      (should (equal (cons (+ biblio 150) 0)
                     (tadidy-rooms2-test--foot (tadidy-rooms-test--item "Livre rouge"))))
      ;; The popover gives the first line of the body.
      (should (equal "Sous le pot de fleurs." (plist-get (tadidy--item key) :subtitle)))
      ;; RET shows the panel of the memory of the object; without a memory, no number.
      (tadidy--activate key)
      (should (equal "Souvenir" (plist-get (rary-panel) :title)))
      (should (equal "Clé de la cave" (plist-get (rary-panel) :subtitle)))
      (rary-hide-panel))
    ;; The read writes nothing.
    (should (equal tadidy-rooms2-test--palace (tadidy-rooms2-test--text room)))
    (should-not (buffer-modified-p (find-buffer-visiting room)))))

(ert-deftest tadidy-rooms2-test-palace-drag ()
  (tadidy-rooms2-test--with-room "memoire.org" tadidy-rooms2-test--palace
    (tadidy-rooms2-test--enter room 'palace)
    (let ((entree (car (tadidy-rooms2-test--room "Entrée"))))
      ;; A drop a little above the floor of the same room: the object stands on it.
      (should (tadidy--movable-p (tadidy-rooms-test--item "Clé de la cave")))
      (tadidy-rooms2-test--drag (tadidy-rooms-test--item "Clé de la cave") (+ entree 260) -30)
      (should (string-search "** Clé de la cave\n:PROPERTIES:\n:TADIDY_X: 260\n:TADIDY_Y: 0\n:END:"
                             (tadidy-rooms2-test--text room)))
      (should (equal "Objet déplacé : Clé de la cave" (tadidy-test--toast)))
      (should (equal (cons (+ entree 260) 0)
                     (tadidy-rooms2-test--foot (tadidy-rooms-test--item "Clé de la cave"))))
      ;; The undo gives back the places of before.
      (tadidy-undo)
      (should (equal tadidy-rooms2-test--palace (tadidy-rooms2-test--text room))))))

(ert-deftest tadidy-rooms2-test-palace-move-room ()
  (tadidy-rooms2-test--with-room "memoire.org" tadidy-rooms2-test--palace
    (tadidy-rooms2-test--enter room 'palace)
    (let ((grenier (car (tadidy-rooms2-test--room "Grenier"))))
      (tadidy-rooms2-test--drag (tadidy-rooms-test--item "Clé de la cave") (+ grenier 200) 0))
    ;; The subtree goes under the heading of the other room, with its place.
    (let ((text (tadidy-rooms2-test--text room)))
      (should (string-search "* Grenier\n** Clé de la cave\n" text))
      (should (string-search ":TADIDY_X: 200\n:TADIDY_Y: 0" text))
      (should (string-search "Sous le pot de fleurs." text))
      (should (string-search "* Entrée\n** Lettre" text)))
    (should (equal "Objet déplacé dans « Grenier » : Clé de la cave" (tadidy-test--toast)))
    (should (equal '("Lettre" "Livre rouge" "Clé de la cave") (tadidy-rooms2-test--objects)))
    (should (equal (cons (+ (car (tadidy-rooms2-test--room "Grenier")) 200) 0)
                   (tadidy-rooms2-test--foot (tadidy-rooms-test--item "Clé de la cave"))))
    ;; One undo step gives back the file.
    (tadidy-undo)
    (should (equal tadidy-rooms2-test--palace (tadidy-rooms2-test--text room)))
    (should (equal '("Clé de la cave" "Lettre" "Livre rouge") (tadidy-rooms2-test--objects)))))

(ert-deftest tadidy-rooms2-test-palace-tour ()
  (tadidy-rooms2-test--with-room "memoire.org" tadidy-rooms2-test--palace
    (tadidy-rooms2-test--enter room 'palace)
    ;; Without a memory, no stop.
    (let (said)
      (cl-letf (((symbol-function 'message) (lambda (&rest args) (setq said (apply #'format-message args)))))
        (tadidy-walk))
      (should (equal "Aucun souvenir dans le palais" said)))
    ;; A memory on each object: each one is a landmark.
    (tadidy--palace-fill room '("Un" "Deux" "Trois"))
    (tadidy-test--with-clock
      (let ((shown nil)
            (start clock))
        ;; P in the palace: the free walk.
        (tadidy-walk)
        (should tadidy--places)
        (should tadidy--review)
        (while (assoc 'tadidy-review rary--anims)
          (tadidy-life-test--run-anims 0.1)
          (when-let* ((id (rary-popover)))
            (unless (equal id (car shown))
              (push id shown))))
        ;; A stop on each object, in the order of the file, 1.5 seconds each.
        (should (equal '("Clé de la cave" "Lettre" "Livre rouge")
                       (mapcar (lambda (id) (plist-get (tadidy--item id) :title)) (reverse shown))))
        (should (< (* 3 tadidy--palace-tour-stop) (- clock start) (+ 3 (* 3 tadidy--palace-tour-stop))))
        ;; A key stops it.
        (tadidy-walk)
        (should tadidy--review)
        (let ((last-input-event ?x))
          (run-hooks 'pre-command-hook))
        (should-not tadidy--review)))))

(ert-deftest tadidy-rooms2-test-palace-create ()
  (tadidy-rooms2-test--with-room "memoire.org" tadidy-rooms2-test--palace
    (tadidy-rooms2-test--enter room 'palace)
    ;; c in a room: an object at the place of the player.
    (tadidy-test--walk-to (+ (car (tadidy-rooms2-test--room "Bibliothèque")) 260))
    (tadidy-capture)
    (should (equal "Nouvel objet" (plist-get (rary-panel) :title)))
    (tadidy-test--press 'create 'title "Vase bleu")
    (should (string-search "** Livre rouge\n** Vase bleu\n:PROPERTIES:\n:TADIDY_X: 260\n:TADIDY_Y: 0\n:END:"
                           (tadidy-rooms2-test--text room)))
    (should (equal "Objet créé : Vase bleu" (tadidy-test--toast)))
    (should (equal '("Clé de la cave" "Lettre" "Livre rouge" "Vase bleu") (tadidy-rooms2-test--objects)))
    (tadidy-undo)
    (should (equal tadidy-rooms2-test--palace (tadidy-rooms2-test--text room)))
    ;; Pièce in the menu of the background: a heading of level 1 at the end.
    (tadidy--menu nil 0 0)
    (should (tadidy-test--option 'do "Pièce"))
    (tadidy-test--press 'run 'do 'room)
    (should (equal "Nouvelle pièce" (plist-get (rary-panel) :title)))
    (tadidy-test--press 'create 'title "Cave")
    (should (equal (concat tadidy-rooms2-test--palace "* Cave\n:PROPERTIES:\n:TADIDY_DECOR: vide\n:TADIDY_TEMPLATE: vide\n:END:\n")
                   (tadidy-rooms2-test--text room)))
    (should (tadidy-rooms2-test--room "Cave"))
    (tadidy-undo)
    (should (equal tadidy-rooms2-test--palace (tadidy-rooms2-test--text room)))))

(ert-deftest tadidy-rooms2-test-palace-image-and-live ()
  (tadidy-rooms2-test--with-room "memoire.org" tadidy-rooms2-test--palace
    (tadidy-rooms2-test--enter room 'palace)
    ;; A change of the file draws the palace again.  An image of the
    ;; user has a frame behind it.
    (with-current-buffer (find-buffer-visiting room)
      (goto-char (point-max))
      (insert "** Portrait\n:PROPERTIES:\n:TADIDY_IMAGE: "
              (tadidy-asset-file 'person) "\n:END:\n"))
    (tadidy--build)
    (let ((id (tadidy-rooms-test--item "Portrait")))
      (should id)
      (should (stringp (plist-get (tadidy--item id) :asset)))
      (when (tadidy-asset-file 'palace-frame)
        (should (equal id (tadidy--item-id (replace-regexp-in-string "p\\([0-9]+\\)\\'" "p-frame\\1" id))))))))

;;;; A secret palace

(ert-deftest tadidy-rooms2-test-palace-secret ()
  (tadidy-rooms2-test--with-room "memoire.org" tadidy-rooms2-test--palace
    ;; In the cave, the palace has no pedestals: the objects stand on the ground.
    (tadidy--enter (list :kind 'palace :source room :title "Mémoire" :look 'cave))
    (should (eq 'palace (plist-get (car tadidy--places) :kind)))
    (should (= (tadidy--place-color 'cave :rock (tadidy--dark-p)) (nth 4 (car rary--backdrop))))
    (should-not (plist-get tadidy--place-layout :platforms))
    (should (= 0 (cdr (tadidy-rooms2-test--foot (tadidy-rooms-test--item "Clé de la cave")))))
    (should (>= (plist-get tadidy--place-layout :x1) (tadidy--place-view-width tadidy--ceiling)))))

;;;; Project district

(ert-deftest tadidy-rooms2-test-district-read ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-rooms2-test--district
    (tadidy-rooms2-test--enter room 'district)
    (should (equal "Jeudi 8 octobre › Atlas" (car (nth 0 rary--hud))))
    ;; A block for each keyword, in the order of the file, with its sign.
    (should (equal '("TODO" "NEXT" "WAIT" "DONE" "CANCELLED")
                   (mapcar #'car (plist-get tadidy--place-layout :blocks))))
    (should (tadidy-rooms-test--item "CANCELLED"))
    ;; The houses: the entries with a keyword at any level, an image for each state.
    (let ((houses (seq-filter (lambda (it) (plist-get it :marker)) (plist-get tadidy--place-layout :items))))
      (should (equal '(("Maquette" district-house-todo) ("Recette" district-house-todo)
                       ("Schéma" district-house-doing) ("Retour client" district-house-wait)
                       ("Cahier des charges" district-house-done))
                     (mapcar (lambda (it) (list (plist-get it :title) (plist-get it :asset))) houses))))
    (should-not (tadidy-rooms-test--item "Notes"))
    ;; The second open keyword is in work, whatever its name.
    (should (eq 'district-house-doing (tadidy--house "B" '("A" "B" "C") '("D"))))
    (should (eq 'district-house-todo (tadidy--house "C" '("A" "B" "C") '("D"))))
    (should (eq 'district-house-wait (tadidy--house "ATTENTE" '("A" "ATTENTE") nil)))
    (should (eq 'district-house-doing (tadidy--house "EN-COURS" '("A" "B" "EN-COURS") nil)))))

(ert-deftest tadidy-rooms2-test-district-verbs ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-rooms2-test--district
    (tadidy-rooms2-test--enter room 'district)
    (let* ((blocks (plist-get tadidy--place-layout :blocks))
           (middle (lambda (word) (let ((b (assoc word blocks))) (/ (+ (nth 1 b) (nth 2 b)) 2.0)))))
      ;; A drag to another block changes the state with org-todo.
      (let ((id (tadidy-rooms-test--item "Maquette")))
        (should (tadidy--movable-p id))
        (tadidy-rooms2-test--drag id (funcall middle "WAIT") 0))
      (should (string-search "* WAIT Maquette" (tadidy-rooms2-test--text room)))
      (should (equal "WAIT : Maquette" (tadidy-test--toast)))
      (should (eq 'district-house-wait (plist-get (tadidy--item (tadidy-rooms-test--item "Maquette")) :asset)))
      ;; A drop in its own block changes nothing.
      (tadidy-rooms2-test--drag (tadidy-rooms-test--item "Maquette") (funcall middle "WAIT") 0)
      (should (equal "WAIT : Maquette" (tadidy-test--toast)))
      (tadidy-undo)
      (should (equal tadidy-rooms2-test--district (tadidy-rooms2-test--text room)))
      ;; To a done keyword: the party of a done entry.
      (let ((parties 0))
        (cl-letf (((symbol-function 'tadidy--celebrate) (lambda (&rest _) (cl-incf parties))))
          (tadidy-rooms2-test--drag (tadidy-rooms-test--item "Recette") (funcall middle "CANCELLED") 0))
        (should (= 1 parties)))
      (should (string-search "* CANCELLED Recette" (tadidy-rooms2-test--text room)))
      (tadidy-undo))
    ;; t marks done.
    (setq tadidy--at (tadidy-rooms-test--item "Schéma"))
    (tadidy-done)
    (should (string-search "* DONE Schéma" (tadidy-rooms2-test--text room)))
    (should (eq 'district-house-done (plist-get (tadidy--item (tadidy-rooms-test--item "Schéma")) :asset)))
    (tadidy-undo)
    (should (equal tadidy-rooms2-test--district (tadidy-rooms2-test--text room)))
    ;; RET opens the sheet.
    (tadidy--activate (tadidy-rooms-test--item "Retour client"))
    (should (equal "Retour client" (plist-get (rary-panel) :title)))
    (rary-hide-panel)
    ;; c makes a TODO entry at the end of the file.
    (tadidy-capture)
    (should (equal "Nouvelle entrée" (plist-get (rary-panel) :title)))
    (tadidy-test--press 'create 'title "Livraison")
    (should (equal (concat tadidy-rooms2-test--district "* TODO Livraison\n") (tadidy-rooms2-test--text room)))
    (should (tadidy-rooms-test--item "Livraison"))
    (tadidy-undo)
    (should (equal tadidy-rooms2-test--district (tadidy-rooms2-test--text room)))))

;;;; Ways in

(ert-deftest tadidy-rooms2-test-ways-in ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-rooms2-test--district
    ;; A file of the rooms without a kind is a palace.
    (with-temp-file (expand-file-name "memoire.org" tadidy-rooms-directory)
      (insert "* Entrée\n"))
    ;; The doors of the sewer open the district and the palace.
    (tadidy-rooms-test--stand "d0:manhole")
    (tadidy-down)
    (tadidy-rooms-test--stand (tadidy-rooms-test--item "Atlas"))
    (tadidy-up)
    (should (eq 'district (plist-get (car tadidy--places) :kind)))
    (should (equal "Jeudi 8 octobre › Souterrain › Atlas" (car (nth 0 rary--hud))))
    (tadidy-leave)
    (tadidy-rooms-test--stand (tadidy-rooms-test--item "memoire"))
    (tadidy-up)
    (should (eq 'palace (plist-get (car tadidy--places) :kind)))
    (should (tadidy-rooms2-test--room "Entrée"))
    (tadidy--to-road)
    ;; An entry with TADIDY_ROOM opens its room, with no toast.
    (with-current-buffer (find-buffer-visiting file)
      (goto-char (point-min))
      (search-forward "* TODO Appeler Rado")
      (org-entry-put nil "TADIDY_ROOM" "atlas.org")
      (save-buffer))
    (tadidy--build t)
    (tadidy-rooms-test--stand (tadidy-rooms-test--item "Appeler Rado"))
    (tadidy-up)
    (should (equal '(district) (mapcar (lambda (p) (plist-get p :kind)) tadidy--places)))
    ;; The breadcrumb gives the #+TITLE of the file of the room.
    (should (equal "Jeudi 8 octobre › Atlas" (car (nth 0 rary--hud))))
    (should-not (equal "Salle bientôt disponible" (tadidy-test--toast)))
    ;; The help line of the district.
    (should (string-search "glisser : changer l'état" (tadidy--place-help-line)))))

(ert-deftest tadidy-rooms2-test-new-room-day ()
  (tadidy-rooms-test--with-game
    (let ((before (tadidy-rooms-test--org))
          (room (expand-file-name "projet-atlas.org" tadidy-rooms-directory)))
      ;; Plus… of the menu of a day, then the tile Autre…: the room file
      ;; and an entry at the time of the click, in one undo step.
      (tadidy--menu nil (tadidy-time-x 630) -10)
      (tadidy-test--press 'run 'do 'other)
      (let ((this-command 'rary-panel-click))
        (tadidy-test--set 'kind 'other))
      (should (equal "Nouvelle salle" (plist-get (rary-panel) :title)))
      (tadidy-test--press 'create 'name "Projet Atlas" 'kind 'district)
      (should (file-exists-p room))
      (should (string-match-p (concat "^\\* Projet Atlas\nSCHEDULED: <2026-10-08 [^ >]+ 10:30>\n"
                                      ":PROPERTIES:\n:TADIDY_ROOM: projet-atlas.org\n:END:\n")
                              (tadidy-rooms-test--org)))
      (should (equal "Salle créée : Projet Atlas" (tadidy-test--toast)))
      (should (equal '(district) (mapcar (lambda (p) (plist-get p :kind)) tadidy--places)))
      ;; Out of the room, the entry is on the day and opens the room.
      (tadidy--to-road)
      (should (tadidy--use (tadidy-rooms-test--item "Projet Atlas")))
      (should (equal '(district) (mapcar (lambda (p) (plist-get p :kind)) tadidy--places)))
      (tadidy--to-road)
      ;; The undo deletes the entry; the room file stays.
      (tadidy-undo)
      (should (equal before (tadidy-rooms-test--org)))
      (should (file-exists-p room))
      (when-let* ((buf (find-buffer-visiting room)))
        (kill-buffer buf))
      ;; A target that Tadidy does not read: the panel of the file comes
      ;; first, and its Annuler makes no room file.
      (let ((tadidy-capture-target (list 'file (expand-file-name "ailleurs.org" dir))))
        (tadidy--new-room-panel 630 (list 10 8 2026))
        (tadidy-test--press 'create 'name "Grenier")
        (should (equal "Où créer les entrées ?" (plist-get (rary-panel) :title)))
        (tadidy-test--press 'back)
        (should-not (file-exists-p (expand-file-name "grenier.org" tadidy-rooms-directory)))
        (should (equal before (tadidy-rooms-test--org)))))))

(ert-deftest tadidy-rooms2-test-new-room-no-date ()
  (tadidy-rooms-test--with-game
    (let ((before (tadidy-rooms-test--org))
          (room (expand-file-name "cave.org" tadidy-rooms-directory)))
      ;; Without DATE (the sewer): the room file only, no entry.
      (tadidy--new-room-panel)
      (tadidy-test--press 'create 'name "Cave")
      (should (file-exists-p room))
      (should (equal before (tadidy-rooms-test--org)))
      (should (equal "Salle créée : Cave" (tadidy-test--toast)))
      (should (equal '(palace) (mapcar (lambda (p) (plist-get p :kind)) tadidy--places)))
      (when-let* ((buf (find-buffer-visiting room)))
        (kill-buffer buf)))))

;;;; Nothing floats

(defconst tadidy-rooms2-test--ground
  (concat "\\`\\(sewer-\\(pipe\\|grate\\|door\\|crack\\)\\|room-exit\\|cave-\\(crystal\\|rock\\)"
          "\\|tower-base\\|workbench\\|palace-\\(column\\|arch\\|pedestal\\)"
          "\\|district-\\(street-lamp\\|house-[a-z]+\\)\\)\\'")
  "The assets of the props that stand on the ground of a place.")

(defun tadidy-rooms2-test--grounded ()
  "Check the props of the current place: each one on the ground stands on it.
Its bottom is on the line of the ground, at 1 unit at most.  A check
box of the workshop stands on the top of the workbench.  An object of
the palace stands on a surface, or it has a hold: see
`tadidy--palace-hold'.  Return the number of the props on the ground."
  (let ((n 0)
        (bench (nth 1 (plist-get tadidy--place-layout :bench))))
    (maphash (lambda (id node)
               (let ((asset (replace-regexp-in-string
                             "\\(-dark\\)?\\(@[0-9]\\)?\\'" ""
                             (file-name-base (or (plist-get node :image) ""))))
                     (bottom (+ (plist-get node :y) (plist-get node :h))))
                 (when (string-match-p tadidy-rooms2-test--ground asset)
                   (cl-incf n)
                   (should (equal (list id 0) (list id (round bottom)))))
                 (when (plist-get (plist-get (plist-get node :data) :entry) :check)
                   (should (equal (list id bench) (list id (round bottom)))))
                 (when-let* ((item (and (plist-get (plist-get (plist-get node :data) :entry) :object)
                                        (tadidy--item id))))
                   (should (or (plist-get item :hang)
                               (tadidy-motion-surface-at tadidy--world (+ (plist-get node :x) (/ (plist-get node :w) 2.0))
                                                         (round bottom)))))))
             tadidy--nodes)
    n))

(ert-deftest tadidy-rooms2-test-grounded ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-rooms2-test--district
    (with-temp-file (expand-file-name "memoire.org" tadidy-rooms-directory)
      (insert tadidy-rooms2-test--palace))
    ;; The road: the hatch of a secret entry on the ground lies on the
    ;; ground, at its right.  On a cloud, it is a slit under the entry,
    ;; on the cloud, behind the entry.
    (with-current-buffer (find-buffer-visiting (car org-agenda-files))
      (goto-char (point-min))
      (search-forward "* TODO Lire RFC")
      (org-entry-put nil "TADIDY_SECRET" "t")
      (org-end-of-meta-data t)
      (insert "- [ ] Chapitre 2\n")
      (save-buffer))
    (tadidy-rooms-test--put "* TODO Migration DB" "TADIDY_SECRET" "t")
    (let ((hatches (seq-filter (lambda (n) (string-prefix-p "d0:hatch" (rary-node-id n))) (rary-nodes))))
      (should (= 2 (length hatches)))
      (dolist (h hatches)
        (let* ((it (plist-get (plist-get (gethash (rary-node-id h) tadidy--nodes) :data) :hidden))
               (entry (tadidy--item (tadidy-rooms-test--item (plist-get it :subtitle))))
               (bottom (+ (plist-get entry :y) (plist-get entry :h))))
          (should (= bottom (+ (rary-node-y h) (rary-node-h h))))
          (if (plist-get entry :floating)
              (progn
                (should (equal "Lire RFC" (plist-get entry :title)))
                (should (string-match-p "room-hatch-slit" (rary-node-image h)))
                (should (<= (- (plist-get entry :x) tadidy--room) (rary-node-x h)))
                (should (<= (+ (rary-node-x h) (rary-node-w h))
                            (+ (plist-get entry :x) (plist-get entry :w) tadidy--room)))
                ;; Behind the entry.
                (should (< (seq-position (rary-nodes) h)
                           (seq-position (rary-nodes) (rary-node (tadidy-rooms-test--item "Lire RFC")))))
                ;; A hole in the cloud: the cloud in front hides the
                ;; player, that fades in it (a depth below its height).
                (tadidy--secret-found (rary-node-id h))
                (let ((d (tadidy--hole-front (rary-node-id h))))
                  (should (< 0 d (cdr (tadidy--player-size)))))
                (should (seq-some (lambda (d) (and (eq 'front (car d))
                                                   (<= (abs (- bottom (nth 1 (nth 2 d))))
                                                       (/ 1.0 (nth 2 (rary-view))))))
                                  rary--decor))
                (tadidy--hole-close)
                (should-not tadidy--hole))
            (should (= 0 bottom))
            (should (equal "Migration DB" (plist-get entry :title)))))))
    (tadidy-rooms-test--put "* TODO Migration DB" "TADIDY_SECRET" "nil")
    (tadidy--enter (list :kind 'sewer))
    (should (> (tadidy-rooms2-test--grounded) 5))
    (tadidy--to-road)
    (tadidy-rooms-test--enter-workshop)
    ;; The exit, the base of the tower and one workbench for two boxes.
    (should (= (tadidy-rooms2-test--grounded) 3))
    (should (= 2 (length (seq-filter (lambda (it) (plist-get it :check)) (plist-get tadidy--place-layout :items)))))
    (let ((place (car tadidy--places)))
      (tadidy--to-road)
      (tadidy--enter (append '(:look cave) place)))
    (should (eq 'cave (tadidy--place-look (car tadidy--places))))
    (should (> (tadidy-rooms2-test--grounded) 3))
    (tadidy--to-road)
    (tadidy-rooms2-test--enter room 'district)
    (should (> (tadidy-rooms2-test--grounded) 5))
    (tadidy--to-road)
    ;; The rooms of a house have no arch and no column: the check is on the objects.
    (tadidy-rooms2-test--enter (expand-file-name "memoire.org" tadidy-rooms-directory) 'palace)
    (should (= 0 (tadidy-rooms2-test--grounded)))))

(provide 'tadidy-rooms2-test)
;;; tadidy-rooms2-test.el ends here
