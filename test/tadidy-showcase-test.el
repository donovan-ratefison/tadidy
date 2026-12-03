;;; tadidy-showcase-test.el --- Tests of the films of the rooms and of the palace  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of `tadidy-showcase-rooms' and `tadidy-showcase-palace' in
;; batch mode: each step runs, the verbs change the copy of the demo
;; only, the options of the session stay as they were, and the guide of
;; rary shows the gestures.  Run with "make test".

;;; Code:

(require 'ert)
(require 'tadidy-showcase)

(defun tadidy-showcase-test--read (file)
  "Return the text of FILE."
  (with-temp-buffer (insert-file-contents file) (buffer-string)))

(ert-deftest tadidy-showcase-test-rooms ()
  (let* ((rooms (expand-file-name "rooms/" (file-name-directory tadidy--demo)))
         (demo (mapcar #'tadidy-showcase-test--read
                       (cons tadidy--demo (directory-files rooms t "\\.org\\'"))))
         (org-agenda-files nil)
         (tadidy-rooms-directory "/nonexistent/rooms/")
         (tadidy--state-file "/nonexistent/state.eld")
         (tadidy--state-cache nil)
         (tadidy--appearance nil)
         (rary-animate nil)
         (tadidy--need-graphic nil)
         (tadidy-showcase-pause-scale 0)
         (inhibit-message t)
         (names nil)
         (look nil)
         (tadidy-showcase-step-functions
          (list (lambda (name)
                  (push name names)
                  (when (equal name "10-nuit")
                    (setq look (rary-appearance)))))))
    (unwind-protect
        (progn
          (tadidy-showcase-rooms)
          (with-timeout (60 (error "The film does not end"))
            (while tadidy-showcase--timer
              (accept-process-output nil 0.01)))
          ;; Each step ran: an error stops the film before the end.
          (should (equal (mapcar #'car (tadidy-showcase--rooms-script)) (nreverse names)))
          (let* ((dir (file-name-directory tadidy-showcase--file))
                 (copy (lambda (name) (tadidy-showcase-test--read (expand-file-name name dir))))
                 (game (get-buffer tadidy--buffer)))
            ;; The verbs wrote in the copy: a pedestal, a state, a subtask.
            (should (string-match-p "^\\*\\* Taille de chaussures\n:PROPERTIES:\n:TADIDY_X: [0-9]+\n:TADIDY_Y: -80"
                                    (funcall copy "rooms/palais.org")))
            (should (string-match-p "^\\* DONE Base des clients" (funcall copy "rooms/projet.org")))
            (should (string-match-p "^\\*\\* DONE Poncer les murs" (funcall copy "demo.org")))
            ;; The crack of the sewer and the hatch of the road are found.
            (should (= 2 (length (plist-get (with-current-buffer game (tadidy--state)) :found))))
            ;; The player is back on the road, in the look of before.
            (should-not (buffer-local-value 'tadidy--places game))
            (should look)
            (should-not (eq look (buffer-local-value 'rary--appearance game)))
            (should (eq 'auto (buffer-local-value 'rary--appearance game)))
            (should-not tadidy--appearance)
            (should (equal (expand-file-name "rooms/" dir)
                           (buffer-local-value 'tadidy-rooms-directory game))))
          ;; The options of the session and the demo do not change.
          (with-temp-buffer
            (should-not org-agenda-files)
            (should (equal "/nonexistent/rooms/" tadidy-rooms-directory))
            (should (equal "/nonexistent/state.eld" tadidy--state-file)))
          (should (equal demo (mapcar #'tadidy-showcase-test--read
                                      (cons tadidy--demo (directory-files rooms t "\\.org\\'"))))))
      (tadidy-showcase-stop)
      (when (get-buffer tadidy--buffer)
        (kill-buffer tadidy--buffer))
      (dolist (buf (buffer-list))
        (when (string-prefix-p (file-name-directory tadidy-showcase--file)
                               (or (buffer-file-name buf) ""))
          (kill-buffer buf)))
      (delete-directory (file-name-directory tadidy-showcase--file) t))))

(defmacro tadidy-showcase-test--palace (step &rest body)
  "Play the film of the palace in batch mode, then run BODY.
STEP is a function of the name of each step, called at the end of
the step.  During the film and BODY, the options of the session
point to files that do not exist.  At the end, delete the copy of
the demo."
  (declare (indent 1))
  `(let* ((org-agenda-files nil)
          (tadidy-rooms-directory "/nonexistent/rooms/")
          (tadidy--state-file "/nonexistent/state.eld")
          (tadidy-image-library "/nonexistent/images/")
          (tadidy-room-templates-directory "/nonexistent/templates/")
          (tadidy-day-palace nil)
          (tadidy--category nil)
          (tadidy--state-cache nil)
          (tadidy--appearance nil)
          (rary-animate nil)
          (tadidy--need-graphic nil)
          (tadidy-showcase-pause-scale 0)
          (inhibit-message t)
          (tadidy-showcase-step-functions (list ,step)))
     (unwind-protect
         (progn
           (tadidy-showcase-palace)
           (with-timeout (60 (error "The film does not end"))
             (while tadidy-showcase--timer
               (accept-process-output nil 0.01)))
           ,@body)
       (tadidy-showcase-stop)
       (when (get-buffer tadidy--buffer)
         (kill-buffer tadidy--buffer))
       (dolist (buf (buffer-list))
         (when (string-prefix-p (file-name-directory tadidy-showcase--file)
                                (or (buffer-file-name buf) ""))
           (kill-buffer buf)))
       (delete-directory (file-name-directory tadidy-showcase--file) t))))

(ert-deftest tadidy-showcase-test-palace ()
  (let* ((rooms (expand-file-name "rooms/" (file-name-directory tadidy--demo)))
         (demo (mapcar #'tadidy-showcase-test--read
                       (cons tadidy--demo (directory-files rooms t "\\.org\\'"))))
         (names nil)
         (built nil))
    (tadidy-showcase-test--palace
        (lambda (name)
          (push name names)
          ;; The palace before the palace of the day.
          (when (equal name "38-route")
            (setq built (tadidy-showcase-test--read
                         (expand-file-name "rooms/maison.org" (file-name-directory tadidy-showcase--file))))))
      ;; Each step ran: an error stops the film before the end.
      (should (equal (mapcar #'car (tadidy-showcase--palace-script)) (nreverse names)))
      (let* ((dir (file-name-directory tadidy-showcase--file))
             (copy (lambda (name) (tadidy-showcase-test--read (expand-file-name name dir))))
             (game (get-buffer tadidy--buffer))
             (image (expand-file-name "images/logo.svg" dir))
             (template (expand-file-name "templates/chambre.org" dir))
             (tomorrow (pcase-let ((`(,m ,d ,y) (calendar-gregorian-from-absolute (1+ (org-today)))))
                         (format "%04d-%02d-%02d" y m d))))
        ;; The room Chambre of the template at the end of the palace, and
        ;; the Cuisine wider by the grip.
        (should (string-match-p (concat "^\\* Cuisine\n:PROPERTIES:\n\\(?:.*\n\\)*?:TADIDY_WIDTH: [0-9]+\n"
                                        "\\(?:.*\n\\)*?\\* Chambre\n:PROPERTIES:\n:TADIDY_DECOR: sauge\n"
                                        ":TADIDY_WIDTH: 1100\n:TADIDY_TEMPLATE: chambre\n:END:\n\\*\\* Armoire\n")
                                built))
        ;; The gestures of the mode Construire: the lamp stands on the
        ;; chest of drawers, the rug is back, the window is bigger, a
        ;; drawing and an image are new objects.
        (should (string-match-p "^\\*\\* Lampe de chevet\n:PROPERTIES:\n:TADIDY_X: 3[0-9][0-9]\n:TADIDY_Y: -90\n" built))
        (should (string-match-p "^\\*\\* Tapis\n:PROPERTIES:\n:TADIDY_X: 880\n" built))
        (should (string-match-p "^\\*\\* Fenêtre\n:PROPERTIES:\n:TADIDY_X: 640\n\\(?:.*\n\\)*?:TADIDY_SCALE: 1.4\n" built))
        (should (string-match-p "^\\*\\* Tableau\n\\(?:.*\n\\)*?:TADIDY_ASSET: palace-obj-tableau\n" built))
        (should (string-match-p (concat "^\\*\\* logo\n\\(?:.*\n\\)*?:TADIDY_IMAGE: "
                                        (regexp-quote (abbreviate-file-name image)) "\n")
                                built))
        (should (file-exists-p image))
        (should-not (string-search "TADIDY_FURNITURE" built))
        ;; The memories: the panel « Souvenir » on the bed, then « Remplir
        ;; depuis Org » on the first three objects.
        (should (string-match-p (concat "^\\*\\* Lit\n\\(?:.*\n\\)*?\\*\\*\\* Rendre le livre à Hery\n:PROPERTIES:\n:TADIDY_IMAGE: "
                                        (regexp-quote (abbreviate-file-name image))
                                        "\n:END:\nAvant samedi : il part en voyage\\.")
                                built))
        (should (string-match-p (concat "^\\*\\* Porte-manteau\n\\(?:.*\n\\)*?\\*\\*\\* Vider la pièce\n"
                                        "\\*\\* Parapluies\n\\(?:.*\n\\)*?\\*\\*\\* Poncer les murs\n"
                                        "\\*\\* Console\n\\(?:.*\n\\)*?\\*\\*\\* Peindre les murs\n"
                                        "\\*\\* Vase\n")
                                built))
        (should (string-match-p "^\\*\\* Évier\n\\(?:.*\n\\)*?\\*\\*\\* Appeler le plombier\n" built))
        ;; The room template is in the directory of the copy, without the memories.
        (let ((text (tadidy-showcase-test--read template)))
          (should (string-prefix-p "#+TITLE: Chambre\n#+TADIDY_ICON: " text))
          (should (string-match-p "^:TADIDY_TEMPLATE: chambre$" text))
          (should (string-match-p "^\\*\\* Lit\n" text))
          (should-not (string-match-p "^\\*\\*\\* " text)))
        ;; The review with one « À revoir »: step 0, the next review tomorrow.
        (should (string-match-p (concat "^\\* Réviser la maison\nSCHEDULED: <" tomorrow " [^ >]+ 14:00>\n"
                                        ":PROPERTIES:\n:TADIDY_ROOM: rooms/maison.org\n:TADIDY_STEP: 0\n")
                                (funcall copy "demo.org")))
        ;; The palace of the day: the tasks of today are the memories.
        (should (string-match-p "^\\*\\* Porte-manteau\n\\(?:.*\n\\)*?\\*\\*\\* 09:00 Appeler Rado\n"
                                (funcall copy "rooms/maison.org")))
        (let ((state (with-current-buffer game (tadidy--state))))
          (should (file-equal-p (expand-file-name "rooms/maison.org" dir) (plist-get state :day-palace)))
          (should (eq t (plist-get state :thread))))
        ;; The player is back on the road, in the look of before, and
        ;; the guide is gone.
        (should-not (buffer-local-value 'tadidy--places game))
        (should-not (buffer-local-value 'tadidy--build-mode game))
        (should (eq 'auto (buffer-local-value 'rary--appearance game)))
        (should-not (buffer-local-value 'rary-guide--text game))
        (should-not (buffer-local-value 'rary-guide--at game))
        (should-not tadidy--appearance)
        (should-not tadidy--category))
      ;; The options of the session and the demo do not change.
      (with-temp-buffer
        (should-not org-agenda-files)
        (should-not tadidy-day-palace)
        (should (equal "/nonexistent/rooms/" tadidy-rooms-directory))
        (should (equal "/nonexistent/state.eld" tadidy--state-file))
        (should (equal "/nonexistent/images/" tadidy-image-library))
        (should (equal "/nonexistent/templates/" tadidy-room-templates-directory)))
      (should (equal demo (mapcar #'tadidy-showcase-test--read
                                  (cons tadidy--demo (directory-files rooms t "\\.org\\'"))))))))

(ert-deftest tadidy-showcase-test-palace-guide ()
  ;; The guide shows the gestures of the film: each step text is a
  ;; subtitle, each click goes through the pointer, each key shows its
  ;; key caps and each drag moves the pointer.
  (let ((calls nil)
        (gestures '(rary-guide-say rary-guide-move rary-guide-click rary-guide-keys rary-guide-drag)))
    (dolist (g gestures)
      (advice-add g :before (lambda (&rest args) (push (cons g args) calls)) '((name . tadidy-showcase-test))))
    (unwind-protect
        (tadidy-showcase-test--palace #'ignore
          (let* ((all (reverse calls))
                 (of (lambda (g) (mapcar #'cadr (seq-filter (lambda (c) (eq g (car c))) all))))
                 (clicks (funcall of 'rary-guide-click))
                 (moves (funcall of 'rary-guide-move)))
            (should (equal (mapcar (lambda (step) (nth 2 step)) (tadidy-showcase--palace-script))
                           (funcall of 'rary-guide-say)))
            ;; Clicks on a node, a world point, a tile, a panel and a toolbar button.
            (dolist (form '(node world box panel toolbar))
              (should (assq form clicks)))
            (dolist (target '((panel do room) (panel template "chambre") (panel create) (panel save)
                              (panel do fill) (panel do template) (toolbar undo) (toolbar redo)))
              (should (member target clicks)))
            ;; The double click on the bed: two clicks on the same node.
            (should (cl-loop for (a b) on clicks
                             thereis (and (eq 'node (car a)) (equal a b))))
            ;; The pointer stops on the tile Chambre, Créer, the grip, the tile
            ;; of the category and the button Annuler before the click.
            (dolist (target '((panel template "chambre") (panel create) (toolbar undo)))
              (should (member target moves)))
            (should (seq-find (lambda (m) (and (eq 'node (car m)) (string-match-p "-grip[0-9]+\\'" (nth 1 m))))
                              moves))
            (should (assq 'box moves))
            ;; The keys of the commands.
            (dolist (key '("↑" "E" "Suppr" "C-/" "F" "P" "r" "Espace" "Échap"))
              (should (member (list key) (funcall of 'rary-guide-keys))))
            ;; Two drags: the lamp onto the chest of drawers, and the grip.
            (should (= 2 (length (funcall of 'rary-guide-drag))))))
      (dolist (g gestures)
        (advice-remove g 'tadidy-showcase-test)))))

(provide 'tadidy-showcase-test)
;;; tadidy-showcase-test.el ends here
