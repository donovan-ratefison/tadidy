;;; tadidy-rituals-test.el --- Tests of the rituals and the sky of tasks  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the sky of the tasks without a date, of the drags to
;; the road and to the sky, of the morning and the evening rituals, of
;; the sweep with its single undo step, of the load of the day and of
;; the reminder.  Run with "make test", after test/tadidy-test.el: the
;; tests use its macros on the fixture.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defconst tadidy-rituals-test--tasks
  "* TODO Ranger le garage
* TODO [#A] Payer les impôts
:PROPERTIES:
:Effort: 3:00
:END:
* TODO Ancienne tâche
SCHEDULED: <2026-10-05 Mon 08:00>
* TODO Échéance passée
DEADLINE: <2026-10-06 Tue>
* DONE Vieille chose faite
* Note sans mot-clé
"
  "Tasks added to the copy of the fixture: two without a date, two late.")

(defmacro tadidy-rituals-test--with-game (&rest body)
  "Run BODY in the game of the fixture day, see `tadidy-test--with-game'.
The copy of the fixture gets `tadidy-rituals-test--tasks'.  The state
file is in the directory of the copy."
  (declare (indent 0))
  `(tadidy-test--with-game
     (let ((tadidy--state-file (expand-file-name "state.eld" dir))
           (tadidy--state-cache nil)
           (inhibit-message t))
       (tadidy-rituals-test--append file tadidy-rituals-test--tasks)
       (unwind-protect
           (progn ,@body)
         (when-let* ((buf (find-buffer-visiting (concat file "_archive"))))
           (with-current-buffer buf
             (set-buffer-modified-p nil))
           (kill-buffer buf))))))

(defun tadidy-rituals-test--append (file text)
  "Add TEXT at the end of the Org FILE, save it, and draw the game again."
  (with-current-buffer (find-buffer-visiting file)
    (goto-char (point-max))
    (insert text)
    (save-buffer))
  (tadidy--build t))

(defun tadidy-rituals-test--titles (entries)
  "Return the titles of ENTRIES."
  (mapcar (lambda (e) (plist-get e :title)) entries))

(defun tadidy-rituals-test--sky-drop (id x y)
  "Drag the sky node ID: the center of its image goes to the world point X, Y.
The press and the moves come from `tadidy-mouse-down', as for a mouse."
  (let* ((n (gethash (tadidy--sky-main id) tadidy--nodes))
         (cx (+ (plist-get n :x) (/ (plist-get n :w) 2.0)))
         (cy (+ (plist-get n :y) (/ (plist-get n :h) 2.0))))
    (cl-letf (((symbol-function 'rary--event-xy) (lambda (_) '(0 . 0)))
              ((symbol-function 'rary-hit) (lambda (&rest _) (list 'node id 'body)))
              ((symbol-function 'rary-pixel-to-world) (lambda (&rest _) (cons cx cy)))
              ((symbol-function 'tadidy--track-mouse)
               (lambda (_ fn) (if (eq x 'click) 'click (funcall fn (cons x y)) (cons x y)))))
      (tadidy-mouse-down (list 'down-mouse-1 (list (selected-window) 1 '(0 . 0) 0))))))

;;;; Sky of tasks

(ert-deftest tadidy-rituals-test-read-tasks ()
  (tadidy-rituals-test--with-game
    (let* ((tasks (tadidy--tasks))
           (reads 0)
           (read (symbol-function 'tadidy--read-tasks)))
      ;; Without a date: open TODO only, priority first.  No habit, no
      ;; done entry, no entry without a keyword, no dated entry.
      (should (equal '("Payer les impôts" "Ranger le garage") (tadidy-rituals-test--titles (car tasks))))
      (should (eq 'sky (plist-get (cadr (car tasks)) :kind)))
      (should (eq 'monster (tadidy-asset-for (car (car tasks)))))
      ;; Late: SCHEDULED or DEADLINE before today, the oldest first.
      (should (equal '("Ancienne tâche" "Échéance passée") (tadidy-rituals-test--titles (cdr tasks))))
      (should (equal '(scheduled deadline) (mapcar (lambda (e) (plist-get e :kind)) (cdr tasks))))
      (should (= (calendar-absolute-from-gregorian '(10 5 2026)) (plist-get (cadr tasks) :abs)))
      ;; The cache: no read while the file does not change.
      (cl-letf (((symbol-function 'tadidy--read-tasks)
                 (lambda (f) (cl-incf reads) (funcall read f))))
        (tadidy--tasks)
        (should (= 0 reads))
        (tadidy-rituals-test--append file "* TODO Nouvelle idée\n")
        (should (member "Nouvelle idée" (tadidy-rituals-test--titles (car (tadidy--tasks)))))
        (should (= 1 reads))))))

(ert-deftest tadidy-rituals-test-sky-nodes ()
  (tadidy-rituals-test--with-game
    ;; Two clouds with the images of the tasks: not items, not platforms.
    (should (equal "Payer les impôts" (plist-get (tadidy--sky-entry "sky0") :title)))
    (should (equal "Ranger le garage" (plist-get (tadidy--sky-entry "sky1-c") :title)))
    (should (rary-node "sky1"))
    (should-not (tadidy--item "sky0"))
    (should-not (rary-node "sky-more"))
    (should (string-suffix-p "monster.svg" (rary-node-image (rary-node "sky0"))))
    (should (< (rary-node-y (rary-node "sky0")) -700))
    (should-not (seq-some (lambda (s) (< (nth 2 s) -600)) (plist-get tadidy--world :surfaces)))
    ;; The sky follows the day at the center of the view.
    (tadidy-next-day)
    (should (= 1 (car tadidy--sky-shown)))
    (should (> (rary-node-x (rary-node "sky0")) (tadidy--day-width)))
    (tadidy-previous-day)
    ;; The popover of a cloud, and its buttons.
    (tadidy--hover (list 'node "sky1-c" 'body) 0 0)
    (should (equal "sky1" (rary-popover)))
    (tadidy--popover-click "sky1" 'sky-today)
    (should (string-match-p "\\* TODO Ranger le garage\nSCHEDULED: <2026-10-08 [^ >]+>"
                            (tadidy-test--read file)))
    (should (equal "Planifié au jeu. 8 octobre : Ranger le garage" (tadidy-test--toast)))
    (should (equal '("Payer les impôts") (tadidy-rituals-test--titles (nth 1 tadidy--sky-shown))))
    (tadidy-undo)
    (should (equal "Ranger le garage" (plist-get (tadidy--sky-entry "sky1") :title)))
    ;; More than 8 tasks: a cloud "+N" that opens the panel of all.
    (tadidy-rituals-test--append
     file (mapconcat (lambda (i) (format "* TODO Idée %d\n" i)) (number-sequence 1 9) ""))
    (should (rary-node "sky7"))
    (should-not (rary-node "sky8"))
    (should (string-search ">+3<" (rary-node-text (rary-node "sky-more-n"))))
    (tadidy-rituals-test--sky-drop "sky-more" 'click nil)
    (should (equal "À planifier" (plist-get (rary-panel) :title)))
    (should (= 11 (length (tadidy-test--labels 'sky))))
    (rary-hide-panel)))

(ert-deftest tadidy-rituals-test-sky-drag ()
  (tadidy-rituals-test--with-game
    (let ((read (lambda () (tadidy-test--read file))))
      ;; On the road: SCHEDULED on that day at that time.
      (tadidy-rituals-test--sky-drop "sky1" (tadidy-time-x 600) -10)
      (should (string-match-p "\\* TODO Ranger le garage\nSCHEDULED: <2026-10-08 [^ >]+ 10:00>"
                              (funcall read)))
      (should (equal "Planifié au jeu. 8 octobre à 10:00 : Ranger le garage" (tadidy-test--toast)))
      (should (tadidy-test--node-of "Ranger le garage"))
      ;; On the zone of the clouds of the day: SCHEDULED without a time.
      (tadidy-rituals-test--sky-drop "sky0" (tadidy-time-x 700 1) -250)
      (should (string-match-p "\\* TODO \\[#A\\] Payer les impôts\nSCHEDULED: <2026-10-09 [^ >]+>\n"
                              (funcall read)))
      (tadidy-undo)
      ;; In the sky or out of the hours: nothing changes.
      (let ((before (funcall read)))
        (tadidy-rituals-test--sky-drop "sky0" (tadidy-time-x 700) -900)
        (should (equal before (funcall read)))
        (tadidy-rituals-test--sky-drop "sky0" 100 -10)
        (should (equal before (funcall read)))
        (should (equal "Hors des heures de la journée : rien ne change" (tadidy-test--toast)))
        (should (= (plist-get (gethash "sky0" tadidy--nodes) :x) (rary-node-x (rary-node "sky0"))))))))

(ert-deftest tadidy-rituals-test-drag-to-sky ()
  (tadidy-rituals-test--with-game
    (let ((read (lambda () (tadidy-test--read file)))
          (top (- (tadidy--sky-line) 100)))
      ;; The text of the drag says it.
      (let* ((id (tadidy-test--node-of "Lire RFC"))
             (n (rary-node id)))
        (setq tadidy--dragging t)
        (rary-move-node id (rary-node-x n) (- top (rary-node-h n)))
        (should (string-search ">À planifier<" (rary-node-text (rary-node "drag"))))
        (setq tadidy--dragging nil)
        (rary-delete-node "drag"))
      ;; An open task loses SCHEDULED and DEADLINE: it is in the sky.
      (tadidy-test--drag "Lire RFC" 660 top)
      (should (string-search "* TODO Lire RFC\n\n" (funcall read)))
      (should (equal "À planifier : Lire RFC" (tadidy-test--toast)))
      (should (member "Lire RFC" (tadidy-rituals-test--titles (nth 1 tadidy--sky-shown))))
      (tadidy-test--drag "Double" 1020 top)
      (should (string-search "* TODO Double\n" (funcall read)))
      (should-not (string-match-p "Double\n\\(DEADLINE\\|SCHEDULED\\)" (funcall read)))
      ;; Refusals: an appointment, a habit, an entry that is not a task.
      (let ((before (funcall read)))
        (pcase-dolist (`(,title ,minutes ,why)
                       '(("MEETING with Zoé" 630 "Rendez-vous à date fixe : son horodatage reste, modifiez-le dans Org")
                         ("Déjeuner" 780 "Rendez-vous à date fixe : son horodatage reste, modifiez-le dans Org")
                         ("Sport" 420 "Une habitude garde sa date")
                         ("Rapport" 960 "Seule une tâche ouverte va dans le ciel")))
          (let ((id (tadidy-test--drag title minutes top)))
            (should (equal why (tadidy-test--toast)))
            (should (= (plist-get (gethash id tadidy--nodes) :y) (rary-node-y (rary-node id))))))
        (should (equal before (funcall read))))
      ;; A drop on a platform of level 3 still gives the time of its x.
      (tadidy-test--drag "Envoyer devis client" 900 (* -3 tadidy-level-height))
      (should (string-match-p "Envoyer devis client\nSCHEDULED: <2026-10-08 [^ >]+ 15:00>" (funcall read))))))

;;;; Rituals

(ert-deftest tadidy-rituals-test-morning ()
  (tadidy-rituals-test--with-game
    (let ((read (lambda () (tadidy-test--read file)))
          (reviews 0))
      (tadidy--morning)
      (should (equal "Votre journée" (plist-get (rary-panel) :title)))
      (should (string-search "Charge : " (plist-get (rary-panel) :subtitle)))
      (should (string-match-p "/weather-[a-z]+\\(-dark\\)?\\.svg\\'" (plist-get (rary-panel) :image)))
      (should (equal '("Ancienne tâche" "Échéance passée") (tadidy-test--labels 'late)))
      (should (equal '("Payer les impôts" "Ranger le garage") (tadidy-test--labels 'sky)))
      (should (equal "Prévue le lun. 5 octobre" (plist-get (tadidy-test--option 'late "Ancienne tâche") :detail)))
      ;; The first row is chosen.  A choice in a list clears the other list.
      (should (eql 0 (plist-get (tadidy-test--item 'late) :value)))
      (tadidy-test--set 'sky 3)
      (should-not (plist-get (tadidy-test--item 'late) :value))
      (should (eql 3 (plist-get (tadidy-test--item 'sky) :value)))
      ;; The buttons act on the chosen row and keep the panel.
      (funcall rary-panel--callback 'today (rary-panel-values))
      (should (string-match-p "Ranger le garage\nSCHEDULED: <2026-10-08 [^ >]+>" (funcall read)))
      (should (equal '("Payer les impôts") (tadidy-test--labels 'sky)))
      ;; Without a keyword of a dropped task in the file: Archiver.
      (tadidy-test--set 'late 0)
      (let ((buttons (plist-get (car (plist-get (car (last (plist-get (rary-panel) :sections))) :items))
                                :buttons)))
        (should (equal '("Aujourd'hui" "Demain" "Autre date…" "Archiver")
                       (mapcar (lambda (b) (plist-get b :label)) buttons)))
        (should (equal '("a" "d" "o" "x") (mapcar (lambda (b) (plist-get b :hint)) buttons))))
      (funcall rary-panel--callback 'drop (rary-panel-values))
      (should-not (string-search "Ancienne tâche" (funcall read)))
      ;; No toast on a panel: the echo area says it.
      (should (string-search "Archivé : Ancienne tâche"
                             (with-current-buffer (messages-buffer) (buffer-string))))
      (should (equal '("Échéance passée") (tadidy-test--labels 'late)))
      ;; Demain keeps the kind of the date: the DEADLINE moves.
      (funcall rary-panel--callback 'tomorrow (rary-panel-values))
      (should (string-match-p "Échéance passée\nDEADLINE: <2026-10-09 [^ >]+>" (funcall read)))
      (should (equal 'text (plist-get (car (plist-get (car (plist-get (rary-panel) :sections)) :items)) :type)))
      ;; « Commencer la journée » closes the panel and starts the review.
      (cl-letf (((symbol-function 'tadidy-review) (lambda () (cl-incf reviews))))
        (tadidy-test--press 'primary))
      (should-not (rary-panel))
      (should (= 1 reviews)))))

(ert-deftest tadidy-rituals-test-morning-once ()
  (tadidy-rituals-test--with-game
    ;; The game of the tests and of the film shows no ritual.
    (should-not (rary-panel))
    (should-not (file-exists-p tadidy--state-file))
    ;; The first M-x tadidy of the day shows it, the second does not.
    (cl-letf (((symbol-function 'calendar-current-date) (lambda (&rest _) tadidy-test--date)))
      (call-interactively #'tadidy)
      (should (equal "Votre journée" (plist-get (rary-panel) :title)))
      (rary-hide-panel)
      (should (eql (org-today) (plist-get (tadidy--state) :morning)))
      (call-interactively #'tadidy)
      (should-not (rary-panel)))
    ;; tadidy-ritual: the morning before the evening hour, else the evening.
    (let ((tadidy-evening-hour 24))
      (tadidy-ritual)
      (should (equal "Votre journée" (plist-get (rary-panel) :title)))
      (rary-hide-panel))
    (let ((tadidy-evening-hour 0))
      (tadidy-ritual)
      (should (equal "Appeler Rado" (plist-get (rary-panel) :title)))
      (rary-hide-panel))
    (let ((tadidy-morning-ritual nil)
          (tadidy--state-file (expand-file-name "other.eld" dir)))
      (tadidy--morning-auto)
      (should-not (rary-panel)))))

(ert-deftest tadidy-rituals-test-evening ()
  (tadidy-test--with-game
    (let ((tadidy--state-file (expand-file-name "state.eld" dir))
          (tadidy--state-cache nil)
          (inhibit-message t)
          (read (lambda () (tadidy-test--read file))))
      ;; A keyword of a dropped task in the file.
      (with-current-buffer (find-buffer-visiting file)
        (goto-char (point-min))
        (insert "#+TODO: TODO | DONE ANNULÉ\n")
        (save-buffer)
        (org-mode-restart))
      (tadidy--build t)
      (should (equal "ANNULÉ" (tadidy--cancel-word (plist-get (tadidy--item (tadidy-test--node-of "Lire RFC"))
                                                              :marker))))
      (tadidy--evening)
      ;; One card for each open entry of the day, without the habit.
      (should (equal "Appeler Rado" (plist-get (rary-panel) :title)))
      (should (equal "09:00 · 1 sur 5" (plist-get (rary-panel) :subtitle)))
      (should (equal '(("Demain" . "d") ("Autre date…" . "o") ("Abandonner" . "x") ("Garder" . "RET"))
                     (mapcar (lambda (b) (cons (plist-get b :label) (plist-get b :hint)))
                             (plist-get (rary-panel) :buttons))))
      ;; Demain: the time stays.
      (tadidy-test--press 'tomorrow)
      (should (string-match-p "Appeler Rado\nSCHEDULED: <2026-10-09 [^ >]+ 09:00>" (funcall read)))
      (should (equal "10:00-12:00 · 2 sur 5" (plist-get (rary-panel) :subtitle)))
      ;; Abandonner: the keyword of the file.
      (tadidy-test--press 'drop)
      (should (string-search "* ANNULÉ Migration DB" (funcall read)))
      (should (string-search "Abandonné : Migration DB" (with-current-buffer (messages-buffer) (buffer-string))))
      ;; Autre date…: the date panel, then the next card.  The SCHEDULED
      ;; and the DEADLINE of today move.
      (should (equal "Double" (plist-get (rary-panel) :title)))
      (tadidy-test--press 'other)
      (should (equal "Replanifier « Double »" (plist-get (rary-panel) :title)))
      (tadidy-test--press 'ok 'text "2026-10-12")
      (should (string-match-p "Double\nDEADLINE: <2026-10-12 [^ >]+> SCHEDULED: <2026-10-12 [^ >]+ 17:00>"
                              (funcall read)))
      ;; Garder changes nothing.  After the last card, the day is closed.
      (should (equal "4 sur 5" (cadr (split-string (plist-get (rary-panel) :subtitle) " · "))))
      (tadidy-test--press 'keep)
      (tadidy-test--press 'keep)
      (should-not (rary-panel))
      (should (equal "Journée close" (tadidy-test--toast)))
      (should (string-match-p "/moon\\(-dark\\)?\\.svg\\'" (plist-get rary-toast--props :image)))
      (should (equal (list (org-today)) (plist-get (tadidy--state) :closed)))
      (should (string-search ":closed" (tadidy-test--read tadidy--state-file)))
      ;; A closed day that is not accomplished has a moon below its date.
      (should (seq-some (lambda (it) (string-match-p "/moon\\(-dark\\)?\\.svg\\'" (or (plist-get (nthcdr 6 it) :image) "")))
                        rary--hud))
      (should-not (member "★" (mapcar #'car rary--hud))))))

(ert-deftest tadidy-rituals-test-evening-archive ()
  (tadidy-rituals-test--with-game
    (let ((tadidy-evening-hour 0))
      (tadidy-ritual)
      ;; Without a keyword of a dropped task: Archiver archives.
      (should (equal "Archiver" (plist-get (nth 2 (plist-get (rary-panel) :buttons)) :label)))
      (should (equal "Appeler Rado" (plist-get (rary-panel) :title)))
      (tadidy-test--press 'drop)
      (should-not (string-search "Appeler Rado" (tadidy-test--read file)))
      (should (string-search "Appeler Rado" (tadidy-test--read (concat file "_archive"))))
      (should (string-search "Archivé : Appeler Rado" (with-current-buffer (messages-buffer) (buffer-string))))
      (rary-hide-panel)
      (tadidy-undo)
      (should (string-search "* TODO Appeler Rado" (tadidy-test--read file))))))

;;;; Sweep

(ert-deftest tadidy-rituals-test-sweep ()
  (tadidy-rituals-test--with-game
    (let ((read (lambda () (tadidy-test--read file)))
          (before (tadidy-test--read file)))
      (should (eq #'tadidy-sweep (keymap-lookup tadidy-mode-map "M")))
      (tadidy-sweep)
      (should (equal "Grand ménage" (plist-get (rary-panel) :title)))
      (should (equal "2 entrées en retard." (plist-get (car (tadidy-test--items)) :text)))
      (setq tadidy--undo-steps nil)
      (tadidy-test--press 'today)
      ;; All the late tasks are today, with their time and their kind.
      (should (string-match-p "Ancienne tâche\nSCHEDULED: <2026-10-08 [^ >]+ 08:00>" (funcall read)))
      (should (string-match-p "Échéance passée\nDEADLINE: <2026-10-08 [^ >]+>" (funcall read)))
      (should-not (cdr (tadidy--tasks)))
      ;; One toast, one undo step for all.
      (should (equal "2 entrées replanifiées au jeu. 8 octobre" (tadidy-test--toast)))
      (should (equal "Annuler" (plist-get rary-toast--props :action)))
      (should (= 1 (length tadidy--undo-steps)))
      (tadidy-undo)
      (should (equal before (funcall read)))
      (should (equal "Annulé : 2 entrées replanifiées au jeu. 8 octobre" (tadidy-test--toast)))
      ;; A simple step still works after a grouped step.
      (tadidy--done (tadidy-test--node-of "Lire RFC"))
      (tadidy-undo)
      (should (equal before (funcall read)))
      ;; Nothing late: no button but Fermer.
      (tadidy-sweep)
      (tadidy-test--press 'tomorrow)
      (tadidy-sweep)
      (should (equal "Aucune entrée en retard." (plist-get (car (tadidy-test--items)) :text)))
      (should (equal '(close) (mapcar (lambda (b) (plist-get b :key)) (plist-get (rary-panel) :buttons))))
      (rary-hide-panel))))

;;;; Load of the day and reminder

(ert-deftest tadidy-rituals-test-load ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (tadidy-month-free-hours 8))
      ;; 120 (Migration DB: its duration, not its effort) + 60 + 7 x 30.
      (should (equal '(390 . cloud) (plist-get (gethash 0 tadidy--days) :weather)))
      (should (equal "Charge : 6 h 30 sur 8 h libres" (tadidy--load-text 390)))
      (should (seq-some (lambda (it) (and (string-match-p "/weather-cloud\\(-dark\\)?\\.svg\\'"
                                                          (or (plist-get (nthcdr 6 it) :image) ""))
                                          (eql 20 (plist-get (nthcdr 6 it) :size))))
                        rary--hud))
      ;; The pointer on the weather gives the load in the echo area.
      (setq tadidy--weather-box '(0 10 0 10)
            tadidy--weather-shown nil)
      (tadidy--weather-hover 5 5)
      (should (string-search "Charge : 6 h 30 sur 8 h libres"
                             (with-current-buffer (messages-buffer) (buffer-string))))
      ;; The month view has the same load.
      (require 'tadidy-month)
      (should (= 390 (plist-get (tadidy-month-summary (plist-get (gethash 0 tadidy--days) :entries)) :load))))))

(ert-deftest tadidy-rituals-test-reminder ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (tadidy-reminder-minutes 10)
          (now 530))
      (should (timerp tadidy--reminder-timer))
      (cl-letf (((symbol-function 'tadidy--now) (lambda () (cons tadidy-test--date now)))
                ((symbol-function 'get-buffer-window) (lambda (&rest _) (selected-window))))
        ;; 10 minutes before Appeler Rado (09:00): a toast and a reaction.
        (tadidy--remind (current-buffer))
        (should (equal "Dans 10 min : Appeler Rado" (tadidy-test--toast)))
        (should (equal "Y aller" (plist-get rary-toast--props :action)))
        (should (equal (tadidy-test--node-of "Appeler Rado") (plist-get tadidy--reacting :id)))
        ;; One reminder for each entry and each day.
        (rary-hide-toast)
        (setq now 535)
        (tadidy--remind (current-buffer))
        (should-not (tadidy-test--toast))
        ;; Y aller: the player goes to the item.
        (setq now 530)
        (clrhash tadidy--reminded)
        (tadidy--remind (current-buffer))
        (funcall (plist-get rary-toast--props :callback))
        (should (equal (tadidy-test--node-of "Appeler Rado") tadidy--at))
        ;; Nil: no reminder.
        (rary-hide-toast)
        (clrhash tadidy--reminded)
        (let ((tadidy-reminder-minutes nil))
          (tadidy--remind (current-buffer)))
        (should-not (tadidy-test--toast))))))

(provide 'tadidy-rituals-test)
;;; tadidy-rituals-test.el ends here
