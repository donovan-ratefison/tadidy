;;; tadidy-clock-test.el --- Tests of the Org clock in the game  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the Org clock in the game: the target of
;; `tadidy-clock-in', the toasts and their buttons, the time bar of a
;; world and of a workshop, the dim layer, the herald of a world on the
;; road, the clock badge, the time chip, the panel at the exit and the
;; Org keys.  The tests do not depend on the date and the hour: they
;; move `org-clock-start-time' back to make a session.  Each test
;; stops the clock at its end.  Run with "make test", after
;; test/tadidy-test.el, test/tadidy-chords-test.el,
;; test/tadidy-rooms-test.el, test/tadidy-rooms2-test.el and
;; test/tadidy-world-test.el: the tests use their macros.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defconst tadidy-clock-test--world
  "#+TITLE: Atlas
#+TADIDY_ROOM: world
* Un
:LOGBOOK:
CLOCK: [2026-10-01 Thu 09:00]--[2026-10-01 Thu 10:30] =>  1:30
:END:
** Deux
:PROPERTIES:
:Effort: 0:30
:END:
:LOGBOOK:
CLOCK: [2026-10-02 Fri 14:00]--[2026-10-02 Fri 14:20] =>  0:20
:END:
* Trois
"
  "The world of the tests: three headings, 1 h 50 of CLOCK lines, an Effort of 30 min.")

(defmacro tadidy-clock-test--with-world (&rest body)
  "Run BODY in the game of the fixture with the world atlas.org, then stop the clock.
See `tadidy-rooms2-test--with-room'.  The variable `room' is the file."
  (declare (indent 0))
  `(tadidy-rooms2-test--with-room "atlas.org" tadidy-clock-test--world
     (unwind-protect
         (let ((inhibit-message t))
           ,@body)
       (tadidy-clock-test--stop))))

(defun tadidy-clock-test--stop ()
  "Stop the Org clock with no CLOCK line left, when it runs."
  (when (org-clocking-p)
    (let ((inhibit-message t))
      (ignore-errors (org-clock-cancel))))
  (when (org-clocking-p)
    (move-marker org-clock-marker nil)
    (move-marker org-clock-hd-marker nil)))

(defun tadidy-clock-test--select (id)
  "Select item ID, or no item when ID is nil.  The player is near no item."
  (setq tadidy--at nil)
  (let ((tadidy--quiet t))
    (rary-select (and id (list id)))))

(defun tadidy-clock-test--ago (minutes)
  "Move the start of the running Org clock MINUTES back."
  (setq org-clock-start-time (time-subtract nil (* 60 minutes))))

(defun tadidy-clock-test--hud (regexp)
  "Return the text of the first HUD item that matches REGEXP, or nil."
  (seq-some (lambda (it) (and (stringp (car it)) (string-match-p regexp (car it)) (car it))) rary--hud))

(defun tadidy-clock-test--hud-image-p (asset)
  "Return non-nil when the HUD has the image of ASSET."
  (seq-some (lambda (it) (equal (plist-get (nthcdr 6 it) :image) (tadidy-asset-file asset (tadidy--dark-p))))
            rary--hud))

(defun tadidy-clock-test--caps ()
  "Return the texts of the key caps of the time bar."
  (let ((cap (tadidy-asset-file 'keycap (tadidy--dark-p)))
        caps)
    (cl-loop for (it next) on rary--hud
             when (equal (plist-get (nthcdr 6 it) :image) cap)
             do (push (car next) caps))
    (nreverse caps)))

(defun tadidy-clock-test--dim-p ()
  "Return non-nil when the decor ends with the dim layer of the place."
  (equal '(-1e6 -1e6 1e6 1e6 0) (nth 2 (car (last rary--decor)))))

(defun tadidy-clock-test--open-clock-p (file)
  "Return non-nil when FILE has a CLOCK line without its end."
  (with-current-buffer (find-buffer-visiting file)
    (save-excursion
      (goto-char (point-min))
      (re-search-forward "^[ \t]*CLOCK: \\[[^]]*\\][ \t]*$" nil t))))

(defun tadidy-clock-test--clocked ()
  "Return the title of the heading of the running Org clock, or nil."
  (and (org-clocking-p)
       (org-with-point-at org-clock-hd-marker (org-get-heading t t t t))))

;;;; Target of the clock in

(ert-deftest tadidy-clock-test-target-road ()
  (tadidy-clock-test--with-world
    ;; On the road: the selected entry, with the toast and its button Annuler.
    (tadidy-clock-test--select (tadidy-rooms-test--item "Lire RFC"))
    (tadidy-clock-in)
    (should (equal "Lire RFC" (tadidy-clock-test--clocked)))
    (should (equal "Chrono lancé : Lire RFC" (tadidy-test--toast)))
    (should (equal "Annuler" (plist-get rary-toast--props :action)))
    (should (tadidy-clock-test--open-clock-p file))
    ;; Annuler: org-clock-cancel, no CLOCK line left.
    (funcall (plist-get rary-toast--props :callback))
    (should-not (org-clocking-p))
    (should-not (tadidy-clock-test--open-clock-p file))
    (should-not (string-search "CLOCK:" (tadidy-rooms-test--org)))
    ;; No entry: a toast.
    (tadidy-clock-test--select nil)
    (tadidy-clock-in)
    (should-not (org-clocking-p))
    (should (equal "Approchez une entrée pour pointer" (tadidy-test--toast)))))

(ert-deftest tadidy-clock-test-target-world ()
  (tadidy-clock-test--with-world
    (tadidy-world-test--enter room)
    ;; No object near: the object nearest to the player, in the file of
    ;; the world, so that the world is lit.
    (tadidy-clock-test--select nil)
    (tadidy-clock-in)
    (should (member (tadidy-clock-test--clocked) '("Un" "Deux" "Trois" "Quatre")))
    (should (tadidy--chrono-in-place-p (car tadidy--places)))
    (org-clock-cancel)
    ;; The object near the player.
    (tadidy-clock-test--select (tadidy-rooms-test--item "Deux"))
    (tadidy-clock-in)
    (should (equal "Deux" (tadidy-clock-test--clocked)))
    (should (equal "Chrono lancé : Deux" (tadidy-test--toast)))))

(ert-deftest tadidy-clock-test-target-world-entry ()
  (tadidy-clock-test--with-world
    ;; A world opened by an entry with TADIDY_ROOM, no object near: the
    ;; nearest object of the world, not the entry of the road.
    (tadidy-rooms-test--put "* TODO Appeler Rado" "TADIDY_ROOM" "atlas.org")
    (tadidy-rooms-test--stand (tadidy-rooms-test--item "Appeler Rado"))
    (tadidy-up)
    (should (tadidy--in-world-p))
    (tadidy-clock-test--select nil)
    (tadidy-clock-in)
    (should-not (equal "Appeler Rado" (tadidy-clock-test--clocked)))
    (should (tadidy--chrono-in-place-p (car tadidy--places)))))

(ert-deftest tadidy-clock-test-target-workshop ()
  (tadidy-clock-test--with-world
    (tadidy-rooms-test--enter-workshop)
    ;; A floor.
    (tadidy-clock-test--select (tadidy-rooms-test--item "Sauvegarde"))
    (tadidy-clock-in)
    (should (equal "Sauvegarde" (tadidy-clock-test--clocked)))
    (tadidy-clock-out)
    ;; A check box is not a heading: the entry of the workshop.
    (tadidy-clock-test--select (tadidy-rooms-test--item "Prévenir l'équipe"))
    (tadidy-clock-in)
    (should (equal "Migration DB" (tadidy-clock-test--clocked)))
    (tadidy-clock-out)
    ;; No item: the entry of the workshop.
    (tadidy-clock-test--select nil)
    (tadidy-clock-in)
    (should (equal "Migration DB" (tadidy-clock-test--clocked)))))

;;;; Clock out

(ert-deftest tadidy-clock-test-out ()
  (tadidy-clock-test--with-world
    ;; No clock.
    (tadidy-clock-out)
    (should (equal "Aucun chrono en cours" (tadidy-test--toast)))
    ;; The minutes of the session, then Reprendre clocks in again.
    (tadidy-clock-test--select (tadidy-rooms-test--item "Lire RFC"))
    (tadidy-clock-in)
    (tadidy-clock-test--ago 42)
    (tadidy-clock-out)
    (should-not (org-clocking-p))
    (should (equal "42 min sur Lire RFC" (tadidy-test--toast)))
    (should (equal "Reprendre" (plist-get rary-toast--props :action)))
    (funcall (plist-get rary-toast--props :callback))
    (should (equal "Lire RFC" (tadidy-clock-test--clocked)))
    (should (equal "Chrono lancé : Lire RFC" (tadidy-test--toast)))
    ;; Above 59 minutes: hours.
    (tadidy-clock-test--ago 65)
    (tadidy-clock-out)
    (should (equal "1 h 05 sur Lire RFC" (tadidy-test--toast)))
    ;; Two closed CLOCK lines, no open one.
    (should-not (tadidy-clock-test--open-clock-p file))
    (should (= 2 (with-temp-buffer
                   (insert (tadidy-rooms-test--org))
                   (goto-char (point-min))
                   (how-many "^[ \t]*CLOCK: \\[.*\\]--\\[.*\\] =>"))))))

;;;; Time bar and dim layer

(ert-deftest tadidy-clock-test-time-bar ()
  (tadidy-clock-test--with-world
    (tadidy-world-test--enter room)
    ;; No clock: Séance 0:00, the total of the file, the key of org-clock-in, a dim place.
    (should (tadidy-clock-test--hud "\\`[0-2][0-9]:[0-5][0-9] · Séance 0:00 · Total 1 h 50\\'"))
    (should (tadidy-clock-test--hud "\\`Pointer l'entrée\\'"))
    (should (equal '("C-c" "C-x" "C-i") (tadidy-clock-test--caps)))
    (should (eq 'tadidy-clock-in (nth 4 tadidy--chrono-box)))
    (should-not (tadidy-clock-test--hud-image-p 'chrono-arc))
    (should (= 1.0 tadidy--dim))
    (should (tadidy-clock-test--dim-p))
    (should (= (if (tadidy--dark-p) 0.3 0.2) (nth 1 (nth 3 (car (last rary--decor))))))
    ;; The title stays the first item of the HUD.
    (should (equal "Jeudi 8 octobre › Atlas" (car (nth 0 rary--hud))))
    ;; Clock in here: the lights come on, the key of org-clock-out.
    (tadidy-clock-test--select (tadidy-rooms-test--item "Deux"))
    (tadidy-clock-in)
    (should (= 0.0 tadidy--dim))
    (should-not (tadidy-clock-test--dim-p))
    (tadidy-clock-test--ago 18)
    (tadidy--set-hud)
    (should (tadidy-clock-test--hud "· Séance 0:18 · Total 2 h 08\\'"))
    (should (tadidy-clock-test--hud "\\`Pointer la sortie\\'"))
    (should (equal '("C-c" "C-x" "C-o") (tadidy-clock-test--caps)))
    (should (eq 'tadidy-clock-out (nth 4 tadidy--chrono-box)))
    ;; The sun on its arc, orange after the Effort of 30 min.
    (should (tadidy-clock-test--hud-image-p 'chrono-arc))
    (should (tadidy-clock-test--hud-image-p 'chrono-sun))
    (tadidy-clock-test--ago 40)
    (tadidy--set-hud)
    (should (tadidy-clock-test--hud-image-p 'chrono-sun-late))
    ;; A click on the caps runs their command.
    (pcase-let ((`(,x0 ,_ ,y0) tadidy--chrono-box))
      (cl-letf (((symbol-function 'rary--event-xy) (lambda (_) (cons (1+ x0) (1+ y0)))))
        (should (tadidy--chrono-click nil))))
    (should-not (org-clocking-p))
    (should (equal "40 min sur Deux" (tadidy-test--toast)))
    (should (= 1.0 tadidy--dim))
    (should (tadidy-clock-test--dim-p))
    ;; The clock runs elsewhere: the key of org-clock-in, Pointer ici.
    (org-with-point-at (plist-get (tadidy--item (tadidy-rooms-test--item "Un")) :marker)
      (org-clock-in))
    (let ((file-marker (with-current-buffer (find-buffer-visiting file)
                         (goto-char (point-min))
                         (search-forward "* TODO Lire RFC")
                         (point-marker))))
      (org-with-point-at file-marker
        (org-clock-in)))
    (tadidy--set-hud)
    (should (tadidy-clock-test--hud "· Séance 0:00 · Total 1 h 50\\'"))
    (should (tadidy-clock-test--hud "\\`Pointer ici\\'"))
    (should (tadidy-clock-test--hud "\\`Chrono : Lire RFC ailleurs\\'"))
    (should (equal '("C-c" "C-x" "C-i") (tadidy-clock-test--caps)))))

(ert-deftest tadidy-clock-test-workshop-bar ()
  (tadidy-clock-test--with-world
    (tadidy-rooms-test--enter-workshop)
    (should (tadidy-clock-test--hud "· Séance 0:00 · Total 0 min\\'"))
    (should (tadidy-clock-test--dim-p))
    ;; A floor is in the workshop: the clock runs here.
    (tadidy-clock-test--select (tadidy-rooms-test--item "Bascule"))
    (tadidy-clock-in)
    (tadidy-clock-test--ago 5)
    (tadidy--set-hud)
    (should (tadidy-clock-test--hud "· Séance 0:05 · Total 5 min\\'"))
    (should-not (tadidy-clock-test--dim-p))))

(ert-deftest tadidy-clock-test-no-bar-elsewhere ()
  (tadidy-clock-test--with-world
    ;; The road and the sewer have no time bar and no dim layer.
    (should-not (tadidy-clock-test--hud "Séance"))
    (tadidy--enter (list :kind 'sewer))
    (should-not (tadidy-clock-test--hud "Séance"))
    (should-not tadidy--dim)
    (should-not tadidy--chrono-box)))

;;;; Road: herald, badge, chip

(ert-deftest tadidy-clock-test-herald ()
  (tadidy-clock-test--with-world
    (let ((district (expand-file-name "projet.org" tadidy-rooms-directory)))
      (with-temp-file district
        (insert "#+TITLE: Projet\n#+TADIDY_ROOM: district\n* TODO Plan\n"))
      (tadidy-rooms-test--put "* TODO Appeler Rado" "TADIDY_ROOM" "atlas.org")
      (tadidy-rooms-test--put "* TODO Lire RFC" "TADIDY_ROOM" "projet.org")
      (let* ((rado (tadidy-rooms-test--item "Appeler Rado"))
             (herald (concat rado "-door"))
             (lire (tadidy-rooms-test--item "Lire RFC")))
        ;; A world: a herald in place of the door, with the same way in.
        (should (equal room (plist-get (tadidy--item rado) :herald)))
        (should (eq 'herald (plist-get (plist-get (gethash herald tadidy--nodes) :data) :herald)))
        (should (equal (tadidy-asset-file 'herald) (rary-node-image (rary-node herald))))
        (should (equal rado (tadidy--item-id herald)))
        ;; A district keeps its door.
        (should-not (plist-get (tadidy--item lire) :herald))
        (should (equal (tadidy-asset-file 'room-door) (rary-node-image (rary-node (concat lire "-door")))))
        ;; Near it, the herald raises its scroll, and the bubble gives the world.
        (tadidy--react rado)
        (should (equal (tadidy-asset-file 'herald-raise) (rary-node-image (rary-node herald))))
        (should (equal "0/3 complet · Total 1 h 50 · Atlas" (tadidy--herald-text room)))
        (tadidy--react nil)
        (should (equal (tadidy-asset-file 'herald) (rary-node-image (rary-node herald))))
        ;; The clock runs in the world: the herald has its lantern.
        (with-current-buffer (find-file-noselect room)
          (goto-char (point-min))
          (search-forward "* Trois")
          (org-clock-in))
        (tadidy--build t)
        (should (equal (tadidy-asset-file 'herald-lit)
                       (rary-node-image (rary-node (concat (tadidy-rooms-test--item "Appeler Rado") "-door")))))
        ;; The herald opens the world.
        (tadidy-rooms-test--stand (tadidy-rooms-test--item "Appeler Rado"))
        (tadidy-up)
        (should (tadidy--in-world-p))))))

(ert-deftest tadidy-clock-test-badge-and-chip ()
  (tadidy-clock-test--with-world
    (should-not (seq-find (lambda (b) (eq 'chrono (plist-get b :key))) (cadr (rary-toolbar))))
    (tadidy-clock-test--select (tadidy-rooms-test--item "Lire RFC"))
    ;; The Org key of org-clock-in runs tadidy-clock-in.
    (should (eq 'tadidy-org-key (key-binding (kbd "C-c C-x C-i"))))
    (should (equal '(tadidy-clock-in org-clock-in t) (cdr (tadidy-chords-test--org-key "C-c C-x TAB"))))
    (execute-kbd-macro (kbd "C-c C-x C-i"))
    (should (equal "Lire RFC" (tadidy-clock-test--clocked)))
    ;; The clock badge on the entry.
    (should (rary-node (concat (tadidy-rooms-test--item "Lire RFC") "-badge-clock")))
    (should-not (rary-node (concat (tadidy-rooms-test--item "Rapport") "-badge-clock")))
    ;; The time chip, at the left of the progress.
    (tadidy-clock-test--ago 42)
    (tadidy--set-hud)
    (let* ((buttons (cadr (rary-toolbar)))
           (chip (seq-position buttons 'chrono (lambda (b key) (eq key (plist-get b :key))))))
      (should chip)
      (should (eq 'progress (plist-get (nth (1+ chip) buttons) :key)))
      (should (equal "0:42" (plist-get (nth chip buttons) :badge)))
      (should (equal "Chrono : Lire RFC · C-c C-x C-j" (plist-get (nth chip buttons) :tip))))
    ;; The Org key of org-clock-out.
    (execute-kbd-macro (kbd "C-c C-x C-o"))
    (should-not (org-clocking-p))
    (should-not (rary-node (concat (tadidy-rooms-test--item "Lire RFC") "-badge-clock")))
    (should-not (seq-find (lambda (b) (eq 'chrono (plist-get b :key))) (cadr (rary-toolbar))))))

(ert-deftest tadidy-clock-test-goto ()
  (tadidy-clock-test--with-world
    (tadidy-clock-goto)
    (should (equal "Aucun chrono en cours" (tadidy-test--toast)))
    ;; A heading of a world: the player enters the world and goes to its object.
    (with-current-buffer (find-file-noselect room)
      (goto-char (point-min))
      (search-forward "* Trois")
      (org-clock-in))
    (tadidy-clock-goto)
    (should (tadidy--in-world-p))
    (should (equal "Trois" (plist-get (tadidy--item tadidy--at) :title)))))

;;;; Exit with a running clock

(ert-deftest tadidy-clock-test-exit-panel ()
  (tadidy-clock-test--with-world
    (tadidy-world-test--enter room)
    ;; No clock here: no question.
    (tadidy-leave)
    (should-not tadidy--places)
    ;; Pointer la sortie: the clock stops, the player leaves.
    (tadidy-world-test--enter room)
    (tadidy-clock-test--select (tadidy-rooms-test--item "Un"))
    (tadidy-clock-in)
    (tadidy-leave)
    (should (equal "Le chrono tourne" (plist-get (rary-panel) :title)))
    (should (tadidy--in-world-p))
    (tadidy-test--press 'out)
    (should-not (org-clocking-p))
    (should-not tadidy--places)
    ;; Laisser tourner: the player leaves, the clock runs.
    (tadidy-world-test--enter room)
    (tadidy-clock-test--select (tadidy-rooms-test--item "Un"))
    (tadidy-clock-in)
    (tadidy-escape)
    (should (rary-panel))
    (tadidy-test--press 'go)
    (should (equal "Un" (tadidy-clock-test--clocked)))
    (should-not tadidy--places)
    ;; Échap on the panel: the player stays.
    (tadidy-world-test--enter room)
    (tadidy-leave)
    (should (rary-panel))
    (rary-panel-cancel)
    (should-not (rary-panel))
    (should (tadidy--in-world-p))
    (should (equal "Un" (tadidy-clock-test--clocked)))
    ;; The way to the road at once asks nothing.
    (tadidy--to-road)
    (should-not tadidy--places)))

(provide 'tadidy-clock-test)
;;; tadidy-clock-test.el ends here
