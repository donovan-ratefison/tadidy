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
;; `tadidy' on it.  Then it plays a film of about 60 seconds: the
;; player runs, jumps on a platform, falls off its end, goes to an
;; entry with TAB and with a click, opens an entry in the editor of
;; rary, marks an entry as done, drags an entry to a new time and
;; changes the day.  The film holds the keys down as a person
;; does: a first event, then the repeats of the keyboard.  The echo area tells what happens and gives the
;; key.  The film changes the copy only.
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

(defvar tadidy-showcase--hold-timer nil "Timer of the key that the film holds down, or nil.")
(defvar tadidy-showcase--drag-timer nil "Timer of the drag that the film does, or nil.")
(defvar tadidy-showcase--editor nil "Editor buffer that the film opens, or nil.")

(defun tadidy-showcase--still-p ()
  "Return non-nil when the player stands still and the film holds no key."
  (not (or tadidy--running tadidy-showcase--hold-timer)))

(defun tadidy-showcase--hover (id)
  "Point at node ID, or at nothing when ID is nil, as the mouse does."
  (run-hook-with-args 'rary-hover-functions (and id (list 'node id 'body)) 0 0))

(defun tadidy-showcase--x ()
  "Return the x of the feet of the player."
  (tadidy-motion-state-x tadidy--body))

(defun tadidy-showcase--hold (key until)
  "Hold KEY down until UNTIL returns non-nil, as a person at the keyboard.
Give a first event of KEY, then a repeat after the repeat delay of the
keyboard, then a repeat every 0.04 seconds.  Stop after 6 seconds."
  (let ((end (+ (float-time) 6)))
    (cl-labels ((tick (delay)
                  (setq tadidy-showcase--hold-timer nil)
                  (when (buffer-live-p (get-buffer tadidy--buffer))
                    (with-current-buffer tadidy--buffer
                      (unless (or (funcall until) (> (float-time) end))
                        (tadidy--press key)
                        (setq tadidy-showcase--hold-timer
                              (run-with-timer delay nil #'tick 0.04)))))))
      (tick (tadidy--repeat-delay)))))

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

(defun tadidy-showcase--platform ()
  "Return the first platform of the day, as a surface (X0 X1 Y)."
  (seq-find (lambda (s) (= (nth 2 s) (- tadidy-level-height)))
            (plist-get tadidy--world :surfaces)))

(defun tadidy-showcase--rising-top-p ()
  "Return non-nil when the player is in the air near the top of its jump."
  (and (eq 'air (tadidy-motion-state-mode tadidy--body))
       (> (tadidy-motion-state-vy tadidy--body) -120)))

(defun tadidy-showcase--falling-p ()
  "Return non-nil when the player falls and is 40 units below the platform."
  (and (eq 'air (tadidy-motion-state-mode tadidy--body))
       (> (tadidy-motion-state-y tadidy--body) (+ (- tadidy-level-height) 40))))

(defun tadidy-showcase--script ()
  "Return the steps of the film as a list (NAME PAUSE TEXT FUNCTION [READY]).
The film shows TEXT and calls FUNCTION in the game buffer.  The step
ends when the function READY returns non-nil, by default when the
player stands still.  Then the film waits PAUSE seconds."
  `(("ouverture" 2.0 "Tadidy : votre journée Org en jeu de plateforme. Une touche arrête le film."
     ignore)
    ("course" 1.0 "→ tenu : le personnage court. Il passe devant les entrées."
     ,(lambda () (tadidy-showcase--hold
                  'right (lambda () (>= (tadidy-showcase--x)
                                        (- (nth 0 (tadidy-showcase--platform)) 45))))))
    ("saut" 0.3 "SPC : il saute et traverse la plateforme par en dessous."
     ,(lambda () (tadidy--press 'jump))
     tadidy-showcase--rising-top-p)
    ("plateforme" 2.5 "Il retombe sur la plateforme : la réunion avec Zoé est l'entrée courante."
     ignore)
    ("chute" 0.3 "→ tenu : au bout de la plateforme, il tombe au sol."
     ,(lambda () (tadidy-showcase--hold
                  'right (lambda () (> (tadidy-showcase--x)
                                       (+ (nth 1 (tadidy-showcase--platform))
                                          tadidy-motion-foot 4)))))
     tadidy-showcase--falling-p)
    ("sol" 1.0 "Il atterrit et s'arrête." ignore)
    ("nuage" 2.0 "TAB : il va à l'objet suivant. Ici, il saute sur un nuage." tadidy-next)
    ("monstre-survol" 3.0 "Pointeur sur une entrée : une bulle donne le titre complet, l'heure et trois boutons."
     ,(lambda () (tadidy-showcase--hover
                  (tadidy-showcase--id "Migration base de données"))))
    ("monstre-fin-survol" 1.5 "Le pointeur part : la bulle se ferme."
     ,(lambda () (tadidy-showcase--hover nil)))
    ("entree-ouverte" 3.0 "RET : l'entrée Org s'ouvre dans l'éditeur flottant, au-dessus de l'objet."
     ,(lambda () (setq tadidy-showcase--editor (tadidy-open-entry))))
    ("editeur" 3.0 "C-c C-d : l'éditeur passe à droite. L'en-tête porte Save, Cancel et Move."
     ,(lambda () (with-current-buffer tadidy-showcase--editor
                   (rary-text-edit-cycle-display))))
    ("entree-fermee" 1.5 "Cancel : l'éditeur se ferme et le jeu se redessine."
     ,(lambda () (with-current-buffer tadidy-showcase--editor
                   (rary-text-edit-abort))))
    ("clic" 2.0 "Clic sur une entrée : le personnage y va, par le sol et par un saut."
     ,(lambda () (tadidy--go (tadidy-showcase--id "Lire la RFC 9110"))))
    ("fait" 3.5 "t : l'entrée passe à DONE dans Org. Une coche verte s'ajoute."
     tadidy-done)
    ("glisser" 0.5 "Glisser une entrée : « Ranger le bureau » descend de son nuage au sol, vers 16:00."
     ,(lambda () (tadidy-showcase--drag "Ranger le bureau" (* 16 60)))
     ,(lambda () (not tadidy-showcase--drag-timer)))
    ("replanifie" 3.0 "Relâcher : Org replanifie l'entrée à 16:00 et le jeu se redessine."
     ,(lambda () (tadidy-showcase--drop "Ranger le bureau")))
    ("jour-suivant" 1.5 "f : jour suivant. La date change en haut." tadidy-next-day)
    ("demain" 2.0 "TAB : la première entrée de demain." tadidy-next)
    ("jour-precedent" 2.0 "b : retour au jour précédent." tadidy-previous-day)
    ("fin" 0 "À vous : ←→ marcher, SPC sauter, TAB objet suivant, RET ouvrir, t fait, c créer, glisser replanifier, f/b jour, q quitter"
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
                              (+ (float-time) (if ready 3 8))))))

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
  "Stop the film.  The game stays open and the keys work."
  (interactive)
  (remove-hook 'pre-command-hook #'tadidy-showcase--input)
  (dolist (timer (list tadidy-showcase--timer tadidy-showcase--hold-timer
                       tadidy-showcase--drag-timer))
    (when (timerp timer)
      (cancel-timer timer)))
  ;; A drag of the film stops: the item goes back to its place.
  (when-let* ((buf (get-buffer tadidy--buffer)))
    (with-current-buffer buf
      (when tadidy--dragging
        (setq tadidy--dragging nil)
        (tadidy--build))))
  (setq tadidy-showcase--timer nil
        tadidy-showcase--hold-timer nil
        tadidy-showcase--drag-timer nil
        tadidy-showcase--steps nil))

;;;###autoload
(defun tadidy-showcase ()
  "Play a film of about 60 seconds that shows Tadidy on a demo agenda.
Copy demo/demo.org to a temporary directory, set `org-agenda-files'
to the copy and open `tadidy'.  The film changes the copy only.  Any
key or mouse press stops the film."
  (interactive)
  (tadidy-showcase-stop)
  (setq tadidy-showcase--file (tadidy-showcase--copy))
  ;; ponytail: a global change; the film is for a dedicated "emacs -Q".
  (setq org-agenda-files (list tadidy-showcase--file))
  (delete-other-windows)
  (tadidy)
  (setq tadidy-showcase--steps (tadidy-showcase--script))
  (add-hook 'pre-command-hook #'tadidy-showcase--input)
  (tadidy-showcase--later 0 #'tadidy-showcase--run))

(provide 'tadidy-showcase)
;;; tadidy-showcase.el ends here
