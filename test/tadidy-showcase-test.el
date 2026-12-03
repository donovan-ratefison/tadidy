;;; tadidy-showcase-test.el --- Tests of the films of the rooms and of the palace  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of `tadidy-showcase-rooms' and `tadidy-showcase-palace' in
;; batch mode: each step runs, the verbs change the copy of the demo
;; only, and the options of the session stay as they were.  Run with
;; "make test".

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

(ert-deftest tadidy-showcase-test-palace ()
  (let* ((rooms (expand-file-name "rooms/" (file-name-directory tadidy--demo)))
         (demo (mapcar #'tadidy-showcase-test--read
                       (cons tadidy--demo (directory-files rooms t "\\.org\\'"))))
         (org-agenda-files nil)
         (tadidy-rooms-directory "/nonexistent/rooms/")
         (tadidy--state-file "/nonexistent/state.eld")
         (tadidy-image-library "/nonexistent/images/")
         (tadidy-day-palace nil)
         (tadidy--state-cache nil)
         (tadidy--appearance nil)
         (rary-animate nil)
         (tadidy--need-graphic nil)
         (tadidy-showcase-pause-scale 0)
         (inhibit-message t)
         (names nil)
         (built nil)
         (tadidy-showcase-step-functions
          (list (lambda (name)
                  (push name names)
                  ;; The palace before the palace of the day.
                  (when (equal name "25-route")
                    (setq built (tadidy-showcase-test--read
                                 (expand-file-name "rooms/maison.org" (file-name-directory tadidy-showcase--file)))))))))
    (unwind-protect
        (progn
          (tadidy-showcase-palace)
          (with-timeout (60 (error "The film does not end"))
            (while tadidy-showcase--timer
              (accept-process-output nil 0.01)))
          ;; Each step ran: an error stops the film before the end.
          (should (equal (mapcar #'car (tadidy-showcase--palace-script)) (nreverse names)))
          (let* ((dir (file-name-directory tadidy-showcase--file))
                 (copy (lambda (name) (tadidy-showcase-test--read (expand-file-name name dir))))
                 (game (get-buffer tadidy--buffer))
                 (image (expand-file-name "images/logo.svg" dir))
                 (tomorrow (pcase-let ((`(,m ,d ,y) (calendar-gregorian-from-absolute (1+ (org-today)))))
                             (format "%04d-%02d-%02d" y m d))))
            ;; The gestures of the mode Construire: one pedestal is left, the
            ;; vase stands on it, the order starts with the pin, the image is
            ;; in the library of the copy, and the room is wider.
            (should (string-match-p "^\\* Entrée\n:PROPERTIES:\n:TADIDY_WIDTH: [0-9]+\n:END:\n\\*\\* Pastille\n" built))
            (should (= 1 (with-temp-buffer
                           (insert built)
                           (count-matches "^:TADIDY_FURNITURE: t$" (point-min) (point-max)))))
            (should (string-match-p "^\\*\\* Vase\n:PROPERTIES:\n:TADIDY_X: [0-9]+\n:TADIDY_Y: -80\n" built))
            (should (string-match-p "^\\*\\* Lanterne\n\\(?:.*\n\\)*?:TADIDY_ASSET: palace-obj-lanterne\n" built))
            (should (string-match-p (concat "^\\*\\* logo\n\\(?:.*\n\\)*?:TADIDY_IMAGE: "
                                            (regexp-quote (abbreviate-file-name image)) "\n")
                                    built))
            (should (file-exists-p image))
            ;; The memories: the panel « Souvenir », then « Remplir depuis Org ».
            (should (string-match-p (concat "^\\*\\* Tableau\n\\(?:.*\n\\)*?\\*\\*\\* Rendre le livre à Hery\n:PROPERTIES:\n:TADIDY_IMAGE: "
                                            (regexp-quote (abbreviate-file-name image))
                                            "\n:END:\nAvant samedi : il part en voyage\\.")
                                    built))
            (should (string-match-p (concat "^\\*\\* Pastille\n\\(?:.*\n\\)*?\\*\\*\\* Vider la pièce\n"
                                            "\\*\\* Vase\n\\(?:.*\n\\)*?\\*\\*\\* Poncer les murs\n"
                                            "\\*\\* Socle\n\\(?:.*\n\\)*?\\*\\* Lanterne\n\\(?:.*\n\\)*?\\*\\*\\* Peindre les murs\n"
                                            "\\*\\* Tableau\n")
                                    built))
            ;; The review with one « À revoir »: step 0, the next review tomorrow.
            (should (string-match-p (concat "^\\* Réviser la maison\nSCHEDULED: <" tomorrow " [^ >]+ 14:00>\n"
                                            ":PROPERTIES:\n:TADIDY_ROOM: rooms/maison.org\n:TADIDY_STEP: 0\n")
                                    (funcall copy "demo.org")))
            ;; The palace of the day: the tasks of today are the memories.
            (should (string-match-p "^\\*\\* Pastille\n\\(?:.*\n\\)*?\\*\\*\\* 09:00 Appeler Rado\n"
                                    (funcall copy "rooms/maison.org")))
            (let ((state (with-current-buffer game (tadidy--state))))
              (should (file-equal-p (expand-file-name "rooms/maison.org" dir) (plist-get state :day-palace)))
              (should (eq t (plist-get state :thread))))
            ;; The player is back on the road, in the look of before.
            (should-not (buffer-local-value 'tadidy--places game))
            (should-not (buffer-local-value 'tadidy--build-mode game))
            (should (eq 'auto (buffer-local-value 'rary--appearance game)))
            (should-not tadidy--appearance))
          ;; The options of the session and the demo do not change.
          (with-temp-buffer
            (should-not org-agenda-files)
            (should-not tadidy-day-palace)
            (should (equal "/nonexistent/rooms/" tadidy-rooms-directory))
            (should (equal "/nonexistent/state.eld" tadidy--state-file))
            (should (equal "/nonexistent/images/" tadidy-image-library)))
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

(provide 'tadidy-showcase-test)
;;; tadidy-showcase-test.el ends here
