;;; tadidy-lot-b-test.el --- Tests of the memories of the memory palace  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the memories on the objects of the palace: the read
;; of :memory (the first subheading only), the images and the dots of
;; the memories, the popover, the panel « Souvenir » (Enregistrer and
;; Retirer), the drop of an image on an object, the fill from Org
;; (more, less and as many elements as objects, the replacement, one
;; undo step), the sources with subheadings or with a list, and the
;; clear of the memories.  Run with "make test", after
;; test/tadidy-test.el, test/tadidy-rooms-test.el and
;; test/tadidy-rooms2-test.el: the tests use their macros.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defun tadidy-lot-b-test--palace ()
  "Return the text of the palace of the tests.
Two rooms and three objects.  Canapé has a memory with an image and
a note, and a second subheading: it is the landmark 1.  Horloge and
Four have no memory."
  (concat "#+TITLE: Maison
#+TADIDY_ROOM: palace
* Salon
** Canapé
:PROPERTIES:
:TADIDY_X: 100
:TADIDY_Y: 0
:END:
*** Acheter du lait
:PROPERTIES:
:TADIDY_IMAGE: " (tadidy-asset-file 'palace-obj-vase) "
:END:
Au rayon frais.
*** Autre idée
** Horloge
:PROPERTIES:
:TADIDY_X: 600
:TADIDY_Y: 0
:END:
* Cuisine
** Four
:PROPERTIES:
:TADIDY_X: 300
:TADIDY_Y: 0
:END:
"))

(defmacro tadidy-lot-b-test--with-palace (&rest body)
  "Run BODY in the palace of `tadidy-lot-b-test--palace'.
The variable `room' is the file of the palace."
  (declare (indent 0))
  `(tadidy-rooms2-test--with-room "maison.org" (tadidy-lot-b-test--palace)
     (tadidy-rooms2-test--enter room 'palace)
     ,@body))

(defun tadidy-lot-b-test--memories ()
  "Return the titles of the memories of the landmarks, in the order of the path."
  (mapcar (lambda (it) (plist-get (plist-get it :memory) :title))
          (seq-filter (lambda (it) (plist-get it :object)) (plist-get tadidy--place-layout :items))))

(ert-deftest tadidy-lot-b-test-read ()
  (tadidy-lot-b-test--with-palace
    (let* ((sofa (tadidy--item (tadidy-rooms-test--item "Canapé")))
           (memory (plist-get sofa :memory)))
      ;; The first subheading only; the image and the note.
      (should (equal '("Acheter du lait" nil nil) (tadidy-lot-b-test--memories)))
      (should (equal (tadidy-asset-file 'palace-obj-vase) (plist-get memory :image)))
      (should (equal "Au rayon frais." (plist-get memory :note)))
      (should (markerp (plist-get memory :marker)))
      ;; A landmark with a memory opens no workshop.
      (should-not (plist-get sofa :inner))
      (should-not (tadidy--opens sofa))
      ;; The popover: the number and the title, then the memory.
      (should (equal "1 · Canapé" (tadidy--object-title sofa)))
      (should (equal "Acheter du lait · Au rayon frais." (tadidy--memory-text memory)))
      (should (equal "Aucun souvenir · double clic pour en déposer un" (tadidy--memory-text nil)))
      ;; Without a memory: the title only.
      (should (equal "Four" (tadidy--object-title (tadidy--item (tadidy-rooms-test--item "Four"))))))
    ;; The image of the memory is on a card on the landmark; the number has a dot.
    (let* ((id (tadidy-rooms-test--item "Canapé"))
           (it (tadidy--item id))
           (image (rary-node (concat id "-mem")))
           (card (rary-node (concat id "-card"))))
      (should image)
      (should card)
      (should (equal (tadidy-asset-file 'palace-obj-vase) (rary-node-image image)))
      (should (equal id (plist-get (rary-node-data image) :of)))
      (should (>= (max (rary-node-w image) (rary-node-h image)) 48))
      ;; On the landmark: its bottom is in the object, below its top.
      (should (< (plist-get it :y) (+ (rary-node-y image) (rary-node-h image)) (+ (plist-get it :y) (plist-get it :h))))
      (should (string-match-p "/1m\\(-dark\\)?\\.svg\\'" (rary-node-image (rary-node (concat id "-num")))))
      ;; An object without a memory has no number.
      (should-not (rary-node (concat (tadidy-rooms-test--item "Horloge") "-num")))
      (should-not (rary-node (concat (tadidy-rooms-test--item "Horloge") "-mem")))
      ;; The pointer on the landmark raises it with its parts, in their order.
      (tadidy--hover-item id)
      (let ((order (mapcar #'rary-node-id (rary-nodes))))
        (should (< (cl-position id order :test #'equal)
                   (cl-position (concat id "-card") order :test #'equal)
                   (cl-position (concat id "-mem") order :test #'equal)
                   (cl-position (concat id "-num") order :test #'equal))))
      (tadidy--hover-item nil))
    ;; The read writes nothing.
    (should (equal (tadidy-lot-b-test--palace) (tadidy-rooms2-test--text room)))))

(ert-deftest tadidy-lot-b-test-panel ()
  (tadidy-lot-b-test--with-palace
    ;; RET on an object without a memory: the panel « Souvenir », empty.
    (tadidy--activate (tadidy-rooms-test--item "Horloge"))
    (should (equal "Souvenir" (plist-get (rary-panel) :title)))
    (should (equal "Horloge" (plist-get (rary-panel) :subtitle)))
    (should (equal "" (alist-get 'title (rary-panel-values))))
    (should (eq 'none (alist-get 'image (rary-panel-values))))
    (should (equal '("Image personnelle…" "Aucune") (last (tadidy-test--labels 'image) 2)))
    (should-not (assq 'remove (mapcar (lambda (b) (cons (plist-get b :key) b)) (plist-get (rary-panel) :buttons))))
    ;; An empty title: an error, nothing is written.
    (tadidy-test--press 'save 'title " ")
    (should (equal "Écrivez ce que vous retenez" (plist-get (tadidy-test--item 'title) :error)))
    (should (equal (tadidy-lot-b-test--palace) (tadidy-rooms2-test--text room)))
    ;; Enregistrer: the memory at the end of the landmark, one undo step.
    (tadidy-test--press 'save 'title "Payer l'électricité" 'note "Avant le 15" 'image 'none)
    (should (string-search "** Horloge\n:PROPERTIES:\n:TADIDY_X: 600\n:TADIDY_Y: 0\n:END:\n*** Payer l'électricité\nAvant le 15\n* Cuisine"
                           (tadidy-rooms2-test--text room)))
    (should (equal "Souvenir déposé : Payer l'électricité" (tadidy-test--toast)))
    (should (equal '("Acheter du lait" "Payer l'électricité" nil) (tadidy-lot-b-test--memories)))
    (tadidy-undo)
    (should (equal (tadidy-lot-b-test--palace) (tadidy-rooms2-test--text room)))
    ;; A landmark with a memory: its values, a new title and no image.
    (tadidy--activate (tadidy-rooms-test--item "Canapé"))
    (should (equal "Acheter du lait" (alist-get 'title (rary-panel-values))))
    (should (equal "Au rayon frais." (alist-get 'note (rary-panel-values))))
    (should (eq 'current (alist-get 'image (rary-panel-values))))
    (should (equal "Actuelle" (car (tadidy-test--labels 'image))))
    (tadidy-test--press 'save 'title "Acheter du pain" 'note "" 'image 'none)
    (should (string-search "*** Acheter du pain\n*** Autre idée\n** Horloge" (tadidy-rooms2-test--text room)))
    (tadidy-undo)
    (should (equal (tadidy-lot-b-test--palace) (tadidy-rooms2-test--text room)))
    ;; Retirer le souvenir: the first subheading goes, with its subtree.
    (tadidy--activate (tadidy-rooms-test--item "Canapé"))
    (tadidy-test--press 'remove)
    (should (string-search ":END:\n*** Autre idée\n** Horloge" (tadidy-rooms2-test--text room)))
    (should (equal "Souvenir retiré : Acheter du lait" (tadidy-test--toast)))
    (tadidy-undo)
    (should (equal (tadidy-lot-b-test--palace) (tadidy-rooms2-test--text room)))
    ;; The menu of an object: Souvenir… in place of Ouvrir.
    (tadidy--menu (list 'node (tadidy-rooms-test--item "Four") 'body) 0 0)
    (should (tadidy-test--option 'do "Souvenir…"))
    (should-not (tadidy-test--option 'do "Ouvrir"))
    (tadidy-test--press 'run 'do 'open)
    (should (equal "Four" (plist-get (rary-panel) :subtitle)))
    (rary-hide-panel)))

(ert-deftest tadidy-lot-b-test-drop ()
  (tadidy-lot-b-test--with-palace
    (let* ((tadidy-image-library (make-temp-file "tadidy-lib-" t))
           (file (tadidy-asset-file 'palace-frame))
           (id (tadidy-rooms-test--item "Four")))
      (unwind-protect
          (cl-letf (((symbol-function 'rary--pointer-xy) (lambda () '(10 . 10)))
                    ((symbol-function 'rary-hit) (lambda (_x _y) (list 'node id 'body)))
                    ((symbol-function 'rary-pixel-to-world)
                     (lambda (_x _y) (cons (+ (car (tadidy-rooms2-test--room "Cuisine")) 300) -20))))
            ;; On a landmark without a memory: a memory with the name of the file.
            (should (eq 'copy (tadidy--dnd (concat "file://" file) 'copy)))
            (should (string-search (format "*** palace-frame\n:PROPERTIES:\n:TADIDY_IMAGE: %s\n:END:\n"
                                           (abbreviate-file-name (expand-file-name "palace-frame.svg" tadidy-image-library)))
                                   (tadidy-rooms2-test--text room)))
            (should (equal 3 (length (tadidy-lot-b-test--memories))))
            (should (equal "palace-frame" (nth 2 (tadidy-lot-b-test--memories))))
            ;; Again: the title stays, the image changes.
            (setq id (tadidy-rooms-test--item "Four"))
            (should (eq 'copy (tadidy--dnd (concat "file://" (tadidy-asset-file 'palace-pin)) 'copy)))
            (should (equal "palace-frame" (nth 2 (tadidy-lot-b-test--memories))))
            (should (string-suffix-p "palace-pin.svg"
                                     (plist-get (plist-get (tadidy--item (tadidy-rooms-test--item "Four")) :memory) :image))))
        (delete-directory tadidy-image-library t)))))

(ert-deftest tadidy-lot-b-test-fill ()
  (tadidy-lot-b-test--with-palace
    ;; Less elements than landmarks: the next landmarks keep their memory.
    (should (= 1 (tadidy--palace-fill room '("Un"))))
    (should (equal '("Un" nil nil) (tadidy-lot-b-test--memories)))
    ;; The memory that exists goes: its image and its note too; the other subheading stays.
    (should (string-search ":END:\n*** Un\n*** Autre idée\n** Horloge" (tadidy-rooms2-test--text room)))
    (should (equal "Palais rempli : 1 souvenir" (tadidy-test--toast)))
    (tadidy-undo)
    (should (equal (tadidy-lot-b-test--palace) (tadidy-rooms2-test--text room)))
    ;; As many elements as landmarks, through the two rooms; one undo step.
    (should (= 3 (tadidy--palace-fill room '("Un" "Deux" "Trois"))))
    (should (equal '("Un" "Deux" "Trois") (tadidy-lot-b-test--memories)))
    (should (string-search "** Four\n:PROPERTIES:\n:TADIDY_X: 300\n:TADIDY_Y: 0\n:END:\n*** Trois\n"
                           (tadidy-rooms2-test--text room)))
    (should (equal "Palais rempli : 3 souvenirs" (tadidy-test--toast)))
    (tadidy-undo)
    (should (equal (tadidy-lot-b-test--palace) (tadidy-rooms2-test--text room)))
    ;; More elements than landmarks: the first ones, and the toast says the rest.
    (should (= 3 (tadidy--palace-fill room '("A" "B" "C" "D" "E"))))
    (should (equal '("A" "B" "C") (tadidy-lot-b-test--memories)))
    (should (equal "Palais rempli : 3 souvenirs · 5 éléments, 3 objets : 2 non placés" (tadidy-test--toast)))
    (tadidy-undo)
    (should (equal (tadidy-lot-b-test--palace) (tadidy-rooms2-test--text room)))))

(ert-deftest tadidy-lot-b-test-sources ()
  (with-temp-buffer
    (org-mode)
    (insert "* Courses\n** Lait\n** [[https://pain.example][Pain]]\n*** Complet\n** Œufs\n"
            "* Liste\n:PROPERTIES:\n:ID: x\n:END:\nAvant tout :\n- Un\n  - sous-point\n- [ ] Deux\n- Trois\nFin de la liste.\n1. Autre liste\n"
            "* Rien\nDu texte.\n")
    (goto-char (point-min))
    (should (equal '("Lait" "Pain" "Œufs") (tadidy--source-items)))
    (re-search-forward "^\\* Liste")
    (should (equal '("Un" "Deux" "Trois") (tadidy--source-items)))
    (re-search-forward "^\\* Rien")
    (should-not (tadidy--source-items)))
  ;; The panel « Remplir depuis Org » of the menu of the palace.
  (tadidy-lot-b-test--with-palace
    (let ((source (make-temp-file "tadidy-source-" nil ".org"
                                  "* Projet\n** Semaine\n*** Lundi\n*** Mardi\n*** Mercredi\n*** Jeudi\n* Seul\n")))
      (unwind-protect
          (cl-letf (((symbol-function 'tadidy--files) (lambda () (list source)))
                    ((symbol-function 'rary-panel-edit) #'ignore))
            (tadidy--place-menu)
            (should (tadidy-test--option 'do "Remplir depuis Org…"))
            (should-not (plist-get (tadidy-test--option 'do "Vider les souvenirs") :disabled))
            (tadidy-test--press 'run 'do 'fill)
            (should (equal "Remplir depuis Org" (plist-get (rary-panel) :title)))
            (should (equal '("Projet" "Semaine") (tadidy-test--labels 'hit)))
            (should (string-prefix-p (concat (file-name-base source) " › Projet · 4 éléments")
                                     (plist-get (tadidy-test--option 'hit "Semaine") :detail)))
            ;; The search on the path, then Remplir.
            (tadidy-test--set 'query "semaine")
            (should (equal '("Semaine") (tadidy-test--labels 'hit)))
            (tadidy-test--press 'fill 'hit 0)
            (should (equal '("Lundi" "Mardi" "Mercredi") (tadidy-lot-b-test--memories)))
            (should (equal "Palais rempli : 3 souvenirs · 4 éléments, 3 objets : 1 non placé" (tadidy-test--toast))))
        (when-let* ((buf (find-buffer-visiting source)))
          (kill-buffer buf))
        (delete-file source)))))

(ert-deftest tadidy-lot-b-test-clear ()
  (tadidy-lot-b-test--with-palace
    (tadidy--palace-fill room '("Un" "Deux"))
    (should (equal '("Un" "Deux" nil) (tadidy-lot-b-test--memories)))
    (tadidy--place-menu)
    (tadidy-test--press 'run 'do 'clear)
    ;; All the subheadings of the landmarks go; the landmarks stay.
    (should (equal '(nil nil nil) (tadidy-lot-b-test--memories)))
    (should-not (string-search "***" (tadidy-rooms2-test--text room)))
    (should (equal '("Canapé" "Horloge" "Four") (tadidy-rooms2-test--objects)))
    (should (equal "Souvenirs retirés : 2" (tadidy-test--toast)))
    ;; One undo step.
    (tadidy-undo)
    (should (equal '("Un" "Deux" nil) (tadidy-lot-b-test--memories)))
    ;; Without a memory, the line of the menu is off.
    (tadidy--palace-clear room)
    (tadidy--place-menu)
    (should (plist-get (tadidy-test--option 'do "Vider les souvenirs") :disabled))
    (rary-hide-panel)))

;;; tadidy-lot-b-test.el ends here
