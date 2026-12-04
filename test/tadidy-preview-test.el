;;; tadidy-preview-test.el --- Tests of the preview of an object of a world  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the preview of an object of a world (the play of one
;; object): the command, the popover, the menu and the help line.  And
;; the help near an object: the key caps of its actions in the HUD.
;; Run with "make test", after test/tadidy-test.el,
;; test/tadidy-rooms-test.el, test/tadidy-rooms2-test.el,
;; test/tadidy-world-test.el and test/tadidy-play-test.el: the tests
;; use their macros and their world.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(ert-deftest tadidy-preview-test-one-object ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-play-test--world
    (tadidy-world-test--enter room)
    (should (eq 'tadidy-preview (key-binding (kbd "i"))))
    (should (string-search "i aperçu" (tadidy--place-help-line)))
    ;; Near Trois: the preview presents Trois only, from its first page.
    (tadidy-rooms-test--stand (tadidy-rooms-test--item "Trois"))
    (tadidy-preview)
    (should (plist-get tadidy--play :only))
    (should (equal "Trois" (tadidy-play-test--title)))
    (should (string-search "élément 1" (tadidy-play-test--card)))
    (should (equal "Aperçu · Trois · → suivant · ← précédent · Espace page · Échap fin"
                   (tadidy--place-help-line)))
    ;; The pages of the object, then the end with no card « Fin ».
    (tadidy-play-next)
    (should (= 1 (plist-get tadidy--play :page)))
    (tadidy-play-next)
    (should-not tadidy--play)
    (should-not (rary-node "play-card"))
    (should-not (rary-panel))
    ;; ← before the first page stops too.
    (tadidy--preview (tadidy-rooms-test--item "Un"))
    (should (equal "Un" (tadidy-play-test--title)))
    (tadidy-play-previous)
    (should-not tadidy--play)
    (should-not (rary-panel))
    ;; A click on another object stops the preview.
    (tadidy--preview (tadidy-rooms-test--item "Deux"))
    (let ((id (tadidy-rooms-test--item "Quatre")))
      (cl-letf (((symbol-function 'rary--event-xy) (lambda (_) '(10 . 10)))
                ((symbol-function 'rary-hit) (lambda (&rest _) (list 'node id 'body))))
        (tadidy-mouse-down nil)))
    (should-not tadidy--play)))

(ert-deftest tadidy-preview-test-errors ()
  ;; Out of a world: an error.  In a world, far from all objects: an error.
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-play-test--world
    (should-error (tadidy-preview) :type 'user-error)
    (tadidy-world-test--enter room)
    (setq tadidy--at nil)
    (rary-select nil)
    (should-error (tadidy-preview) :type 'user-error)
    (should-not tadidy--play)
    ;; The selected object, when the player is near no object.
    (let ((tadidy--quiet t))
      (rary-select (list (tadidy-rooms-test--item "Deux"))))
    (tadidy-preview)
    (should (equal "Deux" (tadidy-play-test--title)))
    (tadidy-play-stop)))

(ert-deftest tadidy-preview-test-popover-menu ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-play-test--world
    (tadidy-world-test--enter room)
    (let ((id (tadidy-rooms-test--item "Quatre"))
          buttons)
      ;; The popover of an object of the world has the button Aperçu.
      (cl-letf (((symbol-function 'rary-show-popover)
                 (lambda (_id _title _subtitle _accent b) (setq buttons b) t)))
        (tadidy--popover id))
      (should (equal "Aperçu (i)" (nth 2 (assq 'preview buttons))))
      (should (file-readable-p (nth 1 (assq 'preview buttons))))
      (tadidy--popover-click id 'preview)
      (should (equal "Quatre" (tadidy-play-test--title)))
      (should (plist-get tadidy--play :only))
      (tadidy-play-stop)
      ;; The menu of the object has the tile Aperçu, and its key in the footer.
      (tadidy--menu (list 'node id 'body) 0 0)
      (should (tadidy-test--option 'do "Aperçu"))
      (should (string-search "i Aperçu" (plist-get (rary-panel) :footer)))
      (tadidy-test--press 'run 'do 'preview)
      (should (equal "Quatre" (tadidy-play-test--title)))
      (tadidy-play-stop))))

(ert-deftest tadidy-preview-test-palace ()
  ;; An object of a palace has no button Aperçu.
  (tadidy-rooms2-test--with-room "memoire.org" tadidy-rooms2-test--palace
    (tadidy-rooms2-test--enter room 'palace)
    (let (buttons)
      (cl-letf (((symbol-function 'rary-show-popover)
                 (lambda (_id _title _subtitle _accent b) (setq buttons b) t)))
        (tadidy--popover (tadidy-rooms-test--item "Lettre")))
      (should buttons)
      (should-not (assq 'preview buttons)))
    (tadidy--menu (list 'node (tadidy-rooms-test--item "Lettre") 'body) 0 0)
    (should-not (tadidy-test--option 'do "Aperçu"))
    (rary-hide-panel)))

;;;; The help near an object

(defun tadidy-preview-test--texts ()
  "Return the texts of the help near an object that shows in the HUD."
  (delq nil (mapcar (lambda (it) (and (member it rary--hud) (car it))) tadidy--near-hud)))

(ert-deftest tadidy-preview-test-near-help ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-play-test--world
    (tadidy-world-test--enter room)
    (let ((id (tadidy-rooms-test--item "Quatre")))
      ;; Near an object of a world: its key caps and their labels, in the HUD.
      (tadidy-rooms-test--stand id)
      (should (equal '(("RET" . "Ouvrir") ("t" . "Fait") ("i" . "Aperçu")) (tadidy--near-actions id)))
      (tadidy--near-update)
      (should (equal '("RET" "Ouvrir" "t" "Fait" "i" "Aperçu") (tadidy-preview-test--texts)))
      ;; Two items for each action: the image of the cap and its key, then the label.
      (should (= 9 (length tadidy--near-hud)))
      (should (equal (tadidy-asset-file 'keycap (tadidy--dark-p)) (plist-get (nthcdr 6 (car tadidy--near-hud)) :image)))
      ;; The help line and the title stay.
      (should (seq-find (lambda (it) (and (stringp (car it)) (string-search "aperçu" (car it)))) rary--hud))
      ;; A new HUD keeps the help.
      (tadidy--set-hud)
      (should (equal '("RET" "Ouvrir" "t" "Fait" "i" "Aperçu") (tadidy-preview-test--texts)))
      ;; The player walks: no help.
      (setf (tadidy-motion-state-vx tadidy--body) 120.0)
      (tadidy--near-update)
      (should-not tadidy--near-hud)
      (should-not (member "Aperçu" (mapcar #'car rary--hud)))
      (setf (tadidy-motion-state-vx tadidy--body) 0.0)
      (tadidy--near-update)
      (should tadidy--near-hud)
      ;; A panel hides it, its close shows it again.
      (tadidy-help)
      (should-not tadidy--near-hud)
      (rary-hide-panel)
      (should (equal '("RET" "Ouvrir" "t" "Fait" "i" "Aperçu") (tadidy-preview-test--texts)))
      ;; During the play: no help.
      (tadidy--preview id)
      (should tadidy--play)
      (should-not tadidy--near-hud)
      (should-not (member "Aperçu" (mapcar #'car rary--hud)))
      (tadidy-play-stop)
      (tadidy--near-update)
      (should (tadidy-preview-test--texts))
      ;; Far from all objects: no help.
      (setq tadidy--at nil)
      (tadidy--near-update)
      (should-not tadidy--near-hud)
      (should-not (member "Ouvrir" (mapcar #'car rary--hud))))
    ;; The exit of the world: Sortir.
    (let ((exit (seq-find (lambda (id) (eq 'exit (tadidy--opens (tadidy--item id))))
                          (hash-table-keys tadidy--nodes))))
      (should (equal '(("Échap" . "Sortir")) (tadidy--near-actions exit))))))

(ert-deftest tadidy-preview-test-near-road ()
  (tadidy-test--with-game
    (let ((id (tadidy-test--node-of "Lire RFC")))
      ;; An entry of the road: Ouvrir and Fait, no Aperçu.
      (should (equal '(("RET" . "Ouvrir") ("t" . "Fait")) (tadidy--near-actions id)))
      (setq tadidy--at id)
      (tadidy--near-update)
      (should (equal '("RET" "Ouvrir" "t" "Fait") (tadidy-preview-test--texts)))
      (setq tadidy--at nil)
      (tadidy--near-update)
      (should-not tadidy--near-hud))))

(provide 'tadidy-preview-test)
;;; tadidy-preview-test.el ends here
