;;; tadidy-glance-test.el --- Tests of the bands, the conflicts, the search, the names and the moves  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the duration bands and their drag, of the conflicts,
;; of the search panel, of the names, and of the drag of an entry in
;; the week and the month views.  Run with "make test", after
;; test/tadidy-test.el: the tests use its macros on the fixture.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)
(require 'tadidy-month)
(require 'tadidy-showcase)

(defun tadidy-glance-test--pixel (x y)
  "Return the canvas pixel (PX . PY) of the world point X, Y."
  (pcase-let* ((`(,vx ,vy ,zoom) (rary-view))
               (s (* zoom rary--scale)))
    (cons (round (* (- x vx) s)) (round (* (- y vy) s)))))

(defun tadidy-glance-test--press (from to hit &optional last)
  "Press at the world point FROM, move to the world point TO and release.
The press goes through the command of \=`<down-mouse-1>' of the current
buffer.  `rary-hit' gives HIT.  `read-event' gives 3 moves, then LAST
\(default the release at TO).  LAST can be a function: it gets the
moves and returns the last event."
  (let* ((posn (lambda (p) (let ((px (tadidy-glance-test--pixel (car p) (cdr p))))
                             (list (selected-window) nil (cons (/ (car px) rary--scale) (/ (cdr px) rary--scale)) 0))))
         (at (lambda (k) (funcall posn (cons (+ (car from) (* k (- (car to) (car from))))
                                             (+ (cdr from) (* k (- (cdr to) (cdr from))))))))
         (events (append (mapcar (lambda (k) (list 'mouse-movement (funcall at k))) '(0.3 0.7 1.0))
                         (list (cond ((functionp last) last)
                                     (last last)
                                     (t (list 'drag-mouse-1 (funcall posn from) (funcall posn to)))))))
         (last-input-event nil))
    (cl-letf (((symbol-function 'rary-hit) (lambda (&rest _) hit))
              ((symbol-function 'read-event)
               (lambda (&rest _)
                 (let ((ev (pop events)))
                   (setq last-input-event (if (functionp ev) (funcall ev) ev))))))
      (funcall (key-binding [down-mouse-1]) (list 'down-mouse-1 (funcall posn from))))))

(defun tadidy-glance-test--band (title)
  "Return the band of the item with TITLE on day 0."
  (seq-find (lambda (b) (equal title (plist-get (plist-get b :item) :title)))
            (plist-get (gethash 0 tadidy--days) :bands)))

;;;; Bands and conflicts

(ert-deftest tadidy-glance-test-bands ()
  (let* ((layout (tadidy-layout (tadidy-test--entries)))
         (bands (plist-get layout :bands))
         (band (lambda (title) (seq-find (lambda (b) (equal title (plist-get (plist-get b :item) :title)))
                                         bands))))
    ;; An end gives the band; an entry with only a start has none.
    (should (equal '(600 720) (list (plist-get (funcall band "Migration DB") :start)
                                    (plist-get (funcall band "Migration DB") :end))))
    (should (= (tadidy-time-x 600) (plist-get (funcall band "Migration DB") :x0)))
    (should (= (tadidy-time-x 720) (plist-get (funcall band "Migration DB") :x1)))
    (should-not (funcall band "Appeler Rado"))
    ;; A habit in the pen has no band.
    (should-not (funcall band "Sport"))
    ;; The two open entries meet from 10:30 to 11:30.
    (should (equal '("MEETING with Zoé" 630 690) (plist-get (funcall band "Migration DB") :conflict)))
    (should (equal '("Migration DB" 630 690) (plist-get (funcall band "MEETING with Zoé") :conflict))))
  ;; An effort without an end gives the band.  A done entry is never in conflict.
  (let ((bands (tadidy--bands (list (list :title "a" :start 600 :effort 45)
                                    (list :title "b" :start 620 :end 700 :done t)
                                    (list :title "c" :start 900 :end 960))
                              0)))
    (should (equal '(600 645) (list (plist-get (car bands) :start) (plist-get (car bands) :end))))
    (should-not (seq-some (lambda (b) (plist-get b :conflict)) bands)))
  ;; The decor: red for a conflict, pale for a done entry, in the two themes.
  (dolist (dark '(nil t))
    (let ((decor (tadidy--band-decor (list (list :item '(:title "a") :x0 0 :x1 100 :conflict '("b" 1 2))
                                           (list :item '(:title "b" :done t) :x0 200 :x1 300))
                                     dark)))
      (should (= 4 (length decor)))
      (should (equal (list (if dark (cdr tadidy--conflict-colors) (car tadidy--conflict-colors)) 1.0)
                     (nth 3 (nth 1 decor))))
      (should (= 0.4 (cadr (nth 3 (nth 3 decor)))))))
  (should (equal '("45 min" "2 h" "1 h 30" "1 h 05")
                 (mapcar #'tadidy--duration-text '(45 120 90 65)))))

(ert-deftest tadidy-glance-test-band-in-scene ()
  (tadidy-test--with-game
    (let ((decor (tadidy--window-decor))
          (band (tadidy-glance-test--band "Migration DB")))
      (should band)
      ;; The band is in the decor of the day, below the ground.
      (dolist (d (tadidy--band-decor (list band) (tadidy--dark-p)))
        (should (member d decor)))
      ;; The hover of a band in conflict tells the two titles and the common time.
      (let ((inhibit-message t))
        (cl-letf (((symbol-function 'rary-pixel-to-world)
                   (lambda (px py) (cons px py))))
          (tadidy--band-hover (+ (plist-get band :x0) 10) 20)
          (should (string-search "Conflit : Migration DB et MEETING with Zoé, de 10:30 à 11:30"
                                 (with-current-buffer (messages-buffer) (buffer-string))))
          ;; Out of a band: nothing.
          (tadidy--band-hover (+ (plist-get band :x0) 10) -200)
          (should-not tadidy--band-shown))))))

(ert-deftest tadidy-glance-test-set-end ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (read (lambda () (tadidy-test--read file)))
          (messages (lambda () (with-current-buffer (messages-buffer) (buffer-string)))))
      ;; SCHEDULED with a range: org-schedule, the start and the date stay.
      (tadidy--set-end (tadidy-test--node-of "Migration DB") 810)
      (should (string-match-p "^\\* TODO Migration DB\nSCHEDULED: <2026-10-08 [^ >]+ 10:00-13:30>"
                              (funcall read)))
      (should (string-search "Fin à 13:30 (3 h 30). Dans Org : C-c C-s" (funcall messages)))
      ;; An active timestamp: the range of the stamp.
      (tadidy--set-end (tadidy-test--node-of "MEETING with Zoé") 720)
      (should (string-match-p "with Zoé +:MEETING:\n<2026-10-08 Thu 10:30-12:00>" (funcall read)))
      (let ((band (tadidy-glance-test--band "MEETING with Zoé")))
        (should (= 720 (plist-get band :end)))))))

(ert-deftest tadidy-glance-test-band-drag ()
  (tadidy-test--with-game
    (let* ((inhibit-message t)
           (read (lambda () (tadidy-test--read file)))
           (band (tadidy-glance-test--band "Migration DB"))
           (edge (cons (plist-get band :x1) 20))
           (label nil))
      ;; Zoom 1: a pixel is a world unit.
      (tadidy--set-view (tadidy-time-x 500) -400 1.0)
      ;; The drag shows the end and the duration; Escape changes nothing.
      (tadidy-glance-test--press edge (cons (tadidy-time-x 780) 20) nil
                                 (lambda ()
                                   (setq label (rary-node-text (rary-node "drag")))
                                   'escape))
      (should (string-search "fin 13:00 · 3 h" label))
      (should (string-match-p "SCHEDULED: <2026-10-08 [^ >]+ 10:00-12:00>" (funcall read)))
      (should-not (rary-node "drag"))
      ;; The release writes the end, rounded to 5 minutes.
      (tadidy-glance-test--press edge (cons (+ (tadidy-time-x 750) 3) 20) nil)
      (should (string-match-p "SCHEDULED: <2026-10-08 [^ >]+ 10:00-12:30>" (funcall read)))
      ;; The end stays 5 minutes after the start at least.
      (setq band (tadidy-glance-test--band "Migration DB"))
      (tadidy-glance-test--press (cons (plist-get band :x1) 20) (cons (tadidy-time-x 300) 20) nil)
      (should (string-match-p "SCHEDULED: <2026-10-08 [^ >]+ 10:00-10:05>" (funcall read)))
      ;; A press out of a band end pans the view: no change.
      (let ((before (funcall read)))
        (tadidy-glance-test--press (cons (tadidy-time-x 900) 20) (cons (tadidy-time-x 960) 20) nil)
        (should (equal before (funcall read)))))))

;;;; Search

(ert-deftest tadidy-glance-test-search ()
  (tadidy-test--with-game
    (let ((inhibit-message t))
      (should (eq 'tadidy-search (lookup-key tadidy-mode-map "/")))
      (should (eq 'tadidy-names (lookup-key tadidy-mode-map "v")))
      ;; All the dated headings of the files, also the days not loaded.
      (let ((all (tadidy--search-entries)))
        (should (member "Autre jour" (mapcar (lambda (e) (plist-get e :title)) all)))
        (should (equal '("MEETING with Zoé")
                       (mapcar (lambda (e) (plist-get e :title))
                               (seq-filter (lambda (e) (tadidy--search-match-p
                                                        "meeting" (plist-get e :title) (plist-get e :tags)))
                                           all)))))
      (cl-letf (((symbol-function 'rary-panel-edit) #'ignore))
        (tadidy-search))
      (should (rary-panel))
      ;; A panel stops the player: the keys go to the panel.
      (let ((tadidy--intent-function (lambda () '(right))))
        (should (eq 'none (tadidy--intent))))
      ;; Without case, on the title and the tags.
      (tadidy--search-update "MIGR")
      (let* ((items (plist-get (car (plist-get (rary-panel) :sections)) :items))
             (rows (plist-get (nth 1 items) :rows))
             (id (tadidy-test--node-of "Migration DB"))
             (other (tadidy-test--node-of "Déjeuner")))
        (should (equal '("Migration DB") (mapcar (lambda (r) (plist-get r :title)) rows)))
        (should (equal "jeu. 8 octobre · 10:00" (plist-get (car rows) :detail)))
        ;; The item found is selected, the others fade.
        (should (equal (list id) (rary-selected-nodes)))
        (should (= 0.25 (gethash other tadidy--search-alpha)))
        (should-not (gethash id tadidy--search-alpha))
        ;; No entry: one disabled row.
        (tadidy--search-update "zzz")
        (should (plist-get (car (plist-get (nth 1 (plist-get (car (plist-get (rary-panel) :sections)) :items))
                                           :rows))
                           :disabled))
        ;; Escape: the opacity comes back.
        (tadidy--search-update "migr")
        (rary-hide-panel)
        (tadidy--search-action 'cancel nil)
        (should (= 1.0 (gethash other tadidy--search-alpha)))
        (should-not (rary-selected-nodes))
        ;; RET: the day, the item selected, its popover.
        (tadidy--search-action 'go '((hit . 0)))
        (setq id (tadidy-test--node-of "Migration DB"))
        (should (equal (list id) (rary-selected-nodes)))
        (should (equal id (rary-popover)))
        )
      ;; An entry of another day: the road goes to its day.
      (tadidy--search-rows "autre")
      (tadidy--search-action 'go '((hit . 0)))
      (should (equal '(10 9 2026) (tadidy--k-date (tadidy--id-day (rary-popover)))))
      (should (equal "Autre jour" (plist-get (tadidy--item (rary-popover)) :title))))))

;;;; Names

;; ponytail: the zoom of a window of 1600 pixels, as in the game.
(defun tadidy-glance-test--game-zoom ()
  "Set the view of day 0 at the zoom of the game in a window of 1600 pixels."
  (tadidy--set-view -60 -700 (/ 1600.0 (+ 60 (tadidy-time-x (+ (* 60 tadidy-view-end) 30))))))

(defun tadidy-glance-test--name (title)
  "Return the text of the caption of the revealed title of the item TITLE, or nil."
  (when-let* ((node (rary-node (concat (tadidy-test--node-of title) "-name"))))
    (rary-node-text node)))

(ert-deftest tadidy-glance-test-names ()
  (tadidy-test--with-game
    (let* ((inhibit-message t)
           (id (tadidy-test--node-of "Migration DB"))
           (zoe (tadidy-test--node-of "MEETING with Zoé"))
           (label (rary-node-title (rary-node zoe))))
      (tadidy-glance-test--game-zoom)
      (should (equal "" (rary-node-title (rary-node id))))
      (should-not (tadidy-glance-test--name "Migration DB"))
      ;; The key shows and hides the titles, in captions: the image labels hide.
      (tadidy-names)
      (should (string-search "> Migration DB <" (tadidy-glance-test--name "Migration DB")))
      (should (string-search "MEETING" (tadidy-glance-test--name "MEETING with Zoé")))
      (should (equal "" (rary-node-title (rary-node zoe))))
      ;; A day drawn again keeps the titles.
      (tadidy-refresh)
      (should (tadidy-glance-test--name "Migration DB"))
      (tadidy-names)
      (should-not (tadidy-glance-test--name "Migration DB"))
      (should-not tadidy--names-ids)
      (should (equal label (rary-node-title (rary-node (tadidy-test--node-of "MEETING with Zoé")))))
      ;; Alt held: the titles show, the release hides them.
      (cl-letf (((symbol-function 'rary-keys-down) (lambda () '("Alt_L"))))
        (tadidy--names-poll (current-buffer)))
      (should (tadidy-glance-test--name "Migration DB"))
      (cl-letf (((symbol-function 'rary-keys-down) (lambda () '("Right"))))
        (tadidy--names-poll (current-buffer)))
      (should-not (tadidy-glance-test--name "Migration DB"))
      ;; The label caption of a mark gives its place to the title.
      (tadidy--set-mark (tadidy-test--node-of "MEETING with Zoé") 'star)
      (let* ((caption (concat (tadidy-test--node-of "MEETING with Zoé") "-mark-label"))
             (text (rary-node-text (rary-node caption))))
        (should (string-search "Zoé" text))
        (tadidy-names)
        (should (equal "" (rary-node-text (rary-node caption))))
        (should (tadidy-glance-test--name "MEETING with Zoé"))
        (tadidy-names)
        (should (equal text (rary-node-text (rary-node caption))))))))

(ert-deftest tadidy-glance-test-names-layout ()
  ;; Two names on one line never meet: rule of 2 lines, then a cut.
  ;; A character is 9 units at zoom 1 without the text of a fixed size.
  (progn
    (let ((tadidy--screen-text nil)
          (tadidy--nodes (make-hash-table :test #'equal)))
      (pcase-dolist (`(,id ,x ,title) '(("a" 0 "aaaaaaaaaa") ("b" 50 "bbbbbbbbbb") ("c" 100 "cccccccccc")
                                        ("d" 300 "dddd")))
        (puthash id (list :x x :y -40 :w 20 :h 40 :data (list :entry (list :title title))) tadidy--nodes))
      (let ((places (sort (tadidy--names-layout 1.0) :key #'car)))
        (should (equal '(("a" "aaaaaaaaaa" 0) ("b" "bbbbbbbbbb" 1) ("c" "ccccc…" 0) ("d" "dddd" 0))
                       (mapcar (lambda (p) (take 3 p)) places))))))
  ;; The demo day at the zoom of the game: no two boxes meet.
  (let* ((dir (make-temp-file "tadidy-demo-" t))
         (org-agenda-files (list (let ((default-directory dir)) (tadidy-showcase--copy))))
         (rary-animate nil)
         (tadidy--need-graphic nil))
    (unwind-protect
        (with-current-buffer (tadidy)
          (tadidy-glance-test--game-zoom)
          (let ((inhibit-message t))
            (tadidy-names))
          (let* ((zoom (nth 2 (rary-view)))
                 (places (tadidy--names-layout zoom))
                 (gap (/ tadidy--name-gap zoom)))
            (should (> (length places) 10))
            ;; The names of the pen are on two lines.
            (should (seq-some (lambda (p) (= 1 (nth 2 p))) places))
            (dolist (p places)
              ;; The box of each place is the estimated width of its text.
              (should (< (abs (- (- (nth 4 p) (nth 3 p)) (/ (tadidy--name-width (nth 1 p)) zoom))) 1e-6))
              (should (rary-node (concat (car p) "-name")))
              (dolist (q places)
                (unless (eq p q)
                  (when (and (equal (nth 5 p) (nth 5 q)) (= (nth 2 p) (nth 2 q)))
                    (should (or (<= (+ (nth 4 p) gap -1e-6) (nth 3 q))
                                (<= (+ (nth 4 q) gap -1e-6) (nth 3 p))))))))))
      (when (get-buffer tadidy--buffer)
        (kill-buffer tadidy--buffer))
      (dolist (f org-agenda-files)
        (when-let* ((buf (find-buffer-visiting f)))
          (with-current-buffer buf (set-buffer-modified-p nil))
          (kill-buffer buf)))
      (delete-directory dir t))))

;;;; Moves in the week and the month views

(ert-deftest tadidy-glance-test-week-drag ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (read (lambda () (tadidy-test--read file))))
      (tadidy-week)
      (should (eq 'open tadidy--week))
      (cl-flet ((image (title)
                  (seq-find (lambda (id) (equal title (plist-get (plist-get (plist-get (gethash id tadidy--nodes) :data)
                                                                            :source)
                                                                 :title)))
                            (hash-table-keys tadidy--nodes)))
                (center (id k)
                  (let ((n (gethash id tadidy--nodes)))
                    (cons (+ (* k (tadidy--day-width)) (/ (tadidy--day-width) 2.0))
                          (+ (plist-get n :y) (/ (plist-get n :h) 2.0))))))
        ;; A timestamp: the new date, the same time.
        (let ((id (image "MEETING with Zoé")))
          (should id)
          (tadidy-glance-test--press (center id 0) (center id 1) (list 'node id 'body)))
        (should (string-match-p "with Zoé +:MEETING:\n<2026-10-09 [^ >]+ 10:30-11:30>" (funcall read)))
        (should (eq 'open tadidy--week))
        ;; SCHEDULED: org-schedule, the same time.
        (let ((id (image "Migration DB")))
          (tadidy-glance-test--press (center id 0) (center id 2) (list 'node id 'body)))
        (should (string-match-p "^\\* TODO Migration DB\nSCHEDULED: <2026-10-10 [^ >]+ 10:00-12:00>"
                                (funcall read)))
        ;; Escape, and a drop on the same day, change nothing.
        (let ((before (funcall read))
              (id (image "Déjeuner")))
          (tadidy-glance-test--press (center id 0) (center id 1) (list 'node id 'body) 'escape)
          (should (= (plist-get (gethash id tadidy--nodes) :x) (rary-node-x (rary-node id))))
          (tadidy-glance-test--press (center id 0) (cons (+ (car (center id 0)) 300) 0) (list 'node id 'body))
          (should (equal before (funcall read))))
        ;; A click selects the day.
        (let ((id (image "MEETING with Zoé")))
          (tadidy-glance-test--press (center id 1) (center id 1) (list 'node id 'body)
                                     (list 'mouse-1 (list (selected-window) nil '(0 . 0) 0)))
          (should (= 1 tadidy--week-day)))))))

(ert-deftest tadidy-glance-test-month-drag ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (tadidy-month--budget 100)
          (read (lambda () (tadidy-test--read file))))
      (unwind-protect
          (with-current-buffer (tadidy-month tadidy-test--date)
            (let* ((abs (calendar-absolute-from-gregorian tadidy-test--date))
                   (tile (lambda (abs) (let ((xy (tadidy-month--xy abs)))
                                         (cons (+ (car xy) 100) (+ (cdr xy) 75)))))
                   (image (lambda (title)
                            (seq-find (lambda (id)
                                        (equal title (plist-get (plist-get (rary-node-data (rary-node id)) :source)
                                                                :title)))
                                      (mapcar #'rary-node-id (rary-nodes))))))
              ;; An image of an entry has its entry: drag it to the next day.
              (let ((id (funcall image "MEETING with Zoé")))
                (should id)
                (tadidy-glance-test--press (funcall tile abs) (funcall tile (1+ abs)) (list 'node id 'body)))
              (should (string-match-p "with Zoé +:MEETING:\n<2026-10-09 [^ >]+ 10:30-11:30>" (funcall read)))
              (should (= 1 (plist-get (gethash (1+ abs) tadidy-month--days) :meetings)))
              ;; Out of the grid: nothing changes.
              (let ((before (funcall read))
                    (id (funcall image "Rapport")))
                (tadidy-glance-test--press (funcall tile abs) '(-5000 . -5000) (list 'node id 'body))
                (should (equal before (funcall read))))
              ;; The month follows a change of Org.
              (with-current-buffer (find-buffer-visiting file)
                (goto-char (point-max))
                (insert "* TODO Nouvelle\nSCHEDULED: <2026-10-12 Mon>\n"))
              (should (get-buffer-window (current-buffer) t))
              (tadidy--live-update)
              (should (= 1 (plist-get (gethash (+ abs 4) tadidy-month--days) :total)))))
        (when (get-buffer tadidy-month--buffer)
          (kill-buffer tadidy-month--buffer))))))

(provide 'tadidy-glance-test)
;;; tadidy-glance-test.el ends here
