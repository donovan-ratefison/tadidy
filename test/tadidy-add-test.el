;;; tadidy-add-test.el --- Tests of the menus that add an entry or change its image  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the right click menus (add here, add this day, change
;; the image), of the properties TADIDY_ASSET and TADIDY_IMAGE, of the
;; current item after TAB, of the framing of the week view and of the
;; change from the week view to the game.  Run with "make test", after
;; test/tadidy-test.el: the tests use its macros on the fixture.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)
(require 'tadidy-month)

(defun tadidy-add-test--names (map)
  "Return the labels of the items of the keymap MAP, in order."
  (let (names)
    (map-keymap (lambda (_ v) (push (nth 1 v) names)) map)
    (nreverse names)))

(defun tadidy-add-test--sub (map key)
  "Return the keymap of the submenu KEY of the menu MAP."
  (nth 2 (alist-get key (cdr map))))

(defun tadidy-add-test--choose (map &rest keys)
  "Run the command of the item at the path KEYS in the menu MAP."
  (let ((item (alist-get (car (last keys))
                         (cdr (seq-reduce #'tadidy-add-test--sub (butlast keys) map)))))
    (call-interactively (nth 2 item))))

(defun tadidy-add-test--org (file)
  "Return the text of the buffer of FILE."
  (with-current-buffer (find-buffer-visiting file) (buffer-string)))

(defconst tadidy-add-test--kinds
  '("Tâche" "Rendez-vous" "Appel" "Courrier" "Rappel" "Repas" "Médecin" "Tâche lourde"
    "Habitude" "--" "Image personnelle…" "Gérer mes images…")
  "The items of the menu of the kinds.")

(defun tadidy-add-test--svg (dir name w h)
  "Write the SVG file NAME in DIR with a viewBox of W by H, and return its name."
  (let ((file (expand-file-name name dir)))
    (with-temp-file file
      (insert (format "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 %d %d\"><rect width=\"%d\" height=\"%d\"/></svg>"
                      w h w h)))
    file))

;;;; Menus

(defconst tadidy-add-test--panel-kinds
  '("Tâche" "Rendez-vous" "Appel" "Courrier" "Rappel" "Repas" "Médecin" "Tâche lourde")
  "The types of the creation panel.")

(ert-deftest tadidy-add-test-menu ()
  (tadidy-test--with-game
    (let ((inhibit-message t))
      ;; The ground at 10:30: the time of the point.
      (tadidy--menu nil (tadidy-time-x 630) -10 nil)
      (should (equal '("Ajouter ici (10:30)" "Actualiser" "Aujourd'hui" "Aller à une date…")
                     (tadidy-test--labels 'do)))
      (should-not (plist-get (rary-panel) :anchor))
      ;; Ajouter ici: the creation panel, with the kinds and the times.
      (tadidy-test--press 'run 'do 'add)
      (should (equal "Nouvelle entrée" (plist-get (rary-panel) :title)))
      (should (equal tadidy-add-test--panel-kinds (tadidy-test--labels 'kind)))
      (should (equal '("Sport" "Plantes" "Lecture" "Méditation" "Eau" "Journal" "Sommeil")
                     (tadidy-test--labels 'habit)))
      (should (equal '("Image personnelle…") (tadidy-test--labels 'image)))
      (should (equal '("Type" "Habitude" "Mes images" "Heure")
                     (delq nil (mapcar (lambda (sec) (plist-get sec :label)) (plist-get (rary-panel) :sections)))))
      ;; One choice for all the groups: a habit clears the type.
      (should (equal (assoc "Tâche" tadidy--kinds) (plist-get (tadidy-test--item 'kind) :value)))
      (tadidy-test--set 'habit (assoc "Sport" tadidy--habit-kinds))
      (should-not (plist-get (tadidy-test--item 'kind) :value))
      (should (equal (assoc "Sport" tadidy--habit-kinds) (plist-get (tadidy-test--item 'habit) :value)))
      (should (equal '("10:30" "11:00" "11:30" "Sans heure") (tadidy-test--labels 'when)))
      (should (eq 'title (plist-get (rary-panel) :focus)))
      ;; The switch of the library shows for an image of the user only.
      (should-not (tadidy-test--item 'keep))
      (tadidy-test--set 'image 'image)
      (should (tadidy-test--item 'keep))
      (should-not (plist-get (tadidy-test--item 'habit) :value))
      (rary-hide-panel)
      ;; The sky, a cloud, the routines: no time.
      (dolist (point (list (cons (tadidy-time-x 630) -300) (cons 100 -10)))
        (tadidy--menu nil (car point) (cdr point) nil)
        (should (equal "Ajouter ici (sans heure)" (car (tadidy-test--labels 'do))))
        (tadidy-test--press 'run 'do 'add)
        (should-not (tadidy-test--item 'when))
        (rary-hide-panel))
      ;; The menu of an item: next to it, with its actions, size and mark.
      (let ((id (tadidy-test--node-of "Lire RFC")))
        (tadidy--menu (list 'node id 'body) 0 0 nil)
        (should (equal id (plist-get (rary-panel) :anchor)))
        (should (equal '("Ouvrir" "Fait" "Replanifier…" "Changer l'image…" "Supprimer" "Archiver")
                       (tadidy-test--labels 'do)))
        (should (equal '("Petit" "Normal" "Grand" "Très grand") (tadidy-test--labels 'size)))
        (should (equal '("Étoile" "Important" "Cœur" "Urgent" "Aucune") (tadidy-test--labels 'mark)))
        (rary-hide-panel))
      ;; Changer l'image…: the menu of the kinds.
      (let ((image (tadidy-test--image-menu "Lire RFC")))
        (should (equal (append tadidy-add-test--kinds '("--" "Image par défaut"))
                       (tadidy-add-test--names image)))
        ;; Without a property, the default image is already there.
        (should-not (plist-get (nthcdr 3 (alist-get 'default (cdr image))) :enable))))))

(ert-deftest tadidy-add-test-create-kinds ()
  (tadidy-test--with-game
    (let ((inhibit-message nil)
          (templates (copy-tree org-capture-templates))
          (x (tadidy-time-x 630)))
      (pcase-dolist (`(,kind ,name ,text ,asset)
                     '(("Rendez-vous" "Point avec Hery"
                        "^\\* Point avec Hery :meeting:\nSCHEDULED: <2026-10-08 [^ >]+ 10:30>\n"
                        person)
                       ("Appel" "Joindre la banque"
                        "^\\* TODO Joindre la banque :appel:\nSCHEDULED: <2026-10-08 [^ >]+ 10:30>\n"
                        phone)
                       ("Courrier" "Répondre au client"
                        "^\\* TODO Répondre au client :mail:\n" mailbox)
                       ("Rappel" "Pharmacie" "^\\* Pharmacie :rappel:\n" panel)
                       ("Repas" "Pique-nique" "^\\* Pique-nique :restaurant:\n" restaurant)
                       ("Médecin" "Vaccin" "^\\* Vaccin :medecin:\n" clinic)
                       ("Tâche lourde" "Préparer le budget"
                        "^\\* TODO Préparer le budget\nSCHEDULED: <2026-10-08 [^ >]+ 10:30>\n:PROPERTIES:\n:TADIDY_ASSET: monster\n:END:\n"
                        monster)
                       ("Tâche" "100% du tri" "^\\* TODO 100% du tri\nSCHEDULED: <[^>]+>\n" task)
                       ("Sport" "Corde à sauter"
                        "^\\* TODO Corde à sauter\nSCHEDULED: <2026-10-08 [^ >]+ 10:30 \\.\\+1d>\n:PROPERTIES:\n:STYLE: habit\n:TADIDY_ASSET: habit-exercise\n:END:\n"
                        habit-exercise)))
        (tadidy-test--add x -10 name kind)
        (should (string-match-p text (tadidy-add-test--org file)))
        ;; The day draws again: the item has the asset of its kind.
        (let ((item (tadidy--item (tadidy-test--node-of name))))
          (should (eq asset (plist-get item :asset))))
        (should (equal (concat "Créée : " name) (tadidy-test--toast)))
        (should (string-search "Créée. Dans Org : M-x org-capture"
                               (with-current-buffer (messages-buffer) (buffer-string)))))
      (should (plist-get (tadidy--item (tadidy-test--node-of "Corde à sauter")) :habit))
      ;; The chips of the time: 30 minutes later, and no time.
      (tadidy-test--add x -10 "Plus tard" "Tâche" 'when 660)
      (should (string-match-p "^\\* TODO Plus tard\nSCHEDULED: <2026-10-08 [^ >]+ 11:00>\n"
                              (tadidy-add-test--org file)))
      (tadidy-test--add x -10 "Sans heure" "Tâche" 'when 'none)
      (should (string-match-p "^\\* TODO Sans heure\nSCHEDULED: <2026-10-08 [^ >:]+>\n"
                              (tadidy-add-test--org file)))
      ;; An empty title makes nothing: the panel shows again with an error.
      (let ((before (tadidy-add-test--org file)))
        (tadidy-test--add x -10 "  " "Tâche")
        (should (equal "Écrivez un titre" (plist-get (tadidy-test--item 'title) :error)))
        (should (equal before (tadidy-add-test--org file)))
        (rary-hide-panel))
      (should (equal templates org-capture-templates)))))

(ert-deftest tadidy-add-test-week-and-month ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (w (tadidy--day-width)))
      (tadidy-week)
      (tadidy--menu nil (+ w 1000) -100 nil)
      (should (equal "Ajouter ce jour-là…" (car (tadidy-test--labels 'do))))
      (should (= 1 (plist-get (gethash 1 tadidy--days) :total)))
      (tadidy-test--press 'run 'do 'add)
      ;; No time in the week view.
      (should-not (tadidy-test--item 'when))
      (tadidy-test--press 'create 'title "Banque" 'kind (assoc "Appel" tadidy--kinds))
      (should (string-match-p "^\\* TODO Banque :appel:\nSCHEDULED: <2026-10-09 [^ >:]+>\n"
                              (tadidy-add-test--org file)))
      ;; The week draws again.
      (should (eq 'open tadidy--week))
      (should (= 2 (plist-get (gethash 1 tadidy--days) :total)))
      ;; The month: a day has "Ajouter ce jour-là…".
      (with-current-buffer (tadidy-month tadidy-test--date)
        (unwind-protect
            (let ((abs (calendar-absolute-from-gregorian '(10 10 2026))))
              (tadidy-month--select abs)
              (tadidy-month-context-menu)
              (should (equal '("Ouvrir le jour" "Ajouter ce jour-là…" "Mois courant" "Aller à un mois…")
                             (tadidy-test--labels 'do)))
              (should (equal (format "d%d" abs) (plist-get (rary-panel) :anchor)))
              (tadidy-test--press 'run 'do 'add)
              (tadidy-test--press 'create 'title "Marché" 'kind (assoc "Repas" tadidy--kinds))
              (should (string-match-p "^\\* Marché :restaurant:\nSCHEDULED: <2026-10-10 [^ >:]+>\n"
                                      (tadidy-add-test--org file)))
              (should (derived-mode-p 'tadidy-month-mode))
              ;; The undo in the month deletes the new entry.
              (tadidy-undo)
              (should-not (string-search "Marché" (tadidy-add-test--org file))))
          (kill-buffer))))))

;;;; Properties

(ert-deftest tadidy-add-test-asset-priority ()
  (let ((dir (make-temp-file "tadidy-add-" t)))
    (unwind-protect
        (let ((wide (tadidy-add-test--svg dir "wide.svg" 200 100))
              (tall (tadidy-add-test--svg dir "tall.svg" 50 200))
              (png (expand-file-name "photo.png" dir)))
          (let ((coding-system-for-write 'no-conversion))
            (write-region (unibyte-string #x89 ?P ?N ?G ?\r ?\n #x1a ?\n 0 0 0 13 ?I ?H ?D ?R
                                          0 0 1 #x90 0 0 0 #xc8)
                          nil png))
          ;; The size fits in 120 x 80 and keeps the proportions.
          (should (equal '(120 . 60) (tadidy--image-size wide)))
          (should (equal '(20 . 80) (tadidy--image-size tall)))
          (should (equal '(120 . 60) (tadidy--image-size png)))
          (should (equal '(80 . 80) (tadidy--image-size (tadidy-add-test--svg dir "none.svg" 0 0))))
          ;; TADIDY_IMAGE, then TADIDY_ASSET, then the rules.
          (let ((e (list :title "Appeler Rado" :tags '("appel") :asset-name 'person :image wide)))
            (should (equal wide (tadidy-asset-for e)))
            (should (equal wide (tadidy-asset-file (tadidy-asset-for e) t)))
            (should (equal '(150 . 75) (tadidy--size wide t)))
            (should (equal wide (tadidy-asset-for (append '(:done t) e))))
            (should-not (tadidy-label e)))
          (should (eq 'person (tadidy-asset-for '(:title "Appeler Rado" :tags ("appel") :asset-name person))))
          (should (eq 'person-done (tadidy-asset-for '(:title "X" :asset-name person :done t))))
          ;; An unknown asset name gives the rules.
          (should (eq 'phone (tadidy-asset-for '(:title "Appeler Rado" :asset-name nothing))))
          ;; The day reads the properties, with the cache.
          (let ((file (expand-file-name "day.org" dir)))
            (with-temp-file file
              (insert "* TODO Photo\nSCHEDULED: <2026-10-08 Thu 09:00>\n:PROPERTIES:\n"
                      ":TADIDY_IMAGE: " (abbreviate-file-name tall) "\n:TADIDY_ASSET: phone\n:END:\n"
                      "* TODO Ailleurs\nSCHEDULED: <2026-10-08 Thu>\n:PROPERTIES:\n"
                      ":TADIDY_IMAGE: /nowhere.svg\n:TADIDY_ASSET: monster\n:END:\n"))
            (unwind-protect
                (let* ((entries (tadidy-day-entries tadidy-test--date (list file)))
                       (photo (tadidy-test--find "Photo" entries))
                       (other (tadidy-test--find "Ailleurs" entries)))
                  (should (equal tall (plist-get photo :image)))
                  (should (eq 'phone (plist-get photo :asset-name)))
                  (should (equal tall (tadidy-asset-for photo)))
                  ;; A missing image file: the asset of TADIDY_ASSET.
                  (should-not (plist-get other :image))
                  (should (eq 'monster (tadidy-asset-for other)))
                  (should (equal entries (tadidy-day-entries tadidy-test--date (list file))))
                  (with-current-buffer (find-buffer-visiting file)
                    (goto-char (point-min))
                    (org-entry-put nil "TADIDY_ASSET" "mailbox")
                    (org-entry-delete nil "TADIDY_IMAGE"))
                  (should (eq 'mailbox (tadidy-asset-for (tadidy-test--find
                                                           "Photo" (tadidy-day-entries tadidy-test--date
                                                                                       (list file)))))))
              (when-let* ((buf (find-buffer-visiting file)))
                (with-current-buffer buf (set-buffer-modified-p nil))
                (kill-buffer buf)))))
      (delete-directory dir t))))

(ert-deftest tadidy-add-test-own-image ()
  (tadidy-test--with-game
    (let* ((inhibit-message t)
           (image (tadidy-add-test--svg dir "chat.svg" 300 100)))
      ;; The switch of the library off: no copy, no question.
      (cl-letf (((symbol-function 'read-file-name) (lambda (&rest _) image))
                ((symbol-function 'y-or-n-p) (lambda (&rest _) (error "No question"))))
        (tadidy-test--add (tadidy-time-x 840) -10 "Nourrir le chat" "Image personnelle…" 'keep nil))
      (should (string-match-p (concat "^\\* TODO Nourrir le chat\nSCHEDULED: <2026-10-08 [^ >]+ 14:00>\n"
                                      ":PROPERTIES:\n:TADIDY_IMAGE: " (regexp-quote (abbreviate-file-name image))
                                      "\n:END:\n")
                              (tadidy-add-test--org file)))
      (let* ((id (tadidy-test--node-of "Nourrir le chat"))
             (node (rary-node id)))
        (should (equal image (rary-node-image node)))
        (should (= 120 (rary-node-w node)))
        (should (= 40 (rary-node-h node))))
      ;; Not an image: refused.
      (cl-letf (((symbol-function 'read-file-name) (lambda (&rest _) file)))
        (should-error (tadidy--read-image) :type 'user-error)))))

(ert-deftest tadidy-add-test-change-image ()
  (tadidy-test--with-game
    (let* ((inhibit-message t)
           (image (tadidy-add-test--svg dir "plante.svg" 100 100))
           (before (mapcar (lambda (k) (cons k (gethash k tadidy--days))) '(-1 1)))
           (menu (lambda () (tadidy-test--image-menu "Lire RFC")))
           (asset (lambda () (plist-get (tadidy--item (tadidy-test--node-of "Lire RFC")) :asset))))
      (should (eq 'task (funcall asset)))
      (let ((puts 0))
        (cl-letf* ((put (symbol-function 'org-entry-put))
                   ((symbol-function 'org-entry-put) (lambda (&rest args) (cl-incf puts) (apply put args))))
          (tadidy-add-test--choose (funcall menu) 'Appel))
        (should (= 1 puts)))
      (should (string-match-p "^\\* TODO Lire RFC\nSCHEDULED: <2026-10-08 Thu>\n:PROPERTIES:\n:TADIDY_ASSET: phone\n:END:"
                              (tadidy-test--read file)))
      (should (eq 'phone (funcall asset)))
      (should (string-match-p "assets/phone\\(-dark\\)?\\.svg" (rary-node-image (rary-node (tadidy-test--node-of "Lire RFC")))))
      ;; Only the day of the entry draws again.
      (dolist (b before)
        (should (eq (cdr b) (gethash (car b) tadidy--days))))
      (tadidy-test--check-ids)
      ;; An image of the user replaces the asset.
      (cl-letf (((symbol-function 'read-file-name) (lambda (&rest _) image))
                ((symbol-function 'y-or-n-p) #'ignore))
        (tadidy-add-test--choose (funcall menu) 'image))
      (let ((text (tadidy-test--read file)))
        (should (string-search (concat ":TADIDY_IMAGE: " (abbreviate-file-name image)) text))
        (should-not (string-search ":TADIDY_ASSET:" text)))
      (should (equal image (funcall asset)))
      ;; A habit kind, then the default image.
      (tadidy-add-test--choose (funcall menu) 'habit 'Lecture)
      (should (eq 'habit-reading (funcall asset)))
      (should (plist-get (nthcdr 3 (alist-get 'default (cdr (funcall menu)))) :enable))
      (tadidy-add-test--choose (funcall menu) 'default)
      (should-not (string-search ":TADIDY_" (tadidy-test--read file)))
      (should (eq 'task (funcall asset))))))

;;;; Image library

(ert-deftest tadidy-add-test-library ()
  (tadidy-test--with-game
    (let* ((inhibit-message t)
           (chat (tadidy-add-test--svg dir "chat.svg" 300 100))
           (chat-b (progn (make-directory (expand-file-name "b" dir))
                          (tadidy-add-test--svg (expand-file-name "b" dir) "chat.svg" 50 50)))
           (plante (tadidy-add-test--svg dir "plante.svg" 100 100))
           (lib (lambda (name) (expand-file-name name tadidy-image-library)))
           (prop (lambda (f) (concat ":TADIDY_IMAGE: " (abbreviate-file-name f))))
           (item-menu #'tadidy-test--image-menu)
           (asset (lambda (title) (plist-get (tadidy--item (tadidy-test--node-of title)) :asset)))
           (questions nil)
           (answer t)
           (strings nil))
      (cl-letf (((symbol-function 'y-or-n-p) (lambda (q) (push q questions) answer))
                ((symbol-function 'read-string) (lambda (&rest _) (pop strings))))
        ;; No library: no image in the menus, "Gérer mes images…" is off.
        (should-not (file-exists-p tadidy-image-library))
        (should-not (plist-get (nthcdr 3 (alist-get 'images (cdr (funcall item-menu "Lire RFC")))) :enable))
        (should-error (tadidy-images) :type 'user-error)
        ;; "Image personnelle…" with the switch on (the default): a copy in
        ;; the library, and no question.
        (cl-letf (((symbol-function 'read-file-name) (lambda (&rest _) chat)))
          (tadidy-test--add (tadidy-time-x 840) -10 "Nourrir le chat" "Image personnelle…"))
        (should-not questions)
        (should (file-exists-p (funcall lib "chat.svg")))
        (should (string-search (funcall prop (funcall lib "chat.svg")) (tadidy-test--read file)))
        (should (equal (funcall lib "chat.svg") (funcall asset "Nourrir le chat")))
        ;; The same name: chat-2.svg.  The change of the image asks too.
        (cl-letf (((symbol-function 'read-file-name) (lambda (&rest _) chat-b)))
          (tadidy-add-test--choose (funcall item-menu "Lire RFC") 'image))
        (should (equal '("Garder cette image dans votre bibliothèque ? ") questions))
        (should (file-exists-p (funcall lib "chat-2.svg")))
        (should (string-search (funcall prop (funcall lib "chat-2.svg")) (tadidy-test--read file)))
        ;; The answer no: no copy, the property names the file.
        (setq answer nil)
        (cl-letf (((symbol-function 'read-file-name) (lambda (&rest _) plante)))
          (tadidy-add-test--choose (funcall item-menu "Déjeuner") 'image))
        (should (equal (list (funcall lib "chat.svg") (funcall lib "chat-2.svg")) (tadidy--library-images)))
        (should (string-search (funcall prop plante) (tadidy-test--read file)))
        ;; A file of the library: no question, no copy.
        (setq questions nil)
        (should (equal (funcall lib "chat.svg") (tadidy--keep-image (funcall lib "chat.svg"))))
        (should (equal (funcall lib "chat.svg") (tadidy--copy-image (funcall lib "chat.svg"))))
        (should-not questions)
        ;; The menus list the images by name, before "Image personnelle…".
        (let ((names (append (butlast tadidy-add-test--kinds 2)
                             '("chat" "chat-2" "Image personnelle…" "Gérer mes images…"))))
          (should (equal (append names '("--" "Image par défaut"))
                         (tadidy-add-test--names (funcall item-menu "Appeler Rado"))))
          (tadidy--add-panel 840)
          (should (equal '("chat" "chat-2" "Image personnelle…") (tadidy-test--labels 'image)))
          (rary-hide-panel))
        ;; A choice uses the image at once: no file to read, no question.
        (cl-letf (((symbol-function 'read-file-name) (lambda (&rest _) (error "No read"))))
          (tadidy-add-test--choose (funcall item-menu "Appeler Rado") (intern (concat "image:" (funcall lib "chat-2.svg"))))
          (tadidy-test--add (tadidy-time-x 900) -10 "Caresser le chat" "chat"))
        (should-not questions)
        (should (equal (funcall lib "chat-2.svg") (funcall asset "Appeler Rado")))
        (should (string-match-p (concat "^\\* TODO Caresser le chat\nSCHEDULED: <2026-10-08 [^ >]+ 15:00>\n:PROPERTIES:\n"
                                        (regexp-quote (funcall prop (funcall lib "chat.svg"))))
                                (tadidy-test--read file)))
        ;; "Gérer mes images…": rename.  The entries get the new name.
        (should (plist-get (nthcdr 3 (alist-get 'images (cdr (funcall item-menu "Lire RFC")))) :enable))
        (let ((choices (list "chat-2.svg" "Renommer")))
          (cl-letf (((symbol-function 'completing-read) (lambda (&rest _) (pop choices))))
            (setq strings (list "chat gris"))
            (tadidy-images)))
        (should-not (file-exists-p (funcall lib "chat-2.svg")))
        (should (file-exists-p (funcall lib "chat gris.svg")))
        (let ((text (tadidy-test--read file)))
          (should (= 2 (cl-count-if (lambda (line) (equal line (funcall prop (funcall lib "chat gris.svg"))))
                                    (split-string text "\n"))))
          (should-not (string-search "chat-2" text)))
        (should (equal (funcall lib "chat gris.svg") (funcall asset "Lire RFC")))
        ;; A name of the library: refused.
        (let ((choices (list "chat gris.svg" "Renommer")))
          (cl-letf (((symbol-function 'completing-read) (lambda (&rest _) (pop choices))))
            (setq strings (list "chat"))
            (should-error (tadidy-images) :type 'user-error)))
        ;; Remove: the question gives the count of the entries.
        (setq answer t questions nil)
        (let ((choices (list "chat.svg" "Retirer de la bibliothèque")))
          (cl-letf (((symbol-function 'completing-read) (lambda (&rest _) (pop choices))))
            (tadidy-images)))
        (should (string-search "2 entrées de vos fichiers d'agenda l'utilisent encore" (car questions)))
        (should-not (file-exists-p (funcall lib "chat.svg")))
        ;; The entries get their default image.
        (should (eq 'task (funcall asset "Nourrir le chat")))
        (should (eq 'task (funcall asset "Caresser le chat")))
        (should (equal (list (funcall lib "chat gris.svg")) (tadidy--library-images)))
        ;; The answer no: the image stays.
        (setq answer nil questions nil)
        (let ((choices (list "chat gris.svg" "Retirer de la bibliothèque")))
          (cl-letf (((symbol-function 'completing-read) (lambda (&rest _) (pop choices))))
            (tadidy-images)))
        (should (string-search "2 entrées" (car questions)))
        (should (file-exists-p (funcall lib "chat gris.svg")))))))

;;;; Current item, week view

(ert-deftest tadidy-add-test-tab-keeps-target ()
  (tadidy-test--with-game
    (let* ((inhibit-message t)
           (rado (tadidy-test--node-of "Appeler Rado"))
           (lunch (tadidy-test--node-of "Déjeuner")))
      (tadidy--go rado)
      (should (equal rado tadidy--at))
      (should tadidy--pinned)
      ;; A neighbor nearer than the goal: the goal stays the current item.
      (let ((px (tadidy-motion-state-x tadidy--body))
            (it (tadidy--item lunch)))
        (plist-put it :x (- px (/ (plist-get it :w) 2.0)))
        (plist-put it :y (- (plist-get it :h))))
      (should (equal lunch (tadidy--near-item)))
      (tadidy--motion-update nil 0.0)
      (should (equal rado tadidy--at))
      (should (equal rado (plist-get tadidy--reacting :id)))
      (should (equal (list rado) (rary-selected-nodes)))
      ;; A key of the player ends it: the rule of the nearest item.
      (let ((tadidy--intent-function (lambda () '(right))))
        (tadidy--input 0.0))
      (should-not tadidy--pinned)
      (tadidy--motion-update nil 0.0)
      (should (equal lunch tadidy--at)))))

(ert-deftest tadidy-add-test-week-framing ()
  (tadidy-test--with-game
    (let ((inhibit-message t))
      ;; Two more appointments: day 0 has 6 images, in 3 rows.
      (with-current-buffer (find-buffer-visiting file)
        (goto-char (point-max))
        (insert "\n* Visite du chantier\n<2026-10-08 Thu 14:00>\n* Café avec Lova\n<2026-10-08 Thu 16:30>\n")
        (save-buffer))
      (tadidy-week)
      (let* ((ids (mapcan (lambda (k) (copy-sequence (plist-get (gethash k tadidy--days) :ids)))
                          (tadidy--loaded)))
             (nodes (mapcar #'rary-node ids))
             (top (apply #'min (mapcar #'rary-node-y nodes)))
             (bottom (apply #'max (mapcar (lambda (n) (+ (rary-node-y n) (rary-node-h n))) nodes))))
        (should (= 6 (seq-count (lambda (id) (string-match-p "\\`d0:w[0-9]" id)) ids)))
        (should (= 0 bottom))
        ;; In windows of 1600 x 960 and 1920 x 1040 pixels.
        (dolist (size '((1600 . 960) (1920 . 1040)))
          (pcase-let ((`(,_ ,y ,_ ,height)
                       (cl-letf (((symbol-function 'window-body-width) (lambda (&rest _) (car size)))
                                 ((symbol-function 'window-body-height) (lambda (&rest _) (cdr size))))
                         (tadidy--week-view-of))))
            (should (>= (/ (- bottom top) height) 0.4))
            (should (< y top))
            (should (> (+ y height) 0))))
        ;; The label just above the images, the weather just above the label.
        (let* ((label (rary-node "d0:label"))
               (weather (rary-node "d0:weather"))
               (image-top (apply #'min (mapcar (lambda (id) (rary-node-y (rary-node id)))
                                               (seq-filter (lambda (id) (string-match-p "\\`d0:w[0-9]" id)) ids)))))
          (should (<= 0 (- image-top (+ (rary-node-y label) (rary-node-h label))) 400))
          (should (<= 0 (- (rary-node-y label) (+ (rary-node-y weather) (rary-node-h weather))) 100))
          ;; The labels of the week are on one line.
          (should (= (rary-node-y label) (rary-node-y (rary-node "d3:label")))))))))

(ert-deftest tadidy-add-test-week-switch ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (saved gc-cons-threshold))
      ;; A collection that the tests before made due does not count.
      (garbage-collect)
      (tadidy-week)
      (let ((gcs gcs-done)
            (start (float-time)))
        (tadidy-week-open-day)
        (let ((inhibit-message nil))
          (message "tadidy add: week to game %.1f ms (interpreted)" (* 1000 (- (float-time) start))))
        ;; No garbage collection in the change: it waits for the rest.
        (should (= gcs gcs-done)))
      (should-not tadidy--week)
      (should (= gc-cons-threshold (max saved tadidy--gc-threshold)))
      (tadidy--gc-at-rest (current-buffer))
      (should (= gc-cons-threshold saved)))))

(provide 'tadidy-add-test)
;;; tadidy-add-test.el ends here
