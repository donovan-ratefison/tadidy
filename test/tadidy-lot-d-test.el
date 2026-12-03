;;; tadidy-lot-d-test.el --- Tests of the palace of the day  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the palace of the day: the titles of the day (their
;; order and form, the entries without a time at the end, no done
;; entry, no entry of the palace), the choice of the palace (the
;; option, the state, the panel « Palais du jour »), the tasks of Org
;; that do not change, and the one undo step.  Run with "make test",
;; after test/tadidy-test.el, test/tadidy-rooms-test.el and
;; test/tadidy-rooms2-test.el: the tests use their macros.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defun tadidy-lot-d-test--palace (n)
  "Return the text of a palace with N objects in one room."
  (concat "#+TITLE: Maison\n#+TADIDY_ROOM: palace\n* Salon\n"
          (mapconcat (lambda (i) (format "** Repère %d\n:PROPERTIES:\n:TADIDY_X: %d\n:TADIDY_Y: 0\n:END:\n"
                                         i (* 120 i)))
                     (number-sequence 1 n) "")))

(defmacro tadidy-lot-d-test--with-palace (n &rest body)
  "Run BODY in the game with a palace of N objects, the file `room'.
The agenda has the entry of the palace at 08:00 on the fixture day."
  (declare (indent 1))
  `(tadidy-rooms2-test--with-room "maison.org" (tadidy-lot-d-test--palace ,n)
     (tadidy-rituals-test--append
      file "* Réviser la maison\nSCHEDULED: <2026-10-08 Thu 08:00>\n:PROPERTIES:\n:TADIDY_ROOM: maison.org\n:END:\n")
     ,@body))

(defconst tadidy-lot-d-test--titles
  '("09:00 Appeler Rado" "10:00 Migration DB" "10:30 MEETING with Zoé" "13:00 Déjeuner" "17:00 Double"
    "Envoyer devis client" "Lire RFC" "Sport")
  "The titles of the fixture day: no « Rapport » (done), no palace entry.")

(defun tadidy-lot-d-test--memories (room)
  "Return the memories of the objects of the palace ROOM, in the order of the file."
  (mapcar (lambda (o) (plist-get (plist-get o :memory) :title)) (tadidy--palace-objects room)))

(ert-deftest tadidy-lot-d-test-titles ()
  (tadidy-lot-d-test--with-palace 3
    ;; The entry of the palace is on the day, but not in the titles.
    (should (seq-find (lambda (e) (equal "Réviser la maison" (plist-get e :title)))
                      (tadidy-day-entries tadidy-test--date)))
    (should (equal tadidy-lot-d-test--titles (tadidy--day-titles tadidy-test--date room)))
    ;; The entry of another palace is a task of the day.
    (let ((other (expand-file-name "autre.org" tadidy-rooms-directory)))
      (should (equal (cons "08:00 Réviser la maison" tadidy-lot-d-test--titles)
                     (tadidy--day-titles tadidy-test--date other))))))

(ert-deftest tadidy-lot-d-test-choice ()
  (tadidy-lot-d-test--with-palace 3
    (let* ((got nil)
           (keep (lambda (f) (setq got f))))
      ;; No choice yet: the panel, with a tile for each palace.
      (with-temp-file (expand-file-name "atlas.org" tadidy-rooms-directory)
        (insert "#+TITLE: Atlas\n#+TADIDY_ROOM: district\n"))
      (with-temp-file (expand-file-name "ecole.org" tadidy-rooms-directory)
        (insert "#+TITLE: École\n#+TADIDY_ROOM: palace\n* Entrée\n"))
      (tadidy--day-palace keep)
      (should-not got)
      (should (equal "Palais du jour" (plist-get (rary-panel) :title)))
      (should (equal '("École" "Maison") (tadidy-test--labels 'palace)))
      (should (equal (tadidy-asset-file 'palace-door (tadidy--dark-p))
                     (plist-get (tadidy-test--option 'palace "Maison") :image)))
      (should (equal "Choisir" (plist-get (cadr (plist-get (rary-panel) :buttons)) :label)))
      ;; Annuler keeps nothing.
      (tadidy-test--press 'back)
      (should-not got)
      (should-not (plist-get (tadidy--state) :day-palace))
      ;; Choisir keeps the choice in the state.
      (tadidy--day-palace keep)
      (tadidy-test--press 'choose 'palace room)
      (should (equal room got))
      (should (equal room (plist-get (tadidy--state) :day-palace)))
      ;; The next use takes the state, with no panel.
      (setq got nil)
      (tadidy--day-palace keep)
      (should-not (rary-panel))
      (should (equal room got))
      ;; The option wins over the state.
      (let ((tadidy-day-palace (expand-file-name "ecole.org" tadidy-rooms-directory)))
        (tadidy--day-palace keep)
        (should (equal tadidy-day-palace got)))
      ;; A palace that is gone: the panel again.
      (tadidy--state-put :day-palace (expand-file-name "parti.org" tadidy-rooms-directory))
      (tadidy--day-palace keep)
      (should (equal "Palais du jour" (plist-get (rary-panel) :title)))
      (rary-hide-panel)
      ;; In a palace, the menu line Palais du jour chooses it.
      (tadidy-rooms2-test--enter room 'palace)
      (tadidy--place-menu)
      (should (equal "Choisir celui-ci" (plist-get (tadidy-test--option 'do "Palais du jour") :detail)))
      (tadidy-test--press 'run 'do 'day)
      (should (equal room (plist-get (tadidy--state) :day-palace)))
      (tadidy--place-menu)
      (should (plist-get (tadidy-test--option 'do "Palais du jour") :disabled))
      (rary-hide-panel))))

(ert-deftest tadidy-lot-d-test-no-palace ()
  (tadidy-rooms-test--with-game
    (let ((got nil))
      (tadidy--day-palace (lambda (f) (setq got f)))
      (should-not got)
      (should-not (rary-panel))
      (should (equal "Créez d'abord un palais : clic droit sur un jour, Nouvelle salle…" (tadidy-test--toast))))))

(ert-deftest tadidy-lot-d-test-tidy ()
  (tadidy-lot-d-test--with-palace 9
    (tadidy--state-put :day-palace room)
    (tadidy--room-buffer room)
    (let ((agenda (tadidy-test--read file))
          (palace (tadidy-rooms2-test--text room))
          (walks 0))
      ;; The line of the menu of a day.
      (tadidy--menu nil 100 0)
      (should (tadidy-test--option 'do "Ranger la journée dans le palais"))
      (should (equal "Ranger la journée dans le palais"
                     (nth (1+ (cl-position "Nouvelle salle…" (tadidy-test--labels 'do) :test #'equal))
                          (tadidy-test--labels 'do))))
      (cl-letf (((symbol-function 'tadidy-walk) (lambda () (cl-incf walks))))
        (tadidy-test--press 'run 'do 'tidy))
      ;; The memories: the 8 titles on the objects 1 to 8, object 9 empty.
      (should (equal (append tadidy-lot-d-test--titles '(nil)) (tadidy-lot-d-test--memories room)))
      (should (equal "Journée rangée : 8 tâches sur 9 objets" (tadidy-test--toast)))
      ;; The player is in the palace, and the free walk started.
      (should (eq 'palace (plist-get (car tadidy--places) :kind)))
      (should (= 1 walks))
      ;; The tasks of Org do not change.
      (should (equal agenda (tadidy-test--read file)))
      ;; One undo step puts the palace back.
      (tadidy-undo)
      (should (equal palace (tadidy-rooms2-test--text room)))
      (should (equal agenda (tadidy-test--read file))))))

(ert-deftest tadidy-lot-d-test-few-landmarks ()
  (tadidy-lot-d-test--with-palace 3
    (tadidy--state-put :day-palace room)
    (cl-letf (((symbol-function 'tadidy-walk) #'ignore))
      (tadidy--tidy-day tadidy-test--date))
    (should (equal (seq-take tadidy-lot-d-test--titles 3) (tadidy-lot-d-test--memories room)))
    ;; The toast gives the titles that are not put.
    (should (equal "Journée rangée : 3 tâches sur 8 · 5 sans objet" (tadidy-test--toast)))))

(ert-deftest tadidy-lot-d-test-morning ()
  (tadidy-lot-d-test--with-palace 9
    (tadidy--state-put :day-palace room)
    (let ((days nil))
      (tadidy--morning)
      (should (equal '("Ranger la journée dans le palais" "Commencer la journée")
                     (mapcar (lambda (b) (plist-get b :label)) (plist-get (rary-panel) :buttons))))
      (should (equal "p" (plist-get (car (plist-get (rary-panel) :buttons)) :hint)))
      (cl-letf (((symbol-function 'tadidy--tidy-day) (lambda (date) (push date days))))
        (tadidy-test--press 'other))
      (should-not (rary-panel))
      (should (equal (list tadidy-test--date) days)))))

;;; tadidy-lot-d-test.el ends here
