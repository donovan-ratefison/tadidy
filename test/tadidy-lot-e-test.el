;;; tadidy-lot-e-test.el --- Tests of the furniture, the import, the width and the door of the palace  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the furniture of the memory palace (no number, no
;; thread, no memory, no step of the review, the top of a pedestal is
;; a platform), the old objects on the floor, the decors with no
;; things on the floor, the tile « Importer une image… », the tile
;; « Fond de la pièce… », the width of a room (TADIDY_WIDTH, the grip
;; and « Agrandir la pièce ») and the door of the palace.  Run with
;; "make test", after test/tadidy-test.el, test/tadidy-rooms-test.el,
;; test/tadidy-rooms2-test.el and test/tadidy-lot-a-test.el: the tests
;; use their macros.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defconst tadidy-lot-e-test--palace
  "#+TITLE: Maison
#+TADIDY_ROOM: palace
* Salon
:PROPERTIES:
:TADIDY_DECOR: bibliotheque
:END:
** Vase
:PROPERTIES:
:TADIDY_X: 300
:TADIDY_Y: -80
:TADIDY_ASSET: palace-obj-vase
:END:
*** Acheter du lait
** Socle
:PROPERTIES:
:TADIDY_X: 300
:TADIDY_Y: 0
:TADIDY_ASSET: palace-pedestal
:TADIDY_FURNITURE: t
:END:
*** Pas un souvenir
** Vieux coffre
** Lampe
:PROPERTIES:
:TADIDY_X: 500
:TADIDY_Y: -200
:TADIDY_ASSET: palace-floor-lamp
:TADIDY_FURNITURE: t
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
  "The palace of the tests: a vase on a pedestal, an old object, a lamp, a clock.")

(defmacro tadidy-lot-e-test--with-palace (&rest body)
  "Run BODY in the palace of `tadidy-lot-e-test--palace', in the mode Construire.
The variable `room' is the file of the palace."
  (declare (indent 0))
  `(tadidy-rooms2-test--with-room "maison.org" tadidy-lot-e-test--palace
     (tadidy-rooms2-test--enter room 'palace)
     (tadidy-build)
     (should (tadidy--building-p))
     ,@body))

(defun tadidy-lot-e-test--layout-item (title)
  "Return the item TITLE of the layout of the palace."
  (seq-find (lambda (it) (equal title (plist-get it :title))) (plist-get tadidy--place-layout :items)))

(defun tadidy-lot-e-test--width (title)
  "Return the width of the room TITLE of the palace."
  (let ((r (tadidy-rooms2-test--room title)))
    (- (nth 1 r) (nth 0 r))))

(ert-deftest tadidy-lot-e-test-furniture ()
  (tadidy-lot-e-test--with-palace
    (let ((socle (tadidy-lot-e-test--layout-item "Socle"))
          (lamp (tadidy-lot-e-test--layout-item "Lampe")))
      ;; A piece of furniture: no memory, its subtitle « Meuble ».
      (should (plist-get socle :furniture))
      (should-not (plist-get socle :memory))
      (should (equal "Meuble" (plist-get socle :subtitle)))
      (should-not (tadidy--landmark-p socle))
      (should (tadidy--landmark-p (tadidy-lot-e-test--layout-item "Vase")))
      ;; The furniture stands on the floor, also with a Y in Org.
      (should (= 0 (+ (plist-get lamp :y) (plist-get lamp :h))))
      (should-not (plist-get lamp :hang)))
    ;; The numbers and the thread: the landmarks only.
    (should (equal '((1 . "Vase") (2 . "Vieux coffre") (3 . "Horloge")) (tadidy-lot-a-test--numbers)))
    (should (equal '("Vieux coffre" "Horloge") (tadidy-lot-a-test--thread)))
    (should (equal "3 · Horloge" (tadidy--landmark-title (tadidy-lot-e-test--layout-item "Horloge"))))
    ;; No card on the furniture: the subheading of the pedestal is not a memory.
    (should-not (rary-node (concat (tadidy-rooms-test--item "Socle") "-card")))
    (should (rary-node (concat (tadidy-rooms-test--item "Vase") "-num")))
    (should-not (rary-node (concat (tadidy-rooms-test--item "Socle") "-num")))
    ;; The review and the walk skip the furniture; Remplir too.
    (should (equal '((1 "Acheter du lait") (3 "Appeler le plombier"))
                   (mapcar (lambda (s) (list (nth 0 s) (nth 2 s)))
                           (tadidy--revise-steps (plist-get tadidy--place-layout :items)))))
    (should (equal '("Vase" "Vieux coffre" "Horloge")
                   (mapcar (lambda (o) (plist-get o :title)) (tadidy--palace-landmarks room))))
    (let (stops)
      (cl-letf (((symbol-function 'tadidy--review-run)
                 (lambda (_x0 _x1 _speed _stop s) (setq stops s))))
        (tadidy--palace-tour))
      (should (equal '("Vase" "Vieux coffre" "Horloge")
                     (mapcar (lambda (s) (plist-get (tadidy--item (cdr s)) :title)) stops))))
    ;; A piece of furniture moves and goes away as an object, in one undo step.
    (let ((before (tadidy-rooms2-test--text room))
          (x0 (tadidy-lot-a-test--x0 "Salon")))
      (tadidy-rooms2-test--drag (tadidy-rooms-test--item "Lampe") (+ x0 650) -300)
      (should (string-search "** Lampe\n:PROPERTIES:\n:TADIDY_X: 650\n:TADIDY_Y: 0\n" (tadidy-rooms2-test--text room)))
      (should (equal "Meuble déplacé : Lampe" (tadidy-test--toast)))
      (tadidy-undo)
      (should (equal before (tadidy-rooms2-test--text room)))
      (rary-select (list (tadidy-rooms-test--item "Lampe")))
      (tadidy-delete)
      (should-not (string-search "** Lampe" (tadidy-rooms2-test--text room)))
      (tadidy-undo)
      (should (equal before (tadidy-rooms2-test--text room))))))

(ert-deftest tadidy-lot-e-test-pedestal ()
  (tadidy-lot-e-test--with-palace
    (let* ((x0 (tadidy-lot-a-test--x0 "Salon"))
           (vase (tadidy-rooms-test--item "Vase")))
      ;; The top of the pedestal is a platform: the vase stands on it.
      (should (equal (list (list (+ x0 265) -80 70)) (plist-get tadidy--place-layout :platforms)))
      (should (equal (cons (+ x0 300) -80) (tadidy-rooms2-test--foot vase)))
      (should-not (plist-get (tadidy--item vase) :hang))
      ;; A drop on the floor, then a drop a little above the pedestal.
      (tadidy-rooms2-test--drag vase (+ x0 650) -20)
      (should (string-search ":TADIDY_X: 650\n:TADIDY_Y: 0\n" (tadidy-rooms2-test--text room)))
      (tadidy-rooms2-test--drag (tadidy-rooms-test--item "Vase") (+ x0 310) -110)
      (should (string-search ":TADIDY_X: 310\n:TADIDY_Y: -80\n" (tadidy-rooms2-test--text room))))))

(ert-deftest tadidy-lot-e-test-old-object ()
  (tadidy-lot-e-test--with-palace
    ;; An object without TADIDY_X and TADIDY_Y stands on the floor at the first free place.
    (let ((x0 (tadidy-lot-a-test--x0 "Salon"))
          (old (tadidy-rooms-test--item "Vieux coffre")))
      (should (equal (cons (+ x0 150) 0) (tadidy-rooms2-test--foot old)))
      (should-not (plist-get (tadidy--item old) :hang)))))

(ert-deftest tadidy-lot-e-test-decor ()
  (tadidy-lot-e-test--with-palace
    ;; No pedestal, lamp, crystal or rock of the decor: only the furniture of Org.
    (let ((assets (mapcar (lambda (n) (file-name-base (or (rary-node-image n) ""))) (rary-nodes))))
      (should (= 1 (seq-count (lambda (a) (equal a "palace-pedestal")) assets)))
      (should (= 1 (seq-count (lambda (a) (equal a "palace-floor-lamp")) assets)))
      ;; The grip of each room, in the mode Construire only.
      (should (= 2 (seq-count (lambda (a) (equal a "palace-grip")) assets))))
    (tadidy-build)
    (should-not (seq-some (lambda (n) (string-suffix-p "palace-grip.svg" (or (rary-node-image n) ""))) (rary-nodes)))
    ;; A cave room: no crystal and no rock.
    (with-current-buffer (find-buffer-visiting room)
      (goto-char (point-min))
      (search-forward ":TADIDY_DECOR: bibliotheque")
      (replace-match ":TADIDY_DECOR: grotte"))
    (tadidy--place-draw (tadidy--place-read (car tadidy--places)) nil t)
    (should-not (seq-some (lambda (n) (string-match-p "cave-\\(crystal\\|rock\\|glow\\)" (or (rary-node-image n) "")))
                          (rary-nodes)))))

(ert-deftest tadidy-lot-e-test-stamp-furniture ()
  (tadidy-lot-e-test--with-palace
    ;; The first group of the tile bar: the furniture, then a gap.
    (should (equal '("Socle" "Lampe" "Cristal" "Rocher" nil)
                   (mapcar #'car (seq-take (tadidy--build-tiles) 5))))
    (let ((x0 (tadidy-lot-a-test--x0 "Cuisine")))
      (tadidy-lot-a-test--tile "Socle")
      (tadidy--stamp-at (+ x0 420) -300)
      (should (string-search (concat "** Socle\n:PROPERTIES:\n:TADIDY_X: 420\n:TADIDY_Y: 0\n"
                                     ":TADIDY_ASSET: palace-pedestal\n:TADIDY_FURNITURE: t\n:END:\n")
                             (tadidy-rooms2-test--text room)))
      (should (equal "Meuble posé : Socle" (tadidy-test--toast)))
      ;; The new pedestal has no number.
      (should (equal '((1 . "Vase") (2 . "Vieux coffre") (3 . "Horloge")) (tadidy-lot-a-test--numbers))))))

(ert-deftest tadidy-lot-e-test-import ()
  (tadidy-lot-e-test--with-palace
    (let* ((tadidy-image-library (expand-file-name "images/" dir))
           (file (expand-file-name "vache.png" dir))
           (tiles (delq nil (tadidy--build-tiles)))
           (labels (mapcar #'car tiles)))
      (copy-file (tadidy-asset-file 'task) file)
      ;; Importer une image… after the images, Fond de la pièce… at the end, after a gap.
      (should (equal "Importer une image…" (car (last labels 2))))
      (should (equal "Fond de la pièce…" (car (last labels))))
      (should-not (car (last (tadidy--build-tiles) 2)))
      ;; The tile reads the file, copies it to the library and arms its tile.
      (cl-letf (((symbol-function 'read-file-name) (lambda (&rest _) file)))
        (tadidy--tile-press (car (last tiles 2))))
      (let ((copy (expand-file-name "vache.png" tadidy-image-library)))
        (should (file-exists-p copy))
        (should (equal (list "vache" (list 'image copy) copy) tadidy--tile))
        (should (member tadidy--tile (tadidy--build-tiles)))
        ;; The next click in a room puts it there as a landmark.
        (tadidy--stamp-at (+ (tadidy-lot-a-test--x0 "Cuisine") 450) -400)
        (should (string-search (concat "** vache\n:PROPERTIES:\n:TADIDY_X: 450\n")
                               (tadidy-rooms2-test--text room)))
        (should (string-search (concat ":TADIDY_IMAGE: " (abbreviate-file-name copy)) (tadidy-rooms2-test--text room)))
        (should (equal "Repère posé : vache" (tadidy-test--toast)))
        (should (equal '((1 . "Vase") (2 . "Vieux coffre") (3 . "Horloge") (4 . "vache"))
                       (tadidy-lot-a-test--numbers)))))))

(ert-deftest tadidy-lot-e-test-background ()
  (tadidy-lot-e-test--with-palace
    (let* ((tadidy-image-library (expand-file-name "images/" dir))
           (photo (expand-file-name "mur.png" dir))
           (user-emacs-directory (file-name-as-directory (expand-file-name "emacs" dir)))
           (tile (car (last (tadidy--build-tiles)))))
      (copy-file (tadidy-asset-file 'task) photo)
      (should (equal "Fond de la pièce…" (car tile)))
      ;; A room without an image: the tile reads the image at once.
      (cl-letf (((symbol-function 'read-file-name) (lambda (&rest _) photo))
                ((symbol-function 'tadidy--wall-image) (lambda (file _w _h) file)))
        (tadidy--tile-press tile))
      (should (string-search ":TADIDY_DECOR: image\n:TADIDY_BACKGROUND: " (tadidy-rooms2-test--text room)))
      ;; With an image: the panel, and Retirer le fond gives back the decor of base.
      (tadidy--tile-press tile)
      (should (equal "Fond de la pièce" (plist-get (rary-panel) :title)))
      (should (equal '(remove back pick) (mapcar (lambda (b) (plist-get b :key)) (plist-get (rary-panel) :buttons))))
      (tadidy-test--press 'remove)
      (should-not (string-search "TADIDY_DECOR" (tadidy-rooms2-test--text room)))
      (should-not (string-search "TADIDY_BACKGROUND" (tadidy-rooms2-test--text room)))
      (should (equal "Décor changé : Salon" (tadidy-test--toast))))))

(ert-deftest tadidy-lot-e-test-width ()
  (tadidy-lot-e-test--with-palace
    (let* ((base (tadidy-lot-e-test--width "Salon"))
           (kitchen (tadidy-lot-a-test--x0 "Cuisine")))
      ;; The base width: three places (700 units); the lamp at 500 + 40 + 100 is less.
      (should (= 700 base))
      ;; TADIDY_WIDTH makes the room wider: the next room and the world follow.
      (with-current-buffer (find-buffer-visiting room)
        (goto-char (point-min))
        (search-forward ":TADIDY_DECOR: bibliotheque\n")
        (insert ":TADIDY_WIDTH: 32000\n"))
      (tadidy--place-draw (tadidy--place-read (car tadidy--places)) nil t)
      (should (= 32000 (tadidy-lot-e-test--width "Salon")))
      (should (= (+ kitchen (- 32000 base)) (tadidy-lot-a-test--x0 "Cuisine")))
      (should (> (plist-get tadidy--place-layout :x1) 32000))
      ;; The red thread goes to the next room.
      (should (equal '("Vieux coffre" "Horloge") (tadidy-lot-a-test--thread)))
      ;; A smaller TADIDY_WIDTH does not make the room narrower.
      (with-current-buffer (find-buffer-visiting room)
        (goto-char (point-min))
        (search-forward ":TADIDY_WIDTH: 32000")
        (replace-match ":TADIDY_WIDTH: 100"))
      (tadidy--place-draw (tadidy--place-read (car tadidy--places)) nil t)
      (should (= base (tadidy-lot-e-test--width "Salon")))
      ;; The grip of the Salon: the drag writes the width at the release.
      (let* ((grip (seq-find (lambda (n) (string-suffix-p "-grip0" (rary-node-id n))) (rary-nodes)))
             (x0 (tadidy-lot-a-test--x0 "Salon"))
             (before (tadidy-rooms2-test--text room)))
        (should grip)
        (should (= (- (+ x0 base) 14) (rary-node-x grip)))
        (cl-letf (((symbol-function 'tadidy--track-mouse)
                   (lambda (_event fn)
                     (funcall fn (cons (+ x0 1500) -300))
                     (should (= (- (+ x0 1500) 14) (rary-node-x (rary-node (rary-node-id grip)))))
                     (cons (+ x0 2000) -300))))
          (tadidy--grip-drag nil (rary-node-id grip) 0))
        (should (string-search ":TADIDY_WIDTH: 2000\n" (tadidy-rooms2-test--text room)))
        (should (equal "Pièce agrandie : Salon" (tadidy-test--toast)))
        (should (= 2000 (tadidy-lot-e-test--width "Salon")))
        ;; A drag left of the lamp + 100: the base width, the property goes away.
        (let ((grip (seq-find (lambda (n) (string-suffix-p "-grip0" (rary-node-id n))) (rary-nodes))))
          (cl-letf (((symbol-function 'tadidy--track-mouse) (lambda (_event _fn) (cons (+ x0 200) -300))))
            (tadidy--grip-drag nil (rary-node-id grip) 0)))
        (should-not (string-search "TADIDY_WIDTH" (tadidy-rooms2-test--text room)))
        (should (equal "Pièce réduite : Salon" (tadidy-test--toast)))
        (should (= base (tadidy-lot-e-test--width "Salon")))
        ;; One undo step each.
        (tadidy-undo)
        (tadidy-undo)
        (should (equal before (tadidy-rooms2-test--text room))))
      ;; The grip of the last room is on the wall at the end, not narrower than the view.
      (let ((grip (seq-find (lambda (n) (string-suffix-p "-grip1" (rary-node-id n))) (rary-nodes))))
        (should (= (- (plist-get tadidy--place-layout :x1) 14) (rary-node-x grip)))
        (cl-letf (((symbol-function 'tadidy--track-mouse) (lambda (_event _fn) 'click)))
          (tadidy--grip-drag nil (rary-node-id grip) 1))
        (should (string-search "* Cuisine\n** Horloge" (tadidy-rooms2-test--text room)))))))

(ert-deftest tadidy-lot-e-test-wider ()
  (tadidy-lot-e-test--with-palace
    (let ((view (round (tadidy--place-view-width tadidy--ceiling)))
          (base (tadidy-lot-e-test--width "Salon"))
          (before (tadidy-rooms2-test--text room)))
      ;; The menu of the place: Agrandir la pièce, for the room at the point.
      (tadidy--place-menu (+ (tadidy-lot-a-test--x0 "Salon") 100) -100)
      (should (member "Agrandir la pièce" (tadidy-test--labels 'do)))
      (should (equal "+ un écran · Salon" (plist-get (tadidy-test--option 'do "Agrandir la pièce") :detail)))
      (tadidy-test--press 'run 'do 'wider)
      (should (string-search (format ":TADIDY_WIDTH: %d\n" (+ base view)) (tadidy-rooms2-test--text room)))
      (should (equal "Pièce agrandie : Salon" (tadidy-test--toast)))
      (should (= (+ base view) (tadidy-lot-e-test--width "Salon")))
      ;; Again: one view more.
      (tadidy--room-wider (tadidy-rooms2-test--room "Salon"))
      (should (= (+ base view view) (tadidy-lot-e-test--width "Salon")))
      (should (string-search (format ":TADIDY_WIDTH: %d\n" (+ base view view)) (tadidy-rooms2-test--text room)))
      (tadidy-undo)
      (tadidy-undo)
      (should (equal before (tadidy-rooms2-test--text room))))))

(ert-deftest tadidy-lot-e-test-exit ()
  (tadidy-lot-e-test--with-palace
    ;; The exit of a palace is its door, with the same bubble.
    (let* ((exit (seq-find (lambda (it) (plist-get it :exit)) (plist-get tadidy--place-layout :items)))
           (id (seq-find (lambda (id) (plist-get (tadidy--item id) :exit)) (hash-table-keys tadidy--nodes)))
           (node (rary-node id)))
      (should (eq 'palace-exit (plist-get exit :asset)))
      (should (equal "Sortie" (plist-get exit :title)))
      (should (string-search "Échap" (plist-get exit :subtitle)))
      (should (string-suffix-p "palace-exit.svg" (rary-node-image node)))
      (should (= 96 (plist-get exit :h)))
      (should (= 0 (+ (plist-get exit :y) (plist-get exit :h))))
      ;; Near the door, the iris closes on its center: no ladder.
      (tadidy-test--walk-to (+ (plist-get exit :x) 45))
      (let (args)
        (cl-letf (((symbol-function 'tadidy--pass) (lambda (&rest a) (setq args a))))
          (tadidy-leave))
        (should (equal (cons (+ (plist-get exit :x) 45.0) (+ (plist-get exit :y) 48.0)) (car args)))
        (should (equal id (nth 4 args))))))
  ;; Another place keeps the ladder.
  (should (eq 'room-exit (plist-get (tadidy--exit-item 40) :asset)))
  (tadidy-rooms-test--with-game
    (tadidy--enter (list :kind 'sewer))
    (should (eq 'room-exit (plist-get (seq-find (lambda (it) (plist-get it :exit))
                                                 (plist-get tadidy--place-layout :items))
                                       :asset)))))

(ert-deftest tadidy-lot-e-test-no-action-bar ()
  ;; The bubbles of the game have their buttons: no action bar of rary.
  (tadidy-test--with-game
    (should-not rary-action-bar)))

(provide 'tadidy-lot-e-test)
;;; tadidy-lot-e-test.el ends here
