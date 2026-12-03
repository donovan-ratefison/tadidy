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
;; `tadidy' on it.  Then it plays a film of about 65 seconds: the
;; animated items and the growth under the pointer, a tip of the
;; toolbar, a run and a jump on a platform without a stop, a fall off
;; its end, the popover, the editor of rary, the reaction of the
;; monster, an entry marked as done (confetti), a drag to a new time,
;; a call added as the right click menu does, a zoom in and out, two
;; marks, a resize by the handle, a deletion, the night, the run over
;; midnight to the next day, the last entry of a day marked as done
;; (fireworks), the week view and the month view.
;; The film holds keys down with `tadidy--intent-function', as the key
;; tracking of rary does: it sends no key event.  The echo area tells
;; what happens and gives the key.  The film changes the copy only.
;;
;; `tadidy-showcase-rooms' plays a second film of about 75 seconds on
;; the same copy: the sewer, the memory palace, the project district,
;; the workshop of an entry and the cave of a secret entry.  The player
;; walks to each way in with the automatic control, and goes in and out
;; with the real commands and transitions.
;;
;; One timer plays the steps, so Emacs stays free.  Any input stops
;; the film.  "make showcase" and "make showcase-hidden-room" play them
;; in a clean Emacs.

;;; Code:

(require 'tadidy)

(defvar tadidy-showcase-step-functions nil
  "Functions to call at the end of each step of the film.
Each function gets the step name, a string.  The film calls them
when the player stands still and the echo area shows the step text.
\"make shots\" uses this hook to take screenshots.")

(defvar tadidy-showcase-pause-scale 1.0
  "Factor for the pauses of the film.  The tests set it to 0.")

(defvar tadidy-showcase--file nil "Copy of the demo agenda that the film uses.")
(defvar tadidy-showcase--steps nil "Steps of the film that did not run yet.")
(defvar tadidy-showcase--timer nil "Timer of the film, or nil when no film plays.")
(defvar tadidy-showcase--look nil
  "Look of the game at the start of the film, or nil.
The value is (APPEARANCE . SHARED): the `rary-appearance' of the game
and `tadidy--appearance'.")

(defun tadidy-showcase--id (title)
  "Return the node ID of the item with TITLE."
  (seq-find (lambda (id) (equal title (plist-get (tadidy--item id) :title)))
            (hash-table-keys tadidy--nodes)))

(defvar tadidy-showcase--plan nil
  "Segments of keys that the film holds down, or nil.  See `tadidy-showcase--hold'.")
(defvar tadidy-showcase--drag-timer nil "Timer of the drag that the film does, or nil.")
(defvar tadidy-showcase--editor nil "Editor buffer that the film opens, or nil.")

(defun tadidy-showcase--still-p ()
  "Return non-nil when the player stands still and the film holds no key."
  (not (or tadidy--running tadidy--intent-function)))

(defun tadidy-showcase--hover (id)
  "Point at node ID, or at nothing when ID is nil, as the mouse does."
  (run-hook-with-args 'rary-hover-functions (and id (list 'node id 'body)) 0 0))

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

(defun tadidy-showcase--or-done (pred)
  "Return a function that is non-nil when PRED is, or when the plan ended.
Without a screen, the motion loop runs the plan to its end at once."
  (lambda () (or (not tadidy-showcase--plan) (funcall pred))))

(defun tadidy-showcase--drag (title x &optional bottom)
  "Drag the item with TITLE to X on the surface at BOTTOM, as the mouse does.
X is the center x of the item at the end, BOTTOM the y of its foot
\(default 0, the ground).  The drag takes 1.2 seconds and shows the
target.  The drop is the next step of the film."
  (let* ((id (tadidy-showcase--id title))
         (n (rary-node id))
         (x0 (rary-node-x n))
         (y0 (rary-node-y n))
         (x1 (- x (/ (rary-node-w n) 2.0)))
         (y1 (- (or bottom 0) (rary-node-h n)))
         (k 0))
    (setq tadidy--dragging t)
    (cl-labels ((tick ()
                  (setq tadidy-showcase--drag-timer nil)
                  (when (buffer-live-p (get-buffer tadidy--buffer))
                    (with-current-buffer tadidy--buffer
                      (let ((f (- 1 (expt (- 1 (/ (cl-incf k) 30.0)) 2))))
                        (rary-move-node id (+ x0 (* f (- x1 x0))) (+ y0 (* f (- y1 y0)))))
                      (when (< k 30)
                        (setq tadidy-showcase--drag-timer (run-with-timer 0.04 nil #'tick)))))))
      (tick))))

(defun tadidy-showcase--drop (title)
  "Drop the item with TITLE that `tadidy-showcase--drag' moved.
On the road, Org reschedules the entry; in a place, see `tadidy--place-drop'."
  (setq tadidy--dragging nil)
  (when (rary-node "drag")
    (rary-delete-node "drag"))
  (funcall (if tadidy--places #'tadidy--place-drop #'tadidy--drop-entry)
           (tadidy-showcase--id title)))

(defun tadidy-showcase--tip (key)
  "Show the tip of the toolbar button KEY, as the pointer does.  KEY nil hides it."
  ;; ponytail: rary has no public call to point at a toolbar button.
  (setq rary--toolbar-hover key)
  (rary-core-set-toolbar-hover rary--board (and key (symbol-name key)))
  (rary-redraw))

(defun tadidy-showcase--button-tip (key)
  "Show the tip of the popover button KEY, as the pointer does.  KEY nil hides it."
  ;; ponytail: rary has no public call to point at a popover button.
  (setq rary--popover-hover key)
  (rary-core-set-popover-hover rary--board (and key (symbol-name key)))
  (rary-redraw))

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
  "Add the call TITLE on the ground near the center of the view.
This is what the menu \"Ajouter ici\" does: the menu reads the kind
and the title, the film gives them."
  (let* ((x (tadidy-showcase--free-x))
         (minutes (tadidy--target x -20)))
    (tadidy--create (if (numberp minutes) minutes (* 60 15)) (tadidy--k-date (floor x (tadidy--day-width)))
                    (tadidy--kind-spec (assoc "Appel" tadidy--kinds)) title)))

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
The film does it as the mouse does.  The drag takes 1.2 seconds and
shows the size.  The drop is the next step of the film:
`tadidy--resize-end'."
  (let ((id (tadidy-showcase--id title))
        (k 0))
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
      (cl-labels ((tick ()
                    (setq tadidy-showcase--drag-timer nil)
                    (when (buffer-live-p (get-buffer tadidy--buffer))
                      (with-current-buffer tadidy--buffer
                        (let ((u (- 1 (expt (- 1 (/ (cl-incf k) 30.0)) 2))))
                          (rary-move-node "handle" (+ x0 (* u dx)) (+ y0 (* u dy))))
                        (when (< k 30)
                          (setq tadidy-showcase--drag-timer (run-with-timer 0.04 nil #'tick)))))))
        (tick)))))

(defun tadidy-showcase--delete (title)
  "Delete the item with TITLE as Suppr does: the film answers y to the question."
  (cl-letf (((symbol-function 'y-or-n-p)
             (lambda (prompt) (message "%sy" prompt) t)))
    (tadidy--delete (tadidy-showcase--id title))))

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
shows TEXT and calls FUNCTION in the game buffer.  The step ends when
the function READY returns non-nil, by default when the player stands
still, or after WAIT seconds (default 3 with READY, else 8).  Then the
film waits PAUSE seconds."
  `(("ouverture" 1.5 "Tadidy : votre journée Org en jeu de plateforme. Une touche arrête le film."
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
          (tadidy-showcase--hold
           (cons '(right) (lambda () (>= (tadidy-showcase--x) (- (nth 0 p) 200))))
           (cons '(right jump) 0.45)
           (cons '(right) (lambda () (> (tadidy-showcase--x) (+ (nth 1 p) tadidy-motion-foot 4)))))))
     ,(tadidy-showcase--or-done
       (lambda () (eq 'air (tadidy-motion-state-mode tadidy--body)))))
    ("saut" 0 "→ et SPC tenus : il saute en courant et traverse la plateforme par en dessous."
     ignore ,(tadidy-showcase--or-done #'tadidy-showcase--rising-top-p))
    ("plateforme" 0 "Il retombe sur la plateforme sans s'arrêter : la réunion avec Zoé est l'entrée courante."
     ignore ,(tadidy-showcase--or-done #'tadidy-showcase--on-platform-p))
    ("chute" 0 "Au bout de la plateforme, il tombe. Son ombre reste au sol."
     ignore ,(tadidy-showcase--or-done #'tadidy-showcase--falling-p))
    ("sol" 0.5 "Il atterrit dans un peu de poussière." ignore)
    ("monstre-survol" 1.5 "Pointeur sur une entrée : une bulle donne le titre complet, l'heure et quatre boutons."
     ,(lambda () (tadidy-showcase--hover
                  (tadidy-showcase--id "Migration base de données"))))
    ("infobulle" 1.5 "Pointeur sur un bouton de la bulle : l'infobulle donne la touche du jeu et la touche Org."
     ,(lambda () (tadidy-showcase--button-tip 'delete)))
    ("entree-ouverte" 1.5 "e : l'entrée Org s'ouvre dans l'éditeur flottant, au-dessus de l'objet."
     ,(lambda ()
        (tadidy-showcase--hover nil)
        (setq tadidy-showcase--editor (tadidy-open-entry))))
    ("editeur" 1.5 "C-c C-d : l'éditeur passe à droite. L'en-tête porte Save, Cancel et Move."
     ,(lambda () (with-current-buffer tadidy-showcase--editor
                   (rary-text-edit-cycle-display))))
    ("entree-fermee" 0.5 "Cancel : l'éditeur se ferme et le jeu se redessine."
     ,(lambda () (with-current-buffer tadidy-showcase--editor
                   (rary-text-edit-abort))))
    ("proximite" 1.5 "Près d'un objet, il réagit : le monstre grogne et sursaute. Une bulle donne le titre et l'heure."
     ,(lambda () (tadidy--go (tadidy-showcase--id "Migration base de données"))))
    ("clic" 0 "Clic sur une entrée : le personnage y va, par le sol et par un saut."
     ,(lambda () (tadidy--go (tadidy-showcase--id "Lire la RFC 9110"))))
    ("fait" 0 "t : l'entrée passe à DONE dans Org. Une pluie de confettis, un saut de joie."
     tadidy-done always)
    ("fait-victoire" 1.5 "L'objet fait devient une victoire animée : plus grand, doré, avec un fanion qui flotte."
     ignore)
    ("glisser" 0.3 "Glisser une entrée : « Ranger le bureau » descend de son nuage au sol, vers 16:00."
     ,(lambda () (tadidy-showcase--drag "Ranger le bureau" (tadidy-time-x (* 16 60))))
     ,(lambda () (not tadidy-showcase--drag-timer)))
    ("replanifie" 1.5 "Relâcher : Org replanifie l'entrée à 16:00 et le jeu se redessine."
     ,(lambda () (tadidy-showcase--drop "Ranger le bureau")))
    ("ajout" 1.5 "Bouton droit sur le sol : « Ajouter ici » à l'heure du point. Un type, un titre : l'appel est créé dans Org."
     ,(lambda () (tadidy-showcase--add "Appeler la mairie")))
    ("zoom" 1.5 "+ : la caméra s'approche du personnage. La molette zoome au pointeur."
     ,(lambda () (tadidy-zoom-in) (tadidy-zoom-in) (tadidy-zoom-in))
     tadidy-showcase--zoomed-p)
    ("zoom-arriere" 1.0 "- recule, 0 revient au zoom de départ. Au plus loin, - ouvre la semaine."
     ,(lambda () (tadidy-zoom-out) (tadidy-zoom-reset))
     tadidy-showcase--zoomed-p)
    ("vers-marques" 0 "Clic : le personnage va au monstre."
     ,(lambda () (tadidy--go (tadidy-showcase--id "Migration base de données"))))
    ("marques" 2.0 "* : une marque met une entrée en avant. Urgent sur l'appel à Rado, Étoile sur la réunion avec Zoé."
     ,(lambda ()
        (tadidy--set-mark (tadidy-showcase--id "Appeler Rado") 'fire)
        (tadidy--set-mark (tadidy-showcase--id "Réunion avec Zoé") 'star)
        (rary-hide-popover)
        (tadidy-showcase--zoom 1.6))
     tadidy-showcase--zoomed-p)
    ("taille" 0.3 "Glisser la poignée en haut à droite de l'objet : il grandit, la taille s'affiche."
     ,(lambda () (tadidy-showcase--resize "Déjeuner" 1.6))
     ,(lambda () (not tadidy-showcase--drag-timer)))
    ("taille-fin" 1.5 "Relâcher : Org garde la taille dans la propriété TADIDY_SCALE. < et > la changent aussi."
     ,(lambda () (setq tadidy--dragging nil) (tadidy--resize-end)))
    ("supprimer" 1.5 "Suppr : après une question, l'entrée quitte vos fichiers Org. C-y dans Org la remet."
     ,(lambda () (tadidy-showcase--delete "Dentiste")))
    ("nuit" 0.5 "→ tenu : après 19 h 30, la nuit tombe. Les fenêtres du restaurant s'allument, les étoiles sortent."
     ,(lambda ()
        (tadidy-zoom-reset)
        (let ((x (tadidy-time-x (* 60 21) tadidy--day)))
          (tadidy-showcase--hold (cons '(right) (lambda () (>= (tadidy-showcase--x) x)))))))
    ("minuit" 1.0 "→ tenu jusqu'à minuit : la route continue avec le jour suivant. La date change en haut."
     ,(lambda ()
        (let ((x (+ (* (1+ tadidy--day) (tadidy--day-width)) 150)))
          (tadidy-showcase--hold (cons '(right) (lambda () (>= (tadidy-showcase--x) x)))))))
    ("demain" 1.5 "TAB : la première entrée de demain." tadidy-next)
    ("jour-suivant" 0 "f : le jour suivant. Il reste une entrée à faire ce jour-là."
     tadidy-next-day tadidy-showcase--zoomed-p)
    ("sac" 0 "Clic : le personnage va au sac à préparer."
     ,(lambda () (tadidy--go (tadidy-showcase--id "Préparer le sac"))))
    ("journee" 0 "t : la dernière entrée du jour est faite."
     tadidy-done always)
    ("journee-feu" 2.5 "Journée accomplie : un feu d'artifice et une bannière. Le ciel du jour reste doré, une étoile suit la date."
     ignore ,(tadidy-showcase--after 1.0))
    ("semaine" 2.0 "w : la caméra recule et montre la semaine. Une couronne et un cadre doré marquent la journée accomplie."
     tadidy-week ,(lambda () (and (eq tadidy--week 'open) (tadidy-showcase--zoomed-p))))
    ("semaine-precedente" 2.0 "b : la semaine d'avant. Aujourd'hui est en or ; la météo donne la charge du jour."
     tadidy-week-previous-week tadidy-showcase--zoomed-p)
    ("semaine-retour" 1.0 "f puis RET : la caméra revient au jeu sur le jour choisi."
     ,(lambda () (tadidy-week-next-week) (tadidy-week-open-day))
     ,(lambda () (and (not tadidy--week) (tadidy-showcase--zoomed-p))))
    ("mois" 2.5 "m : le mois. Chaque jour montre ses objets marquants ; une couronne marque une journée accomplie."
     ;; The month buffer becomes the current buffer: the film goes on in the game buffer.
     ,(lambda () (save-current-buffer (tadidy-month-open-from-road))))
    ("fin" 0 "À vous : ←→ courir, SPC sauter, TAB objet suivant, RET ouvrir, t fait, c créer, Suppr supprimer, * marquer, + - zoom, w semaine, m mois, ? aide, q quitter"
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

(defun tadidy-showcase--rooms-script ()
  "Return the steps of the film of the secret rooms, as `tadidy-showcase--script'.
The names that start with two digits are the screenshots of \"make
shots-hidden-room\"."
  `(("01-route" 1.5 "Salles secrètes : sous la route, vos fichiers Org deviennent des lieux. Une touche arrête le film."
     ignore)
    ("plaque" 0 "Le personnage marche jusqu'à la plaque d'égout, après l'enclos des habitudes."
     ,(lambda () (tadidy--go (concat (tadidy--prefix tadidy--day) "manhole"))))
    ("02-souterrain" 1.5 "↓ sur la plaque : elle s'ouvre, le personnage descend. Un iris s'ouvre sur le souterrain."
     tadidy-down tadidy-showcase--passed-p 6)
    ("03-fissure" 1.5 "Il longe le couloir d'arches. Près d'une fissure cachée, un passage secret se révèle : la salle Grenier."
     ,(lambda () (tadidy--go (tadidy-showcase--id "Palais de mémoire")))
     tadidy-showcase--found-p 10)
    ("porte-palais" 0 "Il marche jusqu'à la porte du palais de mémoire." ignore)
    ("04-palais" 1.5 "↑ devant la porte : le palais de mémoire. Une pièce par titre, un objet par sous-titre."
     tadidy-up tadidy-showcase--passed-p 6)
    ("05-bulle" 2.0 "Pointeur sur un objet : la bulle donne son titre et la première ligne de son texte."
     ,(lambda () (tadidy-showcase--hover (tadidy-showcase--id "Taille de chaussures"))))
    ("glisser-objet" 0.3 "Glisser l'objet : il va sur le socle libre de la pièce."
     ,(lambda ()
        (tadidy-showcase--hover nil)
        ;; The third pedestal of the first room is free.
        (let ((p (nth 2 (plist-get tadidy--place-layout :platforms))))
          (tadidy-showcase--drag "Taille de chaussures" (+ (nth 0 p) (/ (nth 2 p) 2.0)) (nth 1 p))))
     ,(lambda () (not tadidy-showcase--drag-timer)))
    ("06-objet-deplace" 1.5 "Relâcher : Org écrit sa nouvelle place dans TADIDY_X et TADIDY_Y."
     ,(lambda () (tadidy-showcase--drop "Taille de chaussures")))
    ;; The screenshot shows the stop on the first object of the second room.
    ("07-promenade" 0 "P : la promenade libre. La caméra va d'objet en objet et montre chaque bulle."
     tadidy-walk
     ,(tadidy-showcase--or-review
       (lambda () (and (> (plist-get tadidy--review :pause) 0)
                       (> (plist-get tadidy--review :x) (nth 1 (car (plist-get tadidy--place-layout :rooms)))))))
     10)
    ("fin-promenade" 0.5 "Une touche arrête la promenade."
     ,(lambda () (rary-stop-animation 'tadidy-review))
     tadidy-showcase--zoomed-p)
    ("retour-souterrain" 0.5 "Échap : retour au souterrain, devant la porte du palais."
     tadidy-escape tadidy-showcase--passed-p 6)
    ("porte-quartier" 0 "Il marche jusqu'à la porte du Projet Atlas."
     ,(lambda () (tadidy--go (tadidy-showcase--id "Projet Atlas"))))
    ("08-quartier" 1.5 "↑ : le quartier de projet. Une maison par entrée, un pâté par mot TODO."
     tadidy-up tadidy-showcase--passed-p 6)
    ("vers-maison" 0 "Il marche jusqu'à la maison « Base des clients », en cours."
     ,(lambda () (tadidy--go (tadidy-showcase--id "Base des clients"))))
    ("glisser-maison" 0.3 "Glisser la maison vers le pâté DONE."
     ,(lambda () (tadidy-showcase--drag "Base des clients" (tadidy-showcase--block-x "DONE")))
     ,(lambda () (not tadidy-showcase--drag-timer)))
    ("09-maison-faite" 1.5 "Relâcher : org-todo passe l'entrée à DONE. Une fête, un saut de joie."
     ,(lambda () (tadidy-showcase--drop "Base des clients")))
    ("10-nuit" 2.0 "T : le quartier passe du jour à la nuit, ou l'inverse. La nuit, les fenêtres et les réverbères s'allument."
     rary-toggle-appearance ,(tadidy-showcase--after 1.0))
    ("11-jour" 1.0 "T de nouveau : retour à l'apparence de départ."
     rary-toggle-appearance ,(tadidy-showcase--after 1.0))
    ("route" 0.5 "Clic sur la date du fil d'Ariane : retour direct à la route, à la place de départ."
     ,(lambda () (tadidy--leave 0))
     tadidy-showcase--passed-p 6)
    ("vers-atelier" 0 "Il marche jusqu'à « Repeindre le salon » : une entrée avec des sous-tâches et des cases à cocher."
     ,(lambda () (tadidy--go (tadidy-showcase--id "Repeindre le salon"))))
    ("12-atelier" 1.5 "↓ : l'atelier de l'entrée. Une tour avec un étage par sous-tâche ; l'établi porte les cases à cocher."
     tadidy-down tadidy-showcase--passed-p 6)
    ("monter" 0 "Il saute d'étage en étage jusqu'à « Poncer les murs »."
     ,(lambda () (tadidy--go (tadidy-showcase--id "Poncer les murs"))))
    ("13-etage-fait" 2.0 "t : la sous-tâche passe à DONE dans Org. L'étage s'allume."
     tadidy-done)
    ("sortie-atelier" 0.5 "Échap : retour à la route."
     tadidy-escape tadidy-showcase--passed-p 6)
    ("vers-coffre" 0 "Il va au « Coffre aux souvenirs », sur son nuage : une entrée secrète."
     ,(lambda () (tadidy--go (tadidy-showcase--id "Coffre aux souvenirs"))))
    ("14-passage" 1.5 "Tout près, un passage secret se révèle : une trappe, un éclat et des étincelles."
     ,(lambda () (tadidy-showcase--hold (cons '(right) #'tadidy-showcase--found-p)))
     ,(tadidy-showcase--or-done #'tadidy-showcase--found-p))
    ("trappe" 0 "Il marche jusqu'à la trappe."
     ,(lambda () (tadidy--go (tadidy-showcase--hatch))))
    ("15-grotte" 2.0 "↓ sur la trappe : la grotte. L'atelier du coffre, dans la roche violette et les cristaux."
     tadidy-down tadidy-showcase--passed-p 6)
    ("16-remontee" 1.5 "Échap : le personnage remonte sur la route, à sa place."
     tadidy-escape tadidy-showcase--passed-p 6)
    ("fin" 0 "À vous : ↓ sur la plaque ou près d'une entrée à sous-tâches, ↑ devant une porte, Échap pour remonter, r et P dans le palais, T jour et nuit."
     ignore)))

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

(defun tadidy-showcase--run ()
  "Run the next step of the film, or stop the film after the last step."
  (pcase (pop tadidy-showcase--steps)
    ('nil (tadidy-showcase-stop))
    (`(,name ,pause ,text ,fn . ,ready)
     (message "%s" text)
     (funcall fn)
     (tadidy-showcase--settle name pause text (or (car ready) #'tadidy-showcase--still-p)
                              (+ (float-time) (or (cadr ready) (if ready 3 8)))))))

(defun tadidy-showcase--settle (name pause text ready deadline)
  "End the step NAME when READY returns non-nil or at DEADLINE.
Show TEXT with the message of Tadidy, call
`tadidy-showcase-step-functions' with the motion stopped, and run the
next step after PAUSE."
  (if (and (not (funcall ready)) (< (float-time) deadline))
      (tadidy-showcase--later 0.02 #'tadidy-showcase--settle name pause text ready deadline)
    (let ((msg (current-message)))
      (message "%s" (if (and msg (not (equal msg text))) (format "%s   (%s)" text msg) text)))
    ;; A screenshot takes time: the player waits for it.
    (rary-stop-animation 'tadidy-motion)
    (run-hook-with-args 'tadidy-showcase-step-functions name)
    (tadidy--motion-start)
    (tadidy-showcase--later (* pause tadidy-showcase-pause-scale) #'tadidy-showcase--run)))

(defun tadidy-showcase--input ()
  "Stop the film.  This is in `pre-command-hook' during the film."
  (unless (mouse-movement-p last-input-event)
    (tadidy-showcase-stop)))

(defun tadidy-showcase-stop ()
  "Stop the film.  The game stays open on the demo and the keys work."
  (interactive)
  (remove-hook 'pre-command-hook #'tadidy-showcase--input)
  (dolist (timer (list tadidy-showcase--timer tadidy-showcase--drag-timer))
    (when (timerp timer)
      (cancel-timer timer)))
  ;; A drag of the film stops: the item goes back to its place.
  (when-let* ((buf (get-buffer tadidy--buffer)))
    (with-current-buffer buf
      (setq tadidy--intent-function nil)
      (when tadidy--dragging
        (setq tadidy--dragging nil)
        (tadidy--build t))
      (when tadidy-showcase--look
        (unless (eq (car tadidy-showcase--look) (rary-appearance))
          (rary-set-appearance (car tadidy-showcase--look)))
        (setq tadidy--appearance (cdr tadidy-showcase--look)))))
  (setq tadidy-showcase--look nil
        tadidy-showcase--timer nil
        tadidy-showcase--plan nil
        tadidy-showcase--drag-timer nil
        tadidy-showcase--steps nil))

;;;###autoload
(defun tadidy-showcase ()
  "Play a film of about 65 seconds that shows Tadidy on a demo agenda.
See `tadidy-showcase--start'.  Any key or mouse press stops the film."
  (interactive)
  (tadidy-showcase--start (tadidy-showcase--script)))

;;;###autoload
(defun tadidy-showcase-rooms ()
  "Play a film of about 75 seconds that shows the secret rooms on a demo agenda.
The player walks to the manhole, the sewer, the memory palace, the
project district, the workshop of an entry and the cave of a secret
entry, with the real commands and the real transitions.  See
`tadidy-showcase--start'.  Any key or mouse press stops the film."
  (interactive)
  (tadidy-showcase--start (tadidy-showcase--rooms-script)))

(defun tadidy-showcase--start (steps)
  "Open the game on a copy of the demo and play the film STEPS.
Copy demo/demo.org and demo/rooms/ to a temporary directory and open
`tadidy' on the copy, with `tadidy--with-files'.  In the game buffer,
`tadidy-rooms-directory' and `tadidy--state-file' are local values in
the copy.  The film changes the copy only: the options of the session
\(`org-agenda-files', `org-log-done', the rooms and the state file) do
not change, and the guided tour does not show.  At its end, the game
gets its light or dark look of before."
  (tadidy-showcase-stop)
  (setq tadidy-showcase--file (tadidy--demo-copy))
  (let ((dir (file-name-directory tadidy-showcase--file)))
    (copy-directory (expand-file-name "rooms" (file-name-directory tadidy--demo))
                    (expand-file-name "rooms/" dir) nil nil t)
    ;; Org notes the time of a close: the bubble of a done entry shows it.
    (with-current-buffer (find-file-noselect tadidy-showcase--file)
      (setq-local org-log-done 'time))
    (with-current-buffer (tadidy--with-files (list tadidy-showcase--file))
      (setq-local tadidy-rooms-directory (expand-file-name "rooms/" dir))
      (setq-local tadidy--state-file (expand-file-name "state.eld" dir))))
  (delete-other-windows)
  (let ((tadidy-tour-done t))
    (tadidy))
  (setq tadidy-showcase--look (cons (with-current-buffer tadidy--buffer (rary-appearance))
                                    tadidy--appearance)
        tadidy-showcase--steps steps)
  (add-hook 'pre-command-hook #'tadidy-showcase--input)
  (tadidy-showcase--later 0 #'tadidy-showcase--run))

(provide 'tadidy-showcase)
;;; tadidy-showcase.el ends here
