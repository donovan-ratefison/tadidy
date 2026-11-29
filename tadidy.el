;;; tadidy.el --- Org agenda as a 2D platform game  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Donovan

;; Author: Donovan
;; Version: 0.1.0
;; Package-Requires: ((emacs "32.0"))
;; Keywords: calendar, outlines, games
;; SPDX-License-Identifier: GPL-3.0-or-later

;; This file is not part of GNU Emacs.

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Commentary:

;; Tadidy shows the Org agenda of a day as a 2D platform game.
;; The core reads the entries of a day with the org-agenda functions,
;; selects an asset for each entry, calculates the layout in world
;; units and gives the scene as data.  The game part draws the scene
;; with the rary package and changes Org with the real Org commands.
;; Entry point: `tadidy'.

;;; Code:

(require 'cl-lib)
(require 'color)
(require 'org)
(require 'org-agenda)
(require 'org-habit)
(require 'calendar)
(require 'rary)

(defgroup tadidy nil
  "Org agenda as a 2D platform game."
  :group 'org-agenda)

;;;; Assets

(defcustom tadidy-tag-assets
  '(("meeting" . person) ("call" . phone) ("appel" . phone)
    ("mail" . mailbox) ("dentiste" . clinic) ("dentist" . clinic)
    ("medecin" . clinic) ("restaurant" . restaurant))
  "Alist of tag to asset symbol.  Tags compare without case."
  :type '(alist :key-type string :value-type symbol))

(defcustom tadidy-word-assets
  `((,(regexp-opt '("appel" "appeler" "call") 'words) . phone)
    (,(regexp-opt '("mail" "courriel" "email") 'words) . mailbox)
    (,(regexp-opt '("dentiste" "dentist" "médecin" "docteur") 'words) . clinic)
    (,(regexp-opt '("déjeuner" "dîner" "restaurant" "lunch" "dinner") 'words)
     . restaurant)
    (,(regexp-opt '("réunion" "meeting" "rdv" "rendez-vous") 'words) . person))
  "Alist of regexp to asset symbol.
The first regexp that matches the title gives the asset.  The match
ignores case."
  :type '(alist :key-type regexp :value-type symbol))

(defconst tadidy--asset-size
  '((person 40 . 70) (phone 45 . 85) (mailbox 35 . 55)
    (clinic 90 . 85) (restaurant 100 . 85) (monster 75 . 75)
    (routine 40 . 50) (routine-grown 40 . 50) (task 40 . 45) (task-done 40 . 53)
    (player 35 . 60) (badge 18 . 18))
  "Alist of asset symbol to sprite size (W . H) in world units.
At the default zoom, one world unit is about one pixel.")

(defconst tadidy--gap 10
  "Space in world units between the player and the entry beside it.")

(defconst tadidy--room 55
  "Room in world units on each side of an entry on a platform or a cloud.
The player stands in it: its width, `tadidy--gap' and a margin.")

(defcustom tadidy-asset-directories nil
  "List of directories with asset files.
An asset file is ASSET.svg or ASSET.png, for example person.svg.  A
file in these directories replaces the default asset of the package."
  :type '(repeat directory))

(defconst tadidy--asset-directory
  (expand-file-name "assets" (file-name-directory (macroexp-file-name)))
  "Directory of the default assets.")

(defun tadidy-asset-file (asset &optional dark)
  "Return the absolute file name of the image for the symbol ASSET, or nil.
Search `tadidy-asset-directories', then the default assets.  In each
directory, DARK non-nil tries ASSET-dark.svg and ASSET-dark.png first,
then ASSET.svg and ASSET.png.  Thus a file of the user replaces the
default asset in the two themes."
  (let ((names (if dark
                   (list (format "%s-dark" asset) (symbol-name asset))
                 (list (symbol-name asset)))))
    (seq-some (lambda (dir)
                (seq-some (lambda (name)
                            (when-let* ((file (locate-file name (list dir) '(".svg" ".png"))))
                              (expand-file-name file)))
                          names))
              (append tadidy-asset-directories (list tadidy--asset-directory)))))

;;;; Layout options

(defcustom tadidy-hour-width 120
  "Width of one hour in world units."
  :type 'natnum)

(defcustom tadidy-day-start 6
  "First hour of the hours zone."
  :type 'natnum)

(defcustom tadidy-day-end 23
  "Last hour of the hours zone."
  :type 'natnum)

(defcustom tadidy-view-start 7
  "First hour of the first view of a day.
The first view shows the hours from `tadidy-view-start' to
`tadidy-view-end' in the full width of the window.  This gives the
zoom.  The view follows the player and keeps this zoom."
  :type 'natnum)

(defcustom tadidy-view-end 20
  "Last hour of the first view of a day.  See `tadidy-view-start'."
  :type 'natnum)

(defcustom tadidy-level-height 160
  "Height between two platform levels in world units."
  :type 'natnum)

(defcustom tadidy-float-height 210
  "Height above the ground of the bottom of floating entries."
  :type 'natnum)

(defcustom tadidy-routine-step 62
  "Horizontal step between two routines in world units."
  :type 'natnum)

(defcustom tadidy-default-duration 30
  "Duration in minutes of a timed entry without an end."
  :type 'natnum)

(defcustom tadidy-routine-zone 300
  "Width of the routines zone at the start of each day."
  :type 'natnum)

(defcustom tadidy-font "Noto Sans 10"
  "Pango font of the labels and of the popover.
When the family is not on the system, Pango uses a near font."
  :type 'string)

;;;; Read

(defun tadidy--links ()
  "Return the link types \"tel\" and \"mailto\" in the entry at point."
  (save-excursion
    (let ((end (org-entry-end-position)) links)
      (while (re-search-forward "\\<\\(tel\\|mailto\\):" end t)
        (push (match-string-no-properties 1) links))
      (delete-dups (nreverse links)))))

(defun tadidy--kind (type)
  "Return the entry kind symbol for the agenda TYPE string."
  (pcase type
    ((or "scheduled" "past-scheduled") 'scheduled)
    ((or "deadline" "upcoming-deadline") 'deadline)
    ("sexp" 'sexp)
    (_ 'timestamp)))

(defun tadidy--entry (item &optional day)
  "Return the entry plist for the agenda string ITEM.
DAY is the absolute day of the agenda.  A habit with a done date on
DAY is done.  Return nil if ITEM has no heading."
  (when-let* ((m (get-text-property 0 'org-marker item))
              (hd (or (get-text-property 0 'org-hd-marker item)
                      (org-with-point-at m
                        (unless (org-before-first-heading-p)
                          (org-back-to-heading t)
                          (point-marker))))))
    (let* ((tod (get-text-property 0 'time-of-day item))
           (start (and tod (+ (* 60 (/ tod 100)) (% tod 100))))
           (duration (get-text-property 0 'duration item))
           (effort (get-text-property 0 'effort-minutes item)))
      (org-with-point-at hd
        (let ((habit (org-is-habit-p)))
          (list :marker (copy-marker hd)
                :title (substring-no-properties
                        (org-link-display-format (org-get-heading t t t t)))
                :start start
                :end (and start duration (+ start (round duration)))
                :tags (mapcar (lambda (tag) (downcase (substring-no-properties tag)))
                              (org-get-tags))
                :todo (get-text-property 0 'todo-state item)
                :done (and (or (org-entry-is-done-p)
                               (and habit day
                                    (memq day (nth 4 (ignore-errors (org-habit-parse-todo))))))
                           t)
                :effort (and effort (round effort))
                :priority (org-element-property :priority (org-element-at-point))
                :habit habit
                :location (org-entry-get nil "LOCATION")
                :person (org-entry-get nil "PERSON")
                :links (tadidy--links)
                :kind (tadidy--kind (get-text-property 0 'type item))))))))

(defun tadidy-day-entries (date &optional files)
  "Return the agenda entries of DATE as a list of plists.
DATE is a calendar date (MONTH DAY YEAR).  FILES is a list of Org
files.  The default is the value of the function `org-agenda-files'.
Each heading gives one entry.  The entries sort by start time, then
by title.  Entries without start time come last.  Today shows all
habits, also a habit done today."
  (let ((files (or files (org-agenda-files)))
        (day (calendar-absolute-from-gregorian date))
        (org-habit-show-all-today t)
        ;; Keep the global agenda state and markers clean.
        (org-agenda-buffer nil)
        (org-agenda-markers nil)
        entries)
    (org-compile-prefix-format 'agenda)
    (org-agenda-prepare-buffers files)
    (unwind-protect
        (dolist (file files)
          (dolist (item (org-agenda-get-day-entries
                         file date :deadline :scheduled :timestamp :sexp))
            (when-let* ((new (tadidy--entry item day)))
              (let ((old (seq-find (lambda (e) (equal (plist-get e :marker)
                                                      (plist-get new :marker)))
                                   entries)))
                (cond ((not old) (push new entries))
                      ((and (plist-get new :start) (not (plist-get old :start)))
                       (setq entries (cons new (delq old entries)))))))))
      (org-agenda-reset-markers))
    (sort entries :key (lambda (e) (list (or (plist-get e :start) most-positive-fixnum)
                                         (plist-get e :title))))))

;;;; Asset and label

(defun tadidy-asset-for (entry)
  "Return the asset symbol for ENTRY."
  (let ((links (plist-get entry :links))
        (title (plist-get entry :title)))
    (or (seq-some (lambda (tag) (cdr (assoc-string tag tadidy-tag-assets t)))
                  (plist-get entry :tags))
        (and (plist-get entry :habit) (if (plist-get entry :done) 'routine-grown 'routine))
        (and (member "tel" links) 'phone)
        (and (member "mailto" links) 'mailbox)
        (let ((case-fold-search t))
          (seq-some (lambda (rule) (and (string-match-p (car rule) title) (cdr rule)))
                    tadidy-word-assets))
        (and (not (plist-get entry :done))
             (or (>= (or (plist-get entry :effort) 0) 120)
                 (eq (plist-get entry :priority) ?A))
             'monster)
        (and (eq (plist-get entry :kind) 'timestamp) (plist-get entry :start) 'person)
        (if (plist-get entry :done) 'task-done 'task))))

(defun tadidy--with-name (title)
  "Return the first capitalized word after \"with\" or \"avec\" in TITLE."
  (let ((case-fold-search t))
    (when (string-match "\\<\\(?:with\\|avec\\)\\>" title)
      (let ((case-fold-search nil))
        (and (string-match "\\<[[:upper:]]\\w*" title (match-end 0))
             (match-string 0 title))))))

(defun tadidy-label (entry)
  "Return a short label for ENTRY, or nil.
Only the assets person, phone, clinic and restaurant have a label."
  (when-let* (((memq (tadidy-asset-for entry) '(person phone clinic restaurant)))
              (label (or (plist-get entry :person)
                         (plist-get entry :location)
                         (tadidy--with-name (plist-get entry :title)))))
    (if (> (length label) 14) (concat (substring label 0 13) "…") label)))

;;;; Layout

(defun tadidy--day-width ()
  "Return the width of one day in world units."
  (+ tadidy-routine-zone (* (- tadidy-day-end tadidy-day-start) tadidy-hour-width)))

(defun tadidy-time-x (minutes &optional day-index)
  "Return the x of MINUTES after midnight in day DAY-INDEX (default 0)."
  (+ (* (or day-index 0) (tadidy--day-width))
     tadidy-routine-zone
     (round (* (- minutes (* 60 tadidy-day-start)) tadidy-hour-width) 60)))

(defun tadidy-x-time (x)
  "Return (DAY-INDEX . MINUTES) for the world position X.
MINUTES rounds to 5 minutes.  A day covers the x range [X0, X0 + day
width), so the end of the hours zone is the start of the next day."
  (let* ((day (floor x (tadidy--day-width)))
         (dx (- x (* day (tadidy--day-width)) tadidy-routine-zone)))
    (cons day (+ (* 60 tadidy-day-start)
                 (* 5 (round (* dx 60) (* 5 tadidy-hour-width)))))))

(defun tadidy--put (item &rest props)
  "Set the PROPS keys and values in the plist ITEM in place."
  (while props (plist-put item (pop props) (pop props))))

(defun tadidy--largest-gap (busy from to)
  "Return the largest range (START . END) in FROM..TO out of the BUSY ranges."
  (let ((pos from) (best (cons from from)))
    (dolist (b (sort busy :key #'car))
      (let ((end (min (car b) to)))
        (when (> (- end pos) (- (cdr best) (car best)))
          (setq best (cons pos end))))
      (setq pos (max pos (cdr b))))
    (if (> (- to pos) (- (cdr best) (car best))) (cons pos to) best)))

(defun tadidy-layout (entries &optional day-index)
  "Return the layout of ENTRIES for day DAY-INDEX (default 0).
The value is (:items ITEMS :platforms PLATFORMS :ladders LADDERS
:x0 X0 :x1 X1).  Each item is the entry plus :asset :label :x :y :w
:h :level :floating.  :x and :y are the top left corner of the
sprite.  The ground is at y = 0 and y increases downward.  Each
platform is (X Y W).  Each ladder is (X Y-TOP Y-BOTTOM)."
  (let* ((day (or day-index 0))
         (x0 (* day (tadidy--day-width)))
         (hx0 (+ x0 tadidy-routine-zone))
         (hx1 (+ x0 (tadidy--day-width)))
         ;; Floating entries go in the hours of the first view first.
         (vx0 (max hx0 (tadidy-time-x (* 60 tadidy-view-start) day)))
         (vx1 (min hx1 (tadidy-time-x (* 60 tadidy-view-end) day)))
         (overflow-x (+ hx1 40))
         (routine 0)
         (items (mapcar (lambda (e)
                          (let* ((asset (tadidy-asset-for e))
                                 (size (alist-get asset tadidy--asset-size)))
                            (append e (list :asset asset :label (tadidy-label e)
                                            :x nil :y nil :w (car size) :h (cdr size)
                                            :level nil :floating nil))))
                        entries))
         ends busy platforms ladders)
    ;; Routines: on the ground, in a row, in the received order.
    (dolist (it items)
      (when (plist-get it :habit)
        (tadidy--put it :x (+ x0 40 (* routine tadidy-routine-step))
                     :y (- (plist-get it :h)) :level 0)
        (setq routine (1+ routine))))
    ;; Timed entries: greedy interval coloring gives the level.
    (dolist (it (sort (seq-filter (lambda (it) (and (plist-get it :start)
                                                    (not (plist-get it :habit))))
                                  items)
                      :key (lambda (it) (plist-get it :start))))
      (let* ((s (plist-get it :start))
             (e (let ((end (plist-get it :end)))
                  (if (and end (> end s)) end (+ s tadidy-default-duration))))
             (level (let ((n 0))
                      (while (seq-some (lambda (le) (and (= (car le) n) (> (cdr le) s)))
                                       ends)
                        (setq n (1+ n)))
                      n))
             (xs (tadidy-time-x s day))
             (xe (tadidy-time-x e day))
             (w (plist-get it :w))
             (x (- xs (/ w 2)))
             (ground (- (* level tadidy-level-height)))
             (left (min x xs))
             (right (max (+ x w) xe)))
        (push (cons level e) ends)
        (tadidy--put it :x x :y (- ground (plist-get it :h)) :level level)
        ;; A platform has room for the player on each side of the entry.
        (when (> level 0)
          (let ((px (min xs (- x tadidy--room)))
                (px1 (max xe (+ x w tadidy--room))))
            (push (list px ground (- px1 px)) platforms)
            (push (list px ground (+ ground tadidy-level-height)) ladders)
            (setq left (min left px) right (max right px1))))
        (push (cons left right) busy)))
    ;; Floating entries: by priority, in the largest free range of the
    ;; first view, else of the day.  A cloud has room for the player on
    ;; each side of the entry.
    (dolist (it (sort (seq-remove (lambda (it) (plist-get it :x)) items)
                      :key (lambda (it) (or (plist-get it :priority) most-positive-fixnum))))
      (let* ((w (plist-get it :w))
             (cw (+ w (* 2 tadidy--room)))
             (fits (lambda (gap) (>= (- (cdr gap) (car gap)) (+ cw 20))))
             (gap (seq-find fits (list (tadidy--largest-gap busy vx0 vx1)
                                       (tadidy--largest-gap busy hx0 hx1))))
             (x (if gap
                    (- (/ (+ (car gap) (cdr gap)) 2) (/ w 2))
                  (prog1 (+ overflow-x tadidy--room)
                    (setq overflow-x (+ overflow-x cw 20))))))
        (push (cons (- x tadidy--room) (+ x w tadidy--room)) busy)
        (tadidy--put it :x x :y (- (+ tadidy-float-height (plist-get it :h)))
                     :floating t)))
    (list :items items
          :platforms (nreverse platforms)
          :ladders (nreverse ladders)
          :x0 x0
          :x1 (apply #'max hx1 (mapcar (lambda (it) (+ (plist-get it :x) (plist-get it :w)
                                                       (if (plist-get it :floating) tadidy--room 0)))
                                       items)))))

;;;; Scene

(defconst tadidy--palettes
  '((light :cream #xfff7ea :sky #xb9ddee :dawn #xf7cba8 :dusk #xf5bc98
           :leaf #x8cc084 :forest #x4e8b66 :wood #xb07a55 :slate #x6b86b8
           :ink #x3a3852 :coral #xe8705e :gold #xf3b847 :done #x4e8b66
           :hud #x3a3852 :muted #x6b6880 :cloud #xfff7ea :haze #xfff7ea
           :veil #xfff7ea :sun #xf3b847 :line #x3a3852 :float #xfff7ea
           ;; Opacities.
           :haze-a 0.8 :cloud-a 0.75 :far-a 0.22 :mid-a 0.55 :veil-a 0.12
           :dirt-a0 0.12 :dirt-a1 0.5)
    (dark :cream #xece4d4 :sky #x27314f :dawn #x4b3d5f :dusk #x563f69
          :leaf #x3e6a55 :forest #x24433a :wood #x8a5a40 :slate #x5c78a8
          :ink #x12121f :coral #xe8705e :gold #xf3b847 :done #x4fa374
          :hud #xece4d4 :muted #xa7a4bd :cloud #x5c78a8 :haze #x5c78a8
          :veil #x12121f :sun #xece4d4 :line #xece4d4 :float #x4a5577
          :haze-a 0.35 :cloud-a 0.3 :far-a 0.3 :mid-a 0.7 :veil-a 0.18
          :dirt-a0 0.35 :dirt-a1 0.7))
  "Colors #xRRGGBB and opacities of the scene for the light and the dark theme.")

(defun tadidy--color (key &optional dark)
  "Return the value of KEY in the palette of the light theme, or DARK theme."
  (plist-get (alist-get (if dark 'dark 'light) tadidy--palettes) key))

(defconst tadidy--day-names
  ["Dimanche" "Lundi" "Mardi" "Mercredi" "Jeudi" "Vendredi" "Samedi"]
  "French day names, Sunday first, as `calendar-day-of-week'.")

(defconst tadidy--month-names
  ["janvier" "février" "mars" "avril" "mai" "juin" "juillet" "août"
   "septembre" "octobre" "novembre" "décembre"]
  "French month names.")

(defun tadidy--date-text (date)
  "Return DATE (MONTH DAY YEAR) as French text, for example \"Jeudi 8 octobre\".
Add the year when it is not the current year."
  (pcase-let ((`(,month ,day ,year) date))
    (concat (format "%s %d %s" (aref tadidy--day-names (calendar-day-of-week date))
                    day (aref tadidy--month-names (1- month)))
            (if (= year (calendar-extract-year (calendar-current-date)))
                ""
              (format " %d" year)))))

(defun tadidy--hue (color degrees)
  "Return COLOR, an integer #xRRGGBB, with its hue turned by DEGREES."
  (pcase-let* ((`(,h ,s ,l) (apply #'color-rgb-to-hsl
                                   (mapcar (lambda (shift) (/ (logand (ash color (- shift)) 255) 255.0))
                                           '(16 8 0)))))
    (apply #'logior (cl-mapcar (lambda (c shift) (ash (round (* 255 c)) shift))
                               (color-hsl-to-rgb (mod (+ h (/ degrees 360.0)) 1.0) s l)
                               '(16 8 0)))))

(defun tadidy--random (seed)
  "Return a function that gives a new pseudo-random float in [0, 1) at each call.
The same integer SEED gives the same numbers."
  (let ((state (logand seed #x7fffffff)))
    (lambda ()
      (setq state (logand (+ (* state 1103515245) 12345) #x7fffffff))
      (/ state (float #x80000000)))))

(defun tadidy--ridge (x hill)
  "Return the y of the top of HILL at X.
HILL is (BASE PHASE (AMPLITUDE PERIOD OFFSET)...): the top is BASE
units above the ground plus a sum of sines."
  (pcase-let ((`(,base ,phase . ,terms) hill))
    (- (+ base (apply #'+ (mapcar (pcase-lambda (`(,a ,p ,o)) (* a (sin (+ (/ x p) o phase))))
                                  terms))))))

(defun tadidy--markup (node)
  "Return the text of NODE as it is: Pango markup that Tadidy makes.
This is the format `tadidy-markup' of `rary-format-functions'."
  (or (rary-node-text node) ""))

(setf (alist-get 'tadidy-markup rary-format-functions) #'tadidy--markup)

(defun tadidy--late-p (item minutes)
  "Return non-nil when ITEM is a TODO with a start, and ends before MINUTES.
An entry without an end lasts `tadidy-default-duration' minutes.  An
entry without TODO keyword (an event) is never late."
  (when-let* ((start (plist-get item :start)))
    (and (plist-get item :todo) (not (plist-get item :done))
         (< (or (plist-get item :end) (+ start tadidy-default-duration)) minutes))))

(defun tadidy--text-node (id x y markup)
  "Return a node plist for a text node ID with MARKUP.
The text starts at world X, Y.  The node is not an item: a click does nothing."
  ;; rary draws the text of a node 10 units from its corner.
  (list :id id :kind 'text :x (- x 10) :y (- y 10) :w 120 :h 40
        :title "" :text markup :format 'tadidy-markup))

(defun tadidy-scene (layout date &optional dark now)
  "Return the scene of LAYOUT as data, without side effects.
LAYOUT is a value of `tadidy-layout'.  DATE is (MONTH DAY YEAR).
DARK non-nil gives the colors of the dark theme.  NOW is (TODAY
. MINUTES): the current date and the minutes after midnight, or nil.
The current day has a sun, a \"now\" line, and a gray past.  A past
day is all gray.

The value is (:nodes NODES :backdrop RECTS :decor ITEMS :hud HUD).
NODES is a list of node plists for `rary-add-node'.  An item node
has :data (:entry ITEM :late LATE).  A badge node has :data (:of ID),
with ID the node of its item.  RECTS are for `rary-set-backdrop',
ITEMS for `rary-set-decor' and HUD for `rary-set-hud'.  The decor is
the same for the same date."
  (let* ((c (lambda (key) (tadidy--color key dark)))
         (dow (calendar-day-of-week date))
         (abs (calendar-absolute-from-gregorian date))
         (today (and now (calendar-absolute-from-gregorian (car now))))
         ;; CLOCK: the minutes of now on the current day, `past' for a past day.
         (clock (and today (cond ((= abs today) (cdr now)) ((< abs today) 'past))))
         (rand (tadidy--random abs))
         (between (lambda (a b) (+ a (* (- b a) (funcall rand)))))
         ;; Each day of the week turns the hue of the hills and the sky a little.
         (turn (lambda (key degrees) (tadidy--hue (funcall c key) (* degrees (- dow 3)))))
         (leaf (funcall turn :leaf 7))
         (forest (funcall turn :forest 7))
         (far (funcall turn :slate 7))
         (sky (funcall turn :sky 4))
         (x0 (plist-get layout :x0))
         (x1 (plist-get layout :x1))
         (items (plist-get layout :items))
         (hour-x (lambda (h) (tadidy-time-x (round (* 60 h)))))
         (now-x (and (numberp clock) (tadidy-time-x clock)))
         ;; Range of x for items with PARALLAX: all the views from the
         ;; start of the day to its end.
         (range (lambda (parallax) (cons (- (* parallax (- x0 600)) 150)
                                         (+ (* parallax (+ x1 100)) 1900))))
         ;; Ranges (X0 . X1) where a tree must not stand: behind an entry.
         (busy (append (mapcar (lambda (it) (cons (- (plist-get it :x) 30)
                                                  (+ (plist-get it :x) (plist-get it :w) 30)))
                               (seq-remove (lambda (it) (plist-get it :floating)) items))
                       (mapcar (pcase-lambda (`(,x ,_ ,w)) (cons (- x 15) (+ x w 15)))
                               (plist-get layout :platforms))))
         (i -1)
         nodes decor)
    (cl-flet ((add (kind coords fill &optional (parallax 1.0) (layer 'back) (op 'over))
                (push (list layer kind coords fill parallax op) decor))
              (hill (base terms)
                (cons base (cons (* 6.28 (funcall rand)) terms))))
      ;; Sky: dawn at the start of the day, dusk at its end, a haze near
      ;; the horizon.
      (add 'rect '(-1e6 -1e6 1e6 0 0)
           (list 'linear (funcall hour-x 7) 0 (funcall hour-x 10.5) 0
                 (funcall c :dawn) 1.0 (funcall c :dawn) 0.0))
      (add 'rect '(-1e6 -1e6 1e6 0 0)
           (list 'linear (funcall hour-x 19) 0 (funcall hour-x 15.5) 0
                 (funcall c :dusk) 1.0 (funcall c :dusk) 0.0))
      (add 'rect '(-1e6 -1e6 1e6 0 0)
           (list 'linear 0 -800 0 0 (funcall c :haze) 0.0 (funcall c :haze) (funcall c :haze-a)))
      ;; Stars at night.
      (when dark
        (pcase-let ((`(,a . ,b) (funcall range 0.2)))
          (dotimes (_ 24)
            (let ((r (funcall between 1.0 1.8)))
              (add 'ellipse (list (funcall between a b) (funcall between -900 -330) r r)
                   (list (funcall c :cream) (funcall between 0.3 0.6)) 0.2)))))
      ;; Clouds: three discs on a rounded base.
      (pcase-let ((`(,a . ,b) (funcall range 0.35)))
        (let ((x (+ a (funcall between 0 300))))
          (while (< x b)
            (let ((y (funcall between -660 -420))
                  (k (funcall between 0.55 1.0))
                  (fill (list (funcall c :cloud) (funcall c :cloud-a))))
              (add 'ellipse (list (- x (* 22 k)) y (* 16 k) (* 16 k)) fill 0.35)
              (add 'ellipse (list (+ x (* 6 k)) (- y (* 10 k)) (* 22 k) (* 22 k)) fill 0.35)
              (add 'ellipse (list (+ x (* 32 k)) (+ y (* 2 k)) (* 14 k) (* 14 k)) fill 0.35)
              (add 'rect (list (- x (* 44 k)) y (+ x (* 50 k)) (+ y (* 18 k)) (* 9 k)) fill 0.35))
            (setq x (+ x (funcall between 380 620))))))
      ;; Hills: far, middle and near, with trees on the two near ones.
      (pcase-dolist (`(,parallax ,hill ,color ,alpha ,trees)
                     (list (list 0.5 (hill 210 '((62 230 1.0) (30 97 2.0))) far
                                 (funcall c :far-a) nil)
                           (list 0.75 (hill 96 '((26 150 0.5) (12 61 1.3))) leaf
                                 (funcall c :mid-a) 'middle)
                           (list 1.0 (hill 30 '((13 210 2.0) (7 97 0.0))) leaf 1.0 'near)))
        (pcase-let ((`(,a . ,b) (funcall range parallax)))
          (add 'path (append (mapcan (lambda (k)
                                       (let ((x (+ a (* k (/ (- b a) 79.0)))))
                                         (list x (tadidy--ridge x hill))))
                                     (number-sequence 0 79))
                             (list b 300 a 300))
               (list color alpha) parallax)
          (when trees
            (let ((x (+ a (funcall between 0 200))))
              (while (< x b)
                (let* ((k (if (eq trees 'near) (funcall between 0.85 1.05) 0.7))
                       (y (+ (tadidy--ridge x hill) (if (eq trees 'near) 6 4)))
                       (alpha (if (eq trees 'near) 1.0 0.55)))
                  ;; A middle tree stands only on a high ridge: it stays
                  ;; above the entries on the ground.  A near tree never
                  ;; stands behind an entry.
                  (when (if (eq trees 'near)
                            (not (seq-some (lambda (r) (< (car r) x (cdr r))) busy))
                          (< y -95))
                    (add 'rect (list (- x (* 1.8 k)) (- y (* 14 k)) (+ x (* 1.8 k)) (+ y k) (* 1.5 k))
                         (list (funcall c :wood) alpha) parallax)
                    (add 'ellipse (list x (- y (* 22 k)) (* 11 k) (* 14 k))
                         (list forest alpha) parallax)))
                (setq x (+ x (if (eq trees 'near) (funcall between 160 360)
                               (funcall between 140 320)))))))))
      ;; The past of the day is faded.
      (when clock
        (add 'rect (list -1e6 -1e6 (or now-x 1e6) 0 0)
             (list (funcall c :veil) (funcall c :veil-a))))
      ;; Ground: wood that gets darker below, with a few lines and
      ;; stones, and a strip of grass with a light edge and a scalloped border.
      (add 'rect '(-1e6 0 1e6 1e6 0) (list (funcall c :wood) 1.0))
      (add 'rect '(-1e6 0 1e6 1e6 0)
           (list 'linear 0 0 0 220 (funcall c :ink) (funcall c :dirt-a0)
                 (funcall c :ink) (funcall c :dirt-a1)))
      (pcase-let ((`(,a . ,b) (funcall range 1.0)))
        (dotimes (_ 8)
          (let ((x (funcall between a b))
                (y (funcall between 70 170)))
            (add 'rect (list x y (+ x (funcall between 300 600)) (+ y 3) 1.5)
                 (list (funcall c :ink) 0.12))))
        (dotimes (_ 8)
          (let ((r (funcall between 3 5)))
            (add 'ellipse (list (funcall between a b) (funcall between 90 160) (* 1.5 r) r)
                 (list (funcall c :cream) 0.1))))
        (add 'path (append (list a -2 b -2)
                           (mapcan (lambda (k)
                                     (let ((x (- b (* 4 k))))
                                       (list x (if (zerop (% k 4)) 10 (- 14 (abs (- (% k 4) 2)))))))
                                   (number-sequence 0 (floor (- b a) 4))))
             (list leaf 1.0)))
      (add 'rect '(-1e6 -2 1e6 0 0) (list (funcall c :cream) 0.35))
      ;; A low fence around the routines.
      (when-let* ((routines (seq-filter (lambda (it) (plist-get it :habit)) items)))
        (let ((fx0 (- (apply #'min (mapcar (lambda (it) (plist-get it :x)) routines)) 20))
              (fx1 (+ (apply #'max (mapcar (lambda (it) (+ (plist-get it :x) (plist-get it :w)))
                                           routines))
                      20)))
          (dolist (y '(-20 -11))
            (add 'rect (list fx0 y fx1 (+ y 3) 1.5) (list (funcall c :wood) 1.0)))
          (dolist (x (number-sequence fx0 (- fx1 5) (/ (- fx1 fx0 5) (max 1 (round (- fx1 fx0) 30)))))
            (add 'rect (list x -26 (+ x 5) 0 2.5) (list (funcall c :wood) 1.0))
            (add 'rect (list (+ x 3) -26 (+ x 5) 0 0) (list (funcall c :ink) 0.15)))))
      ;; Hour marks.
      (dolist (h (number-sequence tadidy-day-start tadidy-day-end))
        (let ((x (funcall hour-x h)))
          (add 'rect (list (- x 0.75) 26 (+ x 0.75) 32 0) (list (funcall c :cream) 0.45))))
      ;; Now: a thin line from the sun to the ground.
      (when now-x
        (add 'line (list now-x -530 now-x 0 1.5) (list (funcall c :line) 0.22)))
      ;; Platforms of wood with a light top and a dark underside, and ladders.
      (pcase-dolist (`(,x ,y ,w) (plist-get layout :platforms))
        (add 'rect (list x y (+ x w) (+ y 15) 4) (list (funcall c :wood) 1.0))
        (add 'rect (list (+ x 2) (+ y 1) (+ x w -2) (+ y 4) 1.5) (list (funcall c :cream) 0.35))
        (add 'rect (list (+ x 1) (+ y 10) (+ x w -1) (+ y 15) 2.5) (list (funcall c :ink) 0.25)))
      (pcase-dolist (`(,x ,top ,bottom) (plist-get layout :ladders))
        (dolist (rx (list x (+ x 14)))
          (add 'rect (list rx (+ top 10) (+ rx 4) bottom 2) (list (funcall c :wood) 1.0)))
        (dolist (y (number-sequence (+ top 28) (- bottom 6) 22))
          (add 'rect (list (+ x 1) y (+ x 17) (+ y 3.5) 1.5) (list (funcall c :wood) 1.0))))
      ;; The clouds of the floating entries: a shadow, three puffs and a base.
      (dolist (it items)
        (when (plist-get it :floating)
          (let* ((w (+ (plist-get it :w) (* 2 tadidy--room)))
                 (cx (+ (plist-get it :x) (/ (plist-get it :w) 2.0)))
                 (b (+ (plist-get it :y) (plist-get it :h)))
                 (fill (list (funcall c :float) 1.0)))
            (add 'rect (list (+ (- cx (/ w 2.0)) 4) (+ b 1) (- (+ cx (/ w 2.0)) 4) (+ b 23) 11)
                 (list (funcall c :slate) (if dark 0.5 0.3)))
            (add 'ellipse (list (- cx (* 0.3 w)) (- b 3) 15 15) fill)
            (add 'ellipse (list (- cx (* 0.04 w)) (- b 10) 20 20) fill)
            (add 'ellipse (list (+ cx (* 0.26 w)) (- b 4) 16 16) fill)
            (add 'rect (list (- cx (/ w 2.0)) (- b 7) (+ cx (/ w 2.0)) (+ b 17) 12) fill))))
      ;; A soft shadow below each entry.
      (dolist (it items)
        (let* ((cx (+ (plist-get it :x) (/ (plist-get it :w) 2.0)))
               (b (+ (plist-get it :y) (plist-get it :h)))
               (rx (* 0.55 (plist-get it :w))))
          (add 'ellipse (list cx b rx (max 3.0 (/ rx 5.0)))
               (list 'radial cx b rx (funcall c :ink) 0.4 (funcall c :ink) 0.0))))
      ;; Gray past: the decor only, so the entries keep the colors of their state.
      (when clock
        (add 'rect (list -1e6 -1e6 (or now-x 1e6) 1e6 0) '(#x808080 0.38) 1.0 'back 'saturation))
      ;; Sun (moon at night) and the time of now.
      (when now-x
        (add 'rect (list (- now-x 22) 24 (+ now-x 22) 41 8.5) (list (funcall c :gold) 1.0))
        (add 'ellipse (list now-x -560 90 90)
             (list 'radial now-x -560 90 (funcall c :gold) 0.45 (funcall c :gold) 0.0) 1.0 'front)
        (add 'ellipse (list now-x -560 17 17) (list (funcall c :sun) 1.0) 1.0 'front)
        (add 'ellipse (list (- now-x 5) -565 6 6) (list (funcall c :cream) 0.45) 1.0 'front)))
    ;; Entries and their badges.
    (dolist (it items)
      (let* ((id (format "e%d" (setq i (1+ i))))
             (late (and (numberp clock) (tadidy--late-p it clock)))
             (badges (delq nil (list (and (plist-get it :done) 'badge-done)
                                     (and late 'badge-late)
                                     (and (eq (plist-get it :priority) ?A)
                                          (not (plist-get it :done))
                                          'badge-priority))))
             (bw (car (alist-get 'badge tadidy--asset-size)))
             (k -1))
        (push (list :id id :kind 'image
                    :x (plist-get it :x) :y (plist-get it :y)
                    :w (plist-get it :w) :h (plist-get it :h)
                    :title (or (plist-get it :label) "")
                    :image (tadidy-asset-file (plist-get it :asset) dark)
                    :data (list :entry it :late late))
              nodes)
        (dolist (badge badges)
          (push (list :id (format "%s-%s" id badge) :kind 'image
                      :x (- (+ (plist-get it :x) (plist-get it :w)) (* 0.7 bw) (* (setq k (1+ k)) (+ bw 2)))
                      :y (- (plist-get it :y) 4) :w bw :h bw :title ""
                      :image (tadidy-asset-file badge dark)
                      :data (list :of id))
                nodes))))
    ;; Hour labels below the ground, and the time of now.
    (dolist (h (number-sequence tadidy-day-start tadidy-day-end))
      (let ((text (format "%d h" h)))
        (push (tadidy--text-node (format "h%d" h) (- (funcall hour-x h) (* 2.7 (length text))) 44
                                 (format "<span size=\"8pt\" foreground=\"#%06x\" alpha=\"55%%\">%s</span>"
                                         (funcall c :cream) text))
              nodes)))
    (when now-x
      (push (tadidy--text-node "now" (- now-x 14) 25
                               (format "<span size=\"8pt\" weight=\"bold\" foreground=\"#%06x\">%s</span>"
                                       (tadidy--color :ink) (tadidy--hhmm clock)))
            nodes))
    (list :nodes (nreverse nodes)
          :backdrop (list (list -1e6 -1e6 1e6 0 sky sky))
          :decor (nreverse decor)
          :hud (list (list (tadidy--date-text date) 0.5 20 'center 15 (funcall c :hud))))))

;;;; Game

(defvar tadidy--need-graphic t
  "Non-nil means that `tadidy' refuses a frame that is not graphic.
The tests set it to nil.")

(defconst tadidy--buffer "*tadidy*" "Name of the game buffer.")

(defconst tadidy--entry-buffer "*tadidy-entrée*"
  "Name of the indirect buffer that shows one Org entry.")

(defconst tadidy--walk-speed 550.0 "Walk speed of the player in world units per second.")
(defconst tadidy--jump-time 0.35 "Duration of a jump in seconds.")
(defconst tadidy--jump-height 40 "Height of a jump above the higher surface.")
(defconst tadidy--jump-run 60 "Horizontal length of a jump in world units.")
(defconst tadidy--step-time 0.12 "Time in seconds of one walk image of the player.")

(defvar-local tadidy--date nil "Date (MONTH DAY YEAR) of the game buffer.")
(defvar-local tadidy--nodes nil
  "Hash table from node ID to the node plist of `tadidy-scene'.")
(defvar-local tadidy--at nil
  "ID of the item where the player is or walks to, or nil at the start.")
(defvar-local tadidy--side -1
  "Side of the item `tadidy--at' where the player stands: -1 left, 1 right.")
(defvar-local tadidy--show-timer nil "Timer that shows an entry after a click, or nil.")

(defvar tadidy--quiet nil
  "Non-nil while Tadidy selects an item itself.
Then the selection hook does not walk and does not open the entry.")

(defvar-keymap tadidy-mode-map
  "<right>" #'tadidy-next
  "C-f" #'tadidy-next
  "<left>" #'tadidy-previous
  "C-b" #'tadidy-previous
  "t" #'tadidy-done
  "g" #'tadidy-refresh
  "f" #'tadidy-next-day
  "b" #'tadidy-previous-day
  "." #'tadidy-today
  "j" #'tadidy-goto-date
  "?" #'describe-mode
  "q" #'quit-window
  "<double-mouse-1>" #'tadidy-mouse-open)

;; The edit commands of rary change the board only, not Org.  A remap
;; is not recursive, so the remaps of rary-mode-map need a remap too.
(dolist (command '(rary-new-node rary-delete-selection rary-rename rary-set-color rary-link
                   rary-edit-edge-label rary-layout rary-duplicate rary-copy rary-cut
                   rary-paste rary-undo rary-redo rary-nudge
                   kill-ring-save kill-region yank undo undo-redo))
  (keymap-set tadidy-mode-map (format "<remap> <%s>" command) #'tadidy-refuse-edit))

(defun tadidy--dark-p ()
  "Return non-nil when the frame has a dark background."
  (eq (frame-parameter nil 'background-mode) 'dark))

(defun tadidy--theme ()
  "Return the theme of `rary-theme' with `tadidy-font' and a gold selection.
This is the value of `rary-theme-function' in the game buffer."
  (let ((theme (copy-sequence (rary-theme))))
    (aset theme 6 (tadidy--color :gold))
    (aset theme 7 tadidy-font)
    theme))

(defun tadidy--item (id)
  "Return the item of node ID (an entry of `tadidy-layout'), or nil."
  (plist-get (plist-get (gethash id tadidy--nodes) :data) :entry))

(defun tadidy--selected ()
  "Return the ID of the single selected item, or nil."
  (pcase (rary-selected-nodes)
    (`(,id) (and (tadidy--item id) id))))

(defun tadidy--selected-or-error ()
  "Return the ID of the single selected item, or signal a `user-error'."
  (or (tadidy--selected) (user-error "Choisissez d'abord une entrée")))

(defun tadidy--hhmm (minutes)
  "Return MINUTES after midnight as \"HH:MM\"."
  (format "%02d:%02d" (/ minutes 60) (% minutes 60)))

(defun tadidy--when (item)
  "Return the time range of ITEM as text, or nil without a start."
  (when-let* ((start (plist-get item :start)))
    (concat (tadidy--hhmm start)
            (and (plist-get item :end) (concat "-" (tadidy--hhmm (plist-get item :end)))))))

(defun tadidy--describe (item)
  "Return the time range and the full title of ITEM, for the echo area."
  (string-join (delq nil (list (tadidy--when item) (plist-get item :title))) " "))

(defun tadidy--key (command)
  "Return the shortest keyboard key of COMMAND in `tadidy-mode-map', as text.
The arrow keys show as arrows."
  (car (sort (mapcar (lambda (key)
                       (string-replace "<left>" "←"
                                       (string-replace "<right>" "→" (key-description key))))
                     (seq-remove (lambda (key) (mouse-event-p (aref key 0)))
                                 (where-is-internal command tadidy-mode-map)))
             :key #'length)))

(defun tadidy--help-line ()
  "Return the help line of the HUD, made from the keys of `tadidy-mode-map'."
  (format "%s marcher · %s ouvrir · %s fait · %s/%s jour · %s aide"
          (tadidy--key 'tadidy-next) (tadidy--key 'rary-activate) (tadidy--key 'tadidy-done)
          (tadidy--key 'tadidy-next-day) (tadidy--key 'tadidy-previous-day)
          (tadidy--key 'describe-mode)))

(defun tadidy--now ()
  "Return (TODAY . MINUTES) for `tadidy-scene': the date and time of now."
  (let ((time (decode-time)))
    (cons (calendar-current-date) (+ (* 60 (decoded-time-hour time)) (decoded-time-minute time)))))

;;;;; Scene in the board

(defun tadidy--spot (id side)
  "Return the top left (X . Y) of the player beside item ID.
SIDE -1 is left of the item, 1 is right of it.  There are
`tadidy--gap' units between the player and the item, and the feet of
the player are on the bottom of the item."
  (let ((item (tadidy--item id))
        (size (alist-get 'player tadidy--asset-size)))
    (cons (if (< side 0)
              (- (plist-get item :x) tadidy--gap (car size))
            (+ (plist-get item :x) (plist-get item :w) tadidy--gap))
          (- (+ (plist-get item :y) (plist-get item :h)) (cdr size)))))

(defun tadidy--build ()
  "Read the day of the buffer and draw its scene again.
Keep the selected item and the player position when their entry
is still in the day."
  (let* ((marker (lambda (id) (and id (tadidy--item id) (plist-get (tadidy--item id) :marker))))
         (selected (funcall marker (tadidy--selected)))
         (at (funcall marker tadidy--at))
         (dark (tadidy--dark-p))
         (layout (tadidy-layout (tadidy-day-entries tadidy--date)))
         (scene (tadidy-scene layout tadidy--date dark (tadidy--now)))
         (size (alist-get 'player tadidy--asset-size))
         (find (lambda (m)
                 (and m (seq-some (lambda (n)
                                    (and (equal m (plist-get (plist-get (plist-get n :data) :entry)
                                                             :marker))
                                         (plist-get n :id)))
                                  (plist-get scene :nodes))))))
    (rary-stop-animation 'tadidy-walk)
    (rary-hide-popover)
    (rary-clear)
    (clrhash tadidy--nodes)
    (rary-set-backdrop (plist-get scene :backdrop))
    (rary-set-decor (plist-get scene :decor))
    (rary-set-hud (append (plist-get scene :hud)
                          ;; At the top: rary draws an outline in the
                          ;; background color, and it is not readable on the ground.
                          (list (list (tadidy--help-line) 0.5 50 'center 10
                                      (tadidy--color :muted dark)))))
    (dolist (n (plist-get scene :nodes))
      (puthash (plist-get n :id) n tadidy--nodes)
      (apply #'rary-add-node n))
    (setq tadidy--at (funcall find at))
    (let ((spot (if tadidy--at
                    (tadidy--spot tadidy--at tadidy--side)
                  (cons (- (plist-get layout :x0) (car size) tadidy--gap) (- (cdr size))))))
      (rary-add-node :id "player" :kind 'image :image (tadidy-asset-file 'player dark)
                     :x (car spot) :y (cdr spot) :w (car size) :h (cdr size) :title ""
                     :flip (and tadidy--at (> tadidy--side 0))))
    (rary-raise-node "player")
    (when-let* ((id (funcall find selected)))
      (let ((tadidy--quiet t))
        (rary-select (list id))))
    (tadidy--hover (rary-hovered) nil nil)))

(defun tadidy--window-size (&optional zoom)
  "Return the size (W . H) of the board window in world units at ZOOM, or nil.
ZOOM defaults to the zoom of the view."
  (when-let* ((win (get-buffer-window nil t)))
    (let ((z (or zoom (nth 2 (rary-view)))))
      (cons (/ (window-body-width win t) z) (/ (window-body-height win t) z)))))

(defun tadidy--start-view ()
  "Show the start of the day to `tadidy-view-end' in the full width of
the window, with the ground at 80% of the height.  The start of the
day has the player and the routines.  A margin of 60 units on the left
and half an hour on the right stays free."
  (when-let* ((win (get-buffer-window nil t)))
    (let* ((x0 (- (tadidy-time-x (* 60 tadidy-day-start)) tadidy-routine-zone 60))
           (x1 (tadidy-time-x (+ (* 60 tadidy-view-end) 30)))
           (zoom (/ (window-body-width win t) (float (max 1 (- x1 x0))))))
      (rary-set-view x0 (- (* 0.8 (cdr (tadidy--window-size zoom)))) zoom))))

(defun tadidy--follow (surface &optional goal)
  "Move the view to keep the player in sight.  Keep the zoom.
The player center stays from 20% to 60% of the width.  GOAL is the x
of the center of the player at the end of its walk, or nil: then the
view moves only in the direction of the walk, or to show GOAL.  When
SURFACE, the y of the feet of the player, is out of 30% to 85% of the
height, put it at 80%."
  (when-let* ((size (tadidy--window-size)))
    (pcase-let* ((`(,vx ,vy ,zoom) (rary-view))
                 (`(,w . ,h) size)
                 (p (rary-node "player"))
                 (cx (+ (rary-node-x p) (/ (rary-node-w p) 2.0)))
                 (lo (max cx (or goal cx)))
                 (hi (min cx (or goal cx)))
                 (x (cond ((< lo (+ vx (* 0.2 w))) (- lo (* 0.2 w)))
                          ((> hi (+ vx (* 0.6 w))) (- hi (* 0.6 w)))
                          (t vx)))
                 (y (if (<= 0.3 (/ (- surface vy) h) 0.85) vy (- surface (* 0.8 h)))))
      (unless (and (= x vx) (= y vy))
        (rary-set-view x y zoom)))))

;;;;; Walk

(defun tadidy--ease (u)
  "Return the ease-in-out value of U, from 0 to 1."
  (* u u (- 3 (* 2 u))))

(defun tadidy--arrive (id)
  "Select item ID and show its time and title in the echo area."
  (let ((tadidy--quiet t))
    (rary-select (list id)))
  (message "%s" (tadidy--describe (tadidy--item id))))

(defun tadidy--walk (id)
  "Walk the player to item ID, then select it.
The player stops beside the item, on the side where it comes from,
and looks at the item.  It walks on its surface, then jumps when the
item is on a different surface.  The walk replaces a walk that runs
and starts from the current position."
  (let* ((p (rary-node "player"))
         (ph (rary-node-h p))
         (ax (rary-node-x p))
         (ay (+ (rary-node-y p) ph))
         (item (tadidy--item id))
         (side (if (<= (+ ax (/ (rary-node-w p) 2.0))
                       (+ (plist-get item :x) (/ (plist-get item :w) 2.0)))
                   -1 1))
         (spot (tadidy--spot id side))
         (bx (car spot))
         (by (+ (cdr spot) ph))
         (dir (if (< bx ax) -1 1))
         (jump (/= ay by))
         ;; JX: the x where the jump starts.
         (jx (if jump (- bx (* dir (min tadidy--jump-run (abs (- bx ax))))) bx))
         (tw (/ (abs (- jx ax)) tadidy--walk-speed))
         (tj (if jump tadidy--jump-time 0))
         ;; The parabola y = AY + B u + A u^2 goes from AY to BY with
         ;; its top at TOP, for u from 0 to 1.
         (top (- (min ay by) tadidy--jump-height))
         (b (* -2 (+ (- ay top) (sqrt (* (- ay top) (- by top))))))
         (a (- by ay b))
         (dark (tadidy--dark-p))
         (rest (tadidy-asset-file 'player dark))
         (steps (list (tadidy-asset-file 'player-walk1 dark) (tadidy-asset-file 'player-walk2 dark)))
         (image rest)
         (start (float-time)))
    (setq tadidy--at id
          tadidy--side side)
    (unless (= ax bx)
      (rary-update-node "player" :flip (< dir 0)))
    (rary-run-animation
     'tadidy-walk
     (lambda (now)
       (let* ((s (and now (- now start)))
              (u (and s (cond ((< s tw) (tadidy--ease (/ s tw)))
                              ((< s (+ tw tj)) (/ (- s tw) tj)))))
              (next (if u (nth (mod (floor s tadidy--step-time) 2) steps) rest)))
         (unless (equal next image)
           (setq image next)
           (rary-update-node "player" :image next))
         (when now
           (cond ((< s tw) (rary-move-node "player" (+ ax (* u (- jx ax))) (- ay ph)))
                 (u (rary-move-node "player" (+ jx (* u (- bx jx))) (- (+ ay (* b u) (* a u u)) ph)))
                 (t (rary-move-node "player" bx (- by ph))
                    (rary-update-node "player" :flip (> side 0))))
           (tadidy--follow (if (< s tw) ay by) (+ bx (/ (rary-node-w p) 2.0)))
           (or u (progn (tadidy--arrive id) nil))))))))

(defun tadidy--step (dir)
  "Walk to the next item in direction DIR, 1 or -1, by center x."
  (let* ((cx (lambda (id) (let ((it (tadidy--item id)))
                            (+ (plist-get it :x) (/ (plist-get it :w) 2.0)))))
         (ids (sort (seq-filter #'tadidy--item (hash-table-keys tadidy--nodes))
                    :key (lambda (id) (list (funcall cx id) id))))
         (pos (seq-position ids tadidy--at))
         (p (rary-node "player"))
         (px (+ (rary-node-x p) (/ (rary-node-w p) 2.0)))
         (target (cond (pos (and (>= (+ pos dir) 0) (nth (+ pos dir) ids)))
                       ((> dir 0) (seq-find (lambda (id) (> (funcall cx id) px)) ids))
                       (t (seq-find (lambda (id) (< (funcall cx id) px)) (reverse ids))))))
    (if target
        (tadidy--walk target)
      (message (if (> dir 0) "Aucune entrée plus loin" "Aucune entrée avant")))))

(defun tadidy-next ()
  "Walk to the next entry of the day."
  (interactive)
  (tadidy--step 1))

(defun tadidy-previous ()
  "Walk to the previous entry of the day."
  (interactive)
  (tadidy--step -1))

;;;;; Pointer

(defun tadidy--item-id (id)
  "Return the item ID for node ID, or nil when node ID is not an item.
The player gives the item `tadidy--at' where it stands.  A badge
gives the item of its entry."
  (cond ((equal id "player") tadidy--at)
        ((tadidy--item id) id)
        (t (plist-get (plist-get (gethash id tadidy--nodes) :data) :of))))

(defun tadidy--selection-changed ()
  "Keep only items in the selection.
After a click on one item, walk to it and show its entry."
  (let* ((ids (rary-selected-nodes))
         (items (delete-dups (delq nil (mapcar #'tadidy--item-id ids)))))
    (cond ((not (equal items ids)) (rary-select items))
          ((and (= (length ids) 1) (not tadidy--quiet)
                (eq (event-basic-type last-input-event) 'mouse-1))
           (tadidy--walk (car ids))
           (tadidy--show-soon (car ids))))))

(defun tadidy--show-soon (id)
  "Show the entry of item ID after the time of a double click.
A new window under the pointer would take the second click of a
double click."
  (when (timerp tadidy--show-timer)
    (cancel-timer tadidy--show-timer))
  (let ((buf (current-buffer)))
    (setq tadidy--show-timer
          (run-with-timer (if (numberp double-click-time) (/ double-click-time 1000.0) 0) nil
                          (lambda ()
                            (when (buffer-live-p buf)
                              (with-current-buffer buf
                                (setq tadidy--show-timer nil)
                                (when (tadidy--item id)
                                  (tadidy--show id nil)))))))))

(defun tadidy--activate (id)
  "Show the entry of item ID and select its window.
This is in `rary-node-activate-functions'."
  (when (timerp tadidy--show-timer)
    (cancel-timer tadidy--show-timer)
    (setq tadidy--show-timer nil))
  (when (tadidy--item id)
    (tadidy--show id t)))

(defun tadidy-mouse-open ()
  "Show the entry of the selected item.  On the background, do nothing.
The first click of a double click selects the item."
  (interactive)
  (rary-activate))

(defun tadidy--popover (id)
  "Show the popover of item ID: its full title, time, place and buttons."
  (let* ((node (gethash id tadidy--nodes))
         (item (tadidy--item id))
         (dark (tadidy--dark-p))
         (done (plist-get item :done)))
    (rary-show-popover
     id (plist-get item :title)
     (string-join (delq nil (list (or (tadidy--when item) "sans heure")
                                  (plist-get item :location) (plist-get item :person)))
                  " · ")
     (tadidy--color (cond (done :done)
                          ((or (eq (plist-get item :asset) 'monster)
                               (plist-get (plist-get node :data) :late))
                           :coral)
                          ((eq (plist-get item :priority) ?A) :gold)
                          (t :slate))
                    dark)
     (append (unless done (list (cons 'done (tadidy-asset-file 'icon-done dark))))
             (list (cons 'reschedule (tadidy-asset-file 'icon-reschedule dark))
                   (cons 'open (tadidy-asset-file 'icon-open dark)))))))

(defun tadidy--hover (hit _px _py)
  "Show the popover of the item under the pointer.
HIT is the element under the pointer, as `rary-hit' returns it.  The
player and the badges give their item.  The popover stays while the
pointer is on it, and goes away on the rest of the board."
  (pcase hit
    (`(popover . ,_) nil)
    (_ (let ((id (and (eq (car hit) 'node) (tadidy--item-id (cadr hit)))))
         (cond ((not id) (rary-hide-popover))
               ((not (equal id (rary-popover))) (tadidy--popover id)))))))

(defun tadidy--popover-click (id key)
  "Run the button KEY of the popover of item ID.
This is in `rary-popover-functions'."
  (when (tadidy--item id)
    (pcase key
      ('done (tadidy--done id))
      ('reschedule (tadidy--reschedule id))
      ('open (tadidy--show id t)))))

(defun tadidy--drop (ids)
  "Put the nodes IDS back to their place after a drag."
  (dolist (id ids)
    (when-let* ((n (gethash id tadidy--nodes)))
      (rary-move-node id (plist-get n :x) (plist-get n :y)))))

(defun tadidy--raise-player ()
  "Put the player above all nodes.  A click raises the clicked node."
  (when-let* ((p (rary-node "player")))
    (unless (eq p (car (last (rary-nodes))))
      (rary-raise-node "player"))))

(defun tadidy--menu (_menu hit _x _y)
  "Return the context menu of HIT in place of the menu of rary.
HIT on a node or on its popover gives the menu of the item.  This is
in `rary-context-menu-functions'."
  (let* ((map (make-sparse-keymap))
         (id (and (memq (car hit) '(node popover)) (tadidy--item-id (cadr hit))))
         (item (and id (tadidy--item id))))
    (if item
        (progn
          (define-key-after map [open]
            `(menu-item "Ouvrir" ,(lambda () (interactive) (tadidy--show id t))
                        :keys "\\[rary-activate]"))
          (define-key-after map [done]
            `(menu-item "Fait" ,(lambda () (interactive) (tadidy--done id))
                        :enable ,(not (plist-get item :done)) :keys "\\[tadidy-done]"))
          (define-key-after map [sep] '(menu-item "--"))
          (define-key-after map [copy]
            `(menu-item "Copier le titre"
                        ,(lambda () (interactive) (kill-new (plist-get item :title))))))
      (define-key-after map [refresh] '(menu-item "Actualiser" tadidy-refresh))
      (define-key-after map [today] '(menu-item "Aujourd'hui" tadidy-today))
      (define-key-after map [goto] '(menu-item "Aller à une date…" tadidy-goto-date)))
    map))

;;;;; Verbs

(defun tadidy--show (id focus)
  "Show the subtree of item ID in a window right of the board.
Use one indirect buffer narrowed to the entry, so the Org buffer of
the user does not change.  FOCUS non-nil selects the window."
  (let* ((m (plist-get (tadidy--item id) :marker))
         (base (marker-buffer m))
         (buf (get-buffer tadidy--entry-buffer))
         (win (and buf (get-buffer-window buf))))
    (unless (and buf (eq (buffer-base-buffer buf) base))
      (when buf
        (kill-buffer buf))
      (setq buf (make-indirect-buffer base tadidy--entry-buffer t)))
    (with-current-buffer buf
      (widen)
      (goto-char m)
      (org-narrow-to-subtree)
      (org-fold-show-subtree))
    (setq win (if (window-live-p win)
                  (progn (set-window-buffer win buf) win)
                (display-buffer buf `(display-buffer-in-direction
                                      (window . ,(get-buffer-window nil t))
                                      (direction . right) (window-width . 0.4)))))
    (when win
      (set-window-point win (with-current-buffer buf (point-min)))
      ;; The board window is narrower now: keep the player in sight.
      (let ((p (rary-node "player")))
        (tadidy--follow (+ (rary-node-y p) (rary-node-h p))))
      (when focus
        (select-window win)))
    win))

(defun tadidy-open-entry (&optional focus)
  "Show the Org entry of the selected item in a window on the right.
Interactively, or when FOCUS is non-nil, select that window."
  (interactive (list t))
  (tadidy--show (tadidy--selected-or-error) focus))

(defun tadidy--change (id fn)
  "Call FN at the entry of item ID, save, and draw the day again.
Save the Org buffer only when it had no changes before."
  (let* ((m (plist-get (tadidy--item id) :marker))
         (buf (marker-buffer m))
         (modified (buffer-modified-p buf)))
    (org-with-point-at m
      (funcall fn))
    (unless modified
      (with-current-buffer buf
        (save-buffer)))
    (tadidy--build)))

(defun tadidy--done (id)
  "Mark the entry of item ID as done with `org-todo'."
  (tadidy--change id (lambda () (org-todo 'done)))
  (message "Fait. Dans Org : %s" (substitute-command-keys "\\<org-mode-map>\\[org-todo]")))

(defun tadidy--reschedule (id)
  "Read a date with `org-read-date' and schedule the entry of item ID to it."
  (tadidy--change id (lambda () (org-schedule nil)))
  (message "Replanifié. Dans Org : %s"
           (substitute-command-keys "\\<org-mode-map>\\[org-schedule]")))

(defun tadidy-done ()
  "Mark the entry of the selected item as done with `org-todo'.
Save the Org buffer when it had no changes before.  A habit gets its
next date, as in Org."
  (interactive)
  (tadidy--done (tadidy--selected-or-error)))

(defun tadidy-refresh ()
  "Read the day from Org again and draw it."
  (interactive)
  (tadidy--build))

(defun tadidy-goto (date)
  "Show DATE (MONTH DAY YEAR).  The player starts at the start of the day."
  (setq tadidy--date date
        tadidy--at nil)
  (rary-select nil)
  (tadidy--build)
  (tadidy--start-view))

(defun tadidy-next-day ()
  "Show the next day."
  (interactive)
  (tadidy-goto (calendar-gregorian-from-absolute
                (1+ (calendar-absolute-from-gregorian tadidy--date)))))

(defun tadidy-previous-day ()
  "Show the previous day."
  (interactive)
  (tadidy-goto (calendar-gregorian-from-absolute
                (1- (calendar-absolute-from-gregorian tadidy--date)))))

(defun tadidy-today ()
  "Show today."
  (interactive)
  (tadidy-goto (calendar-current-date)))

(defun tadidy-goto-date ()
  "Read a date with `org-read-date' and show it."
  (interactive)
  (pcase-let ((`(,_ ,_ ,_ ,day ,month ,year) (decode-time (org-read-date nil t))))
    (tadidy-goto (list month day year))))

(defun tadidy-refuse-edit ()
  "Refuse an edit command of rary.  Tadidy changes Org only with its verbs."
  (interactive)
  (message "Tadidy modifie Org par ses verbes"))

;;;;; Mode

(define-derived-mode tadidy-mode rary-mode "Tadidy"
  "Major mode that shows the Org agenda of one day as a platform game.
Org is the only source of data.  Each verb runs the Org command on
the entry, then draws the day again.

Keys:
- \\`<right>' and \\`<left>' (or \\[tadidy-next] and \\[tadidy-previous]) walk to the
  next and the previous entry.
- \\[rary-activate] shows the entry of the selected item and selects its window.
- \\[tadidy-done] marks the entry as done, as `org-todo'.
- \\[tadidy-next-day] and \\[tadidy-previous-day] show the next and the previous day.  \\[tadidy-today] shows
  today, \\[tadidy-goto-date] reads a date.  \\[tadidy-refresh] reads the day again.

Mouse:
- Click an item: the player walks to it and the entry shows on the
  right.  Double click an item to select the window of the entry.
- Point at an item to see its popover: the full title, the time, the
  place, and the buttons done, reschedule and open.
- The right button opens the menu of the item or of the day.

The edit commands of rary do nothing here.

\\{tadidy-mode-map}"
  (setq-local rary-inhibit-undo t)
  (setq-local rary-theme-function #'tadidy--theme)
  (rary--send-theme)
  (setq tadidy--nodes (make-hash-table :test #'equal))
  (add-hook 'rary-selection-changed-hook #'tadidy--selection-changed nil t)
  (add-hook 'rary-node-activate-functions #'tadidy--activate nil t)
  (add-hook 'rary-hover-functions #'tadidy--hover nil t)
  (add-hook 'rary-popover-functions #'tadidy--popover-click nil t)
  (add-hook 'rary-drop-functions #'tadidy--drop nil t)
  (add-hook 'rary-context-menu-functions #'tadidy--menu nil t)
  (add-hook 'post-command-hook #'tadidy--raise-player nil t))

;;;###autoload
(defun tadidy (&optional date)
  "Show the Org agenda of DATE as a platform game.
DATE is (MONTH DAY YEAR).  The default is today.  Return the buffer."
  (interactive)
  (when (and tadidy--need-graphic (not (display-graphic-p)))
    (user-error "Tadidy demande un cadre graphique. Ici, utilisez l'agenda : %s"
                (substitute-command-keys "\\[org-agenda]")))
  (let ((buf (get-buffer-create tadidy--buffer)))
    (with-current-buffer buf
      (unless (derived-mode-p 'tadidy-mode)
        (tadidy-mode)))
    (pop-to-buffer-same-window buf)
    (with-current-buffer buf
      (tadidy-goto (or date (calendar-current-date))))
    buf))

(provide 'tadidy)
;;; tadidy.el ends here
