;;; tadidy-lot-c-test.el --- Tests of the review of the memory palace  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the review of the palace: the order of the steps (the
;; objects without a memory are skipped), the hidden memory and its
;; card turned over, the answers, the panel of the end, the step and
;; the date of the next review (all the cases), the choice of the
;; entry of the palace (the entry of the player, the search, the
;; creation), the free walk and the stop that write nothing, the door
;; of the palace on the day and its badge when the review is due.  Run
;; with "make test", after test/tadidy-test.el,
;; test/tadidy-rooms-test.el and test/tadidy-rooms2-test.el: the tests
;; use their macros.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defun tadidy-lot-c-test--palace ()
  "Return the text of the palace of the tests.
Four objects: Canapé (a memory with an image and a note), Vase (no
memory), Horloge (a memory without an image), Four (a memory).  The
landmarks are Canapé, Horloge and Four."
  (concat "#+TITLE: Maison
#+TADIDY_ROOM: palace
* Salon
** Canapé
:PROPERTIES:
:TADIDY_X: 100
:TADIDY_Y: 0
:END:
*** Acheter du lait
:PROPERTIES:
:TADIDY_IMAGE: " (tadidy-asset-file 'palace-obj-vase) "
:END:
Au rayon frais.
** Vase
:PROPERTIES:
:TADIDY_X: 400
:TADIDY_Y: 0
:END:
** Horloge
:PROPERTIES:
:TADIDY_X: 650
:TADIDY_Y: 0
:END:
*** Appeler le plombier
* Cuisine
** Four
:PROPERTIES:
:TADIDY_X: 300
:TADIDY_Y: 0
:END:
*** Payer la facture
"))

(defmacro tadidy-lot-c-test--with-palace (&rest body)
  "Run BODY in the game with the palace of `tadidy-lot-c-test--palace'.
The variable `room' is the file of the palace.  The player is on the
road: BODY enters the palace."
  (declare (indent 0))
  `(tadidy-rooms2-test--with-room "maison.org" (tadidy-lot-c-test--palace)
     ,@body))

(defun tadidy-lot-c-test--add (text)
  "Add TEXT at the end of the Org file of the fixture, and read the days again."
  (with-current-buffer (find-buffer-visiting (car org-agenda-files))
    (goto-char (point-max))
    (insert text)
    (save-buffer))
  (tadidy--build t))

(defun tadidy-lot-c-test--card (title)
  "Return the image file of the card on the landmark TITLE, or nil."
  (when-let* ((n (rary-node (concat (tadidy-rooms-test--item title) "-card"))))
    (rary-node-image n)))

(defun tadidy-lot-c-test--review (answers)
  "Do a full review: show each memory, then answer with ANSWERS, t or nil."
  (tadidy-revise)
  (dolist (knew answers)
    (tadidy-revise-show)
    (if knew (tadidy-revise-knew) (tadidy-revise-again))))

(ert-deftest tadidy-lot-c-test-steps ()
  (tadidy-lot-c-test--with-palace
    (tadidy-rooms2-test--enter room 'palace)
    ;; The steps: the order of the path, without Vase: it has no number.
    (should (equal '((1 "Acheter du lait") (2 "Appeler le plombier") (3 "Payer la facture"))
                   (mapcar (lambda (s) (list (car s) (nth 2 s)))
                           (tadidy--revise-steps (plist-get tadidy--place-layout :items)))))
    (should (eq 'tadidy-walk (key-binding "P")))
    ;; The menu: Réviser and Promenade libre first, with their keys.
    (tadidy--place-menu)
    (should (equal '("Réviser" "Promenade libre") (seq-take (tadidy-test--labels 'do) 2)))
    (should (equal "r" (plist-get (tadidy-test--option 'do "Réviser") :badge)))
    (should (equal "P" (plist-get (tadidy-test--option 'do "Promenade libre") :badge)))
    ;; Réviser from the menu: the first step, its memory hidden.
    (tadidy-test--press 'run 'do 'revise)
    (should tadidy--revise)
    (let ((sofa (tadidy-rooms-test--item "Canapé"))
          (veil (tadidy-asset-file 'palace-veil (tadidy--dark-p))))
      (should (equal veil (tadidy-lot-c-test--card "Canapé")))
      (should-not (rary-node (concat sofa "-mem")))
      ;; All the memories are hidden, also without an image.
      (should (equal veil (tadidy-lot-c-test--card "Horloge")))
      (should-not (tadidy-lot-c-test--card "Vase"))
      ;; The bubble is on the card.
      (should (equal (concat sofa "-card") (rary-popover)))
      (should (string-search "montrer" (tadidy--place-help-line)))
      ;; The keys of the review, also above a panel.
      (should (eq 'tadidy-revise-show (key-binding " ")))
      (should (eq 'tadidy-revise-knew (key-binding "j")))
      (should (eq 'tadidy-revise-again (key-binding [left])))
      ;; Hidden: « Je savais » does nothing.
      (tadidy-revise-knew)
      (should (= 0 (plist-get tadidy--revise :i)))
      ;; Show: the image on the card, and the panel of the answers.
      (tadidy-revise-show)
      (should (equal (tadidy-asset-file 'palace-card (tadidy--dark-p)) (tadidy-lot-c-test--card "Canapé")))
      (should (rary-node (concat sofa "-mem")))
      (should (equal veil (tadidy-lot-c-test--card "Horloge")))
      (should (equal "1 · Canapé" (plist-get (rary-panel) :title)))
      (should (equal "Acheter du lait · Au rayon frais." (plist-get (rary-panel) :subtitle)))
      (should (equal (concat sofa "-card") (plist-get (rary-panel) :anchor)))
      (should (equal '("À revoir" "Je savais") (mapcar (lambda (b) (plist-get b :label)) (plist-get (rary-panel) :buttons))))
      ;; « Je savais » in the panel: the next step skips Vase.
      (tadidy-test--press 'knew)
      (should (= 1 (plist-get tadidy--revise :i)))
      (should (equal (concat (tadidy-rooms-test--item "Horloge") "-card") (rary-popover)))
      ;; A click on the card shows the memory, without an image: the panel is on the landmark.
      (tadidy-revise-show)
      (should-not (tadidy-lot-c-test--card "Horloge"))
      (should (equal (tadidy-rooms-test--item "Horloge") (plist-get (rary-panel) :anchor)))
      (should (equal "2 · Horloge" (plist-get (rary-panel) :title))))))

(ert-deftest tadidy-lot-c-test-plan ()
  ;; All « Je savais »: one step up, 5 at most.  One « À revoir »: one step down, 0 at least.
  (should (equal '(1 . 3) (tadidy--revise-plan 0 nil)))
  (should (equal '(0 . 1) (tadidy--revise-plan 0 t)))
  (should (equal '(3 . 14) (tadidy--revise-plan 2 nil)))
  (should (equal '(1 . 3) (tadidy--revise-plan 2 t)))
  (should (equal '(5 . 60) (tadidy--revise-plan 4 nil)))
  (should (equal '(5 . 60) (tadidy--revise-plan 5 nil)))
  (should (equal '(4 . 30) (tadidy--revise-plan 5 t)))
  ;; Out of the range: into it first.
  (should (equal '(1 . 3) (tadidy--revise-plan -2 nil)))
  (should (equal '(4 . 30) (tadidy--revise-plan 9 t)))
  (tadidy-lot-c-test--with-palace
    ;; An entry with a time and the step 2.
    (tadidy-lot-c-test--add "* Réviser la maison
SCHEDULED: <2026-10-08 Thu 09:30>
:PROPERTIES:
:TADIDY_ROOM: maison.org
:TADIDY_STEP: 2
:END:
")
    (let ((before (tadidy-rooms-test--org)))
      (tadidy-rooms2-test--enter room 'palace)
      ;; All « Je savais »: step 3, 14 days, the time stays.
      (tadidy-lot-c-test--review '(t t t))
      (should (string-match-p "^\\* Réviser la maison
SCHEDULED: <2026-10-22 [^ >]+ 09:30>
:PROPERTIES:
:TADIDY_ROOM: maison.org
:TADIDY_STEP: 3
:END:" (tadidy-rooms-test--org)))
      ;; The panel of the end, then the toast with Annuler.
      (should (equal "Révision terminée" (plist-get (rary-panel) :title)))
      (should (equal "3 sur 3 retrouvés" (plist-get (rary-panel) :subtitle)))
      (should (equal '("Prochaine révision : jeudi 22 octobre")
                     (mapcar (lambda (i) (plist-get i :text)) (tadidy-test--items))))
      (tadidy-test--press 'close)
      (should (equal "Prochaine révision : jeudi 22 octobre" (tadidy-test--toast)))
      ;; One undo step.
      (tadidy-undo)
      (should (equal before (tadidy-rooms-test--org)))
      ;; One « À revoir »: step 1, 3 days.
      (tadidy-lot-c-test--review '(t nil t))
      (should (string-match-p "SCHEDULED: <2026-10-11 [^ >]+ 09:30>" (tadidy-rooms-test--org)))
      (should (string-search ":TADIDY_STEP: 1\n" (tadidy-rooms-test--org)))
      (should (equal "2 sur 3 retrouvés" (plist-get (rary-panel) :subtitle)))
      (should (equal '("Appeler le plombier" "Prochaine révision : dimanche 11 octobre")
                     (mapcar (lambda (i) (plist-get i :text)) (tadidy-test--items))))
      (should (equal "À revoir" (plist-get (car (plist-get (rary-panel) :sections)) :label)))
      ;; Recommencer starts a new review.
      (tadidy-test--press 'again)
      (should tadidy--revise)
      (should (= 0 (plist-get tadidy--revise :i))))))

(ert-deftest tadidy-lot-c-test-again-list ()
  ;; Seven memories « À revoir »: five, then « et 2 autres ».
  (tadidy-rooms2-test--with-room "maison.org"
      (concat "#+TITLE: Maison\n* Salon\n"
              (mapconcat (lambda (n) (format "** Repère %d\n*** Souvenir %d\n" n n)) (number-sequence 1 7) ""))
    (tadidy-rooms2-test--enter room 'palace)
    (tadidy-lot-c-test--review (make-list 7 nil))
    (should (equal "0 sur 7 retrouvés" (plist-get (rary-panel) :subtitle)))
    (should (equal '("Souvenir 1" "Souvenir 2" "Souvenir 3" "Souvenir 4" "Souvenir 5" "et 2 autres")
                   (seq-take (mapcar (lambda (i) (plist-get i :text)) (tadidy-test--items)) 6)))))

(ert-deftest tadidy-lot-c-test-entry ()
  (tadidy-lot-c-test--with-palace
    (tadidy-lot-c-test--add "* Première porte
SCHEDULED: <2026-10-20 Tue>
:PROPERTIES:
:TADIDY_ROOM: maison.org
:END:
* Autre salle
SCHEDULED: <2026-10-08 Thu>
:PROPERTIES:
:TADIDY_ROOM: autre.org
:END:
* Deuxième porte
SCHEDULED: <2026-10-08 Thu>
:PROPERTIES:
:TADIDY_ROOM: maison.org
:END:
")
    (let ((title (lambda () (when-let* ((m (tadidy--palace-entry (car tadidy--places))))
                              (org-with-point-at m (org-get-heading t t t t))))))
      ;; By the door of Deuxième porte: its entry.
      (let ((id (tadidy-rooms-test--item "Deuxième porte")))
        (tadidy--enter (tadidy--opens (tadidy--item id) 'up) id))
      (should (eq 'palace (plist-get (car tadidy--places) :kind)))
      (should (equal "Deuxième porte" (funcall title)))
      (tadidy--leave 0 t)
      ;; Without the door: the first entry of the files for this palace.
      (tadidy-rooms2-test--enter room 'palace)
      (should (equal "Première porte" (funcall title)))
      (tadidy--leave 0 t))
    ;; Without an entry: none, and the end of the review makes it.
    (with-current-buffer (find-buffer-visiting (car org-agenda-files))
      (goto-char (point-min))
      (while (re-search-forward ":TADIDY_ROOM: maison.org" nil t)
        (replace-match ":TADIDY_ROOM: autre.org"))
      (save-buffer))
    (tadidy--build t)
    (tadidy-rooms2-test--enter room 'palace)
    (should-not (tadidy--palace-entry (car tadidy--places)))
    (let ((before (tadidy-rooms-test--org)))
      (tadidy-lot-c-test--review '(t t t))
      (should (string-match-p "^\\* Maison
SCHEDULED: <2026-10-11 [^ >]+>
:PROPERTIES:
:TADIDY_ROOM: maison.org
:TADIDY_STEP: 1
:END:" (tadidy-rooms-test--org)))
      (should (equal "Révision terminée" (plist-get (rary-panel) :title)))
      (tadidy-test--press 'close)
      (should (equal "Prochaine révision : dimanche 11 octobre" (tadidy-test--toast)))
      (should (equal "Maison" (org-with-point-at (tadidy--palace-entry (car tadidy--places))
                                (org-get-heading t t t t))))
      ;; One undo step deletes it.
      (tadidy-undo)
      (should (equal before (tadidy-rooms-test--org))))))

(ert-deftest tadidy-lot-c-test-no-write ()
  (tadidy-lot-c-test--with-palace
    (tadidy-rooms2-test--enter room 'palace)
    (let ((org (tadidy-rooms-test--org))
          (palace (tadidy-rooms2-test--text room)))
      ;; The free walk: all shows, nothing is written.
      (tadidy-test--with-clock
        (tadidy-walk)
        (should tadidy--review)
        (should-not tadidy--revise)
        (should (equal (tadidy-asset-file 'palace-card (tadidy--dark-p)) (tadidy-lot-c-test--card "Canapé")))
        (while (assoc 'tadidy-review rary--anims)
          (tadidy-life-test--run-anims 0.1)))
      ;; Échap in a review: it stops, nothing is written, the memories show.
      (tadidy-revise)
      (tadidy-revise-show)
      (tadidy-revise-knew)
      (should (eq 'tadidy-revise-stop (key-binding [escape])))
      (tadidy-revise-stop)
      (should-not tadidy--revise)
      (should-not (rary-panel))
      (should (equal (tadidy-asset-file 'palace-card (tadidy--dark-p)) (tadidy-lot-c-test--card "Canapé")))
      ;; Échap on the panel of a memory: the same.
      (tadidy-revise)
      (tadidy-revise-show)
      (tadidy-test--press 'cancel)
      (should-not tadidy--revise)
      (should (equal org (tadidy-rooms-test--org)))
      (should (equal palace (tadidy-rooms2-test--text room)))
      (should-not tadidy--undo-steps)))
  ;; Without a memory: a toast, no review.
  (tadidy-rooms2-test--with-room "vide.org" "#+TITLE: Vide\n* Salon\n** Vase\n"
    (tadidy-rooms2-test--enter room 'palace)
    (tadidy-ritual)
    (should-not tadidy--revise)
    (should (equal "Aucun souvenir à réviser : déposez-en d'abord" (tadidy-test--toast)))))

(ert-deftest tadidy-lot-c-test-door ()
  (tadidy-lot-c-test--with-palace
    (tadidy-lot-c-test--add "* Réviser la maison
SCHEDULED: <2026-10-08 Thu>
:PROPERTIES:
:TADIDY_ROOM: maison.org
:END:
* Maison plus tard
SCHEDULED: <2026-10-08 Thu>
:PROPERTIES:
:TADIDY_ROOM: maison.org
:TADIDY_ASSET: palace-obj-globe
:END:
* Courses maison                                                  :restaurant:
SCHEDULED: <2026-10-08 Thu>
:PROPERTIES:
:TADIDY_ROOM: maison.org
:END:
")
    (let* ((id (tadidy-rooms-test--item "Réviser la maison"))
           (it (tadidy--item id)))
      ;; The door of the palace, with no small door beside it.
      (should (equal room (plist-get it :palace)))
      (should (eq 'palace-door (plist-get it :asset)))
      (should-not (rary-node (concat id "-door")))
      ;; The review is due today: the badge and the text of the bubble.
      (should (plist-get it :due))
      (should (rary-node (concat id "-badge-late")))
      (should (equal "Révision du palais · 3 souvenirs" (tadidy--due-text it)))
      (tadidy--bubble id)
      (should (equal id (rary-popover))))
    ;; TADIDY_ASSET and a tag with a drawing win; the small door stays.
    (let ((id (tadidy-rooms-test--item "Maison plus tard")))
      (should (eq 'palace-obj-globe (plist-get (tadidy--item id) :asset)))
      (should (rary-node (concat id "-door"))))
    (should (eq 'restaurant (plist-get (tadidy--item (tadidy-rooms-test--item "Courses maison")) :asset)))
    ;; A district is not a palace, and a review after today is not due.
    (with-temp-file (expand-file-name "atlas.org" tadidy-rooms-directory)
      (insert "#+TITLE: Atlas\n#+TADIDY_ROOM: district\n"))
    (with-current-buffer (find-buffer-visiting (car org-agenda-files))
      (goto-char (point-min))
      (search-forward "* Réviser la maison\nSCHEDULED: <2026-10-08 Thu>")
      (replace-match "* Réviser la maison\nSCHEDULED: <2026-10-09 Fri>")
      (search-forward ":TADIDY_ROOM: maison.org\n:TADIDY_ASSET")
      (replace-match ":TADIDY_ROOM: atlas.org\n:TADIDY_ASSET")
      (save-buffer))
    (tadidy--build t)
    (should-not (plist-get (tadidy--item (tadidy-rooms-test--item "Maison plus tard")) :palace))
    (tadidy-next-day)
    (let ((it (tadidy--item (tadidy-rooms-test--item "Réviser la maison"))))
      (should (eq 'palace-door (plist-get it :asset)))
      (should-not (plist-get it :due)))))

;;; tadidy-lot-c-test.el ends here
