;;; tadidy-section-editor-test.el --- Tests of the editor of a section  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the editor of the section of an object of a world: the
;; editor of rary in a side window, its buttons Enregistrer and Annuler, the
;; focus back to the game, the live draw of the world and the look of
;; a card.  Run with "make test", after test/tadidy-test.el,
;; test/tadidy-rooms-test.el, test/tadidy-rooms2-test.el and
;; test/tadidy-world-test.el: the tests use their macros and fixtures.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defun tadidy-section-editor-test--open (title)
  "Open the section of the object TITLE from the game, and return the editor."
  (save-current-buffer (tadidy--activate (tadidy-rooms-test--item title))))

(defun tadidy-section-editor-test--header (buf)
  "Return the text of the header line of the editor BUF.
In batch mode, `format-mode-line' gives an empty string: evaluate the
form of rary, (:eval FORM)."
  (with-current-buffer buf
    (should (eq :eval (car header-line-format)))
    (eval (cadr header-line-format) t)))

(defun tadidy-section-editor-test--button (buf label)
  "Return the properties of the button LABEL in the header line of the editor BUF."
  (with-current-buffer buf
    (let* ((header (tadidy-section-editor-test--header buf))
           (at (string-search label header)))
      (should at)
      (text-properties-at at header))))

(defun tadidy-section-editor-test--click (buf label)
  "Click on the button LABEL in the header line of the editor BUF."
  (let ((map (plist-get (tadidy-section-editor-test--button buf label) 'keymap)))
    (funcall (lookup-key map [header-line mouse-1])
             (list 'mouse-1 (list (get-buffer-window buf))))))

(ert-deftest tadidy-section-editor-test-save ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-world-test--text
    (tadidy-world-test--enter room)
    (let* ((game (current-buffer))
           (base (find-buffer-visiting room))
           (buf (tadidy-section-editor-test--open "Un"))
           (win (get-buffer-window buf)))
      ;; The editor of rary: an indirect buffer narrowed to the subtree, at the right.
      (should (eq base (buffer-base-buffer buf)))
      (should (eq buf (window-buffer (selected-window))))
      (should (eq 'right (window-parameter win 'window-side)))
      (with-current-buffer buf
        (should rary-text-edit-mode)
        (should (buffer-narrowed-p))
        (should (string-prefix-p "* Un" (buffer-string)))
        (should-not (string-search "Quatre" (buffer-string)))
        ;; The look of a card.
        (should (assq 'default face-remapping-alist))
        (should (assq 'org-table face-remapping-alist))
        (should (= 0.25 line-spacing))
        (should (= 20 left-fringe-width)))
      ;; The buttons give their key in the tooltip.
      (should (string-search "C-c C-c" (plist-get (tadidy-section-editor-test--button buf "Enregistrer") 'help-echo)))
      (should (tadidy-section-editor-test--button buf "Annuler"))
      ;; Enregistrer: the file is saved, the editor closes, the game has the focus again.
      (with-current-buffer buf
        (goto-char (point-max))
        (insert "\n** Cinq"))
      (tadidy-section-editor-test--click buf "Enregistrer")
      (should-not (buffer-live-p buf))
      (should-not (window-live-p win))
      (should (eq game (window-buffer (selected-window))))
      (should-not (buffer-modified-p base))
      (should (string-search "*** Trois\n** Cinq\n* Quatre" (with-temp-buffer (insert-file-contents room) (buffer-string))))
      (with-current-buffer game
        (should (equal '("Un" "Deux" "Trois" "Cinq" "Quatre") (tadidy-rooms2-test--objects))))
      (set-buffer game))))

(ert-deftest tadidy-section-editor-test-end ()
  "Text typed at the end of a section stays in it: the next object stays."
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-world-test--text
    (tadidy-world-test--enter room)
    (let* ((game (current-buffer))
           (buf (tadidy-section-editor-test--open "Un")))
      (with-current-buffer buf
        (should (string-suffix-p "*** Trois" (buffer-string)))
        (goto-char (point-max))
        (insert " fin"))
      (tadidy-section-editor-test--click buf "Enregistrer")
      (should (string-search "*** Trois fin\n* Quatre"
                             (with-temp-buffer (insert-file-contents room) (buffer-string))))
      (with-current-buffer game
        (should (equal '("Un" "Deux" "Trois fin" "Quatre") (tadidy-rooms2-test--objects))))
      (set-buffer game))))

(ert-deftest tadidy-section-editor-test-cancel ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-world-test--text
    (tadidy-world-test--enter room)
    (let* ((game (current-buffer))
           (base (find-buffer-visiting room))
           (buf (tadidy-section-editor-test--open "Quatre")))
      (with-current-buffer buf
        (goto-char (point-max))
        (insert "Encore."))
      ;; Cancel closes with no save: the file on the disk does not change.
      (tadidy-section-editor-test--click buf "Annuler")
      (should-not (buffer-live-p buf))
      (should (eq game (window-buffer (selected-window))))
      (should (buffer-modified-p base))
      (should (equal tadidy-world-test--text
                     (with-temp-buffer (insert-file-contents room) (buffer-string))))
      (set-buffer game))))

(ert-deftest tadidy-section-editor-test-live ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-world-test--text
    (tadidy-world-test--enter room)
    (let* ((game (current-buffer))
           (buf (tadidy-section-editor-test--open "Un")))
      ;; A major mode change keeps the editor, its look and the live draw.
      (with-current-buffer buf
        (org-mode)
        (should rary-text-edit-mode)
        (should (string-search "Enregistrer" (tadidy-section-editor-test--header buf)))
        (should (assq 'default face-remapping-alist))
        (should (memq #'tadidy--source-changed after-change-functions)))
      (when (timerp tadidy--live-timer)
        (cancel-timer tadidy--live-timer))
      (setq tadidy--live-timer nil)
      (with-current-buffer buf
        (goto-char (point-max))
        (insert "\n** Cinq"))
      (should (timerp tadidy--live-timer))
      (cancel-timer tadidy--live-timer)
      (setq tadidy--live-timer nil)
      (with-current-buffer game
        (tadidy--build)
        (should (equal '("Un" "Deux" "Trois" "Cinq" "Quatre") (tadidy-rooms2-test--objects))))
      (kill-buffer buf)
      (set-buffer game))))

;;; tadidy-section-editor-test.el ends here
