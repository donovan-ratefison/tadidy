;;; tadidy-palace-home-test.el --- Tests of the objects, the catalogue and the room templates of the palace  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the memory palace with one kind of object: the path of
;; the memories (numbers, review, Remplir depuis Org), the place of a
;; drawing (floor, wall, ceiling, free), the surfaces of the drawings,
;; the catalogue and the tile bar of a category, the room templates
;; (the panel « Nouvelle pièce », the templates of the user,
;; « Enregistrer comme modèle », the first room of a new palace) and an
;; old object with TADIDY_FURNITURE.  Run with "make test", after
;; test/tadidy-test.el, test/tadidy-rooms-test.el,
;; test/tadidy-rooms2-test.el and test/tadidy-lot-a-test.el: the tests
;; use their macros.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defconst tadidy-palace-home-test--palace
  "#+TITLE: Maison
#+TADIDY_ROOM: palace
* Salon
** Lit
:PROPERTIES:
:TADIDY_X: 300
:TADIDY_Y: 0
:TADIDY_ASSET: home-lit
:END:
** Vase
:PROPERTIES:
:TADIDY_X: 300
:TADIDY_Y: -60
:TADIDY_ASSET: palace-obj-vase
:END:
*** Acheter du lait
** Fenêtre
:PROPERTIES:
:TADIDY_X: 600
:TADIDY_Y: -350
:TADIDY_ASSET: home-fenetre
:END:
* Cuisine
** Horloge
:PROPERTIES:
:TADIDY_X: 200
:TADIDY_Y: 0
:TADIDY_ASSET: palace-obj-horloge
:END:
*** Appeler le plombier
"
  "The palace of the tests: a bed, a vase on it, a window and a clock.
The vase and the clock have a memory.")

(defmacro tadidy-palace-home-test--with-palace (&rest body)
  "Run BODY in the palace of `tadidy-palace-home-test--palace', in the mode Construire.
The variable `room' is the file of the palace."
  (declare (indent 0))
  `(tadidy-rooms2-test--with-room "maison.org" tadidy-palace-home-test--palace
     (tadidy-rooms2-test--enter room 'palace)
     (tadidy-build)
     (should (tadidy--building-p))
     ,@body))

(defun tadidy-palace-home-test--kind (label)
  "Return the drawing LABEL of `tadidy--palace-catalogue'."
  (seq-some (lambda (category) (assoc label (cdr category))) tadidy--palace-catalogue))

(defun tadidy-palace-home-test--sign (title)
  "Return the subtitle of the sign of the room TITLE."
  (plist-get (seq-find (lambda (it) (and (eq 'room-sign (plist-get it :asset)) (equal title (plist-get it :title))))
                       (plist-get tadidy--place-layout :items))
             :subtitle))

(ert-deftest tadidy-palace-home-test-catalogue ()
  (should (equal '("Chambre" "Salon" "Cuisine" "Salle de bain" "Bureau" "Jardin" "Entrée" "Palais")
                 (mapcar #'car tadidy--palace-catalogue)))
  (let ((drawings (mapcan (lambda (c) (copy-sequence (cdr c))) tadidy--palace-catalogue)))
    (should (= 41 (seq-count (lambda (d) (string-prefix-p "home-" (symbol-name (nth 1 d)))) drawings)))
    (should (= 58 (length drawings)))
    (pcase-dolist (`(,_ ,asset ,place ,top) drawings)
      (should (assq asset tadidy--asset-size))
      (should (memq place '(floor wall ceiling free)))
      (should (or (null top) (numberp top)))))
  (should (equal '(floor . 55) (tadidy--palace-place 'home-lit)))
  (should (equal '(wall) (tadidy--palace-place 'palace-pin)))
  (should (equal '(ceiling) (tadidy--palace-place 'palace-obj-lanterne)))
  (should (equal '(free) (tadidy--palace-place "/tmp/photo.png")))
  (should (equal '(free) (tadidy--palace-place 'task)))
  (should (equal '(220 . 110) (tadidy--size 'home-lit nil)))
  ;; Without its file, a drawing of the catalogue keeps its size.
  (should (eq 'home-lit (tadidy-asset-for '(:title "Lit" :asset-name home-lit)))))

(ert-deftest tadidy-palace-home-test-path ()
  (tadidy-palace-home-test--with-palace
    ;; The numbers count the objects with a memory, in the order of the file.
    (should (equal '((1 . "Vase") (2 . "Horloge")) (tadidy-lot-a-test--numbers)))
    (should (equal '("Horloge") (tadidy-lot-a-test--thread)))
    (should (equal "Lit" (tadidy--object-title (tadidy-lot-e-test--layout-item "Lit"))))
    (should (equal "2 · Horloge" (tadidy--object-title (tadidy-lot-e-test--layout-item "Horloge"))))
    (should (equal '((1 "Acheter du lait") (2 "Appeler le plombier"))
                   (mapcar (lambda (s) (list (nth 0 s) (nth 2 s)))
                           (tadidy--revise-steps (plist-get tadidy--place-layout :items)))))
    ;; The walk stops on the landmarks only.
    (let (stops)
      (cl-letf (((symbol-function 'tadidy--review-run)
                 (lambda (_x0 _x1 _speed _stop s) (setq stops s))))
        (tadidy--palace-tour))
      (should (equal '("Vase" "Horloge") (mapcar (lambda (s) (plist-get (tadidy--item (cdr s)) :title)) stops))))
    ;; The sign gives the objects and the memories of its room.
    (should (equal "Pièce · 3 objets · 1 souvenir" (tadidy-palace-home-test--sign "Salon")))
    (should (equal "Pièce · 1 objet · 1 souvenir" (tadidy-palace-home-test--sign "Cuisine")))
    ;; RET on an object without a memory: the panel « Souvenir ».
    (tadidy--activate (tadidy-rooms-test--item "Lit"))
    (should (equal "Souvenir" (plist-get (rary-panel) :title)))
    (should (equal "Lit" (plist-get (rary-panel) :subtitle)))
    (rary-hide-panel)
    ;; While the user gives the order, any object of the clicks has a number.
    (tadidy--reorder-start)
    (tadidy--reorder-add (tadidy-rooms-test--item "Fenêtre"))
    (tadidy--reorder-add (tadidy-rooms-test--item "Vase"))
    (should (equal '((1 . "Fenêtre") (2 . "Vase")) (tadidy-lot-a-test--numbers)))
    (setq tadidy--reorder nil)
    (tadidy--palace-redraw)
    ;; Without the mode Construire: the same numbers.
    (tadidy-build)
    (should (equal '((1 . "Vase") (2 . "Horloge")) (tadidy-lot-a-test--numbers)))))

(ert-deftest tadidy-palace-home-test-fill ()
  (tadidy-palace-home-test--with-palace
    ;; The titles go to the first objects in the order of the file, memories or not.
    (should (= 3 (tadidy--palace-fill room '("Un" "Deux" "Trois"))))
    (let ((text (tadidy-rooms2-test--text room)))
      (should (string-search ":TADIDY_ASSET: home-lit\n:END:\n*** Un\n" text))
      (should (string-search ":TADIDY_ASSET: palace-obj-vase\n:END:\n*** Deux\n" text))
      (should-not (string-search "Acheter du lait" text))
      (should (string-search ":TADIDY_ASSET: home-fenetre\n:END:\n*** Trois\n" text))
      (should (string-search "*** Appeler le plombier" text)))
    (should (equal '((1 . "Lit") (2 . "Vase") (3 . "Fenêtre") (4 . "Horloge")) (tadidy-lot-a-test--numbers)))
    (tadidy-undo)
    (should (equal tadidy-palace-home-test--palace (tadidy-rooms2-test--text room)))))

(ert-deftest tadidy-palace-home-test-places ()
  (let ((world (tadidy--world-of '(:platforms ((100 -80 70))))))
    (should (equal '(nil . 0) (tadidy--palace-hold world 500 -300 110 -760 'home-lit)))
    (should (equal '(fixed . -300) (tadidy--palace-hold world 500 -300 150 -760 'home-fenetre)))
    (should (equal '(fixed . -10) (tadidy--palace-hold world 500 -10 150 -760 'home-fenetre)))
    (should (equal '(ceiling . -300) (tadidy--palace-hold world 500 -300 100 -760 'palace-obj-lanterne)))
    (should (equal '(nil . -80) (tadidy--palace-hold world 135 -100 90 -760 'palace-obj-vase))))
  (tadidy-palace-home-test--with-palace
    (let ((x0 (tadidy-lot-a-test--x0 "Cuisine")))
      ;; A floor object made in the air stands on the floor.
      (tadidy--object-create (+ x0 500) -300 "Table" nil (tadidy-palace-home-test--kind "Table"))
      (should (string-search "** Table\n:PROPERTIES:\n:TADIDY_X: 500\n:TADIDY_Y: 0\n:TADIDY_ASSET: home-table\n"
                             (tadidy-rooms2-test--text room)))
      ;; Dragged up, it stays on the floor.
      (tadidy-rooms2-test--drag (tadidy-rooms-test--item "Table") (+ x0 520) -300)
      (should (string-search "** Table\n:PROPERTIES:\n:TADIDY_X: 520\n:TADIDY_Y: 0\n"
                             (tadidy-rooms2-test--text room)))
      (should (equal (cons (+ x0 520) 0) (tadidy-rooms2-test--foot (tadidy-rooms-test--item "Table"))))
      ;; The window stays at its height, with no hanger.
      (let ((window (tadidy-rooms-test--item "Fenêtre"))
            (salon (tadidy-lot-a-test--x0 "Salon")))
        (should (eq 'fixed (plist-get (tadidy--item window) :hang)))
        (should (equal (cons (+ salon 600) -350) (tadidy-rooms2-test--foot window)))
        (tadidy-rooms2-test--drag window (+ salon 650) -20)
        (should (string-search ":TADIDY_X: 650\n:TADIDY_Y: -20\n:TADIDY_ASSET: home-fenetre"
                               (tadidy-rooms2-test--text room)))
        (should (eq 'fixed (plist-get (tadidy--item (tadidy-rooms-test--item "Fenêtre")) :hang))))
      ;; No nail and no wire: only the dashes of the red thread are lines.
      (should-not (seq-some (lambda (d) (and (eq 'line (nth 1 d)) (eq 'back (car d)))) rary--decor))
      ;; A lantern hangs on a chain, at its height.
      (tadidy--object-create (+ x0 700) -300 "Lanterne" nil (tadidy-palace-home-test--kind "Lanterne"))
      (let ((lantern (tadidy--item (tadidy-rooms-test--item "Lanterne"))))
        (should (eq 'ceiling (plist-get lantern :hang)))
        (should (= -300 (+ (plist-get lantern :y) (plist-get lantern :h))))))))

(ert-deftest tadidy-palace-home-test-surface ()
  (tadidy-palace-home-test--with-palace
    (let ((x0 (tadidy-lot-a-test--x0 "Salon"))
          (vase (tadidy-rooms-test--item "Vase")))
      ;; The top of the bed is a platform, 55 units above the floor.
      (should (member (list (+ x0 190) -55 220) (plist-get tadidy--place-layout :platforms)))
      ;; The vase stands on the bed, its bottom at -55.
      (should (equal (cons (+ x0 300) -55) (tadidy-rooms2-test--foot vase)))
      (should-not (plist-get (tadidy--item vase) :hang))
      ;; A drop just above the bed: on the bed.
      (tadidy-rooms2-test--drag vase (+ x0 250) -80)
      (should (string-search ":TADIDY_X: 250\n:TADIDY_Y: -55\n:TADIDY_ASSET: palace-obj-vase"
                             (tadidy-rooms2-test--text room)))
      ;; A floor object never goes on a surface.
      (tadidy--object-create (+ x0 320) -70 "Coffre" nil (tadidy-palace-home-test--kind "Coffre"))
      (should (= 0 (cdr (tadidy-rooms2-test--foot (tadidy-rooms-test--item "Coffre"))))))))

(ert-deftest tadidy-palace-home-test-tiles ()
  (tadidy-palace-home-test--with-palace
   (let ((tadidy--category nil))
    (let ((tiles (tadidy--build-tiles)))
      ;; The category first, then its drawings, Importer, a gap, Fond.
      (should (equal '("Palais" category) (seq-take (car tiles) 2)))
      (should (equal (mapcar #'car (cdr (assoc "Palais" tadidy--palace-catalogue)))
                     (mapcar #'car (seq-subseq tiles 1 18))))
      (should (equal '("Importer une image…" nil "Fond de la pièce…") (mapcar #'car (last tiles 3)))))
    ;; The name of the category is above its tile.
    (should (seq-some (lambda (it) (equal "Palais" (car it))) rary--hud))
    ;; The hover gives the place of the drawing.
    (let (said)
      (cl-letf (((symbol-function 'tadidy--tile-at)
                 (lambda (_x _y) (assoc "Socle" (tadidy--build-tiles))))
                ((symbol-function 'message)
                 (lambda (format &rest args) (setq said (apply #'format-message format args)))))
        (let ((tadidy--tile-shown nil))
          (tadidy--tile-hover 0 0)))
      (should (equal "Socle : clic, puis clic dans la pièce pour le poser · au sol" said)))
    ;; The tile of the category shows the menu of the categories.
    (tadidy--tile-press (car (tadidy--build-tiles)))
    (should (equal "Catégorie" (plist-get (rary-panel) :title)))
    (should (equal '("Chambre" "Salon" "Cuisine" "Salle de bain" "Bureau" "Jardin" "Entrée" "Palais" "Mes images")
                   (tadidy-test--labels 'do)))
    (tadidy-test--press 'run 'do "Chambre")
    (should (equal "Chambre" tadidy--category))
    (should (equal '("Chambre" "Lit" "Table de chevet")
                   (mapcar #'car (seq-take (tadidy--build-tiles) 3))))
    ;; The panel of a new object has the drawings of the category.
    (should (equal "Lit" (plist-get (nth 0 (tadidy--object-drawings nil)) :label)))
    (setq tadidy--category nil)
    ;; A room of a template: the category of its template.
    (with-current-buffer (find-buffer-visiting room)
      (goto-char (point-min))
      (search-forward "* Salon\n")
      (insert ":PROPERTIES:\n:TADIDY_TEMPLATE: salle-de-bain\n:END:\n"))
    (tadidy--place-draw (tadidy--place-read (car tadidy--places)) nil t)
    (should (equal "Salle de bain" (tadidy--palace-category)))
    ;; The bar follows the player from room to room.
    (tadidy--tile-room-check)
    (should (seq-some (lambda (it) (equal "Salle de bain" (car it))) rary--hud))
    (setf (tadidy-motion-state-x tadidy--body) (float (+ (tadidy-lot-a-test--x0 "Cuisine") 100)))
    (tadidy--tile-room-check)
    (should (seq-some (lambda (it) (equal "Palais" (car it))) rary--hud))
    (should-not (seq-some (lambda (it) (equal "Salle de bain" (car it))) rary--hud)))))

(defmacro tadidy-palace-home-test--with-templates (&rest body)
  "Run BODY in the palace of the tests, with an empty directory of the templates of the user."
  (declare (indent 0))
  `(tadidy-palace-home-test--with-palace
     (let ((tadidy-room-templates-directory (expand-file-name "my-templates/" dir)))
       ,@body)))

(ert-deftest tadidy-palace-home-test-room-from-template ()
  (tadidy-palace-home-test--with-templates
    (tadidy--room-panel)
    (should (equal "Nouvelle pièce" (plist-get (rary-panel) :title)))
    ;; A tile for each template, the empty room first.
    (should (equal '("Pièce" "Bureau" "Chambre" "Cuisine" "Entrée" "Jardin" "Salle de bain" "Salon")
                   (tadidy-test--labels 'template)))
    (should (equal "Pièce" (alist-get 'title (rary-panel-values))))
    ;; The title follows the tile; a room Salon exists: Salon 2.
    (tadidy-test--set 'template "salon")
    (should (equal "Salon 2" (alist-get 'title (rary-panel-values))))
    (tadidy-test--set 'template "chambre")
    (should (equal "Chambre" (alist-get 'title (rary-panel-values))))
    ;; A title of the user stays.
    (tadidy-test--set 'title "Chambre d'amis" 'template "salon")
    (should (equal "Chambre d'amis" (alist-get 'title (rary-panel-values))))
    (tadidy-test--press 'create 'template "chambre")
    (let ((text (tadidy-rooms2-test--text room))
          (template (with-temp-buffer
                      (insert-file-contents (expand-file-name "chambre.org" tadidy--template-directory))
                      (goto-char (point-min))
                      (re-search-forward "^\\* .*\n")
                      (buffer-substring (point) (point-max)))))
      (should (string-suffix-p (concat "* Chambre d'amis\n" template) text))
      (should (string-search ":TADIDY_DECOR: rose\n:TADIDY_WIDTH: 1100\n:TADIDY_TEMPLATE: chambre\n" text)))
    (should (equal "Pièce créée : Chambre d'amis" (tadidy-test--toast)))
    ;; The player is in the new room.
    (should (equal "Chambre d'amis" (nth 3 (tadidy--palace-room-at (tadidy-motion-state-x tadidy--body)))))
    (let ((objects (plist-get (car (last (tadidy--palace-rooms (find-buffer-visiting room)))) :objects)))
      (should (= 8 (length objects)))
      (should (equal "Lit" (plist-get (nth 5 objects) :title)))
      (should (equal '(640 . 0) (plist-get (nth 5 objects) :at))))
    ;; One undo step.
    (tadidy-undo)
    (should (equal tadidy-palace-home-test--palace (tadidy-rooms2-test--text room)))))

(ert-deftest tadidy-palace-home-test-user-template ()
  (tadidy-palace-home-test--with-templates
    (make-directory tadidy-room-templates-directory t)
    (with-temp-file (expand-file-name "chambre.org" tadidy-room-templates-directory)
      (insert "#+TITLE: Ma chambre\n#+TADIDY_ICON: home-armoire\n* Ma chambre\n** Armoire\n"))
    (let ((templates (tadidy--room-templates)))
      (should (= 1 (seq-count (lambda (tpl) (equal "chambre" (car tpl))) templates)))
      (should (equal (list "chambre" "Ma chambre" 'home-armoire
                           (expand-file-name "chambre.org" tadidy-room-templates-directory))
                     (assoc "chambre" templates))))))

(ert-deftest tadidy-palace-home-test-save-template ()
  (tadidy-palace-home-test--with-templates
    (with-current-buffer (find-buffer-visiting room)
      (goto-char (point-min))
      (search-forward "*** Acheter du lait\n")
      (insert "Une note\n**** Détail\n"))
    (tadidy--palace-redraw)
    (let ((file (expand-file-name "salon.org" tadidy-room-templates-directory))
          (salon (tadidy-rooms2-test--room "Salon"))
          (want (concat "#+TITLE: Salon\n#+TADIDY_ICON: home-lit\n* Salon\n"
                        ":PROPERTIES:\n:TADIDY_TEMPLATE: salon\n:END:\n"
                        "** Lit\n:PROPERTIES:\n:TADIDY_X: 300\n:TADIDY_Y: 0\n:TADIDY_ASSET: home-lit\n:END:\n"
                        "** Vase\n:PROPERTIES:\n:TADIDY_X: 300\n:TADIDY_Y: -60\n:TADIDY_ASSET: palace-obj-vase\n:END:\n"
                        "** Fenêtre\n:PROPERTIES:\n:TADIDY_X: 600\n:TADIDY_Y: -350\n:TADIDY_ASSET: home-fenetre\n:END:\n")))
      (tadidy--save-template salon)
      (should (equal want (with-temp-buffer (insert-file-contents file) (buffer-string))))
      (should (equal "Modèle enregistré : Salon" (tadidy-test--toast)))
      ;; The template shows in the panel at once.
      (should (equal file (nth 3 (assoc "salon" (tadidy--room-templates)))))
      ;; The file exists: a panel asks first.
      (with-temp-file file (insert "old"))
      (tadidy--save-template salon)
      (should (equal "Remplacer le modèle" (plist-get (rary-panel) :title)))
      (tadidy-test--press 'back)
      (should (equal "old" (with-temp-buffer (insert-file-contents file) (buffer-string))))
      (tadidy--save-template salon)
      (tadidy-test--press 'replace)
      (should (equal want (with-temp-buffer (insert-file-contents file) (buffer-string))))
      ;; The menu of the background has the row.
      (tadidy--menu nil (+ (car salon) 100) -300)
      (should (tadidy-test--option 'do "Enregistrer comme modèle…"))
      (rary-hide-panel))))

(ert-deftest tadidy-palace-home-test-new-palace ()
  (tadidy-rooms-test--with-game
    (let* ((tadidy-room-templates-directory (expand-file-name "my-templates/" dir))
           (palace (tadidy--create-room "Maison" 'palace))
           (text (with-temp-buffer (insert-file-contents palace) (buffer-string))))
      (should (string-prefix-p "#+TITLE: Maison\n#+TADIDY_ROOM: palace\n* Entrée\n:PROPERTIES:\n:TADIDY_DECOR: marbre\n"
                               text))
      (should (string-search ":TADIDY_TEMPLATE: entree\n" text))
      (tadidy-rooms2-test--enter palace 'palace)
      (should (equal '("Entrée") (mapcar (lambda (r) (nth 3 r)) (plist-get tadidy--place-layout :rooms))))
      (should (= 7 (length (tadidy-rooms2-test--objects))))
      (should (equal "Pièce · 7 objets · 0 souvenir" (tadidy-palace-home-test--sign "Entrée")))
      (when-let* ((buf (find-buffer-visiting palace)))
        (kill-buffer buf)))))

(ert-deftest tadidy-palace-home-test-shipped-templates ()
  (let ((files (directory-files tadidy--template-directory t "\\.org\\'"))
        (catalogue (mapcan (lambda (c) (mapcar (lambda (d) (nth 1 d)) (cdr c))) tadidy--palace-catalogue)))
    (should (equal '("bureau" "chambre" "cuisine" "entree" "jardin" "salle-de-bain" "salon" "vide")
                   (mapcar #'file-name-base files)))
    (dolist (file files)
      (with-temp-buffer
        (insert-file-contents file)
        (org-mode)
        (let ((name (file-name-base file))
              (rooms (tadidy--palace-rooms (current-buffer))))
          (should (= 1 (length rooms)))
          (should-not (save-excursion (goto-char (point-min)) (re-search-forward "^\\*\\*\\* " nil t)))
          (goto-char (point-min))
          (should (equal name (org-entry-get (progn (re-search-forward "^\\* ") (point)) "TADIDY_TEMPLATE")))
          (let ((objects (plist-get (car rooms) :objects)))
            (unless (equal name "vide")
              (should (<= 5 (length objects) 10))
              (should (>= (plist-get (car rooms) :width) 1000)))
            (dolist (o objects)
              (should (plist-get o :at))
              (should (assq (plist-get o :asset-name) tadidy--asset-size))
              (should (memq (plist-get o :asset-name) catalogue)))
            ;; From the left to the right.
            (should (equal (mapcar (lambda (o) (car (plist-get o :at))) objects)
                           (sort (mapcar (lambda (o) (car (plist-get o :at))) objects) #'<)))))))))

(ert-deftest tadidy-palace-home-test-old-furniture ()
  (tadidy-rooms2-test--with-room "maison.org"
      "#+TITLE: Maison\n#+TADIDY_ROOM: palace\n* Salon\n** Socle\n:PROPERTIES:\n:TADIDY_X: 300\n:TADIDY_Y: 0\n:TADIDY_ASSET: palace-pedestal\n:TADIDY_FURNITURE: t\n:END:\n*** Clé du garage\n"
    (tadidy-rooms2-test--enter room 'palace)
    (let ((socle (tadidy-lot-e-test--layout-item "Socle")))
      ;; A normal object: its memory, its number, its drawing on the floor.
      (should (equal "Clé du garage" (plist-get (plist-get socle :memory) :title)))
      (should (equal "Objet" (plist-get socle :subtitle)))
      (should (eq 'palace-pedestal (plist-get socle :asset)))
      (should (= 0 (+ (plist-get socle :y) (plist-get socle :h))))
      (should (equal '((1 . "Socle")) (tadidy-lot-a-test--numbers)))
      (should (equal (list (list (+ (tadidy-lot-a-test--x0 "Salon") 265) -80 70))
                     (plist-get tadidy--place-layout :platforms))))))

(provide 'tadidy-palace-home-test)
;;; tadidy-palace-home-test.el ends here
