;;; tadidy-showcase-test.el --- Test of the film of the secret rooms  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT test of `tadidy-showcase-rooms' in batch mode: each step runs,
;; the verbs change the copy of the demo only, and the options of the
;; session stay as they were.  Run with "make test".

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

(provide 'tadidy-showcase-test)
;;; tadidy-showcase-test.el ends here
