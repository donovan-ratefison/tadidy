;;; tadidy-test.el --- Tests for tadidy  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests on test/fixture.org and demo/demo.org.  Run with "make test".
;; The game tests change a copy of the fixture, never the fixture.
;; The film test changes a copy of the demo, never the demo.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)
(require 'tadidy-showcase)

(defconst tadidy-test--fixture
  (expand-file-name "fixture.org" (file-name-directory
                                   (or load-file-name buffer-file-name))))

(defconst tadidy-test--date '(10 8 2026)
  "The fixture day: Thursday 2026-10-08.")

(defun tadidy-test--entries ()
  "Return the fixture entries of the fixture day.
Org shows habits only on the agenda of today, so the test sets
today to the fixture day."
  (let ((org-agenda-files (list tadidy-test--fixture)))
    (cl-letf (((symbol-function 'org-today)
               (lambda () (calendar-absolute-from-gregorian tadidy-test--date))))
      (tadidy-day-entries tadidy-test--date))))

(defun tadidy-test--find (title entries)
  "Return the entry with TITLE in ENTRIES."
  (seq-find (lambda (e) (equal (plist-get e :title) title)) entries))

(ert-deftest tadidy-test-entries ()
  (let ((entries (tadidy-test--entries)))
    (should (= (length entries) 9))
    (should-not (tadidy-test--find "Autre jour" entries))
    (should (= 1 (seq-count (lambda (e) (equal (plist-get e :title) "Double")) entries)))
    (should (= 1020 (plist-get (tadidy-test--find "Double" entries) :start)))
    (should (eq t (plist-get (tadidy-test--find "Rapport" entries) :done)))
    (let ((m (tadidy-test--find "Migration DB" entries)))
      (should (= 600 (plist-get m :start)))
      (should (= 720 (plist-get m :end)))
      (should (= 180 (plist-get m :effort))))
    (let ((e (tadidy-test--find "Envoyer devis client" entries)))
      (should (eq ?A (plist-get e :priority)))
      (should (equal '("mailto") (plist-get e :links))))
    (should (equal '("meeting") (plist-get (tadidy-test--find "MEETING with Zoé" entries)
                                           :tags)))
    ;; Sort by start, entries without start last.
    (should (equal "Appeler Rado" (plist-get (car entries) :title)))
    (should-not (plist-get (car (last entries)) :start))))

(ert-deftest tadidy-test-assets-and-labels ()
  (let ((entries (tadidy-test--entries)))
    (pcase-dolist (`(,title ,asset ,label)
                   '(("Appeler Rado" phone "Rado")
                     ("Migration DB" monster nil)
                     ("MEETING with Zoé" person "Zoé")
                     ("Déjeuner" restaurant nil)
                     ("Envoyer devis client" mailbox nil)
                     ("Sport" routine nil)
                     ("Lire RFC" task nil)
                     ("Rapport" task nil)))
      (let ((e (tadidy-test--find title entries)))
        (should (eq asset (tadidy-asset-for e)))
        (should (equal label (tadidy-label e)))))
    (should (equal "Abcdefghijklm…"
                   (tadidy-label '(:title "Call" :person "Abcdefghijklmnop"))))))

(ert-deftest tadidy-test-time-x-round-trip ()
  (dolist (day '(0 1 3))
    (dolist (minutes '(360 365 540 725 1375))
      (should (equal (cons day minutes)
                     (tadidy-x-time (tadidy-time-x minutes day)))))))

(ert-deftest tadidy-test-layout ()
  (let* ((layout (tadidy-layout (tadidy-test--entries)))
         (items (plist-get layout :items))
         (zoe (tadidy-test--find "MEETING with Zoé" items))
         (sport (tadidy-test--find "Sport" items))
         (timed (seq-filter (lambda (it) (and (plist-get it :start)
                                              (not (plist-get it :habit))))
                            items))
         (floats (seq-filter (lambda (it) (plist-get it :floating)) items)))
    ;; Zoé overlaps Migration DB: level 1, one platform, one ladder.
    (should (= 1 (plist-get zoe :level)))
    (should (= 0 (plist-get (tadidy-test--find "Migration DB" items) :level)))
    (should (= 1 (length (plist-get layout :platforms))))
    (should (= 1 (length (plist-get layout :ladders))))
    (pcase-let ((`(,px ,py ,pw) (car (plist-get layout :platforms)))
                (`(,lx ,ltop ,lbottom) (car (plist-get layout :ladders))))
      (should (= py (- tadidy-level-height)))
      (should (= (+ (plist-get zoe :y) (plist-get zoe :h)) py))
      (should (>= pw (+ (plist-get zoe :w) 20)))
      (should (= lx px))
      (should (= ltop py))
      (should (= lbottom 0)))
    ;; The routine is on the ground in the routines zone.
    (should (= 0 (+ (plist-get sport :y) (plist-get sport :h))))
    (should (<= (plist-get layout :x0) (plist-get sport :x)))
    (should (<= (+ (plist-get sport :x) (plist-get sport :w))
                (+ (plist-get layout :x0) tadidy-routine-zone)))
    ;; Floating entries: out of all timed ranges, no overlap between them.
    (should (= 2 (length floats)))
    (dolist (f floats)
      (let ((fx0 (plist-get f :x)) (fx1 (+ (plist-get f :x) (plist-get f :w))))
        (should (= (plist-get f :y) (- (+ tadidy-float-height (plist-get f :h)))))
        (dolist (it timed)
          (let* ((s (plist-get it :start))
                 (xs (tadidy-time-x s))
                 (xe (tadidy-time-x (or (plist-get it :end) (+ s tadidy-default-duration))))
                 (left (min xs (plist-get it :x)))
                 (right (max xe (+ (plist-get it :x) (plist-get it :w)))))
            (should (or (<= fx1 left) (>= fx0 right)))))
        (dolist (g (remq f floats))
          (should (or (<= fx1 (plist-get g :x))
                      (>= fx0 (+ (plist-get g :x) (plist-get g :w))))))))))

(defun tadidy-test--scene (&optional date this-year)
  "Return the scene of the fixture day, drawn on DATE.
THIS-YEAR is the current year for the date text (default 2026)."
  (cl-letf (((symbol-function 'calendar-current-date)
             (lambda (&rest _) (list 1 1 (or this-year 2026)))))
    (tadidy-scene (tadidy-layout (tadidy-test--entries)) (or date tadidy-test--date))))

(ert-deftest tadidy-test-scene-nodes ()
  (let* ((layout (tadidy-layout (tadidy-test--entries)))
         (nodes (plist-get (tadidy-scene layout tadidy-test--date) :nodes))
         (images (seq-filter (lambda (n) (eq 'image (plist-get n :kind))) nodes))
         (hours (seq-filter (lambda (n) (eq 'text (plist-get n :kind))) nodes))
         (tint (lambda (title)
                 (plist-get (seq-find (lambda (n) (equal title (plist-get
                                                                (plist-get (plist-get n :data) :entry)
                                                                :title)))
                                      images)
                            :tint))))
    (should (= (length images) (length (plist-get layout :items))))
    (should (equal "e0" (plist-get (car images) :id)))
    (dolist (n images)
      (should (file-exists-p (plist-get n :image))))
    (should (= #x16a34a (funcall tint "Rapport")))
    (should (= #xb91c1c (funcall tint "Migration DB")))
    (should (= #x334155 (funcall tint "Lire RFC")))
    (should (= (length hours) (1+ (- tadidy-day-end tadidy-day-start))))
    (should (equal "9 h" (plist-get (seq-find (lambda (n) (equal "h9" (plist-get n :id))) hours)
                                    :text)))))

(ert-deftest tadidy-test-scene-backdrop ()
  (let* ((layout (tadidy-layout (tadidy-test--entries)))
         (rects (plist-get (tadidy-scene layout tadidy-test--date) :backdrop))
         (rungs (apply #'+ (mapcar (pcase-lambda (`(,_ ,top ,bottom))
                                     (length (number-sequence (+ top 16) (- bottom 5) 32)))
                                   (plist-get layout :ladders))))
         (floats (seq-count (lambda (it) (plist-get it :floating))
                            (plist-get layout :items))))
    (should (> rungs 0))
    ;; Sky, ground, routines zone, grass, hour ticks, platforms (2 each),
    ;; ladders (2 rails and the rungs) and clouds.
    (should (= (length rects)
               (+ 4 (1+ (- tadidy-day-end tadidy-day-start))
                  (* 2 (length (plist-get layout :platforms)))
                  (* 2 (length (plist-get layout :ladders))) rungs
                  floats)))
    (dolist (r rects)
      (should (= 6 (length r))))
    ;; The sky of Thursday is not the sky of Friday.
    (should-not (equal (car rects)
                       (car (plist-get (tadidy-scene layout '(10 9 2026)) :backdrop))))
    ;; Dark theme: other colors.
    (should-not (equal rects (plist-get (tadidy-scene layout tadidy-test--date t) :backdrop)))))

(ert-deftest tadidy-test-scene-hud-and-pure ()
  (should (equal '(("Jeudi 8 octobre" 0.5 18 center 22 nil))
                 (plist-get (tadidy-test--scene) :hud)))
  (should (equal "Jeudi 8 octobre 2026"
                 (caar (plist-get (tadidy-test--scene nil 2027) :hud))))
  (should (equal (tadidy-test--scene) (tadidy-test--scene))))

(ert-deftest tadidy-test-asset-file ()
  (let ((dir (make-temp-file "tadidy-test-" t)))
    (unwind-protect
        (progn
          (should (string-suffix-p "assets/person.svg" (tadidy-asset-file 'person)))
          (should (file-name-absolute-p (tadidy-asset-file 'player)))
          (write-region "" nil (expand-file-name "person.png" dir))
          (let ((tadidy-asset-directories (list dir)))
            (should (equal (expand-file-name "person.png" dir) (tadidy-asset-file 'person)))
            (should (string-suffix-p "assets/phone.svg" (tadidy-asset-file 'phone)))
            (should-not (tadidy-asset-file 'unknown))
            ;; Dark: the dark file first, else the normal file.
            (should (string-suffix-p "assets/phone-dark.svg" (tadidy-asset-file 'phone t)))
            (should (string-suffix-p "assets/monster.svg" (tadidy-asset-file 'monster t)))
            (should (string-suffix-p "assets/player-walk1.svg" (tadidy-asset-file 'player-walk1 t)))
            ;; A file of the user wins over the default dark file.
            (should (equal (expand-file-name "person.png" dir) (tadidy-asset-file 'person t)))
            (write-region "" nil (expand-file-name "clinic.svg" dir))
            (should (equal (expand-file-name "clinic.svg" dir) (tadidy-asset-file 'clinic t)))
            (write-region "" nil (expand-file-name "clinic-dark.png" dir))
            (should (equal (expand-file-name "clinic-dark.png" dir) (tadidy-asset-file 'clinic t)))
            (should (equal (expand-file-name "clinic.svg" dir) (tadidy-asset-file 'clinic)))
            (should-not (tadidy-asset-file 'unknown t))))
      (delete-directory dir t))))

;;;; Game

(defmacro tadidy-test--with-game (&rest body)
  "Run BODY in the game buffer of the fixture day, on a copy of the fixture.
The variable `file' is the copy.  Animations are off."
  (declare (indent 0))
  `(let* ((dir (make-temp-file "tadidy-game-" t))
          (file (expand-file-name "fixture.org" dir))
          (org-agenda-files (list file))
          (rary-animate nil)
          (tadidy--need-graphic nil))
     (copy-file tadidy-test--fixture file)
     (cl-letf (((symbol-function 'org-today)
                (lambda () (calendar-absolute-from-gregorian tadidy-test--date)))
               ((symbol-function 'calendar-current-date)
                (lambda (&rest _) (list 1 1 2026))))
       (unwind-protect
           (with-current-buffer (tadidy tadidy-test--date)
             ,@body)
         (when (get-buffer tadidy--buffer)
           (kill-buffer tadidy--buffer))
         (when-let* ((buf (find-buffer-visiting file)))
           (with-current-buffer buf
             (set-buffer-modified-p nil))
           (kill-buffer buf))
         (delete-directory dir t)))))

(defun tadidy-test--node-of (title)
  "Return the node ID of the item with TITLE."
  (seq-find (lambda (id) (equal title (plist-get (tadidy--item id) :title)))
            (hash-table-keys tadidy--nodes)))

(defun tadidy-test--items-by-x ()
  "Return the item node IDs sorted by center x."
  (sort (seq-filter #'tadidy--item (hash-table-keys tadidy--nodes))
        :key (lambda (id) (let ((it (tadidy--item id)))
                            (list (+ (plist-get it :x) (/ (plist-get it :w) 2.0)) id)))))

(defun tadidy-test--player-on (id)
  "Return non-nil when the player stands on item ID."
  (let ((p (rary-node "player"))
        (it (tadidy--item id)))
    (and (= (+ (rary-node-x p) (/ (rary-node-w p) 2.0))
            (+ (plist-get it :x) (/ (plist-get it :w) 2.0)))
         (= (+ (rary-node-y p) (rary-node-h p))
            (+ (plist-get it :y) (plist-get it :h))))))

(ert-deftest tadidy-test-game-needs-graphic ()
  (let ((tadidy--need-graphic t))
    (should-error (tadidy) :type 'user-error)))

(ert-deftest tadidy-test-game-scene ()
  (tadidy-test--with-game
    (should (derived-mode-p 'tadidy-mode))
    (should rary-inhibit-undo)
    (should (= (length (rary-nodes)) (+ 9 (1+ (- tadidy-day-end tadidy-day-start)) 1)))
    (let ((p (rary-node "player")))
      (should (eq 'image (rary-node-kind p)))
      (should (= (+ (rary-node-y p) (rary-node-h p)) 0))
      (should (= (+ (rary-node-x p) (rary-node-w p)) -10))
      (should (eq p (car (last (rary-nodes))))))
    (should (equal "Jeudi 8 octobre" (car (nth 0 rary--hud))))
    (should (equal (tadidy--help-line) (car (nth 1 rary--hud))))
    (should (string-match-p "→ marcher +RET ouvrir +t fait +f/b jour +\\? aide"
                            (car (nth 1 rary--hud))))
    (should rary--backdrop)))

(ert-deftest tadidy-test-game-walk ()
  (tadidy-test--with-game
    (let ((ids (tadidy-test--items-by-x)))
      (tadidy-next)
      (should (tadidy-test--player-on (nth 0 ids)))
      (tadidy-next)
      (should (tadidy-test--player-on (nth 1 ids)))
      (should (equal (list (nth 1 ids)) (rary-selected-nodes)))
      (should-not (rary-node-flip (rary-node "player")))
      (tadidy-previous)
      (should (tadidy-test--player-on (nth 0 ids)))
      (should (equal (list (nth 0 ids)) (rary-selected-nodes)))
      (should (rary-node-flip (rary-node "player")))
      ;; No entry before the first one: nothing moves.
      (tadidy-previous)
      (should (tadidy-test--player-on (nth 0 ids)))
      ;; A jump to a platform: the feet end on the platform.
      (let ((zoe (tadidy-test--node-of "MEETING with Zoé")))
        (tadidy--walk zoe)
        (should (tadidy-test--player-on zoe))))))

(ert-deftest tadidy-test-game-done ()
  (tadidy-test--with-game
    (rary-select (list (tadidy-test--node-of "Lire RFC")))
    (tadidy-done)
    (should (string-match-p "^\\* DONE Lire RFC"
                            (with-temp-buffer (insert-file-contents file) (buffer-string))))
    (let ((id (tadidy-test--node-of "Lire RFC")))
      (should (plist-get (tadidy--item id) :done))
      (should (= (plist-get (alist-get (frame-parameter nil 'background-mode) tadidy--palettes)
                            :done)
                 (rary-node-tint (rary-node id))))
      ;; The selection stays after the new scene.
      (should (equal (list id) (rary-selected-nodes))))))

(ert-deftest tadidy-test-game-hover-and-drop ()
  (tadidy-test--with-game
    (let* ((id (tadidy-test--node-of "Appeler Rado"))
           (it (tadidy--item id)))
      (should (equal "Rado" (rary-node-title (rary-node id))))
      (run-hook-with-args 'rary-hover-functions (list 'node id 'body) 1.0 1.0)
      (should (equal "Appeler Rado" (rary-node-title (rary-node id))))
      (run-hook-with-args 'rary-hover-functions nil nil nil)
      (should (equal "Rado" (rary-node-title (rary-node id))))
      (rary-move-node id 999 999)
      (run-hook-with-args 'rary-drop-functions (list id))
      (should (equal (list (plist-get it :x) (plist-get it :y))
                     (list (rary-node-x (rary-node id)) (rary-node-y (rary-node id)))))
      ;; A selection of a node that is not an item does not stay.
      (rary-select (list "h9"))
      (should-not (rary-selected-nodes))
      (rary-select (list "player" id))
      (should (equal (list id) (rary-selected-nodes)))
      ;; The player gives the item where it stands.
      (tadidy-next)
      (rary-select nil)
      (rary-select (list "player"))
      (should (equal (list tadidy--at) (rary-selected-nodes)))
      (should (equal "Ouvrir" (nth 1 (alist-get 'open (cdr (rary-context-menu
                                                               '(node "player" body) 0 0)))))))))

(ert-deftest tadidy-test-game-menu ()
  (tadidy-test--with-game
    (let ((names (lambda (map)
                   (let (names)
                     (map-keymap (lambda (_ v) (push (nth 1 v) names)) map)
                     (nreverse names))))
          (rapport (tadidy-test--node-of "Rapport")))
      (should (equal '("Ouvrir" "Fait" "--" "Copier le titre")
                     (funcall names (rary-context-menu
                                     (list 'node (tadidy-test--node-of "Lire RFC") 'body) 0 0))))
      ;; Rapport is done: the item "Fait" is not active.
      (let ((done (alist-get 'done (cdr (rary-context-menu (list 'node rapport 'body) 0 0)))))
        (should (eq 'tadidy-done (nth 2 done)))
        (should-not (plist-get (nthcdr 3 done) :enable)))
      (should (equal '("Actualiser" "Aujourd'hui" "Aller à une date…")
                     (funcall names (rary-context-menu nil 0 0)))))))

(ert-deftest tadidy-test-game-keys ()
  (tadidy-test--with-game
    (dolist (command '(rary-new-node rary-delete-selection rary-rename rary-set-color rary-link
                       rary-edit-edge-label rary-layout rary-duplicate rary-copy rary-cut
                       rary-paste rary-undo rary-redo rary-nudge))
      (should (eq 'tadidy-refuse-edit (command-remapping command nil (list tadidy-mode-map)))))
    (dolist (key '("C-w" "M-w" "C-y" "C-/" "n" "DEL" "S-<left>"))
      (should (eq 'tadidy-refuse-edit (key-binding (kbd key) nil nil (point-min)))))
    (should (eq 'tadidy-next (key-binding (kbd "<right>"))))
    (should (eq 'tadidy-previous (key-binding (kbd "C-b"))))
    (should (eq 'tadidy-mouse-open (lookup-key tadidy-mode-map [double-mouse-1])))
    (should (eq 'rary-select-next (key-binding (kbd "TAB"))))))

(ert-deftest tadidy-test-game-days ()
  (tadidy-test--with-game
    (tadidy-next)
    (tadidy-next-day)
    (should (equal '(10 9 2026) tadidy--date))
    (should (equal "Vendredi 9 octobre" (car (nth 0 rary--hud))))
    (should-not tadidy--at)
    (should (= (rary-node-x (rary-node "player")) -80))
    (tadidy-previous-day)
    (should (equal "Jeudi 8 octobre" (car (nth 0 rary--hud))))))

;;;; Film

(ert-deftest tadidy-test-showcase ()
  (let* ((read (lambda (file) (with-temp-buffer (insert-file-contents file) (buffer-string))))
         (demo (funcall read tadidy-showcase--demo))
         (org-agenda-files nil)
         (rary-animate nil)
         (tadidy--need-graphic nil)
         (tadidy-showcase-pause-scale 0)
         (inhibit-message t)
         (names nil)
         (tadidy-showcase-step-functions (list (lambda (name) (push name names)))))
    (unwind-protect
        (progn
          (tadidy-showcase)
          (with-timeout (20 (error "The film does not end"))
            (while tadidy-showcase--timer
              (accept-process-output nil 0.01)))
          ;; Each step ran: an error stops the film before the end.
          (should (equal (mapcar #'car (tadidy-showcase--script)) (nreverse names)))
          (should (equal (list tadidy-showcase--file) org-agenda-files))
          (should (string-match-p "^\\* DONE Lire la RFC 9110"
                                  (funcall read tadidy-showcase--file)))
          (should (equal demo (funcall read tadidy-showcase--demo))))
      (tadidy-showcase-stop)
      (dolist (name (list tadidy--buffer tadidy--entry-buffer))
        (when (get-buffer name)
          (kill-buffer name)))
      (when-let* ((buf (find-buffer-visiting tadidy-showcase--file)))
        (kill-buffer buf))
      (delete-directory (file-name-directory tadidy-showcase--file) t))))

(provide 'tadidy-test)
;;; tadidy-test.el ends here
