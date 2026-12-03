;;; tadidy-palace-objects-test.el --- Tests of the objects of the memory palace  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the objects of the memory palace: the rule of the hold
;; (on a surface, from the ceiling, on the wall), the drop at any
;; height, the hangers, the panel of an object (create and change),
;; the menu of an object, the drawings of the palace and the drop of
;; an image file.  Run with "make test", after test/tadidy-test.el,
;; test/tadidy-rooms-test.el and test/tadidy-rooms2-test.el: the tests
;; use their macros.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(ert-deftest tadidy-palace-objects-test-hold ()
  (let ((world (tadidy--world-of '(:platforms ((100 -80 70))))))
    ;; Near a surface: on it.  In a surface by 24 units at most: on it too.
    (should (equal '(nil . 0) (tadidy--palace-hold world 500 -30 90 -760)))
    (should (equal '(nil . 0) (tadidy--palace-hold world 500 20 90 -760)))
    (should (equal '(nil . -80) (tadidy--palace-hold world 135 -110 90 -760)))
    (should (equal '(nil . -80) (tadidy--palace-hold world 135 -60 90 -760)))
    ;; Far from a surface: on the wall, at its height.
    (should (equal '(wall . -300) (tadidy--palace-hold world 500 -300 90 -760)))
    (should (equal '(wall . -130) (tadidy--palace-hold world 135 -130 90 -760)))
    ;; The top near the ceiling: from the ceiling.  Never above it.
    (should (equal '(ceiling . -620) (tadidy--palace-hold world 500 -620 90 -760)))
    (should (equal '(ceiling . -670) (tadidy--palace-hold world 500 -900 90 -760)))))

(ert-deftest tadidy-palace-objects-test-drop-and-hangers ()
  (tadidy-rooms2-test--with-room "memoire.org" tadidy-rooms2-test--palace
    (tadidy-rooms2-test--enter room 'palace)
    (let ((entree (car (tadidy-rooms2-test--room "Entrée")))
          (key (lambda () (tadidy-rooms-test--item "Clé de la cave"))))
      ;; Far from a surface: the object stays at its height, on the wall.
      (tadidy-rooms2-test--drag (funcall key) (+ entree 260) -300)
      (should (string-search ":TADIDY_X: 260\n:TADIDY_Y: -300" (tadidy-rooms2-test--text room)))
      (should (equal (cons (+ entree 260) -300) (tadidy-rooms2-test--foot (funcall key))))
      (should (eq 'wall (plist-get (tadidy--item (funcall key)) :hang)))
      ;; A nail and a wire in V: two lines from the nail to the top corners.
      (let* ((it (tadidy--item (funcall key)))
             ;; The dashes of the red thread are lines too: not hangers.
             (lines (seq-filter (lambda (d) (and (eq 'line (nth 1 d))
                                                 (not (memq (car (nth 3 d)) (list (car tadidy--thread-colors)
                                                                                  (cdr tadidy--thread-colors))))))
                                rary--decor)))
        (should (= 2 (length lines)))
        (dolist (l lines)
          (should (eq 'back (car l)))
          (should (= (+ 3 (plist-get it :y)) (nth 3 (nth 2 l))))))
      ;; Near the ceiling: a chain from the ceiling to the top of the object.
      (tadidy-rooms2-test--drag (funcall key) (+ entree 260) -640)
      (should (string-search ":TADIDY_Y: -640" (tadidy-rooms2-test--text room)))
      (let ((it (tadidy--item (funcall key))))
        (should (eq 'ceiling (plist-get it :hang)))
        (should-not (seq-some (lambda (d) (and (eq 'line (nth 1 d)) (eq 'back (car d)))) rary--decor))
        (should (seq-some (lambda (d) (and (eq 'ellipse (nth 1 d))
                                           (< (abs (- (nth 0 (nth 2 d)) (+ entree 260))) 1)
                                           (= tadidy--ceiling (nth 1 (nth 2 d)))))
                          rary--decor)))
      ;; All the objects stand or hang: nothing floats.
      (tadidy-rooms2-test--grounded)
      ;; In a secret palace, the same object stands on the ground.
      (tadidy--to-road)
      (tadidy--enter (list :kind 'palace :source room :title "Mémoire" :look 'cave))
      (should (= 0 (cdr (tadidy-rooms2-test--foot (funcall key)))))
      (should-not (plist-get (tadidy--item (funcall key)) :hang)))))

(defun tadidy-palace-objects-test--palace ()
  "Return the drawings of the category « Palais » of `tadidy--palace-catalogue'."
  (cdr (assoc "Palais" tadidy--palace-catalogue)))

(ert-deftest tadidy-palace-objects-test-assets ()
  (should (= 18 (length (tadidy-palace-objects-test--palace))))
  (should (equal '("Socle" "Lampadaire" "Buste" "Vase" "Plante" "Livres" "Horloge" "Clé" "Coffre" "Globe"
                   "Tableau" "Bougeoir" "Miroir" "Lanterne" "Pastille" "Cristal" "Rocher" "Colonne")
                 (mapcar #'car (tadidy-palace-objects-test--palace))))
  (pcase-dolist (`(,_ ,asset) (tadidy-palace-objects-test--palace))
    (should (tadidy-asset-file asset))
    (should (string-suffix-p "-dark.svg" (tadidy-asset-file asset t)))
    (should (assq asset tadidy--asset-size)))
  ;; TADIDY_ASSET: palace-obj-vase gives the vase.
  (should (eq 'palace-obj-vase (tadidy-asset-for '(:title "Souvenir" :asset-name palace-obj-vase))))
  (should (equal '(60 . 90) (tadidy--size 'palace-obj-vase nil))))

(ert-deftest tadidy-palace-objects-test-panel-create ()
  (tadidy-rooms2-test--with-room "memoire.org" tadidy-rooms2-test--palace
    (tadidy-rooms2-test--enter room 'palace)
    (let ((biblio (car (tadidy-rooms2-test--room "Bibliothèque"))))
      ;; The menu of the background: Nouvel objet… at the point of the menu.
      (tadidy--menu nil (+ biblio 300) -400)
      (tadidy-test--press 'run 'do 'create)
      (should (equal "Nouvel objet" (plist-get (rary-panel) :title)))
      (should (equal "Bibliothèque" (plist-get (rary-panel) :subtitle)))
      (should (equal '(340 570) (plist-get (rary-panel) :columns)))
      ;; The tiles: the drawings of the category, then Image personnelle… and Par défaut.
      (let ((options (plist-get (tadidy-test--item 'drawing) :options)))
        (should (equal (append (mapcar #'car (tadidy-palace-objects-test--palace)) '("Image personnelle…" "Par défaut"))
                       (mapcar (lambda (o) (plist-get o :label)) options)))
        (dolist (o options)
          (unless (eq 'image (plist-get o :value))
            (should (file-exists-p (plist-get o :image))))))
      ;; Image personnelle… shows the switch of the library.
      (should-not (tadidy-test--item 'keep))
      (tadidy-test--set 'drawing 'image)
      (should (tadidy-test--item 'keep))
      ;; An empty title: an error, nothing is written.
      (tadidy-test--press 'create 'title " " 'drawing 'default)
      (should (equal "Écrivez un titre" (plist-get (tadidy-test--item 'title) :error)))
      (should (equal tadidy-rooms2-test--palace (tadidy-rooms2-test--text room)))
      ;; Créer: the title, the note, the drawing and the size in one undo step.
      (tadidy-test--press 'create 'title "Lanterne de grand-mère" 'note "Le soir de la panne"
                          'drawing (assoc "Lanterne" (tadidy-palace-objects-test--palace)) 'size 1.4)
      (should (string-search
               (concat "** Livre rouge\n** Lanterne de grand-mère\n:PROPERTIES:\n:TADIDY_X: 300\n"
                       ":TADIDY_Y: -400\n:TADIDY_ASSET: palace-obj-lanterne\n:TADIDY_SCALE: 1.4\n:END:\n"
                       "Le soir de la panne\n* Grenier")
               (tadidy-rooms2-test--text room)))
      (should (equal "Objet créé : Lanterne de grand-mère" (tadidy-test--toast)))
      (let ((it (tadidy--item (tadidy-rooms-test--item "Lanterne de grand-mère"))))
        (should (eq 'palace-obj-lanterne (plist-get it :asset)))
        (should (equal "Le soir de la panne" (plist-get it :subtitle)))
        ;; A lantern hangs from the ceiling, at any height.
        (should (eq 'ceiling (plist-get it :hang))))
      (tadidy-undo)
      (should (equal tadidy-rooms2-test--palace (tadidy-rooms2-test--text room)))
      ;; Near the floor: the new object stands on it.
      (tadidy--object-panel (+ biblio 300) -20)
      (tadidy-test--press 'create 'title "Coffre")
      (should (string-search "** Coffre\n:PROPERTIES:\n:TADIDY_X: 300\n:TADIDY_Y: 0\n:END:"
                             (tadidy-rooms2-test--text room))))))

(ert-deftest tadidy-palace-objects-test-edit ()
  (tadidy-rooms2-test--with-room "memoire.org" tadidy-rooms2-test--palace
    (tadidy-rooms2-test--enter room 'palace)
    (let ((id (tadidy-rooms-test--item "Clé de la cave")))
      ;; The menu of an object: Modifier l'objet… and the chips Taille.
      (tadidy--menu (list 'node id 'body) 0 0)
      (should (tadidy-test--option 'do "Modifier l'objet…"))
      (should (tadidy-test--option 'size "Grand"))
      (tadidy-test--press 'run 'do 'edit)
      (should (equal "Modifier l'objet" (plist-get (rary-panel) :title)))
      (should (equal "Clé de la cave" (alist-get 'title (rary-panel-values))))
      (should (equal "Sous le pot de fleurs." (alist-get 'note (rary-panel-values))))
      (should (eq 'current (alist-get 'drawing (rary-panel-values))))
      ;; No change: nothing is written.
      (tadidy-test--press 'save)
      (should (equal tadidy-rooms2-test--palace (tadidy-rooms2-test--text room)))
      ;; A new title, note and drawing in one undo step.
      (tadidy--object-panel nil nil (tadidy-rooms-test--item "Clé de la cave"))
      (tadidy-test--press 'save 'title "Clé du grenier" 'note "Dans la boîte bleue"
                          'drawing (assoc "Clé" (tadidy-palace-objects-test--palace)))
      (should (string-search
               "** Clé du grenier\n:PROPERTIES:\n:TADIDY_ASSET: palace-obj-cle\n:END:\nDans la boîte bleue\n"
               (tadidy-rooms2-test--text room)))
      (should (equal "Objet modifié : Clé du grenier" (tadidy-test--toast)))
      (tadidy-undo)
      (should (equal tadidy-rooms2-test--palace (tadidy-rooms2-test--text room)))
      ;; The chips Taille of the menu write TADIDY_SCALE.
      (tadidy--menu (list 'node (tadidy-rooms-test--item "Clé de la cave") 'body) 0 0)
      (tadidy-test--press 'run 'size 2.0)
      (should (string-search "** Clé de la cave\n:PROPERTIES:\n:TADIDY_SCALE: 2\n:END:"
                             (tadidy-rooms2-test--text room))))))

(ert-deftest tadidy-palace-objects-test-drop-file ()
  (tadidy-rooms2-test--with-room "memoire.org" tadidy-rooms2-test--palace
    (tadidy-rooms2-test--enter room 'palace)
    (should (assoc "^file:" dnd-protocol-alist))
    (should (eq 'tadidy--dnd (cdr (assoc "^file:" dnd-protocol-alist))))
    (let* ((grenier (car (tadidy-rooms2-test--room "Grenier")))
           (file (tadidy-asset-file 'palace-frame)))
      (cl-letf (((symbol-function 'rary--pointer-xy) (lambda () '(10 . 10)))
                ((symbol-function 'rary-pixel-to-world) (lambda (_x _y) (cons (+ grenier 200) 0))))
        (should (eq 'copy (tadidy--dnd (concat "file://" file) 'copy))))
      ;; A copy in the library, the name of the file as title, on the floor.
      (let ((copy (expand-file-name "palace-frame.svg" tadidy-image-library))
            (text (tadidy-rooms2-test--text room)))
        (should (file-exists-p copy))
        (should (string-search (concat "* Grenier\n** palace-frame\n:PROPERTIES:\n:TADIDY_X: 200\n:TADIDY_Y: 0\n"
                                       ":TADIDY_IMAGE: " (abbreviate-file-name copy) "\n:END:\n")
                               text))))))

(provide 'tadidy-palace-objects-test)
;;; tadidy-palace-objects-test.el ends here
