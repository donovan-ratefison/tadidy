;;; tadidy-month.el --- Month map of Tadidy  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Donovan

;; Author: Donovan
;; SPDX-License-Identifier: GPL-3.0-or-later

;; This file is not part of GNU Emacs.

;;; Commentary:

;; The month view of Tadidy: a map of the month with one tile for each
;; day.  A tile shows the day number, up to three images of the day,
;; a gauge of the done entries and the weather of the load.  A click,
;; RET or a double click opens the day in the game of `tadidy', and w
;; opens its week in the week view of the game.
;; Entry points: `tadidy-month' and `tadidy-month-open-from-road'.

;;; Code:

(require 'tadidy)

(defcustom tadidy-month-free-hours 8
  "Hours of work in one day, for the weather of the load.
The load of a day is the sum of the minutes of its entries: the
effort, else the duration, else `tadidy-default-duration'.  A load
under half of these hours is light (sun), a load under these hours is
medium (cloud), a larger load is heavy (storm)."
  :type 'number
  :group 'tadidy)

(defconst tadidy-month--buffer "*tadidy mois*" "Name of the month buffer.")

(defconst tadidy-month--tile '(200 . 150) "Size (W . H) of a tile in world units.")

(defconst tadidy-month--gap 14 "Space between two tiles in world units.")

(defconst tadidy-month--halo 10
  "Margin of the selection halo around a tile, in world units.
The halo is a ring of 4 units at the outside of this margin.  The ring
of today is in the margin, on the tile.")

(defvar tadidy-month--budget 0.15
  "Seconds of reading before the month shows.
When the reading takes more time, the month shows its empty tiles
and a timer fills them by batches.")

(defconst tadidy-month--batch 0.05 "Seconds of reading in each batch of the timer.")

(defvar tadidy-month--cache (make-hash-table :test #'equal)
  "Entries of one agenda file on one day.
The key is (FILE . ABS), ABS an absolute day.  The value is (STAMP
. ENTRIES).  STAMP is (BUFFER TICK TODAY): the buffer of FILE, its
`buffer-chars-modified-tick' and `org-today' at the read.  An entry
is valid while its STAMP does not change.")

(defvar-local tadidy-month--date nil
  "The selected date (MONTH DAY YEAR).  Its month is the month of the buffer.")
(defvar-local tadidy-month--first nil
  "Absolute day of the first tile: the Monday on or before the 1st.")
(defvar-local tadidy-month--rows 5 "Number of rows of the grid.")
(defvar-local tadidy-month--days nil
  "Hash table of absolute day to the summary of the day.
See `tadidy-month-summary'.
A day of the month that is not read yet has no key.")
(defvar-local tadidy-month--timer nil "Timer that fills the tiles, or nil.")
(defvar-local tadidy-month--open-timer nil "Timer of a click that opens a day, or nil.")

;;;; Read

(defun tadidy-month--read-file (file abs)
  "Return the entries of FILE on the absolute day ABS, without markers.
Call it after `org-agenda-prepare-buffers'.  Each heading gives one
entry, as in `tadidy-day-entries'."
  (let (entries)
    (dolist (item (org-agenda-get-day-entries
                   file (calendar-gregorian-from-absolute abs)
                   :deadline :scheduled :timestamp :sexp))
      (when-let* ((new (tadidy--entry item abs)))
        (let ((old (seq-find (lambda (e) (equal (plist-get e :marker) (plist-get new :marker)))
                             entries)))
          (cond ((not old) (push new entries))
                ((and (plist-get new :start) (not (plist-get old :start)))
                 (setq entries (cons new (delq old entries))))))))
    ;; The month keeps no marker: a marker slows each edit of the buffer.
    (dolist (e entries)
      (set-marker (plist-get e :marker) nil)
      (plist-put e :marker nil))
    entries))

(defun tadidy-month--file-entries (file abs)
  "Return the entries of FILE on the absolute day ABS, from the cache if valid."
  (let* ((buf (org-get-agenda-file-buffer file))
         (stamp (list buf (buffer-chars-modified-tick buf) (org-today)))
         (key (cons file abs))
         (hit (gethash key tadidy-month--cache)))
    (if (equal (car hit) stamp)
        (cdr hit)
      (let ((entries (tadidy-month--read-file file abs)))
        (puthash key (cons stamp entries) tadidy-month--cache)
        entries))))

(defun tadidy-month-entries (days &optional files deadline)
  "Return the agenda entries of DAYS as an alist (ABS . ENTRIES).
DAYS is a list of absolute days.  FILES is a list of Org files, the
default is the value of the function `org-agenda-files'.  The files
are prepared one time for all DAYS.  The entries of a day sort as in
`tadidy-day-entries', and have no :marker.  DEADLINE is a time from
`float-time', or nil: after it, the reading stops at the end of a day.
The value has at least the first day."
  ;; ponytail: Org scans all the SCHEDULED lines of a file for each
  ;; day (about 30 ms a day for 400 headings), so a read of all the
  ;; days at one time is not faster.  The cache and the timer of
  ;; `tadidy-month--build' hide this cost.  Upgrade path: skip the days
  ;; that no active timestamp of the file names, when the file has no
  ;; repeater and no sexp.
  (let ((files (or files (org-agenda-files)))
        (org-habit-show-all-today t)
        (org-agenda-buffer nil)
        (org-agenda-markers nil)
        result)
    (org-compile-prefix-format 'agenda)
    (org-agenda-prepare-buffers files)
    (unwind-protect
        (while (and days (or (not result) (not deadline) (< (float-time) deadline)))
          (let ((abs (pop days)))
            (push (cons abs (sort (mapcan (lambda (file)
                                            (copy-sequence (tadidy-month--file-entries file abs)))
                                          files)
                                  :key (lambda (e) (list (or (plist-get e :start) most-positive-fixnum)
                                                         (plist-get e :title)))))
                  result)))
      (org-agenda-reset-markers))
    (nreverse result)))

;;;; Summary of a day

(defun tadidy-month--minutes (entry)
  "Return the load of ENTRY in minutes: its effort, its duration or a default."
  (or (plist-get entry :effort)
      (and (plist-get entry :end) (- (plist-get entry :end) (plist-get entry :start)))
      tadidy-default-duration))

(defun tadidy-month-summary (entries)
  "Return the summary of the ENTRIES of one day as a plist.
Keys:
- :total and :done, the number of entries and of done entries.
- :meetings, the number of appointments (entries of kind timestamp).
- :load, the sum of `tadidy-month--minutes'.
- :weather, `sun', `cloud' or `storm', see `tadidy-month-free-hours'.
  Nil without entries.
- :images, up to 3 asset symbols: the entries with a mark first,
  then the done entries (their victory asset, see `tadidy-asset-for'),
  then the monsters, then the open appointments.
- :shown, the entries of these images, in the same order.
- :mark, the mark of the day: the first of fire, important, star and
  heart that an entry has (see `tadidy--marks'), else nil.
- :accomplished, non-nil when the day is accomplished, see
  `tadidy--accomplished-p'."
  (let* ((open (seq-remove (lambda (e) (plist-get e :done)) entries))
         (marked (seq-filter (lambda (e) (plist-get e :mark)) entries))
         (rest (seq-remove (lambda (e) (plist-get e :mark)) entries))
         (load (apply #'+ (mapcar #'tadidy-month--minutes entries)))
         (ratio (/ load (* 60.0 tadidy-month-free-hours)))
         (shown (take 3 (append
                         marked
                         (seq-filter (lambda (e) (plist-get e :done)) rest)
                         (seq-filter (lambda (e) (and (not (plist-get e :done))
                                                      (eq (tadidy-asset-for e) 'monster)))
                                     rest)
                         (seq-filter (lambda (e) (and (not (plist-get e :done))
                                                      (eq (plist-get e :kind) 'timestamp)))
                                     rest)))))
    (list :total (length entries)
          :done (- (length entries) (length open))
          :accomplished (tadidy--accomplished-p entries)
          :meetings (seq-count (lambda (e) (eq (plist-get e :kind) 'timestamp)) entries)
          :load load
          :weather (and entries (cond ((< ratio 0.5) 'sun) ((< ratio 1.0) 'cloud) (t 'storm)))
          :mark (seq-find (lambda (mark) (seq-some (lambda (e) (eq (plist-get e :mark) mark)) marked))
                          '(fire important star heart))
          :images (mapcar #'tadidy-asset-for shown)
          :shown shown)))

;;;; Grid

(defun tadidy-month-grid (date)
  "Return (FIRST . ROWS) for the month of DATE (MONTH DAY YEAR).
FIRST is the absolute day of the first tile: the Monday on or before
the 1st of the month.  ROWS is 4, 5 or 6: the weeks of the month."
  (pcase-let* ((`(,month ,_ ,year) date)
               (one (calendar-absolute-from-gregorian (list month 1 year)))
               (offset (mod (+ (calendar-day-of-week (list month 1 year)) 6) 7)))
    (cons (- one offset)
          (ceiling (+ offset (calendar-last-day-of-month month year)) 7.0))))

(defun tadidy-month--xy (abs)
  "Return the world point (X . Y) of the top left of the tile of day ABS."
  (let ((i (- abs tadidy-month--first)))
    (cons (* (% i 7) (+ (car tadidy-month--tile) tadidy-month--gap))
          (* (/ i 7) (+ (cdr tadidy-month--tile) tadidy-month--gap)))))

(defun tadidy-month--in-month-p (abs)
  "Return non-nil when the day ABS is in the month of the buffer."
  (= (car (calendar-gregorian-from-absolute abs)) (car tadidy-month--date)))

(defun tadidy-month--abs ()
  "Return the absolute day of the selected date."
  (calendar-absolute-from-gregorian tadidy-month--date))

(defun tadidy-month--title (date)
  "Return the title of the month of DATE, for example \"Novembre 2026\"."
  (format "%s %d" (capitalize (aref tadidy--month-names (1- (car date)))) (nth 2 date)))

;;;; Look

(defun tadidy-month--mix (a b k)
  "Return the color A, an integer #xRRGGBB, mixed with the color B by K.
K 0 gives A, K 1 gives B."
  (apply #'logior (mapcar (lambda (shift)
                            (ash (round (+ (* (- 1 k) (logand (ash a (- shift)) 255))
                                           (* k (logand (ash b (- shift)) 255))))
                                 shift))
                          '(16 8 0))))

(defun tadidy-month--colors (dark)
  "Return the colors of the month for the theme DARK as a plist.
Keys: :top and :bottom (the backdrop), :base (the tiles), :text."
  (let ((c (lambda (key) (tadidy--color key dark))))
    (if dark
        (list :top (funcall c :sky) :bottom (tadidy-month--mix (funcall c :sky) (funcall c :dusk) 0.6)
              :base (funcall c :float) :text (funcall c :hud))
      (list :top (tadidy-month--mix (funcall c :sky) (funcall c :cream) 0.3)
            :bottom (tadidy-month--mix (funcall c :cream) (funcall c :dawn) 0.6)
            :base (tadidy-month--mix (funcall c :cream) #xffffff 0.6) :text (funcall c :ink)))))

(defun tadidy-month--tile-color (abs dark)
  "Return the color of the tile of day ABS for the theme DARK.
Each day of the week turns the hue a little, as on the road.  The
week-end takes the color of the dawn (dusk in the dark theme)."
  (let* ((dow (calendar-day-of-week (calendar-gregorian-from-absolute abs)))
         (weekend (memq dow '(0 6))))
    (tadidy-month--mix (plist-get (tadidy-month--colors dark) :base)
                       (if weekend
                           (tadidy--color (if dark :dusk :dawn) dark)
                         (tadidy--hue (tadidy--color :sky dark) (* 9 (- dow 3))))
                       (if weekend 0.3 0.18))))

(defun tadidy-month--accent (weather dark)
  "Return the accent color of WEATHER for the theme DARK."
  (tadidy--color (pcase weather ('sun :gold) ('storm :coral) (_ :slate)) dark))

;;;; Scene

(defun tadidy-month--grid-nodes (dark)
  "Return the node plists of the grid: halo, tiles, numbers and day names.
Only the days of the month have a tile node.  The other days are decor."
  (let* ((text (plist-get (tadidy-month--colors dark) :text))
         (w (car tadidy-month--tile))
         (h (cdr tadidy-month--tile))
         (m tadidy-month--halo)
         (nodes (list (list :id "halo" :kind 'image :x 0 :y 0 :w (+ w m m) :h (+ h m m)
                            :title "" :image (tadidy-asset-file 'month-halo)
                            :tint (if dark (tadidy--color :cream dark) (tadidy--color :slate))))))
    (dotimes (i (* 7 tadidy-month--rows))
      (let* ((abs (+ tadidy-month--first i))
             (xy (tadidy-month--xy abs))
             (in (tadidy-month--in-month-p abs)))
        (when in
          (push (list :id (format "d%d" abs) :kind 'image :x (car xy) :y (cdr xy) :w w :h h
                      :title "" :image (tadidy-asset-file 'month-tile)
                      :tint (tadidy-month--tile-color abs dark) :data (list :day abs))
                nodes))
        (push (tadidy--caption (format "n%d" abs) (+ (car xy) 26) (+ (cdr xy) 8) 22
                               (format "<span size=\"13pt\" weight=\"bold\" foreground=\"#%06x\"%s>%d</span>"
                                       text (if in "" " alpha=\"40%\"")
                                       (nth 1 (calendar-gregorian-from-absolute abs))))
              nodes)))
    (dotimes (col 7)
      (push (tadidy--caption (format "h%d" col) (+ (* col (+ w tadidy-month--gap)) (/ w 2)) -30 18
                             (format "<span size=\"10pt\" weight=\"bold\" foreground=\"#%06x\" alpha=\"60%%\">%s</span>"
                                     text (substring (aref tadidy--day-names (% (1+ col) 7)) 0 3)))
            nodes))
    (nreverse nodes)))

(defun tadidy-month--day-nodes (abs summary dark)
  "Return the node plists of the content of day ABS with SUMMARY, for DARK.
The content is the weather, up to 3 images, the icon of the mark of
the day beside its number and, for an accomplished day, a crown.  An
image has the entry that it shows in the key :source of its data."
  (let* ((xy (tadidy-month--xy abs))
         (x (car xy)) (y (cdr xy))
         (w (car tadidy-month--tile))
         (images (plist-get summary :images))
         (size 58)
         (step 62)
         (x0 (+ x (/ (- w (* step (1- (length images))) size) 2.0)))
         (k -1)
         nodes)
    (when-let* ((weather (plist-get summary :weather)))
      (push (list :id (format "d%d-w" abs) :kind 'image :x (+ x w -44) :y (+ y 7) :w 34 :h 34
                  :title "" :image (tadidy-asset-file (intern (format "weather-%s" weather)) dark)
                  :data (list :day abs))
            nodes))
    (when-let* ((mark (plist-get summary :mark))
                (file (tadidy-asset-file (intern (format "mark-%s" mark)) dark)))
      (push (list :id (format "d%d-mark" abs) :kind 'image :x (+ x 44) :y (+ y 7) :w 24 :h 24
                  :title "" :image file :data (list :day abs))
            nodes))
    (cl-loop for asset in images
             for entry in (plist-get summary :shown)
             do (push (list :id (format "d%d-i%d" abs (setq k (1+ k))) :kind 'image
                            :x (+ x0 (* k step)) :y (+ y 44) :w size :h size
                            :title "" :image (tadidy-asset-file asset dark)
                            :data (list :day abs :source entry))
                      nodes))
    ;; An accomplished day: a crown on the top edge of the tile.
    (when (plist-get summary :accomplished)
      (push (list :id (format "d%d-crown" abs) :kind 'image :x (+ x (/ w 2) -20) :y (- y 18)
                  :w 40 :h 30 :title "" :image (tadidy-asset-file 'crown dark) :data (list :day abs))
            nodes))
    (nreverse nodes)))

(defun tadidy-month--decor (dark)
  "Return the decor items of the month for the theme DARK.
Back layer: the shadows of the tiles, the tiles out of the month and
the ring of today.  Front layer: the gauges and the veil of the past
days with open entries."
  (let* ((colors (tadidy-month--colors dark))
         (veil (plist-get colors :bottom))
         (today (calendar-absolute-from-gregorian (calendar-current-date)))
         (w (car tadidy-month--tile))
         (h (cdr tadidy-month--tile))
         back front)
    (dotimes (i (* 7 tadidy-month--rows))
      (let* ((abs (+ tadidy-month--first i))
             (xy (tadidy-month--xy abs))
             (x (car xy)) (y (cdr xy))
             (s (gethash abs tadidy-month--days)))
        (if (not (tadidy-month--in-month-p abs))
            (push (list 'back 'rect (list x y (+ x w) (+ y h) 16)
                        (list (tadidy-month--tile-color abs dark) (if dark 0.35 0.45)) 1.0 'over)
                  back)
          (push (list 'back 'rect (list x (+ y 4) (+ x w) (+ y h 4) 16)
                      (list (tadidy--color :ink dark) (if dark 0.35 0.09)) 1.0 'over)
                back)
          (when (= abs today)
            (push (list 'back 'rect (list (- x 4) (- y 4) (+ x w 4) (+ y h 4) 20)
                        (list (tadidy--color :gold dark) 1.0) 1.0 'over)
                  back))
          (when (and s (> (plist-get s :total) 0))
            (let ((gx0 (+ x 16)) (gx1 (+ x w -16)) (gy (+ y h -20)))
              (push (list 'front 'rect (list gx0 gy gx1 (+ gy 8) 4)
                          (list (tadidy--color (if dark :cream :ink) dark) (if dark 0.18 0.12)) 1.0 'over)
                    front)
              (when (> (plist-get s :done) 0)
                (push (list 'front 'rect
                            (list gx0 gy (+ gx0 (* (- gx1 gx0) (/ (plist-get s :done)
                                                                  (float (plist-get s :total)))))
                                  (+ gy 8) 4)
                            (list (tadidy--color :done dark) 1.0) 1.0 'over)
                      front)))
            (when (and (< abs today) (< (plist-get s :done) (plist-get s :total)))
              (push (list 'front 'rect (list x y (+ x w) (+ y h) 16) (list veil 0.45) 1.0 'over)
                    front))))))
    (append (nreverse back) (nreverse front))))

(defun tadidy-month--place-halo ()
  "Put the halo around the tile of the selected date."
  (let ((xy (tadidy-month--xy (tadidy-month--abs))))
    (rary-move-node "halo" (- (car xy) tadidy-month--halo) (- (cdr xy) tadidy-month--halo))))

(defun tadidy-month--fit (&optional win)
  "Show all the grid in the window WIN, below the title and the toolbar.
WIN defaults to the window of the current buffer.  This is also in
`window-size-change-functions' of the month buffer."
  (when-let* ((win (or win (get-buffer-window nil t))))
    (with-current-buffer (window-buffer win)
     (let* ((pw (window-body-width win t))
           (ph (window-body-height win t))
           (top 64) (margin 24)
           (gw (- (* 7 (+ (car tadidy-month--tile) tadidy-month--gap)) tadidy-month--gap))
           (gy0 -40)
           (gh (- (* tadidy-month--rows (+ (cdr tadidy-month--tile) tadidy-month--gap))
                  tadidy-month--gap gy0))
           (zoom (max 0.1 (min (/ (- pw (* 2 margin)) (float gw))
                               (/ (- ph top margin) (float gh))))))
      (rary-set-view (- (/ gw 2.0) (/ pw 2.0 zoom)) (- gy0 (/ top zoom)) zoom)))))

;;;; Build and fill

(defun tadidy-month--stop ()
  "Cancel the timers of the buffer."
  (dolist (sym '(tadidy-month--timer tadidy-month--open-timer))
    (when (timerp (symbol-value sym))
      (cancel-timer (symbol-value sym))
      (set sym nil))))

(defun tadidy-month--read-some (days budget)
  "Read DAYS for BUDGET seconds at most, keep their summary, return the rest.
Return the read days as a list of absolute days in the car, the rest
in the cdr."
  (let ((read (tadidy-month-entries days nil (+ (float-time) budget))))
    (pcase-dolist (`(,abs . ,entries) read)
      (puthash abs (tadidy-month-summary entries) tadidy-month--days))
    (cons (mapcar #'car read) (nthcdr (length read) days))))

(defun tadidy-month--show-days (days dark)
  "Add the content nodes of DAYS and draw the decor again, for DARK."
  (let ((rary-inhibit-change-hooks t))
    (rary-add-nodes (mapcan (lambda (abs)
                              (tadidy-month--day-nodes abs (gethash abs tadidy-month--days) dark))
                            days)))
  (rary-set-decor (tadidy-month--decor dark)))

(defun tadidy-month--fill (buf days)
  "Read a batch of DAYS in the buffer BUF and show them.  Plan the rest."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      (setq tadidy-month--timer nil)
      (pcase-let ((`(,read . ,rest) (tadidy-month--read-some days tadidy-month--batch)))
        (tadidy-month--show-days read (tadidy--dark-p))
        (when rest
          (setq tadidy-month--timer (run-with-timer 0.01 nil #'tadidy-month--fill buf rest)))))))

(defun tadidy-month--build ()
  "Draw the month of the selected date.
Read the days for `tadidy-month--budget' seconds, then show the month.
A timer reads the other days by batches.  A change of an agenda buffer
draws the month again: see `tadidy--watch' and `tadidy--month-live'."
  (tadidy-month--stop)
  (pcase-let* ((dark (tadidy--dark-p))
               (colors (tadidy-month--colors dark))
               (`(,first . ,rows) (tadidy-month-grid tadidy-month--date))
               (days (seq-filter #'tadidy-month--in-month-p
                                 (number-sequence first (+ first (* 7 rows) -1)))))
    (setq tadidy-month--first first
          tadidy-month--rows rows
          tadidy-month--days (make-hash-table))
    (pcase-let ((`(,read . ,rest) (tadidy-month--read-some days tadidy-month--budget)))
      ;; After the read: the read visits the agenda files.
      (tadidy--watch)
      (rary-hide-popover)
      (let ((rary-inhibit-change-hooks t))
        (rary-clear)
        (rary-add-nodes (tadidy-month--grid-nodes dark)))
      ;; A gradient from the sky at the top of the grid to the dawn at
      ;; its bottom, plain out of the grid.
      (let ((top (plist-get colors :top))
            (bottom (plist-get colors :bottom))
            (y1 (* rows (+ (cdr tadidy-month--tile) tadidy-month--gap))))
        (rary-set-backdrop (list (list -1e5 -1e5 1e5 -60 top top)
                                 (list -1e5 -60 1e5 y1 top bottom)
                                 (list -1e5 y1 1e5 1e5 bottom bottom))))
      (rary-set-text-min-px 4)
      (rary-set-hud-style nil 0)
      (rary-set-hud (list (list (tadidy-month--title tadidy-month--date) 0.5 20 'center 15
                                (tadidy--color :hud dark))))
      (rary-set-toolbar
       'top-right
       (mapcar (pcase-lambda (`(,key ,icon ,tip))
                 (and key (list :key key :icon (tadidy-asset-file icon dark) :tip tip)))
               '((prev tb-prev "Mois précédent (p)") (next tb-next "Mois suivant (n)")
                 (today tb-today "Mois courant (.)") (goto tb-calendar "Aller à un mois (j)")
                 nil (week tb-week "Semaine du jour choisi (w)") nil
                 (help tb-help "Aide (?)"))))
      (tadidy-month--show-days read dark)
      (tadidy-month--place-halo)
      (tadidy-month--fit)
      (when rest
        (setq tadidy-month--timer
              (run-with-timer 0.01 nil #'tadidy-month--fill (current-buffer) rest))))))

;;;; Commands

(defun tadidy-month--describe (abs)
  "Return the text of day ABS: \"4/7 faits · 2 rendez-vous · charge lourde\"."
  (let ((s (gethash abs tadidy-month--days)))
    (cond ((not s) "lecture en cours")
          ((zerop (plist-get s :total)) "rien de prévu")
          (t (string-join
              (delq nil (list (format "%d/%d %s" (plist-get s :done) (plist-get s :total)
                                      (if (> (plist-get s :done) 1) "faits" "fait"))
                              (and (> (plist-get s :meetings) 0)
                                   (format "%d rendez-vous" (plist-get s :meetings)))
                              (pcase (plist-get s :weather)
                                ('sun "charge légère") ('cloud "charge moyenne")
                                ('storm "charge lourde"))))
              " · ")))))

(defun tadidy-month--select (abs)
  "Select the day ABS.  A day of another month shows that month."
  (let ((month (car tadidy-month--date)))
    (setq tadidy-month--date (calendar-gregorian-from-absolute abs))
    (if (= month (car tadidy-month--date))
        (tadidy-month--place-halo)
      (tadidy-month--build))
    (message "%s · %s" (tadidy--date-text tadidy-month--date) (tadidy-month--describe abs))))

(defun tadidy-month-right ()
  "Select the next day."
  (interactive)
  (tadidy-month--select (1+ (tadidy-month--abs))))

(defun tadidy-month-left ()
  "Select the previous day."
  (interactive)
  (tadidy-month--select (1- (tadidy-month--abs))))

(defun tadidy-month-down ()
  "Select the same day of the next week."
  (interactive)
  (tadidy-month--select (+ 7 (tadidy-month--abs))))

(defun tadidy-month-up ()
  "Select the same day of the previous week."
  (interactive)
  (tadidy-month--select (- (tadidy-month--abs) 7)))

(defun tadidy-month--busy-day (dir)
  "Select the next day of the month with entries in the direction DIR, 1 or -1."
  (let ((abs (+ dir (tadidy-month--abs))))
    (while (and (tadidy-month--in-month-p abs)
                (not (> (or (plist-get (gethash abs tadidy-month--days) :total) 0) 0)))
      (setq abs (+ dir abs)))
    (if (tadidy-month--in-month-p abs)
        (tadidy-month--select abs)
      (message "Pas d'autre jour avec des entrées ce mois-ci"))))

(defun tadidy-month-next ()
  "Select the next day of the month with entries."
  (interactive)
  (tadidy-month--busy-day 1))

(defun tadidy-month-previous ()
  "Select the previous day of the month with entries."
  (interactive)
  (tadidy-month--busy-day -1))

(defun tadidy-month--goto (date)
  "Show the month of DATE (MONTH DAY YEAR) and select DATE."
  (setq tadidy-month--date date)
  (tadidy-month--build))

(defun tadidy-month--shift (n)
  "Show the month N months after the month of the buffer.
Keep the day number when the new month has it, else take its last day."
  (pcase-let* ((`(,month ,day ,year) tadidy-month--date)
               (i (+ (* 12 year) (1- month) n))
               (month (1+ (mod i 12)))
               (year (floor i 12)))
    (tadidy-month--goto (list month (min day (calendar-last-day-of-month month year)) year))))

(defun tadidy-month-next-month ()
  "Show the next month."
  (interactive)
  (tadidy-month--shift 1))

(defun tadidy-month-previous-month ()
  "Show the previous month."
  (interactive)
  (tadidy-month--shift -1))

(defun tadidy-month-this-month ()
  "Show the current month and select today."
  (interactive)
  (tadidy-month--goto (calendar-current-date)))

(defun tadidy-month-goto-date ()
  "Read a date in the date panel of Tadidy and show its month."
  (interactive)
  (tadidy--read-date "Aller à un mois" tadidy-month--date #'tadidy-month--goto))

(defun tadidy-month-refresh ()
  "Read the month again and draw it."
  (interactive)
  (tadidy-month--build))

(defun tadidy-month--open (abs)
  "Open the day ABS in the game of `tadidy'."
  (tadidy-month--stop)
  (tadidy (calendar-gregorian-from-absolute abs)))

(defun tadidy-month-open ()
  "Open the selected day in the game of `tadidy'."
  (interactive)
  (tadidy-month--open (tadidy-month--abs)))

(defun tadidy-month-week ()
  "Show the week of the selected day in the week view of the game of `tadidy'.
The game buffer opens on the selected day, and is made when it does
not exist.  In the week view, \\`m' comes back to the month."
  (interactive)
  (let ((date (calendar-gregorian-from-absolute (tadidy-month--abs))))
    (tadidy-month--stop)
    (with-current-buffer (tadidy date)
      (tadidy--week-open))))

(defun tadidy-month--node-day (id)
  "Return the absolute day of node ID, or nil when ID is not a part of a day."
  (when-let* ((node (and id (rary-node id))))
    (plist-get (rary-node-data node) :day)))

(defun tadidy-month--event-day (event)
  "Return the absolute day under the mouse EVENT, or nil."
  ;; ponytail: rary has no public function for the canvas pixel of an event.
  (pcase-let ((`(,px . ,py) (rary--event-xy event)))
    (pcase (rary-hit px py)
      (`(node ,id . ,_) (tadidy-month--node-day id)))))

(defun tadidy-month--open-later (buf abs)
  "Open the day ABS from the buffer BUF, when BUF still shows its month."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      (setq tadidy-month--open-timer nil)
      (when (get-buffer-window buf)
        (tadidy-month--open abs)))))

(defun tadidy-month-mouse-down (event)
  "Act on the mouse press EVENT.
On a day, select it and open it after the delay of a double click:
the second click of a double click does not reach the game.  A drag of
an image of a day moves its entry: see `tadidy-month--drag'.  Else run
`rary-mouse-down': the toolbar, the popover and the pan."
  (interactive "e")
  (if-let* ((abs (tadidy-month--event-day event)))
      (unless (tadidy-month--drag event)
        (unless (= abs (tadidy-month--abs))
          (tadidy-month--select abs))
        (unless (timerp tadidy-month--open-timer)
          (setq tadidy-month--open-timer
                (run-with-timer (if (numberp double-click-time) (/ double-click-time 1000.0) 0.4)
                                nil #'tadidy-month--open-later (current-buffer) abs))))
    (rary-mouse-down event)))

(defun tadidy-month--drag (event)
  "Drag the image under the press EVENT to the tile of another day.
The image follows the pointer.  At the release, the tile under the
pointer gives the day: the entry of the image gets that day and keeps
its time (see `tadidy--move-entry'), and the month draws again.
Return nil when the press is not on an image of an entry, or when the
pointer did not move: then the press is a click on the day."
  (pcase-let* ((`(,px . ,py) (rary--event-xy event))
               (`(,kind ,id . ,_) (rary-hit px py))
               (node (and (eq kind 'node) (rary-node id)))
               (data (and node (rary-node-data node))))
    (when-let* ((source (plist-get data :source)))
      (let* ((w0 (rary-pixel-to-world px py))
             (x (rary-node-x node)) (y (rary-node-y node))
             (rary-inhibit-change-hooks t)
             (at (progn (rary-hide-popover)
                        (rary-raise-node id)
                        (tadidy--track-mouse
                         event (lambda (p) (rary-move-node id (+ x (- (car p) (car w0)))
                                                           (+ y (- (cdr p) (cdr w0)))))))))
        (unless (eq at 'click)
          (if-let* ((to (and (consp at) (tadidy-month--abs-at (car at) (cdr at))))
                    ((tadidy--move-entry source (plist-get data :day) to)))
              (tadidy-month--build)
            (rary-move-node id x y))
          t)))))

(defun tadidy-month--abs-at (x y)
  "Return the absolute day of the tile at the world point X, Y.
Return nil out of the grid."
  (let ((col (floor x (+ (car tadidy-month--tile) tadidy-month--gap)))
        (row (floor y (+ (cdr tadidy-month--tile) tadidy-month--gap))))
    (and (<= 0 col 6) (<= 0 row (1- tadidy-month--rows))
         (+ tadidy-month--first (* 7 row) col))))

(defun tadidy-month-mouse-open (event)
  "Open the day under the double click EVENT at once."
  (interactive "e")
  (when-let* ((abs (tadidy-month--event-day event)))
    (tadidy-month--open abs)))

;;;; Hooks of the board

(defvar tadidy-month-mode-map)

(defun tadidy-month--popover (abs)
  "Show the popover of day ABS: its date, its counts and the open button."
  (let ((dark (tadidy--dark-p)))
    (rary-show-popover (format "d%d" abs)
                       (tadidy--date-text (calendar-gregorian-from-absolute abs))
                       (tadidy-month--describe abs)
                       (tadidy-month--accent (plist-get (gethash abs tadidy-month--days) :weather) dark)
                       (list (cons 'open (tadidy-asset-file 'icon-open dark))))))

(defun tadidy-month--hover (hit _px _py)
  "Show the popover of the day under the pointer.  HIT is from `rary-hit'."
  (pcase hit
    (`(popover . ,_) nil)
    (_ (let ((abs (and (eq (car hit) 'node) (tadidy-month--node-day (cadr hit)))))
         (cond ((not abs) (rary-hide-popover))
               ((not (equal (format "d%d" abs) (rary-popover))) (tadidy-month--popover abs)))))))

(defun tadidy-month--popover-click (id key)
  "Run the button KEY of the popover of node ID."
  (when (eq key 'open)
    (when-let* ((abs (tadidy-month--node-day id)))
      (tadidy-month--open abs))))

(defun tadidy-month--toolbar-click (key)
  "Run the toolbar button KEY."
  (pcase key
    ('prev (tadidy-month-previous-month))
    ('next (tadidy-month-next-month))
    ('today (tadidy-month-this-month))
    ('goto (tadidy-month-goto-date))
    ('week (tadidy-month-week))
    ('help (tadidy-month-help))))

(defun tadidy-month--activate (id)
  "Open the day of node ID.  This is in `rary-node-activate-functions'."
  (when-let* ((abs (tadidy-month--node-day id)))
    (tadidy-month--open abs)))

(defun tadidy-month--selection-changed ()
  "Move a selection of rary to the selected day, and clear it.
The month shows its selection with its own halo."
  (when-let* ((ids (rary-selected-nodes)))
    (rary-select nil)
    (when-let* ((abs (seq-some #'tadidy-month--node-day ids)))
      (tadidy-month--select abs))))

(defun tadidy-month-context-menu (&optional event)
  "Show the menu panel of the day under the mouse EVENT, or of the selected day.
This command takes the place of `rary-context-menu-open'.  On a day,
the panel is next to it: Ouvrir le jour, Ajouter ce jour-là…, Mois
courant and Aller à un mois….  On the rest of the month, only the last
two.  RET or a double click runs the selected action."
  (interactive (list last-nonmenu-event))
  (let* ((board (current-buffer))
         (abs (if (mouse-event-p event)
                  ;; ponytail: rary has no public function for the canvas pixel of an event.
                  (pcase-let ((`(,px . ,py) (rary--event-xy event)))
                    (pcase (rary-hit px py)
                      (`(node ,id . ,_) (tadidy-month--node-day id))))
                (tadidy-month--abs)))
         (anchor (and abs (format "d%d" abs))))
    (rary-show-panel
     (list :title (if abs (tadidy--date-text (calendar-gregorian-from-absolute abs))
                    (tadidy-month--title tadidy-month--date))
           :anchor (and anchor (rary-node anchor) anchor)
           :width 320
           :sections
           `((:items ((:type choice :key do :radio nil :value ,(if abs 'open 'tadidy-month-this-month)
                       :rows (,@(and abs
                                     `((:value open :title "Ouvrir le jour"
                                        :badge ,(tadidy--key 'tadidy-month-open tadidy-month-mode-map))
                                       (:value add :title "Ajouter ce jour-là…")))
                              (:value tadidy-month-this-month :title "Mois courant"
                               :badge ,(tadidy--key 'tadidy-month-this-month tadidy-month-mode-map))
                              (:value tadidy-month-goto-date :title "Aller à un mois…"
                               :badge ,(tadidy--key 'tadidy-month-goto-date tadidy-month-mode-map)))))))
           :buttons '((:key run :label "OK" :hint "RET" :primary t))
           :footer "Double clic sur une action : la lancer")
     (lambda (action values)
       (when (and (eq action 'run) (buffer-live-p board))
         (with-current-buffer board
           (pcase (alist-get 'do values)
             ('nil nil)
             ('open (tadidy-month--open abs))
             ('add (tadidy--add-panel nil (calendar-gregorian-from-absolute abs)))
             (command (call-interactively command)))))))))

(defconst tadidy-month--help-rows
  '(("Choisir un jour")
    (tadidy-month-left tadidy-month-right "jour précédent, suivant")
    (tadidy-month-up tadidy-month-down "semaine précédente, suivante")
    (tadidy-month-previous tadidy-month-next "jour avec des entrées, précédent, suivant")
    ("Ouvrir")
    (tadidy-month-open nil "ouvrir le jour dans le jeu" "\\<org-agenda-mode-map>\\[org-agenda-day-view]")
    (tadidy-month-week nil "vue semaine du jour" "\\<org-agenda-mode-map>\\[org-agenda-week-view]")
    (nil nil "clic, double clic : ouvrir le jour ; clic droit : menu")
    ("Voir")
    (tadidy-month-previous-month tadidy-month-next-month "mois précédent, suivant"
                                 "\\<org-agenda-mode-map>\\[org-agenda-earlier] \\[org-agenda-later]")
    (tadidy-month-this-month tadidy-month-goto-date "mois courant, aller à un mois"
                             "\\<org-agenda-mode-map>\\[org-agenda-goto-today] \\[org-agenda-goto-date]")
    (tadidy-month-refresh nil "relire le mois")
    (tadidy-undo nil "annuler la dernière action sur Org" "\\<org-mode-map>\\[undo]")
    (quit-window nil "quitter"))
  "Rows of `tadidy-month-help', as in `tadidy--help-rows'.")

(defun tadidy-month-help ()
  "Show the panel of the keys of the month, in two columns.
See `tadidy--help-panel'."
  (interactive)
  (tadidy--help-panel "Tadidy mois : les touches" tadidy-month--help-rows tadidy-month-mode-map))

;;;; Mode

(defvar-keymap tadidy-month-mode-map
  "<down-mouse-1>" #'tadidy-month-mouse-down
  "<mouse-1>" #'ignore
  "<drag-mouse-1>" #'ignore
  "<double-mouse-1>" #'tadidy-month-mouse-open
  "<right>" #'tadidy-month-right
  "<left>" #'tadidy-month-left
  "<down>" #'tadidy-month-down
  "<up>" #'tadidy-month-up
  "TAB" #'tadidy-month-next
  "<backtab>" #'tadidy-month-previous
  "RET" #'tadidy-month-open
  "w" #'tadidy-month-week
  "n" #'tadidy-month-next-month
  "f" #'tadidy-month-next-month
  "p" #'tadidy-month-previous-month
  "b" #'tadidy-month-previous-month
  "." #'tadidy-month-this-month
  "j" #'tadidy-month-goto-date
  "g" #'tadidy-month-refresh
  "?" #'tadidy-month-help
  "q" #'quit-window
  ;; The keys of rary-text change nodes, not Org.
  "o" #'tadidy-refuse-edit
  "C-c C-f" #'tadidy-refuse-edit
  "C-c C-o" #'tadidy-refuse-edit
  "C-c C-j" #'tadidy-refuse-edit)

;; The edit commands of rary change the board only, not Org.
(dolist (command '(rary-new-node rary-delete-selection rary-rename rary-set-color rary-link
                   rary-edit-edge-label rary-layout rary-duplicate rary-copy rary-cut
                   rary-paste rary-redo rary-nudge
                   kill-ring-save kill-region yank undo-redo))
  (keymap-set tadidy-month-mode-map (format "<remap> <%s>" command) #'tadidy-refuse-edit))

;; The undo keys undo the last verb of Tadidy in Org (an entry made
;; here), and the menu keys of rary show the menu panel of the month.
(keymap-set tadidy-month-mode-map "<remap> <undo>" #'tadidy-undo)
(keymap-set tadidy-month-mode-map "<remap> <rary-undo>" #'tadidy-undo)
(keymap-set tadidy-month-mode-map "<remap> <rary-context-menu-open>" #'tadidy-month-context-menu)

(define-derived-mode tadidy-month-mode rary-mode "Tadidy mois"
  "Major mode that shows a month of the Org agenda as a map of days.
Each day of the month is a tile: the day number, up to three images
of the day (the done entries first, then the heavy tasks, then the
appointments), a gauge of the done entries and the weather of the
load (see `tadidy-month-free-hours').  A past day with open entries
is faded.  A gold ring shows today.

Keys:
- The arrows select a day.  \\[tadidy-month-next] and \\[tadidy-month-previous] select the next and the
  previous day with entries.
- \\[tadidy-month-open] opens the selected day in the game of `tadidy'.
- \\[tadidy-month-week] shows the week of the selected day in the week view of the
  game.  In the week view, \\`m' comes back to the month.
- \\[tadidy-month-next-month] and \\[tadidy-month-previous-month] show the next and the previous month.
  \\[tadidy-month-this-month] shows the current month, \\[tadidy-month-goto-date] reads a date.
- \\[tadidy-month-refresh] reads the month again.  \\[quit-window] closes the window.
- \\[tadidy-month-help] shows the panel of the keys, with the keys of Org.
- \\[tadidy-undo] undoes the last verb of Tadidy in Org, see `tadidy-undo'.

Mouse: a click or a double click on a day opens it.  Drag an image of
a day to the tile of another day: its entry gets that day and keeps
its time.  The right button shows the menu panel of the day, see
`tadidy-month-context-menu'.  The popover of a day gives its date, the
done entries, the appointments and the load.  A change in an agenda
buffer, a save or a revert draws the month again after a short idle
time.

\\{tadidy-month-mode-map}"
  (setq-local rary-inhibit-undo t)
  (setq-local rary-theme-function #'tadidy--theme)
  (rary-refresh-theme)
  ;; Without the global functions of rary-text.
  (setq-local rary-node-activate-functions (list #'tadidy-month--activate))
  (setq-local rary-context-menu-functions nil)
  (add-hook 'rary-selection-changed-hook #'tadidy-month--selection-changed nil t)
  (add-hook 'rary-hover-functions #'tadidy-month--hover nil t)
  (add-hook 'rary-popover-functions #'tadidy-month--popover-click nil t)
  (add-hook 'rary-toolbar-functions #'tadidy-month--toolbar-click nil t)
  (add-hook 'window-size-change-functions #'tadidy-month--fit nil t)
  (add-hook 'kill-buffer-hook #'tadidy-month--stop nil t))

;;;###autoload
(defun tadidy-month (&optional date)
  "Show the month of DATE (MONTH DAY YEAR) as a map of days.
The default is today.  Return the buffer."
  (interactive)
  (when (and tadidy--need-graphic (not (display-graphic-p)))
    (user-error "Tadidy demande un cadre graphique. Ici, utilisez l'agenda : %s"
                (substitute-command-keys "\\[org-agenda]")))
  (let ((buf (get-buffer-create tadidy-month--buffer)))
    (with-current-buffer buf
      (unless (derived-mode-p 'tadidy-month-mode)
        (tadidy-month-mode)))
    (pop-to-buffer-same-window buf)
    (with-current-buffer buf
      (tadidy-month--goto (or date (calendar-current-date))))
    buf))

;;;###autoload
(defun tadidy-month-open-from-road ()
  "Show the month of the day of the game buffer of `tadidy'.
In the week view, it is the selected day.  Without a game buffer,
show the current month."
  (interactive)
  (tadidy-month (when-let* ((buf (get-buffer tadidy--buffer)))
                  (with-current-buffer buf
                    (tadidy--focus-date)))))

(provide 'tadidy-month)
;;; tadidy-month.el ends here
