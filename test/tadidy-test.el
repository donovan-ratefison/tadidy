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
                     ("Sport" habit-exercise nil)
                     ("Lire RFC" task nil)
                     ("Rapport" task-done nil)))
      (let ((e (tadidy-test--find title entries)))
        (should (eq asset (tadidy-asset-for e)))
        (should (equal label (tadidy-label e)))))
    (should (eq 'routine-grown (tadidy-asset-for '(:title "Routine" :habit t :done t))))
    (should (eq 'habit-exercise-done (tadidy-asset-for '(:title "Sport" :habit t :done t))))
    (should (equal "Abcdefghijklm…"
                   (tadidy-label '(:title "Call" :person "Abcdefghijklmnop"))))))

(ert-deftest tadidy-test-habit-done-today ()
  ;; A habit with a done date on the day shows on that day, done.
  (let ((file (make-temp-file "tadidy-habit-" nil ".org")))
    (unwind-protect
        (progn
          (with-temp-file file
            (insert "* TODO Sport\nSCHEDULED: <2026-10-09 Fri .+1d>\n"
                    ":PROPERTIES:\n:STYLE: habit\n:LAST_REPEAT: [2026-10-08 Thu 08:00]\n:END:\n"
                    "- State \"DONE\"       from \"TODO\"       [2026-10-08 Thu 08:00]\n"))
          (cl-letf (((symbol-function 'org-today)
                     (lambda () (calendar-absolute-from-gregorian tadidy-test--date))))
            (let ((sport (car (tadidy-day-entries tadidy-test--date (list file)))))
              (should (equal "Sport" (plist-get sport :title)))
              (should (plist-get sport :done))
              (should (eq 'habit-exercise-done (tadidy-asset-for sport))))))
      (when-let* ((buf (find-buffer-visiting file)))
        (kill-buffer buf))
      (delete-file file))))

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

(defun tadidy-test--scene (&optional date this-year now dark)
  "Return the scene of the fixture day, drawn on DATE.
THIS-YEAR is the current year for the date text (default 2026).
NOW and DARK are the arguments of `tadidy-scene'."
  (cl-letf (((symbol-function 'calendar-current-date)
             (lambda (&rest _) (list 1 1 (or this-year 2026)))))
    (tadidy-scene (tadidy-layout (tadidy-test--entries)) (or date tadidy-test--date) dark now)))

(defun tadidy-test--entry-node (title nodes)
  "Return the item node of the entry with TITLE in NODES."
  (seq-find (lambda (n) (equal title (plist-get (plist-get (plist-get n :data) :entry) :title)))
            nodes))

(defun tadidy-test--badges (title nodes)
  "Return the badge assets of the entry with TITLE in NODES, as symbols."
  (let ((id (plist-get (tadidy-test--entry-node title nodes) :id)))
    (mapcar (lambda (n) (intern (file-name-base (plist-get n :image))))
            (seq-filter (lambda (n) (and (equal id (plist-get (plist-get n :data) :of))
                                         (not (plist-get (plist-get n :data) :sparkle))))
                        nodes))))

(ert-deftest tadidy-test-scene-nodes ()
  (let* ((layout (tadidy-layout (tadidy-test--entries)))
         (nodes (plist-get (tadidy-test--scene) :nodes))
         (items (seq-filter (lambda (n) (plist-get (plist-get n :data) :entry)) nodes))
         (hours (seq-filter (lambda (n) (eq 'caption (plist-get n :kind))) nodes)))
    (should (= (length items) (length (plist-get layout :items))))
    (should (equal "e0" (plist-get (car items) :id)))
    (dolist (n nodes)
      ;; Sprites keep their colors: no node has a tint.
      (should-not (plist-member n :tint))
      (when (eq 'image (plist-get n :kind))
        (should (file-exists-p (plist-get n :image)))))
    (should (string-suffix-p "assets/task-done.svg"
                             (plist-get (tadidy-test--entry-node "Rapport" nodes) :image)))
    ;; Badges: done, priority A.  No late badge on a day that is not today.
    (should (equal '(badge-done) (tadidy-test--badges "Rapport" nodes)))
    (should (equal '(badge-priority) (tadidy-test--badges "Envoyer devis client" nodes)))
    (should-not (tadidy-test--badges "Appeler Rado" nodes))
    ;; Late: a TODO entry of today with its end in the past.  An event is never late.
    (let ((nodes (plist-get (tadidy-test--scene nil nil (cons tadidy-test--date 700)) :nodes)))
      (should (equal '(badge-late) (tadidy-test--badges "Appeler Rado" nodes)))
      (should-not (tadidy-test--badges "MEETING with Zoé" nodes))
      (should-not (tadidy-test--badges "Migration DB" nodes))
      (should (plist-get (plist-get (tadidy-test--entry-node "Appeler Rado" nodes) :data) :late))
      (should (string-match-p "> *11:40 *<" (plist-get (seq-find (lambda (n) (equal "now" (plist-get n :id)))
                                                              nodes)
                                                    :text))))
    ;; The hours and the time of now are captions, centered on their x.
    (should (= (length hours) (1+ (- tadidy-day-end tadidy-day-start))))
    (let ((h9 (seq-find (lambda (n) (equal "h9" (plist-get n :id))) hours)))
      (should (= (tadidy-time-x 540) (+ (plist-get h9 :x) (/ (plist-get h9 :w) 2.0)))))
    (should (string-match-p ">9 h<" (plist-get (seq-find (lambda (n) (equal "h9" (plist-get n :id)))
                                                          hours)
                                                :text)))))

(ert-deftest tadidy-test-scene-decor ()
  (let* ((decor (lambda (&optional date now dark)
                  (plist-get (tadidy-test--scene date nil now dark) :decor)))
         ;; The sun (17 units) or the moon (16 units): a disc in the front layer.
         (sun (lambda (items) (seq-filter (lambda (d) (and (eq 'front (car d)) (eq 'ellipse (nth 1 d))
                                                           (memql (nth 2 (nth 2 d)) '(16 17))))
                                          items)))
         (gray (lambda (items) (seq-find (lambda (d) (eq 'saturation (nth 5 d))) items)))
         (future (funcall decor))
         (today (funcall decor nil (cons tadidy-test--date 600)))
         (past (funcall decor nil '((10 20 2026) . 600))))
    (dolist (items (list future today past (funcall decor nil nil t)
                         (funcall decor nil (cons tadidy-test--date 600) t)))
      (should (< 0 (length items) 250))
      (dolist (d items)
        (should (= 6 (length d)))))
    ;; Today: a sun, and the past is gray up to now.
    (should (funcall sun today))
    (should (= (tadidy-time-x 600) (nth 2 (nth 2 (funcall gray today)))))
    ;; A past day is all gray to its end, without sun.  A future day has neither.
    (should-not (funcall sun past))
    (should (= (tadidy--day-width) (nth 2 (nth 2 (funcall gray past)))))
    (should-not (funcall sun future))
    (should-not (funcall gray future))
    ;; Each day looks different, the dark theme too.  The same day is the same.
    (should-not (equal future (funcall decor '(10 9 2026))))
    (should-not (equal future (funcall decor nil nil t)))
    (should (equal future (funcall decor)))))

(ert-deftest tadidy-test-scene-hud-and-pure ()
  (should (equal '(("Jeudi 8 octobre" 0.5 20 center 15 #x3a3852))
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
The variable `file' is the copy.  The image library is in its
directory `dir'.  Animations are off."
  (declare (indent 0))
  `(let* ((dir (make-temp-file "tadidy-game-" t))
          (file (expand-file-name "fixture.org" dir))
          (org-agenda-files (list file))
          (tadidy-image-library (expand-file-name "images/" dir))
          (rary-animate nil)
          (tadidy--repeat-delay 0.45)
          (tadidy--undo-steps nil)
          (tadidy--redo-steps nil)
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
  "Return the item node IDs of the Org entries sorted by center x.
The manholes of the days are items without an entry: they do not count."
  (sort (seq-filter (lambda (id) (plist-get (tadidy--item id) :marker)) (hash-table-keys tadidy--nodes))
        :key (lambda (id) (let ((it (tadidy--item id)))
                            (list (+ (plist-get it :x) (/ (plist-get it :w) 2.0)) id)))))

(defun tadidy-test--player-on (id)
  "Return the side of item ID where the player stands: `left' or `right'.
Return nil when the player is not beside item ID.  Beside: the feet on
the bottom of the item, 10 units from its side, no overlap in x."
  (let* ((p (rary-node "player"))
         (it (tadidy--item id))
         (x0 (plist-get it :x))
         (x1 (+ x0 (plist-get it :w))))
    (and (= (+ (rary-node-y p) (rary-node-h p))
            (+ (plist-get it :y) (plist-get it :h)))
         (cond ((= (+ (rary-node-x p) (rary-node-w p)) (- x0 10)) 'left)
               ((= (rary-node-x p) (+ x1 10)) 'right)))))

;;;; Panels

(defun tadidy-test--items ()
  "Return the items of all the sections of the panel that shows."
  (apply #'append (mapcar (lambda (sec) (plist-get sec :items)) (plist-get (rary-panel) :sections))))

(defun tadidy-test--item (key)
  "Return the item KEY of the panel that shows."
  (seq-find (lambda (i) (eq key (plist-get i :key))) (tadidy-test--items)))

(defun tadidy-test--choices (key)
  "Return the rows or the options of the item KEY of the panel.
For the key `do', return those of all the action items of a menu of
tiles, in order: the keys `do', `do2', `do3'... See
`tadidy--tile-sections'."
  (seq-mapcat (lambda (i) (or (plist-get i :rows) (plist-get i :options)))
              (seq-filter (lambda (i)
                            (let ((k (plist-get i :key)))
                              (or (eq k key)
                                  (and (eq key 'do) k (string-match-p "\\`do[0-9]+\\'" (symbol-name k))))))
                          (tadidy-test--items))))

(defun tadidy-test--labels (key)
  "Return the titles of the rows, or the labels of the options, of the item KEY.
See `tadidy-test--choices' for the key `do'."
  (mapcar (lambda (r) (or (plist-get r :title) (plist-get r :label)))
          (tadidy-test--choices key)))

(defun tadidy-test--option (key label)
  "Return the row or the option LABEL of the item KEY of the panel.
See `tadidy-test--choices' for the key `do'."
  (seq-find (lambda (r) (equal label (or (plist-get r :title) (plist-get r :label))))
            (tadidy-test--choices key)))

(defun tadidy-test--set (&rest values)
  "Give the items of the panel VALUES (KEY VALUE ...), as the user does.
The callback gets `change' after each value."
  (cl-loop for (k v) on values by #'cddr
           do (setf (alist-get k rary-panel--values) v)
           (funcall rary-panel--callback 'change (rary-panel-values))))

(defun tadidy-test--press (button &rest values)
  "Give the panel VALUES (KEY VALUE ...), then press BUTTON as rary does.
The panel closes, then its callback gets BUTTON and the values."
  (let ((callback rary-panel--callback)
        (all (rary-panel-values)))
    (cl-loop for (k v) on values by #'cddr do (setf (alist-get k all) v))
    (rary-hide-panel)
    (funcall callback button all)))

(defun tadidy-test--toast ()
  "Return the text of the toast that shows, or nil."
  (plist-get rary-toast--props :text))

(defun tadidy-test--add (x y title kind &rest values)
  "Make the entry TITLE of the kind with the label KIND at the world point X, Y.
This is the menu panel of the background, then the creation panel.
VALUES (KEY VALUE ...) are more values of the creation panel."
  (tadidy--menu nil x y)
  (tadidy-test--press 'run 'do 'add)
  (let ((key (seq-find (lambda (k) (tadidy-test--option k kind)) '(kind habit image))))
    (apply #'tadidy-test--press 'create 'title title
           key (plist-get (tadidy-test--option key kind) :value) values)))

(defun tadidy-test--act (title action &rest values)
  "Run ACTION of the menu panel of the item TITLE, with VALUES (KEY VALUE ...)."
  (tadidy--menu (list 'node (tadidy-test--node-of title) 'body) 0 0)
  (apply #'tadidy-test--press 'run 'do action values))

(ert-deftest tadidy-test-game-needs-graphic ()
  (let ((tadidy--need-graphic t))
    (should-error (tadidy) :type 'user-error)))

(ert-deftest tadidy-test-game-scene ()
  (tadidy-test--with-game
    (should (derived-mode-p 'tadidy-mode))
    (should rary-inhibit-undo)
    ;; Day 0: 9 entries, 2 badges, the hour labels, 3 clouds and the
    ;; smoke of the restaurant.  The days -1 and 1 have their hour
    ;; labels and 3 clouds, and day 1 the entry "Autre jour".  Each
    ;; day has its manhole.
    (let ((hours (1+ (- tadidy-day-end tadidy-day-start)))
          (of-day (lambda (k) (seq-count (lambda (n) (eql k (tadidy--id-day (rary-node-id n))))
                                         (rary-nodes)))))
      (should (equal '(-1 0 1) (tadidy--loaded)))
      ;; Rapport is done: a check and 3 sparkles.
      (should (= (funcall of-day 0) (+ 9 2 3 hours 3 1 1)))
      (should (= (funcall of-day -1) (+ hours 3 1)))
      (should (= (funcall of-day 1) (+ 1 hours 3 1)))
      (should (= (length (rary-nodes)) (+ (* 3 hours) 9 2 3 1 2 9 1 3))))
    (should (rary-node "d0:e0"))
    (should (rary-node "d0:h9"))
    (should (eq 'image (rary-node-kind (rary-node "shadow"))))
    (should-not (rary-node-tint (rary-node "player")))
    ;; The player stands at the start of day 0, on its left end.
    (let ((p (rary-node "player")))
      (should (eq 'image (rary-node-kind p)))
      (should (= (+ (rary-node-y p) (rary-node-h p)) 0))
      (should (= (rary-node-x p) 0))
      (should (eq p (car (last (rary-nodes))))))
    (should (equal "Jeudi 8 octobre" (car (nth 0 rary--hud))))
    (should (equal (tadidy--help-line) (car (nth 1 rary--hud))))
    (should (equal "←→ marcher · SPC sauter · TAB objet suivant · RET ouvrir · t fait · n créer · Q quêtes · clic droit : menu"
                   (car (nth 1 rary--hud))))
    (should rary--backdrop)
    (should (< 0 (length rary--decor) 500))
    ;; Theme: the font of Tadidy and a gold selection.
    (let ((theme (funcall rary-theme-function)))
      (should (equal tadidy-font (aref theme 7)))
      (should (= #xf3b847 (aref theme 6))))))

(ert-deftest tadidy-test-game-walk ()
  (tadidy-test--with-game
    (let ((ids (tadidy-test--items-by-x)))
      ;; From the left: the player stands left of the entry and looks right.
      (tadidy-next)
      (should (eq 'left (tadidy-test--player-on (nth 0 ids))))
      (tadidy-next)
      (should (eq 'left (tadidy-test--player-on (nth 1 ids))))
      (should (equal (list (nth 1 ids)) (rary-selected-nodes)))
      (should-not (rary-node-flip (rary-node "player")))
      (should (equal (alist-get 'player-idle-0 tadidy--images)
                     (rary-node-image (rary-node "player"))))
      ;; From the right: right of the entry, and a mirror image.
      (tadidy-previous)
      (should (eq 'right (tadidy-test--player-on (nth 0 ids))))
      (should (equal (list (nth 0 ids)) (rary-selected-nodes)))
      (should (rary-node-flip (rary-node "player")))
      ;; No entry before the first one: nothing moves.
      (tadidy-previous)
      (should (eq 'right (tadidy-test--player-on (nth 0 ids))))
      ;; To a platform: the feet end on the platform.
      (let ((zoe (tadidy-test--node-of "MEETING with Zoé")))
        (tadidy--go zoe)
        (should (tadidy-test--player-on zoe))
        ;; The player stays there after a new scene.
        (tadidy-refresh)
        (should (tadidy-test--player-on zoe))))))

(defmacro tadidy-test--with-clock (&rest body)
  "Run BODY with animations on and a clock that BODY sets.
The variable `clock' is the time.  `frame' runs one frame of the
motion loop at the time of the clock."
  (declare (indent 0))
  `(let ((rary-animate t)
         (clock 1000.0))
     (cl-letf (((symbol-function 'rary--visible-p) #'always)
               ((symbol-function 'float-time) (lambda (&rest _) clock)))
       (cl-flet ((frame () (when-let* ((a (assoc 'tadidy-motion rary--anims)))
                             (unless (funcall (cdr a) clock)
                               (setq rary--anims (delq a rary--anims)))
                             t)))
         ,@body))))

(defmacro tadidy-test--frames (seconds &optional fn)
  "Run the motion loop for SECONDS of frames of 1/60 second.
Call the function FN after each frame.  Use it in
`tadidy-test--with-clock'."
  `(let ((end (+ clock ,seconds)))
     (while (< clock end)
       (setq clock (+ clock (/ 1.0 60)))
       (frame)
       ,@(and fn `((funcall ,fn))))))

(ert-deftest tadidy-test-game-keyboard ()
  ;; Without the key tracking: a short press of right runs for the
  ;; repeat delay, with the run images, then the rest image.  The loop
  ;; stops at rest.
  (tadidy-test--with-game
    (tadidy-test--with-clock
      (let ((x0 (rary-node-x (rary-node "player")))
            (images nil))
        (tadidy-right)
        (while (frame)
          (push (file-name-base (rary-node-image (rary-node "player"))) images)
          (setq clock (+ clock (/ 1.0 60))))
        (should (< 120 (- (rary-node-x (rary-node "player")) x0) 200))
        (should (member "player-run-3" images))
        (should (string-prefix-p "player-idle-"
                                 (file-name-base (rary-node-image (rary-node "player")))))
        (should-not tadidy--running)
        ;; Left: a mirror image.
        (tadidy-left)
        (frame)
        (setq clock (+ clock 0.05))
        (frame)
        (should (rary-node-flip (rary-node "player")))
        ;; A key stops the automatic control.
        (tadidy-next)
        (should tadidy--goal)
        (tadidy-jump)
        (should-not tadidy--goal)
        (rary-stop-animation 'tadidy-motion)))))

(ert-deftest tadidy-test-game-jump-keeps-run ()
  ;; Without the key tracking: the keyboard repeats the jump key, not
  ;; the arrow.  The run goes on during the jump, and for the repeat
  ;; delay plus 0.05 seconds after the landing.
  (tadidy-test--with-game
    (tadidy-test--with-clock
      (let ((start clock) xs landed)
        (tadidy-right)
        (dolist (at (number-sequence 0.45 1.0 0.04))
          (tadidy-test--frames (- (+ start at) clock))
          (tadidy-right))
        (tadidy-jump)
        (let ((jump clock))
          (tadidy-test--frames
           2.0 (lambda ()
                 (push (cons clock (tadidy-motion-state-x tadidy--body)) xs)
                 (when (and (not landed) (> clock (+ jump 0.1))
                            (eq 'ground (tadidy-motion-state-mode tadidy--body)))
                   (setq landed clock))))
          (setq xs (nreverse xs))
          (should landed)
          ;; Each frame from the jump to the landing plus 0.45 s moves right.
          (cl-loop for (a b) on xs while b
                   when (< (car b) (+ landed 0.45))
                   do (should (> (cdr b) (cdr a))))
          (should (tadidy-motion-rest-p tadidy--body))
          (should-not tadidy--latch))))))

(defvar rary-key-tracking-p)

(defmacro tadidy-test--with-keys (&rest body)
  "Run BODY with the key tracking on and the keys of the variable `keys' down."
  (declare (indent 0))
  `(let ((tadidy--tracking t)
         (rary-key-tracking-p t)
         (keys nil))
     (cl-letf (((symbol-function 'rary-keys-down) (lambda () keys)))
       ,@body)))

(ert-deftest tadidy-test-game-tracked-keys ()
  ;; With the key tracking of rary, the keys that are down give the input.
  (tadidy-test--with-game
    (tadidy-test--with-clock
      (tadidy-test--with-keys
        (setq keys '("Right" "space"))
        (should (equal '(right jump) (tadidy--intent)))
        (should (equal '(:move 1 :jump t :release nil :up nil :down nil)
                       (tadidy--held-input (tadidy--intent))))
        (setq tadidy--held nil tadidy--jump-held nil)
        ;; A command only starts the loop: no key event is kept.
        (tadidy-right)
        (should tadidy--running)
        (should-not tadidy--keys)
        (let ((x0 (tadidy-motion-state-x tadidy--body))
              (air nil) (shadow nil) (dust nil) (min-h 60) (feet t))
          (tadidy-test--frames
           1.4 (lambda ()
                 (let ((p (rary-node "player")) (b tadidy--body))
                   (when (eq 'air (tadidy-motion-state-mode b))
                     (setq air t)
                     (when (< (rary-node-w (rary-node "shadow")) tadidy--shadow-width)
                       (setq shadow t)))
                   (when (rary-node "dust-1") (setq dust t))
                   (setq min-h (min min-h (rary-node-h p)))
                   ;; The feet and the center of the sprite stay at the state.
                   (unless (and (< (abs (- (+ (rary-node-y p) (rary-node-h p)) (tadidy-motion-state-y b)))
                                        1e-6)
                                (< (abs (- (+ (rary-node-x p) (/ (rary-node-w p) 2.0))
                                           (tadidy-motion-state-x b)))
                                   1e-6))
                     (setq feet nil)))))
          (should air)
          (should shadow)
          (should dust)
          (should feet)
          ;; The landing squashes the sprite.
          (should (< min-h 55))
          (should (> (tadidy-motion-state-x tadidy--body) (+ x0 300)))
          (should (eq 'ground (tadidy-motion-state-mode tadidy--body)))
          (should (= tadidy-motion-run-speed (tadidy-motion-state-vx tadidy--body)))
          ;; The dust and the shadow are not items.
          (should-not (tadidy--item-id "shadow"))
          (should-not (tadidy--item-id "dust-1")))
        ;; The keys go up: the player stops, the dust goes away, the loop ends.
        (setq keys nil)
        (tadidy-test--frames 1.0)
        (should (tadidy-motion-rest-p tadidy--body))
        (should-not tadidy--dust)
        (should-not (seq-some (lambda (n) (string-prefix-p "dust-" (rary-node-id n))) (rary-nodes)))
        (should-not tadidy--running)))))

(ert-deftest tadidy-test-game-gc-and-dust ()
  ;; The motion loop delays the garbage collection and puts the
  ;; threshold back at its end.  A puff of dust leaves without the
  ;; ghost of rary-fx.
  (let ((gc-cons-threshold 800000))
    (tadidy-test--with-game
      (tadidy-test--with-clock
        (tadidy-test--with-keys
          (setq keys '("Right"))
          (tadidy-right)
          (should (= gc-cons-threshold tadidy--gc-threshold))
          (tadidy-test--frames 0.1)
          (should tadidy--dust)
          (tadidy-test--frames 0.4)
          (setq keys nil)
          (tadidy-test--frames 1.0)
          (should-not tadidy--running)
          (should-not tadidy--dust)
          (should (= gc-cons-threshold 800000))
          (should (= 0 (hash-table-count rary-fx--ghosts)))
          ;; A change of the threshold during the loop stays.
          (tadidy-left)
          (setq gc-cons-threshold 1234567)
          (tadidy-test--frames 1.0)
          (should-not tadidy--running)
          (should (= gc-cons-threshold 1234567)))))))

(ert-deftest tadidy-test-game-player-images ()
  ;; A pose without its file uses the image of the first set.
  (cl-letf (((symbol-function 'tadidy-asset-file)
             (lambda (asset &optional _dark)
               (and (memq asset '(player player-walk1 player-walk2)) (format "/a/%s.svg" asset)))))
    (let ((images (tadidy--player-images nil)))
      (pcase-dolist (`(,pose . ,file) '((player-idle-2 . "/a/player.svg")
                                       (player-land . "/a/player.svg")
                                       (player-run-0 . "/a/player-walk1.svg")
                                       (player-run-5 . "/a/player-walk2.svg")
                                       (player-jump-up . "/a/player-walk1.svg")
                                       (player-fall . "/a/player-walk1.svg")))
        (should (equal file (alist-get pose images))))))
  ;; With all the files: each pose has its own file.
  (let ((images (tadidy--player-images nil)))
    (dolist (pose tadidy-motion-poses)
      (should (string-suffix-p (format "assets/%s.svg" pose) (alist-get pose images))))))

(ert-deftest tadidy-test-game-current-item ()
  ;; The entry near the player becomes the selection, without a new window.
  (tadidy-test--with-game
    (let* ((rado (tadidy-test--node-of "Appeler Rado"))
           (it (tadidy--item rado))
           (b (tadidy-motion-state-copy tadidy--body)))
      (setf (tadidy-motion-state-x b) (- (plist-get it :x) 40.0))
      (setq tadidy--body b)
      (tadidy--motion-update nil 0.0)
      (should (equal rado tadidy--at))
      (should (equal (list rado) (rary-selected-nodes)))
      (should (string-search "09:00 Appeler Rado"
                             (with-current-buffer (messages-buffer) (buffer-string))))
      (should (= 1 (length (window-list))))
      ;; Far from all entries: no current item, the selection stays.
      (setq b (tadidy-motion-state-copy tadidy--body))
      (setf (tadidy-motion-state-x b) (- (plist-get it :x) 200.0))
      (setq tadidy--body b)
      (tadidy--motion-update nil 0.0)
      (should-not tadidy--at)
      (should (equal (list rado) (rary-selected-nodes))))))

(ert-deftest tadidy-test-game-done ()
  (tadidy-test--with-game
    (tadidy--go (tadidy-test--node-of "Lire RFC"))
    (tadidy-done)
    (should (string-match-p "^\\* DONE Lire RFC"
                            (with-temp-buffer (insert-file-contents file) (buffer-string))))
    (let ((id (tadidy-test--node-of "Lire RFC")))
      (should (plist-get (tadidy--item id) :done))
      (should-not (rary-node-tint (rary-node id)))
      (should (string-suffix-p "assets/task-done.svg" (rary-node-image (rary-node id))))
      (should (rary-node (concat id "-badge-done")))
      ;; The selection stays after the new scene.
      (should (equal (list id) (rary-selected-nodes))))))

(ert-deftest tadidy-test-game-hover-and-drop ()
  (tadidy-test--with-game
    (let* ((id (tadidy-test--node-of "Appeler Rado"))
           (it (tadidy--item id))
           (hover (lambda (hit) (run-hook-with-args 'rary-hover-functions hit 1.0 1.0))))
      ;; The label stays short; the popover gives the full title.
      (should (equal "Rado" (rary-node-title (rary-node id))))
      (funcall hover (list 'node id 'body))
      (should (equal id (rary-popover)))
      (should (equal "Rado" (rary-node-title (rary-node id))))
      ;; From the item to its popover: the popover stays.
      (funcall hover (list 'popover id nil))
      (should (equal id (rary-popover)))
      (funcall hover (list 'popover id 'open))
      (should (equal id (rary-popover)))
      (funcall hover nil)
      (should-not (rary-popover))
      (funcall hover (list 'node "d0:h9" 'body))
      (should-not (rary-popover))
      ;; A badge gives the popover of its entry.
      (let ((devis (tadidy-test--node-of "Envoyer devis client")))
        (funcall hover (list 'node (concat devis "-badge-priority") 'body))
        (should (equal devis (rary-popover))))
      (rary-move-node id 999 999)
      (run-hook-with-args 'rary-drop-functions (list id))
      (should (equal (list (plist-get it :x) (plist-get it :y))
                     (list (rary-node-x (rary-node id)) (rary-node-y (rary-node id)))))
      ;; A selection of a node that is not an item does not stay.
      (rary-select (list "d0:h9"))
      (should-not (rary-selected-nodes))
      (rary-select (list "player" id))
      (should (equal (list id) (rary-selected-nodes)))
      ;; The player gives the item where it stands.
      (tadidy-next)
      (rary-select nil)
      (rary-select (list "player"))
      (should (equal (list tadidy--at) (rary-selected-nodes)))
      (tadidy--menu '(node "player" body) 0 0)
      (should (equal tadidy--at (plist-get (rary-panel) :anchor)))
      (should (equal "Ouvrir" (car (tadidy-test--labels 'do))))
      (rary-hide-panel))))

(ert-deftest tadidy-test-game-badges ()
  (tadidy-test--with-game
    (let* ((rapport (tadidy-test--node-of "Rapport"))
           (badge (concat rapport "-badge-done"))
           (n (rary-node badge)))
      ;; Small, at the top right of the sprite.
      (should (eq 'image (rary-node-kind n)))
      (should (< (rary-node-w n) 30))
      (should (> (+ (rary-node-x n) (rary-node-w n))
                 (+ (rary-node-x (rary-node rapport)) (/ (rary-node-w (rary-node rapport)) 2.0))))
      ;; A click on a badge selects its entry, a right click gives its menu.
      (rary-select (list badge))
      (should (equal (list rapport) (rary-selected-nodes)))
      (tadidy--menu (list 'node badge 'body) 0 0)
      (should (equal rapport (plist-get (rary-panel) :anchor)))
      (rary-hide-panel))))

(ert-deftest tadidy-test-game-popover-buttons ()
  (tadidy-test--with-game
    (let* ((read (lambda () (with-temp-buffer (insert-file-contents file) (buffer-string))))
           (lire (tadidy-test--node-of "Lire RFC"))
           (shown nil)
           (show (symbol-function 'rary-show-popover)))
      ;; The popover: full title, time, accent and the buttons of the state.
      (cl-letf (((symbol-function 'rary-show-popover)
                 (lambda (&rest args) (setq shown args) (apply show args))))
        (run-hook-with-args 'rary-hover-functions (list 'node lire 'body) 1.0 1.0)
        ;; The batch frame is dark.
        (should (equal (list lire "Lire RFC" "sans heure" (tadidy--color :slate (tadidy--dark-p))
                             '(done reschedule open delete))
                       (append (seq-take shown 4) (list (mapcar #'car (nth 4 shown))))))
        (dolist (b (nth 4 shown))
          (should (file-exists-p (nth 1 b)))
          (should (stringp (nth 2 b))))
        (run-hook-with-args 'rary-hover-functions
                            (list 'node (tadidy-test--node-of "Rapport") 'body) 1.0 1.0)
        (should (equal (list "16:00" (tadidy--color :done (tadidy--dark-p)) '(done reschedule open delete))
                       (list (nth 2 shown) (nth 3 shown) (mapcar #'car (nth 4 shown)))))
        (run-hook-with-args 'rary-hover-functions
                            (list 'node (tadidy-test--node-of "Migration DB") 'body) 1.0 1.0)
        (should (equal (list "10:00-12:00" #xe8705e) (list (nth 2 shown) (nth 3 shown))))
        (run-hook-with-args 'rary-hover-functions
                            (list 'node (tadidy-test--node-of "Appeler Rado") 'body) 1.0 1.0)
        (should (equal "09:00 · Rado" (nth 2 shown))))
      ;; Right click on the popover: the menu of its entry.
      (tadidy--menu (list 'popover lire nil) 0 0)
      (should (equal lire (plist-get (rary-panel) :anchor)))
      (rary-hide-panel)
      ;; Reschedule: the date panel, then org-schedule.
      (run-hook-with-args 'rary-popover-functions lire 'reschedule)
      (should (equal "Replanifier « Lire RFC »" (plist-get (rary-panel) :title)))
      (tadidy-test--press 'ok 'text "2026-10-12")
      (should (string-match-p "^\\* TODO Lire RFC\nSCHEDULED: <2026-10-12" (funcall read)))
      (should (string-search "Replanifié au lun. 12 octobre. Dans Org : C-c C-s"
                             (with-current-buffer (messages-buffer) (buffer-string))))
      ;; Lire RFC is not on the day anymore.
      (should-not (tadidy-test--node-of "Lire RFC"))
      ;; Done.
      (let ((rado (tadidy-test--node-of "Appeler Rado")))
        (run-hook-with-args 'rary-popover-functions rado 'done)
        (should (string-match-p "^\\* DONE Appeler Rado" (funcall read))))
      ;; Open: the sheet of the entry.  Its button Org brut shows the
      ;; entry in the editor of rary, with the focus.
      (let ((zoe (tadidy-test--node-of "MEETING with Zoé")))
        (run-hook-with-args 'rary-popover-functions zoe 'open)
        (should (equal zoe (plist-get (rary-panel) :anchor)))
        (tadidy-test--press 'raw)
        (let ((editor (window-buffer (selected-window))))
          (should (buffer-local-value 'rary-text-edit-mode editor))
          (should (string-prefix-p "* MEETING with Zoé"
                                   (with-current-buffer editor (buffer-string))))
          (with-current-buffer editor
            (rary-text-edit-abort)))))))

(ert-deftest tadidy-test-game-menu ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (rapport (tadidy-test--node-of "Rapport")))
      (tadidy--menu (list 'node (tadidy-test--node-of "Lire RFC") 'body) 0 0)
      (should (equal '("Ouvrir" "Fait" "Replanifier" "Image" "Salle" "Archiver" "Supprimer")
                     (tadidy-test--labels 'do)))
      ;; No action selected: OK changes nothing.
      (should-not (plist-get (tadidy-test--item 'do) :value))
      ;; Rapport is done: the tile "Rouvrir" in place of "Fait".
      (tadidy--menu (list 'node rapport 'body) 0 0)
      (should (equal '("Ouvrir" "Rouvrir" "Replanifier" "Sans heure" "Image" "Salle" "Archiver" "Supprimer")
                     (tadidy-test--labels 'do)))
      (should-not (plist-get (tadidy-test--option 'do "Rouvrir") :disabled))
      (should-not (plist-get (tadidy-test--option 'do "Ouvrir") :disabled))
      ;; A menu: no button; the footer gives the keys.
      (should-not (plist-get (rary-panel) :buttons))
      (should (equal "RET Ouvrir · t Rouvrir · Suppr Supprimer" (plist-get (rary-panel) :footer)))
      ;; The background: centered.
      (tadidy--menu nil 0 0)
      (should (equal '("Tâche" "Projet" "Article" "Plus…" "Quêtes" "Aujourd'hui" "Date…" "Souterrain"
                       "Ranger" "Actualiser")
                     (tadidy-test--labels 'do)))
      (should (equal "sans heure" (plist-get (rary-panel) :subtitle)))
      (should-not (plist-get (rary-panel) :anchor))
      ;; Aller à une date…: the date panel.
      (tadidy-test--press 'run 'do 'tadidy-goto-date)
      (should (equal "Aller à une date" (plist-get (rary-panel) :title)))
      (rary-hide-panel)
      ;; The right button and the menu key give the panel, not the menu of rary.
      (should (eq 'tadidy-context-menu (key-binding (kbd "<down-mouse-3>"))))
      (should (eq 'tadidy-context-menu (key-binding (kbd "<menu>"))))
      (let ((tadidy--quiet t))
        (rary-select (list rapport)))
      (tadidy-context-menu)
      (should (equal rapport (plist-get (rary-panel) :anchor)))
      (rary-hide-panel))))

(ert-deftest tadidy-test-game-keys ()
  (tadidy-test--with-game
    (dolist (command '(rary-new-node rary-rename rary-set-color rary-link
                       rary-edit-edge-label rary-layout rary-duplicate rary-copy rary-cut
                       rary-paste rary-nudge))
      (should (eq 'tadidy-refuse-edit (command-remapping command nil (list tadidy-mode-map)))))
    ;; The keys of rary-text change nodes: refused too.  C-c C-o opens
    ;; the link of the entry, as in Org: see tadidy-chords-test.el.
    (dolist (key '("C-w" "M-w" "C-y" "S-<left>"
                   "o" "C-c C-f" "C-c C-j"))
      (should (eq 'tadidy-refuse-edit (key-binding (kbd key) nil nil (point-min)))))
    ;; The undo keys undo the last verb in Org.
    (should (eq 'tadidy-undo (command-remapping 'rary-undo nil (list tadidy-mode-map))))
    (dolist (key '("C-/" "C-_"))
      (should (eq 'tadidy-undo (key-binding (kbd key) nil nil (point-min)))))
    (should (equal "C-/" (tadidy--key 'tadidy-undo)))
    ;; The redo keys do it again.
    (dolist (command '(rary-redo undo-redo))
      (should (eq 'tadidy-redo (command-remapping command nil (list tadidy-mode-map)))))
    (dolist (key '("C-?" "C-M-_"))
      (should (eq 'tadidy-redo (key-binding (kbd key) nil nil (point-min)))))
    ;; The delete keys delete the entry in Org.
    (should (eq 'tadidy-delete (command-remapping 'rary-delete-selection nil (list tadidy-mode-map))))
    (dolist (key '("DEL" "<delete>" "<deletechar>"))
      (should (eq 'tadidy-delete (key-binding (kbd key) nil nil (point-min)))))
    (pcase-dolist (`(,key . ,command)
                   '(("<right>" . tadidy-right) ("C-f" . tadidy-right) ("<left>" . tadidy-left)
                     ("C-b" . tadidy-left) ("SPC" . tadidy-jump) ("<up>" . tadidy-up)
                     ("C-p" . tadidy-up) ("<down>" . tadidy-down) ("C-n" . tadidy-down)
                     ("TAB" . tadidy-next) ("<backtab>" . tadidy-previous)
                     ("c" . tadidy-capture)))
      (should (eq command (key-binding (kbd key)))))
    (should (eq 'tadidy-mouse-open (lookup-key tadidy-mode-map [double-mouse-1])))
    (should (eq 'tadidy-mouse-down (lookup-key tadidy-mode-map [down-mouse-1])))))

;; ponytail: the hook of rary runs in `rary-redraw', which needs a graphic
;; window: the test calls `tadidy--view-moved' as the hook does.
(ert-deftest tadidy-test-hud-title-goes-below-a-toolbar-it-meets ()
  "In a narrow window, the date goes below the toolbar of 14 buttons."
  (let ((bar (list 'top-right (append (make-list 14 '(:key k)) (make-list 4 '(:key nil))))))
    (cl-letf (((symbol-function 'get-buffer-window) (lambda (&rest _) 'win))
              ((symbol-function 'rary-toolbar) (lambda () bar)))
      (cl-letf (((symbol-function 'window-body-width) (lambda (&rest _) 735)))
        (should (= 64 (tadidy--hud-top "Lundi 30 novembre"))))
      (cl-letf (((symbol-function 'window-body-width) (lambda (&rest _) 1508)))
        (should (= 20 (tadidy--hud-top "Lundi 30 novembre")))))))

(ert-deftest tadidy-test-game-pan-shows-the-seen-day ()
  ;; A pan of the view to the next day: the HUD shows its date, the road
  ;; loads the day after it, and f goes to the day after the seen day.
  ;; The drag label tells the day of the drop.
  (tadidy-test--with-game
    (should (memq #'tadidy--view-moved rary-view-changed-hook))
    (rary-set-view (- (* 2.5 (tadidy--day-width)) 500) 0 1.0)
    ;; A graphic display in batch: no face colors, so a light look.
    (cl-letf (((symbol-function 'display-graphic-p) #'always)
              ((symbol-function 'tadidy--dark-p) #'ignore)
              ((symbol-function 'tadidy--window-size) (lambda (&optional _) '(1000 . 600))))
      (tadidy--view-moved))
    (should (equal "Samedi 10 octobre" (car (nth 0 rary--hud))))
    (should (= 0 tadidy--day))
    (tadidy--sync-window)
    (should (memq 3 (tadidy--loaded)))
    (tadidy-next-day)
    (should (equal '(10 11 2026) tadidy--date))
    (should (equal "dim. 11 octobre" (tadidy--short-date '(10 11 2026))))))

(ert-deftest tadidy-test-game-days ()
  ;; f and b: a loaded day, the player goes to its start.  The origin stays.
  (tadidy-test--with-game
    (let ((origin tadidy--origin)
          (w (tadidy--day-width)))
      (tadidy-next)
      (tadidy-next-day)
      (should (equal '(10 9 2026) tadidy--date))
      (should (= 1 tadidy--day))
      (should (equal "Vendredi 9 octobre" (car (nth 0 rary--hud))))
      (should-not tadidy--at)
      (should-not tadidy--goal)
      (should (= (rary-node-x (rary-node "player")) w))
      (should (= origin tadidy--origin))
      (should (memq 2 (tadidy--loaded)))
      (tadidy-previous-day)
      (should (equal "Jeudi 8 octobre" (car (nth 0 rary--hud))))
      (should (= (rary-node-x (rary-node "player")) 0))
      ;; A far day starts the road again: it is the day index 0.
      (tadidy-goto-date)
      (tadidy-test--press 'ok 'text "2026-12-20")
      (should (equal '(12 20 2026) tadidy--date))
      (should (= (calendar-absolute-from-gregorian '(12 20 2026)) tadidy--origin))
      (should (equal '(-1 0 1) (tadidy--loaded)))
      (should (= (tadidy--start-x 0) (tadidy-motion-state-x tadidy--body)))
      ;; Today (1 January 2026 in the tests) is far too.
      (tadidy-today)
      (should (equal '(1 1 2026) tadidy--date))
      (should (equal "Jeudi 1 janvier" (car (nth 0 rary--hud)))))))

;;;; Editor, drag, capture, live update

(defun tadidy-test--read (file)
  "Return the text of FILE."
  (with-temp-buffer (insert-file-contents file) (buffer-string)))

(defun tadidy-test--editors ()
  "Return the live editor buffers of rary-text."
  (seq-filter (lambda (b) (buffer-local-value 'rary-text-edit-mode b)) (buffer-list)))

(ert-deftest tadidy-test-game-editor ()
  (tadidy-test--with-game
    (let* ((zoe (tadidy-test--node-of "MEETING with Zoé"))
           (edit (symbol-function 'rary-text-edit-entry))
           (build (symbol-function 'tadidy--build))
           (args nil)
           (builds 0))
      ;; No function of rary-text: no node editor and no node menu items.
      (should (equal (list #'tadidy--activate) rary-node-activate-functions))
      (should-not rary-context-menu-functions)
      ;; RET and double click on the player open nothing.
      (tadidy-next)
      (run-hook-with-args 'rary-node-activate-functions "player")
      (should-not (tadidy-test--editors))
      (should-not (rary-panel))
      ;; RET on an entry: its sheet, next to it.
      (rary-select (list zoe))
      (rary-activate)
      (should (equal zoe (plist-get (rary-panel) :anchor)))
      (should (equal "MEETING with Zoé" (plist-get (rary-panel) :title)))
      (rary-hide-panel)
      (cl-letf (((symbol-function 'rary-text-edit-entry)
                 (lambda (&rest a) (setq args a) (apply edit a)))
                ((symbol-function 'tadidy--build)
                 (lambda () (cl-incf builds) (funcall build))))
        ;; e on an entry: the editor of rary on its heading, with the focus.
        ;; In batch, the floating frame is a window.
        (should (eq 'tadidy-open-entry (key-binding "e")))
        (tadidy-open-entry)
        (should (equal (list (plist-get (tadidy--item zoe) :marker) nil "MEETING with Zoé" zoe)
                       args))
        (let ((editor (window-buffer (selected-window))))
          (should (equal (list editor) (tadidy-test--editors)))
          (should (eq (find-buffer-visiting file) (buffer-base-buffer editor)))
          (should (string-prefix-p "* MEETING with Zoé" (with-current-buffer editor (buffer-string))))
          (should-not (string-search "Déjeuner" (with-current-buffer editor (buffer-string))))
          ;; A close draws the day again.
          (setq builds 0)
          (with-current-buffer editor
            (rary-text-edit-abort))
          (should-not (buffer-live-p editor))
          (should (= 1 builds))
          (should (eq (current-buffer) (window-buffer (selected-window)))))))))

(ert-deftest tadidy-test-game-editor-mode-change ()
  ;; M-x org-mode in the editor kills its local hooks: the close still
  ;; draws the day again.
  (tadidy-test--with-game
    (let* ((build (symbol-function 'tadidy--build))
           (builds 0)
           (editor (tadidy--show (tadidy-test--node-of "MEETING with Zoé"))))
      (with-current-buffer editor
        (org-mode)
        (should (memq #'tadidy--editor-closed rary-text-edit-closed-functions)))
      (cl-letf (((symbol-function 'tadidy--build)
                 (lambda () (cl-incf builds) (funcall build))))
        (with-current-buffer editor
          (rary-text-edit-abort)))
      (should (= 1 builds)))))

(defun tadidy-test--drag (title minutes &optional bottom event)
  "Drag the item with TITLE and release it.
The center of the sprite goes to the x of MINUTES and its bottom to
BOTTOM (default the ground).  EVENT is the last event of the drag."
  (let* ((id (tadidy-test--node-of title))
         (n (rary-node id))
         (last-input-event (or event '(mouse-1 nil))))
    (rary-move-node id (- (tadidy-time-x minutes) (/ (rary-node-w n) 2.0))
                    (- (or bottom 0) (rary-node-h n)))
    (run-hook-with-args 'rary-drop-functions (list id))
    id))

(ert-deftest tadidy-test-game-drag ()
  (tadidy-test--with-game
    (let ((read (lambda () (tadidy-test--read file)))
          (messages (lambda () (with-current-buffer (messages-buffer) (buffer-string)))))
      (should (= 600 (tadidy--target (tadidy-time-x 600) 0)))
      (should-not (tadidy--target (tadidy-time-x 600) -400))
      (should (eq 'out (tadidy--target 100 0)))
      ;; During a drag, a caption shows the target time.
      (let* ((id (tadidy-test--node-of "Migration DB"))
             (n (rary-node id)))
        (setq tadidy--dragging t)
        (rary-move-node id (- (tadidy-time-x 840) (/ (rary-node-w n) 2.0)) (rary-node-y n))
        (should (eq 'caption (rary-node-kind (rary-node "drag"))))
        (should (string-search " 14:00<" (rary-node-text (rary-node "drag"))))
        (setq tadidy--dragging nil)
        (rary-delete-node "drag"))
      ;; SCHEDULED with a range: org-schedule, the duration stays.
      (tadidy-test--drag "Migration DB" 840)
      (should (string-match-p "^\\* TODO Migration DB\nSCHEDULED: <2026-10-08 [^ >]+ 14:00-16:00>"
                              (funcall read)))
      (should (string-search "Replanifié à 14:00. Dans Org : C-c C-s" (funcall messages)))
      (let ((it (tadidy--item (tadidy-test--node-of "Migration DB"))))
        (should (equal '(840 960) (list (plist-get it :start) (plist-get it :end)))))
      ;; An appointment (an active timestamp): the range moves.
      (tadidy-test--drag "MEETING with Zoé" 900)
      (should (string-match-p "with Zoé +:MEETING:\n<2026-10-08 Thu 15:00-16:00>" (funcall read)))
      (should (string-search "Replanifié à 15:00. Dans Org : C-c ." (funcall messages)))
      ;; In the sky: the time of the x.
      (tadidy-test--drag "Appeler Rado" 600 -400)
      (should (string-match-p "^\\* TODO Appeler Rado\nSCHEDULED: <2026-10-08 [^ >]+ 10:00>" (funcall read)))
      ;; "Sans heure" in the menu of the item removes the time.
      (tadidy-test--act "Appeler Rado" 'untime)
      (should (string-match-p "^\\* TODO Appeler Rado\nSCHEDULED: <2026-10-08 [^ >]+>" (funcall read)))
      (should-not (plist-get (tadidy--item (tadidy-test--node-of "Appeler Rado")) :start))
      (should (string-search "Heure retirée. Dans Org : C-c C-s" (funcall messages)))
      ;; An entry without time on the ground gets a time.
      (tadidy-test--drag "Lire RFC" 810)
      (should (string-match-p "^\\* TODO Lire RFC\nSCHEDULED: <2026-10-08 [^ >]+ 13:30>" (funcall read)))
      ;; A deadline: org-deadline.
      (with-current-buffer (find-buffer-visiting file)
        (goto-char (point-max))
        (insert "* TODO Échéance\nDEADLINE: <2026-10-08 Thu 18:00>\n")
        (save-buffer))
      (tadidy-refresh)
      (tadidy-test--drag "Échéance" 1140)
      (should (string-match-p "^\\* TODO Échéance\nDEADLINE: <2026-10-08 [^ >]+ 19:00>" (funcall read)))
      (should (string-search "Dans Org : C-c C-d" (funcall messages)))
      ;; No change in Org: Escape, out of the day, the player.
      (let ((before (funcall read))
            (dejeuner (tadidy-test--node-of "Déjeuner")))
        (tadidy-test--drag "Déjeuner" 600 0 'escape)
        (should (equal "Replanification annulée" (tadidy-test--toast)))
        ;; The routines zone of the day.
        (tadidy-test--drag "Déjeuner" (* 60 (- tadidy-day-start 2)))
        (let ((n (gethash dejeuner tadidy--nodes)))
          (should (equal (list (plist-get n :x) (plist-get n :y))
                         (list (rary-node-x (rary-node dejeuner)) (rary-node-y (rary-node dejeuner))))))
        ;; A press on the player selects the item, which does not move.
        (tadidy--go (tadidy-test--node-of "Rapport"))
        (setq tadidy--dragging t tadidy--fixed nil)
        (rary-select (list "player"))
        (should tadidy--fixed)
        (let* ((id (car (rary-selected-nodes)))
               (n (gethash id tadidy--nodes)))
          (should (equal id (tadidy-test--node-of "Rapport")))
          (rary-move-node id 1500 -300)
          (should (= (plist-get n :x) (rary-node-x (rary-node id))))
          (let ((last-input-event '(mouse-1 nil)))
            (run-hook-with-args 'rary-drop-functions (list id))))
        (setq tadidy--dragging nil tadidy--fixed nil)
        (should (equal before (funcall read)))))))

(ert-deftest tadidy-test-game-drag-anywhere ()
  ;; A drop at any height gives the time of the x, and the date of its day.
  (tadidy-test--with-game
    (let* ((inhibit-message t)
           (read (lambda () (tadidy-test--read file)))
           (messages (lambda () (with-current-buffer (messages-buffer) (buffer-string))))
           (lire (tadidy-test--node-of "Lire RFC"))
           (n (rary-node lire)))
      ;; Without time: a floating item, without "Sans heure" in its menu.
      (should (plist-get (tadidy--item lire) :floating))
      (dolist (title '("Lire RFC" "Sport"))
        (tadidy--menu (list 'node (tadidy-test--node-of title) 'body) 0 0)
        (should-not (member "Sans heure" (tadidy-test--labels 'do)))
        (rary-hide-panel))
      ;; The caption gives the time even in the sky.
      (setq tadidy--dragging t)
      (rary-move-node lire (- (tadidy-time-x 660) (/ (rary-node-w n) 2.0)) (- -400 (rary-node-h n)))
      (should (string-search " 11:00<" (rary-node-text (rary-node "drag"))))
      (setq tadidy--dragging nil)
      (rary-delete-node "drag")
      ;; At the height of the clouds, without a vertical move.
      (tadidy-test--drag "Lire RFC" 660 (- tadidy-float-height))
      (should (string-match-p "^\\* TODO Lire RFC\nSCHEDULED: <2026-10-08 [^ >]+ 11:00>" (funcall read)))
      (should (string-search "Replanifié à 11:00. Dans Org : C-c C-s" (funcall messages)))
      ;; On a platform (the first level), then high in the sky.
      (tadidy-test--drag "Lire RFC" 690 (- tadidy-level-height))
      (should (string-match-p "^\\* TODO Lire RFC\nSCHEDULED: <2026-10-08 [^ >]+ 11:30>" (funcall read)))
      (tadidy-test--drag "Lire RFC" 720 -600)
      (should (string-match-p "^\\* TODO Lire RFC\nSCHEDULED: <2026-10-08 [^ >]+ 12:00>" (funcall read)))
      ;; Another day: its date.  An active timestamp gets the new date too.
      (dolist (title '("Envoyer devis client" "Déjeuner"))
        (let* ((id (tadidy-test--node-of title))
               (n (rary-node id))
               (last-input-event '(mouse-1 nil)))
          (rary-move-node id (- (tadidy-time-x 540 1) (/ (rary-node-w n) 2.0)) -300)
          (run-hook-with-args 'rary-drop-functions (list id))))
      (should (string-match-p "Envoyer devis client\nSCHEDULED: <2026-10-09 [^ >]+ 09:00>" (funcall read)))
      (should (string-match-p "^\\* Déjeuner\n<2026-10-09 [^ >]+ 09:00>" (funcall read)))
      (should (string-search "Replanifié au ven. 9 octobre à 09:00. Dans Org : C-c ." (funcall messages)))
      (should (= 1 (tadidy--id-day (tadidy-test--node-of "Déjeuner"))))
      ;; The routines zone: refused, with a message.
      (let ((before (funcall read)))
        (tadidy-test--drag "Lire RFC" (* 60 (- tadidy-day-start 1)) -300)
        (should (equal "Hors des heures de la journée : rien ne change" (tadidy-test--toast)))
        (should (equal before (funcall read))))
      ;; "Sans heure" on a timestamp: the date stays.
      (progn
        (tadidy-test--act "MEETING with Zoé" 'untime)
        (should (string-match-p "with Zoé +:MEETING:\n<2026-10-08 Thu>" (funcall read)))
        (should (string-search "Heure retirée. Dans Org : C-c ." (funcall messages)))))))

;; A drag by the mouse binding of the buffer, as a real drag.

(defun tadidy-test--mouse-drag (from title minutes &optional k)
  "Press on node FROM, drag and release by the binding of \=`<down-mouse-1>'.
The drag moves the item with TITLE by the distance from its center x
to the x of MINUTES on day index K (default 0).  `rary-hit' gives
FROM at the press, nil for FROM `none', or (node FROM body) for a
node ID FROM.  The press is at the pixel (400 . 300); `read-event'
gives 3 moves, then the release.
Return the item ID."
  (let* ((id (tadidy-test--node-of title))
         (n (rary-node id))
         (s (* rary--zoom rary--scale))
         (dx (* s (- (tadidy-time-x minutes k) (+ (rary-node-x n) (/ (rary-node-w n) 2.0)))))
         (at (lambda (x) (list (selected-window) nil (cons (round x) 300) 0)))
         (events (append (mapcar (lambda (f) (list 'mouse-movement (funcall at (+ 400 (* f dx)))))
                                 '(0.3 0.7 1.0))
                         (list (list 'mouse-1 (funcall at (+ 400 dx))))))
         ;; The mock of `read-event' sets it: keep the change here.
         (last-input-event nil))
    (cl-letf (((symbol-function 'rary-hit)
               (lambda (&rest _) (cond ((eq from 'none) nil)
                                       ((consp from) from)
                                       (t (list 'node from 'body)))))
              ((symbol-function 'read-event)
               (lambda (&rest _) (setq last-input-event (pop events)))))
      (funcall (key-binding [down-mouse-1]) (list 'down-mouse-1 (funcall at 400))))
    id))

(ert-deftest tadidy-test-game-drag-parts ()
  ;; A press on a sparkle, a badge, a mark, the smoke or the glow drags the entry.
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (read (lambda () (tadidy-test--read file))))
      ;; A done entry keeps its CLOSED line.
      (with-current-buffer (find-buffer-visiting file)
        (goto-char (point-min))
        (search-forward "* DONE Rapport\n")
        (insert "CLOSED: [2026-10-08 Thu 08:45] ")
        (save-buffer))
      (tadidy-refresh)
      (tadidy-test--mouse-drag (concat (tadidy-test--node-of "Rapport") "-sp0") "Rapport" 1080)
      (should (string-match-p "^\\* DONE Rapport\n.*SCHEDULED: <2026-10-08 [^ >]+ 18:00>" (funcall read)))
      (should (string-match-p "^\\* DONE Rapport\n.*CLOSED: \\[2026-10-08 [^ ]+ 08:45\\]" (funcall read)))
      (tadidy-test--mouse-drag (concat (tadidy-test--node-of "Rapport") "-badge-done") "Rapport" 1110)
      (should (string-match-p "SCHEDULED: <2026-10-08 [^ >]+ 18:30>" (funcall read)))
      ;; The halo, the ring and the icon of a mark.
      (tadidy--set-mark (tadidy-test--node-of "Lire RFC") 'star)
      (pcase-dolist (`(,part . ,minutes) '(("-halo" . 780) ("-ring" . 810) ("-mark" . 840)))
        (tadidy-test--mouse-drag (concat (tadidy-test--node-of "Lire RFC") part) "Lire RFC" minutes)
        (should (string-match-p (format "^\\* TODO Lire RFC\n.*SCHEDULED: <2026-10-08 [^ >]+ %s>"
                                        (tadidy--hhmm minutes))
                                (funcall read))))
      ;; The smoke of the restaurant.
      (tadidy-test--mouse-drag (concat (tadidy-test--node-of "Déjeuner") "-smoke") "Déjeuner" 750)
      (should (string-match-p "^\\* Déjeuner\n<2026-10-08 Thu 12:30>" (funcall read)))
      ;; The glow below the item under the pointer.
      (tadidy--hover-item (tadidy-test--node-of "Appeler Rado"))
      (should (rary-node "glow"))
      (tadidy-test--mouse-drag "glow" "Appeler Rado" 570)
      (should (string-match-p "^\\* TODO Appeler Rado\nSCHEDULED: <2026-10-08 [^ >]+ 09:30>" (funcall read)))
      ;; The popover of the item, out of its buttons: it covers the mark.
      (tadidy--popover (tadidy-test--node-of "Lire RFC"))
      (should (rary-popover))
      (tadidy-test--mouse-drag (list 'popover (tadidy-test--node-of "Lire RFC") nil) "Lire RFC" 870)
      (should-not (rary-popover))
      (should (string-match-p "^\\* TODO Lire RFC\n.*SCHEDULED: <2026-10-08 [^ >]+ 14:30>" (funcall read)))
      ;; The cloud of an entry without time: decor, not a node.
      (let* ((it (tadidy--item (tadidy-test--node-of "Envoyer devis client")))
             (s (* rary--zoom rary--scale))
             (wx (- (plist-get it :x) 20))
             (wy (+ (plist-get it :y) (plist-get it :h) 5)))
        (should (equal (tadidy-test--node-of "Envoyer devis client") (tadidy--cloud-item wx wy)))
        (should-not (tadidy--cloud-item wx (+ wy 40)))
        (rary-set-view (- wx (/ 400.0 s)) (- wy (/ 300.0 s)) rary--zoom)
        (tadidy-test--mouse-drag 'none "Envoyer devis client" 900))
      (should (string-match-p "Envoyer devis client\nSCHEDULED: <2026-10-08 [^ >]+ 15:00>" (funcall read)))
      ;; A press on the player: no change.
      (let ((before (funcall read)))
        (tadidy--go (tadidy-test--node-of "Appeler Rado"))
        (tadidy-test--mouse-drag "player" "Appeler Rado" 700)
        (should (equal before (funcall read)))))))

(ert-deftest tadidy-test-game-drag-habit ()
  ;; A habit dropped in the hours gets a time and goes on the road.
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (read (lambda () (tadidy-test--read file)))
          (messages (lambda () (with-current-buffer (messages-buffer) (buffer-string))))
          (sport (lambda () (tadidy--item (tadidy-test--node-of "Sport")))))
      (should (tadidy--penned-p (funcall sport)))
      (should (< (plist-get (funcall sport) :x) tadidy-routine-zone))
      (tadidy-test--mouse-drag (tadidy-test--node-of "Sport") "Sport" 450)
      ;; The date of SCHEDULED, the repeater and the style stay.
      (should (string-match-p "^\\* TODO Sport\nSCHEDULED: <2026-10-01 [^ >]+ 07:30 \\.\\+1d>\n:PROPERTIES:\n:STYLE: habit\n"
                              (funcall read)))
      (should (string-search "Replanifié à 07:30. Dans Org : C-c C-s" (funcall messages)))
      (let ((it (funcall sport)))
        (should (= 450 (plist-get it :start)))
        (should-not (tadidy--penned-p it))
        (should (eq 'habit-exercise (plist-get it :asset)))
        (should (= (tadidy-time-x 450) (+ (plist-get it :x) (/ (plist-get it :w) 2))))
        (should (= 0 (+ (plist-get it :y) (plist-get it :h)))))
      ;; Above the pen, the caption says "sans heure".
      (let* ((id (tadidy-test--node-of "Sport"))
             (n (rary-node id)))
        (setq tadidy--dragging t)
        (rary-move-node id 100 (rary-node-y n))
        (should (string-search ">sans heure<" (rary-node-text (rary-node "drag"))))
        (setq tadidy--dragging nil)
        (rary-delete-node "drag"))
      ;; Back in the pen: no time.
      (tadidy-test--drag "Sport" (* 60 (- tadidy-day-start 2)))
      (should (string-match-p "^\\* TODO Sport\nSCHEDULED: <2026-10-01 [^ >]+ \\.\\+1d>\n" (funcall read)))
      (should (string-search "Heure retirée. Dans Org : C-c C-s" (funcall messages)))
      (should (tadidy--penned-p (funcall sport)))
      ;; "Sans heure" of the menu does the same.
      (tadidy-test--drag "Sport" 1200)
      (should (string-match-p "SCHEDULED: <2026-10-01 [^ >]+ 20:00 \\.\\+1d>" (funcall read)))
      (tadidy--menu (list 'node (tadidy-test--node-of "Sport") 'body) 0 0)
      (should (tadidy-test--option 'do "Sans heure"))
      (should-not (plist-get (tadidy-test--option 'do "Sans heure") :disabled))
      (tadidy-test--press 'run 'do 'untime)
      (should (string-match-p "SCHEDULED: <2026-10-01 [^ >]+ \\.\\+1d>" (funcall read)))
      ;; On another day: the date of that day.
      (tadidy-test--drag "Sport" 540)
      (let* ((id (tadidy-test--node-of "Sport"))
             (n (rary-node id))
             (last-input-event '(mouse-1 nil)))
        (rary-move-node id (- (tadidy-time-x 600 1) (/ (rary-node-w n) 2.0)) -100)
        (run-hook-with-args 'rary-drop-functions (list id)))
      (should (string-match-p "SCHEDULED: <2026-10-09 [^ >]+ 10:00 \\.\\+1d>\n:PROPERTIES:\n:STYLE: habit"
                              (funcall read)))
      ;; A habit without SCHEDULED: refused.
      (with-current-buffer (find-buffer-visiting file)
        (goto-char (point-max))
        (insert "* TODO Yoga\nDEADLINE: <2026-10-08 Thu 08:00>\n:PROPERTIES:\n:STYLE: habit\n:END:\n")
        (save-buffer))
      (tadidy-refresh)
      (let ((before (funcall read)))
        (should (= 480 (plist-get (tadidy--item (tadidy-test--node-of "Yoga")) :start)))
        (tadidy--menu (list 'node (tadidy-test--node-of "Yoga") 'body) 0 0)
        (should (plist-get (tadidy-test--option 'do "Sans heure") :disabled))
        (should (plist-get (tadidy-test--option 'do "Replanifier") :disabled))
        (rary-hide-panel)
        (tadidy-test--drag "Yoga" 600)
        (should (string-search "Habitude sans date planifiée : planifiez-la dans Org (C-c C-s)"
                               (funcall messages)))
        (should (equal before (funcall read)))))))

(ert-deftest tadidy-test-game-capture ()
  (tadidy-test--with-game
    (let ((templates (copy-tree org-capture-templates))
          (capture (lambda (minutes title)
                     (tadidy--create minutes)
                     (with-current-buffer (seq-find (lambda (b) (string-prefix-p "CAPTURE-" (buffer-name b)))
                                                    (buffer-list))
                       (insert title)
                       (org-capture-finalize)))))
      (should (equal (list 'file file) (tadidy--capture-target)))
      (funcall capture 930 "Appeler la banque")
      (should (string-match-p "^\\* TODO Appeler la banque\nSCHEDULED: <2026-10-08 [^ >]+ 15:30>"
                              (tadidy-test--read file)))
      (should (string-search "Créée. Dans Org : M-x org-capture"
                             (with-current-buffer (messages-buffer) (buffer-string))))
      ;; The day draws again with the new entry.
      (should (equal 930 (plist-get (tadidy--item (tadidy-test--node-of "Appeler la banque")) :start)))
      ;; In the sky or on a cloud: no time.
      (funcall capture nil "Trier les photos")
      (should (string-match-p "^\\* TODO Trier les photos\nSCHEDULED: <2026-10-08 [^ >:]+>"
                              (tadidy-test--read file)))
      (should (tadidy-test--node-of "Trier les photos"))
      (should (equal templates org-capture-templates)))))

(ert-deftest tadidy-test-game-live ()
  (tadidy-test--with-game
    (let ((org (find-buffer-visiting file))
          (fire (lambda ()
                  (should (timerp tadidy--live-timer))
                  (cancel-timer tadidy--live-timer)
                  (tadidy--live-update))))
      ;; A new scene does not start the timer.
      (should-not tadidy--live-timer)
      (with-current-buffer org
        (goto-char (point-min))
        (re-search-forward "Lire RFC")
        (replace-match "Lire la RFC 9110" t t))
      (should (tadidy-test--node-of "Lire RFC"))
      ;; During a drag: no new scene, the timer starts again.
      (setq tadidy--dragging t)
      (funcall fire)
      (should (tadidy-test--node-of "Lire RFC"))
      (setq tadidy--dragging nil)
      (funcall fire)
      (should (tadidy-test--node-of "Lire la RFC 9110"))
      (should-not tadidy--live-timer)
      ;; A save starts the timer too.
      (with-current-buffer org
        (save-buffer))
      (funcall fire)
      ;; The game buffer dies: the watch stops.
      (kill-buffer tadidy--buffer)
      (should-not (memq #'tadidy--source-changed (buffer-local-value 'after-change-functions org)))
      (with-current-buffer org
        (insert " "))
      (should-not tadidy--live-timer))))

(ert-deftest tadidy-test-game-style ()
  (tadidy-test--with-game
    (should (equal (list :mode 'text :color (tadidy--color :label (tadidy--dark-p))
                         :outline (tadidy--color :label-line (tadidy--dark-p)) :size 12 :screen t)
                   rary--image-label-style))
    (should (= 4 rary--text-min-px))
    (should (equal '(nil 0) rary--hud-style))
    (should (eq 'caption (rary-node-kind (rary-node "d0:h9"))))
    ;; The help line is at the bottom of the canvas.
    (should (< (nth 2 (nth 1 rary--hud)) 0))))

;;;; Road: a window of days and the week view

(defun tadidy-test--walk-to (x)
  "Put the player on the ground at X, follow its day and load the days."
  (let ((b (tadidy-motion-state-copy tadidy--body)))
    (setf (tadidy-motion-state-x b) (float x)
          (tadidy-motion-state-y b) 0.0
          (tadidy-motion-state-mode b) 'ground
          (tadidy-motion-state-surface b) tadidy-motion-ground)
    (setq tadidy--body b))
  (tadidy--follow)
  (tadidy--sync-window))

(defun tadidy-test--check-ids ()
  "Check that the nodes of the days are the nodes of the loaded days, once."
  (let ((ids (delq nil (mapcar (lambda (n) (and (tadidy--id-day (rary-node-id n)) (rary-node-id n)))
                               (rary-nodes)))))
    (should (= (length ids) (length (delete-dups (copy-sequence ids)))))
    (should (= (length ids) (hash-table-count tadidy--nodes)))
    (dolist (k (tadidy--loaded))
      (should (equal (sort (copy-sequence (plist-get (gethash k tadidy--days) :ids)) #'string<)
                     (sort (seq-filter (lambda (id) (eql k (tadidy--id-day id))) ids) #'string<))))
    (dolist (id ids)
      (should (memq (tadidy--id-day id) (tadidy--loaded))))))

(ert-deftest tadidy-test-road-window ()
  (tadidy-test--with-game
    (let ((w (tadidy--day-width))
          (inhibit-message t))
      ;; The player starts in the first third of day 0: the day before
      ;; the previous day loads after the first frame.
      (should (equal '(-1 0 1) (tadidy--loaded)))
      (should (timerp tadidy--sync-timer))
      (let ((n3 (length rary--decor)))
        (tadidy--sync-window)
        (should (equal '(-2 -1 0 1) (tadidy--loaded)))
        (let ((inhibit-message nil))
          (message "tadidy road: decor %d items for 3 days, %d for 4 days" n3 (length rary--decor))))
      (should (< (length rary--decor) 600))
      (tadidy-test--check-ids)
      (should (string-prefix-p "d-2:" (car (plist-get (gethash -2 tadidy--days) :ids))))
      ;; The middle of the day: no change.
      (tadidy-test--walk-to (/ w 2.0))
      (should (equal '(-2 -1 0 1) (tadidy--loaded)))
      ;; The last third: the day after the next day.
      (tadidy-test--walk-to (- w (/ w 3.0) -10))
      (should (equal '(-2 -1 0 1 2) (tadidy--loaded)))
      (should (= 0 tadidy--day))
      (tadidy-test--check-ids)
      ;; Midnight: the date changes, and the day 3 days away goes.
      (tadidy-test--walk-to (+ w 10))
      (should (= 1 tadidy--day))
      (should (equal '(10 9 2026) tadidy--date))
      (should (equal "Vendredi 9 octobre" (car (nth 0 rary--hud))))
      (should (equal '(-1 0 1 2) (tadidy--loaded)))
      (tadidy-test--check-ids)
      ;; The world has the surfaces of the loaded days only.
      (should (equal (tadidy--window-world) tadidy--world))
      ;; Back to the left: the far right day goes.
      (tadidy-test--walk-to (- (* 2 w)))
      (should (= -2 tadidy--day))
      (should (equal '(-4 -3 -2 -1 0) (tadidy--loaded)))
      (tadidy-test--check-ids))))

(ert-deftest tadidy-test-road-midnight ()
  ;; The player runs over midnight: the HUD and `tadidy--date' change
  ;; without a new scene.  No node of day 0 changes.
  (tadidy-test--with-game
    (tadidy-test--with-clock
      (tadidy-test--with-keys
        (let ((w (tadidy--day-width))
              (ids (plist-get (gethash 0 tadidy--days) :ids))
              (dates nil))
          (tadidy-test--walk-to (- w 200))
          (setq keys '("Right"))
          (tadidy-right)
          (tadidy-test--frames 1.0 (lambda () (cl-pushnew (car (nth 0 rary--hud)) dates :test #'equal)))
          (setq keys nil)
          (tadidy-test--frames 0.5)
          (should (> (tadidy-motion-state-x tadidy--body) (+ w 100)))
          (should (equal '("Vendredi 9 octobre" "Jeudi 8 octobre") dates))
          (should (equal '(10 9 2026) tadidy--date))
          (should (= 1 tadidy--day))
          (should (equal ids (plist-get (gethash 0 tadidy--days) :ids)))
          ;; The sync timer loads the day after the next day.
          (tadidy--sync-window)
          (should (memq 2 (tadidy--loaded))))))))

(defmacro tadidy-test--count-loads (&rest body)
  "Run BODY and return the list of the days that `tadidy--load-day' drew."
  (declare (indent 0))
  `(let ((loads nil)
         (load (symbol-function 'tadidy--load-day)))
     (cl-letf (((symbol-function 'tadidy--load-day)
                (lambda (k entries) (push k loads) (funcall load k entries))))
       ,@body)
     (sort loads #'<)))

(ert-deftest tadidy-test-road-verbs ()
  ;; A verb draws only the days that changed.
  (tadidy-test--with-game
    (let ((inhibit-message t))
      (should (equal '(0) (tadidy-test--count-loads
                            (rary-select (list (tadidy-test--node-of "Lire RFC")))
                            (tadidy-done))))
      (should (plist-get (tadidy--item (tadidy-test--node-of "Lire RFC")) :done))
      ;; The live update after the verb: nothing changed.
      (should-not (tadidy-test--count-loads (tadidy--live-update)))
      ;; A change of an entry of day 1 in Org: only day 1.
      (should (equal '(1) (tadidy-test--count-loads
                            (with-current-buffer (find-buffer-visiting file)
                              (goto-char (point-min))
                              (re-search-forward "Autre jour")
                              (replace-match "Autre jour encore" t t))
                            (tadidy--live-update))))
      (should (tadidy-test--node-of "Autre jour encore"))
      ;; Reschedule to the next day: the two days.
      (should (equal '(0 1) (tadidy-test--count-loads
                              (tadidy--reschedule (tadidy-test--node-of "Appeler Rado"))
                              (tadidy-test--press 'ok 'text "2026-10-09"))))
      (should (eql 1 (tadidy--id-day (tadidy-test--node-of "Appeler Rado"))))
      ;; A drop on another day moves the entry to that day.  A drop on
      ;; the day of the item uses the date of that day.
      (should (equal '(0 1) (tadidy-test--count-loads (tadidy-test--drag "Appeler Rado" 600))))
      (should (eql 0 (tadidy--id-day (tadidy-test--node-of "Appeler Rado"))))
      (should (string-match-p "Appeler Rado\nSCHEDULED: <2026-10-08 [^ >]+ 10:00>"
                              (with-current-buffer (find-buffer-visiting file) (buffer-string))))
      (let ((id (tadidy-test--node-of "Autre jour encore")))
        (rary-move-node id (- (tadidy-time-x 840 1) 20) -45)
        (let ((last-input-event '(mouse-1 nil)))
          (run-hook-with-args 'rary-drop-functions (list id))))
      ;; The Org buffer has the changes of the test: Tadidy does not save it.
      (should (string-match-p "Autre jour encore\nSCHEDULED: <2026-10-09 [^ >]+ 14:00>"
                              (with-current-buffer (find-buffer-visiting file) (buffer-string))))
      ;; g draws all the loaded days.
      (should (equal (tadidy--loaded) (tadidy-test--count-loads (tadidy-refresh)))))))

(ert-deftest tadidy-test-road-cache ()
  ;; A day reads Org one time while the file does not change.
  (tadidy-test--with-game
    (let ((reads 0)
          (read (symbol-function 'tadidy--read-file)))
      (cl-letf (((symbol-function 'tadidy--read-file)
                 (lambda (f abs) (cl-incf reads) (funcall read f abs))))
        (tadidy-day-entries tadidy-test--date)
        (tadidy-day-entries tadidy-test--date)
        (tadidy--build)
        (should (= 0 reads))
        (with-current-buffer (find-buffer-visiting file)
          (goto-char (point-max))
          (insert "\n* TODO Nouvelle\nSCHEDULED: <2026-10-08 Thu>\n"))
        (should (= 10 (length (tadidy-day-entries tadidy-test--date))))
        (should (= 1 reads))
        (tadidy-day-entries tadidy-test--date)
        (should (= 1 reads)))
      ;; The entries keep their markers, for the verbs.
      (should (markerp (plist-get (car (tadidy-day-entries tadidy-test--date)) :marker)))
      ;; The cache keeps only the days near the loaded days.
      (tadidy-test--walk-to (* 30 (tadidy--day-width)))
      (maphash (lambda (key _) (should (<= (abs (- (cdr key) (tadidy--k-abs 30))) 10)))
               tadidy--cache))))

(ert-deftest tadidy-test-road-week ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (start (float-time)))
      (should (eq 'tadidy-week (key-binding "w")))
      ;; At the lowest zoom of the game, one more - shows the week.
      (setq tadidy--zoom-factor (car tadidy--zoom-range))
      (execute-kbd-macro "-")
      (let ((inhibit-message nil))
        (message "tadidy road: game to week %.1f ms" (* 1000 (- (float-time) start))))
      (should (eq 'open tadidy--week))
      (should tadidy-week-mode)
      ;; Thursday 8 October: the week from Monday 5 to Sunday 11.
      (should (= -3 tadidy--week-first))
      (should (equal '(-3 -2 -1 0 1 2 3) (tadidy--loaded)))
      (should (equal "Semaine du lundi 5 octobre" (car (nth 0 rary--hud))))
      (should (= 0 rary--text-min-px))
      (should-not (rary-node "d0:h9"))
      (should-not (rary-node "d0:e0"))
      (dolist (k (tadidy--loaded))
        (let ((ids (plist-get (gethash k tadidy--days) :ids)))
          (should (eq 'week (plist-get (gethash k tadidy--days) :lod)))
          (should (<= (length ids) 8))
          (should (rary-node (format "d%d:label" k)))))
      (should (string-match-p ">Jeu 8<" (rary-node-text (rary-node "d0:label"))))
      ;; Day 0: the done entry first (its victory image), then the monster.
      (should (string-suffix-p "assets/task-done.svg" (rary-node-image (rary-node "d0:w0"))))
      (should (string-suffix-p "assets/monster.svg" (rary-node-image (rary-node "d0:w1"))))
      (should (= 9 (plist-get (gethash 0 tadidy--days) :total)))
      (should (= 1 (plist-get (gethash 0 tadidy--days) :done)))
      ;; Two gauges (days 0 and 1), one fill (day 0: 1/9).
      (let* ((done (tadidy--color :done (tadidy--dark-p)))
             (fills (seq-filter (lambda (it) (equal (nth 3 it) (list done 1.0))) rary--decor)))
        (should (= 1 (length fills)))
        (pcase-let ((`(,x0 ,_ ,x1) (nth 2 (car fills))))
          (should (< (abs (- (- x1 x0) (/ 1600 9.0))) 1e-6))))
      (should (< (length rary--decor) 200))
      ;; The arrows select a day, the keys of the game do nothing.
      (should (eq 'tadidy-week-next-day (key-binding (kbd "<right>"))))
      (execute-kbd-macro (kbd "<right>"))
      (should (= 1 tadidy--week-day))
      (execute-kbd-macro (kbd "SPC"))
      (should (tadidy-motion-rest-p tadidy--body))
      ;; m: the month of the selected day.
      (require 'tadidy-month)
      (let (shown)
        (cl-letf (((symbol-function 'tadidy-month) (lambda (date) (setq shown date))))
          (execute-kbd-macro "m"))
        (should (equal '(10 9 2026) shown)))
      ;; b: the previous week, the same day of the week.
      (execute-kbd-macro "b")
      (should (= -10 tadidy--week-first))
      (should (= -6 tadidy--week-day))
      (execute-kbd-macro "f")
      (should (= -3 tadidy--week-first))
      ;; RET: back to the game on the selected day, at its start.
      (setq start (float-time))
      (execute-kbd-macro (kbd "RET"))
      (let ((inhibit-message nil))
        (message "tadidy road: week to game %.1f ms" (* 1000 (- (float-time) start))))
      (should-not tadidy--week)
      (should-not tadidy-week-mode)
      (should (= 4 rary--text-min-px))
      (should (= 1 tadidy--day))
      (should (equal '(10 9 2026) tadidy--date))
      (should (equal '(0 1 2) (tadidy--loaded)))
      (should (rary-node "d1:h9"))
      (should (= (tadidy--start-x 1) (tadidy-motion-state-x tadidy--body)))
      (should (eq 'tadidy-right (key-binding (kbd "<right>"))))
      (should (equal "Vendredi 9 octobre" (car (nth 0 rary--hud))))
      (tadidy-test--check-ids)
      ;; w and + on the day of the player: the player stays.
      (tadidy-test--walk-to (+ (tadidy--day-width) 900))
      (execute-kbd-macro "w")
      (should (eq 'open tadidy--week))
      (execute-kbd-macro "+")
      (should-not tadidy--week)
      (should (= (+ (tadidy--day-width) 900) (tadidy-motion-state-x tadidy--body))))))

(ert-deftest tadidy-test-road-memory ()
  ;; A walk of 7 days: the nodes, the days and the cache stay bounded.
  (tadidy-test--with-game
    (let ((w (tadidy--day-width))
          (most-nodes 0) (most-days 0) (most-cache 0)
          (start (float-time)) (loads 0))
      (tadidy--sync-window)
      (let ((load (symbol-function 'tadidy--load-day)))
        (cl-letf (((symbol-function 'tadidy--load-day)
                   (lambda (k entries) (cl-incf loads) (funcall load k entries))))
          (dolist (x (append (number-sequence 0 (* 7 w) 300) (list (+ (* 7 w) 10))))
            (tadidy-test--walk-to x)
            (setq most-nodes (max most-nodes (length (rary-nodes)))
                  most-days (max most-days (hash-table-count tadidy--days))
                  most-cache (max most-cache (hash-table-count tadidy--cache)))
            (should (= (hash-table-count tadidy--nodes) (- (length (rary-nodes)) 2))))))
      (let ((inhibit-message nil))
        (message "tadidy road: walk of 7 days, %d loads, %.1f ms a load, nodes %d at most, days %d, cache %d"
                 loads (/ (* 1000 (- (float-time) start)) (max 1 loads)) most-nodes most-days most-cache))
      (should (= 7 tadidy--day))
      (should (<= most-days 5))
      (should (<= most-nodes (+ (* 5 (+ 3 1 (1+ (- tadidy-day-end tadidy-day-start)))) 9 2 3 1 2 1)))
      (should (<= most-cache 20))
      (should (equal (tadidy--loaded) '(5 6 7 8)))
      (tadidy-test--check-ids))))

;;;; Film

(ert-deftest tadidy-test-showcase ()
  (let* ((read (lambda (file) (with-temp-buffer (insert-file-contents file) (buffer-string))))
         (demo (funcall read tadidy--demo))
         (org-agenda-files nil)
         (org-log-done nil)
         (log-done org-log-done)
         (rary-animate nil)
         (tadidy--need-graphic nil)
         (tadidy-showcase-pause-scale 0)
         (rary-text--edit-place nil)
         (tadidy--repeat-delay 0.45)
         (inhibit-message t)
         (names nil)
         (tadidy-showcase-step-functions (list (lambda (name) (push name names)))))
    (unwind-protect
        (progn
          (tadidy-showcase)
          (with-timeout (60 (error "The film does not end"))
            (while tadidy-showcase--timer
              (accept-process-output nil 0.01)))
          ;; Each step ran: an error stops the film before the end.
          (should (equal (mapcar #'car (tadidy-showcase--script)) (nreverse names)))
          ;; The film does not change the options of the session: the game
          ;; reads the copy of the demo, and Org logs the close in its buffer.
          (should-not org-agenda-files)
          (should (eq log-done org-log-done))
          (should (equal (list tadidy-showcase--file)
                         (buffer-local-value 'tadidy--local-files (get-buffer tadidy--buffer))))
          (should (eq 'time (buffer-local-value 'org-log-done (find-buffer-visiting tadidy-showcase--file))))
          (should-not (buffer-local-value 'tadidy--tour (get-buffer tadidy--buffer)))
          (should (string-match-p "^\\* DONE Lire la RFC 9110"
                                  (funcall read tadidy-showcase--file)))
          ;; The last entry of the day after tomorrow: an accomplished day.
          (should (string-match-p "^\\* DONE Préparer le sac"
                                  (funcall read tadidy-showcase--file)))
          (should (string-match-p "^\\* TODO Ranger le bureau\nSCHEDULED: <[-0-9]+ [^ >]+ 16:00>"
                                  (funcall read tadidy-showcase--file)))
          (should (string-match-p "^\\* TODO Appeler la mairie :appel:\nSCHEDULED: <[-0-9]+ [^ >]+ [0-9:]+>"
                                  (funcall read tadidy-showcase--file)))
          ;; Two marks, a size by the handle and a deletion.
          (let ((text (funcall read tadidy-showcase--file)))
            (should (string-match-p "^\\* TODO Appeler Rado\n\\(?:.*\n\\)*?:TADIDY_MARK: fire" text))
            (should (string-match-p "^\\* Réunion avec Zoé.*\n\\(?:.*\n\\)*?:TADIDY_MARK: star" text))
            (should (string-match-p "^\\* Déjeuner\n:PROPERTIES:\n\\(?:.*\n\\)*?:TADIDY_SCALE: 1.6" text))
            (should-not (string-search "* Dentiste" text)))
          (should (equal demo (funcall read tadidy--demo))))
      (tadidy-showcase-stop)
      (when (get-buffer tadidy--buffer)
        (kill-buffer tadidy--buffer))
      (when-let* ((buf (find-buffer-visiting tadidy-showcase--file)))
        (kill-buffer buf))
      (delete-directory (file-name-directory tadidy-showcase--file) t))))

(provide 'tadidy-test)
;;; tadidy-test.el ends here
