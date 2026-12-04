;;; tadidy-tiles-test.el --- Tests of the menus of tiles  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the menus of the right click as grids of tiles: each
;; action is a tile with an image, a click on a tile runs it at once, a
;; disabled tile does nothing, the arrows select one tile in the whole
;; panel and RET runs it, the tiles of the kinds of the panel « Créer »
;; in the menu of a day open that panel, and each action of the
;; menus of lines of before is still a tile.  Run with "make test",
;; after test/tadidy-test.el, test/tadidy-rooms-test.el and
;; test/tadidy-rooms2-test.el: the tests use their macros.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defun tadidy-tiles-test--values ()
  "Return the values of the tiles of the menu that shows, in order.
Check that each action item is a chips item of tiles with a readable
image, that the panel has the width of the menus and a short footer."
  (let ((actions (tadidy--menu-actions (rary-panel)))
        (footer (plist-get (rary-panel) :footer)))
    (should actions)
    (dolist (i actions)
      (should (eq 'chips (plist-get i :type)))
      (dolist (o (plist-get i :options))
        (should (file-readable-p (plist-get o :image)))))
    (should (= tadidy--menu-width (plist-get (rary-panel) :width)))
    (should (or (null footer) (<= (length (split-string footer " · ")) 4)))
    (mapcan (lambda (i) (mapcar (lambda (o) (plist-get o :value)) (plist-get i :options)))
            actions)))

(defun tadidy-tiles-test--click (key value)
  "Click on the tile VALUE of the item KEY of the menu, as rary does."
  (let ((this-command 'rary-panel-click))
    (tadidy-test--set key value)))

(defun tadidy-tiles-test--select (key value)
  "Select the tile VALUE of the item KEY of the menu with an arrow key."
  (let ((this-command 'rary-panel-right))
    (tadidy-test--set key value)))

(defun tadidy-tiles-test--lost (before after)
  "Return the values of BEFORE that are not in AFTER."
  (seq-remove (lambda (v) (memq v after)) before))

(ert-deftest tadidy-tiles-test-road ()
  (tadidy-rooms-test--with-game
    (let* ((calls nil)
           (x (tadidy-time-x 630))
           (date (tadidy--k-date (floor x (tadidy--day-width)))))
      (cl-letf (((symbol-function 'tadidy--create-panel)
                 (lambda (&rest args) (push args calls)))
                ((symbol-function 'tadidy--sheet)
                 (lambda (&rest args) (push (cons 'sheet args) calls))))
        ;; The menu of an entry: the actions of before, as tiles.
        (let ((seen nil))
          (dolist (title '("Lire RFC" "Rapport" "Migration DB"))
            (tadidy--menu (list 'node (tadidy-test--node-of title) 'body) 0 0)
            (setq seen (append seen (tadidy-tiles-test--values)))
            (rary-hide-panel))
          (should-not (tadidy-tiles-test--lost
                       '(enter open done reschedule untime image room delete archive) seen)))
        ;; A click on a tile runs it at once.
        (let ((id (tadidy-test--node-of "Lire RFC")))
          (tadidy--menu (list 'node id 'body) 0 0)
          (should (equal "RET Ouvrir · t Fait · Suppr Supprimer" (plist-get (rary-panel) :footer)))
          (tadidy-tiles-test--click 'do 'open)
          (should-not (rary-panel))
          (should (equal (list (list 'sheet id)) calls)))
        (setq calls nil)
        ;; The menu of a day: three sections, the actions of before.
        (tadidy--menu nil x -10)
        (should (equal '("Créer" "Aller" "Jour")
                       (mapcar (lambda (s) (plist-get s :label)) (plist-get (rary-panel) :sections))))
        (should (equal "10:30" (plist-get (rary-panel) :subtitle)))
        (should (equal "n Créer · Q Quêtes · . Aujourd'hui" (plist-get (rary-panel) :footer)))
        (let ((values (tadidy-tiles-test--values)))
          (should (equal '(task project article presentation palace district import
                               tadidy-quests tadidy-today tadidy-goto-date sewer tidy tadidy-refresh)
                         values))
          ;; « Nouvelle salle… » of before is the tile Palais of the panel « Créer ».
          (should-not (tadidy-tiles-test--lost
                       '(task tidy sewer tadidy-quests tadidy-refresh tadidy-today tadidy-goto-date)
                       values)))
        ;; The kinds after Tâche: the panel « Créer » with that tile.
        (dolist (kind '(project article presentation palace district import))
          (setq calls nil)
          (tadidy--menu nil x -10)
          (tadidy-tiles-test--click 'do kind)
          (should-not (rary-panel))
          (should (equal (list (list kind 630 date)) calls)))
        ;; The arrows select one tile in the whole panel; RET runs it.
        (setq calls nil)
        (tadidy--menu nil x -10)
        (tadidy-tiles-test--select 'do2 'sewer)
        (should (rary-panel))
        (should (eq 'sewer (alist-get 'do2 (rary-panel-values))))
        (tadidy-tiles-test--select 'do 'article)
        (should (rary-panel))
        (should-not calls)
        (should (eq 'article (alist-get 'do (rary-panel-values))))
        (should-not (alist-get 'do2 (rary-panel-values)))
        (should (eq 'tadidy-menu-run (key-binding (kbd "RET"))))
        (tadidy-menu-run)
        (should-not (rary-panel))
        (should (equal (list (list 'article 630 date)) calls))
        ;; The sewer: Créer is the panel « Créer ».
        (setq calls nil)
        (tadidy--enter (list :kind 'sewer))
        (tadidy--menu nil 0 0)
        (should (equal '(create import quests leave) (tadidy-tiles-test--values)))
        (tadidy-tiles-test--click 'do 'create)
        (should (equal '(nil) calls))))))

(ert-deftest tadidy-tiles-test-workshop ()
  (tadidy-rooms-test--with-game
    (tadidy-rooms-test--enter-workshop)
    (tadidy--place-menu)
    (should (equal '(create leave) (tadidy-tiles-test--values)))
    (should (equal "Sous-tâche" (car (tadidy-test--labels 'do))))
    (rary-hide-panel)
    ;; A floor: Sortir is not there, the actions of an Org entry are.
    (let ((id (seq-find (lambda (id) (plist-get (tadidy--item id) :floor)) (hash-table-keys tadidy--nodes))))
      (tadidy--menu (list 'node id 'body) 0 0)
      (should-not (tadidy-tiles-test--lost '(open done delete) (tadidy-tiles-test--values)))
      (rary-hide-panel))))

(ert-deftest tadidy-tiles-test-palace ()
  (tadidy-rooms2-test--with-room "memoire.org" tadidy-rooms2-test--palace
    (tadidy-rooms2-test--enter room 'palace)
    (let ((cleared nil))
      (cl-letf (((symbol-function 'tadidy--palace-clear) (lambda (&rest _) (setq cleared t))))
        ;; Four sections and Sortir, the actions of before.
        (tadidy--place-menu)
        (should (equal '("Parcourir" "Créer" "Construire" "Souvenirs" nil)
                       (mapcar (lambda (s) (plist-get s :label)) (plist-get (rary-panel) :sections))))
        (should (equal '(revise walk create room template build decor wider thread fill clear day leave)
                       (tadidy-tiles-test--values)))
        ;; No memory: Vider is disabled, a click and RET do nothing.
        (should (plist-get (tadidy-test--option 'do "Vider") :disabled))
        (tadidy-tiles-test--click 'do4 'clear)
        (should (rary-panel))
        (tadidy-menu-run)
        (should (rary-panel))
        (should-not cleared)
        (rary-hide-panel)
        ;; The mode Construire: Terminer and Ordre.
        (let ((tadidy--build-mode t))
          (tadidy--place-menu)
          (should (memq 'reorder (tadidy-tiles-test--values)))
          (should (tadidy-test--option 'do "Terminer"))
          (rary-hide-panel))))
    ;; An object: Souvenir, Modifier, Fait, Supprimer and the chips Taille.
    (let ((id (tadidy-rooms-test--item "Lettre")))
      (tadidy--menu (list 'node id 'body) 0 0)
      (should (equal '(open edit done delete) (tadidy-tiles-test--values)))
      (should (equal "Souvenir" (car (tadidy-test--labels 'do))))
      (should (tadidy-test--item 'size))
      (rary-hide-panel))
    ;; The sign of a room: Décor.
    (let ((id (seq-find (lambda (id) (eq 'room-sign (plist-get (tadidy--item id) :asset)))
                        (hash-table-keys tadidy--nodes))))
      (tadidy--menu (list 'node id 'body) 0 0)
      (should (memq 'decor (tadidy-tiles-test--values)))
      (rary-hide-panel))))

(ert-deftest tadidy-tiles-test-world ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-world-test--text
    (tadidy-world-test--enter room)
    (tadidy--place-menu)
    (should (equal '(walk publish create template build decor wider thread leave) (tadidy-tiles-test--values)))
    (should (equal '("Jouer" "Publier" "Section") (seq-take (tadidy-test--labels 'do) 3)))
    (rary-hide-panel)))

;;; tadidy-tiles-test.el ends here
