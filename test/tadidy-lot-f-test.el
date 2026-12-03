;;; tadidy-lot-f-test.el --- Tests of the redo, of the undo buttons and of Rouvrir  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of `tadidy-redo' (a simple step, a grouped step, the redo
;; stack that a new verb empties, the refusals), of the buttons Annuler
;; and Rétablir of the toolbar, and of Rouvrir for a done entry (the
;; keyword of the file, the line CLOSED, the popover, the menu and the
;; key t).  Run with "make test", after test/tadidy-test.el: the tests
;; use its macros and helpers on the fixture.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defun tadidy-lot-f-test--scale (title)
  "Return the scale of the item TITLE, or nil."
  (plist-get (tadidy--item (tadidy-test--node-of title)) :scale))

;;;; Redo

(ert-deftest tadidy-lot-f-test-redo-simple ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (original (tadidy-test--read file)))
      (should (equal "Rien à rétablir" (tadidy-redo)))
      (tadidy--done (tadidy-test--node-of "Lire RFC"))
      (let ((done (tadidy-test--read file)))
        (tadidy-undo)
        (should (equal original (tadidy-test--read file)))
        (should (= 1 (length tadidy--redo-steps)))
        ;; Redo: the entry is done again, and the toast can undo it.
        (should (equal "Rétabli : Fait : Lire RFC" (tadidy-redo)))
        (should (equal "Rétabli : Fait : Lire RFC" (tadidy-test--toast)))
        (should (equal "Annuler" (plist-get rary-toast--props :action)))
        (should (equal done (tadidy-test--read file)))
        (should (plist-get (tadidy--item (tadidy-test--node-of "Lire RFC")) :done))
        (should-not tadidy--redo-steps)
        (should (= 1 (length tadidy--undo-steps)))
        ;; Undo and redo again, two times.
        (dotimes (_ 2)
          (tadidy-undo)
          (should (equal original (tadidy-test--read file)))
          (tadidy-redo)
          (should (equal done (tadidy-test--read file))))))))

(ert-deftest tadidy-lot-f-test-redo-group ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (original (tadidy-test--read file)))
      (tadidy--grouped "Deux tailles"
                       (lambda ()
                         (tadidy--set-scale (tadidy-test--node-of "Lire RFC") 1.4)
                         (tadidy--set-scale (tadidy-test--node-of "Déjeuner") 0.8)))
      (let ((after (tadidy-test--read file)))
        (should (= 1 (length tadidy--undo-steps)))
        (tadidy-undo)
        (should (equal original (tadidy-test--read file)))
        (should (equal "Rétabli : Deux tailles" (tadidy-redo)))
        (should (equal after (tadidy-test--read file)))
        (should (equal 1.4 (tadidy-lot-f-test--scale "Lire RFC")))
        (should (equal 0.8 (tadidy-lot-f-test--scale "Déjeuner")))
        (tadidy-undo)
        (should (equal original (tadidy-test--read file)))))))

(ert-deftest tadidy-lot-f-test-redo-cleared ()
  (tadidy-test--with-game
    (let ((inhibit-message t))
      (tadidy--done (tadidy-test--node-of "Lire RFC"))
      (tadidy-undo)
      (should tadidy--redo-steps)
      ;; A new verb empties the redo stack.
      (tadidy--set-scale (tadidy-test--node-of "Déjeuner") 1.4)
      (should-not tadidy--redo-steps)
      (let ((before (tadidy-test--read file)))
        (should (equal "Rien à rétablir" (tadidy-redo)))
        (should (equal before (tadidy-test--read file)))))))

(ert-deftest tadidy-lot-f-test-redo-refused ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (archive (concat file "_archive")))
      ;; The entry changed after the undo: nothing changes.
      (tadidy--done (tadidy-test--node-of "Lire RFC"))
      (tadidy-undo)
      (with-current-buffer (find-buffer-visiting file)
        (goto-char (point-min))
        (search-forward "TODO Lire RFC")
        (insert " (relu)")
        (save-buffer))
      (let ((before (tadidy-test--read file)))
        (should (equal "Impossible de rétablir : l'entrée a changé depuis" (tadidy-redo)))
        (should (equal before (tadidy-test--read file)))
        (should-not (plist-get rary-toast--props :action)))
      ;; An archive changes the archive file too: no redo.
      (unwind-protect
          (progn
            (tadidy--archive (tadidy-test--node-of "Déjeuner"))
            (tadidy-undo)
            (let ((before (tadidy-test--read file)))
              (should (equal "Impossible de rétablir « Archivé : Déjeuner » : l'action change aussi un fichier hors de l'entrée"
                             (tadidy-redo)))
              (should (equal before (tadidy-test--read file)))
              (should-not tadidy--redo-steps)))
        (when-let* ((buf (find-buffer-visiting archive)))
          (with-current-buffer buf (set-buffer-modified-p nil))
          (kill-buffer buf))))))

;;;; Toolbar

(ert-deftest tadidy-lot-f-test-toolbar ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (button (lambda (key)
                    (tadidy--update-toolbar)
                    (seq-find (lambda (b) (eq key (plist-get b :key))) tadidy--toolbar-shown))))
      ;; The two buttons come first, then a separator.
      (should (equal '(undo redo nil) (mapcar (lambda (b) (plist-get b :key))
                                              (seq-take tadidy--toolbar-shown 3))))
      (should (eq 'off (plist-get (funcall button 'undo) :state)))
      (should (equal "Rien à annuler" (plist-get (funcall button 'undo) :tip)))
      (should (eq 'off (plist-get (funcall button 'redo) :state)))
      (should (equal "Rien à rétablir" (plist-get (funcall button 'redo) :tip)))
      (tadidy--done (tadidy-test--node-of "Lire RFC"))
      (should (eq 'normal (plist-get (funcall button 'undo) :state)))
      (should (equal "Annuler : Fait : Lire RFC (C-/)" (plist-get (funcall button 'undo) :tip)))
      (tadidy--toolbar-click 'undo)
      (should-not (plist-get (tadidy--item (tadidy-test--node-of "Lire RFC")) :done))
      (should (eq 'off (plist-get (funcall button 'undo) :state)))
      (should (equal "Rétablir : Fait : Lire RFC (C-?)" (plist-get (funcall button 'redo) :tip)))
      (tadidy--toolbar-click 'redo)
      (should (plist-get (tadidy--item (tadidy-test--node-of "Lire RFC")) :done))
      (should (eq 'off (plist-get (funcall button 'redo) :state))))))

;;;; Rouvrir

(ert-deftest tadidy-lot-f-test-reopen ()
  (tadidy-test--with-game
    (let ((inhibit-message t))
      ;; The file has its own keywords, and the entry a line CLOSED.
      (with-current-buffer (find-file-noselect file)
        (goto-char (point-min))
        (insert "#+TODO: NEXT TODO | DONE\n")
        (search-forward "* DONE Rapport\n")
        (insert "CLOSED: [2026-10-08 Thu 17:00] ")
        (save-buffer)
        (org-mode-restart))
      (tadidy--build t)
      (let ((original (tadidy-test--read file)))
        (should (string-search "CLOSED:" original))
        (tadidy--done (tadidy-test--node-of "Rapport"))
        (should (equal "Rouvert : Rapport" (tadidy-test--toast)))
        (should (equal "Annuler" (plist-get rary-toast--props :action)))
        (should (string-match-p "^\\* NEXT Rapport\nSCHEDULED: <2026-10-08 [^>]+>\n" (tadidy-test--read file)))
        (should-not (string-search "CLOSED:" (tadidy-test--read file)))
        (should-not (plist-get (tadidy--item (tadidy-test--node-of "Rapport")) :done))
        ;; One undo step puts it back.
        (should (= 1 (length tadidy--undo-steps)))
        (tadidy-undo)
        (should (equal original (tadidy-test--read file)))))))

(ert-deftest tadidy-lot-f-test-reopen-default ()
  (tadidy-test--with-game
    (let ((inhibit-message t))
      ;; The key t on a done entry opens it again: TODO by default.
      (let ((tadidy--quiet t))
        (rary-select (list (tadidy-test--node-of "Rapport"))))
      (should (eq 'tadidy-done (key-binding "t")))
      (call-interactively (key-binding "t"))
      (should (string-search "\n* TODO Rapport\n" (tadidy-test--read file)))
      (should (equal "Rouvert : Rapport" (tadidy-test--toast))))))

(ert-deftest tadidy-lot-f-test-reopen-buttons ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (shown nil))
      (cl-letf (((symbol-function 'tadidy--show-popover)
                 (lambda (_id _title _subtitle _accent buttons) (setq shown buttons))))
        ;; The popover: Rouvrir for a done entry, Fait for an open one.
        (tadidy--popover (tadidy-test--node-of "Rapport"))
        (let ((done (assq 'done shown)))
          (should (equal (tadidy-asset-file 'icon-reopen) (nth 1 done)))
          (should (string-prefix-p "Rouvrir (t)" (nth 2 done))))
        (tadidy--popover (tadidy-test--node-of "Lire RFC"))
        (let ((done (assq 'done shown)))
          (should (equal (tadidy-asset-file 'icon-done) (nth 1 done)))
          (should (string-prefix-p "Fait (t)" (nth 2 done)))))
      ;; The menu: the line Rouvrir in place of Fait.
      (tadidy--menu (list 'node (tadidy-test--node-of "Rapport") 'body) 0 0)
      (should (tadidy-test--option 'do "Rouvrir"))
      (should-not (plist-get (tadidy-test--option 'do "Rouvrir") :disabled))
      (should-not (tadidy-test--option 'do "Fait"))
      (rary-hide-panel)
      (tadidy--menu (list 'node (tadidy-test--node-of "Lire RFC") 'body) 0 0)
      (should (tadidy-test--option 'do "Fait"))
      (should-not (tadidy-test--option 'do "Rouvrir"))
      (rary-hide-panel)
      ;; The line Rouvrir opens the entry again.
      (tadidy-test--act "Rapport" 'done)
      (should (string-search "\n* TODO Rapport\n" (tadidy-test--read file)))
      (should (equal "Rouvert : Rapport" (tadidy-test--toast))))))

;;; tadidy-lot-f-test.el ends here
