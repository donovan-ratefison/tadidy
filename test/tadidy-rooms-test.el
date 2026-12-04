;;; tadidy-rooms-test.el --- Tests of the places under the road  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the places: the stack of the places, the way in and the
;; way out with the place of the player, the breadcrumb, the manhole of
;; each day, the workshop of an entry (its floors, its check boxes, the
;; verbs and the undo), the sewer and its rooms, the live update and
;; the transition.  Run with "make test", after test/tadidy-test.el:
;; the tests use its macros on the fixture.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defconst tadidy-rooms-test--inner
  "- [ ] Prévenir l'équipe
- [X] Réserver le créneau
** TODO Sauvegarde
** DONE Schéma
** TODO Bascule
*** TODO Couper le trafic
"
  "Check boxes and subheadings added to the entry Migration DB of the fixture.")

(defmacro tadidy-rooms-test--with-game (&rest body)
  "Run BODY in the game of the fixture day, see `tadidy-test--with-game'.
The entry Migration DB of the copy has `tadidy-rooms-test--inner'.
`tadidy-rooms-directory' is the directory `rooms' of the copy, the
templates of the user are in the directory `templates' of the copy, and
the state file is in the copy.  There is no transition: see
`tadidy-rooms-test-transition'."
  (declare (indent 0))
  `(tadidy-test--with-game
     (let ((tadidy-rooms-directory (expand-file-name "rooms/" dir))
           (tadidy-room-templates-directory (expand-file-name "templates/" dir))
           (tadidy--state-file (expand-file-name "state.eld" dir))
           (tadidy--state-cache nil)
           (inhibit-message t))
       (cl-letf (((symbol-function 'rary-run-transition) nil))
         (with-current-buffer (find-buffer-visiting file)
           (goto-char (point-min))
           (search-forward ":Effort: 3:00\n:END:\n")
           (insert tadidy-rooms-test--inner)
           (save-buffer))
         (tadidy--build t)
         ,@body))))

(defun tadidy-rooms-test--item (title)
  "Return the node ID of the item TITLE, in the road or in the place."
  (seq-find (lambda (id) (equal title (plist-get (tadidy--item id) :title)))
            (hash-table-keys tadidy--nodes)))

(defun tadidy-rooms-test--stand (id)
  "Put the player on the ground just left of item ID, and make it the current item."
  (let ((it (tadidy--item id)))
    (tadidy-test--walk-to (- (plist-get it :x) 25))
    (setq tadidy--at (tadidy--near-item))
    (should (equal id tadidy--at))))

(defun tadidy-rooms-test--floors ()
  "Return the titles of the floors of the workshop, from the bottom up."
  (mapcar (lambda (it) (plist-get it :title))
          (sort (seq-filter (lambda (it) (plist-get it :floor)) (plist-get tadidy--place-layout :items))
                :key (lambda (it) (plist-get it :index)))))

(defun tadidy-rooms-test--org ()
  "Return the text of the Org buffer of the fixture copy."
  (with-current-buffer (find-buffer-visiting (car org-agenda-files))
    (buffer-substring-no-properties (point-min) (point-max))))

(defun tadidy-rooms-test--enter-workshop ()
  "Enter the workshop of Migration DB with the key down, from the road."
  (tadidy-rooms-test--stand (tadidy-rooms-test--item "Migration DB"))
  (tadidy-down)
  (should (eq 'workshop (plist-get (car tadidy--places) :kind))))

;;;; Manhole

(ert-deftest tadidy-rooms-test-manhole ()
  (tadidy-rooms-test--with-game
    ;; One manhole each loaded day, after the pen of the habits.
    (dolist (k (tadidy--loaded))
      (let ((it (tadidy--item (format "d%d:manhole" k))))
        (should it)
        (should (equal '(:kind sewer) (plist-get it :down)))
        (should-not (plist-get it :marker))
        (should (= 0 (+ (plist-get it :y) (plist-get it :h))))
        (should (= 132 (plist-get it :w)))))
    (let ((sport (tadidy--item (tadidy-rooms-test--item "Sport")))
          (manhole (tadidy--item "d0:manhole")))
      (should (> (plist-get manhole :x) (+ (plist-get sport :x) (plist-get sport :w) 20))))
    ;; Not an Org entry: the verbs refuse it, a drag puts it back.
    (setq tadidy--at "d0:manhole")
    (should-error (tadidy-done) :type 'user-error)
    (should-not (tadidy--movable-p "d0:manhole"))
    ;; Its popover has the button Entrer only; RET enters.
    (cl-letf (((symbol-function 'rary-show-popover)
               (lambda (_id title _sub _accent buttons) (should (equal "Souterrain" title))
                 (should (equal '(enter) (mapcar #'car buttons))))))
      (tadidy--popover "d0:manhole"))
    (tadidy--activate "d0:manhole")
    (should (eq 'sewer (plist-get (car tadidy--places) :kind)))))

(ert-deftest tadidy-rooms-test-manhole-demo ()
  ;; The demo has a pen of habits: the manhole is after it, each day.
  (let* ((demo (tadidy--demo-copy))
         (tadidy--need-graphic nil)
         (rary-animate nil)
         (inhibit-message t))
    (unwind-protect
        (with-current-buffer (tadidy--with-files (list demo))
          (tadidy-goto (calendar-current-date))
          (dolist (k (tadidy--loaded))
            (let* ((items (mapcar #'tadidy--item (plist-get (gethash k tadidy--days) :ids)))
                   (pen (seq-filter (lambda (it) (and it (tadidy--penned-p it))) items))
                   (manhole (tadidy--item (format "d%d:manhole" k))))
              (should manhole)
              (dolist (it pen)
                (should (> (plist-get manhole :x) (+ (plist-get it :x) (plist-get it :w))))))))
      (when (get-buffer tadidy--buffer)
        (kill-buffer tadidy--buffer))
      (when-let* ((buf (find-buffer-visiting demo)))
        (kill-buffer buf))
      (delete-directory (file-name-directory demo) t))))

;;;; Stack, way in, way out

(ert-deftest tadidy-rooms-test-enter-leave ()
  (tadidy-rooms-test--with-game
    (tadidy-rooms-test--stand "d0:manhole")
    (let ((x (tadidy-motion-state-x tadidy--body))
          (view (rary-view))
          (days (tadidy--loaded)))
      (should (equal "Jeudi 8 octobre" (car (nth 0 rary--hud))))
      ;; Down on the manhole: the sewer.
      (tadidy-down)
      (should (= 1 (length tadidy--places)))
      (should (eq 'sewer (plist-get (car tadidy--places) :kind)))
      (should (equal "Jeudi 8 octobre › Souterrain" (car (nth 0 rary--hud))))
      (should (string-search "n créer · Q quêtes" (car (nth 1 rary--hud))))
      (should (= 0 (hash-table-count tadidy--days)))
      ;; Another place: other backdrop, decor and nodes.
      (should-not (rary-node "d0:h9"))
      (should (= (tadidy--place-color 'sewer :rock (tadidy--dark-p)) (nth 4 (car rary--backdrop))))
      ;; The player comes out of the exit, and stands near it.
      (let ((exit (tadidy--item tadidy--at)))
        (should (plist-get exit :exit))
        (should (= (tadidy-motion-state-x tadidy--body) (+ (plist-get exit :x) (/ (plist-get exit :w) 2.0)))))
      ;; Walls at the ends of the place: the motion stays in it.
      (let ((b (tadidy-motion-state-copy tadidy--body)))
        (setf (tadidy-motion-state-x b) -500.0)
        (setq tadidy--body b)
        (tadidy--motion-update nil (float-time))
        (should (= 20 (tadidy-motion-state-x tadidy--body)))
        (tadidy-test--walk-to 40))
      ;; The road does not load days while in the place.
      (tadidy--sync-window)
      (should (= 0 (hash-table-count tadidy--days)))
      ;; Escape: back on the road, at the same place, with the same view.
      (tadidy-escape)
      (should-not tadidy--places)
      (should (= x (tadidy-motion-state-x tadidy--body)))
      (should (= 0 (tadidy-motion-state-y tadidy--body)))
      (should (equal view (rary-view)))
      (should (equal days (tadidy--loaded)))
      (should (rary-node "d0:h9"))
      (should (equal "Jeudi 8 octobre" (car (nth 0 rary--hud))))
      (should (equal "d0:manhole" tadidy--at))
      (should (equal (plist-get (gethash 0 tadidy--days) :ids)
                     (seq-filter (lambda (id) (eql 0 (tadidy--id-day id))) (mapcar #'rary-node-id (rary-nodes))))))))

(ert-deftest tadidy-rooms-test-up-on-exit ()
  (tadidy-rooms-test--with-game
    (tadidy-rooms-test--stand "d0:manhole")
    (tadidy-down)
    ;; Up on the exit leaves; up with no place does nothing special.
    (should (plist-get (tadidy--item tadidy--at) :exit))
    (tadidy-up)
    (should-not tadidy--places)
    (tadidy-leave)
    (should-not tadidy--places)))

(ert-deftest tadidy-rooms-test-breadcrumb ()
  (tadidy-rooms-test--with-game
    (tadidy-rooms-test--enter-workshop)
    ;; A floor with its own subheading opens its workshop too.
    (let ((bascule (tadidy-rooms-test--item "Bascule")))
      (should (plist-get (tadidy--item bascule) :inner))
      (tadidy--use bascule))
    (should (equal '("Bascule" "Migration DB") (mapcar (lambda (p) (plist-get p :title)) tadidy--places)))
    (should (equal "Jeudi 8 octobre › Migration DB › Bascule" (car (nth 0 rary--hud))))
    (should (equal '("Jeudi 8 octobre" "Migration DB" "Bascule") (tadidy--crumbs)))
    (should (equal '("Couper le trafic") (tadidy-rooms-test--floors)))
    ;; A click on the title of the middle place goes back to it.
    (pcase-let* ((`(,y0 ,_) (car tadidy--crumb-boxes))
                 (`(,x0 ,x1 ,depth) (nth 2 tadidy--crumb-boxes)))
      (should (= depth 1))
      (cl-letf (((symbol-function 'rary--event-xy) (lambda (_) (cons (/ (+ x0 x1) 2) (+ y0 5)))))
        (should (= 1 (tadidy--crumb-depth 'event)))
        (tadidy-mouse-down 'event)))
    (should (equal '("Migration DB") (mapcar (lambda (p) (plist-get p :title)) tadidy--places)))
    (should (member "Bascule" (tadidy-rooms-test--floors)))
    ;; The title of the current place gives nothing; the date goes to the road.
    (pcase-let ((`((,y0 ,_) (,a0 ,a1 ,_) (,b0 ,b1 ,_)) tadidy--crumb-boxes))
      (cl-letf (((symbol-function 'rary--event-xy) (lambda (_) (cons (/ (+ b0 b1) 2) (+ y0 5)))))
        (should-not (tadidy--crumb-depth 'event)))
      (cl-letf (((symbol-function 'rary--event-xy) (lambda (_) (cons (/ (+ a0 a1) 2) (+ y0 5)))))
        (tadidy-mouse-down 'event)))
    (should-not tadidy--places)
    (should (equal "Jeudi 8 octobre" (car (nth 0 rary--hud))))))

;;;; Workshop

(ert-deftest tadidy-rooms-test-workshop ()
  (tadidy-rooms-test--with-game
    (let ((migration (tadidy-rooms-test--item "Migration DB")))
      ;; The entry has subheadings and check boxes: the sign under the pointer.
      (should (plist-get (tadidy--item migration) :inner))
      (should-not (plist-get (tadidy--item (tadidy-rooms-test--item "Lire RFC")) :inner))
      (tadidy--hover-item migration)
      (should (rary-node "enter-sign"))
      (should (equal migration (tadidy--item-id "enter-sign")))
      (tadidy--hover-item nil)
      (should-not (rary-node "enter-sign")))
    (tadidy-rooms-test--enter-workshop)
    (should (equal "Jeudi 8 octobre › Migration DB" (car (nth 0 rary--hud))))
    ;; The floors in the order of the file, from the bottom up.
    (should (equal '("Sauvegarde" "Schéma" "Bascule") (tadidy-rooms-test--floors)))
    (let* ((items (plist-get tadidy--place-layout :items))
           (floor (lambda (title) (seq-find (lambda (it) (equal title (plist-get it :title))) items))))
      (should (eq 'tower-floor-done (plist-get (funcall floor "Schéma") :asset)))
      (should (eq 'tower-floor (plist-get (funcall floor "Sauvegarde") :asset)))
      (should (< (plist-get (funcall floor "Schéma") :y) (plist-get (funcall floor "Sauvegarde") :y)))
      ;; A platform and a ladder for each floor, and the top of the workbench.
      (should (= 3 (length (plist-get tadidy--place-layout :ladders))))
      (should (= 4 (length (plist-get tadidy--place-layout :platforms))))
      ;; The check boxes on the workbench.
      (should (equal '(("Prévenir l'équipe" nil) ("Réserver le créneau" t))
                     (mapcar (lambda (it) (list (plist-get it :title) (plist-get it :done)))
                             (seq-filter (lambda (it) (plist-get it :check)) items))))
      (should (plist-get tadidy--place-layout :tower))
      (should-not (nth 2 (plist-get tadidy--place-layout :tower))))
    ;; The workshop decor: no sky, the colors of the wood.
    (should (= (tadidy--place-color 'workshop :wall (tadidy--dark-p)) (nth 4 (nth 1 rary--backdrop))))
    ;; The base of the tower is a node of the decor when its image exists.
    (should (eq (and (tadidy-asset-file 'tower-base) t) (and (rary-node "d0:p-base") t)))))

(ert-deftest tadidy-rooms-test-workshop-verbs ()
  (tadidy-rooms-test--with-game
    (tadidy-rooms-test--enter-workshop)
    ;; t on a check box toggles it, and the undo puts it back.
    (let ((box (tadidy-rooms-test--item "Prévenir l'équipe")))
      (setq tadidy--at box)
      (tadidy-done)
      (should (string-search "- [X] Prévenir l'équipe" (tadidy-rooms-test--org)))
      (should (equal "Cochée : Prévenir l'équipe" (tadidy-test--toast)))
      (should (plist-get (tadidy--item (tadidy-rooms-test--item "Prévenir l'équipe")) :done))
      (tadidy-undo)
      (should (string-search "- [ ] Prévenir l'équipe" (tadidy-rooms-test--org))))
    ;; t on a floor: DONE, and the floor is lit.
    (setq tadidy--at (tadidy-rooms-test--item "Sauvegarde"))
    (tadidy-done)
    (should (string-search "** DONE Sauvegarde" (tadidy-rooms-test--org)))
    (should (eq 'tower-floor-done (plist-get (tadidy--item (tadidy-rooms-test--item "Sauvegarde")) :asset)))
    (tadidy-undo)
    (should (string-search "** TODO Sauvegarde" (tadidy-rooms-test--org)))
    ;; RET on a floor opens the sheet, on a check box its own sheet.
    (tadidy--activate (tadidy-rooms-test--item "Sauvegarde"))
    (should (equal "Sauvegarde" (plist-get (rary-panel) :title)))
    (rary-hide-panel)
    (tadidy--activate (tadidy-rooms-test--item "Réserver le créneau"))
    (should (equal "Case à cocher" (plist-get (rary-panel) :subtitle)))
    (tadidy-test--press 'save 'title "Réserver la salle")
    (should (string-search "- [X] Réserver la salle" (tadidy-rooms-test--org)))
    ;; Delete a check box: its line goes; the undo puts it back.
    (tadidy--delete-now (tadidy-rooms-test--item "Réserver la salle"))
    (should-not (string-search "Réserver la salle" (tadidy-rooms-test--org)))
    (should (string-search "** TODO Sauvegarde" (tadidy-rooms-test--org)))
    (tadidy-undo)
    (should (string-search "- [X] Réserver la salle" (tadidy-rooms-test--org)))
    ;; Delete a floor.
    (tadidy--delete-now (tadidy-rooms-test--item "Schéma"))
    (should (equal '("Sauvegarde" "Bascule") (tadidy-rooms-test--floors)))
    (tadidy-undo)
    (should (equal '("Sauvegarde" "Schéma" "Bascule") (tadidy-rooms-test--floors)))))

(ert-deftest tadidy-rooms-test-workshop-create-and-move ()
  (tadidy-rooms-test--with-game
    (tadidy-rooms-test--enter-workshop)
    ;; c shows the panel of a subtask; Créer adds it at the end of the children.
    (tadidy-capture)
    (should (equal "Nouvelle sous-tâche" (plist-get (rary-panel) :title)))
    (tadidy-test--press 'create 'title "")
    (should (equal "Écrivez un titre" (plist-get (tadidy-test--item 'title) :error)))
    (tadidy-test--press 'create 'title "Vérifier")
    (should (equal '("Sauvegarde" "Schéma" "Bascule" "Vérifier") (tadidy-rooms-test--floors)))
    (let ((org (tadidy-rooms-test--org)))
      (should (string-match-p "^\\*\\* TODO Vérifier" org))
      (should (< (string-search "Couper le trafic" org) (string-search "Vérifier" org)))
      (should (< (string-search "Vérifier" org) (string-search "MEETING with Zoé" org))))
    (should (equal "Sous-tâche créée : Vérifier" (tadidy-test--toast)))
    (tadidy-undo)
    (should (equal '("Sauvegarde" "Schéma" "Bascule") (tadidy-rooms-test--floors)))
    ;; A drag of a floor above another one moves its subtree.
    (let ((id (tadidy-rooms-test--item "Sauvegarde")))
      (should (tadidy--movable-p id))
      (tadidy--reorder id 2))
    (should (equal '("Schéma" "Bascule" "Sauvegarde") (tadidy-rooms-test--floors)))
    (tadidy--reorder (tadidy-rooms-test--item "Bascule") 0)
    (should (equal '("Bascule" "Schéma" "Sauvegarde") (tadidy-rooms-test--floors)))
    ;; The subheading of Bascule moves with it.
    (let ((org (tadidy-rooms-test--org)))
      (should (< (string-search "Couper le trafic" org) (string-search "Schéma" org))))
    (tadidy-undo)
    (tadidy-undo)
    (should (equal '("Sauvegarde" "Schéma" "Bascule") (tadidy-rooms-test--floors)))
    ;; The drop of a floor takes the floor under its center; a box goes back.
    (let* ((id (tadidy-rooms-test--item "Sauvegarde"))
           (n (gethash id tadidy--nodes)))
      (rary-move-node id (plist-get n :x) (- (plist-get n :y) 96))
      (should (= 1 (tadidy--floor-target id))))
    (should-not (tadidy--movable-p (tadidy-rooms-test--item "Prévenir l'équipe")))))

;;;; Sewer and rooms

(ert-deftest tadidy-rooms-test-sewer ()
  (tadidy-rooms-test--with-game
    (make-directory tadidy-rooms-directory t)
    (with-temp-file (expand-file-name "b.org" tadidy-rooms-directory)
      (insert "#+TITLE: Beta\n#+TADIDY_ROOM: district\n"))
    (with-temp-file (expand-file-name "a.org" tadidy-rooms-directory)
      (insert "* Sans titre\n"))
    (tadidy-rooms-test--stand "d0:manhole")
    (tadidy-down)
    ;; A door for each Org file, sorted by name, then the new room.
    (let ((doors (seq-filter (lambda (it) (plist-get it :up)) (plist-get tadidy--place-layout :items))))
      (should (equal '("a" "Beta" "Nouvelle salle…") (mapcar (lambda (it) (plist-get it :title)) doors)))
      (should (eq 'district (plist-get (plist-get (nth 1 doors) :up) :kind))))
    ;; A sign above each door gives its door under the pointer.
    (when (tadidy-asset-file 'room-sign)
      (should (equal (tadidy-rooms-test--item "Beta") (tadidy--item-id "d0:p-sign2"))))
    ;; The door of a district opens it; the exit goes back to the sewer.
    (let ((beta (tadidy-rooms-test--item "Beta")))
      (tadidy-rooms-test--stand beta)
      (tadidy-up))
    (should (eq 'district (plist-get (car tadidy--places) :kind)))
    (tadidy-leave)
    (should (= 1 (length tadidy--places)))
    ;; The door of the new room: the panel « Créer » on the tile Palais, then the file.
    (tadidy-rooms-test--stand (tadidy-rooms-test--item "Nouvelle salle…"))
    (tadidy-up)
    (should (equal "Créer" (plist-get (rary-panel) :title)))
    (should (eq 'palace (plist-get (tadidy-test--item 'kind) :value)))
    (tadidy-test--press 'create 'name "  ")
    (should (equal "Écrivez un nom" (plist-get (tadidy-test--item 'name) :error)))
    (tadidy-test--press 'create 'name "A")
    (should (equal "Une salle porte déjà ce nom" (plist-get (tadidy-test--item 'name) :error)))
    (rary-hide-panel)
    ;; c in the sewer: the same panel.
    (tadidy-capture)
    (should (eq 'palace (plist-get (tadidy-test--item 'kind) :value)))
    (tadidy-test--press 'create 'name "Projet Atlas" 'kind 'district)
    (let ((new (expand-file-name "projet-atlas.org" tadidy-rooms-directory)))
      (should (file-exists-p new))
      (should (equal "#+TITLE: Projet Atlas\n#+TADIDY_ROOM: district\n"
                     (with-temp-buffer (insert-file-contents new) (buffer-string)))))
    ;; Créer enters the new room at once.
    (should (equal '(district "Projet Atlas") (list (plist-get (car tadidy--places) :kind)
                                                    (plist-get (car tadidy--places) :title))))
    (should (equal "Salle créée : Projet Atlas" (tadidy-test--toast)))
    (tadidy-leave)
    (should (tadidy-rooms-test--item "Projet Atlas"))))

(ert-deftest tadidy-rooms-test-room-door ()
  (tadidy-rooms-test--with-game
    ;; An entry with TADIDY_ROOM has a door beside it; up opens the
    ;; sewer for now, with a toast.
    (with-current-buffer (find-buffer-visiting file)
      (goto-char (point-min))
      (search-forward "* TODO Appeler Rado")
      (org-entry-put nil "TADIDY_ROOM" "lire.org")
      (save-buffer))
    (tadidy--build t)
    (let ((id (tadidy-rooms-test--item "Appeler Rado")))
      (should (equal id (tadidy--item-id (concat id "-door"))))
      (should (equal (expand-file-name "lire.org" tadidy-rooms-directory)
                     (plist-get (tadidy--opens (tadidy--item id) 'up) :source)))
      (tadidy-rooms-test--stand id)
      (tadidy-up))
    (should (eq 'sewer (plist-get (car tadidy--places) :kind)))
    (should (equal "Salle bientôt disponible" (tadidy-test--toast)))))

;;;; Live update

(ert-deftest tadidy-rooms-test-live ()
  (tadidy-rooms-test--with-game
    (tadidy-rooms-test--enter-workshop)
    ;; A change in the Org buffer draws the place again.
    (with-current-buffer (find-buffer-visiting file)
      (goto-char (point-min))
      (search-forward "- [X] Réserver le créneau\n")
      (insert "- [ ] Tester la bascule\n"))
    (tadidy--build)
    (should (tadidy-rooms-test--item "Tester la bascule"))
    (should (eq 'workshop (plist-get (car tadidy--places) :kind)))
    ;; The source goes away: back to the road, with a toast.
    (with-current-buffer (find-buffer-visiting file)
      (goto-char (point-min))
      (search-forward "* TODO Migration DB")
      (replace-match "* TODO Migration de la base"))
    (tadidy--build)
    (should-not tadidy--places)
    (should (string-search "n'existe plus" (tadidy-test--toast)))
    (should (rary-node "d0:h9"))))

;;;; Transition

(ert-deftest tadidy-rooms-test-transition ()
  (tadidy-rooms-test--with-game
    (let ((calls nil)
          (seen nil)
          (holes nil)
          (front (symbol-function 'tadidy--hole-front)))
      (cl-letf (((symbol-function 'tadidy--hole-front)
                 (lambda (id)
                   (let ((hole (funcall front id)))
                     (push (list id (and hole t) (and (rary-node "hole-front") t)) holes)
                     hole)))
                ((symbol-function 'rary-run-transition)
                 (lambda (kind &rest props)
                   (push (cons kind props) calls)
                   ;; The keys of the game do not move the player, and
                   ;; a second pass does nothing.
                   (should (tadidy--passing-p))
                   (should (eq 'none (tadidy--intent)))
                   (should-not (tadidy--pass '(0 . 0) '(0 . 0) nil (lambda () (error "Second pass"))))
                   ;; The manhole is open under the player that goes in.
                   (when (and (rary-node "d0:manhole") (tadidy-asset-file 'room-manhole-open))
                     (should (equal (tadidy-asset-file 'room-manhole-open (tadidy--dark-p))
                                    (rary-node-image (rary-node "d0:manhole")))))
                   (let ((see (lambda ()
                                (push (list (tadidy-motion-state-x tadidy--body)
                                            (and (rary-node "hole-front") t)
                                            ;; The images of the ladder.
                                            (and (string-match-p "player-walk[12]"
                                                                 (rary-node-image (rary-node "player")))
                                                 t))
                                      seen))))
                     (funcall see)
                     (funcall (plist-get props :midpoint))
                     (funcall see))
                   (funcall (plist-get props :done)))))
        (tadidy-rooms-test--stand "d0:manhole")
        (let* ((manhole (tadidy--item "d0:manhole"))
               (x (+ (plist-get manhole :x) (/ (plist-get manhole :w) 2.0))))
          (should (< (tadidy-motion-state-x tadidy--body) (- x 20)))
          (tadidy-down)
          (pcase-let ((`(,kind . ,props) (car calls))
                      (exit (tadidy--item tadidy--at)))
            (should (eq 'iris kind))
            (should (= (plist-get props :x) x))
            (should (= (plist-get props :x2) (+ (plist-get exit :x) (/ (plist-get exit :w) 2.0)))))
          ;; The player runs to the center of the manhole and goes down
          ;; its ladder behind the front edge of the hole.  It comes
          ;; down the ladder of the exit.
          (should (equal '(("d0:manhole" t t)) holes))
          (should (equal (list x nil t) (nth 1 seen)))
          (should-not (nth 1 (nth 0 seen)))
          (should (nth 2 (nth 0 seen)))
          (should-not (rary-node "hole-front"))
          (should (eq 'sewer (plist-get (car tadidy--places) :kind)))
          (should-not (tadidy--passing-p))
          ;; The way out: up the ladder of the exit, then the iris opens
          ;; on the place of before, and the player comes up out of the
          ;; manhole.  Then the manhole closes.
          (setq seen nil)
          (tadidy-escape)
          (should (= 2 (length calls)))
          ;; The iris closes on the light at the top of the exit (40, 45 wide).
          (should (= 62.5 (plist-get (cdar calls) :x)))
          (should (= x (plist-get (cdar calls) :x2)))
          (should (equal '(("d0:manhole" t t) ("d0:manhole" t t)) holes))
          (should (equal (list x nil nil) (nth 0 seen)))
          (should-not tadidy--hole)
          (should-not tadidy--places)
          (should (= x (tadidy-motion-state-x tadidy--body)))
          (should-not (rary-node "hole-front"))
          (should (equal (plist-get (gethash "d0:manhole" tadidy--nodes) :image)
                         (rary-node-image (rary-node "d0:manhole")))))))))

(ert-deftest tadidy-rooms-test-no-transition ()
  ;; Without `rary-run-transition', the place changes at once.
  (tadidy-rooms-test--with-game
    (should-not (fboundp 'rary-run-transition))
    (tadidy-rooms-test--stand "d0:manhole")
    (tadidy-down)
    (should tadidy--places)
    (should-not tadidy--passing)
    (tadidy-escape)
    (should-not tadidy--places)))

(ert-deftest tadidy-rooms-test-rary-transition ()
  ;; The transition of rary: with `rary-animate' nil it ends at once,
  ;; :midpoint then :done.  The place, the player and the manhole are
  ;; as before.
  (skip-unless (fboundp 'rary-run-transition))
  (let ((real (symbol-function 'rary-run-transition)))
    (tadidy-rooms-test--with-game
      (cl-letf (((symbol-function 'rary-run-transition) real))
        (tadidy-rooms-test--stand "d0:manhole")
        (let ((x (car (tadidy--item-point "d0:manhole"))))
          (tadidy-down)
          (should (eq 'sewer (plist-get (car tadidy--places) :kind)))
          (should-not (rary-transition-active-p))
          (should-not (tadidy--passing-p))
          (tadidy-escape)
          (should-not tadidy--places)
          (should-not (tadidy--passing-p))
          (should (= x (tadidy-motion-state-x tadidy--body)))
          ;; The manhole is closed again.
          (should (equal (plist-get (gethash "d0:manhole" tadidy--nodes) :image)
                         (rary-node-image (rary-node "d0:manhole")))))))))

;;;; Framing and breadcrumb

(ert-deftest tadidy-rooms-test-framing ()
  ;; A place fills the view: the view stays in its bounds, and a place
  ;; is as wide as the view (the sewer 1.5 times) at least.
  (should (= 0 (tadidy--place-bound -300 1600 0 2400)))
  (should (= 800 (tadidy--place-bound 1500 1600 0 2400)))
  (should (= 500 (tadidy--place-bound 500 1600 0 2400)))
  (should (= -200 (tadidy--place-bound 100 1600 0 1200)))
  (tadidy-rooms-test--with-game
    (tadidy-rooms-test--stand "d0:manhole")
    (tadidy-down)
    (let* ((layout tadidy--place-layout)
           (doors (seq-filter (lambda (it) (plist-get it :up)) (plist-get layout :items))))
      (should (= tadidy--ceiling (plist-get layout :ceiling)))
      (should (>= (plist-get layout :x1) (* 1.5 (tadidy--place-view-width tadidy--ceiling))))
      (should (= 0 (mod (plist-get layout :x1) 600)))
      ;; The doors at the centers of the arches, from the second one.
      (should (equal '(900.0) (mapcar (lambda (it) (+ (plist-get it :x) (/ (plist-get it :w) 2.0))) doors)))
      ;; Lamps, pipes and grates in each arch.
      (dolist (name '("lamp" "pipe" "grate"))
        (should (<= 3 (seq-count (lambda (n) (string-prefix-p (concat "d0:p-" name) (rary-node-id n)))
                                 (rary-nodes)))))
      ;; The camera: in the bounds, below the ceiling.
      (when-let* ((view (tadidy--camera-target (or (tadidy--game-zoom) 1.0))))
        (should (<= 0 (nth 0 view)))
        (should (<= (plist-get layout :ceiling) (nth 1 view)))))
    (tadidy-escape)
    (tadidy-rooms-test--enter-workshop)
    (should (>= (plist-get tadidy--place-layout :x1) (tadidy--place-view-width tadidy--ceiling)))
    (should (<= (plist-get tadidy--place-layout :ceiling) tadidy--ceiling))))

(ert-deftest tadidy-rooms-test-crumbs-cut ()
  (let ((crumbs '("Mercredi 2 décembre" "Souterrain" "Préparer le déménagement")))
    ;; It fits: no change.
    (should (equal crumbs (tadidy--crumbs-cut crumbs 100)))
    ;; The middle first, then the end of the last title.
    (should (equal '("Mercredi 2 décembre" "…" "Préparer le déménagement")
                   (tadidy--crumbs-cut crumbs 50)))
    (should (equal '("Mercredi 2 décembre" "…" "Préparer le…")
                   (tadidy--crumbs-cut crumbs 38)))
    (should (<= (length (string-join (tadidy--crumbs-cut crumbs 38) " › ")) 38))
    ;; The date stays: too short, the value is longer than MAX.
    (should (> (length (string-join (tadidy--crumbs-cut crumbs 20) " › ")) 20))))

;;;; Secret ways and the cave

(defun tadidy-rooms-test--put (heading property value)
  "Give the entry HEADING of the fixture copy the PROPERTY VALUE, save, draw."
  (with-current-buffer (find-buffer-visiting (car org-agenda-files))
    (goto-char (point-min))
    (search-forward heading)
    (org-entry-put nil property value)
    (save-buffer))
  (tadidy--build t))

(defun tadidy-rooms-test--near (id)
  "Put the player on the ground at the center of node ID, then run one step."
  (let ((n (gethash id tadidy--nodes)))
    (tadidy-test--walk-to (+ (plist-get n :x) (/ (plist-get n :w) 2.0)))
    (tadidy--motion-update nil (float-time))))

(ert-deftest tadidy-rooms-test-secret-value ()
  (should (tadidy--secret-value "t"))
  (should (tadidy--secret-value " oui "))
  (dolist (no '(nil "" "nil" "NON" "no"))
    (should-not (tadidy--secret-value no))))

(ert-deftest tadidy-rooms-test-secret-hatch ()
  (tadidy-rooms-test--with-game
    (tadidy-rooms-test--put "* TODO Migration DB" "TADIDY_SECRET" "t")
    (let* ((migration (tadidy-rooms-test--item "Migration DB"))
           (hatch (seq-find (lambda (id) (string-prefix-p "d0:hatch" id)) (hash-table-keys tadidy--nodes)))
           (key (format "%s::Migration DB" (abbreviate-file-name (car org-agenda-files)))))
      ;; The entry has no visible way in: no sign, no workshop by itself.
      (should (plist-get (tadidy--item migration) :secret))
      (should-not (tadidy--opens (tadidy--item migration) 'down))
      (tadidy--hover-item migration)
      (should-not (rary-node "enter-sign"))
      (tadidy--hover-item nil)
      ;; The hatch is hidden: not an item, in the list of the secrets.
      (should hatch)
      (should-not (tadidy--item hatch))
      (should (member hatch tadidy--secrets))
      (should (plist-get (plist-get (gethash hatch tadidy--nodes) :data) :hidden))
      ;; Far from it, nothing; at less than 120 units, it shows.
      (tadidy-test--walk-to 40)
      (tadidy--motion-update nil (float-time))
      (should (member hatch tadidy--secrets))
      (tadidy-rooms-test--near hatch)
      (should (tadidy--item hatch))
      (should-not tadidy--secrets)
      (should (equal "Passage secret trouvé" (tadidy-test--toast)))
      (should (member key (plist-get (tadidy--state) :found)))
      (should (member key (with-temp-buffer (insert-file-contents tadidy--state-file)
                                            (plist-get (read (current-buffer)) :found))))
      ;; Found once, it stays: a new drawing shows it at once.
      (tadidy--build t)
      (let ((again (seq-find (lambda (id) (string-prefix-p "d0:hatch" id)) (hash-table-keys tadidy--nodes))))
        (should (tadidy--item again))
        (should-not tadidy--secrets)
        ;; Down on the hatch: the workshop, in the cave.
        (tadidy-rooms-test--near again)
        (setq tadidy--at (tadidy--near-item))
        (should (equal again tadidy--at))
        (tadidy-down)))
    (should (eq 'workshop (plist-get (car tadidy--places) :kind)))
    (should (eq 'cave (tadidy--place-look (car tadidy--places))))
    (should (equal "Jeudi 8 octobre › Migration DB" (car (nth 0 rary--hud))))
    (should (= (tadidy--place-color 'cave :rock (tadidy--dark-p)) (nth 4 (car rary--backdrop))))
    (should (eq 'firefly (car tadidy--place-life)))
    (should (equal '("Sauvegarde" "Schéma" "Bascule") (tadidy-rooms-test--floors)))))

(ert-deftest tadidy-rooms-test-secret-room ()
  (tadidy-rooms-test--with-game
    (make-directory tadidy-rooms-directory t)
    (with-temp-file (expand-file-name "crypte.org" tadidy-rooms-directory)
      (insert "#+TITLE: Crypte\n#+TADIDY_ROOM: district\n* TODO Trouver la clé\n* Carte\n"))
    (tadidy-rooms-test--put "* TODO Appeler Rado" "TADIDY_ROOM" "crypte.org")
    (tadidy-rooms-test--put "* TODO Appeler Rado" "TADIDY_SECRET" "t")
    ;; No door beside the entry: the hatch only.
    (let ((rado (tadidy-rooms-test--item "Appeler Rado"))
          (hatch (seq-find (lambda (id) (string-prefix-p "d0:hatch" id)) (hash-table-keys tadidy--nodes))))
      (should-not (rary-node (concat rado "-door")))
      (tadidy-rooms-test--near hatch)
      (let ((place (tadidy--opens (tadidy--item hatch) 'down)))
        (should (eq 'district (plist-get place :kind)))
        (should (eq 'cave (plist-get place :look)))
        (should (tadidy--place-open-p place)))
      ;; A hatch on the ground is a hole: the ground in front hides the
      ;; player in it, with no rim (the rim is for the manhole).
      (when (tadidy--item hatch)
        (should (= 0 (+ (plist-get (tadidy--item hatch) :y) (plist-get (tadidy--item hatch) :h))))
        (should (tadidy--hole-front hatch))
        (should-not (rary-node "hole-front"))
        (tadidy--hole-close)
        (should-not tadidy--hole))
      (tadidy--use hatch))
    ;; The cave with the district of the file: a sign for each keyword, a
    ;; house for each TODO entry.
    (should (equal "Jeudi 8 octobre › Crypte" (car (nth 0 rary--hud))))
    (should (equal '("Sortie" "TODO" "Trouver la clé" "DONE")
                   (mapcar (lambda (it) (plist-get it :title)) (plist-get tadidy--place-layout :items))))
    (should (>= (plist-get tadidy--place-layout :x1) (tadidy--place-view-width tadidy--ceiling)))
    ;; The objects are Org entries: t, and the undo.
    (setq tadidy--at (tadidy-rooms-test--item "Trouver la clé"))
    (tadidy-done)
    (let ((file (expand-file-name "crypte.org" tadidy-rooms-directory)))
      (should (string-search "* DONE Trouver la clé"
                             (with-current-buffer (find-buffer-visiting file) (buffer-string))))
      (should (plist-get (tadidy--item (tadidy-rooms-test--item "Trouver la clé")) :done))
      (tadidy-undo)
      (should (string-search "* TODO Trouver la clé"
                             (with-current-buffer (find-buffer-visiting file) (buffer-string))))
      (tadidy-escape)
      (should-not tadidy--places)
      (with-current-buffer (find-buffer-visiting file)
        (set-buffer-modified-p nil)
        (kill-buffer)))))

(ert-deftest tadidy-rooms-test-secret-crack ()
  (tadidy-rooms-test--with-game
    (make-directory tadidy-rooms-directory t)
    (with-temp-file (expand-file-name "cache.org" tadidy-rooms-directory)
      (insert "#+TITLE: Cachette\n#+TADIDY_SECRET: t\n* Note\n"))
    (with-temp-file (expand-file-name "atelier.org" tadidy-rooms-directory)
      (insert "#+TITLE: Atelier\n"))
    (tadidy-rooms-test--stand "d0:manhole")
    (tadidy-down)
    ;; The crack is hidden, with no sign; the other door shows.
    (should (tadidy-rooms-test--item "Atelier"))
    (should-not (tadidy-rooms-test--item "Cachette"))
    (should (= 1 (length tadidy--secrets)))
    (let ((crack (car tadidy--secrets)))
      (should-not (rary-node (concat (string-remove-suffix (car (last (split-string crack "p"))) crack)
                                     "-sign" (car (last (split-string crack "p"))))))
      (tadidy-rooms-test--near crack)
      (should (equal crack (tadidy-rooms-test--item "Cachette")))
      (should (member (abbreviate-file-name (expand-file-name "cache.org" tadidy-rooms-directory))
                      (plist-get (tadidy--state) :found)))
      ;; Up in front of it: the secret room, in the cave.
      (tadidy-rooms-test--stand crack)
      (tadidy-up))
    (should (eq 'cave (tadidy--place-look (car tadidy--places))))
    (should (equal "Jeudi 8 octobre › Souterrain › Cachette" (car (nth 0 rary--hud))))
    (should (tadidy-rooms-test--item "Note"))))

;;;; Props of the decor and texts of the HUD

(defun tadidy-rooms-test--props-clear ()
  "Check that no prop of the ground of the current place meets an object.
The props are the rocks, the grates and the crystals on the ground; the
objects, the ladders, the platforms and the base of the tower keep 40
units around them, see `tadidy--busy'."
  (let ((busy (tadidy--busy tadidy--place-layout))
        (props (seq-filter (lambda (n) (and (string-match-p "-\\(?:rock\\|grate\\|crystal\\)[0-9]" (rary-node-id n))
                                            (> (+ (rary-node-y n) (rary-node-h n)) -100)))
                           (rary-nodes))))
    (dolist (n props)
      (dolist (r busy)
        (should-not (and (< (- (car r) 39) (+ (rary-node-x n) (rary-node-w n)))
                         (< (rary-node-x n) (+ (cdr r) 39))))))
    props))

(ert-deftest tadidy-rooms-test-props ()
  (tadidy-rooms-test--with-game
    (make-directory tadidy-rooms-directory t)
    (dolist (name '("a" "b" "c"))
      (with-temp-file (expand-file-name (concat name ".org") tadidy-rooms-directory)
        (insert "* x\n")))
    (tadidy-rooms-test--stand "d0:manhole")
    (tadidy-down)
    (tadidy-rooms-test--props-clear)
    ;; Light texts with a dark outline in each place, none on the road.
    (should (= (tadidy--place-color 'sewer :hud (tadidy--dark-p)) (nth 5 (nth 0 rary--hud))))
    (should (= (tadidy--place-color 'sewer :outline (tadidy--dark-p)) tadidy--hud-outline))
    (tadidy-escape)
    (should-not tadidy--hud-outline)
    ;; The workshop in the cave keeps its tower, its ladders and its
    ;; platforms; the rocks and the crystals stay out of them.
    (tadidy-rooms-test--put "* TODO Migration DB" "TADIDY_SECRET" "t")
    (let ((hatch (seq-find (lambda (id) (string-prefix-p "d0:hatch" id)) (hash-table-keys tadidy--nodes))))
      (tadidy--secret-found hatch)
      (tadidy--use hatch))
    (should (eq 'cave (tadidy--place-look (car tadidy--places))))
    (should (eq (and (tadidy-asset-file 'tower-base) t) (and (rary-node "d0:p-base") t)))
    ;; Three platforms (corner 4) and the two rails (corner 2) of three ladders.
    (let ((wood (lambda (corner)
                  (seq-count (lambda (d) (and (eq 'rect (nth 1 d))
                                              (equal (list (tadidy--place-color 'workshop :wood (tadidy--dark-p)) 1.0)
                                                     (nth 3 d))
                                              (= corner (nth 4 (nth 2 d)))))
                             rary--decor))))
      (should (= 3 (funcall wood 4)))
      (should (= 6 (funcall wood 2))))
    (tadidy-rooms-test--props-clear)
    (should (= (tadidy--place-color 'cave :hud (tadidy--dark-p)) (nth 5 (nth 0 rary--hud))))
    (should (= (tadidy--place-color 'cave :outline (tadidy--dark-p)) tadidy--hud-outline))))

;;;; Finish: texts of the HUD, titles of the rooms, cut of the breadcrumb

(ert-deftest tadidy-rooms-test-hud-colors ()
  ;; The light palace: dark texts with a light outline, for its light
  ;; and its dark rooms.  Elsewhere: light texts with a thin outline in
  ;; a dark tone of the place.
  (should (= #xfff7ea (tadidy--place-color 'palace :outline nil)))
  (should (= #x3a3852 (tadidy--place-color 'palace :hud nil)))
  (dolist (kind '(sewer workshop district cave))
    (dolist (dark '(nil t))
      (should (tadidy--place-color kind :outline dark))
      (should-not (eql #x000000 (tadidy--place-color kind :outline dark)))))
  (should (tadidy--place-color 'palace :outline t)))

(ert-deftest tadidy-rooms-test-crumbs-fit ()
  ;; A window of 600 pixels: the title cuts only when it is wider than
  ;; the window less its margins.
  (cl-letf (((symbol-function 'get-buffer-window) (lambda (&rest _) 'win))
            ((symbol-function 'window-body-width) (lambda (&rest _) 600)))
    (let ((fits '("Mercredi 2 décembre" "Souterrain" "Palais")))
      (should (equal fits (tadidy--crumbs-fit fits))))
    (let ((long '("Mercredi 2 décembre" "Souterrain" "Préparer le déménagement de la cave")))
      (should (equal "…" (nth 1 (tadidy--crumbs-fit long)))))))

(ert-deftest tadidy-rooms-test-room-title ()
  ;; The title of a room in the breadcrumb is the #+TITLE of its file,
  ;; else the name of the file without .org.
  (tadidy-rooms-test--with-game
    (make-directory tadidy-rooms-directory t)
    (with-temp-file (expand-file-name "palais.org" tadidy-rooms-directory)
      (insert "#+TITLE: Palais\n#+TADIDY_ROOM: palace\n* Note\n"))
    (with-temp-file (expand-file-name "projet.org" tadidy-rooms-directory)
      (insert "#+TADIDY_ROOM: district\n* TODO Plan\n"))
    (should (equal "projet" (car (tadidy--room-info (expand-file-name "projet.org" tadidy-rooms-directory)))))
    (tadidy-rooms-test--put "* TODO Appeler Rado" "TADIDY_ROOM" "palais.org")
    (let ((id (tadidy-rooms-test--item "Appeler Rado")))
      (tadidy-rooms-test--stand id)
      (tadidy-up))
    (when (tadidy--place-open-p (car tadidy--places))
      (should (equal "Palais" (car (last (tadidy--crumbs))))))
    (dolist (buf (buffer-list))
      (when (member (buffer-file-name buf)
                    (mapcar (lambda (f) (expand-file-name f tadidy-rooms-directory)) '("palais.org" "projet.org")))
        (with-current-buffer buf (set-buffer-modified-p nil))
        (kill-buffer buf)))))

;;;; Help

(ert-deftest tadidy-rooms-test-help ()
  (tadidy-rooms-test--with-game
    (let ((rows (cdr (seq-drop-while (lambda (r) (not (equal r '("Salles secrètes")))) tadidy--help-rows))))
      (should (equal '(tadidy-down "clic droit" tadidy-capture tadidy-move-up tadidy-refile tadidy-ctrl-c-ctrl-c
                       "glisser" "passage secret" "Palais de mémoire" tadidy-build tadidy-thread
                       tadidy-ritual "double clic")
                     (mapcar #'car rows)))
      ;; The key of Org is the 4th element.
      (should (nth 3 (assoc "passage secret" rows))))
    (should (equal "Échap" (tadidy--key 'tadidy-escape)))))

(provide 'tadidy-rooms-test)
;;; tadidy-rooms-test.el ends here
