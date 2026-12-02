;;; tadidy-showcase.el --- A film that shows Tadidy on a demo agenda  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Donovan

;; SPDX-License-Identifier: GPL-3.0-or-later

;; This file is not part of GNU Emacs.

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;;; Commentary:

;; `tadidy-showcase' copies demo/demo.org to a temporary directory,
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
;; One timer plays the steps, so Emacs stays free.  Any input stops
;; the film.  "make showcase" plays it in a clean Emacs.

;;; Code:

(require 'tadidy)

(defconst tadidy-showcase--demo
  (expand-file-name "demo/demo.org" (file-name-directory (macroexp-file-name)))
  "The demo agenda.  The film reads it and never changes it.")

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
(defvar tadidy-showcase--saved nil
  "(AGENDA-FILES LOG-DONE): the values of the session before the film, or nil.
`tadidy-showcase-stop' gives them back.")

(defun tadidy-showcase--copy ()
  "Copy the demo agenda to a new temporary directory and return the copy.
Replace each token @JN@ with the date of today plus N days, as YYYY-MM-DD."
  (let ((file (expand-file-name "demo.org" (make-temp-file "tadidy-showcase-" t)))
        (today (org-today)))
    (with-temp-file file
      (insert-file-contents tadidy-showcase--demo)
      (while (re-search-forward "@J\\(-?[0-9]+\\)@" nil t)
        (pcase-let ((`(,month ,day ,year) (calendar-gregorian-from-absolute
                                           (+ today (string-to-number (match-string 1))))))
          (replace-match (format "%04d-%02d-%02d" year month day) t t))))
    file))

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

(defun tadidy-showcase--drag (title minutes)
  "Drag the item with TITLE to the ground at MINUTES, as the mouse does.
The drag takes 1.2 seconds and shows the target time.  The drop is the
next step of the film."
  (let* ((id (tadidy-showcase--id title))
         (n (rary-node id))
         (x0 (rary-node-x n))
         (y0 (rary-node-y n))
         (x1 (- (tadidy-time-x minutes) (/ (rary-node-w n) 2.0)))
         (y1 (- (rary-node-h n)))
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
  "Drop the item with TITLE that `tadidy-showcase--drag' moved."
  (setq tadidy--dragging nil)
  (when (rary-node "drag")
    (rary-delete-node "drag"))
  (tadidy--drop-entry (tadidy-showcase--id title)))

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
  "Return a function that is non-nil SECONDS after its first call."
  (let ((start nil))
    (lambda () (>= (float-time) (+ (or start (setq start (float-time))) seconds)))))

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
    ("entree-ouverte" 1.5 "RET : l'entrée Org s'ouvre dans l'éditeur flottant, au-dessus de l'objet."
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
     ,(lambda () (tadidy-showcase--drag "Ranger le bureau" (* 16 60)))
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
  "Stop the film.  The game stays open and the keys work.
Give back the values of `org-agenda-files' and `org-log-done' of the
session before the film."
  (interactive)
  (remove-hook 'pre-command-hook #'tadidy-showcase--input)
  (when tadidy-showcase--saved
    (setq org-agenda-files (car tadidy-showcase--saved)
          org-log-done (cadr tadidy-showcase--saved)
          tadidy-showcase--saved nil))
  (dolist (timer (list tadidy-showcase--timer tadidy-showcase--drag-timer))
    (when (timerp timer)
      (cancel-timer timer)))
  ;; A drag of the film stops: the item goes back to its place.
  (when-let* ((buf (get-buffer tadidy--buffer)))
    (with-current-buffer buf
      (setq tadidy--intent-function nil)
      (when tadidy--dragging
        (setq tadidy--dragging nil)
        (tadidy--build t))))
  (setq tadidy-showcase--timer nil
        tadidy-showcase--plan nil
        tadidy-showcase--drag-timer nil
        tadidy-showcase--steps nil))

;;;###autoload
(defun tadidy-showcase ()
  "Play a film of about 65 seconds that shows Tadidy on a demo agenda.
Copy demo/demo.org to a temporary directory, set `org-agenda-files'
to the copy and open `tadidy'.  The film changes the copy only.  Any
key or mouse press stops the film.  At its end or its stop, the film
gives back the values of the session, see `tadidy-showcase-stop'."
  (interactive)
  (tadidy-showcase-stop)
  (setq tadidy-showcase--file (tadidy-showcase--copy))
  ;; Org notes the time of a close: the bubble of a done entry shows it.
  (setq tadidy-showcase--saved (list org-agenda-files org-log-done)
        org-agenda-files (list tadidy-showcase--file)
        org-log-done 'time)
  (delete-other-windows)
  (tadidy)
  (setq tadidy-showcase--steps (tadidy-showcase--script))
  (add-hook 'pre-command-hook #'tadidy-showcase--input)
  (tadidy-showcase--later 0 #'tadidy-showcase--run))

(provide 'tadidy-showcase)
;;; tadidy-showcase.el ends here
