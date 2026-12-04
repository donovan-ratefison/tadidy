;;; tadidy-lot-a-test.el --- Tests of the mode Construire of the memory palace  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the mode Construire of the memory palace: the tile
;; bar, the objects put with a tile (their place in Org by x), a
;; drawing on the wall with no hold, the numbers and the red thread through the rooms, the
;; switch Fil rouge in the state, the new order of the path, the delete
;; of an object with its memory, the photo of a room, and the first
;; room of a new palace.  Run with "make test", after
;; test/tadidy-test.el, test/tadidy-rooms-test.el and
;; test/tadidy-rooms2-test.el: the tests use their macros.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defconst tadidy-lot-a-test--palace
  "#+TITLE: Maison
#+TADIDY_ROOM: palace
* Salon
** Canapé
:PROPERTIES:
:TADIDY_X: 100
:TADIDY_Y: 0
:END:
*** Acheter du lait
** Horloge
:PROPERTIES:
:TADIDY_X: 600
:TADIDY_Y: 0
:END:
*** Appeler le plombier
* Cuisine
** Four
:PROPERTIES:
:TADIDY_X: 300
:TADIDY_Y: 0
:END:
*** Préchauffer
"
  "The palace of the tests: two rooms, three objects, each one with a memory.")

(defmacro tadidy-lot-a-test--with-palace (&rest body)
  "Run BODY in the palace of `tadidy-lot-a-test--palace', in the mode Construire.
The variable `room' is the file of the palace."
  (declare (indent 0))
  `(tadidy-rooms2-test--with-room "maison.org" tadidy-lot-a-test--palace
     (tadidy-rooms2-test--enter room 'palace)
     (tadidy-build)
     (should (tadidy--building-p))
     ,@body))

(defun tadidy-lot-a-test--x0 (title)
  "Return the x of the left of the room TITLE."
  (car (tadidy-rooms2-test--room title)))

(defun tadidy-lot-a-test--tile (label)
  "Arm the tile LABEL of the tile bar."
  (setq tadidy--tile (seq-find (lambda (tile) (equal label (car tile))) (tadidy--build-tiles)))
  (should tadidy--tile))

(defun tadidy-lot-a-test--numbers ()
  "Return the (NUMBER . TITLE) of the number badges, from 1."
  (sort (delq nil (mapcar (lambda (n)
                            (when (string-suffix-p "-num" (rary-node-id n))
                              (cons (string-to-number (file-name-base (rary-node-image n)))
                                    (plist-get (tadidy--item (plist-get (rary-node-data n) :of)) :title))))
                          (rary-nodes)))
        :key #'car))

(defun tadidy-lot-a-test--thread ()
  "Return the objects at the heads of the red thread, in the order of the path.
A head is a triangle of the layer `front' in the color of the thread,
with its tip on the edge of its object."
  (let ((color (if (tadidy--dark-p) (cdr tadidy--thread-colors) (car tadidy--thread-colors))))
    (delq nil (mapcar (lambda (d)
                        (when (and (eq 'front (nth 0 d)) (eq 'path (nth 1 d)) (equal (list color 0.9) (nth 3 d)))
                          (pcase-let ((`(,x ,y) (nth 2 d)))
                            (plist-get (seq-find (lambda (it)
                                                   (and (plist-get it :object)
                                                        (<= (- (plist-get it :x) 5) x (+ (plist-get it :x) (plist-get it :w) 5))
                                                        (<= (- (plist-get it :y) 5) y (+ (plist-get it :y) (plist-get it :h) 5))))
                                                 (plist-get tadidy--place-layout :items))
                                       :title))))
                      rary--decor))))

(ert-deftest tadidy-lot-a-test-first-room ()
  (tadidy-rooms-test--with-game
    (let ((palace (tadidy--create-room "Maison" 'palace))
          (district (tadidy--create-room "Projet" 'district)))
      ;; The first room is the room of the template « entree »: see tadidy-palace-home-test.
      (should (string-prefix-p "#+TITLE: Maison\n#+TADIDY_ROOM: palace\n* Entrée\n:PROPERTIES:\n"
                               (with-temp-buffer (insert-file-contents palace) (buffer-string))))
      ;; A district has no room.
      (should (equal "#+TITLE: Projet\n#+TADIDY_ROOM: district\n"
                     (with-temp-buffer (insert-file-contents district) (buffer-string))))
      ;; Nouvel objet of a new palace: the panel of an object, not of a room.
      (tadidy-rooms2-test--enter palace 'palace)
      (should (equal '("Entrée") (mapcar (lambda (r) (nth 3 r)) (plist-get tadidy--place-layout :rooms))))
      (tadidy--object-panel)
      (should (equal "Nouvel objet" (plist-get (rary-panel) :title)))
      (rary-hide-panel)
      (when-let* ((buf (find-buffer-visiting palace)))
        (kill-buffer buf)))))

(ert-deftest tadidy-lot-a-test-tiles-and-keys ()
  (tadidy-lot-a-test--with-palace
    ;; The tiles: the category Palais, its 18 drawings, Fond de la pièce… at the end.
    (let ((labels (mapcar #'car (delq nil (tadidy--build-tiles)))))
      (should (equal "Palais" (car labels)))
      (should (equal (mapcar #'car (cdr (assoc "Palais" tadidy--palace-catalogue))) (seq-subseq labels 1 19)))
      (should (equal "Fond de la pièce…" (car (last labels)))))
    ;; The HUD has the tiles, a box for each tile, and the help line of the mode.
    (should (= (length (delq nil (tadidy--build-tiles))) (length tadidy--tile-boxes)))
    (should (seq-some (lambda (it) (string-match-p "build-tile\\.svg\\'" (or (plist-get (nthcdr 6 it) :image) "")))
                      rary--hud))
    (should (string-prefix-p "clic sur une tuile, puis dans la pièce : poser" (tadidy--place-help-line)))
    (should (string-suffix-p "Suppr : retirer · Échap : fin" (tadidy--place-help-line)))
    ;; A press on a tile arms it, a press again disarms it.
    (let ((vase (nth 4 (nth 4 tadidy--tile-boxes))))
      (tadidy--tile-press vase)
      (should (equal "Vase" (car tadidy--tile)))
      (should (string-prefix-p "Tampon : Vase · " (tadidy--place-help-line)))
      (should (seq-some (lambda (it) (string-match-p "build-tile-on\\.svg\\'" (or (plist-get (nthcdr 6 it) :image) "")))
                        rary--hud))
      (tadidy--tile-press vase)
      (should-not tadidy--tile))
    ;; The toolbar has Construire (on) and Fil rouge.
    (should (eq 'on (plist-get (seq-find (lambda (b) (eq 'build (plist-get b :key))) (cadr (rary-toolbar))) :state)))
    (should (seq-find (lambda (b) (eq 'thread (plist-get b :key))) (cadr (rary-toolbar))))
    ;; The menu of the place: Terminer, Ordre, the thread with its state in the label.
    (tadidy--place-menu)
    (should (equal (list "Terminer" "Ordre" (if (tadidy--thread-p) "Cacher le fil" "Fil rouge"))
                   (seq-filter (lambda (title) (member title '("Terminer" "Ordre" "Fil rouge" "Cacher le fil")))
                               (tadidy-test--labels 'do))))
    (rary-hide-panel)
    ;; The keys E and F, free in the map of the game.
    (should (eq 'tadidy-build (keymap-lookup tadidy-mode-map "E")))
    (should (eq 'tadidy-thread (keymap-lookup tadidy-mode-map "F")))
    ;; Échap: the tile first, then the mode, then the place.
    (tadidy-lot-a-test--tile "Vase")
    (tadidy-escape)
    (should-not tadidy--tile)
    (should (tadidy--building-p))
    (tadidy-escape)
    (should-not (tadidy--building-p))
    (should-not (plist-get (car (last rary--hud)) :image))
    (should (tadidy--in-palace-p))
    ;; Out of the palace, no mode Construire.
    (tadidy--to-road)
    (should-error (tadidy-build) :type 'user-error)))

(ert-deftest tadidy-lot-a-test-stamp-by-x ()
  (tadidy-lot-a-test--with-palace
    (let ((before (tadidy-rooms2-test--text room))
          (salon (tadidy-lot-a-test--x0 "Salon")))
      ;; Vase at x 350 of the Salon, near the floor: after Canapé and its memory.
      (tadidy-lot-a-test--tile "Vase")
      (tadidy--stamp-at (+ salon 350) -40)
      (should (string-search "*** Acheter du lait\n** Vase\n:PROPERTIES:\n:TADIDY_X: 350\n:TADIDY_Y: 0\n:TADIDY_ASSET: palace-obj-vase\n:END:\n** Horloge"
                             (tadidy-rooms2-test--text room)))
      (should (equal "Objet posé : Vase" (tadidy-test--toast)))
      ;; The tile stays armed: a Livres at x 50 goes first.
      (should (equal "Vase" (car tadidy--tile)))
      (tadidy-lot-a-test--tile "Livres")
      (tadidy--stamp-at (+ salon 50) -30)
      (should (string-search "* Salon\n** Livres\n" (tadidy-rooms2-test--text room)))
      ;; At the right of all: the last object of the room.
      (tadidy--stamp-at (+ salon 650) -30)
      (should (string-match-p "TADIDY_X: 600\n:TADIDY_Y: 0\n:END:\n\\*\\*\\* Appeler le plombier\n\\*\\* Livres\n:PROPERTIES:\n:TADIDY_X: 650"
                              (tadidy-rooms2-test--text room)))
      (should (equal '("Livres" "Canapé" "Vase" "Horloge" "Livres" "Four") (tadidy-rooms2-test--objects)))
      ;; One undo step for each object.
      (tadidy-undo)
      (tadidy-undo)
      (tadidy-undo)
      (should (equal before (tadidy-rooms2-test--text room))))))

(ert-deftest tadidy-lot-a-test-pin ()
  (let ((world (tadidy--world-of '(:platforms ((100 -80 70))))))
    ;; A pin (a drawing of the wall) stays where it is: in the middle
    ;; of the wall, near the floor, near the ceiling.
    (should (equal '(fixed . -300) (tadidy--palace-hold world 500 -300 44 -760 'palace-pin)))
    (should (equal '(fixed . -10) (tadidy--palace-hold world 500 -10 44 -760 'palace-pin)))
    (should (equal '(fixed . -716) (tadidy--palace-hold world 500 -900 44 -760 'palace-pin))))
  (should (equal '(44 . 44) (tadidy--size 'palace-pin nil)))
  (should (string-suffix-p "-dark.svg" (tadidy-asset-file 'palace-pin t)))
  (tadidy-lot-a-test--with-palace
    (let ((salon (tadidy-lot-a-test--x0 "Salon")))
      ;; A pin in the middle of the wall: its center at the point.
      (tadidy-lot-a-test--tile "Pastille")
      (tadidy--stamp-at (+ salon 400) -300)
      (should (string-search "** Pastille\n:PROPERTIES:\n:TADIDY_X: 400\n:TADIDY_Y: -278\n:TADIDY_ASSET: palace-pin\n"
                             (tadidy-rooms2-test--text room)))
      (let ((pin (tadidy-rooms-test--item "Pastille")))
        (should (eq 'fixed (plist-get (tadidy--item pin) :hang)))
        (should (equal (cons (+ salon 400) -278) (tadidy-rooms2-test--foot pin)))
        ;; No nail, no wire, no chain.
        (should-not (seq-some (lambda (d) (and (eq 'line (nth 1 d)) (not (eq 'front (car d))))) rary--decor))
        ;; A drag keeps it where it goes, even near the floor.
        (tadidy-rooms2-test--drag pin (+ salon 400) -12)
        (should (equal (cons (+ salon 400) -12) (tadidy-rooms2-test--foot (tadidy-rooms-test--item "Pastille")))))
      (tadidy-rooms2-test--grounded))))

(ert-deftest tadidy-lot-a-test-numbers-and-thread ()
  (tadidy-lot-a-test--with-palace
    ;; The numbers go through the rooms in the order of the file.
    (should (equal '((1 . "Canapé") (2 . "Horloge") (3 . "Four")) (tadidy-lot-a-test--numbers)))
    (should (equal '("Horloge" "Four") (tadidy-lot-a-test--thread)))
    ;; Dashes in the layer front, above the image of a wall.
    (should (seq-some (lambda (d) (and (eq 'front (car d)) (eq 'line (nth 1 d))
                                       (equal (list (car tadidy--thread-colors) 0.9) (nth 3 d))))
                      rary--decor))
    ;; A badge is at the top left corner of its object.
    (let* ((badge (seq-find (lambda (n) (string-suffix-p "-num" (rary-node-id n))) (rary-nodes)))
           (it (tadidy--item (plist-get (rary-node-data badge) :of))))
      (should (= (rary-node-x badge) (- (plist-get it :x) 8)))
      (should (= (rary-node-y badge) (- (plist-get it :y) 8))))
    ;; A new object between two, without a memory: no number, the numbers stay.
    (tadidy-lot-a-test--tile "Globe")
    (tadidy--stamp-at (+ (tadidy-lot-a-test--x0 "Salon") 350) -40)
    (should (equal '((1 . "Canapé") (2 . "Horloge") (3 . "Four")) (tadidy-lot-a-test--numbers)))
    ;; With a memory, it has its number, and the numbers after it go up by one.
    (tadidy--put-memory (plist-get (tadidy--item (tadidy-rooms-test--item "Globe")) :marker) "Voyage" nil 'current
                        "Souvenir : Voyage")
    (should (equal '((1 . "Canapé") (2 . "Globe") (3 . "Horloge") (4 . "Four")) (tadidy-lot-a-test--numbers)))
    ;; The badge of 12 is wider than the badge of 1.
    (should (string-search "viewBox=\"0 0 32 24\""
                           (with-temp-buffer (insert-file-contents (tadidy--number-file 12 nil)) (buffer-string))))
    (should (string-search "#E06C5A" (with-temp-buffer (insert-file-contents (tadidy--number-file 3 t)) (buffer-string))))))

(ert-deftest tadidy-lot-a-test-thread-switch ()
  (tadidy-lot-a-test--with-palace
    (should (tadidy--thread-p))
    ;; Off: no thread; the numbers stay in the mode Construire.
    (tadidy-thread)
    (should (equal "Fil rouge caché" (tadidy-test--toast)))
    (should-not (tadidy--thread-p))
    (should (eq nil (plist-get (with-temp-buffer (insert-file-contents tadidy--state-file) (read (current-buffer)))
                               :thread)))
    (should (plist-member (tadidy--state) :thread))
    (should-not (tadidy-lot-a-test--thread))
    (should (= 3 (length (tadidy-lot-a-test--numbers))))
    (should (eq 'normal (plist-get (seq-find (lambda (b) (eq 'thread (plist-get b :key))) (cadr (rary-toolbar))) :state)))
    ;; Out of the mode Construire: no numbers either.
    (tadidy-build)
    (should-not (tadidy-lot-a-test--numbers))
    ;; The state stays: the next visit has no thread.
    (tadidy--to-road)
    (tadidy-rooms2-test--enter room 'palace)
    (should-not (tadidy-lot-a-test--thread))
    ;; On again.
    (tadidy-thread)
    (should (equal "Fil rouge affiché" (tadidy-test--toast)))
    (should (eq t (plist-get (tadidy--state) :thread)))
    (should (= 2 (length (tadidy-lot-a-test--thread))))
    (should (= 3 (length (tadidy-lot-a-test--numbers))))))

(ert-deftest tadidy-lot-a-test-reorder ()
  (tadidy-lot-a-test--with-palace
    (let ((before (tadidy-rooms2-test--text room)))
      (tadidy--reorder-start)
      ;; No number before the first click.
      (should-not (tadidy-lot-a-test--numbers))
      (should (string-prefix-p "clic sur les objets dans l'ordre du chemin" (tadidy--place-help-line)))
      (should (eq 'tadidy-reorder-end (key-binding (kbd "RET"))))
      ;; The clicks: Four, then Horloge.  The numbers show as they come.
      (tadidy--reorder-add (tadidy-rooms-test--item "Four"))
      (tadidy--reorder-add (tadidy-rooms-test--item "Horloge"))
      (tadidy--reorder-add (tadidy-rooms-test--item "Horloge"))
      (should (equal '((1 . "Four") (2 . "Horloge")) (tadidy-lot-a-test--numbers)))
      (should (equal before (tadidy-rooms2-test--text room)))
      ;; RET: in the Salon, Horloge first, then Canapé with its memory.
      ;; Four stays in the Cuisine.
      (tadidy-reorder-end)
      (should-not tadidy--reorder)
      (should-not (eq 'tadidy-reorder-end (key-binding (kbd "RET"))))
      (should (equal "Ordre du chemin changé" (tadidy-test--toast)))
      (should (string-search "* Salon\n** Horloge\n:PROPERTIES:\n:TADIDY_X: 600\n:TADIDY_Y: 0\n:END:\n*** Appeler le plombier\n** Canapé\n:PROPERTIES:\n:TADIDY_X: 100\n:TADIDY_Y: 0\n:END:\n*** Acheter du lait\n* Cuisine\n** Four\n"
                             (tadidy-rooms2-test--text room)))
      (should (equal '((1 . "Horloge") (2 . "Canapé") (3 . "Four")) (tadidy-lot-a-test--numbers)))
      ;; One undo step.
      (tadidy-undo)
      (should (equal before (tadidy-rooms2-test--text room)))
      ;; Échap without a click writes nothing.
      (tadidy--reorder-start)
      (tadidy-escape)
      (should-not tadidy--reorder)
      (should (tadidy--building-p))
      (should (equal before (tadidy-rooms2-test--text room))))))

(ert-deftest tadidy-lot-a-test-reorder-org ()
  ;; The last object of the file without a newline at its end.
  (with-temp-buffer
    (insert "* A\nTexte\n** a1\n** a2\n*** m\n** a3\n* B\n** b1\n** b2")
    (org-mode)
    (let ((m (lambda (h) (save-excursion (goto-char (point-min)) (search-forward h) (copy-marker (line-beginning-position))))))
      (tadidy--palace-reorder (list (funcall m "** b2") (funcall m "** a3") (funcall m "** a2"))))
    (should (equal "* A\nTexte\n** a3\n** a2\n*** m\n** a1\n* B\n** b2\n** b1" (buffer-string)))))

(ert-deftest tadidy-lot-a-test-delete ()
  (tadidy-lot-a-test--with-palace
    (let ((before (tadidy-rooms2-test--text room))
          (tadidy-confirm-delete nil))
      ;; Suppr on Canapé: the object goes with its memory.
      (rary-select (list (tadidy-rooms-test--item "Canapé")))
      (tadidy-delete)
      (should-not (string-search "Canapé" (tadidy-rooms2-test--text room)))
      (should-not (string-search "Acheter du lait" (tadidy-rooms2-test--text room)))
      (should (equal '((1 . "Horloge") (2 . "Four")) (tadidy-lot-a-test--numbers)))
      (tadidy-undo)
      (should (equal before (tadidy-rooms2-test--text room))))))

(ert-deftest tadidy-lot-a-test-photo ()
  (tadidy-lot-a-test--with-palace
    (let* ((tadidy-image-library (expand-file-name "images/" dir))
           (photo (expand-file-name "salon.png" dir))
           (user-emacs-directory (file-name-as-directory (expand-file-name "emacs" dir))))
      (copy-file (tadidy-asset-file 'task) photo)
      ;; A JPEG without ImageMagick: a clear message, nothing written.
      (cl-letf (((symbol-function 'read-file-name) (lambda (&rest _) (expand-file-name "photo.JPG" dir)))
                ((symbol-function 'tadidy--magick) #'ignore))
        (should (string-prefix-p "Une photo JPEG demande ImageMagick"
                                 (cadr (should-error (tadidy--room-background) :type 'user-error)))))
      ;; The player is in the Salon: the photo goes on its wall.
      (cl-letf (((symbol-function 'read-file-name) (lambda (&rest _) photo))
                ((symbol-function 'tadidy--wall-image) (lambda (file _w _h) file)))
        (tadidy--tile-press (car (last (tadidy--build-tiles)))))
      (should-not tadidy--tile)
      (should (string-search (concat "* Salon\n:PROPERTIES:\n:TADIDY_DECOR: image\n:TADIDY_BACKGROUND: "
                                     (abbreviate-file-name (expand-file-name "salon.png" tadidy-image-library)) "\n")
                             (tadidy-rooms2-test--text room)))
      (should (equal "Décor changé : Salon" (tadidy-test--toast))))))

(provide 'tadidy-lot-a-test)
;;; tadidy-lot-a-test.el ends here
