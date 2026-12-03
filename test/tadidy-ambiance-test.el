;;; tadidy-ambiance-test.el --- Tests of the decors of a house, of the decor vide and of the column  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the decors of the rooms of the palace: the house of
;; the rank, the decor `vide' and its property TADIDY_COLOR, the floor
;; darker than the wall, the marble without columns, and the column as
;; an object of the catalogue.  Run with "make test", after
;; test/tadidy-test.el, test/tadidy-rooms-test.el,
;; test/tadidy-rooms2-test.el, test/tadidy-lot-a-test.el and
;; test/tadidy-lot-e-test.el: the tests use their macros.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defun tadidy-ambiance-test--decor (decor &optional color dark)
  "Return the decor of a palace of one room with DECOR and COLOR, in the theme DARK."
  (tadidy--palace-decor (list :x0 0 :x1 2000 :ceiling tadidy--ceiling :items nil
                              :rooms (list (list 160 1800 nil "Pièce" decor nil 1600 color)))
                        dark "t"))

(ert-deftest tadidy-ambiance-test-default-decor ()
  ;; A room without decor, or with an unknown decor, has the house of its rank.
  (should (equal '(lin sauge brume lin sauge)
                 (mapcar (lambda (rank) (car (tadidy--palace-room-decor nil nil rank))) '(0 1 2 3 4))))
  (should (equal '(brume nil nil) (tadidy--palace-room-decor "plage" nil 2)))
  (should (equal '(faience nil nil) (tadidy--palace-room-decor " Faience " nil 0 "#EADFCC"))))

(ert-deftest tadidy-ambiance-test-vide-color ()
  ;; The decor vide reads TADIDY_COLOR: a color #rrggbb or a name of Emacs.
  (should (equal '(vide nil #xEADFCC) (tadidy--palace-room-decor "vide" nil 0 " #EADFCC ")))
  (should (equal '(vide nil #xFFFFFF) (tadidy--palace-room-decor "vide" nil 0 "white")))
  ;; A color that Emacs cannot read: no color.
  (should (equal '(vide nil nil) (tadidy--palace-room-decor "vide" nil 0 "pas une couleur")))
  ;; The wall has the color of the room, else the color of the theme.
  (let ((wall (lambda (color dark)
                (nth 4 (nth 1 (plist-get (tadidy-ambiance-test--decor 'vide color dark) :backdrop))))))
    (should (= #xEADFCC (funcall wall #xEADFCC nil)))
    (should (= #xFFFFFF (funcall wall nil nil)))
    (should (= #x1E2227 (funcall wall nil t)))))

(ert-deftest tadidy-ambiance-test-floor-darker ()
  ;; In the two themes, the floor of a house is darker than the foot of
  ;; its wall: the plain wall, or the white tiles of the faience.
  (let ((light (lambda (c) (+ (* 0.2126 (ash c -16)) (* 0.7152 (logand (ash c -8) 255)) (* 0.0722 (logand c 255))))))
    (dolist (dark '(nil t))
      (dolist (decor '(lin sauge brume faience))
        (let* ((items (plist-get (tadidy-ambiance-test--decor decor nil dark) :decor))
               (wall (tadidy--place-color 'palace-home (if (eq decor 'faience) :tile (intern (format ":%s" decor)))
                                          dark))
               ;; The floor: the first rectangle from y 0 to 60.
               (floor (seq-find (lambda (it) (and (eq 'rect (nth 1 it)) (equal '(0 60) (list (nth 1 (nth 2 it)) (nth 3 (nth 2 it))))))
                                items)))
          (should floor)
          (should (< (funcall light (car (nth 3 floor))) (* 0.85 (funcall light wall)))))))))

(ert-deftest tadidy-ambiance-test-no-column ()
  ;; The marble has its chandeliers, and no column: a column is an object.
  (let ((ids (mapcar (lambda (n) (plist-get n :id)) (plist-get (tadidy-ambiance-test--decor 'marbre) :nodes))))
    (should (seq-some (lambda (id) (string-prefix-p "t-lamp" id)) ids))
    (should-not (seq-some (lambda (id) (string-prefix-p "t-col" id)) ids)))
  (should (equal '("Colonne" palace-column floor nil)
                 (assoc "Colonne" (cdr (assoc "Palais" tadidy--palace-catalogue)))))
  (should (equal '(floor) (tadidy--palace-place 'palace-column)))
  (should (equal '(90 . 306) (tadidy--size 'palace-column nil))))

(ert-deftest tadidy-ambiance-test-column-object ()
  (tadidy-lot-e-test--with-palace
    (let ((x0 (tadidy-lot-a-test--x0 "Cuisine"))
          (tadidy-confirm-delete nil))
      ;; A column put in the air stands on the floor.
      (tadidy-lot-a-test--tile "Colonne")
      (tadidy--stamp-at (+ x0 420) -300)
      (should (string-search (concat "** Colonne\n:PROPERTIES:\n:TADIDY_X: 420\n:TADIDY_Y: 0\n"
                                     ":TADIDY_ASSET: palace-column\n:END:\n")
                             (tadidy-rooms2-test--text room)))
      (should (equal '(90 . 306) (let ((it (tadidy--item (tadidy-rooms-test--item "Colonne"))))
                                   (cons (plist-get it :w) (plist-get it :h)))))
      ;; It moves, and stays on the floor.
      (tadidy-rooms2-test--drag (tadidy-rooms-test--item "Colonne") (+ x0 600) -100)
      (should (string-search ":TADIDY_X: 600\n:TADIDY_Y: 0\n:TADIDY_ASSET: palace-column\n"
                             (tadidy-rooms2-test--text room)))
      ;; It goes.
      (rary-select (list (tadidy-rooms-test--item "Colonne")))
      (tadidy-delete)
      (should-not (string-search "Colonne" (tadidy-rooms2-test--text room))))))

(ert-deftest tadidy-ambiance-test-set-decor-color ()
  (tadidy-lot-e-test--with-palace
    (let ((inhibit-message t)
          (marker (nth 2 (tadidy-rooms2-test--room "Cuisine"))))
      ;; Vide with a color: the two properties, in one undo step.
      (tadidy--set-decor marker "Cuisine" 'vide "#EADFCC")
      (should (string-search "* Cuisine\n:PROPERTIES:\n:TADIDY_DECOR: vide\n:TADIDY_COLOR: #EADFCC\n:END:\n"
                             (tadidy-rooms2-test--text room)))
      (should (equal "Décor changé : Cuisine" (tadidy-test--toast)))
      (should (equal '(vide #xEADFCC) (let ((r (tadidy-rooms2-test--room "Cuisine"))) (list (nth 4 r) (nth 7 r)))))
      ;; Another decor removes the color.
      (tadidy--set-decor marker "Cuisine" 'lin "#EADFCC")
      (should (string-search "* Cuisine\n:PROPERTIES:\n:TADIDY_DECOR: lin\n:END:\n" (tadidy-rooms2-test--text room)))
      (tadidy-undo)
      (should (string-search ":TADIDY_DECOR: vide\n:TADIDY_COLOR: #EADFCC\n" (tadidy-rooms2-test--text room)))
      ;; The panel: the line Couleur with the tile Vide only, Auto removes the color.
      (tadidy--decor-panel (tadidy-rooms2-test--room "Cuisine"))
      (should (eq 'vide (alist-get 'decor (rary-panel-values))))
      (should (equal "#EADFCC" (alist-get 'color (rary-panel-values))))
      (should (equal '("Auto" "" "" "" "" "" "" "") (tadidy-test--labels 'color)))
      (should (string-search "TADIDY_COLOR" (plist-get (rary-panel) :footer)))
      (tadidy-test--set 'decor 'lin)
      (should-not (tadidy-test--item 'color))
      (tadidy-test--set 'decor 'vide)
      (tadidy-test--press 'apply 'color 'auto)
      (should (string-search "* Cuisine\n:PROPERTIES:\n:TADIDY_DECOR: vide\n:END:\n" (tadidy-rooms2-test--text room)))
      ;; A color of the user out of the list: one more swatch, selected.
      (tadidy--set-decor (nth 2 (tadidy-rooms2-test--room "Cuisine")) "Cuisine" 'vide "#123456")
      (tadidy--decor-panel (tadidy-rooms2-test--room "Cuisine"))
      (should (equal "#123456" (plist-get (car (last (plist-get (tadidy-test--item 'color) :options))) :value)))
      (tadidy-test--press 'apply 'color "#DDE8F1")
      (should (string-search ":TADIDY_DECOR: vide\n:TADIDY_COLOR: #DDE8F1\n" (tadidy-rooms2-test--text room))))))

;;; tadidy-ambiance-test.el ends here
