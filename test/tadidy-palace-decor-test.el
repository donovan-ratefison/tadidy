;;; tadidy-palace-decor-test.el --- Tests of the decor of the rooms of the palace  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the decor of each room of the memory palace: the
;; properties TADIDY_DECOR and TADIDY_BACKGROUND, the house of the
;; rank, the backdrop of each room, the crop of the image of a wall,
;; and the panel « Décor de la pièce ».  Run with "make test", after
;; test/tadidy-test.el, test/tadidy-rooms-test.el and
;; test/tadidy-rooms2-test.el: the tests use their macros.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defun tadidy-palace-decor-test--palace (image)
  "Return the text of a palace of seven rooms; IMAGE is the file of the room Galerie."
  (concat "#+TITLE: Mémoire\n#+TADIDY_ROOM: palace\n"
          "* Entrée\n** Clé\n"
          "* Livres\n:PROPERTIES:\n:TADIDY_DECOR: bibliotheque\n:END:\n"
          "* Salon\n"
          "* Galerie\n:PROPERTIES:\n:TADIDY_DECOR: image\n:TADIDY_BACKGROUND: " image "\n:END:\n"
          "* Absente\n:PROPERTIES:\n:TADIDY_DECOR: image\n:TADIDY_BACKGROUND: /nulle/part.jpg\n:END:\n"
          "* Parc\n:PROPERTIES:\n:TADIDY_DECOR:  Jardin \n:END:\n"
          "* Plage\n:PROPERTIES:\n:TADIDY_DECOR: plage\n:END:\n"))

(defmacro tadidy-palace-decor-test--with-palace (&rest body)
  "Run BODY in the palace of `tadidy-palace-decor-test--palace', from the road.
The variable `image' is the file of the room Galerie, `room' the file
of the palace.  The crops of the walls go in the copy: see
`tadidy--wall-image'."
  (declare (indent 0))
  `(let* ((image (tadidy-asset-file 'task))
          (text (tadidy-palace-decor-test--palace image)))
     (tadidy-rooms2-test--with-room "memoire.org" text
       (let ((user-emacs-directory (file-name-as-directory (expand-file-name "emacs" dir))))
         (cl-letf (((symbol-function 'tadidy--wall-image) (lambda (file _w _h) file)))
           (tadidy-rooms2-test--enter room 'palace)
           ,@body)))))

(ert-deftest tadidy-palace-decor-test-read ()
  (tadidy-palace-decor-test--with-palace
    ;; The decor of each room: its property, else the house of its rank.
    ;; An image without its file and an unknown decor: the house of the rank.
    (should (equal `(("Entrée" lin nil) ("Livres" bibliotheque nil) ("Salon" brume nil)
                     ("Galerie" image ,image) ("Absente" sauge nil) ("Parc" jardin nil)
                     ("Plage" lin nil))
                   (mapcar (lambda (r) (list (nth 3 r) (nth 4 r) (nth 5 r)))
                           (plist-get tadidy--place-layout :rooms))))
    (should (equal '(sauge sauge) (list (car (tadidy--palace-room-decor nil nil 1))
                                        (car (tadidy--palace-room-decor "" nil 7)))))
    (should (equal '(image nil) (list (car (tadidy--palace-room-decor "image" image 0))
                                      (cadr (tadidy--palace-room-decor "grotte" image 0)))))
    ;; The read writes nothing.
    (should (equal text (tadidy-rooms2-test--text room)))
    (should-not (buffer-modified-p (find-buffer-visiting room)))))

(ert-deftest tadidy-palace-decor-test-backdrop ()
  (tadidy-palace-decor-test--with-palace
    (let* ((dark (tadidy--dark-p))
           (rooms (plist-get tadidy--place-layout :rooms))
           (half (/ (car (tadidy--room-size 'palace-arch)) 2))
           (back rary--backdrop)
           ;; The rectangle of the wall of room N: (X0 X1 TOP BOTTOM).
           (wall (lambda (n) (let ((r (nth (1+ (* 3 n)) back)))
                               (list (nth 0 r) (nth 2 r) (nth 4 r) (nth 5 r))))))
      ;; Three rectangles for each room, from the left to the right.
      (should (= (* 3 (length rooms)) (length back)))
      (should (= (tadidy--scale (tadidy--place-color 'palace-home :lin dark) 1.08) (nth 4 (car back))))
      ;; A room goes from the middle of the arch at its left to the middle
      ;; of the arch at its right: the walls of two rooms touch.
      (should (equal (list (- (nth 0 (nth 1 rooms)) half) (+ (nth 1 (nth 1 rooms)) half)
                           (tadidy--place-color 'palace-library :wood dark)
                           (tadidy--place-color 'palace-library :wood2 dark))
                     (funcall wall 1)))
      (should (= (nth 1 (funcall wall 1)) (nth 0 (funcall wall 2))))
      ;; The house of the rank has the color of its wall.
      (should (= (tadidy--place-color 'palace-home :brume dark) (nth 2 (funcall wall 2))))
      (should (= (tadidy--place-color 'palace-home :lin dark) (nth 2 (funcall wall 0))))
      (should (= (tadidy--place-color 'palace-home :sauge dark) (nth 2 (funcall wall 4))))
      ;; A marble decor turns the hue of the marble; the other colors stay.
      (should (= (tadidy--hue (tadidy--place-color 'palace :marble dark) -45) (tadidy--palace-color 'rose :marble dark)))
      (should (= (tadidy--place-color 'palace :carpet dark) (tadidy--palace-color 'jade :carpet dark)))
      ;; The garden has the sky, the cave its walls.
      (should (memq (nth 2 (funcall wall 5)) (list (tadidy--color :sky dark) (tadidy--color :night dark))))
      ;; The image is a node on the wall of its room, above the wainscot.
      (let ((node (seq-find (lambda (n) (string-suffix-p "-wall3" (plist-get n :id)))
                            (hash-table-values tadidy--nodes))))
        (should (equal (list image (nth 0 (nth 3 rooms)) tadidy--ceiling (- -114 tadidy--ceiling))
                       (list (plist-get node :image) (plist-get node :x) (plist-get node :y)
                             (plist-get node :h)))))
      (should-not (seq-find (lambda (id) (string-suffix-p "-wall4" id)) (hash-table-keys tadidy--nodes))))))

(ert-deftest tadidy-palace-decor-test-wall-image ()
  (let* ((dir (make-temp-file "tadidy-wall-" t))
         (user-emacs-directory (file-name-as-directory dir))
         (photo (expand-file-name "photo.JPG" dir))
         (calls nil)
         (status 0))
    (unwind-protect
        (cl-letf (((symbol-function 'executable-find)
                   (lambda (name) (and (equal name "magick") "/opt/magick")))
                  ((symbol-function 'call-process)
                   (lambda (program _in _buf _show &rest args)
                     (push (cons program args) calls)
                     (when (= status 0)
                       (with-temp-file (car (last args)) (insert "crop")))
                     status)))
          (with-temp-file photo (insert "jpeg"))
          (let ((crop (tadidy--wall-image photo 800.4 600)))
            ;; The crop: at the center, two pixels a unit, in the backgrounds.
            (should (equal (file-name-directory crop) (expand-file-name "tadidy/backgrounds/" dir)))
            (should (string-match-p "\\`[0-9a-f]\\{40\\}\\.jpg\\'" (file-name-nondirectory crop)))
            (should (equal (list "/opt/magick" photo "-auto-orient" "-resize" "1600x1200^" "-gravity" "center"
                                 "-extent" "1600x1200" crop)
                           (car calls)))
            ;; A crop that exists is not made again; another size is.
            (should (equal crop (tadidy--wall-image photo 800 600)))
            (should (= 1 (length calls)))
            (should-not (equal crop (tadidy--wall-image photo 700 600)))
            (should (= 2 (length calls))))
          ;; A failure or no program: the file, shown whole.  No file: nil.
          (setq status 1)
          (should (equal photo (tadidy--wall-image photo 500 600)))
          (cl-letf (((symbol-function 'executable-find) #'ignore))
            (should (equal photo (tadidy--wall-image photo 400 600))))
          (should-not (tadidy--wall-image (expand-file-name "rien.png" dir) 400 600))
          (should-not (tadidy--wall-image dir 400 600)))
      (delete-directory dir t))))

(ert-deftest tadidy-palace-decor-test-panel ()
  (tadidy-palace-decor-test--with-palace
    (let ((inhibit-message t)
          (livres (tadidy-rooms2-test--room "Livres")))
      ;; The menu of the background: the decor of the room at the point.
      (tadidy--place-menu (+ (nth 0 livres) 50) 0)
      (should (member "Décor de cette pièce…" (tadidy-test--labels 'do)))
      (tadidy-test--press 'run 'do 'decor)
      (should (equal '("Décor de la pièce" "Livres")
                     (list (plist-get (rary-panel) :title) (plist-get (rary-panel) :subtitle))))
      (should (eq 'bibliotheque (alist-get 'decor (rary-panel-values))))
      (should (equal '("Lin" "Sauge" "Brume" "Faïence" "Vide" "Jardin" "Marbre" "Jade" "Rose poudré"
                       "Ardoise" "Bibliothèque" "Grotte" "Image personnelle…" "Par défaut")
                     (tadidy-test--labels 'decor)))
      (should (cl-every (lambda (o) (plist-get o :image)) (plist-get (tadidy-test--item 'decor) :options)))
      ;; Annuler writes nothing.
      (tadidy-test--press 'back 'decor 'jardin)
      (should (string-search "* Livres\n:PROPERTIES:\n:TADIDY_DECOR: bibliotheque\n:END:\n"
                             (tadidy-rooms2-test--text room)))
      ;; Appliquer writes the decor in one undo step, with a toast.
      (tadidy--decor-panel livres)
      (tadidy-test--press 'apply 'decor 'jardin)
      (should (string-search "* Livres\n:PROPERTIES:\n:TADIDY_DECOR: jardin\n:END:\n"
                             (tadidy-rooms2-test--text room)))
      (should (equal "Décor changé : Livres" (tadidy-test--toast)))
      (tadidy-undo)
      (should (string-search "* Livres\n:PROPERTIES:\n:TADIDY_DECOR: bibliotheque\n:END:\n"
                             (tadidy-rooms2-test--text room)))
      ;; An image of the user: kept in the library, in the two properties.
      (let ((mine (expand-file-name "mur.svg" dir)))
        (copy-file image mine)
        (tadidy--decor-panel (tadidy-rooms2-test--room "Salon"))
        (should (eq 'default (alist-get 'decor (rary-panel-values))))
        (tadidy-test--set 'decor 'image)
        (should (tadidy-test--item 'keep))
        (cl-letf (((symbol-function 'read-file-name) (lambda (&rest _) mine)))
          (tadidy-test--press 'apply 'keep t))
        (let ((copy (expand-file-name "mur.svg" tadidy-image-library)))
          (should (file-exists-p copy))
          (should (string-search (concat "* Salon\n:PROPERTIES:\n:TADIDY_DECOR: image\n:TADIDY_BACKGROUND: "
                                         (abbreviate-file-name copy) "\n:END:\n")
                                 (tadidy-rooms2-test--text room)))
          ;; The panel shows the image of the room, selected.
          (tadidy--decor-panel (tadidy-rooms2-test--room "Salon"))
          (should (equal (list 'image copy) (alist-get 'decor (rary-panel-values))))
          (rary-hide-panel)))
      ;; Par défaut removes the two properties.
      (tadidy--decor-panel (tadidy-rooms2-test--room "Salon"))
      (tadidy-test--press 'apply 'decor 'default)
      (should (string-search "* Salon\n* Galerie" (tadidy-rooms2-test--text room)))
      ;; The menu of the sign of a room.
      (let* ((id (tadidy-rooms-test--item "Parc"))
             (item (tadidy--item id)))
        (should (eq 'room-sign (plist-get item :asset)))
        (tadidy--place-item-menu id item)
        (tadidy-test--press 'run 'do 'decor)
        (should (equal "Parc" (plist-get (rary-panel) :subtitle)))
        (should (eq 'jardin (alist-get 'decor (rary-panel-values))))
        (rary-hide-panel)))))

;;; tadidy-palace-decor-test.el ends here

(ert-deftest tadidy-palace-decor-test-hangers-over-image ()
  "The hangers of a room with an image on the wall are in the layer front."
  (let* ((obj (list :x 100 :y -400 :w 60 :h 80 :hang 'ceiling))
         (layer (lambda (decor)
                  (car (car (tadidy--palace-hangers
                             (list :ceiling -700 :items (list obj)
                                   :rooms (list (list 0 600 nil "Galerie" decor nil)))
                             nil "p"))))))
    (should (eq 'front (funcall layer 'image)))
    (should (eq 'back (funcall layer 'marbre)))))
