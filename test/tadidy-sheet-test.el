;;; tadidy-sheet-test.el --- Tests of the sheet of an entry and of the image library  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the sheet of an entry (`tadidy--sheet'): the values that
;; it reads, the save of each field in Org for a SCHEDULED task and for
;; an appointment with a plain timestamp, the save with no change, the
;; single undo step, the errors and the button Fait.  Also the panel of
;; the image library (`tadidy-images').  Run with "make test", after
;; test/tadidy-test.el and test/tadidy-add-test.el: the tests use their
;; macros and helpers on the fixture.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defun tadidy-sheet-test--open (title &optional focus)
  "Show the sheet of the item TITLE, with FOCUS, and return its node ID."
  (let ((id (tadidy-test--node-of title)))
    (tadidy--sheet id focus)
    id))

(defun tadidy-sheet-test--value (key)
  "Return the value of the item KEY of the panel that shows."
  (alist-get key (rary-panel-values)))

(defun tadidy-sheet-test--click (key &rest values)
  "Give the panel VALUES (KEY VALUE ...), then click its body button KEY.
The panel stays, as for a button of a buttons item."
  (apply #'tadidy-test--set values)
  (funcall rary-panel--callback key (rary-panel-values)))

(defun tadidy-sheet-test--text (n)
  "Return the text of the text item N of the section Quand of the panel."
  (plist-get (nth n (plist-get (seq-find (lambda (s) (equal "Quand" (plist-get s :label)))
                                         (plist-get (rary-panel) :sections))
                               :items))
             :text))

(defmacro tadidy-sheet-test--no-minibuffer (&rest body)
  "Run BODY with an error for each question in the minibuffer."
  (declare (indent 0))
  `(cl-letf (((symbol-function 'completing-read) (lambda (&rest _) (error "No completing-read")))
             ((symbol-function 'read-string) (lambda (&rest _) (error "No read-string")))
             ((symbol-function 'y-or-n-p) (lambda (&rest _) (error "No y-or-n-p"))))
     ,@body))

;;;; Open

(ert-deftest tadidy-sheet-test-open ()
  (tadidy-test--with-game
    (let ((inhibit-message t))
      ;; RET, the double click, Ouvrir of the popover and of the menu: the sheet.
      (dolist (open (list (lambda (id) (let ((tadidy--quiet t)) (rary-select (list id))) (rary-activate))
                          (lambda (id) (run-hook-with-args 'rary-popover-functions id 'open))
                          (lambda (id) (tadidy-test--act "Appeler Rado" 'open) id)))
        (let ((id (tadidy-test--node-of "Appeler Rado")))
          (funcall open id)
          (should (equal id (plist-get (rary-panel) :anchor)))
          (should (equal "Appeler Rado" (plist-get (rary-panel) :title)))
          (rary-hide-panel)))
      ;; A panel hides the popover, and the hover shows none behind it.
      (let ((id (tadidy-test--node-of "Appeler Rado"))
            (hover (lambda (hit) (run-hook-with-args 'rary-hover-functions hit 1.0 1.0))))
        (funcall hover (list 'node id 'body))
        (should (equal id (rary-popover)))
        (tadidy--sheet id)
        (should-not (rary-popover))
        (funcall hover (list 'node (tadidy-test--node-of "Lire RFC") 'body))
        (should-not (rary-popover))
        (rary-hide-panel)
        (funcall hover (list 'node id 'body))
        (should (equal id (rary-popover)))
        (tadidy-help)
        (should-not (rary-popover))
        (rary-hide-panel))
      ;; The values of Org.
      (tadidy-sheet-test--open "Appeler Rado")
      ;; Two columns; Gérer mes images… is last at the right.
      (should (equal '(("Titre" nil) ("Quand" nil) ("Durée" nil) ("Lieu" nil) ("Priorité" nil)
                       ("Étiquettes" nil) ("Dessin" 2) ("Taille" 2) ("Marque" 2) (nil 2))
                     (mapcar (lambda (s) (list (plist-get s :label) (plist-get s :column)))
                             (plist-get (rary-panel) :sections))))
      (should (plist-get (rary-panel) :columns))
      (should (equal '((title . "Appeler Rado") (time . "09:00") (duration . none) (location . "")
                       (priority . none) (tags . "") (drawing . current) (size . 1.0) (mark . none))
                     (mapcar (lambda (k) (cons k (tadidy-sheet-test--value k)))
                             '(title time duration location priority tags drawing size mark))))
      (should (equal "Jeudi 8 octobre · 09:00" (tadidy-sheet-test--text 0)))
      (should (equal '("15 min" "30 min" "1 h" "2 h" "Aucune") (tadidy-test--labels 'duration)))
      (should (equal '(done raw back save) (mapcar (lambda (b) (plist-get b :key)) (plist-get (rary-panel) :buttons))))
      ;; The tiles of the drawings: in colors, the drawing of now first.
      (should (string-match-p "assets/phone\\(-dark\\)?\\.svg\\'"
                              (plist-get (tadidy-test--option 'drawing "Actuel") :image)))
      (should (equal "Par défaut" (car (last (tadidy-test--labels 'drawing)))))
      ;; A library of 16 images: 30 tiles at most, Par défaut last.
      (rary-hide-panel)
      (make-directory tadidy-image-library t)
      (dotimes (i 16)
        (tadidy-add-test--svg tadidy-image-library (format "img-%02d.svg" i) 10 10))
      (tadidy-sheet-test--open "Appeler Rado")
      (should (= tadidy--sheet-tiles (length (tadidy-test--labels 'drawing))))
      (should (equal "img-12" (car (last (tadidy-test--labels 'drawing) 2))))
      (should (equal "Par défaut" (car (last (tadidy-test--labels 'drawing)))))
      (rary-hide-panel)
      ;; A duration, a priority, the tags, a done entry.
      (tadidy-sheet-test--open "Migration DB")
      (should (equal 120 (tadidy-sheet-test--value 'duration)))
      (should (equal "Jeudi 8 octobre · 10:00-12:00" (tadidy-sheet-test--text 0)))
      (tadidy-sheet-test--open "Envoyer devis client")
      (should (equal ?A (tadidy-sheet-test--value 'priority)))
      (should (equal "" (tadidy-sheet-test--value 'time)))
      (should (equal "Jeudi 8 octobre · sans heure" (tadidy-sheet-test--text 0)))
      (tadidy-sheet-test--open "MEETING with Zoé")
      (should (equal "MEETING" (tadidy-sheet-test--value 'tags)))
      (should (equal '("15 min" "30 min" "1 h" "2 h" "Aucune") (tadidy-test--labels 'duration)))
      (tadidy-sheet-test--open "Rapport")
      (should (equal '(raw back save) (mapcar (lambda (b) (plist-get b :key)) (plist-get (rary-panel) :buttons))))
      ;; An entry that Tadidy cannot move: no field Heure and no Durée.
      (cl-letf (((symbol-function 'tadidy--refusal) (lambda (_) "Date calculée par une expression")))
        (tadidy-sheet-test--open "Lire RFC"))
      (should-not (tadidy-test--item 'time))
      (should-not (tadidy-test--item 'duration))
      (should (equal "Date calculée par une expression" (tadidy-sheet-test--text 1)))
      (rary-hide-panel)
      ;; The week view keeps RET: it opens the day.
      (tadidy-week)
      (should (eq 'tadidy-week-open-day (key-binding (kbd "RET")))))))

;;;; Save

(ert-deftest tadidy-sheet-test-save-scheduled ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (original (tadidy-test--read file)))
      (tadidy-sheet-test--no-minibuffer
        ;; Changer la date… keeps the values of the sheet.
        (tadidy-sheet-test--open "Appeler Rado")
        (tadidy-sheet-test--click 'date 'title "Appeler Rado et Hery")
        (should (equal "Date de « Appeler Rado »" (plist-get (rary-panel) :title)))
        (tadidy-test--press 'ok 'text "2026-10-09")
        (should (equal "Appeler Rado" (plist-get (rary-panel) :title)))
        (should (equal "Appeler Rado et Hery" (tadidy-sheet-test--value 'title)))
        (should (equal "Vendredi 9 octobre · 09:00" (tadidy-sheet-test--text 0)))
        ;; A cancel of the date panel shows the sheet again too.
        (tadidy-sheet-test--click 'date)
        (tadidy-test--press 'cancel)
        (should (equal "Appeler Rado et Hery" (tadidy-sheet-test--value 'title)))
        (should (equal "Vendredi 9 octobre · 09:00" (tadidy-sheet-test--text 0)))
        ;; Save: all the fields in one write.
        (tadidy-test--press 'save 'time "14:30" 'duration 30 'location "Bureau 2" 'priority ?C
                            'tags "appel  travail" 'drawing (assoc "Appel" tadidy--kinds)
                            'size 1.4 'mark 'star))
      (should (string-match-p
               (concat "^\\* TODO \\[#C\\] Appeler Rado et Hery +:appel:travail:\n"
                       "SCHEDULED: <2026-10-09 [^ >]+ 14:30-15:00>\n"
                       ":PROPERTIES:\n:PERSON: +Rado\n:LOCATION: +Bureau 2\n:TADIDY_ASSET: +phone\n"
                       ":TADIDY_SCALE: +1.4\n:TADIDY_MARK: +star\n:END:\n")
               (tadidy-test--read file)))
      (should (equal "Fiche enregistrée : Appeler Rado et Hery" (tadidy-test--toast)))
      (should (equal "Annuler" (plist-get rary-toast--props :action)))
      ;; One undo step puts all back.
      (should (= 1 (length tadidy--undo-steps)))
      (tadidy-undo)
      (should (equal "Annulé : Fiche enregistrée : Appeler Rado et Hery" (tadidy-test--toast)))
      (should (equal original (tadidy-test--read file)))
      (should (= 540 (plist-get (tadidy--item (tadidy-test--node-of "Appeler Rado")) :start)))
      ;; Back to the values of Org: no time, no priority, no duration.
      (tadidy-sheet-test--open "Migration DB")
      (tadidy-test--press 'save 'time "" 'priority 'none)
      (should (string-match-p "^\\* TODO Migration DB\nSCHEDULED: <2026-10-08 [^ >]+>\n" (tadidy-test--read file)))
      (tadidy-sheet-test--open "Envoyer devis client")
      (tadidy-test--press 'save 'priority 'none 'time "8h05" 'duration 15)
      (should (string-match-p "^\\* TODO Envoyer devis client\nSCHEDULED: <2026-10-08 [^ >]+ 08:05-08:20>\n"
                              (tadidy-test--read file))))))

(ert-deftest tadidy-sheet-test-save-timestamp ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (original (tadidy-test--read file)))
      ;; An appointment keeps its plain timestamp: no SCHEDULED line.
      (tadidy-sheet-test--open "Déjeuner")
      (tadidy-test--press 'save 'title "Déjeuner avec Hery" 'time "12:30" 'duration 60
                          'priority ?A 'tags "repas" 'location "Cantine")
      (should (string-match-p (concat "^\\* \\[#A\\] Déjeuner avec Hery +:repas:\n"
                                      ":PROPERTIES:\n:LOCATION: +Cantine\n:END:\n"
                                      "<2026-10-08 [^ >]+ 12:30-13:30>\n")
                              (tadidy-test--read file)))
      (should-not (string-search "SCHEDULED: <2026-10-08 Thu 12:30" (tadidy-test--read file)))
      ;; A new date goes in the timestamp too.
      (tadidy-sheet-test--open "Déjeuner avec Hery")
      (tadidy-sheet-test--click 'date)
      (tadidy-test--press 'ok 'text "2026-10-10")
      (tadidy-test--press 'save)
      (should (string-match-p "^\\* \\[#A\\] Déjeuner avec Hery +:repas:\n:PROPERTIES:\n:LOCATION: +Cantine\n:END:\n<2026-10-10 [^ >]+ 12:30-13:30>\n"
                              (tadidy-test--read file)))
      (should (= 2 (length tadidy--undo-steps)))
      (tadidy-undo)
      (tadidy-undo)
      (should (equal original (tadidy-test--read file))))))

(ert-deftest tadidy-sheet-test-no-change ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (original (tadidy-test--read file)))
      ;; Save with no change, or only spaces: nothing is written.
      (dolist (values '(() (title " Lire RFC " tags " " location "  ")))
        (tadidy-sheet-test--open "Lire RFC")
        (apply #'tadidy-test--press 'save values)
        (should (equal original (tadidy-test--read file)))
        (should-not (buffer-modified-p (find-buffer-visiting file)))
        (should-not tadidy--undo-steps)
        (should-not (tadidy-test--toast)))
      ;; Annuler and Escape write nothing.
      (dolist (action '(back cancel))
        (tadidy-sheet-test--open "Lire RFC")
        (tadidy-test--press action 'title "Autre titre")
        (should (equal original (tadidy-test--read file))))
      ;; Bad values: the sheet shows again with the errors, nothing is written.
      (tadidy-sheet-test--open "Lire RFC")
      (tadidy-test--press 'save 'title "  " 'time "25:00" 'tags "ok a-b")
      (should (equal "Écrivez un titre" (plist-get (tadidy-test--item 'title) :error)))
      (should (string-prefix-p "Écrivez l'heure en HH:MM" (plist-get (tadidy-test--item 'time) :error)))
      (should (string-prefix-p "Étiquette invalide : a-b" (plist-get (tadidy-test--item 'tags) :error)))
      (should (eq 'title (plist-get (rary-panel) :focus)))
      (should (equal "25:00" (tadidy-sheet-test--value 'time)))
      (should (equal original (tadidy-test--read file)))
      (rary-hide-panel))))

(ert-deftest tadidy-sheet-test-done-and-raw ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (original (tadidy-test--read file)))
      ;; Fait: the changes and the done state in one undo step.
      (tadidy-sheet-test--open "Lire RFC")
      (tadidy-test--press 'done 'mark 'heart)
      (should (string-match-p "^\\* DONE Lire RFC\n" (tadidy-test--read file)))
      (should (string-search ":TADIDY_MARK: heart" (tadidy-test--read file)))
      (should (equal "Fait : Lire RFC" (tadidy-test--toast)))
      (should (= 1 (length tadidy--undo-steps)))
      (tadidy-undo)
      (should (equal original (tadidy-test--read file)))
      ;; Org brut: the editor of rary on the entry.
      (tadidy-sheet-test--open "Lire RFC")
      (tadidy-test--press 'raw)
      (let ((editor (window-buffer (selected-window))))
        (should (buffer-local-value 'rary-text-edit-mode editor))
        (should (string-prefix-p "* TODO Lire RFC" (with-current-buffer editor (buffer-string))))
        (with-current-buffer editor
          (rary-text-edit-abort))))))

;;;; Image library

(ert-deftest tadidy-sheet-test-library ()
  (tadidy-test--with-game
    (let* ((inhibit-message t)
           (lib (lambda (name) (expand-file-name name tadidy-image-library)))
           (chat (progn (make-directory tadidy-image-library t)
                        (tadidy-add-test--svg tadidy-image-library "chat.svg" 300 100)))
           (plante (tadidy-add-test--svg tadidy-image-library "plante.svg" 100 100))
           (asset (lambda () (plist-get (tadidy--item (tadidy-test--node-of "Lire RFC")) :asset))))
      (tadidy-add-test--draw "Lire RFC" (list 'image chat))
      (setq tadidy--undo-steps nil)
      (tadidy-sheet-test--no-minibuffer
        ;; The list: a thumbnail and the count of the entries.
        (tadidy-images)
        (should (equal "Mes images" (plist-get (rary-panel) :title)))
        (should (equal '("chat.svg" "plante.svg") (tadidy-test--labels 'pick)))
        (should (equal "1 entrée l'utilise" (plist-get (tadidy-test--option 'pick "chat.svg") :detail)))
        (should (equal "Aucune entrée ne l'utilise" (plist-get (tadidy-test--option 'pick "plante.svg") :detail)))
        (should (equal chat (plist-get (tadidy-test--option 'pick "chat.svg") :image)))
        (should (eq 'pick (plist-get (tadidy-test--item 'search) :list)))
        (should (equal "chat" (tadidy-sheet-test--value 'name)))
        ;; The search filters the list; the selected image gives its name.
        (tadidy-test--set 'search "PLA")
        (should (equal '("plante.svg") (tadidy-test--labels 'pick)))
        (should (equal "plante" (tadidy-sheet-test--value 'name)))
        (tadidy-test--set 'search "xyz")
        (should-not (tadidy-test--item 'pick))
        (tadidy-test--set 'search "")
        (tadidy-test--set 'pick chat)
        ;; Rename: an empty name and a name of the library are refused.
        (tadidy-sheet-test--click 'rename 'name " ")
        (should (equal "Écrivez un nom" (plist-get (tadidy-test--item 'name) :error)))
        (tadidy-sheet-test--click 'rename 'name "plante")
        (should (equal "La bibliothèque a déjà « plante.svg »" (plist-get (tadidy-test--item 'name) :error)))
        (should (file-exists-p chat))
        ;; A good name: the file and the entries get it.
        (tadidy-sheet-test--click 'rename 'name "chat gris")
        (should-not (file-exists-p chat))
        (should (string-search (concat ":TADIDY_IMAGE: " (abbreviate-file-name (funcall lib "chat gris.svg")))
                               (tadidy-test--read file)))
        (should (equal (funcall lib "chat gris.svg") (funcall asset)))
        ;; No toast over the panel: a line of the panel gives the result.
        (should-not (tadidy-test--toast))
        (should (equal "Image renommée en « chat gris.svg »" (tadidy-sheet-test--notice)))
        (should (equal "chat gris" (tadidy-sheet-test--value 'name)))
        (should-not (plist-get (tadidy-test--item 'name) :error))
        ;; Remove an image that no entry uses: at once, with Annuler.
        (tadidy-sheet-test--click 'remove 'pick plante)
        (should-not (file-exists-p plante))
        (should (equal '("chat gris.svg") (tadidy-test--labels 'pick)))
        (should (equal "Image « plante.svg » retirée" (tadidy-sheet-test--notice)))
        (should (tadidy-sheet-test--button 'undo))
        (tadidy-sheet-test--click 'undo)
        (should (file-exists-p plante))
        (should (equal "Annulé : Image « plante.svg » retirée" (tadidy-sheet-test--notice)))
        (should-not (tadidy-sheet-test--button 'undo))
        ;; With no panel: a toast with Annuler.
        (rary-hide-panel)
        (tadidy--remove-image plante)
        (should (equal "Image « plante.svg » retirée" (tadidy-test--toast)))
        (should (equal "Annuler" (plist-get rary-toast--props :action)))
        (tadidy-undo)
        (should (file-exists-p plante))
        (should (equal "Annulé : Image « plante.svg » retirée" (tadidy-test--toast)))
        ;; Remove an image that an entry uses: the panel asks first.
        (tadidy-images)
        (tadidy-sheet-test--click 'remove 'pick (funcall lib "chat gris.svg"))
        (should (file-exists-p (funcall lib "chat gris.svg")))
        (should (string-prefix-p "1 entrée l'utilise" (tadidy-sheet-test--text-of-confirm)))
        (tadidy-sheet-test--click 'keep)
        (should (tadidy-test--item 'name))
        (tadidy-sheet-test--click 'remove)
        (tadidy-sheet-test--click 'remove-now)
        (should-not (file-exists-p (funcall lib "chat gris.svg")))
        (should (eq 'task (funcall asset)))
        (tadidy-undo)
        (should (file-exists-p (funcall lib "chat gris.svg")))
        (should (equal (funcall lib "chat gris.svg") (funcall asset)))
        ;; Ajouter…: read-file-name reads the file, the copy is selected.
        (let ((new (tadidy-add-test--svg dir "fleur.svg" 50 50)))
          (cl-letf (((symbol-function 'read-file-name) (lambda (&rest _) new)))
            (tadidy-sheet-test--click 'add)))
        (should (equal (funcall lib "fleur.svg") (tadidy-sheet-test--value 'pick)))
        (should (equal "Image « fleur.svg » ajoutée" (tadidy-sheet-test--notice)))
        (tadidy-test--press 'close)
        (should-not (rary-panel))
        ;; From the sheet: Gérer mes images…, then Fermer shows the sheet again.
        (tadidy-sheet-test--open "Appeler Rado")
        (tadidy-sheet-test--click 'images 'title "Appeler Rado vite")
        (should (equal "Mes images" (plist-get (rary-panel) :title)))
        (tadidy-test--press 'close)
        (should (equal "Appeler Rado vite" (tadidy-sheet-test--value 'title)))
        (should (eq 'drawing (plist-get (rary-panel) :focus)))
        (should (member "fleur" (tadidy-test--labels 'drawing)))
        (rary-hide-panel)))))

(defun tadidy-sheet-test--notice ()
  "Return the line of the result of the image library panel, or nil."
  (seq-some (lambda (i) (and (eq (plist-get i :type) 'text) (plist-get i :text)))
            (plist-get (seq-find (lambda (s) (equal "Image choisie" (plist-get s :label)))
                                 (plist-get (rary-panel) :sections))
                       :items)))

(defun tadidy-sheet-test--button (key)
  "Return the body button KEY of the panel, or nil."
  (seq-some (lambda (i) (seq-find (lambda (b) (eq key (plist-get b :key))) (plist-get i :buttons)))
            (tadidy-test--items)))

(defun tadidy-sheet-test--text-of-confirm ()
  "Return the text of the question of the image library panel."
  (seq-some (lambda (i) (and (eq (plist-get i :type) 'text) (plist-get i :text)))
            (plist-get (nth 1 (plist-get (rary-panel) :sections)) :items)))

(provide 'tadidy-sheet-test)
;;; tadidy-sheet-test.el ends here
