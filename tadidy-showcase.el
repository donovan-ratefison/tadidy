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
;; `tadidy' on it.  Then it plays a film of about 40 seconds: the
;; player walks, jumps, shows an entry, marks an entry as done and
;; changes the day.  The echo area tells what happens and gives the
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

(defun tadidy-showcase--walking-p ()
  "Return non-nil while the player walks to an item."
  (and tadidy--at (not (equal (rary-selected-nodes) (list tadidy--at)))))

(defun tadidy-showcase--hover (id)
  "Point at node ID, or at nothing when ID is nil, as the mouse does."
  (run-hook-with-args 'rary-hover-functions (and id (list 'node id 'body)) 0 0))

(defun tadidy-showcase--script ()
  "Return the steps of the film as a list (NAME PAUSE TEXT FUNCTION).
The film shows TEXT, calls FUNCTION in the game buffer, waits for the
end of the walk, then waits PAUSE seconds."
  `(("ouverture" 2.0 "Tadidy : votre journée Org en jeu de plateforme. Une touche arrête le film."
     ignore)
    ("routine-1" 1.3 "→ : le personnage va à l'entrée suivante. Ici, une habitude Org." tadidy-next)
    ("routine-2" 1.3 "→ : une deuxième habitude, dans la zone des routines." tadidy-next)
    ("nuage" 1.3 "→ : une tâche sans heure flotte sur un nuage." tadidy-next)
    ("appel" 1.3 "→ : un appel, reconnu par son lien tel:." tadidy-next)
    ("monstre" 1.5 "→ : une grosse tâche (Effort 3:00) devient un monstre." tadidy-next)
    ("monstre-survol" 3.0 "Pointeur sur une entrée : une bulle donne le titre complet, l'heure et trois boutons."
     ,(lambda () (tadidy-showcase--hover tadidy--at)))
    ("monstre-fin-survol" 1.5 "Le pointeur part : la bulle se ferme."
     ,(lambda () (tadidy-showcase--hover nil)))
    ("plateforme" 2.5 "→ : une réunion en même temps. Le personnage saute sur la plateforme."
     tadidy-next)
    ("entree-ouverte" 3.5 "Clic ou RET : l'entrée Org s'ouvre à droite."
     tadidy-open-entry)
    ("entree-fermee" 1.5 "L'entrée se ferme. Le jeu reprend toute la fenêtre."
     ,(lambda () (when-let* ((win (get-buffer-window tadidy--entry-buffer)))
                   (delete-window win))))
    ("retour-nuage" 2.0 "Clic sur une entrée : le personnage y va."
     ,(lambda () (tadidy--walk (tadidy-showcase--id "Lire la RFC 9110"))))
    ("fait" 3.5 "t : l'entrée passe à DONE dans Org. Le coffre s'ouvre, une coche verte s'ajoute."
     tadidy-done)
    ("jour-suivant" 1.5 "f : jour suivant. La date change en haut." tadidy-next-day)
    ("demain" 2.0 "→ : la première entrée de demain." tadidy-next)
    ("jour-precedent" 2.0 "b : retour au jour précédent." tadidy-previous-day)
    ("fin" 0 "À vous : → ← marcher, clic, t fait, f/b jour, ? aide, q quitter" ignore)))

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
    (`(,name ,pause ,text ,fn)
     (message "%s" text)
     (funcall fn)
     (tadidy-showcase--settle name pause text (+ (float-time) 3)))))

(defun tadidy-showcase--settle (name pause text deadline)
  "End the step NAME when the player stands still or at DEADLINE.
Show TEXT with the message of Tadidy, call
`tadidy-showcase-step-functions', and run the next step after PAUSE."
  (if (and (tadidy-showcase--walking-p) (< (float-time) deadline))
      (tadidy-showcase--later 0.1 #'tadidy-showcase--settle name pause text deadline)
    (let ((msg (current-message)))
      (message "%s" (if (and msg (not (equal msg text))) (format "%s   (%s)" text msg) text)))
    (run-hook-with-args 'tadidy-showcase-step-functions name)
    (tadidy-showcase--later (* pause tadidy-showcase-pause-scale) #'tadidy-showcase--run)))

(defun tadidy-showcase--input ()
  "Stop the film.  This is in `pre-command-hook' during the film."
  (unless (mouse-movement-p last-input-event)
    (tadidy-showcase-stop)))

(defun tadidy-showcase-stop ()
  "Stop the film.  The game stays open and the keys work."
  (interactive)
  (remove-hook 'pre-command-hook #'tadidy-showcase--input)
  (when (timerp tadidy-showcase--timer)
    (cancel-timer tadidy-showcase--timer))
  (setq tadidy-showcase--timer nil
        tadidy-showcase--steps nil))

;;;###autoload
(defun tadidy-showcase ()
  "Play a film of about 40 seconds that shows Tadidy on a demo agenda.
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
