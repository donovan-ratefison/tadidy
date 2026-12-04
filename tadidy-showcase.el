;;; tadidy-showcase.el --- A film that shows Tadidy on a demo agenda  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Donovan

;; SPDX-License-Identifier: GPL-3.0-or-later

;; This file is not part of GNU Emacs.

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;;; Commentary:

;; `tadidy-showcase' copies demo/demo.org and demo/rooms/ to a temporary directory,
;; puts the dates of today and tomorrow in the copy, and opens
;; `tadidy' on it.  Then it plays a film of about 4 minutes 20: the
;; animated items and the growth under the pointer, a tip of the
;; toolbar, a run and a jump on a platform without a stop, a fall off
;; its end, the popover, the editor of rary, the reaction of the
;; monster, an entry marked as done (confetti), a drag to a new time,
;; a call added as the right click menu does, a zoom in and out, two
;; marks, a resize by the handle, a deletion, the night, the run over
;; midnight to the next day, the last entry of a day marked as done
;; (fireworks), the week view and the month view.
;; The film holds keys down with `tadidy--intent-function', as the key
;; tracking of rary does: it sends no key event.  The guide of rary
;; (see `rary-guide-move') shows each gesture: the pointer goes to the
;; target of each click and clicks there, the key caps show each key,
;; and the text of each step is a subtitle at the bottom of the game.
;; The echo area keeps the messages of the game.  The film changes the
;; copy only.
;;
;; `tadidy-showcase-rooms' plays a second film of about 3 minutes 15 on
;; the same copy: the sewer, the memory palace, the project district,
;; the workshop of an entry and the cave of a secret entry.  The player
;; walks to each way in with the automatic control, and goes in and out
;; with the real commands and transitions.
;;
;; `tadidy-showcase-palace' plays a third film of about 7 minutes on
;; the palace Maison of demo/rooms/maison.org: the door of the palace
;; with its review due, a new room from the template Chambre, its decor
;; Vide with a color and the undo back to Sauge, the mode Construire (a
;; drag onto a chest of drawers, a deletion and its undo, a change of
;; size, the grip of the width, the menu of the categories, a column
;; put and deleted, a drawing and an imported image), a memory, the
;; fill from Org, the red thread, the free walk, the review, the
;; buttons Annuler and Rétablir, the room saved as a template, the exit
;; and the palace of the day.
;;
;; `tadidy-showcase-world' plays a fourth film of about 3 minutes 30 on
;; the demo world rooms/article.org: the herald on the road, the dim
;; world and the Org clock, the order of the file, the chips
;; Présentation, the growth of the world up to « Monde accompli », the
;; play of the world, the exit with « Le chrono tourne » and the quest
;; board.
;;
;; One timer plays the steps, so Emacs stays free.  Each step stays
;; for the time to read its subtitle (see
;; `tadidy-showcase-reading-speed').  The foot of the subtitle shows the
;; step, the pause and the keys of the film (see `rary-guide-progress'):
;; Espace pauses the film, → goes to the next step, ← goes back to the
;; step before (the film plays again fast up to it on a new copy), and
;; Échap or q stops it.  Any other key or a click stops the film.  The
;; keys that are down do not move the player: see `tadidy--film'.
;; "make showcase", "make showcase-hidden-room", "make
;; showcase-memory-palace" and "make showcase-world" play them in a
;; clean Emacs.

;;; Code:

(require 'tadidy)
(require 'rary-guide)

(defvar tadidy-showcase-step-functions nil
  "Functions to call at the end of each step of the film.
Each function gets the step name, a string.  The film calls them
when the player stands still, the gesture of the guide ended and the
subtitle shows the step text.  \"make shots\" uses this hook to take
screenshots.")

(defvar tadidy-showcase-pause-scale 1.0
  "Factor for the pauses and the reading times of the film.
The tests set it to 0.")

(defvar tadidy-showcase-reading-speed 15
  "Characters per second that a person reads in a subtitle of the film.
A step lasts at least 1.2 seconds plus the time to read its text,
from the moment the subtitle shows: see `tadidy-showcase--settle'.")

(defvar tadidy-showcase--file nil "Copy of the demo agenda that the film uses.")
(defvar tadidy-showcase--film nil
  "Function that returns the steps of the film that plays, or nil.
`tadidy-showcase-previous' calls it again to play the film again.")
(defvar tadidy-showcase--steps nil "Steps of the film that did not run yet.")
(defvar tadidy-showcase--count 0 "Number of steps of the film.")
(defvar tadidy-showcase--step 0 "Rank of the step that plays, from 1.")
(defvar tadidy-showcase--fast 0
  "Rank of the last step that plays fast, or 0.
See `tadidy-showcase-previous'.")
(defvar tadidy-showcase--said 0.0 "Time at which the subtitle of the step showed.")
(defvar tadidy-showcase--paused nil "Non-nil when the film is in pause.")
(defvar tadidy-showcase--skip nil
  "Non-nil when the next step starts at the end of the gesture.
See `tadidy-showcase-next'.")
(defvar tadidy-showcase--timer nil "Timer of the film, or nil when no film plays.")
(defvar tadidy-showcase--look nil
  "Look of the game at the start of the film, or nil.
The value is (APPEARANCE SHARED CATEGORY): the `rary-appearance' of the
game, `tadidy--appearance' and `tadidy--category'.")

(defun tadidy-showcase--id (title)
  "Return the node ID of the item with TITLE."
  (seq-find (lambda (id) (equal title (plist-get (tadidy--item id) :title)))
            (hash-table-keys tadidy--nodes)))

(defvar tadidy-showcase--plan nil
  "Segments of keys that the film holds down, or nil.  See `tadidy-showcase--hold'.")
(defvar tadidy-showcase--editor nil "Editor buffer that the film opens, or nil.")

;;;; The guide: the pointer, the key caps and the subtitle

(defun tadidy-showcase--margin ()
  "Put the subtitle of the film above the toast and the tile bar.
In the mode Construire, the subtitle is above the tile bar and the
name of its category: see `tadidy--tile-bottom'.  Else it is above the
toast of rary (24 to 64 pixels above the bottom).  Return non-nil when
the margin changes: the next change of the guide uses it."
  (let ((margin (if (tadidy--building-p) (+ tadidy--tile-bottom tadidy--tile-size 28) 76)))
    (unless (eql margin rary-guide-bottom-margin)
      (setq rary-guide-bottom-margin margin))))

(defun tadidy-showcase--then (fn)
  "Return a function that calls FN, then sets the margin of the subtitle.
FN can change the current buffer: the margin is the one of the game.
See `tadidy-showcase--margin'."
  (lambda ()
    (save-current-buffer (funcall fn))
    (tadidy-showcase--margin)))

(defun tadidy-showcase--key (command)
  "Return the key caps of COMMAND in the game: a list of one string, or nil.
The key is the key of `tadidy--key' in the keymaps of the game buffer,
with the name Espace for SPC.  `ignore' and a function that is not a
command have no key."
  (when-let* (((not (eq command 'ignore)))
              ((commandp command))
              (key (tadidy--key command (current-active-maps))))
    (list (if (equal key "SPC") "Espace" key))))

(defun tadidy-showcase--press (keys fn)
  "Show the key caps KEYS, then call FN, as a press of KEYS does.
KEYS is a list of strings, as `rary-guide-keys' takes them.  A key has
no target: the frame of the last click goes away.  With KEYS nil, call
FN at once."
  (if keys
      (progn (rary-guide-unframe)
             (rary-guide-keys keys (tadidy-showcase--then fn)))
    (funcall fn)))

(defun tadidy-showcase--click (target fn)
  "Move the pointer to TARGET and click there, then call FN.
TARGET is a target of `rary-guide-move'.  With TARGET nil (a part that
does not show), call FN at once."
  (if target
      (rary-guide-click target (tadidy-showcase--then fn))
    (funcall fn)))

(defun tadidy-showcase--point (target &optional fn)
  "Move the pointer to TARGET, then call FN when it is non-nil, as a hover does.
With TARGET nil, call FN at once."
  (cond (target (rary-guide-move target nil (and fn (tadidy-showcase--then fn))))
        (fn (funcall fn))))

(defun tadidy-showcase--double-click (id fn)
  "Click two times fast on the node ID, then call FN, as a double click does."
  (rary-guide-click (list 'node id)
                    (lambda ()
                      ;; The second click does not move: it comes at once.
                      (let ((rary-guide-move-time 0.05))
                        (rary-guide-click (list 'node id) (tadidy-showcase--then fn))))))

(defun tadidy-showcase--walk (id)
  "Make the player walk to the item ID with the automatic control.
No click: the frame of the last click goes away.  See `tadidy--go'."
  (rary-guide-unframe)
  (tadidy--go id))

(defun tadidy-showcase--go (title)
  "Click on the item with TITLE: the player goes to it, see `tadidy--go'."
  (let ((id (tadidy-showcase--id title)))
    (tadidy-showcase--click (list 'node id) (lambda () (tadidy--go id)))))

(defun tadidy-showcase--select (title)
  "Click on the item with TITLE to select it, as the mouse does."
  (let ((id (tadidy-showcase--id title)))
    (tadidy-showcase--click (list 'node id) (lambda () (rary-select (list id))))))

(defun tadidy-showcase--menu-at (x y)
  "Click at the world point X, Y and show its menu, as the right click does.
See `tadidy--menu'."
  (tadidy-showcase--click (list 'world x y) (lambda () (tadidy--menu nil x y))))

(defun tadidy-showcase--menu-on (id)
  "Click on the node ID and show its menu, as the right click does."
  (tadidy-showcase--click (list 'node id) (lambda () (tadidy--menu (list 'node id 'body) 0 0))))

(defun tadidy-showcase--pick (value)
  "Click on the row or the tile VALUE of the menu panel that shows, and run it.
The item of VALUE is the action item that has it: `do', `do2'...  See
`tadidy--show-menu'.  The film gives the text of a panel that the
row or the tile opens: no edit in the minibuffer."
  (let ((key (plist-get (seq-find (lambda (i)
                                    (seq-find (lambda (r) (equal value (plist-get r :value)))
                                              (or (plist-get i :rows) (plist-get i :options))))
                                  (tadidy--menu-actions (rary-panel)))
                        :key)))
    (tadidy-showcase--click (list 'panel key value)
                            (lambda ()
                              (rary-panel--set key value)
                              (cl-letf (((symbol-function 'rary-panel-edit) #'ignore))
                                (tadidy-menu-run))
                              (rary-guide-unframe)))))

(defun tadidy-showcase--set (key value)
  "Click on the item KEY of the panel and give it VALUE.
For chips or a choice, the click is on the option VALUE.  For a field,
the film writes VALUE as the keys do."
  ;; ponytail: rary has no public call to give a value or press a button of a panel.
  (tadidy-showcase--click (list 'panel key value) (lambda () (rary-panel--set key value))))

(defun tadidy-showcase--button (key)
  "Click on the button KEY of the panel.  The panel closes: the frame goes."
  (tadidy-showcase--click (list 'panel key)
                          (lambda ()
                            (rary-panel--press key)
                            (rary-guide-unframe))))

(defun tadidy-showcase--hover (id)
  "Point at node ID with the pointer, as the mouse does.  ID nil points at nothing."
  (let ((hover (lambda () (run-hook-with-args 'rary-hover-functions (and id (list 'node id 'body)) 0 0))))
    (if id
        (tadidy-showcase--point (list 'node id) hover)
      (funcall hover))))

(defun tadidy-showcase--tip (key)
  "Point at the toolbar button KEY and show its tip.  KEY nil hides the tip."
  (let ((tip (lambda ()
               ;; ponytail: rary has no public call to point at a toolbar button.
               (setq rary--toolbar-hover key)
               (rary-core-set-toolbar-hover rary--board (and key (symbol-name key)))
               (rary-redraw))))
    (if key
        (tadidy-showcase--point (list 'toolbar key) tip)
      (funcall tip))))

(defun tadidy-showcase--button-tip (key)
  "Point at the popover button KEY and show its tip.  KEY nil hides the tip."
  (let ((tip (lambda ()
               ;; ponytail: rary has no public call to point at a popover button.
               (setq rary--popover-hover key)
               (rary-core-set-popover-hover rary--board (and key (symbol-name key)))
               (rary-redraw))))
    (if key
        (tadidy-showcase--point (list 'popover key) tip)
      (funcall tip))))

(defun tadidy-showcase--toolbar (key)
  "Click on the toolbar button KEY, see `tadidy--toolbar-click'."
  (tadidy-showcase--click (list 'toolbar key) (lambda () (tadidy--toolbar-click key))))

(defun tadidy-showcase--crumb (depth)
  "Click on the title DEPTH of the breadcrumb, 0 for the date: see `tadidy--leave'."
  (pcase-let* ((`((,y0 ,y1) . ,boxes) tadidy--crumb-boxes)
               (box (seq-find (lambda (b) (eql depth (nth 2 b))) boxes)))
    (tadidy-showcase--click (and box (list 'box (nth 0 box) y0 (nth 1 box) y1))
                            (lambda () (tadidy--leave depth)))))

;;;; The film of the road

(defun tadidy-showcase--still-p ()
  "Return non-nil when the player stands still and the film holds no key."
  (not (or tadidy--running tadidy--intent-function)))

(defun tadidy-showcase--x ()
  "Return the x of the feet of the player."
  (tadidy-motion-state-x tadidy--body))

(defun tadidy-showcase--hold (&rest plan)
  "Hold keys down as PLAN tells, as a person at the keyboard.
PLAN is a list of (KEYS . UNTIL).  KEYS is a list of keys of the game,
as `tadidy--intent' returns them.  UNTIL is the time of the segment in
seconds, or a function that returns non-nil at the end of the segment.
The time counts the steps of the motion loop only, so a pause of the
loop does not change it.  After the last segment, or after 8 seconds,
all keys go up."
  (let ((time 0.0) (total 0.0) (last nil))
    (setq tadidy-showcase--plan plan
          tadidy--intent-function
          (lambda ()
            (let ((dt (if last (min tadidy-motion-max-dt (max 0.0 (- tadidy--clock last))) 0.0)))
              (setq last tadidy--clock
                    time (+ time dt)
                    total (+ total dt)))
            (while (and tadidy-showcase--plan
                        (let ((until (cdar tadidy-showcase--plan)))
                          (if (numberp until) (>= time until) (funcall until))))
              (pop tadidy-showcase--plan)
              (setq time 0.0))
            (when (> total 8)
              (setq tadidy-showcase--plan nil))
            (or (caar tadidy-showcase--plan)
                (setq tadidy--intent-function nil)))))
  (tadidy--motion-start))

(defun tadidy-showcase--run-right (until)
  "Show the key caps →, then hold → down until the function UNTIL is non-nil."
  (tadidy-showcase--press '("→") (lambda () (tadidy-showcase--hold (cons '(right) until)))))

(defun tadidy-showcase--or-done (pred)
  "Return a function that is non-nil when PRED is, or when the plan ended.
Without a screen, the motion loop runs the plan to its end at once."
  (lambda () (or (not tadidy-showcase--plan) (funcall pred))))

(defun tadidy-showcase--drag (title x &optional bottom)
  "Drag the item with TITLE to X on the surface at BOTTOM with the pointer.
X is the center x of the item at the end, BOTTOM the y of its foot
\(default 0, the ground).  The drag takes 1.2 seconds and shows the
target, then the item drops: see `tadidy-showcase--drop'."
  (let* ((id (tadidy-showcase--id title))
         (n (rary-node id))
         (x0 (rary-node-x n))
         (y0 (rary-node-y n))
         (x1 (- x (/ (rary-node-w n) 2.0)))
         (y1 (- (or bottom 0) (rary-node-h n))))
    (setq tadidy--dragging t)
    (rary-guide-drag (list 'node id) (list 'world x (+ y1 (/ (rary-node-h n) 2.0))) 1.2
                     (lambda (k) (rary-move-node id (+ x0 (* k (- x1 x0))) (+ y0 (* k (- y1 y0)))))
                     (tadidy-showcase--then (lambda () (tadidy-showcase--drop title))))))

(defun tadidy-showcase--drop (title)
  "Drop the item with TITLE that `tadidy-showcase--drag' moved.
On the road, Org reschedules the entry; in a place, see `tadidy--place-drop'."
  (setq tadidy--dragging nil)
  (when (rary-node "drag")
    (rary-delete-node "drag"))
  (funcall (if tadidy--places #'tadidy--place-drop #'tadidy--drop-entry)
           (tadidy-showcase--id title)))

(defun tadidy-showcase--free-x ()
  "Return the x of a free place on the ground near the center of the view.
No item of the day of the player is within 60 units of it."
  (let* ((size (or (tadidy--window-size) '(800 . 600)))
         (x0 (+ (car (rary-view)) (* 0.5 (car size))))
         (busy (lambda (x)
                 (seq-some (lambda (id)
                             (when-let* ((it (tadidy--item id)))
                               (and (< (- (plist-get it :x) 60) x (+ (plist-get it :x) (plist-get it :w) 60))
                                    (<= (- tadidy-level-height) (plist-get it :y)))))
                           (hash-table-keys tadidy--nodes)))))
    (or (seq-find (lambda (x) (and (numberp (tadidy--target x -20)) (not (funcall busy x))))
                  (mapcar (lambda (i) (+ x0 (* 40 i))) (number-sequence 0 20)))
        x0)))

(defun tadidy-showcase--add (title)
  "Click on the ground near the center of the view and add the call TITLE.
This is what the tile Tâche of the menu of the right click does: the
menu reads the kind and the title, the film gives them."
  (let* ((x (tadidy-showcase--free-x))
         (minutes (tadidy--target x -20)))
    (tadidy-showcase--click
     (list 'world x -20)
     (lambda ()
       (tadidy--create (if (numberp minutes) minutes (* 60 15)) (tadidy--k-date (floor x (tadidy--day-width)))
                       (tadidy--kind-spec (assoc "Appel" tadidy--kinds)) title)))))

(defun tadidy-showcase--platform ()
  "Return the first platform of the day of the player, as a surface (X0 X1 Y)."
  (let ((x0 (* tadidy--day (tadidy--day-width))))
    (seq-find (lambda (s) (and (= (nth 2 s) (- tadidy-level-height))
                               (<= x0 (nth 0 s) (+ x0 (tadidy--day-width)))))
              (plist-get tadidy--world :surfaces))))

(defun tadidy-showcase--zoomed-p ()
  "Return non-nil when the view does not move: the zoom ended."
  (not (or (assq 'view rary--anims) tadidy--gliding)))

(defun tadidy-showcase--zoom (factor)
  "Move the view to the player in 0.6 seconds.
The new zoom is FACTOR times the zoom of the game."
  (tadidy--zoom-to factor nil nil 0.6))

(defun tadidy-showcase--resize (title scale)
  "Drag the resize handle of the item with TITLE to the size SCALE.
The film does it with the pointer, as the mouse does.  The drag takes
1.2 seconds and shows the size, then the release writes the size:
`tadidy--resize-end'."
  (let ((id (tadidy-showcase--id title)))
    (let ((tadidy--quiet t))
      (rary-select (list id)))
    (setq tadidy--dragging t)
    (rary-select (list "handle"))
    (let* ((it (tadidy--item id))
           (h (rary-node "handle"))
           (x0 (rary-node-x h))
           (y0 (rary-node-y h))
           ;; The handle moves away from the feet: by (SCALE - 1) times
           ;; the half width and the height.
           (scale0 (nth 1 tadidy--resizing))
           (f (- (/ scale scale0) 1))
           (dx (* f (/ (plist-get it :w) 2.0)))
           (dy (- (* f (plist-get it :h)))))
      (rary-guide-drag '(node "handle")
                       (list 'world (+ x0 (/ (rary-node-w h) 2.0) dx) (+ y0 (/ (rary-node-h h) 2.0) dy)) 1.2
                       (lambda (k) (rary-move-node "handle" (+ x0 (* k dx)) (+ y0 (* k dy))))
                       (tadidy-showcase--then (lambda ()
                                                (setq tadidy--dragging nil)
                                                (tadidy--resize-end)))))))

(defun tadidy-showcase--after (seconds)
  "Return a function that is non-nil SECONDS after its first call.
`tadidy-showcase-pause-scale' scales SECONDS."
  (let ((start nil))
    (lambda () (>= (float-time) (+ (or start (setq start (float-time)))
                                   (* seconds tadidy-showcase-pause-scale))))))

(defun tadidy-showcase--rising-top-p ()
  "Return non-nil when the player is in the air near the top of its jump."
  (and (eq 'air (tadidy-motion-state-mode tadidy--body))
       (> (tadidy-motion-state-vy tadidy--body) -120)))

(defun tadidy-showcase--on-platform-p ()
  "Return non-nil when the player is on the first platform, at an entry."
  (and (equal (tadidy-motion-state-surface tadidy--body) (tadidy-showcase--platform))
       tadidy--at))

(defun tadidy-showcase--falling-p ()
  "Return non-nil when the player falls and is 40 units below the platform."
  (and (eq 'air (tadidy-motion-state-mode tadidy--body))
       (> (tadidy-motion-state-y tadidy--body) (+ (- tadidy-level-height) 40))))

(defun tadidy-showcase--script ()
  "Return the steps of the film as a list.
Each step is (NAME PAUSE TEXT FUNCTION [READY [WAIT]]).  The film
shows TEXT as the subtitle and calls FUNCTION in the game buffer.  A
command FUNCTION with a key in the game first shows its key: see
`tadidy-showcase--key'.  The step ends when the gesture of the guide
ended and the function READY returns non-nil, by default when the
player stands still, or after WAIT seconds (default 3 with READY,
else 8).  Then the film waits for the time to read TEXT, at least
PAUSE seconds: see `tadidy-showcase--settle'."
  `(("ouverture" 1.5 "Tadidy : votre journée Org en jeu de plateforme. Espace met le film en pause, ← et → changent d'étape, Échap l'arrête."
     ignore)
    ("anime" 2.0 "Les objets vivent : la fontaine jaillit, les plantes se balancent. Sous le pointeur, un objet grandit et s'éclaire."
     ,(lambda ()
        (tadidy-showcase--zoom 2.2)
        (tadidy-showcase--hover (tadidy-showcase--id "Boire de l'eau")))
     tadidy-showcase--zoomed-p)
    ("barre" 1.5 "En haut à droite, la barre : chaque bouton donne sa touche et la commande Org."
     ,(lambda ()
        (tadidy-showcase--hover nil)
        (tadidy-showcase--zoom 1.0)
        (tadidy-showcase--tip 'agenda))
     tadidy-showcase--zoomed-p)
    ("course" 0 "→ tenu : le personnage court tout de suite à pleine vitesse."
     ,(lambda ()
        (tadidy-showcase--tip nil)
        (let ((p (tadidy-showcase--platform)))
          (tadidy-showcase--press
           '("→")
           (lambda ()
             (tadidy-showcase--hold
              (cons '(right) (lambda () (>= (tadidy-showcase--x) (- (nth 0 p) 200))))
              (cons '(right jump) 0.45)
              (cons '(right) (lambda () (> (tadidy-showcase--x) (+ (nth 1 p) tadidy-motion-foot 4)))))))))
     ,(tadidy-showcase--or-done
       (lambda () (eq 'air (tadidy-motion-state-mode tadidy--body)))))
    ("saut" 0 "→ et Espace tenus : il saute en courant et traverse la plateforme par en dessous."
     ignore ,(tadidy-showcase--or-done #'tadidy-showcase--rising-top-p))
    ("plateforme" 0 "Il retombe sur la plateforme sans s'arrêter : la réunion avec Zoé est l'entrée courante."
     ignore ,(tadidy-showcase--or-done #'tadidy-showcase--on-platform-p))
    ("chute" 0 "Au bout de la plateforme, il tombe. Son ombre reste au sol."
     ignore ,(tadidy-showcase--or-done #'tadidy-showcase--falling-p))
    ("sol" 0.5 "Il atterrit dans un peu de poussière." ignore)
    ("monstre-survol" 1.5 "Pointeur sur une entrée : une bulle donne le titre complet, l'heure et quatre boutons."
     ,(lambda () (tadidy-showcase--hover (tadidy-showcase--id "Migration base de données"))))
    ("infobulle" 1.5 "Pointeur sur un bouton de la bulle : l'infobulle donne la touche du jeu et la touche Org."
     ,(lambda () (tadidy-showcase--button-tip 'delete)))
    ("entree-ouverte" 1.5 "e : l'entrée Org s'ouvre dans l'éditeur flottant, au-dessus de l'objet."
     ,(lambda ()
        (tadidy-showcase--hover nil)
        (tadidy-showcase--press (tadidy-showcase--key 'tadidy-open-entry)
                                (lambda () (setq tadidy-showcase--editor (tadidy-open-entry))))))
    ("editeur" 1.5 "C-c C-d : l'éditeur passe à droite. L'en-tête porte Enregistrer, Annuler et le bouton de place."
     ,(lambda () (tadidy-showcase--press '("C-c" "C-d")
                                         (lambda () (with-current-buffer tadidy-showcase--editor
                                                      (rary-text-edit-cycle-display))))))
    ("entree-fermee" 0.5 "C-c C-k, ou Cancel : l'éditeur se ferme et le jeu se redessine."
     ,(lambda () (tadidy-showcase--press '("C-c" "C-k")
                                         (lambda () (with-current-buffer tadidy-showcase--editor
                                                      (rary-text-edit-abort))))))
    ("proximite" 1.5 "Clic sur le monstre : le personnage y va. Près d'un objet, il réagit : le monstre grogne et sursaute."
     ,(lambda () (tadidy-showcase--go "Migration base de données")))
    ("clic" 0 "Clic sur une entrée : le personnage y va, par le sol et par un saut."
     ,(lambda () (tadidy-showcase--go "Lire la RFC 9110")))
    ("fait" 0 "t : l'entrée passe à DONE dans Org. Une pluie de confettis, un saut de joie."
     tadidy-done always)
    ("fait-victoire" 1.5 "L'objet fait devient une victoire animée : plus grand, doré, avec un fanion qui flotte."
     ignore)
    ("glisser" 0 "Glisser une entrée : « Ranger le bureau » descend de son nuage au sol, vers 16:00."
     ,(lambda () (tadidy-showcase--drag "Ranger le bureau" (tadidy-time-x (* 16 60)))))
    ("replanifie" 1.5 "Relâcher : Org replanifie l'entrée à 16:00 et le jeu se redessine."
     ignore)
    ("ajout" 1.5 "Clic droit sur le sol, tuile Tâche à l'heure du point. Un type, un titre : l'appel est créé dans Org."
     ,(lambda () (tadidy-showcase--add "Appeler la mairie")))
    ("zoom" 1.5 "+ : la caméra s'approche du personnage. La molette zoome au pointeur."
     ,(lambda () (tadidy-showcase--press '("+") (lambda () (tadidy-zoom-in) (tadidy-zoom-in) (tadidy-zoom-in))))
     tadidy-showcase--zoomed-p)
    ("zoom-arriere" 1.0 "- recule, 0 revient au zoom de départ. Au plus loin, - ouvre la semaine."
     ,(lambda () (tadidy-showcase--press '("-" "0") (lambda () (tadidy-zoom-out) (tadidy-zoom-reset))))
     tadidy-showcase--zoomed-p)
    ("vers-marques" 0 "Clic : le personnage va au monstre."
     ,(lambda () (tadidy-showcase--go "Migration base de données")))
    ("marques" 2.0 "* : une marque met une entrée en avant. Urgent sur l'appel à Rado, Étoile sur la réunion avec Zoé."
     ,(lambda ()
        (tadidy-showcase--press
         '("*")
         (lambda ()
           (tadidy--set-mark (tadidy-showcase--id "Appeler Rado") 'fire)
           (tadidy--set-mark (tadidy-showcase--id "Réunion avec Zoé") 'star)
           (rary-hide-popover)
           (tadidy-showcase--zoom 1.6))))
     tadidy-showcase--zoomed-p)
    ("taille" 0 "Glisser la poignée en haut à droite de l'objet : il grandit, la taille s'affiche."
     ,(lambda () (tadidy-showcase--resize "Déjeuner" 1.6)))
    ("taille-fin" 1.5 "Relâcher : Org garde la taille dans la propriété TADIDY_SCALE. < et > la changent aussi."
     ignore)
    ("supprimer" 1.5 "Suppr : après une question, l'entrée quitte vos fichiers Org. C-y dans Org la remet."
     ,(lambda ()
        (tadidy-showcase--press
         '("Suppr")
         (lambda ()
           (cl-letf (((symbol-function 'y-or-n-p)
                      (lambda (prompt) (message "%sy" prompt) t)))
             (tadidy--delete (tadidy-showcase--id "Dentiste")))))))
    ("nuit" 0.5 "→ tenu : après 19 h 30, la nuit tombe. Les fenêtres du restaurant s'allument, les étoiles sortent."
     ,(lambda ()
        (tadidy-zoom-reset)
        (let ((x (tadidy-time-x (* 60 21) tadidy--day)))
          (tadidy-showcase--run-right (lambda () (>= (tadidy-showcase--x) x))))))
    ("minuit" 1.0 "→ tenu jusqu'à minuit : la route continue avec le jour suivant. La date change en haut."
     ,(lambda ()
        (let ((x (+ (* (1+ tadidy--day) (tadidy--day-width)) 150)))
          (tadidy-showcase--run-right (lambda () (>= (tadidy-showcase--x) x))))))
    ("demain" 1.5 "TAB : la première entrée de demain." tadidy-next)
    ("jour-suivant" 0 "f : le jour suivant. Il reste une entrée à faire ce jour-là."
     tadidy-next-day tadidy-showcase--zoomed-p)
    ("sac" 0 "Clic : le personnage va au sac à préparer."
     ,(lambda () (tadidy-showcase--go "Préparer le sac")))
    ("journee" 0 "t : la dernière entrée du jour est faite."
     tadidy-done always)
    ("journee-feu" 2.5 "Journée accomplie : un feu d'artifice et une bannière. Le ciel du jour reste doré, une étoile suit la date."
     ignore ,(tadidy-showcase--after 1.0))
    ("semaine" 2.0 "w : la caméra recule et montre la semaine. Une couronne et un cadre doré marquent la journée accomplie."
     tadidy-week ,(lambda () (and (eq tadidy--week 'open) (tadidy-showcase--zoomed-p))))
    ("semaine-precedente" 2.0 "b : la semaine d'avant. Aujourd'hui est en or ; la météo donne la charge du jour."
     ,(lambda () (tadidy-showcase--press '("b") #'tadidy-week-previous-week))
     tadidy-showcase--zoomed-p)
    ("semaine-retour" 1.0 "f puis RET : la caméra revient au jeu sur le jour choisi."
     ,(lambda () (tadidy-showcase--press '("f" "RET") (lambda () (tadidy-week-next-week) (tadidy-week-open-day))))
     ,(lambda () (and (not tadidy--week) (tadidy-showcase--zoomed-p))))
    ("mois" 2.5 "m : le mois. Chaque jour montre ses objets marquants ; une couronne marque une journée accomplie."
     ;; The month buffer becomes the current buffer: the film goes on in the game buffer.
     ,(lambda () (tadidy-showcase--press '("m") (lambda () (save-current-buffer (tadidy-month-open-from-road))))))
    ("fin" 4.0 "À vous : ←→ courir, Espace sauter, TAB objet suivant, RET ouvrir, t fait, c créer, Suppr supprimer, * marquer, + - zoom, w semaine, m mois, ? aide, q quitter"
     ignore)))

;;;; The film of the rooms

(defun tadidy-showcase--passed-p ()
  "Return non-nil when the pass to another place ended and the player stands still."
  (and (not tadidy--passing) (tadidy-showcase--still-p)))

(defun tadidy-showcase--found-p ()
  "Return non-nil when no hidden secret way is left in the view of the player.
See `tadidy--secrets-near'."
  (not tadidy--secrets))

(defun tadidy-showcase--hatch ()
  "Return the node ID of the hatch of the day of the player."
  (seq-find (lambda (id) (string-prefix-p (concat (tadidy--prefix tadidy--day) "hatch") id))
            (hash-table-keys tadidy--nodes)))

(defun tadidy-showcase--or-review (pred)
  "Return a function that is non-nil when PRED is, or when the review ended.
Without a screen, the review of the palace ends at once."
  (lambda () (or (not tadidy--review) (funcall pred))))

(defun tadidy-showcase--block-x (word)
  "Return the center x of the block of the TODO keyword WORD in the district."
  (let ((b (assoc word (plist-get tadidy--place-layout :blocks))))
    (/ (+ (nth 1 b) (nth 2 b)) 2.0)))

(defun tadidy-showcase--walk-stop ()
  "Show the key caps Échap and stop the walk, as a key does."
  (tadidy-showcase--press '("Échap") (lambda () (rary-stop-animation 'tadidy-review))))

(defun tadidy-showcase--rooms-script ()
  "Return the steps of the film of the secret rooms, as `tadidy-showcase--script'.
The names that start with two digits are the screenshots of \"make
shots-hidden-room\"."
  `(("01-route" 1.5 "Salles secrètes : sous la route, vos fichiers Org deviennent des lieux. Espace met le film en pause, ← et → changent d'étape, Échap l'arrête."
     ignore)
    ("plaque" 0 "Le personnage marche jusqu'à la plaque d'égout, après l'enclos des habitudes."
     ,(lambda () (tadidy-showcase--walk (concat (tadidy--prefix tadidy--day) "manhole"))))
    ("02-souterrain" 1.5 "↓ sur la plaque : elle s'ouvre, le personnage descend. Un iris s'ouvre sur le souterrain."
     tadidy-down tadidy-showcase--passed-p 6)
    ("03-fissure" 1.5 "Il longe le couloir d'arches. Près d'une fissure cachée, un passage secret se révèle : la salle Grenier."
     ,(lambda () (tadidy-showcase--walk (tadidy-showcase--id "Palais de mémoire")))
     tadidy-showcase--found-p 10)
    ("porte-palais" 0 "Il marche jusqu'à la porte du palais de mémoire." ignore)
    ("04-palais" 1.5 "↑ devant la porte : le palais de mémoire. Une pièce par titre, un objet par sous-titre."
     tadidy-up tadidy-showcase--passed-p 6)
    ("05-bulle" 2.0 "Pointeur sur un objet : la bulle donne son titre et son souvenir, sinon la première ligne de son texte. Ses boutons : Fait, Souvenir, Supprimer."
     ,(lambda () (tadidy-showcase--hover (tadidy-showcase--id "Taille de chaussures"))))
    ("glisser-objet" 0 "Glisser l'objet : il va sur le socle libre de la pièce."
     ,(lambda ()
        (tadidy-showcase--hover nil)
        ;; The third pedestal of the first room is free.
        (let ((p (nth 2 (plist-get tadidy--place-layout :platforms))))
          (tadidy-showcase--drag "Taille de chaussures" (+ (nth 0 p) (/ (nth 2 p) 2.0)) (nth 1 p)))))
    ("06-objet-deplace" 1.5 "Relâcher : il tient sur le socle. Org écrit sa nouvelle place dans TADIDY_X et TADIDY_Y."
     ignore)
    ;; The screenshot shows the stop on the first object of the second room.
    ("07-promenade" 0 "P : la promenade libre. La caméra va de souvenir en souvenir et montre chaque bulle."
     tadidy-walk
     ,(tadidy-showcase--or-review
       (lambda () (and (> (plist-get tadidy--review :pause) 0)
                       (> (plist-get tadidy--review :x) (nth 1 (car (plist-get tadidy--place-layout :rooms)))))))
     10)
    ("fin-promenade" 0.5 "Une touche arrête la promenade."
     tadidy-showcase--walk-stop tadidy-showcase--zoomed-p)
    ("retour-souterrain" 0.5 "Échap : retour au souterrain, devant la porte du palais."
     tadidy-escape tadidy-showcase--passed-p 6)
    ("porte-quartier" 0 "Il marche jusqu'à la porte du Projet Atlas."
     ,(lambda () (tadidy-showcase--walk (tadidy-showcase--id "Projet Atlas"))))
    ("08-quartier" 1.5 "↑ : le quartier de projet. Une maison par entrée, un pâté par mot TODO."
     tadidy-up tadidy-showcase--passed-p 6)
    ("vers-maison" 0 "Il marche jusqu'à la maison « Base des clients », en cours."
     ,(lambda () (tadidy-showcase--walk (tadidy-showcase--id "Base des clients"))))
    ("glisser-maison" 0 "Glisser la maison vers le pâté DONE."
     ,(lambda () (tadidy-showcase--drag "Base des clients" (tadidy-showcase--block-x "DONE"))))
    ("09-maison-faite" 1.5 "Relâcher : org-todo passe l'entrée à DONE. Une fête, un saut de joie."
     ignore)
    ("10-nuit" 2.0 "T : le quartier passe du jour à la nuit, ou l'inverse. La nuit, les fenêtres et les réverbères s'allument."
     rary-toggle-appearance ,(tadidy-showcase--after 1.0))
    ("11-jour" 1.0 "T de nouveau : retour à l'apparence de départ."
     rary-toggle-appearance ,(tadidy-showcase--after 1.0))
    ("route" 0.5 "Clic sur la date du fil d'Ariane : retour direct à la route, à la place de départ."
     ,(lambda () (tadidy-showcase--crumb 0))
     tadidy-showcase--passed-p 6)
    ("vers-atelier" 0 "Il marche jusqu'à « Repeindre le salon » : une entrée avec des sous-tâches et des cases à cocher."
     ,(lambda () (tadidy-showcase--walk (tadidy-showcase--id "Repeindre le salon"))))
    ("12-atelier" 1.5 "↓ : l'atelier de l'entrée. Une tour avec un étage par sous-tâche ; l'établi porte les cases à cocher."
     tadidy-down tadidy-showcase--passed-p 6)
    ("monter" 0 "Il saute d'étage en étage jusqu'à « Poncer les murs »."
     ,(lambda () (tadidy-showcase--walk (tadidy-showcase--id "Poncer les murs"))))
    ("13-etage-fait" 2.0 "t : la sous-tâche passe à DONE dans Org. L'étage s'allume."
     tadidy-done)
    ("sortie-atelier" 0.5 "Échap : retour à la route."
     tadidy-escape tadidy-showcase--passed-p 6)
    ("vers-coffre" 0 "Il va au « Coffre aux souvenirs », sur son nuage : une entrée secrète."
     ,(lambda () (tadidy-showcase--walk (tadidy-showcase--id "Coffre aux souvenirs"))))
    ("14-passage" 1.5 "→ : tout près, un passage secret se révèle. Une trappe, un éclat et des étincelles."
     ,(lambda () (tadidy-showcase--run-right #'tadidy-showcase--found-p))
     ,(tadidy-showcase--or-done #'tadidy-showcase--found-p))
    ("trappe" 0 "Il marche jusqu'à la trappe."
     ,(lambda () (tadidy-showcase--walk (tadidy-showcase--hatch))))
    ("15-grotte" 2.0 "↓ sur la trappe : la grotte. L'atelier du coffre, dans la roche violette et les cristaux."
     tadidy-down tadidy-showcase--passed-p 6)
    ("16-remontee" 1.5 "Échap : le personnage remonte sur la route, à sa place."
     tadidy-escape tadidy-showcase--passed-p 6)
    ("fin" 4.0 "À vous : ↓ sur la plaque ou près d'une entrée à sous-tâches, ↑ devant une porte, Échap pour remonter, r et P dans le palais, T jour et nuit."
     ignore)))

;;;; The film of the memory palace

(defconst tadidy-showcase--image
  (expand-file-name "../docs/logo.svg" (file-name-directory tadidy--demo))
  "Image of the repository that the film of the palace imports.")

(defun tadidy-showcase--ids (title)
  "Return the node IDs of the items with TITLE, from the left to the right."
  (sort (seq-filter (lambda (id) (equal title (plist-get (tadidy--item id) :title)))
                    (hash-table-keys tadidy--nodes))
        :key (lambda (id) (plist-get (tadidy--item id) :x))))

(defun tadidy-showcase--exit ()
  "Return the node ID of the exit of the place."
  (seq-find (lambda (id) (plist-get (tadidy--item id) :exit)) (hash-table-keys tadidy--nodes)))

(defun tadidy-showcase--room (title)
  "Return the room of the palace with TITLE: (X0 X1 MARKER TITLE ...)."
  (seq-find (lambda (room) (equal title (nth 3 room))) (plist-get tadidy--place-layout :rooms)))

(defun tadidy-showcase--room-x (title dx)
  "Return the world x at DX units from the left of the room TITLE of the palace."
  (+ (car (tadidy-showcase--room title)) dx))

(defun tadidy-showcase--tile (kind)
  "Return the guide target of the tile KIND of the tile bar, or nil.
KIND is the second element of a tile of `tadidy--build-tiles'.  The box
comes from `tadidy--tile-boxes'."
  (when-let* ((b (seq-find (lambda (b) (equal kind (nth 1 (nth 4 b)))) tadidy--tile-boxes)))
    (list 'box (nth 0 b) (nth 2 b) (nth 1 b) (nth 3 b))))

(defun tadidy-showcase--click-tile (kind &optional fn)
  "Click on the tile KIND of the tile bar, then call FN.
FN nil is a click on the tile: see `tadidy--tile-press'."
  (let ((tile (seq-find (lambda (tile) (equal kind (nth 1 tile))) (tadidy--build-tiles))))
    (tadidy-showcase--click (tadidy-showcase--tile kind)
                            (or fn (lambda () (tadidy--tile-press tile))))))

(defun tadidy-showcase--stamp-at (x y)
  "Click at the world point X, Y in a room: an object of the armed tile goes there.
See `tadidy--stamp-at'."
  (tadidy-showcase--click (list 'world x y) (lambda () (tadidy--stamp-at x y))))

(defun tadidy-showcase--stamp (label room dx y)
  "Arm the tile LABEL of the tile bar, then put its object in ROOM.
ROOM is the title of a room.  DX is the center x from the left of the
room, Y the center y.  This is a click on the tile, then a click in
the room: see `tadidy--tile-press' and `tadidy--stamp-at'."
  (let ((kind (nth 1 (assoc label (tadidy--build-tiles))))
        (x (tadidy-showcase--room-x room dx)))
    (tadidy-showcase--click-tile kind
                                 (lambda ()
                                   (tadidy--tile-press (assoc label (tadidy--build-tiles)))
                                   (tadidy-showcase--stamp-at x y)))))

(defun tadidy-showcase--drag-onto (title base)
  "Drag the item TITLE onto the right part of the top of the item BASE.
BASE is the last item with this title, from the left."
  (let ((b (rary-node (car (last (tadidy-showcase--ids base))))))
    (tadidy-showcase--drag title (+ (rary-node-x b) (* 0.85 (rary-node-w b))) (rary-node-y b))))

(defconst tadidy-showcase--grip-dx 300
  "Units by which the film drags the grip of a room to the right.")

(defun tadidy-showcase--grip-id (title)
  "Return the node ID of the grip of the room TITLE of the palace.
The grip is on the right wall of the room."
  (let ((suffix (format "-grip%d" (seq-position (plist-get tadidy--place-layout :rooms)
                                                (tadidy-showcase--room title)))))
    (seq-find (lambda (id) (string-suffix-p suffix id)) (mapcar #'rary-node-id (rary-nodes)))))

(defun tadidy-showcase--grip (title)
  "Drag the grip of the room TITLE to the right, as the mouse does.
The grip moves `tadidy-showcase--grip-dx' units.  The drag takes 1.2
seconds and shows the width of the room.  The release writes the new
width: see `tadidy--room-width'."
  (pcase-let* ((id (tadidy-showcase--grip-id title))
               (n (rary-node id))
               (x0 (rary-node-x n))
               (y (rary-node-y n))
               (room (tadidy-showcase--room title))
               (`(,rx0 ,rx1) room)
               (dx tadidy-showcase--grip-dx))
    (rary-guide-drag (list 'node id)
                     (list 'world (+ x0 (/ (rary-node-w n) 2.0) dx) (+ y (/ (rary-node-h n) 2.0)))
                     1.2
                     (lambda (k)
                       (rary-move-node id (+ x0 (* k dx)) y)
                       (tadidy--drag-text (+ x0 (* k dx) 14) (+ tadidy--ceiling 80)
                                          (tadidy--width-text (round (+ (- rx1 rx0) (* k dx))))))
                     (tadidy-showcase--then
                      (lambda ()
                        (when (rary-node "drag")
                          (rary-delete-node "drag"))
                        (tadidy--room-width room (+ (- rx1 rx0) dx)))))))

(defun tadidy-showcase--look-at (id)
  "Move the camera in 1.2 seconds to center item ID, as a pan does."
  (when-let* ((size (tadidy--window-size))
              (it (tadidy--item id)))
    (pcase-let ((`(,_ ,y ,zoom) (tadidy--cam-view)))
      (tadidy--glide (- (+ (plist-get it :x) (/ (plist-get it :w) 2.0)) (/ (car size) 2.0))
                     y zoom 1.2))))

(defun tadidy-showcase--paused-p ()
  "Return a function that is non-nil when the walk stops on a landmark.
Without a screen, the walk ends at once: the function is non-nil."
  (tadidy-showcase--or-review (lambda () (> (plist-get tadidy--review :pause) 0))))

(defun tadidy-showcase--revise-rest ()
  "Show the memory and answer « Je savais » up to the last step of the review.
Then show the memory of the last step.  Each gesture goes through the
guide: Espace, then a click on « Je savais »."
  (tadidy-showcase--press
   '("Espace")
   (lambda ()
     (tadidy-revise-show)
     (when (nth (1+ (plist-get tadidy--revise :i)) (plist-get tadidy--revise :steps))
       (tadidy-showcase--click '(panel knew)
                               (lambda ()
                                 (rary-panel--press 'knew)
                                 (tadidy-showcase--revise-rest)))))))

(defun tadidy-showcase--palace-script ()
  "Return the steps of the film of the memory palace, as `tadidy-showcase--script'.
The names that start with two digits are the screenshots of \"make
shots-memory-palace\".  Some steps only move the pointer to a target:
their screenshot shows the pointer before the click."
  `(("01-route" 1.0 "Le palais de mémoire : des pièces prêtes à l'emploi, des objets, un souvenir sur chaque objet. Espace met le film en pause, ← et → changent d'étape, Échap l'arrête."
     ignore)
    ("vers-porte" 0 "Le personnage marche jusqu'à la porte du palais Maison, à 14:00."
     ,(lambda () (tadidy-showcase--walk (tadidy-showcase--id "Réviser la maison"))))
    ("02-porte" 1.5 "La pastille dit que la révision est due. Pointeur sur la porte : « Révision du palais » et le nombre de souvenirs."
     ,(lambda () (tadidy-showcase--hover (tadidy-showcase--id "Réviser la maison"))))
    ("03-palais" 1.5 "↑ devant la porte : le palais. L'Entrée vient du modèle « Entrée » ; dans la Cuisine, deux objets ont déjà un souvenir."
     ,(lambda ()
        (tadidy-showcase--hover nil)
        (tadidy-showcase--press (tadidy-showcase--key 'tadidy-up) #'tadidy-up))
     tadidy-showcase--passed-p 6)
    ("menu" 0.3 "Clic droit dans la pièce : le menu du palais."
     ,(lambda () (tadidy-showcase--menu-at (tadidy-showcase--room-x "Entrée" 700) -200)))
    ("04-nouvelle-piece" 1.0 "Tuile Pièce : des pièces prêtes à l'emploi. Chambre, salon, cuisine, jardin… ou une pièce vide."
     ,(lambda () (tadidy-showcase--pick 'room)))
    ("05-tuile-chambre" 0.3 "On choisit la Chambre."
     ,(lambda () (tadidy-showcase--point '(panel template "chambre"))))
    ("06-chambre" 1.0 "Clic : la tuile Chambre est choisie et le titre se remplit."
     ,(lambda () (tadidy-showcase--set 'template "chambre")))
    ("07-creer" 0.3 "Puis Créer."
     ,(lambda () (tadidy-showcase--point '(panel create))))
    ("08-chambre-creee" 1.5 "La Chambre arrive avec ses meubles et le décor Sauge du modèle. Tout est un objet : on le déplace, on le supprime, on le modifie."
     ,(lambda () (tadidy-showcase--button 'create)))
    ("vers-lit" 0 "Le personnage va au milieu de la chambre."
     ,(lambda () (tadidy-showcase--walk (tadidy-showcase--id "Lit"))))
    ("menu-decor" 0.3 "Clic droit dans la chambre : le menu du palais."
     ,(lambda () (tadidy-showcase--menu-at (tadidy-showcase--room-x "Chambre" 900) -500)))
    ("09-decor" 1.5 "Tuile Décor : Lin, Sauge, Brume et Faïence, les décors de maison par défaut. Puis Vide, un fond uni, et les décors de palais en option."
     ,(lambda () (tadidy-showcase--pick 'decor)))
    ("vide" 0.3 "Tuile Vide : la ligne Couleur apparaît."
     ,(lambda () (tadidy-showcase--set 'decor 'vide)))
    ("10-couleur" 1.0 "Pastille Sable : la couleur du fond de la pièce."
     ,(lambda () (tadidy-showcase--set 'color "#EADFCC")))
    ("11-vide" 1.5 "Appliquer : la Chambre a un fond uni et un sol simple. Org écrit TADIDY_DECOR et TADIDY_COLOR."
     ,(lambda () (tadidy-showcase--button 'apply)))
    ("12-sauge" 1.0 "C-/ : la Chambre revient au décor Sauge."
     tadidy-undo)
    ("13-construire" 1.0 "E : le mode Construire. La barre de tuiles montre les dessins de la Chambre."
     tadidy-build)
    ("14-lampe" 1.5 "Glisser la lampe de chevet sur la commode : elle tient dessus. Org écrit sa place."
     ,(lambda () (tadidy-showcase--drag-onto "Lampe de chevet" "Commode")))
    ("tapis" 0.3 "Clic sur le tapis : il est choisi."
     ,(lambda () (tadidy-showcase--select "Tapis")))
    ("15-supprime" 1.0 "Suppr : le tapis quitte le fichier Org."
     tadidy-delete)
    ("16-remis" 1.0 "C-/ : le tapis revient. Chaque geste s'annule."
     tadidy-undo)
    ("fenetre" 0.3 "Clic droit sur la fenêtre : son menu."
     ,(lambda () (tadidy-showcase--menu-on (car (last (tadidy-showcase--ids "Fenêtre"))))))
    ("17-modifier" 1.0 "Tuile Modifier : son titre, sa note, son dessin et sa taille."
     ,(lambda () (tadidy-showcase--pick 'edit)))
    ("grand" 0.3 "Taille : Grand."
     ,(lambda () (tadidy-showcase--set 'size 1.4)))
    ("18-modifie" 1.0 "Enregistrer : la fenêtre grandit."
     ,(lambda () (tadidy-showcase--button 'save)))
    ("19-poignee" 0.3 "La poignée entre deux pièces règle la largeur de la pièce de gauche : ici, la Cuisine."
     ,(lambda () (tadidy-showcase--point (list 'node (tadidy-showcase--grip-id "Cuisine")))))
    ("20-agrandie" 1.0 "Glisser la poignée : la Cuisine s'agrandit. Org garde sa largeur dans TADIDY_WIDTH."
     ,(lambda () (tadidy-showcase--grip "Cuisine")))
    ("21-categorie" 0.3 "La première tuile est la catégorie de la barre : ici, la Chambre."
     ,(lambda () (tadidy-showcase--point (tadidy-showcase--tile 'category))))
    ("22-categories" 1.0 "Clic : le menu des catégories. Une par pièce, plus Palais et Mes images."
     ,(lambda () (tadidy-showcase--click-tile 'category)))
    ("23-palais" 1.0 "« Palais » : la barre montre les objets du palais, jusqu'à la Colonne."
     ,(lambda () (tadidy-showcase--pick "Palais")))
    ("24-tableau" 1.0 "Tuile Tableau, puis clic sur le mur : le tableau est accroché."
     ,(lambda () (tadidy-showcase--stamp "Tableau" "Chambre" 940 -320)))
    ("25-colonne" 1.0 "Tuile Colonne, puis clic au sol : la colonne est un objet comme les autres."
     ,(lambda () (tadidy-showcase--stamp "Colonne" "Chambre" 1040 -153)))
    ("colonne-choisie" 0.3 "Clic sur la colonne : elle est choisie."
     ,(lambda () (tadidy-showcase--select "Colonne")))
    ("26-colonne-supprimee" 1.0 "Suppr : la colonne quitte le fichier Org."
     tadidy-delete)
    ("27-import" 1.0 "« Importer une image… » : une image de votre disque. Sa tuile s'arme."
     ,(lambda () (tadidy-showcase--click-tile 'import (lambda () (tadidy--tile-import tadidy-showcase--image)))))
    ("28-image" 2.0 "Clic dans la pièce : l'image devient un objet. Tout est un objet : un dessin ou votre image."
     ,(lambda () (tadidy-showcase--stamp-at (tadidy-showcase--room-x "Chambre" 380) -330)))
    ("29-fin-construire" 1.0 "E : fin du mode Construire."
     tadidy-build)
    ("souvenir" 0.3 "Le chemin, ce sont les souvenirs. Double clic sur le lit : le panneau « Souvenir »."
     ,(lambda () (let ((id (tadidy-showcase--id "Lit")))
                   (tadidy-showcase--double-click id (lambda () (tadidy--memory-panel id))))))
    ("titre" 0.2 "On écrit ce qu'on retient…"
     ,(lambda () (tadidy-showcase--set 'title "Rendre le livre à Hery")))
    ("note" 0.2 "… une note…"
     ,(lambda () (tadidy-showcase--set 'note "Avant samedi : il part en voyage.")))
    ("30-souvenir" 1.0 "… et une image frappante."
     ,(lambda () (tadidy-showcase--set 'image (list 'image (car (tadidy--library-images))))))
    ("31-carte" 2.0 "Enregistrer : le lit reçoit un numéro et le fil rouge le relie. Les meubles sans souvenir n'ont pas de numéro."
     ,(lambda () (tadidy-showcase--button 'save)))
    ("menu-remplir" 0.3 "Clic droit dans la pièce : le menu du palais."
     ,(lambda () (tadidy-showcase--menu-at (tadidy-showcase--room-x "Chambre" 900) -500)))
    ("remplir" 0.3 "Tuile Remplir : les sous-titres d'une entrée vont aux objets, dans l'ordre."
     ,(lambda () (tadidy-showcase--pick 'fill)))
    ("32-recherche" 1.0 "On cherche « Repeindre » : l'entrée « Repeindre le salon » a trois sous-titres."
     ,(lambda () (tadidy-showcase--set 'query "Repeindre")))
    ("rempli" 0.3 "Remplir."
     ,(lambda () (tadidy-showcase--button 'fill)))
    ("33-rempli" 2.0 "Les trois premiers objets du palais, dans l'Entrée, reçoivent les trois sous-titres : leurs numéros apparaissent."
     ,(lambda () (tadidy-showcase--look-at (tadidy-showcase--id "Parapluies")))
     tadidy-showcase--zoomed-p)
    ("34-fil-cache" 1.0 "F : le fil rouge et les numéros se cachent."
     tadidy-thread)
    ("fil-montre" 0.5 "F de nouveau : ils reviennent."
     tadidy-thread)
    ("35-promenade" 0 "P : la promenade libre. La caméra va de souvenir en souvenir."
     tadidy-walk ,(tadidy-showcase--paused-p) 8)
    ("fin-promenade" 0.3 "Une touche arrête la promenade."
     tadidy-showcase--walk-stop tadidy-showcase--zoomed-p)
    ("36-revision" 1.5 "r : la révision. Chaque souvenir se cache sous une carte retournée : que retenez-vous ici ?"
     tadidy-ritual tadidy-showcase--zoomed-p)
    ("37-montre" 1.0 "Espace : le souvenir se montre, avec deux boutons."
     ,(lambda () (tadidy-showcase--press '("Espace") #'tadidy-revise-show)))
    ("je-savais" 0.3 "« Je savais » : la caméra passe au souvenir suivant."
     ,(lambda () (tadidy-showcase--button 'knew))
     tadidy-showcase--zoomed-p)
    ("montre-2" 0.3 "Espace : le souvenir se montre."
     ,(lambda () (tadidy-showcase--press '("Espace") #'tadidy-revise-show)))
    ("38-a-revoir" 1.0 "« À revoir » : ce souvenir reviendra plus tôt."
     ,(lambda () (tadidy-showcase--button 'again))
     tadidy-showcase--zoomed-p)
    ("suite" 0.5 "Espace puis « Je savais », de souvenir en souvenir, jusqu'au dernier."
     tadidy-showcase--revise-rest tadidy-showcase--zoomed-p)
    ("39-terminee" 1.5 "« Je savais » : le panneau « Révision terminée ». La date de la prochaine révision est écrite dans Org."
     ,(lambda () (tadidy-showcase--button 'knew)))
    ("fermer" 0.3 "Fermer : un toast redonne la date."
     ,(lambda () (tadidy-showcase--button 'close)))
    ("40-annuler" 1.0 "En haut à droite, le bouton Annuler nomme l'action qu'il défait."
     ,(lambda () (tadidy-showcase--tip 'undo)))
    ("41-annule" 1.0 "Clic sur Annuler : la date d'avant revient. Le bouton Rétablir nomme l'action défaite."
     ,(lambda () (tadidy-showcase--click '(toolbar undo)
                                         (lambda ()
                                           (tadidy--toolbar-click 'undo)
                                           (tadidy-showcase--tip 'redo)))))
    ("42-retabli" 1.0 "Clic sur Rétablir : la prochaine révision revient."
     ,(lambda () (tadidy-showcase--toolbar 'redo)))
    ("menu-modele" 0.3 "Clic droit dans la chambre : le menu du palais."
     ,(lambda ()
        (tadidy-showcase--tip nil)
        (tadidy-showcase--menu-at (tadidy-showcase--room-x "Chambre" 900) -500)))
    ("43-modele" 2.0 "Tuile Modèle : la chambre devient un modèle de pièce, dans la tuile Pièce."
     ,(lambda () (tadidy-showcase--pick 'template)))
    ("vers-sortie" 0 "Le personnage marche jusqu'à la porte de sortie du palais."
     ,(lambda () (tadidy-showcase--walk (tadidy-showcase--exit))))
    ("44-route" 1.0 "↑ devant la porte : retour sur la route. L'entrée du palais a quitté aujourd'hui."
     tadidy-up tadidy-showcase--passed-p 6)
    ("menu-jour" 0.3 "Clic droit sur le jour : son menu."
     ,(lambda () (tadidy-showcase--menu-at (+ (tadidy-showcase--x) 120) -20)))
    ("45-ranger" 1.0 "Tuile Ranger : le panneau « Palais du jour »."
     ,(lambda () (tadidy-showcase--pick 'tidy)))
    ("46-palais-du-jour" 1.0 "On choisit le palais Maison."
     ,(lambda ()
        (tadidy-showcase--set 'palace (seq-find (lambda (f) (equal "maison.org" (file-name-nondirectory f)))
                                                (tadidy--room-files)))))
    ("range" 0 "Choisir : les tâches du jour vont sur les objets, dans l'ordre des heures."
     ,(lambda () (tadidy-showcase--button 'choose))
     tadidy-showcase--passed-p 6)
    ("47-promenade" 0 "Puis la promenade libre : chaque objet porte une tâche du jour."
     ignore ,(tadidy-showcase--paused-p) 15)
    ("fin-promenade-jour" 0.3 "Une touche arrête la promenade."
     tadidy-showcase--walk-stop tadidy-showcase--zoomed-p)
    ("48-retour" 1.0 "Clic sur la date du fil d'Ariane : retour sur la route, dans l'apparence de départ."
     ,(lambda () (tadidy-showcase--crumb 0))
     tadidy-showcase--passed-p 6)
    ("fin" 4.0 "À vous : ↑ devant la porte, clic droit pour une nouvelle pièce ou son décor, E construire, Suppr retirer, C-/ annuler, F fil rouge, RET souvenir, P promenade, r réviser."
     ignore)))

;;;; The film of the worlds

(defconst tadidy-showcase--herald "Écrire l'article"
  "Title of the entry of today that opens the demo world in the film of the worlds.")

(defun tadidy-showcase--herald-entry ()
  "Add the entry `tadidy-showcase--herald' at 16:00 today to the current buffer.
The buffer is the copy of the demo agenda.  The entry has no TODO
keyword, so the progress of the day does not change.  Its property
TADIDY_ROOM opens the demo world rooms/article.org.  Save the buffer."
  (goto-char (point-max))
  (insert "\n* " tadidy-showcase--herald
          "\n:PROPERTIES:\n:TADIDY_ROOM: rooms/article.org\n:END:\n"
          (format-time-string "<%F 16:00>\n"))
  (save-buffer))

(defun tadidy-showcase--shown-p ()
  "Return non-nil when the card of the play shows all its text.
Without a screen, the card shows at once."
  (and (plist-get tadidy--play :shown) (>= (or (plist-get tadidy--play :u) 1.0) 1.0)))

(defun tadidy-showcase--play-next (n)
  "Show the key caps → and play the next page or object, N times."
  (tadidy-showcase--press '("→") (lambda ()
                                   (tadidy-play-next)
                                   (when (> n 1)
                                     (tadidy-showcase--play-next (1- n))))))

(defun tadidy-showcase--world-script ()
  "Return the steps of the film of the worlds, as `tadidy-showcase--script'.
The names that start with two digits are the screenshots of \"make
shots-world\"."
  `(("01-route" 1.5 "Les mondes : un fichier Org devient une salle, chaque titre un objet, l'ordre du fichier le chemin. Espace met le film en pause, ← et → changent d'étape, Échap l'arrête."
     ignore)
    ("creer" 2.5 "n ou le bouton + : le panneau « Créer ». Une tuile, un nom, des sections ou un modèle, RET. Projet, Article et Présentation donnent un monde comme celui du film."
     ,(lambda () (tadidy-showcase--press '("n") (lambda () (tadidy--create-panel 'project)))))
    ("fin-creer" 0.3 "Échap : le film continue avec un monde déjà rempli."
     ,(lambda () (tadidy-showcase--press '("Échap") #'rary-hide-panel)))
    ("clic-droit" 2.0 "Clic droit sur le jour : les mêmes choix en tuiles, avec Quêtes, Aujourd'hui, Date… et Souterrain."
     ,(lambda () (tadidy-showcase--menu-at (+ (tadidy-showcase--x) 120) -20)))
    ("fin-clic-droit" 0.3 "Échap."
     ,(lambda () (tadidy-showcase--press '("Échap") #'rary-hide-panel)))
    ("02-heraut" 2.0 "« Écrire l'article » a un héraut : sa propriété TADIDY_ROOM ouvre un monde. La bulle donne le titre du monde et sa progression, 5/7 complets."
     ,(lambda () (tadidy-showcase--walk (tadidy-showcase--id tadidy-showcase--herald))))
    ("03-monde-sombre" 2.0 "↑ : le monde « Pourquoi Org est un moteur de jeu ». Il reste sombre : la barre donne l'heure, la séance, le total et la touche Org pour pointer."
     tadidy-up tadidy-showcase--passed-p 6)
    ("04-premier" 1.0 "TAB : le personnage va au premier objet, « Accroche ». Le chemin suit l'ordre du fichier."
     tadidy-next)
    ("05-lumiere" 2.0 "Tadidy ne lance jamais le chrono : on tape la touche Org. C-c C-x C-i : « Chrono lancé », la lumière vient et l'arc du soleil part."
     ,(lambda () (tadidy-showcase--press (split-string (tadidy--chrono-key 'org-clock-in)) #'tadidy-clock-in))
     ,(tadidy-showcase--after 1.0))
    ("06-fil" 1.5 "TAB encore : l'objet suivant. Le fil rouge et ses numéros suivent l'ordre des titres."
     tadidy-next)
    ("07-construire" 1.5 "E : le mode Construire, comme dans le palais. La barre de tuiles donne le catalogue ; on glisse, on pose, on supprime."
     tadidy-build)
    ("fin-construire" 0.3 "E : fin du mode Construire."
     tadidy-build)
    ("vers-preuve" 0 "Il va à « La preuve » : une tâche TODO, donc une esquisse pâle."
     ,(lambda () (tadidy-showcase--walk (tadidy-showcase--id "La preuve"))))
    ("08-grandit" 2.0 "t : la tâche passe à DONE. L'objet prend ses couleurs. 6/7 : « Le monde grandit », de nouveaux meubles arrivent."
     tadidy-done ,(tadidy-showcase--after 1.0))
    ("vers-appel" 0 "Il va à « Appel à l'action », la dernière tâche."
     ,(lambda () (tadidy-showcase--walk (tadidy-showcase--id "Appel à l'action"))))
    ("09-section" 1.5 "RET : la section s'ouvre dans l'éditeur, à droite. L'en-tête porte Enregistrer et Annuler. On écrit dans Org, le monde suit."
     ,(lambda ()
        (let ((id tadidy--at))
          (tadidy-showcase--press '("RET") (lambda ()
                                             (setq tadidy-showcase--editor (tadidy--world-open id))
                                             ;; The game window is narrower: the camera goes to the object.
                                             (with-current-buffer tadidy--buffer
                                               (tadidy-showcase--look-at id))))))
     tadidy-showcase--zoomed-p)
    ("10-monde-accompli" 2.5 "C-c C-t dans Org : DONE. 7/7 : un feu d'artifice, la bannière « Monde accompli » et la guirlande."
     ,(lambda ()
        (tadidy-showcase--press '("C-c" "C-t") (lambda () (with-current-buffer tadidy-showcase--editor
                                                            (org-todo 'done)))))
     ,(lambda () (eql 4 (plist-get tadidy--place-layout :stage))))
    ("vers-accroche" 0 "Enregistrer, ou C-c C-c : la section est enregistrée, l'éditeur se ferme et le jeu reprend la main. Clic sur « Accroche » : le personnage revient au premier objet."
     ,(lambda ()
        (tadidy-showcase--press '("C-c" "C-c")
                                (lambda ()
                                  (with-current-buffer tadidy-showcase--editor
                                    (rary-text-edit-finish))
                                  (tadidy-showcase--go "Accroche")))))
    ("11-jouer" 1.5 "P : le jeu. Chaque objet présente sa section, comme dans un exposé. La boîte aux lettres s'ouvre."
     tadidy-walk tadidy-showcase--shown-p 10)
    ("12-tableau" 1.5 "→ : l'objet suivant. « Le problème » présente sa section sur un tableau."
     ,(lambda () (tadidy-showcase--play-next 1)) tadidy-showcase--shown-p 10)
    ("13-parchemin" 1.5 "→ : « Trop de listes » se déroule en parchemin, avec ses cases à cocher."
     ,(lambda () (tadidy-showcase--play-next 1)) tadidy-showcase--shown-p 10)
    ("14-bulle" 1.5 "→ : le buste de « L'idée » parle dans une bulle."
     ,(lambda () (tadidy-showcase--play-next 1)) tadidy-showcase--shown-p 10)
    ("retour" 0.5 "← : retour à l'objet d'avant."
     ,(lambda () (tadidy-showcase--press '("←") #'tadidy-play-previous)) tadidy-showcase--shown-p 10)
    ("15-plein-ecran" 2.0 "→ → : « Les propriétés sont la carte » en plein écran, avec son image. Pour un exposé au projecteur."
     ,(lambda () (tadidy-showcase--play-next 2)) tadidy-showcase--shown-p 10)
    ("16-fin" 1.0 "→ jusqu'au bout : la carte « Fin » donne le titre du monde."
     ,(lambda () (tadidy-showcase--play-next 3)) ,(lambda () (rary-panel)) 10)
    ("17-publier" 1.5 "« Publier… » exporterait le monde avec Org : HTML, Markdown, votre blog."
     ,(lambda () (tadidy-showcase--point '(panel publish))))
    ("fermer" 0.3 "Fermer."
     ,(lambda () (tadidy-showcase--button 'close)))
    ("18-chrono" 1.5 "Échap : le chrono tourne encore. Le panneau donne la séance et la touche Org pour pointer la sortie."
     tadidy-escape ,(lambda () (rary-panel)))
    ("19-sortie" 1.5 "« Pointer la sortie » : Org arrête le chrono, le toast donne le temps passé. Retour sur la route, devant le héraut."
     ,(lambda () (tadidy-showcase--button 'out))
     tadidy-showcase--passed-p 6)
    ("20-quetes" 2.0 "Q : le tableau des quêtes. Chaque monde, sa progression, son temps et sa prochaine étape. Ici : 7/7, Accompli."
     tadidy-quests)
    ("fin" 4.0 "À vous : TADIDY_ROOM ouvre un monde. ↑ entrer, C-c C-x C-i pointer, TAB suivant, RET section, t fait, P jouer, Q quêtes."
     ,(lambda () (tadidy-showcase--press '("Échap") #'rary-hide-panel)))))

(put 'tadidy-showcase--world-script 'tadidy-showcase-setup #'tadidy-showcase--herald-entry)

;;;; The engine of the films

(defun tadidy-showcase--guard (fn &rest args)
  "Call FN with ARGS in the game buffer.  On an error, stop the film."
  (setq tadidy-showcase--timer nil)
  (condition-case err
      (with-current-buffer tadidy--buffer
        (apply fn args))
    (error (tadidy-showcase-stop)
           (message "Le film s'arrête : %s" (error-message-string err)))))

(defun tadidy-showcase--later (seconds fn &rest args)
  "Call FN with ARGS in the game buffer after SECONDS."
  (setq tadidy-showcase--timer
        (apply #'run-with-timer seconds nil #'tadidy-showcase--guard fn args)))

(defun tadidy-showcase--fast-p ()
  "Return non-nil when the step that plays is in the fast replay.
See `tadidy-showcase-previous'."
  (<= tadidy-showcase--step tadidy-showcase--fast))

(defun tadidy-showcase--progress ()
  "Show the rank of the step, the pause and the keys of the film.
They are in the foot of the subtitle: see `rary-guide-progress'."
  (rary-guide-progress (max 1 tadidy-showcase--step) tadidy-showcase--count tadidy-showcase--paused
                       (format "Espace %s · ← → étapes · Échap quitter"
                               (if tadidy-showcase--paused "reprendre" "pause"))))

(defun tadidy-showcase--run ()
  "Run the next step of the film, or stop the film after the last step.
The text of the step is the subtitle of the guide.  A step with a
command and its key shows the key caps first: see
`tadidy-showcase--key'.  In the fast replay, the subtitle does not
change, the messages do not show and the gestures end at once.  The
text of the last step stays in the echo area after the film."
  (pcase (pop tadidy-showcase--steps)
    ('nil (tadidy-showcase-stop))
    (`(,name ,pause ,text ,fn . ,ready)
     (setq tadidy-showcase--step (1+ tadidy-showcase--step))
     (let* ((fast (tadidy-showcase--fast-p))
            (inhibit-message (or fast inhibit-message)))
       (tadidy-showcase--margin)
       (unless fast
         ;; The first step after the fast replay: the gestures move again.
         (when (= tadidy-showcase--step (1+ tadidy-showcase--fast))
           (kill-local-variable 'rary-animate))
         (setq tadidy-showcase--said (float-time))
         (rary-guide-say text))
       (tadidy-showcase--progress)
       (unless tadidy-showcase--steps
         (message "%s" text))
       (tadidy-showcase--press (and (symbolp fn) (tadidy-showcase--key fn)) fn)
       (tadidy-showcase--settle name pause text (or (car ready) #'tadidy-showcase--still-p)
                                (+ (float-time) (or (cadr ready) (if ready 3 8))))))))

(defun tadidy-showcase--settle (name pause text ready deadline)
  "End the step NAME when its gesture ended and READY is non-nil, or at DEADLINE.
The gesture is the gesture of the guide: see `rary-guide-busy-p'.
Put the subtitle TEXT above the tile bar when it shows, call
`tadidy-showcase-step-functions' with the motion stopped, then wait
before the next step: see `tadidy-showcase--wait'.  The wait is the
time to read TEXT from the moment it showed, 1.2 seconds plus its
length at `tadidy-showcase-reading-speed', and at least PAUSE seconds.
`tadidy-showcase-pause-scale' scales it.  The fast replay has no wait
and calls no step function."
  (let* ((fast (tadidy-showcase--fast-p))
         (inhibit-message (or fast inhibit-message))
         (tadidy-showcase-pause-scale (if fast 0 tadidy-showcase-pause-scale)))
    (if (and (or (rary-guide-busy-p) (not (funcall ready))) (< (float-time) deadline))
        (tadidy-showcase--later 0.02 #'tadidy-showcase--settle name pause text ready deadline)
      (when (and (tadidy-showcase--margin) (not fast))
        (rary-guide-say text))
      (let ((buf (current-buffer))
            (file tadidy-showcase--file))
        (unless fast
          ;; A screenshot takes time: the player waits for it.
          (rary-stop-animation 'tadidy-motion)
          (run-hook-with-args 'tadidy-showcase-step-functions name)
          ;; A step function can stop the film or play it again in a new game buffer.
          (when (buffer-live-p buf)
            (tadidy--motion-start)))
        (when (and tadidy-showcase--film (eq file tadidy-showcase--file))
          (tadidy-showcase--wait
           (* tadidy-showcase-pause-scale
              (max pause (- (+ 1.2 (/ (length text) (float tadidy-showcase-reading-speed)))
                            (- (float-time) tadidy-showcase--said))))
           (float-time)))))))

(defun tadidy-showcase--wait (left since)
  "Run the next step after LEFT seconds of play from the time SINCE.
In pause, the time does not count: the film waits on the subtitle of
the step.  `tadidy-showcase-next' and the fast replay end the wait at
once."
  (let ((left (if tadidy-showcase--paused left (- left (- (float-time) since)))))
    (if (or (tadidy-showcase--fast-p) tadidy-showcase--skip
            (not (or tadidy-showcase--paused (> left 0))))
        (progn (setq tadidy-showcase--skip nil)
               (tadidy-showcase--later 0 #'tadidy-showcase--run))
      (tadidy-showcase--later 0.05 #'tadidy-showcase--wait left (float-time)))))

(defvar-keymap tadidy-showcase-map
  :doc "Keys of the game buffer while a film plays.
The map is above the keys of the game, of a panel and of the review
of the palace: see `emulation-mode-map-alists' and `tadidy--film'.
Any other key or a click stops the film: see `tadidy-showcase--input'."
  "SPC" #'tadidy-showcase-pause
  "<right>" #'tadidy-showcase-next
  "<left>" #'tadidy-showcase-previous
  "<escape>" #'tadidy-showcase-stop
  "q" #'tadidy-showcase-stop)

(defvar tadidy-showcase--alist (list (cons 'tadidy--film tadidy-showcase-map))
  "The keys of the film for `emulation-mode-map-alists'.")

(add-to-list 'emulation-mode-map-alists 'tadidy-showcase--alist)

(defun tadidy-showcase-pause ()
  "Pause the film, or play it again.
In pause, the gesture of the step ends, then the film waits on the
subtitle of the step.  In pause, `tadidy-showcase-next' plays one step."
  (interactive)
  (setq tadidy-showcase--paused (not tadidy-showcase--paused))
  (with-current-buffer tadidy--buffer
    (tadidy-showcase--progress)))

(defun tadidy-showcase-next ()
  "Play the next step of the film at once.
The gesture of the step ends first, then the wait of the step stops.
In pause, play the next step, then stay in pause at its end."
  (interactive)
  (setq tadidy-showcase--skip t))

(defun tadidy-showcase-previous ()
  "Play the film again from the start of the step before this step.
Delete the copy of the demo, then play the film again on a new copy.
The steps before that step play fast: see `tadidy-showcase--start'.
The film keeps its pause.  On the first step, play the film again."
  (interactive)
  (when tadidy-showcase--film
    (let ((film tadidy-showcase--film)
          (paused tadidy-showcase--paused)
          ;; In the fast replay, the step is the step at its end.
          (step (max tadidy-showcase--step (1+ tadidy-showcase--fast)))
          (dir (file-name-directory tadidy-showcase--file)))
      (tadidy-showcase-stop)
      (kill-buffer tadidy--buffer)
      (dolist (buf (buffer-list))
        (when (string-prefix-p dir (or (buffer-file-name buf) ""))
          (kill-buffer buf)))
      (delete-directory dir t)
      (tadidy-showcase--start film paused (max 0 (- step 2))))))

(defun tadidy-showcase--input ()
  "Stop the film on a key or a click that is not a key of the film.
This is in `pre-command-hook' during the film.  A move of the mouse
does not stop it.  See `tadidy-showcase-map'."
  (unless (or (mouse-movement-p last-input-event)
              (memq this-command '(tadidy-showcase-pause tadidy-showcase-next tadidy-showcase-previous)))
    (tadidy-showcase-stop)))

(defun tadidy-showcase-stop ()
  "Stop the film.  The game stays open on the demo and the keys work.
The guide goes away: see `rary-guide-hide'."
  (interactive)
  (remove-hook 'pre-command-hook #'tadidy-showcase--input)
  (when (timerp tadidy-showcase--timer)
    (cancel-timer tadidy-showcase--timer))
  (when-let* ((buf (get-buffer tadidy--buffer)))
    (with-current-buffer buf
      (rary-guide-hide)
      (kill-local-variable 'rary-animate)
      (setq tadidy--intent-function nil
            tadidy--film nil)
      ;; A drag of the film stops: the item goes back to its place.
      (when tadidy--dragging
        (setq tadidy--dragging nil)
        (tadidy--build t))
      (pcase tadidy-showcase--look
        (`(,appearance ,shared ,category)
         (unless (eq appearance (rary-appearance))
           (rary-set-appearance appearance))
         (setq tadidy--appearance shared
               tadidy--category category)))))
  (setq tadidy-showcase--look nil
        tadidy-showcase--timer nil
        tadidy-showcase--plan nil
        tadidy-showcase--film nil
        tadidy-showcase--steps nil
        tadidy-showcase--paused nil
        tadidy-showcase--skip nil))

;;;###autoload
(defun tadidy-showcase ()
  "Play a film of about 4 minutes 20 that shows Tadidy on a demo agenda.
See `tadidy-showcase--start' and `tadidy-showcase-map' for the keys of
the film."
  (interactive)
  (tadidy-showcase--start #'tadidy-showcase--script))

;;;###autoload
(defun tadidy-showcase-rooms ()
  "Play a film of about 3 minutes 15 that shows the secret rooms on a demo agenda.
The player walks to the manhole, the sewer, the memory palace, the
project district, the workshop of an entry and the cave of a secret
entry, with the real commands and the real transitions.  See
`tadidy-showcase--start' and `tadidy-showcase-map' for the keys of the
film."
  (interactive)
  (tadidy-showcase--start #'tadidy-showcase--rooms-script))

;;;###autoload
(defun tadidy-showcase-palace ()
  "Play a film of about 7 minutes that shows the memory palace on a demo agenda.
The player goes in by the door of the palace and adds a room from the
template Chambre.  The room gets the decor Vide, then the decor Sauge
again with the undo.  In the mode Construire, the film moves, deletes
and changes its furniture, makes the room wider, picks a category,
puts and deletes a column, and puts a drawing and an imported image.
Then it puts a memory, fills the palace from Org, hides and shows the
red thread, walks, reviews, undoes and redoes with the toolbar, saves
the room as a template, goes out, and tidies the day in the palace.
See `tadidy-showcase--start' and `tadidy-showcase-map' for the keys of
the film."
  (interactive)
  (tadidy-showcase--start #'tadidy-showcase--palace-script))

;;;###autoload
(defun tadidy-showcase-world ()
  "Play a film of about 3 minutes 30 that shows a world on a demo agenda.
The film shows the panel « Créer » and the menu of the day first.  The
entry « Écrire l'article » of today opens the demo world
rooms/article.org.  The player goes in by the herald, clocks in with
the Org key, follows the order of the file, opens the object panel,
marks a task done in the game and one in the Org window up to « Monde
accompli », plays the world in four ways up to the card « Fin »,
clocks out at the exit and shows the quest board.  The film stops the
clock before its end.  See `tadidy-showcase--start' and
`tadidy-showcase-map' for the keys of the film."
  (interactive)
  (tadidy-showcase--start #'tadidy-showcase--world-script))

(defun tadidy-showcase--start (film &optional paused fast)
  "Open the game on a copy of the demo and play the steps of FILM.
FILM is a function that returns the steps.  Copy demo/demo.org and
demo/rooms/ to a temporary directory and open `tadidy' on the copy,
with `tadidy--with-files'.  When FILM has the symbol property
`tadidy-showcase-setup', call it first in the buffer of the copy of
demo.org.  In the game buffer,
`tadidy-rooms-directory', `tadidy--state-file', `tadidy-image-library'
and `tadidy-room-templates-directory' are local values in the copy.
The film changes the copy only: the options of the session
\(`org-agenda-files', `org-log-done', the rooms, the state file, the
images and the room templates) do not change, and the guided tour does
not show.  During the film, the keys of `tadidy-showcase-map' drive
it and the keys that are down do not move the player: see
`tadidy--film'.  At its end, the game gets its light or dark look and
its category of the tile bar of before.

PAUSED non-nil starts the film in pause.  FAST is the number of the
first steps that play fast, 0 or nil for none: `rary-animate' is nil
in the game buffer, so each gesture and each walk ends at once, and
the subtitle says « Retour à l'étape N… ».  See
`tadidy-showcase-previous'."
  (tadidy-showcase-stop)
  (setq tadidy-showcase--file (tadidy--demo-copy))
  (let ((dir (file-name-directory tadidy-showcase--file)))
    ;; Org notes the time of a close: the bubble of a done entry shows it.
    (with-current-buffer (find-file-noselect tadidy-showcase--file)
      (setq-local org-log-done 'time)
      (when-let* ((setup (and (symbolp film) (get film 'tadidy-showcase-setup))))
        (funcall setup)))
    (with-current-buffer (tadidy--with-files (list tadidy-showcase--file))
      (setq-local tadidy-rooms-directory (expand-file-name "rooms/" dir))
      (setq-local tadidy--state-file (expand-file-name "state.eld" dir))
      (setq-local tadidy-image-library (expand-file-name "images/" dir))
      (setq-local tadidy-room-templates-directory (expand-file-name "templates/" dir))
      (setq tadidy--film t)
      (when (and fast (> fast 0))
        (setq-local rary-animate nil))))
  (delete-other-windows)
  (let ((tadidy-tour-done t))
    (tadidy))
  (setq tadidy-showcase--look (list (with-current-buffer tadidy--buffer (rary-appearance))
                                    tadidy--appearance tadidy--category)
        tadidy-showcase--film film
        tadidy-showcase--steps (funcall film)
        tadidy-showcase--count (length tadidy-showcase--steps)
        tadidy-showcase--step 0
        tadidy-showcase--fast (or fast 0)
        tadidy-showcase--paused paused)
  (when (> tadidy-showcase--fast 0)
    (with-current-buffer tadidy--buffer
      (rary-guide-say (format "Retour à l'étape %d…" (1+ tadidy-showcase--fast)))))
  (add-hook 'pre-command-hook #'tadidy-showcase--input)
  (tadidy-showcase--later 0 #'tadidy-showcase--run))

(provide 'tadidy-showcase)
;;; tadidy-showcase.el ends here
