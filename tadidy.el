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
(require 'org-capture)
(require 'org-habit)
(require 'calendar)
(require 'rary)
(require 'rary-text)
(require 'tadidy-motion)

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
    (player 40 . 60) (badge 18 . 18))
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

(defvar tadidy--cache (make-hash-table :test #'equal)
  "Entries of one agenda file on one day, with their markers.
The key is (FILE . ABS), ABS an absolute day.  The value is (STAMP
. ENTRIES).  STAMP is (BUFFER TICK TODAY): the buffer of FILE, its
`buffer-chars-modified-tick' and `org-today' at the read, as in the
cache of the month view.  An entry is valid while its STAMP does not
change.  See `tadidy--cache-prune'.")

(defun tadidy--read-file (file abs)
  "Return the entries of FILE on the absolute day ABS.
Call it after `org-agenda-prepare-buffers'.  Each heading gives one
entry: a heading with a time wins over the same heading without time."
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
    entries))

(defun tadidy--stamp (file)
  "Return the cache stamp of FILE, or nil when no buffer visits FILE."
  (when-let* ((buf (find-buffer-visiting file)))
    (list buf (buffer-chars-modified-tick buf) (org-today))))

(defun tadidy-day-entries (date &optional files)
  "Return the agenda entries of DATE as a list of plists.
DATE is a calendar date (MONTH DAY YEAR).  FILES is a list of Org
files.  The default is the value of the function `org-agenda-files'.
Each heading gives one entry.  The entries sort by start time, then
by title.  Entries without start time come last.  Today shows all
habits, also a habit done today.  A file that did not change since
the last read of DATE comes from `tadidy--cache': Org does not read
it again."
  (let* ((files (or files (org-agenda-files)))
         (abs (calendar-absolute-from-gregorian date))
         (hits (mapcar (lambda (file)
                         (let ((hit (gethash (cons file abs) tadidy--cache)))
                           (and hit (equal (car hit) (tadidy--stamp file)) hit)))
                       files)))
    (unless (cl-every #'identity hits)
      (let ((org-habit-show-all-today t)
            ;; Keep the global agenda state and markers clean.
            (org-agenda-buffer nil)
            (org-agenda-markers nil))
        (org-compile-prefix-format 'agenda)
        (org-agenda-prepare-buffers files)
        (unwind-protect
            (setq hits (cl-mapcar (lambda (file hit)
                                    (or hit
                                        (puthash (cons file abs)
                                                 (cons (tadidy--stamp file) (tadidy--read-file file abs))
                                                 tadidy--cache)))
                                  files hits))
          (org-agenda-reset-markers))))
    (sort (mapcan (lambda (hit) (copy-sequence (cdr hit))) hits)
          :key (lambda (e) (list (or (plist-get e :start) most-positive-fixnum)
                                 (plist-get e :title))))))

(defun tadidy--cache-prune (lo hi)
  "Forget the cached days out of the absolute days LO to HI.
This keeps the markers of the cache few."
  (maphash (lambda (key _) (unless (<= lo (cdr key) hi) (remhash key tadidy--cache)))
           tadidy--cache))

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
           :label #xfff7ea :label-line #x5a3a28
           ;; Opacities.
           :haze-a 0.8 :cloud-a 0.75 :far-a 0.22 :mid-a 0.55 :veil-a 0.12
           :dirt-a0 0.12 :dirt-a1 0.5)
    (dark :cream #xece4d4 :sky #x27314f :dawn #x4b3d5f :dusk #x563f69
          :leaf #x3e6a55 :forest #x24433a :wood #x8a5a40 :slate #x5c78a8
          :ink #x12121f :coral #xe8705e :gold #xf3b847 :done #x4fa374
          :hud #xece4d4 :muted #xa7a4bd :cloud #x5c78a8 :haze #x5c78a8
          :veil #x12121f :sun #xece4d4 :line #xece4d4 :float #x4a5577
          :label #xece4d4 :label-line #x2e1d14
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

(defun tadidy--caption (id x y h markup)
  "Return a node plist for a caption node ID with MARKUP.
The text is centered on world X, in the box from Y to Y + H.  The
pointer, the selection and TAB skip a caption."
  (list :id id :kind 'caption :x (- x 40) :y y :w 80 :h h
        :title "" :text markup :format 'tadidy-markup))

(defconst tadidy--pass-count 8
  "Number of decor passes.
The decor of the road draws pass by pass: in each pass, the items of
`tadidy--far-decor' first, then the items of each day from left to
right.  So a day never hides the hills or the ground of the next day.")

(defconst tadidy--hills
  '((0.5 210 1.3 (62 230 1.0) (30 97 2.0))
    (0.75 96 4.1 (26 150 0.5) (12 61 1.3))
    (1.0 30 2.6 (13 210 2.0) (7 97 0.0)))
  "The far, the middle and the near hill: (PARALLAX BASE PHASE TERM...).
See `tadidy--ridge' for BASE, PHASE and the terms.  The phase does not
change from one day to the next: the hills of two days join.")

(defun tadidy--day-hue (key degrees abs dark)
  "Return the color KEY of the theme DARK, with its hue turned for the day ABS.
ABS is an absolute day.  Each day of the week turns the hue by
DEGREES for each day from Wednesday."
  (tadidy--hue (tadidy--color key dark) (* degrees (- (mod abs 7) 3))))

(defun tadidy--hill-path (a b shift hill)
  "Return the coordinates of the polygon of HILL from X A to X B.
The ridge at X is the ridge of HILL at X + SHIFT: SHIFT puts X in the
absolute coordinates of the hill.  The polygon goes down to y = 300."
  (append (mapcan (lambda (i)
                    (let ((x (+ a (* i (/ (- b a) 39.0)))))
                      (list x (tadidy--ridge (+ x shift) hill))))
                  (number-sequence 0 39))
          (list b 300 a 300)))

(defun tadidy--blend (x0 x1 color0 color1 alpha)
  "Return a fill from COLOR0 at X X0 to COLOR1 at X X1, with ALPHA."
  (list 'linear x0 0 x1 0 color0 alpha color1 alpha))

(defun tadidy-scene (layout date &optional dark now prefix)
  "Return the scene of LAYOUT as data, without side effects.
LAYOUT is a value of `tadidy-layout'.  DATE is (MONTH DAY YEAR).
DARK non-nil gives the colors of the dark theme.  NOW is (TODAY
. MINUTES): the current date and the minutes after midnight, or nil.
The current day has a sun, a \"now\" line, and a gray past.  A past
day is all gray.  PREFIX, a string, starts the ID of each node.

The value is (:nodes NODES :backdrop RECTS :decor ITEMS :passes
PASSES :hud HUD).  NODES is a list of node plists for
`rary-add-nodes'.  An item node has :data (:entry ITEM :late LATE).
A badge node has :data (:of ID), with ID the node of its item.  RECTS
are for `rary-set-backdrop', HUD for `rary-set-hud'.  PASSES is a
vector of `tadidy--pass-count' lists of decor items of the day, for
`tadidy--window-decor'.  ITEMS is all the PASSES in one list, for
`rary-set-decor'.  The decor covers the x range of the day only, and
`tadidy--far-decor' gives the rest of the landscape.  The decor is the
same for the same date and the same position in the world.  The hills
and the grass of two days join: their colors go from one day to the
next."
  (let* ((c (lambda (key) (tadidy--color key dark)))
         (abs (calendar-absolute-from-gregorian date))
         (today (and now (calendar-absolute-from-gregorian (car now))))
         ;; CLOCK: the minutes of now on the current day, `past' for a past day.
         (clock (and today (cond ((= abs today) (cdr now)) ((< abs today) 'past))))
         (rand (tadidy--random abs))
         (between (lambda (a b) (+ a (* (- b a) (funcall rand)))))
         (forest (tadidy--day-hue :forest 7 abs dark))
         (sky (tadidy--day-hue :sky 4 abs dark))
         (w (tadidy--day-width))
         (x0 (plist-get layout :x0))
         (x1 (+ x0 w))
         (xc (+ x0 (/ w 2.0)))
         (day (floor x0 w))
         (prefix (or prefix ""))
         ;; The absolute x of a point is x + SHIFT: the decor stays with the date.
         (shift (- (* abs w) x0))
         (items (plist-get layout :items))
         (hour-x (lambda (h) (tadidy-time-x (round (* 60 h)) day)))
         (now-x (and (numberp clock) (tadidy-time-x clock day)))
         (near (cdr (nth 2 tadidy--hills)))
         ;; Ranges (X0 . X1) where a tree must not stand: behind an entry.
         (busy (append (mapcar (lambda (it) (cons (- (plist-get it :x) 30)
                                                  (+ (plist-get it :x) (plist-get it :w) 30)))
                               (seq-remove (lambda (it) (plist-get it :floating)) items))
                       (mapcar (pcase-lambda (`(,x ,_ ,w)) (cons (- x 15) (+ x w 15)))
                               (plist-get layout :platforms))))
         (passes (make-vector tadidy--pass-count nil))
         (i -1)
         nodes)
    (cl-flet ((add (pass kind coords fill &optional (layer 'back) (op 'over))
                (push (list layer kind coords fill 1.0 op) (aref passes pass)))
              ;; The two halves of the day: from the center of the day
              ;; before to the center of this day, then to the center of
              ;; the next day.  Each half has a fill from the color of one
              ;; day to the color of the other.
              (halves (fn)
                (funcall fn x0 xc (- xc w) xc (1- abs) abs)
                (funcall fn xc x1 xc (+ xc w) abs (1+ abs))))
      ;; Pass 0, sky: dawn at the start of the day, dusk at its end.  At
      ;; night the dusk goes to the dawn of the next day.
      (add 0 'rect (list x0 -1e6 x1 0 0)
           (list 'linear (funcall hour-x 7) 0 (funcall hour-x 10.5) 0
                 (funcall c :dawn) 1.0 (funcall c :dawn) 0.0))
      (add 0 'rect (list x0 -1e6 x1 0 0)
           (list 'linear (funcall hour-x 19) 0 (funcall hour-x 15.5) 0
                 (funcall c :dusk) 1.0 (funcall c :dusk) 0.0))
      (add 0 'rect (list (funcall hour-x 21) -1e6 x1 0 0)
           (list 'linear (funcall hour-x 21) 0 x1 0 (funcall c :dawn) 0.0 (funcall c :dawn) 1.0))
      ;; Pass 2: the near hill, with trees that never stand behind an entry.
      (halves (lambda (a b g0 g1 d0 d1)
                (add 2 'path (tadidy--hill-path a b shift near)
                     (tadidy--blend g0 g1 (tadidy--day-hue :leaf 7 d0 dark)
                                    (tadidy--day-hue :leaf 7 d1 dark) 1.0))))
      (let ((x (+ x0 (funcall between 0 200))))
        (while (< x x1)
          (let* ((k (funcall between 0.85 1.05))
                 (y (+ (tadidy--ridge (+ x shift) near) 6)))
            (unless (seq-some (lambda (r) (< (car r) x (cdr r))) busy)
              (add 2 'rect (list (- x (* 1.8 k)) (- y (* 14 k)) (+ x (* 1.8 k)) (+ y k) (* 1.5 k))
                   (list (funcall c :wood) 1.0))
              (add 2 'ellipse (list x (- y (* 22 k)) (* 11 k) (* 14 k)) (list forest 1.0))))
          (setq x (+ x (funcall between 160 360)))))
      ;; Pass 3: the past of the day is faded.
      (when clock
        (add 3 'rect (list x0 -1e6 (or now-x x1) 0 0)
             (list (funcall c :veil) (funcall c :veil-a))))
      ;; Pass 5: a few lines and stones in the ground, and a strip of
      ;; grass with a scalloped border.
      (dotimes (_ 4)
        (let ((x (funcall between x0 x1))
              (y (funcall between 70 170)))
          (add 5 'rect (list x y (+ x (funcall between 300 600)) (+ y 3) 1.5)
               (list (funcall c :ink) 0.12))))
      (dotimes (_ 4)
        (let ((r (funcall between 3 5)))
          (add 5 'ellipse (list (funcall between x0 x1) (funcall between 90 160) (* 1.5 r) r)
               (list (funcall c :cream) 0.1))))
      (halves (lambda (a b g0 g1 d0 d1)
                (add 5 'path (append (list a -2 b -2)
                                     (mapcan (lambda (x)
                                               (let ((k (mod (floor (+ x shift) 4) 4)))
                                                 (list x (if (zerop k) 10 (- 14 (abs (- k 2)))))))
                                             (number-sequence (* 4 (floor b 4)) a -4)))
                     (tadidy--blend g0 g1 (tadidy--day-hue :leaf 7 d0 dark)
                                    (tadidy--day-hue :leaf 7 d1 dark) 1.0))))
      ;; Pass 7: the things of the day.  A low fence around the routines.
      (when-let* ((routines (seq-filter (lambda (it) (plist-get it :habit)) items)))
        (let ((fx0 (- (apply #'min (mapcar (lambda (it) (plist-get it :x)) routines)) 20))
              (fx1 (+ (apply #'max (mapcar (lambda (it) (+ (plist-get it :x) (plist-get it :w)))
                                           routines))
                      20)))
          (dolist (y '(-20 -11))
            (add 7 'rect (list fx0 y fx1 (+ y 3) 1.5) (list (funcall c :wood) 1.0)))
          (dolist (x (number-sequence fx0 (- fx1 5) (/ (- fx1 fx0 5) (max 1 (round (- fx1 fx0) 30)))))
            (add 7 'rect (list x -26 (+ x 5) 0 2.5) (list (funcall c :wood) 1.0))
            (add 7 'rect (list (+ x 3) -26 (+ x 5) 0 0) (list (funcall c :ink) 0.15)))))
      ;; Hour marks.
      (dolist (h (number-sequence tadidy-day-start tadidy-day-end))
        (let ((x (funcall hour-x h)))
          (add 7 'rect (list (- x 0.75) 26 (+ x 0.75) 32 0) (list (funcall c :cream) 0.45))))
      ;; Now: a thin line from the sun to the ground.
      (when now-x
        (add 7 'line (list now-x -530 now-x 0 1.5) (list (funcall c :line) 0.22)))
      ;; Platforms of wood with a light top and a dark underside, and ladders.
      (pcase-dolist (`(,x ,y ,w) (plist-get layout :platforms))
        (add 7 'rect (list x y (+ x w) (+ y 15) 4) (list (funcall c :wood) 1.0))
        (add 7 'rect (list (+ x 2) (+ y 1) (+ x w -2) (+ y 4) 1.5) (list (funcall c :cream) 0.35))
        (add 7 'rect (list (+ x 1) (+ y 10) (+ x w -1) (+ y 15) 2.5) (list (funcall c :ink) 0.25)))
      (pcase-dolist (`(,x ,top ,bottom) (plist-get layout :ladders))
        (dolist (rx (list x (+ x 14)))
          (add 7 'rect (list rx (+ top 10) (+ rx 4) bottom 2) (list (funcall c :wood) 1.0)))
        (dolist (y (number-sequence (+ top 28) (- bottom 6) 22))
          (add 7 'rect (list (+ x 1) y (+ x 17) (+ y 3.5) 1.5) (list (funcall c :wood) 1.0))))
      ;; The clouds of the floating entries: a shadow, three puffs and a base.
      (dolist (it items)
        (when (plist-get it :floating)
          (let* ((w (+ (plist-get it :w) (* 2 tadidy--room)))
                 (cx (+ (plist-get it :x) (/ (plist-get it :w) 2.0)))
                 (b (+ (plist-get it :y) (plist-get it :h)))
                 (fill (list (funcall c :float) 1.0)))
            (add 7 'rect (list (+ (- cx (/ w 2.0)) 4) (+ b 1) (- (+ cx (/ w 2.0)) 4) (+ b 23) 11)
                 (list (funcall c :slate) (if dark 0.5 0.3)))
            (add 7 'ellipse (list (- cx (* 0.3 w)) (- b 3) 15 15) fill)
            (add 7 'ellipse (list (- cx (* 0.04 w)) (- b 10) 20 20) fill)
            (add 7 'ellipse (list (+ cx (* 0.26 w)) (- b 4) 16 16) fill)
            (add 7 'rect (list (- cx (/ w 2.0)) (- b 7) (+ cx (/ w 2.0)) (+ b 17) 12) fill))))
      ;; A soft shadow below each entry.
      (dolist (it items)
        (let* ((cx (+ (plist-get it :x) (/ (plist-get it :w) 2.0)))
               (b (+ (plist-get it :y) (plist-get it :h)))
               (rx (* 0.55 (plist-get it :w))))
          (add 7 'ellipse (list cx b rx (max 3.0 (/ rx 5.0)))
               (list 'radial cx b rx (funcall c :ink) 0.4 (funcall c :ink) 0.0))))
      ;; Gray past: the decor only, so the entries keep the colors of their state.
      (when clock
        (add 7 'rect (list x0 -1e6 (or now-x x1) 1e6 0) '(#x808080 0.38) 'back 'saturation))
      ;; Sun (moon at night) and the time of now.
      (when now-x
        (add 7 'rect (list (- now-x 22) 24 (+ now-x 22) 41 8.5) (list (funcall c :gold) 1.0))
        (add 7 'ellipse (list now-x -560 90 90)
             (list 'radial now-x -560 90 (funcall c :gold) 0.45 (funcall c :gold) 0.0) 'front)
        (add 7 'ellipse (list now-x -560 17 17) (list (funcall c :sun) 1.0) 'front)
        (add 7 'ellipse (list (- now-x 5) -565 6 6) (list (funcall c :cream) 0.45) 'front)))
    (dotimes (p tadidy--pass-count)
      (aset passes p (nreverse (aref passes p))))
    ;; Entries and their badges.
    (dolist (it items)
      (let* ((id (format "%se%d" prefix (setq i (1+ i))))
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
      (push (tadidy--caption (format "%sh%d" prefix h) (funcall hour-x h) 42 16
                             (format "<span size=\"8pt\" foreground=\"#%06x\" alpha=\"55%%\">%d h</span>"
                                     (funcall c :cream) h))
            nodes))
    (when now-x
      (push (tadidy--caption (concat prefix "now") now-x 24 17
                             (format "<span size=\"8pt\" weight=\"bold\" foreground=\"#%06x\">%s</span>"
                                     (tadidy--color :ink) (tadidy--hhmm clock)))
            nodes))
    (list :nodes (nreverse nodes)
          :backdrop (list (list x0 -1e6 x1 0 sky sky))
          :decor (apply #'append (append passes nil))
          :passes passes
          :hud (list (list (tadidy--date-text date) 0.5 20 'center 15 (funcall c :hud))))))

(defun tadidy--cells (lo hi size salt fn)
  "Call FN for each cell of SIZE units that has a part in LO to HI.
FN gets the start of the cell and a function of `tadidy--random' for
the cell.  SALT makes the numbers of each kind of cell different.  A
cell has the same numbers each time: the decor of a place is stable."
  (cl-loop for n from (floor lo size) to (floor hi size)
           do (funcall fn (* n size) (tadidy--random (+ (* n 7919) salt)))))

(defun tadidy--far-decor (x0 x1 origin dark)
  "Return the decor of the landscape from X0 to X1 that does not belong to one day.
ORIGIN is the absolute day of the day index 0, DARK the theme.  The
value is a vector of `tadidy--pass-count' lists, see `tadidy-scene'.
Pass 1: the haze, the stars at night, the clouds, and the far and the
middle hills with their trees.  These items have a parallax: they
cover the views of the player from X0 to X1.  Their places come from
cells of absolute coordinates, so they stay with the dates.  Pass 4:
the ground.  Pass 6: the light edge of the ground."
  (let* ((c (lambda (key) (tadidy--color key dark)))
         (w (tadidy--day-width))
         (passes (make-vector tadidy--pass-count nil)))
    (cl-flet ((add (pass kind coords fill &optional (parallax 1.0))
                (push (list 'back kind coords fill parallax 'over) (aref passes pass))))
      (add 1 'rect (list (- x0 1e5) -1e6 (+ x1 1e5) 0 0)
           (list 'linear 0 -800 0 0 (funcall c :haze) 0.0 (funcall c :haze) (funcall c :haze-a)))
      (cl-flet ((layer (parallax size salt fn)
                  ;; A view of the player from X0 to X1 shows the layer
                  ;; coordinates (* PARALLAX X0) - 1500 to (* PARALLAX X1) + 2500.
                  (let ((off (* parallax w origin)))
                    (tadidy--cells (+ (* parallax x0) -1500 off) (+ (* parallax x1) 2500 off) size salt
                                   (lambda (u rand)
                                     (funcall fn (- u off) off
                                              (lambda (a b) (+ a (* (- b a) (funcall rand))))))))))
        ;; Stars at night.
        (when dark
          (layer 0.2 100 1 (lambda (x _ between)
                             (let ((r (funcall between 1.0 1.8)))
                               (add 1 'ellipse (list (+ x (funcall between 0 100)) (funcall between -900 -330) r r)
                                    (list (funcall c :cream) (funcall between 0.3 0.6)) 0.2)))))
        ;; Clouds: three discs on a rounded base.
        (layer 0.35 500 2 (lambda (x _ between)
                            (let* ((x (+ x (funcall between 0 200)))
                                   (y (funcall between -660 -420))
                                   (k (funcall between 0.55 1.0))
                                   (fill (list (funcall c :cloud) (funcall c :cloud-a))))
                              (add 1 'ellipse (list (- x (* 22 k)) y (* 16 k) (* 16 k)) fill 0.35)
                              (add 1 'ellipse (list (+ x (* 6 k)) (- y (* 10 k)) (* 22 k) (* 22 k)) fill 0.35)
                              (add 1 'ellipse (list (+ x (* 32 k)) (+ y (* 2 k)) (* 14 k) (* 14 k)) fill 0.35)
                              (add 1 'rect (list (- x (* 44 k)) y (+ x (* 50 k)) (+ y (* 18 k)) (* 9 k))
                                   fill 0.35))))
        ;; The far and the middle hill: one piece from the center of a day
        ;; to the center of the next day, with the colors of the two days.
        (dolist (spec (list (list :slate (funcall c :far-a) (nth 0 tadidy--hills))
                            (list :leaf (funcall c :mid-a) (nth 1 tadidy--hills))))
          (pcase-let* ((`(,key ,alpha (,parallax . ,hill)) spec)
                       (step (* parallax w)))
            ;; Cell N of the layer goes from the center of the absolute day
            ;; N to the center of the day N + 1.
            (layer parallax step 0
                   (lambda (u off _)
                     (let ((a (+ u (* 0.5 step)))
                           (n (round (+ u off) step)))
                       (add 1 'path (tadidy--hill-path a (+ a step) off hill)
                            (tadidy--blend a (+ a step) (tadidy--day-hue key 7 n dark)
                                           (tadidy--day-hue key 7 (1+ n) dark) alpha)
                            parallax))))))
        ;; Trees on the high ridges of the middle hill: they stay above
        ;; the entries on the ground.
        (pcase-let ((`(,parallax . ,hill) (nth 1 tadidy--hills)))
          (layer parallax 230 3 (lambda (x off between)
                                  (let* ((x (+ x (funcall between 0 90)))
                                         (y (+ (tadidy--ridge (+ x off) hill) 4)))
                                    (when (< y -95)
                                      (let ((k 0.7))
                                        (add 1 'rect (list (- x (* 1.8 k)) (- y (* 14 k)) (+ x (* 1.8 k))
                                                           (+ y k) (* 1.5 k))
                                             (list (funcall c :wood) 0.55) parallax)
                                        (add 1 'ellipse (list x (- y (* 22 k)) (* 11 k) (* 14 k))
                                             (list (funcall c :forest) 0.55) parallax))))))))
      ;; Ground: wood that gets darker below, and a light edge.
      (add 4 'rect (list (- x0 1e5) 0 (+ x1 1e5) 1e6 0) (list (funcall c :wood) 1.0))
      (add 4 'rect (list (- x0 1e5) 0 (+ x1 1e5) 1e6 0)
           (list 'linear 0 0 0 220 (funcall c :ink) (funcall c :dirt-a0)
                 (funcall c :ink) (funcall c :dirt-a1)))
      (add 6 'rect (list (- x0 1e5) -2 (+ x1 1e5) 0 0) (list (funcall c :cream) 0.35)))
    (dotimes (p tadidy--pass-count)
      (aset passes p (nreverse (aref passes p))))
    passes))

;;;; Game

(defvar tadidy--need-graphic t
  "Non-nil means that `tadidy' refuses a frame that is not graphic.
The tests set it to nil.")

(defconst tadidy--buffer "*tadidy*" "Name of the game buffer.")

(defcustom tadidy-capture-target nil
  "Target of the entries that Tadidy makes, as in `org-capture-templates'.
For example (file \"~/org/tasks.org\").  Nil means
\(file `org-default-notes-file') when this file is an agenda file,
else the first file of `org-agenda-files'.  A new entry must be in
an agenda file to show in the game."
  :type '(choice (const :tag "Notes or first agenda file" nil) sexp))

(defconst tadidy--live-delay 0.4
  "Idle time in seconds after a change of an agenda buffer before a new scene.")

(defvar tadidy--live-timer nil
  "Timer of the next scene after a change of an agenda buffer, or nil.")

(defcustom tadidy-key-hold 0.12
  "Time in seconds that a key stays down after one of its repeats.
This is for an Emacs without the key tracking of rary: then Emacs
does not get the release of a key.  The player runs while the key
repeats, and stops this time after the last repeat."
  :type 'number)

(defcustom tadidy-key-repeat-delay 0.45
  "Delay in seconds before the keyboard repeats a key.
This is for an Emacs without the key tracking of rary.  Tadidy reads
the delay with \"xset q\" on X.  It uses this value when it cannot
read it.  After the first event of a key, the key stays down for this
delay, so a long press has no stop.  After a jump, the direction of
the run stays for this delay plus 0.05 seconds after the landing."
  :type 'number)

(defconst tadidy--near 30
  "Maximum distance in world units from the player to its current item.")

(defconst tadidy--auto-time 5.0
  "Maximum time in seconds of the automatic control, plus the run time.
The run time is the time to run the distance in x to the goal at
`tadidy-motion-run-speed'.  After this time, the player goes to the
goal at once: the control did not find a path.")

(defconst tadidy--look-ahead 0.15
  "Part of the width of the view ahead of the player in the direction of its run.")

(defconst tadidy--dust-time 0.3
  "Life of a puff of dust in seconds.")

(defconst tadidy--shadow-width 44.0
  "Width of the shadow of the player on the ground, in world units.")

(defvar tadidy--repeat-delay nil
  "The repeat delay of the keyboard in seconds, or nil before the first read.")

(defvar tadidy--tracking nil
  "Non-nil while rary sees the keys go down and up for Tadidy.")

(defvar tadidy--idle-timer nil
  "Timer of the rest images of the player while the motion loop does not run.")

(defconst tadidy--gc-threshold (* 64 1024 1024)
  "Value of `gc-cons-threshold' while the motion loop runs.
A garbage collection takes about 25 ms: in the loop, the player jumps
by two frames.  The loop makes less than 1 MB of garbage each second,
so the collection comes after the loop stops, with the player at rest.")

(defvar tadidy--gc-saved nil
  "(SAVED . SET): `gc-cons-threshold' before the motion loop and the
value that the loop set, or nil while the loop does not run.")

(defvar rary-fx)
(defvar rary-inhibit-change-hooks)

(declare-function rary-key-tracking-start "rary")
(declare-function rary-key-tracking-stop "rary")
(declare-function rary-keys-down "rary")

(defvar-local tadidy--date nil
  "Date (MONTH DAY YEAR) of the day of the player.
The month view and the commands of the day use it.")
(defvar-local tadidy--origin nil
  "Absolute day of the day index 0: the date where the road started.
Day index K is at x = K times the width of a day.")
(defvar-local tadidy--days nil
  "Hash table from day index to the record of a loaded day.
See `tadidy--load-day' and `tadidy--load-light'.")
(defvar-local tadidy--day 0 "Day index of the player.")
(defvar-local tadidy--focus nil
  "(DAY . EDGE) at the last check of `tadidy--follow'.
EDGE is -1 or 1 near the left or right end of DAY, else 0.")
(defvar-local tadidy--sync-timer nil "Timer of the next `tadidy--sync-window', or nil.")
(defvar-local tadidy--zoom nil "Zoom of the game view, or nil before the first view.")
(defvar-local tadidy--week nil
  "State of the week view: nil (the game), `open', or `closing' during
the zoom back to the game.")
(defvar-local tadidy--week-first nil "Day index of the Monday of the week view.")
(defvar-local tadidy--week-day nil "Day index of the selected day of the week view.")
(defvar-local tadidy--week-timer nil "Timer of the end of the zoom back to the game, or nil.")
(defvar-local tadidy--nodes nil
  "Hash table from node ID to the node plist of `tadidy-scene'.")
(defvar-local tadidy--at nil
  "ID of the current item: the item near the player or the goal of the
automatic control.  Nil when no item is near.")
(defvar-local tadidy--dragging nil
  "Non-nil from a mouse press on the board to its release.")
(defvar-local tadidy--fixed nil
  "Non-nil when the mouse press is on the player or a badge: no drag.")
(defvar-local tadidy--click nil
  "Item that the mouse press selected: the player goes to it after a click.")
(defvar-local tadidy--dropped nil "Non-nil when the mouse press ended in a drop.")
(defvar-local tadidy--world nil
  "World of the motion engine: (:surfaces SURFACES :ladders LADDERS).")
(defvar-local tadidy--body nil "State of the player, a `tadidy-motion-state'.")
(defvar-local tadidy--keys nil
  "Alist of key symbol to (FIRST . LAST): the times of the first and the
last event of the press.  The keys are `left', `right', `up', `down'
and `jump'.")
(defvar-local tadidy--jump-press nil "Non-nil when a jump key waits for the next step.")
(defvar-local tadidy--move 0 "The last input :move from the key events.")
(defvar-local tadidy--latch nil
  "Direction of the run at the last jump key, see `tadidy-motion-latch'.")
(defvar-local tadidy--intent-function nil
  "Function that returns the keys of the game that are down, or nil.
When non-nil, it replaces the key tracking of rary: see `tadidy--intent'.
The film uses it to hold keys.")
(defvar-local tadidy--held nil "The keys of the game that were down at the last step.")
(defvar-local tadidy--jump-held nil "Non-nil when the jump key was down at the last step.")
(defvar-local tadidy--up nil
  "What the up key does from its press to its release: `up' (climb) or `jump'.")
(defvar-local tadidy--last-dir 1 "Direction of the last arrow that went down: 1 or -1.")
(defvar-local tadidy--goal nil
  "Goal of the automatic control, or nil.
A plist: :id the item, :x and :surface for `tadidy-motion-auto',
:side -1 (left of the item) or 1 (right of it), :time the time of
the control in seconds, :limit the maximum time.")
(defvar-local tadidy--clock nil "Time of the last motion step in seconds.")
(defvar-local tadidy--running nil "Non-nil while the motion loop runs.")
(defvar-local tadidy--images nil
  "Alist of image symbol to file for the player, for the theme of the scene.")
(defvar-local tadidy--anim nil "State of the animation of the player, a `tadidy-motion-anim'.")
(defvar-local tadidy--shown nil
  "(FILE FLIP W H X Y): the image and the box of the player node.")
(defvar-local tadidy--shadow nil
  "(W X Y ALPHA) of the shadow node, (nil) for a new node, nil without a shadow.")
(defvar-local tadidy--dust nil "List of the puffs of dust, see `tadidy--puff-show'.")
(defvar-local tadidy--dust-count 0 "Count of the puffs of dust, for their IDs.")
(defvar-local tadidy--look 0.0 "Distance in x from the player to the look point of the view.")

(defvar tadidy--quiet nil
  "Non-nil while Tadidy selects an item itself.
Then the selection hook does not record a click.")

(defvar org-note-abort)

(defvar-keymap tadidy-mode-map
  "<down-mouse-1>" #'tadidy-mouse-down
  "<right>" #'tadidy-right
  "C-f" #'tadidy-right
  "<left>" #'tadidy-left
  "C-b" #'tadidy-left
  "SPC" #'tadidy-jump
  "<up>" #'tadidy-up
  "C-p" #'tadidy-up
  "<down>" #'tadidy-down
  "C-n" #'tadidy-down
  "TAB" #'tadidy-next
  "<backtab>" #'tadidy-previous
  "t" #'tadidy-done
  "c" #'tadidy-capture
  "g" #'tadidy-refresh
  "f" #'tadidy-next-day
  "b" #'tadidy-previous-day
  "." #'tadidy-today
  "j" #'tadidy-goto-date
  "w" #'tadidy-week
  "m" #'tadidy-month-open-from-road
  "<remap> <rary-zoom-in>" #'tadidy-zoom-in
  "<remap> <rary-zoom-out>" #'tadidy-zoom-out
  "<remap> <rary-wheel>" #'tadidy-wheel
  "?" #'describe-mode
  "q" #'quit-window
  "<double-mouse-1>" #'tadidy-mouse-open
  ;; The keys of rary-text change nodes, not Org.
  "o" #'tadidy-refuse-edit
  "C-c C-f" #'tadidy-refuse-edit
  "C-c C-o" #'tadidy-refuse-edit
  "C-c C-j" #'tadidy-refuse-edit)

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
  (format "%s%s marcher · %s sauter · %s objet suivant · %s ouvrir · %s fait · %s créer · %s semaine"
          (tadidy--key 'tadidy-left) (tadidy--key 'tadidy-right) (tadidy--key 'tadidy-jump)
          (tadidy--key 'tadidy-next) (tadidy--key 'rary-activate) (tadidy--key 'tadidy-done)
          (tadidy--key 'tadidy-capture) (tadidy--key 'tadidy-week)))

(defun tadidy--now ()
  "Return (TODAY . MINUTES) for `tadidy-scene': the date and time of now."
  (let ((time (decode-time)))
    (cons (calendar-current-date) (+ (* 60 (decoded-time-hour time)) (decoded-time-minute time)))))

;;;;; Scene in the board

(defun tadidy--world-of (layout)
  "Return the world of the motion engine for LAYOUT.
The surfaces are the ground, the top of each platform and the top of
each cloud.  A cloud has the x range of the cloud that `tadidy-scene'
draws, and its top is at the bottom of its entry."
  (list :surfaces
        (append (list tadidy-motion-ground)
                (mapcar (pcase-lambda (`(,x ,y ,w)) (list x (+ x w) y))
                        (plist-get layout :platforms))
                (mapcan (lambda (it)
                          (when (plist-get it :floating)
                            (list (list (- (plist-get it :x) tadidy--room)
                                        (+ (plist-get it :x) (plist-get it :w) tadidy--room)
                                        (+ (plist-get it :y) (plist-get it :h))))))
                        (plist-get layout :items)))
        :ladders (plist-get layout :ladders)))

(defun tadidy--player-size ()
  "Return the size (W . H) of the player in world units."
  (alist-get 'player tadidy--asset-size))

;;;;; Road: a window of loaded days

;; The road is a row of days without end: day index K covers the x
;; range from K times the width of a day to the next day.  Only a few
;; days have nodes: the day of the player, its two neighbors, and the
;; day after them when the player gets near the end of its day.  Each
;; loaded day has a record in `tadidy--days' and its node IDs start
;; with "dK:".  A day goes away when it is more than 2 days from the
;; player.  The decor and the world of the motion engine come from the
;; records of the loaded days.

(defun tadidy--k-abs (k)
  "Return the absolute day of day index K."
  (+ tadidy--origin k))

(defun tadidy--k-date (k)
  "Return the date (MONTH DAY YEAR) of day index K."
  (calendar-gregorian-from-absolute (+ tadidy--origin k)))

(defun tadidy--prefix (k)
  "Return the start of the node IDs of day index K, for example \"d3:\"."
  (format "d%d:" k))

(defun tadidy--id-day (id)
  "Return the day index of the node ID of a day, or nil for another node."
  (and (stringp id) (string-prefix-p "d" id) (string-search ":" id)
       (string-to-number (substring id 1))))

(defun tadidy--start-x (k)
  "Return the x of the feet of the player at the start of day K."
  (+ (* k (tadidy--day-width)) (/ (car (tadidy--player-size)) 2.0)))

(defun tadidy--focus-of (x)
  "Return (DAY . EDGE) for the world x X, see `tadidy--focus'."
  (let* ((w (tadidy--day-width))
         (k (floor x w))
         (u (- x (* k w))))
    (cons k (cond ((< u (/ w 3.0)) -1) ((> u (* w (/ 2.0 3))) 1) (t 0)))))

(defun tadidy--wanted ()
  "Return the day indexes that the road needs at `tadidy--focus'.
They are the day of the player and its two neighbors.  In the last
third of the day, add the day after the next one; in the first third,
the day before the previous one."
  (pcase-let ((`(,k . ,edge) tadidy--focus))
    (append (list (1- k) k (1+ k)) (and (/= edge 0) (list (+ k (* 2 edge)))))))

(defun tadidy--loaded ()
  "Return the indexes of the loaded days, from left to right."
  (sort (hash-table-keys tadidy--days) #'<))

(defun tadidy--load-day (k entries)
  "Add the nodes of day K with its ENTRIES, at the level of detail of the game.
Keep the record of the day in `tadidy--days': a plist with :lod
`game', :entries, :ids (the node IDs), :passes and :backdrop (of
`tadidy-scene') and :world (of `tadidy--world-of').  The nodes go on
top: call `tadidy--refresh-scene' after it."
  (let* ((layout (tadidy-layout entries k))
         (scene (tadidy-scene layout (tadidy--k-date k) (tadidy--dark-p) (tadidy--now)
                              (tadidy--prefix k)))
         (nodes (plist-get scene :nodes)))
    (dolist (n nodes)
      (puthash (plist-get n :id) n tadidy--nodes))
    (let ((rary-inhibit-change-hooks t))
      (rary-add-nodes nodes))
    (puthash k (list :lod 'game :entries entries :ids (mapcar (lambda (n) (plist-get n :id)) nodes)
                     :passes (plist-get scene :passes) :backdrop (plist-get scene :backdrop)
                     :world (tadidy--world-of layout))
             tadidy--days)))

(defun tadidy--unload-day (k)
  "Delete the nodes of day K and forget its record.
Forget the current item, the goal and the popover when they are in it."
  (when-let* ((day (gethash k tadidy--days)))
    (let ((ids (plist-get day :ids)))
      (when (member (rary-popover) ids)
        (rary-hide-popover))
      (when (member tadidy--at ids)
        (setq tadidy--at nil))
      (when (and tadidy--goal (member (plist-get tadidy--goal :id) ids))
        (setq tadidy--goal nil))
      ;; No leave effect of rary-fx: the day goes at once, without ghosts.
      (let ((rary-fx nil)
            (rary-inhibit-change-hooks t))
        (rary-delete-nodes ids))
      (dolist (id ids)
        (remhash id tadidy--nodes))
      (remhash k tadidy--days))))

(defun tadidy--window-decor ()
  "Return the decor of the loaded days of the game, pass by pass.
See `tadidy--pass-count'."
  (let* ((ks (tadidy--loaded))
         (w (tadidy--day-width))
         (far (tadidy--far-decor (* w (car ks)) (* w (1+ (car (last ks)))) tadidy--origin
                                 (tadidy--dark-p)))
         (days (mapcar (lambda (k) (plist-get (gethash k tadidy--days) :passes)) ks)))
    (cl-loop for p below tadidy--pass-count
             append (aref far p)
             append (mapcan (lambda (passes) (copy-sequence (aref passes p))) days))))

(defun tadidy--window-world ()
  "Return the world of the motion engine for the loaded days.
The surfaces are the ground, then the platforms and the clouds of the
days from left to right."
  (let ((worlds (mapcar (lambda (k) (plist-get (gethash k tadidy--days) :world)) (tadidy--loaded))))
    (list :surfaces (cons tadidy-motion-ground
                          (mapcan (lambda (w) (copy-sequence (cdr (plist-get w :surfaces)))) worlds))
          :ladders (mapcan (lambda (w) (copy-sequence (plist-get w :ladders))) worlds))))

(defun tadidy--fix-body ()
  "Keep the player on its surface or its ladder in the new world.
When the surface or the ladder is not in the world anymore, the
player falls."
  (when tadidy--body
    (let ((b (tadidy-motion-state-copy tadidy--body)))
      (pcase (tadidy-motion-state-mode b)
        ('ground (setf (tadidy-motion-state-surface b)
                       (tadidy-motion-surface-at tadidy--world (tadidy-motion-state-x b)
                                                 (tadidy-motion-state-y b))))
        ('ladder (unless (member (tadidy-motion-state-ladder b) (plist-get tadidy--world :ladders))
                   (setf (tadidy-motion-state-ladder b) nil))))
      (unless (or (tadidy-motion-state-surface b) (tadidy-motion-state-ladder b))
        (setf (tadidy-motion-state-mode b) 'air))
      (setq tadidy--body b))))

(defun tadidy--raise ()
  "Put the shadow and the player above the nodes of the days."
  (let ((rary-inhibit-change-hooks t))
    (dolist (id '("shadow" "player"))
      (when (rary-node id)
        (rary-raise-node id)))))

(defun tadidy--refresh-scene ()
  "Send the backdrop and the decor of the loaded days, and set the world.
In the week view, send the decor of the week and keep the world of
the game.  Then put the player on top."
  (let* ((dark (tadidy--dark-p))
         (sky (tadidy--color :sky dark))
         (w (tadidy--day-width))
         (ks (tadidy--loaded))
         (x0 (- (* w (car ks)) 1e5))
         (x1 (+ (* w (1+ (car (last ks)))) 1e5)))
    (if tadidy--week
        (progn (rary-set-backdrop (list (list x0 -1e6 x1 0 sky sky)))
               (rary-set-decor (tadidy--week-decor)))
      (rary-set-backdrop (cons (list x0 -1e6 x1 0 sky sky)
                               (mapcan (lambda (k) (copy-sequence (plist-get (gethash k tadidy--days)
                                                                             :backdrop)))
                                       ks)))
      (rary-set-decor (tadidy--window-decor))
      (setq tadidy--world (tadidy--window-world))
      (tadidy--fix-body))
    (tadidy--raise)))

(defun tadidy--set-hud ()
  "Show the title and the help line of the game, or of the week view."
  (let ((dark (tadidy--dark-p)))
    (rary-set-hud (list (list (if tadidy--week (tadidy--week-title) (tadidy--date-text tadidy--date))
                              0.5 20 'center 15 (tadidy--color :hud dark))
                        (list (if tadidy--week (tadidy--week-help-line) (tadidy--help-line))
                              0.5 -12 'center 10 (tadidy--color :cream dark))))))

(defun tadidy--sync-later ()
  "Run `tadidy--sync-window' in a timer, just after the current frame."
  (unless (timerp tadidy--sync-timer)
    (setq tadidy--sync-timer (run-with-timer 0 nil #'tadidy--sync-window (current-buffer)))))

(defun tadidy--sync-window (&optional buf)
  "Load the days that the road needs and delete the far days, in BUF.
BUF defaults to the current buffer.  See `tadidy--wanted': a day more
than 2 days from the player goes away.  Then send the decor and the
world once.  The week view does not change."
  (let ((buf (or buf (current-buffer))))
    (when (buffer-live-p buf)
      (with-current-buffer buf
        (when (timerp tadidy--sync-timer)
          (cancel-timer tadidy--sync-timer))
        (setq tadidy--sync-timer nil)
        (unless tadidy--week
          (let* ((k (car tadidy--focus))
                 (gone (seq-filter (lambda (d) (> (abs (- d k)) 2)) (hash-table-keys tadidy--days)))
                 (new (seq-remove (lambda (d) (gethash d tadidy--days)) (tadidy--wanted))))
            (when (or gone new)
              (mapc #'tadidy--unload-day gone)
              (dolist (d new)
                (tadidy--load-day d (tadidy-day-entries (tadidy--k-date d))))
              (let ((ks (tadidy--loaded)))
                (tadidy--cache-prune (- (tadidy--k-abs (car ks)) 7) (+ (tadidy--k-abs (car (last ks))) 7)))
              (tadidy--refresh-scene))))))))

(defun tadidy--follow ()
  "Follow the day of the player after a step of the motion.
When the player passes midnight, set `tadidy--date' and the date of
the HUD at once.  When the player gets to another day, or to a third
of a day from an end, plan `tadidy--sync-window' after this frame."
  (let ((focus (tadidy--focus-of (tadidy-motion-state-x tadidy--body))))
    (unless (equal focus tadidy--focus)
      (setq tadidy--focus focus)
      (unless (= (car focus) tadidy--day)
        (setq tadidy--day (car focus)
              tadidy--date (tadidy--k-date tadidy--day))
        (tadidy--set-hud))
      (tadidy--sync-later))))

(defun tadidy--cancel-timers ()
  "Cancel the timers of the next scene, of the window and of the week view."
  (dolist (sym '(tadidy--live-timer tadidy--sync-timer tadidy--week-timer))
    (when (timerp (symbol-value sym))
      (cancel-timer (symbol-value sym)))
    (set sym nil)))

(defun tadidy--add-player ()
  "Add the shadow and the player nodes at the state `tadidy--body'."
  (let ((dark (tadidy--dark-p))
        (size (tadidy--player-size)))
    (setq tadidy--images (tadidy--player-images dark)
          tadidy--anim (tadidy-motion-anim-make)
          tadidy--shown nil
          tadidy--shadow nil
          tadidy--dust nil)
    (when-let* ((file (tadidy-asset-file 'shadow dark)))
      (rary-add-node :id "shadow" :kind 'image :x 0 :y 0 :w tadidy--shadow-width
                     :h (/ tadidy--shadow-width 5) :title "" :image file)
      (setq tadidy--shadow (list nil)))
    (rary-add-node :id "player" :kind 'image :x 0 :y 0 :w (car size) :h (cdr size) :title ""
                   :image (alist-get 'player-idle-0 tadidy--images))
    (tadidy--place-player)))

(defun tadidy--reset (date)
  "Start the road again at DATE (MONTH DAY YEAR): DATE is the day index 0.
Load DATE and its two neighbors, put the player at the start of DATE
and show the start view.  The next day loads after the first frame."
  (tadidy--cancel-timers)
  (rary-stop-animation 'tadidy-motion)
  (rary-hide-popover)
  (tadidy-week-mode -1)
  (let ((rary-inhibit-change-hooks t))
    (rary-clear))
  (clrhash tadidy--nodes)
  (let ((dark (tadidy--dark-p)))
    (rary-set-image-label-style :mode 'text :color (tadidy--color :label dark)
                                :outline (tadidy--color :label-line dark) :size 13))
  (rary-set-text-min-px 4)
  ;; No outline: the title is on the sky and the help line on the ground.
  (rary-set-hud-style nil 0)
  (setq tadidy--days (make-hash-table)
        tadidy--origin (calendar-absolute-from-gregorian date)
        tadidy--week nil
        tadidy--at nil
        tadidy--goal nil
        tadidy--keys nil
        tadidy--latch nil
        tadidy--look 0.0
        tadidy--body nil)
  (tadidy--put-player 0)
  (dolist (k '(-1 0 1))
    (tadidy--load-day k (tadidy-day-entries (tadidy--k-date k))))
  ;; After the read: the read visits the agenda files.
  (tadidy--watch)
  (tadidy--add-player)
  (tadidy--refresh-scene)
  (tadidy--set-hud)
  (tadidy--sync-later)
  (tadidy--start-view 0))

(defun tadidy--put-player (k)
  "Put the player at the start of day K, at rest, and make K the day of the player."
  (setq tadidy--body (tadidy-motion-state-make :x (tadidy--start-x k))
        tadidy--at nil
        tadidy--goal nil
        tadidy--keys nil
        tadidy--latch nil
        tadidy--look 0.0
        tadidy--focus (tadidy--focus-of (tadidy--start-x k))
        tadidy--day k
        tadidy--date (tadidy--k-date k))
  (when (rary-node "player")
    (let ((rary-inhibit-change-hooks t))
      (tadidy--place-player))))

(defun tadidy--teleport (k &optional glide)
  "Put the player at the start of the loaded day K and show its start view.
GLIDE non-nil moves the view there in a short glide.  The player fades in."
  (rary-stop-animation 'tadidy-motion)
  (rary-select nil)
  (tadidy--put-player k)
  (rary-fade-node "player" 0.0 1.0 0.25)
  (tadidy--set-hud)
  (tadidy--sync-window)
  (tadidy--start-view k glide))

(defun tadidy--rebuild-day (k entries)
  "Draw day K again with ENTRIES.
Keep its selected item and the item of the player, by their markers."
  (let* ((marker (lambda (id) (and id (eql (tadidy--id-day id) k)
                                   (plist-get (tadidy--item id) :marker))))
         (selected (funcall marker (tadidy--selected)))
         (at (funcall marker tadidy--at))
         (find (lambda (m)
                 (and m (seq-find (lambda (id) (equal m (plist-get (tadidy--item id) :marker)))
                                  (plist-get (gethash k tadidy--days) :ids))))))
    (tadidy--unload-day k)
    (tadidy--load-day k entries)
    (when at
      (setq tadidy--at (funcall find at)))
    (when-let* ((id (funcall find selected)))
      (let ((tadidy--quiet t))
        (rary-select (list id))))))

(defun tadidy--build (&optional force)
  "Read the loaded days from Org and draw the days that changed.
FORCE non-nil draws all the loaded days again.  The other days keep
their nodes.  The player keeps its place.  In the week view, draw the
week again."
  (when (timerp tadidy--live-timer)
    (cancel-timer tadidy--live-timer)
    (setq tadidy--live-timer nil))
  (tadidy--watch)
  (if tadidy--week
      (when (eq tadidy--week 'open)
        (tadidy--week-show tadidy--week-first))
    ;; ponytail: a change of a file reads all the loaded days of that file
    ;; again (up to 5 reads, about 30 ms each for 400 headings), to find
    ;; the days that changed.  Upgrade path: read only the days that the
    ;; changed region names, when the file has no repeater and no sexp.
    (let ((changed nil))
      (dolist (k (tadidy--loaded))
        (let ((entries (tadidy-day-entries (tadidy--k-date k))))
          (when (or force (not (equal entries (plist-get (gethash k tadidy--days) :entries))))
            (tadidy--rebuild-day k entries)
            (setq changed t))))
      (when changed
        (tadidy--refresh-scene)
        (tadidy--hover (rary-hovered) nil nil)))
    (tadidy--sync-later)))

(defun tadidy--window-size (&optional zoom)
  "Return the size (W . H) of the board window in world units at ZOOM, or nil.
ZOOM defaults to the zoom of the view."
  (when-let* ((win (get-buffer-window nil t)))
    (let ((z (or zoom (nth 2 (rary-view)))))
      (cons (/ (window-body-width win t) z) (/ (window-body-height win t) z)))))

(defun tadidy--game-zoom ()
  "Return the zoom of the game, or nil without a window.
The hours from the start of a day to `tadidy-view-end' fill the width
of the window, with a margin of 60 units on the left and half an hour
on the right."
  (when-let* ((win (get-buffer-window nil t)))
    (/ (window-body-width win t)
       (float (+ 60 (tadidy-time-x (+ (* 60 tadidy-view-end) 30)))))))

(defun tadidy--start-view-of (k)
  "Return the start view (X Y ZOOM) of day K, or nil without a window.
The view shows the start of the day to `tadidy-view-end' at the zoom
of the game, with the ground at 80% of the height.  The start of the
day has the player and the routines."
  (when-let* ((zoom (tadidy--game-zoom)))
    (setq tadidy--zoom zoom)
    (list (- (* k (tadidy--day-width)) 60) (- (* 0.8 (cdr (tadidy--window-size zoom)))) zoom)))

(defun tadidy--start-view (k &optional glide)
  "Show the start view of day K, see `tadidy--start-view-of'.
GLIDE non-nil moves the view there in 0.35 seconds."
  (pcase (tadidy--start-view-of k)
    (`(,x ,y ,zoom) (if glide (rary-animate-view x y zoom 0.35) (rary-set-view x y zoom)))))

(defun tadidy--ease (from to rate dt)
  "Return FROM moved to TO for a step of DT seconds at RATE per second.
DT nil, or a distance less than 0.5, gives TO."
  (if (or (not dt) (< (abs (- to from)) 0.5))
      to
    (+ from (* (- 1 (exp (- (* rate dt)))) (- to from)))))

(defun tadidy--camera-target (zoom)
  "Return the view (X Y ZOOM) of the player at ZOOM, or nil without a window.
The player is `tadidy--look' units behind the center of the view.
The ground stays at 80% of the height, but the head of the player
stays in the low half."
  (when-let* ((size (tadidy--window-size zoom)))
    (pcase-let ((`(,w . ,h) size)
                (head (- (tadidy-motion-state-y tadidy--body) (cdr (tadidy--player-size)))))
      (list (- (+ (tadidy-motion-state-x tadidy--body) tadidy--look) (* 0.5 w))
            (min (- (* 0.8 h)) (- head (* 0.5 h)))
            zoom))))

(defun tadidy--camera (&optional dt)
  "Move the view to the player after a step of DT seconds.  Keep the zoom.
The view looks ahead of the player in the direction of its run: the
player is `tadidy--look-ahead' of the width behind the center of the
view.  The look ahead changes only during a run, so the view does
not move after a stop.  See `tadidy--camera-target'.  The view moves
part of the way at each step; DT nil moves it all the way.  The week
view does not move.  Return non-nil when the view must move again."
  (when-let* (((not tadidy--week))
              (size (tadidy--window-size)))
    (let ((speed (tadidy-motion-state-vx tadidy--body)))
      (when (> (abs speed) (* 0.5 tadidy-motion-run-speed))
        (setq tadidy--look (tadidy--ease tadidy--look
                                         (* tadidy--look-ahead (car size) (cl-signum speed))
                                         2.5 dt))))
    (pcase-let* ((`(,vx ,vy ,zoom) (rary-view))
                 (`(,tx ,ty) (tadidy--camera-target zoom))
                 (nx (tadidy--ease vx tx 6 dt))
                 (ny (tadidy--ease vy ty 6 dt)))
      (unless (and (= nx vx) (= ny vy))
        (rary-set-view nx ny zoom))
      (not (and (= nx tx) (= ny ty))))))

;;;;; Motion

(defun tadidy--player-images (dark)
  "Return the alist of image symbol to file for the player in theme DARK.
A pose without its file uses the file of `tadidy-motion-old-pose'."
  (mapcar (lambda (pose)
            (cons pose (or (tadidy-asset-file pose dark)
                           (tadidy-asset-file (tadidy-motion-old-pose pose) dark))))
          tadidy-motion-poses))

(defun tadidy--place-player ()
  "Put the player node at the state `tadidy--body', with its image and squash.
The feet and the center in x of the sprite stay at the state.  Send
only the changes to rary.  Then put the shadow under the player."
  (pcase-let* ((b tadidy--body)
               (`(,w0 . ,h0) (tadidy--player-size))
               (`(,sx . ,sy) (tadidy-motion-scale b tadidy--anim))
               ;; ponytail: rary keeps the proportions of an image, so the
               ;; height gives the scale and SX has no effect.  Use (* w0 sx)
               ;; when rary can stretch an image.
               (w (fround (* w0 (max sx sy))))
               (h (fround (* h0 sy)))
               (shown (list (alist-get (tadidy-motion-pose b tadidy--anim) tadidy--images)
                            (< (tadidy-motion-state-dir b) 0) w h
                            (- (tadidy-motion-state-x b) (/ w 2)) (- (tadidy-motion-state-y b) h)))
               (old (or tadidy--shown (make-list 6 nil)))
               (props (cl-loop for key in '(:image :flip :w :h)
                               for new in shown for prev in old
                               unless (equal new prev) append (list key new))))
    (cond (props (apply #'rary-update-node "player" :x (nth 4 shown) :y (nth 5 shown) props))
          ((not (equal (last shown 2) (last old 2)))
           (rary-move-node "player" (nth 4 shown) (nth 5 shown))))
    (setq tadidy--shown shown)
    (tadidy--place-shadow)))

(defun tadidy--place-shadow ()
  "Put the shadow on the surface under the player.
The shadow gets smaller and paler with the height of the player."
  (when tadidy--shadow
    (let* ((x (tadidy-motion-state-x tadidy--body))
           (y (tadidy-motion-state-y tadidy--body))
           (ground (tadidy-motion-surface-below tadidy--world x y))
           (f (max 0.45 (- 1 (/ (- ground y) 400.0))))
           (w (fround (* tadidy--shadow-width f)))
           (h (/ w 5))
           (alpha (/ (fround (* 20 (+ 0.45 (* 0.55 f)))) 20))
           (shown (list w (- x (/ w 2)) (- ground (/ h 2)) alpha))
           (old tadidy--shadow))
      (unless (equal shown old)
        (if (equal (car shown) (car old))
            (rary-move-node "shadow" (nth 1 shown) (nth 2 shown))
          (rary-update-node "shadow" :x (nth 1 shown) :y (nth 2 shown) :w w :h h))
        (unless (equal alpha (nth 3 old))
          (rary-fade-node "shadow" (or (nth 3 old) alpha) alpha 0.05))
        (setq tadidy--shadow shown)))))

(defun tadidy--puff-show (puff &optional new)
  "Send the box of the dust PUFF to rary.  NEW non-nil adds its node.
PUFF is a vector [ID X Y VX AGE SIZE]: X, Y the bottom center, VX the
speed in x.  The puff gets bigger and goes up with its age."
  (let* ((u (/ (aref puff 4) tadidy--dust-time))
         (w (fround (* (aref puff 5) (+ 0.6 (* 0.8 u)))))
         (h (fround (* w (/ 2.0 3))))
         (x (- (aref puff 1) (/ w 2)))
         (y (- (aref puff 2) h (* 18 u))))
    (if new
        (rary-add-node :id (aref puff 0) :kind 'image :x x :y y :w w :h h :title ""
                       :image new)
      (rary-update-node (aref puff 0) :x x :y y :w w :h h))))

(defun tadidy--dust (x y dir n scale)
  "Add N puffs of dust at the feet X, Y, at SCALE of their size.
DIR 1 or -1 throws them to the opposite side, DIR 0 to the two sides.
Each puff gets bigger, goes up a little and fades in
`tadidy--dust-time', then goes away.  Without the image `dust', do
nothing."
  (when-let* ((file (tadidy-asset-file 'dust (tadidy--dark-p))))
    (dotimes (i n)
      (let ((puff (vector (format "dust-%d" (cl-incf tadidy--dust-count)) x y
                          (* (if (= dir 0) (if (cl-evenp i) 1 -1) (- dir)) (+ 40 (* 35 i)))
                          0.0 (* scale (+ 14 (* 3 (% i 2)))))))
        (tadidy--puff-show puff file)
        (rary-fade-node (aref puff 0) 0.9 0.0 tadidy--dust-time)
        (push puff tadidy--dust)))
    (rary-raise-node "player")))

(defun tadidy--move-dust (dt)
  "Move the puffs of dust for a step of DT seconds.  Delete the old puffs."
  (setq tadidy--dust
        (seq-filter (lambda (puff)
                      (let ((age (+ (aref puff 4) dt)))
                        (if (>= age tadidy--dust-time)
                            ;; No leave effect: the puff faded out, and
                            ;; the ghost of rary-fx shows at full opacity.
                            (progn (let ((rary-fx nil)) (rary-delete-node (aref puff 0))) nil)
                          (aset puff 1 (+ (aref puff 1)
                                          (* (aref puff 3) dt (- 1 (/ age tadidy--dust-time)))))
                          (aset puff 4 age)
                          (tadidy--puff-show puff)
                          t)))
                    tadidy--dust)))

(defun tadidy--repeat-delay ()
  "Return the repeat delay of the keyboard in seconds.
On X, read it once with \"xset q\".  Else, or when xset does not
answer, return `tadidy-key-repeat-delay'."
  (or tadidy--repeat-delay
      (setq tadidy--repeat-delay
            (or (and (not (string-empty-p (or (getenv "DISPLAY") "")))
                     (executable-find "xset")
                     (with-temp-buffer
                       (and (eql 0 (ignore-errors (call-process "xset" nil t nil "q")))
                            (progn (goto-char (point-min))
                                   (re-search-forward "auto repeat delay: *\\([0-9]+\\)" nil t))
                            (/ (string-to-number (match-string 1)) 1000.0))))
                tadidy-key-repeat-delay))))

(defun tadidy--held-p (key now)
  "Return non-nil when KEY is down at time NOW, from the key events."
  (tadidy-motion-held-p key tadidy--keys now (tadidy--repeat-delay) tadidy-key-hold))

(defun tadidy--track (on)
  "Start the key tracking of rary when ON is non-nil, else stop it.
Without the key tracking in rary, do nothing."
  (if (and on (fboundp 'rary-key-tracking-start))
      (setq tadidy--tracking (and (rary-key-tracking-start) t))
    (when (and tadidy--tracking (fboundp 'rary-key-tracking-stop))
      (rary-key-tracking-stop))
    (setq tadidy--tracking nil)))

(defun tadidy--focus-changed ()
  "Stop the key tracking when the frame of the game loses the focus.
Start it again when the frame gets the focus.  This is in
`after-focus-change-function'."
  (when-let* ((win (get-buffer-window tadidy--buffer t)))
    (pcase (frame-focus-state (window-frame win))
      ('t (unless tadidy--tracking (tadidy--track t)))
      ('nil (when tadidy--tracking (tadidy--track nil))))))

(defun tadidy--keys-seen-p ()
  "Return non-nil when a source gives the keys that are down.
The source is `tadidy--intent-function' or the key tracking of rary.
Else the key events give the input."
  (or tadidy--intent-function
      (and tadidy--tracking (bound-and-true-p rary-key-tracking-p))))

(defun tadidy--intent ()
  "Return the keys of the game that are down, or `none'.
The keys are `left', `right', `jump', `up' and `down'.  The source is
`tadidy--intent-function', else the key tracking of rary.  Return
`none' without a source."
  (cond (tadidy--intent-function (funcall tadidy--intent-function))
        ((tadidy--keys-seen-p) (tadidy-motion-keys-of (rary-keys-down)))
        (t 'none)))

(defun tadidy--held-input (held)
  "Return the input of the motion engine for the keys HELD that are down.
With the two arrows down, the last one wins.  A new press of up
climbs the ladder at the player, or jumps without a ladder, until its
release.  The release of the jump key cuts the rise of the jump."
  (let* ((b tadidy--body)
         (new (lambda (key) (and (memq key held) (not (memq key tadidy--held)))))
         (left (memq 'left held))
         (right (memq 'right held)))
    (cond ((not (memq 'up held)) (setq tadidy--up nil))
          ((funcall new 'up)
           (setq tadidy--up (if (or (eq (tadidy-motion-state-mode b) 'ladder)
                                    (tadidy-motion-ladder-up tadidy--world (tadidy-motion-state-x b)
                                                             (tadidy-motion-state-y b)))
                                'up
                              'jump))))
    (when (funcall new 'right) (setq tadidy--last-dir 1))
    (when (funcall new 'left) (setq tadidy--last-dir -1))
    (let ((jump (or (and (memq 'jump held) t) (eq tadidy--up 'jump))))
      (prog1 (list :move (cond ((and left right) tadidy--last-dir) (right 1) (left -1) (t 0))
                   :jump (and jump (not tadidy--jump-held))
                   :release (not jump)
                   :up (eq tadidy--up 'up)
                   :down (and (memq 'down held) t))
        (setq tadidy--held held
              tadidy--jump-held jump)))))

(defun tadidy--event-input (now)
  "Return the input of the motion engine at time NOW from the key events.
Use the jump key.  In the air, and a short time after the landing,
the direction at the jump key stays: see `tadidy-motion-latch'."
  (let* ((delay (tadidy--repeat-delay))
         (m (tadidy-motion-latch (tadidy-motion-keys-move tadidy--keys now delay tadidy-key-hold)
                                 tadidy--latch (eq (tadidy-motion-state-mode tadidy--body) 'air)
                                 now delay)))
    (setq tadidy--move (car m)
          tadidy--latch (cdr m))
    (list :move (car m)
          :jump (prog1 tadidy--jump-press (setq tadidy--jump-press nil))
          :up (tadidy--held-p 'up now)
          :down (tadidy--held-p 'down now))))

(defun tadidy--input (now)
  "Return the input of the motion engine at time NOW.
The automatic control gives the input when it has a goal.  A key
that is down stops the control."
  (let ((held (tadidy--intent)))
    (when (and tadidy--goal (consp held))
      (setq tadidy--goal nil))
    (cond (tadidy--goal
           (setq tadidy--held nil)
           (tadidy-motion-auto tadidy--body tadidy--goal tadidy--world))
          ((listp held) (tadidy--held-input held))
          (t (tadidy--event-input now)))))

(defun tadidy--arrive (id)
  "Make item ID the current item: select it and show its time and title."
  (setq tadidy--at id)
  (let ((tadidy--quiet t))
    (rary-select (list id)))
  (message "%s" (tadidy--describe (tadidy--item id))))

(defun tadidy--near-item ()
  "Return the ID of the item nearest to the player on its surface, or nil.
The item is at `tadidy--near' units at most from the sprite of the
player."
  (let* ((b tadidy--body)
         (half (/ (car (tadidy--player-size)) 2.0))
         (x0 (- (tadidy-motion-state-x b) half))
         (x1 (+ (tadidy-motion-state-x b) half))
         best dist)
    (when (eq (tadidy-motion-state-mode b) 'ground)
      (maphash (lambda (id n)
                 (when-let* ((it (plist-get (plist-get n :data) :entry))
                             ((= (+ (plist-get it :y) (plist-get it :h)) (tadidy-motion-state-y b))))
                   (let ((d (max 0 (- (plist-get it :x) x1)
                                 (- x0 (+ (plist-get it :x) (plist-get it :w))))))
                     (when (and (<= d tadidy--near) (or (not dist) (< d dist)))
                       (setq best id dist d)))))
               tadidy--nodes))
    best))

(defun tadidy--goal-done (teleport)
  "End the automatic control at its goal.
TELEPORT non-nil puts the player at the goal at once, with a fade."
  (let* ((goal tadidy--goal)
         (b (tadidy-motion-state-copy tadidy--body)))
    (setf (tadidy-motion-state-x b) (float (plist-get goal :x))
          (tadidy-motion-state-vx b) 0.0
          (tadidy-motion-state-dir b) (- (plist-get goal :side)))
    (when teleport
      (setf (tadidy-motion-state-y b) (float (nth 2 (plist-get goal :surface)))
            (tadidy-motion-state-vy b) 0.0
            (tadidy-motion-state-mode b) 'ground
            (tadidy-motion-state-surface b) (plist-get goal :surface)
            (tadidy-motion-state-ladder b) nil
            (tadidy-motion-state-buffer b) 0.0)
      (rary-fade-node "player" 0.0 1.0 0.25))
    (setq tadidy--body b
          tadidy--goal nil)
    (tadidy--arrive (plist-get goal :id))
    (when teleport
      (message "Le personnage n'a pas trouvé de chemin : il est placé à côté de l'entrée"))))

(defun tadidy--motion-update (dt now)
  "Move the player for a step of DT seconds that ends at time NOW.
Then move the node, the animation, the dust, the current item and the
view.  DT nil is a step without a view on the screen: the view goes
to its end at once.  Return non-nil when the view must move again."
  (let ((before tadidy--body)
        (step (or dt (/ 1.0 60))))
    (setq tadidy--body (tadidy-motion-step before (tadidy--input now) step tadidy--world)
          tadidy--anim (tadidy-motion-animate tadidy--anim before tadidy--body step))
    (tadidy--move-dust step)
    (let ((x (tadidy-motion-state-x tadidy--body))
          (y (tadidy-motion-state-y tadidy--body)))
      (pcase-dolist (`(,kind . ,value) (tadidy-motion-anim-events tadidy--anim))
        (if (eq kind 'land)
            (if (> value 1100) (tadidy--dust x y 0 4 1.4) (tadidy--dust x y 0 3 1.0))
          (tadidy--dust x y value 2 0.8))))
    (when tadidy--goal
      (plist-put tadidy--goal :time (+ (plist-get tadidy--goal :time) step))
      (cond ((tadidy-motion-arrived-p tadidy--body tadidy--goal) (tadidy--goal-done nil))
            ((> (plist-get tadidy--goal :time) (plist-get tadidy--goal :limit))
             (tadidy--goal-done t)))))
  (tadidy--place-player)
  (tadidy--follow)
  (unless tadidy--goal
    (let ((id (tadidy--near-item)))
      (unless (equal id tadidy--at)
        (if id (tadidy--arrive id) (setq tadidy--at nil)))))
  (tadidy--camera dt))

(defun tadidy--motion-frame (now)
  "Run one frame of the motion loop at time NOW.
This is the animation `tadidy-motion' of `rary-run-animation'.  NOW
1.0e+INF is a frame without a screen: a step of 1/60 second.  NOW nil
stops the loop.  Return non-nil while the player moves, a key is down,
the automatic control runs, the sprite or the dust moves, or the view
moves."
  (if (not now)
      (tadidy--motion-end)
    (let* ((screen (/= now 1.0e+INF))
           (now (if screen now (+ tadidy--clock (/ 1.0 60))))
           (dt (- now tadidy--clock)))
      (setq tadidy--clock now)
      ;; The moves of the player, its shadow and the dust are for Tadidy
      ;; only: the other packages do not see them.
      (let ((view (let ((rary-inhibit-change-hooks t))
                    (tadidy--motion-update (and screen dt) now))))
        (or (and view screen)
            tadidy--goal tadidy--jump-press tadidy--latch tadidy--dust tadidy--held
            (not (tadidy-motion-rest-p tadidy--body))
            (tadidy-motion-anim-active-p tadidy--anim)
            (seq-some (lambda (key) (tadidy--held-p (car key) now)) tadidy--keys)
            (tadidy--motion-end))))))

(defun tadidy--hold-gc (on)
  "Delay the garbage collection when ON is non-nil, else end the delay.
At the end, put back the old `gc-cons-threshold', but not when an
other program changed it in the delay."
  (cond ((and on (not tadidy--gc-saved))
         (let ((set (max gc-cons-threshold tadidy--gc-threshold)))
           (setq tadidy--gc-saved (cons gc-cons-threshold set)
                 gc-cons-threshold set)))
        ((and (not on) tadidy--gc-saved)
         (when (eql gc-cons-threshold (cdr tadidy--gc-saved))
           (setq gc-cons-threshold (car tadidy--gc-saved)))
         (setq tadidy--gc-saved nil))))

(defun tadidy--motion-start ()
  "Start the motion loop when it does not run.  The week view has no motion."
  (unless (or tadidy--running tadidy--week)
    (setq tadidy--running t
          tadidy--clock (float-time))
    (tadidy--hold-gc t)
    (rary-run-animation 'tadidy-motion #'tadidy--motion-frame)))

(defun tadidy--motion-end ()
  "Mark the motion loop as stopped and end the delay of the garbage collection.
Return nil."
  ;; ponytail: the delayed collection runs in this last frame, with the
  ;; player at rest.  Use a short timer if the late frame shows.
  (tadidy--hold-gc nil)
  (setq tadidy--running nil))

(defun tadidy--idle-tick (buf)
  "Show the next rest image of the player in the game buffer BUF.
This is the function of `tadidy--idle-timer'.  The motion loop shows
the images while it runs."
  (if (not (buffer-live-p buf))
      (cancel-timer tadidy--idle-timer)
    (with-current-buffer buf
      (when (and (not tadidy--running) tadidy--anim (get-buffer-window buf 'visible))
        (cl-incf (tadidy-motion-anim-idle tadidy--anim) tadidy-motion-idle-time)
        (let ((rary-inhibit-change-hooks t))
          (tadidy--place-player))))))

(defun tadidy--press (key)
  "Take an event of KEY: `left', `right', `up', `down' or `jump'.
When a source gives the keys that are down (see
`tadidy--keys-seen-p'), only start the motion loop: the loop reads
the keys.  Else an event in the time where KEY is down is a repeat.
A jump starts only on the first event of a press, and keeps the
direction of the run.  The event stops the automatic control."
  (unless (tadidy--keys-seen-p)
    (let* ((now (float-time))
           (old (alist-get key tadidy--keys))
           (repeat (and old (tadidy--held-p key now))))
      (setf (alist-get key tadidy--keys) (cons (if repeat (car old) now) now))
      (when (and (eq key 'jump) (not repeat))
        (setq tadidy--jump-press t
              tadidy--latch (and (/= tadidy--move 0) (list (cl-signum tadidy--move)))))
      (setq tadidy--goal nil)))
  (tadidy--motion-start))

(defun tadidy-right ()
  "Run to the right while the key is down."
  (interactive)
  (tadidy--press 'right))

(defun tadidy-left ()
  "Run to the left while the key is down."
  (interactive)
  (tadidy--press 'left))

(defun tadidy-jump ()
  "Jump.  On a ladder, jump off the ladder."
  (interactive)
  (tadidy--press 'jump))

(defun tadidy-up ()
  "Climb the ladder at the player.  Without a ladder, jump."
  (interactive)
  (let ((b tadidy--body))
    (tadidy--press (if (or (eq (tadidy-motion-state-mode b) 'ladder)
                           (tadidy--held-p 'up (float-time))
                           (tadidy-motion-ladder-up tadidy--world (tadidy-motion-state-x b)
                                                    (tadidy-motion-state-y b)))
                       'up
                     'jump))))

(defun tadidy-down ()
  "Go down the ladder, or go down through the platform or the cloud."
  (interactive)
  (tadidy--press 'down))

;;;;; Move to an item

(defun tadidy--go (id)
  "Move the player to item ID with the automatic control, then select it.
The control uses the keys of the motion engine: it walks, jumps and
goes down.  The player stops beside the item, on the side where it
comes from, and looks at the item."
  (let* ((item (tadidy--item id))
         (x (tadidy-motion-state-x tadidy--body))
         (half (/ (car (tadidy--player-size)) 2.0))
         (side (if (<= x (+ (plist-get item :x) (/ (plist-get item :w) 2.0))) -1 1))
         (gx (if (< side 0)
                 (- (plist-get item :x) tadidy--gap half)
               (+ (plist-get item :x) (plist-get item :w) tadidy--gap half)))
         (gy (+ (plist-get item :y) (plist-get item :h))))
    (setq tadidy--keys nil
          tadidy--jump-press nil
          tadidy--latch nil
          tadidy--at id
          tadidy--goal (list :id id :x gx :side side :time 0.0
                             :limit (+ tadidy--auto-time
                                       (/ (abs (- gx x)) tadidy-motion-run-speed))
                             :surface (or (tadidy-motion-surface-at tadidy--world gx gy)
                                          (tadidy-motion-surface-at
                                           tadidy--world (+ (plist-get item :x) half) gy)
                                          tadidy-motion-ground)))
    (tadidy--motion-start)))

(defun tadidy--step (dir)
  "Move to the next item in direction DIR, 1 or -1, by center x.
Start from the current item, else from the player."
  (let* ((cx (lambda (id) (let ((it (tadidy--item id)))
                            (+ (plist-get it :x) (/ (plist-get it :w) 2.0)))))
         (ids (sort (seq-filter #'tadidy--item (hash-table-keys tadidy--nodes))
                    :key (lambda (id) (list (funcall cx id) id))))
         (pos (seq-position ids tadidy--at))
         (px (tadidy-motion-state-x tadidy--body))
         (target (cond (pos (and (>= (+ pos dir) 0) (nth (+ pos dir) ids)))
                       ((> dir 0) (seq-find (lambda (id) (> (funcall cx id) px)) ids))
                       (t (seq-find (lambda (id) (< (funcall cx id) px)) (reverse ids))))))
    (if target
        (tadidy--go target)
      (message (if (> dir 0) "Aucune entrée plus loin" "Aucune entrée avant")))))

(defun tadidy-next ()
  "Move the player to the next entry of the day."
  (interactive)
  (tadidy--step 1))

(defun tadidy-previous ()
  "Move the player to the previous entry of the day."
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
A mouse press on the player or on a badge selects its item and sets
`tadidy--fixed'.  A mouse press that selects one item sets
`tadidy--click'."
  (let* ((ids (rary-selected-nodes))
         (items (delete-dups (delq nil (mapcar #'tadidy--item-id ids)))))
    (cond ((not (equal items ids))
           (when tadidy--dragging
             (setq tadidy--fixed t))
           (rary-select items))
          ((and (= (length ids) 1) tadidy--dragging (not tadidy--quiet))
           (setq tadidy--click (car ids))))))

(defun tadidy-mouse-down (event)
  "Run `rary-mouse-down' for the mouse press EVENT.
A click on an item moves the player to it.  A drag of an item
reschedules its entry: see `tadidy--drop'.  The player and the badges
do not move."
  (interactive "e")
  (setq tadidy--dragging t
        tadidy--fixed nil
        tadidy--click nil
        tadidy--dropped nil)
  (unwind-protect
      (rary-mouse-down event)
    (setq tadidy--dragging nil)
    (when (rary-node "drag")
      (rary-delete-node "drag"))
    (when (and tadidy--click (not tadidy--dropped) (tadidy--item tadidy--click))
      (tadidy--go tadidy--click))))

(defun tadidy--activate (id)
  "Open the entry of item ID in the editor of rary.
This is the only function of `rary-node-activate-functions' in the
game buffer: the node editor of rary-text does not open."
  (when (tadidy--item id)
    (tadidy--show id)))

(defun tadidy-mouse-open (event)
  "Act on the double click EVENT.
On an item, open its entry.  On the background, make an entry at the
time of the point with `org-capture'.  See `tadidy--target'."
  (interactive "e")
  ;; ponytail: rary has no public function for the canvas pixel of an event.
  (pcase-let ((`(,px . ,py) (rary--event-xy event)))
    (cond ((rary--minimap-map px py) nil)
          ((rary-hit px py) (rary-activate event))
          (t (let ((w (rary-pixel-to-world px py)))
               (tadidy--create (tadidy--target (car w) (cdr w))
                               (tadidy--k-date (floor (car w) (tadidy--day-width)))))))))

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
      ('open (tadidy--show id)))))

(defun tadidy--put-back (id)
  "Put node ID back to its place in the scene."
  (when-let* ((n (gethash id tadidy--nodes)))
    (rary-move-node id (plist-get n :x) (plist-get n :y))))

(defun tadidy--target (x y &optional day)
  "Return the time on day index DAY of the world point X, Y.
DAY defaults to the day of X.  The value is minutes after midnight,
rounded to 5 minutes; nil (no time) when Y is above the clouds; `out'
when X is out of the hours of day DAY."
  (let ((dx (- x (* (or day (floor x (tadidy--day-width))) (tadidy--day-width)))))
    (cond ((not (and (<= tadidy-routine-zone dx) (< dx (tadidy--day-width)))) 'out)
          ((< y (- 25 tadidy-float-height)) nil)
          (t (cdr (tadidy-x-time x))))))

(defun tadidy--node-target (id)
  "Return `tadidy--target' at the bottom center of the sprite of node ID.
The day is the day of the node: a drop on another day is out."
  (let ((n (rary-node id)))
    (tadidy--target (+ (rary-node-x n) (/ (rary-node-w n) 2.0))
                    (+ (rary-node-y n) (rary-node-h n))
                    (tadidy--id-day id))))

(defun tadidy--moved (op type id)
  "Follow the drag of item ID.  This is in `rary-change-functions'.
Show the target time above the sprite.  When the drag started on the
player or a badge, keep the item at its place.  OP and TYPE are the
change."
  (when-let* (((and tadidy--dragging (eq op 'update) (eq type 'node)))
              (n (and (tadidy--item id) (gethash id tadidy--nodes)))
              (node (rary-node id))
              ((not (and (= (rary-node-x node) (plist-get n :x))
                         (= (rary-node-y node) (plist-get n :y))))))
    (if tadidy--fixed
        (tadidy--put-back id)
      (let ((x (+ (rary-node-x node) (/ (rary-node-w node) 2.0)))
            (y (- (rary-node-y node) 24))
            (text (format "<span size=\"10pt\" weight=\"bold\" foreground=\"#%06x\">%s</span>"
                          (tadidy--color :hud (tadidy--dark-p))
                          (pcase (tadidy--node-target id)
                            ('out "hors de la journée")
                            ('nil "sans heure")
                            (m (tadidy--hhmm m))))))
        (if (rary-node "drag")
            (progn (rary-move-node "drag" (- x 40) y)
                   (rary-update-node "drag" :text text))
          (apply #'rary-add-node (tadidy--caption "drag" x y 20 text)))))))

(defun tadidy--drop (ids)
  "Reschedule the entry of the dragged item IDS, or put IDS back.
This is in `rary-drop-functions'.  A key during the drag (for example
\`<escape>'), a drag from the player or a badge, and a drag of several
nodes change nothing."
  (setq tadidy--dropped t)
  (cond ((or tadidy--fixed (cdr ids) (not (tadidy--item (car ids))))
         (mapc #'tadidy--put-back ids))
        ((not (mouse-event-p last-input-event))
         (tadidy--put-back (car ids))
         (message "Replanification annulée"))
        (t (tadidy--drop-entry (car ids)))))

(defun tadidy--drop-entry (id)
  "Reschedule the entry of item ID to the place of its node.
The center x of the sprite gives the time and the bottom of the sprite
the height: see `tadidy--target'.  A place out of the hours of the day
changes nothing.  The rules are in `tadidy--retime'."
  (let ((item (tadidy--item id))
        (target (tadidy--node-target id)))
    (cond ((eq target 'out)
           (tadidy--put-back id)
           (message "Hors des heures de la journée : rien ne change"))
          ((equal target (plist-get item :start)) (tadidy--put-back id))
          ((or (plist-get item :habit) (eq (plist-get item :kind) 'sexp))
           (tadidy--put-back id)
           (message "Cette entrée se replanifie dans Org"))
          (t (condition-case err
                 (tadidy--retime id target)
               (error (tadidy--put-back id)
                      (message "%s" (error-message-string err))))))))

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
            `(menu-item "Ouvrir" ,(lambda () (interactive) (tadidy--show id))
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

(defun tadidy--show (id)
  "Open the entry of item ID in the editor of rary, and return the editor.
`rary-text-edit-display' gives the place: by default a floating frame
over the sprite.  The editor has the focus.  At its close, the day
draws again."
  (let* ((item (tadidy--item id))
         (buf (rary-text-edit-entry (plist-get item :marker) nil (plist-get item :title) id)))
    (with-current-buffer buf
      (add-hook 'rary-text-edit-closed-functions #'tadidy--editor-closed nil t))
    ;; A side window makes the board window narrower: keep the player in sight.
    (tadidy--camera)
    buf))

(defun tadidy--editor-closed (_base)
  "Draw the days that changed.  This is in `rary-text-edit-closed-functions'."
  (when-let* ((buf (get-buffer tadidy--buffer)))
    (with-current-buffer buf
      (tadidy--build))))

(defun tadidy-open-entry ()
  "Open the Org entry of the selected item in the editor of rary.
Return the editor buffer."
  (interactive)
  (tadidy--show (tadidy--selected-or-error)))

(defun tadidy--change (id fn)
  "Call FN at the entry of item ID, save, and draw the days that changed.
Save the Org buffer only when it had no changes before.  Only the days
with other entries get new nodes: see `tadidy--build'."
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

(defun tadidy--org-date (date start &optional end)
  "Return DATE (MONTH DAY YEAR) with the time START to END as text.
START and END are minutes after midnight or nil.  The text is for
`org-read-date', for example \"2026-10-08 15:30-16:30\"."
  (pcase-let ((`(,month ,day ,year) date))
    (concat (format "%04d-%02d-%02d" year month day)
            (and start (concat " " (tadidy--hhmm start)))
            (and start end (concat "-" (tadidy--hhmm end))))))

(defun tadidy--stamp-time (stamp start end)
  "Return the Org timestamp STAMP with the time START to END.
START and END are minutes after midnight or nil.  START nil removes
the time.  The date, the day name and the repeater stay."
  (unless (string-match org-ts-regexp0 stamp)
    (error "Not an Org timestamp: %s" stamp))
  (let ((head (or (match-end 5) (match-end 4)))
        (rest (match-end 0)))
    (when (and (match-end 6)
               (eql rest (string-match "-[0-9]\\{1,2\\}:[0-9]\\{2\\}" stamp rest)))
      (setq rest (match-end 0)))
    (concat (substring stamp 0 head)
            (and start (concat " " (tadidy--hhmm start)))
            (and start end (concat "-" (tadidy--hhmm end)))
            (substring stamp rest))))

(defun tadidy--retime-stamp (start end)
  "Set the time START to END in the first active timestamp of the entry at point.
The timestamps of the planning line do not count.  A date range
signals a `user-error'."
  (let ((limit (org-entry-end-position))
        found)
    (org-back-to-heading t)
    (while (and (not found) (re-search-forward org-ts-regexp limit t))
      (setq found (not (save-match-data
                         (save-excursion
                           (beginning-of-line)
                           (looking-at-p org-planning-line-re))))))
    (unless found
      (user-error "Aucun horodatage actif dans l'entrée"))
    (when (or (looking-at-p "--<")
              (save-match-data
                (save-excursion
                  (goto-char (match-beginning 0))
                  (looking-back ">--" (- (point) 3)))))
      (user-error "Plage de dates : modifiez-la dans Org"))
    (replace-match (save-match-data (tadidy--stamp-time (match-string 0) start end)) t t)))

(defun tadidy--retime (id start)
  "Give the entry of item ID the time START on the day, or no time.
START is minutes after midnight, or nil to remove the time.  The
duration stays.  The Org command depends on the kind of the entry:
SCHEDULED uses `org-schedule' and a deadline uses `org-deadline', with
the date of the buffer.  An active timestamp gets the new time, as
`org-timestamp' does.  The date is the day of the item.  Then save,
draw the days that changed and show the key."
  (let* ((item (tadidy--item id))
         (old (plist-get item :start))
         (duration (and start old (plist-get item :end) (- (plist-get item :end) old)))
         (start (and start (min start (- (* 24 60) 5 (or duration 0)))))
         (end (and duration (+ start duration)))
         (date (tadidy--org-date (tadidy--k-date (tadidy--id-day id)) start end))
         (command (pcase (plist-get item :kind)
                    ('scheduled 'org-schedule)
                    ('deadline 'org-deadline)
                    (_ 'org-timestamp))))
    (tadidy--change id (lambda ()
                         (if (eq command 'org-timestamp)
                             (tadidy--retime-stamp start end)
                           (funcall command nil date))))
    (message "%s Dans Org : %s"
             (if start (format "Replanifié à %s." (tadidy--hhmm start)) "Heure retirée.")
             (substitute-command-keys (format "\\<org-mode-map>\\[%s]" command)))))

(defun tadidy--capture-target ()
  "Return the capture target of the new entries.  See `tadidy-capture-target'."
  (or tadidy-capture-target
      (let ((files (org-agenda-files t))
            (notes (and org-default-notes-file (expand-file-name org-default-notes-file))))
        (list 'file (if (or (member notes files) (not files)) notes (car files))))))

(defun tadidy--create (minutes &optional date)
  "Make a TODO entry on DATE with `org-capture'.
DATE defaults to the day of the player.  MINUTES is the time, minutes
after midnight, or nil or `out' for no time.  A temporary template
gives the entry: the variable `org-capture-templates' of the user does
not change.  After the capture, the day draws again."
  (let* ((board (current-buffer))
         (minutes (and (numberp minutes) minutes))
         (time (pcase-let ((`(,month ,day ,year) (or date tadidy--date)))
                 (encode-time (list 0 (% (or minutes 0) 60) (/ (or minutes 0) 60) day month year))))
         (org-capture-templates
          `(("tadidy" "Tadidy" entry ,(tadidy--capture-target)
             ,(concat "* TODO %?\nSCHEDULED: "
                      (format-time-string (org-time-stamp-format minutes) time))
             :after-finalize
             ,(lambda ()
                (when (buffer-live-p board)
                  (with-current-buffer board
                    (tadidy--build)))
                (unless org-note-abort
                  (message "Créée. Dans Org : %s" (substitute-command-keys "\\[org-capture]")))))))
         (org-capture-templates-contexts nil))
    (org-capture nil "tadidy")))

(defun tadidy-capture ()
  "Make a TODO entry at the time of the player with `org-capture'.
On a cloud, or out of the hours of the day, the entry has no time."
  (interactive)
  (tadidy--create (tadidy--target (tadidy-motion-state-x tadidy--body)
                                  (tadidy-motion-state-y tadidy--body))))

(defun tadidy-done ()
  "Mark the entry of the selected item as done with `org-todo'.
Save the Org buffer when it had no changes before.  A habit gets its
next date, as in Org."
  (interactive)
  (tadidy--done (tadidy--selected-or-error)))

(defun tadidy-refresh ()
  "Read the loaded days from Org again and draw them."
  (interactive)
  (tadidy--build t))

(defun tadidy-goto (date)
  "Show DATE (MONTH DAY YEAR).  The player goes to the start of the day.
When DATE is a loaded day, the player and the view glide there.  Else
the road starts again at DATE: it becomes the day index 0."
  (let ((k (and tadidy--days (- (calendar-absolute-from-gregorian date) tadidy--origin))))
    (if (and k (not tadidy--week) (gethash k tadidy--days))
        (tadidy--teleport k t)
      (tadidy--reset date))))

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

;;;;; Live update

(defconst tadidy--watch-hooks '(after-change-functions after-save-hook after-revert-hook)
  "Local hooks of the agenda buffers that start a new scene.")

(defun tadidy--watch ()
  "Watch the buffers of the agenda files: a change draws the day again."
  (dolist (file (org-agenda-files t))
    (when-let* ((buf (find-buffer-visiting file)))
      (with-current-buffer buf
        (dolist (hook tadidy--watch-hooks)
          (add-hook hook #'tadidy--source-changed nil t))))))

(defun tadidy--unwatch ()
  "Stop the watch of all buffers and cancel the next scene.
This is in `kill-buffer-hook' of the game buffer."
  (when (timerp tadidy--live-timer)
    (cancel-timer tadidy--live-timer)
    (setq tadidy--live-timer nil))
  (dolist (buf (buffer-list))
    (with-current-buffer buf
      (dolist (hook tadidy--watch-hooks)
        (remove-hook hook #'tadidy--source-changed t)))))

(defun tadidy--source-changed (&rest _)
  "Draw the day again after `tadidy--live-delay' seconds of idle time.
A new change starts the delay again."
  (when (get-buffer tadidy--buffer)
    (tadidy--live-schedule t)))

;; Keep the watch when the agenda buffer changes its major mode, for
;; example at a revert.
(put 'tadidy--source-changed 'permanent-local-hook t)

(defun tadidy--live-schedule (idle)
  "Start the timer of the next scene, in `tadidy--live-delay' seconds.
IDLE non-nil means seconds of idle time."
  (when (timerp tadidy--live-timer)
    (cancel-timer tadidy--live-timer))
  (setq tadidy--live-timer
        (funcall (if idle #'run-with-idle-timer #'run-with-timer)
                 tadidy--live-delay nil #'tadidy--live-update)))

(defun tadidy--live-update ()
  "Draw the days that changed.
During a drag or an automatic walk, try again later: the scene does
not change under the pointer or under the player."
  (setq tadidy--live-timer nil)
  (when-let* ((buf (get-buffer tadidy--buffer)))
    (with-current-buffer buf
      (if (or tadidy--dragging tadidy--goal)
          (tadidy--live-schedule nil)
        (tadidy--build)))))

;;;;; Week view

;; The week view is a semantic zoom of the road: the camera goes back
;; to show the 7 days from Monday to Sunday.  Each day of the week
;; view is light: a label, up to 6 large images and a gauge, on a
;; simple decor.  The days of the game go away at the start of the
;; zoom out, and come back at the end of the zoom in.

(declare-function tadidy-month-entries "tadidy-month" (days &optional files deadline))
(declare-function tadidy-month--victory "tadidy-month" (entry))
(autoload 'tadidy-month-open-from-road "tadidy-month" nil t)

(defconst tadidy--week-seconds 0.6
  "Time in seconds of the zoom between the game and the week view.")

(defconst tadidy--week-image 560
  "Size in world units of an image of the week view.")

(defun tadidy--monday (k)
  "Return the day index of the Monday on or before day index K."
  (- k (mod (+ (mod (tadidy--k-abs k) 7) 6) 7)))

(defun tadidy--week-images (entries)
  "Return up to 6 asset symbols for the ENTRIES of one day, as the month view does.
First the done entries (their victory asset), then the monsters, then
the open appointments."
  (let ((open (seq-remove (lambda (e) (plist-get e :done)) entries)))
    (take 6 (append (mapcar #'tadidy-month--victory (seq-filter (lambda (e) (plist-get e :done)) entries))
                    (seq-filter (lambda (a) (eq a 'monster)) (mapcar #'tadidy-asset-for open))
                    (mapcar #'tadidy-asset-for
                            (seq-filter (lambda (e) (eq (plist-get e :kind) 'timestamp)) open))))))

(defun tadidy--load-light (k entries)
  "Add the nodes of day K with its ENTRIES, at the level of detail of the week.
The nodes are a label, for example \"Lun 30\", and up to 6 images in
two rows on the ground, larger than in the game: see
`tadidy--week-images'.  The record of the day has :lod `week', :ids,
and :total and :done for the gauge of `tadidy--week-decor'."
  (let* ((dark (tadidy--dark-p))
         (date (tadidy--k-date k))
         (prefix (tadidy--prefix k))
         (w (tadidy--day-width))
         (xc (+ (* k w) (/ w 2.0)))
         (size tadidy--week-image)
         (step (+ size 60))
         (images (tadidy--week-images entries))
         (nodes (list (list :id (concat prefix "label") :kind 'caption
                            :x (- xc 900) :y -2000 :w 1800 :h 300 :title ""
                            :text (format "<span size=\"150pt\" weight=\"bold\" foreground=\"#%06x\">%s %d</span>"
                                          (tadidy--color :hud dark)
                                          (substring (aref tadidy--day-names (calendar-day-of-week date)) 0 3)
                                          (nth 1 date))
                            :format 'tadidy-markup :data (list :day k)))))
    (cl-loop for asset in images
             for i from 0
             ;; Three images on the ground, then three above them.
             for row = (/ i 3)
             for count = (min 3 (- (length images) (* 3 row)))
             for col = (- (% i 3) (/ (1- count) 2.0))
             do (push (list :id (format "%sw%d" prefix i) :kind 'image
                            :x (- (+ xc (* col step)) (/ size 2.0)) :y (- (+ size (* row step)))
                            :w size :h size :title "" :image (tadidy-asset-file asset dark)
                            :data (list :day k))
                      nodes))
    (setq nodes (nreverse nodes))
    (dolist (n nodes)
      (puthash (plist-get n :id) n tadidy--nodes))
    (let ((rary-inhibit-change-hooks t))
      (rary-add-nodes nodes))
    (puthash k (list :lod 'week :ids (mapcar (lambda (n) (plist-get n :id)) nodes)
                     :total (length entries)
                     :done (seq-count (lambda (e) (plist-get e :done)) entries))
             tadidy--days)))

(defun tadidy--week-decor ()
  "Return the decor of the week view.
A hill for each day, a light box behind the selected day, the ground,
and a gauge of the done entries under each day with entries."
  (let* ((dark (tadidy--dark-p))
         (c (lambda (key) (tadidy--color key dark)))
         (w (tadidy--day-width))
         (first tadidy--week-first)
         (x0 (- (* w first) 1e5))
         (x1 (+ (* w (+ first 7)) 1e5))
         items)
    (cl-flet ((add (kind coords fill) (push (list 'back kind coords fill 1.0 'over) items)))
      (dotimes (i 7)
        (let ((a (* w (+ first i))))
          (add 'path (append (mapcan (lambda (j)
                                       (list (+ a (* j (/ w 24.0)))
                                             (- (+ 160 (* 1300 (sin (* float-pi (/ j 24.0))))))))
                                     (number-sequence 0 24))
                             (list (+ a w) 300 a 300))
               (list (tadidy--day-hue :leaf 7 (tadidy--k-abs (+ first i)) dark) (funcall c :mid-a)))))
      (let ((a (* w tadidy--week-day)))
        (add 'rect (list (+ a 60) -2150 (+ a w -60) 420 120)
             (list (funcall c :cream) (if dark 0.14 0.35))))
      (add 'rect (list x0 0 x1 1e6 0) (list (funcall c :wood) 1.0))
      (add 'rect (list x0 0 x1 1e6 0)
           (list 'linear 0 0 0 220 (funcall c :ink) (funcall c :dirt-a0)
                 (funcall c :ink) (funcall c :dirt-a1)))
      (add 'rect (list x0 -2 x1 14 0) (list (funcall c :leaf) 1.0))
      (add 'rect (list x0 -2 x1 0 0) (list (funcall c :cream) 0.35))
      (dotimes (i 7)
        (let* ((day (gethash (+ first i) tadidy--days))
               (total (or (plist-get day :total) 0))
               (gx0 (+ (* w (+ first i)) (/ w 2.0) -700)))
          (when (> total 0)
            (add 'rect (list gx0 160 (+ gx0 1400) 230 35)
                 (list (funcall c (if dark :cream :ink)) (if dark 0.18 0.12)))
            (when (> (plist-get day :done) 0)
              (add 'rect (list gx0 160 (+ gx0 (* 1400 (/ (plist-get day :done) (float total)))) 230 35)
                   (list (funcall c :done) 1.0)))))))
    (nreverse items)))

(defun tadidy--week-title ()
  "Return the title of the week view, for example \"Semaine du lundi 30 novembre\"."
  (let ((text (tadidy--date-text (tadidy--k-date tadidy--week-first))))
    (concat "Semaine du " (downcase (substring text 0 1)) (substring text 1))))

(defun tadidy--week-help-line ()
  "Return the help line of the week view."
  "←→ choisir un jour · RET ouvrir le jour · f b semaine · w retour au jeu · m mois")

(defun tadidy--week-describe (k)
  "Return the text of day K of the week view: its date and its done entries."
  (let ((day (gethash k tadidy--days)))
    (concat (tadidy--date-text (tadidy--k-date k)) " · "
            (pcase (plist-get day :total)
              ((or 'nil 0) "rien de prévu")
              (total (format "%d/%d %s" (plist-get day :done) total
                             (if (> (plist-get day :done) 1) "faits" "fait")))))))

(defun tadidy--week-view-of ()
  "Return the view (X Y ZOOM) of the 7 days of the week view, or nil.
The zoom is at least 0.1, the lowest zoom of rary."
  (when-let* ((win (get-buffer-window nil t)))
    (let* ((w (tadidy--day-width))
           (pw (window-body-width win t))
           (zoom (max 0.1 (/ pw (+ (* 7 w) 300.0)))))
      ;; ponytail: under 1668 pixels the zoom of 0.1 cuts a part of
      ;; Monday morning and of Sunday night.  Lower the limit of rary to
      ;; show all of it.
      ;; The ground at 72% of the height, as in the game.
      (list (- (* w (+ tadidy--week-first 3.5)) (/ pw 2.0 zoom))
            (- (* 0.72 (/ (window-body-height win t) zoom)))
            zoom))))

(defun tadidy--week-show (first)
  "Show the light days of the week that starts on day index FIRST.
The days of the game go away.  The entries come from the cache of the
month view: `tadidy-month-entries'."
  (mapc #'tadidy--unload-day (hash-table-keys tadidy--days))
  (setq tadidy--week-first first)
  (pcase-dolist (`(,abs . ,entries)
                 (tadidy-month-entries (number-sequence (tadidy--k-abs first) (tadidy--k-abs (+ first 6)))))
    (tadidy--load-light (- abs tadidy--origin) entries))
  (tadidy--refresh-scene))

(defun tadidy--week-open ()
  "Show the week view of the day of the player, with a zoom out.
The level of detail changes at the start of the zoom."
  (require 'tadidy-month)
  (rary-stop-animation 'tadidy-motion)
  (when (timerp tadidy--sync-timer)
    (cancel-timer tadidy--sync-timer)
    (setq tadidy--sync-timer nil))
  (setq tadidy--keys nil
        tadidy--goal nil
        tadidy--latch nil
        tadidy--intent-function nil
        tadidy--week 'open
        tadidy--week-day tadidy--day)
  (rary-hide-popover)
  (rary-select nil)
  (tadidy-week-mode 1)
  ;; The labels of the week are small on the screen: no bars.
  (rary-set-text-min-px 0)
  (tadidy--week-show (tadidy--monday tadidy--day))
  (tadidy--set-hud)
  (pcase (tadidy--week-view-of)
    (`(,x ,y ,zoom) (rary-animate-view x y zoom tadidy--week-seconds)))
  (message "%s" (tadidy--week-describe tadidy--week-day)))

(defun tadidy--week-close (k)
  "Zoom back to the game on day K.
On another day than the day of the player, the player goes to the
start of day K.  The days of the game come at the end of the zoom."
  (when (eq tadidy--week 'open)
    (setq tadidy--week 'closing)
    (let ((same (= k tadidy--day)))
      (unless same
        (tadidy--put-player k))
      (let ((view (if same
                      (tadidy--camera-target (or (tadidy--game-zoom) 1.0))
                    (tadidy--start-view-of k))))
        (if (and rary-animate view (get-buffer-window nil t))
            (progn (apply #'rary-animate-view (append view (list tadidy--week-seconds)))
                   (setq tadidy--week-timer
                         (run-with-timer tadidy--week-seconds nil #'tadidy--week-end (current-buffer) view)))
          (tadidy--week-end (current-buffer) view))))))

(defun tadidy--week-end (buf view)
  "End the week view in BUF: show the days of the game and set VIEW.
VIEW is (X Y ZOOM) or nil."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      (setq tadidy--week-timer nil
            tadidy--week nil)
      (tadidy-week-mode -1)
      (mapc #'tadidy--unload-day (hash-table-keys tadidy--days))
      (rary-set-text-min-px 4)
      (dolist (d (list (1- tadidy--day) tadidy--day (1+ tadidy--day)))
        (tadidy--load-day d (tadidy-day-entries (tadidy--k-date d))))
      (tadidy--refresh-scene)
      (tadidy--set-hud)
      (when view
        (apply #'rary-set-view view))
      (tadidy--sync-later))))

(defun tadidy--week-select (k)
  "Select day K in the week view.  A day of another week shows that week."
  (when (eq tadidy--week 'open)
    (setq tadidy--week-day k)
    (if (<= tadidy--week-first k (+ tadidy--week-first 6))
        (rary-set-decor (tadidy--week-decor))
      (tadidy--week-show (tadidy--monday k))
      (tadidy--set-hud)
      (pcase (tadidy--week-view-of)
        (`(,x ,y ,zoom) (rary-animate-view x y zoom 0.3))))
    (message "%s" (tadidy--week-describe k))))

(defun tadidy--focus-date ()
  "Return the date of the road: the selected day of the week view, else the
day of the player.  The month view opens on this date."
  (if tadidy--week (tadidy--k-date tadidy--week-day) tadidy--date))

(defun tadidy-week ()
  "Show the week of the day of the player, from Monday to Sunday.
In the week view, go back to the game on the selected day."
  (interactive)
  (pcase tadidy--week
    ('nil (tadidy--week-open))
    ('open (tadidy--week-close tadidy--week-day))))

(defun tadidy-zoom-out ()
  "Show the week view.  In the week view, do nothing."
  (interactive)
  (unless tadidy--week
    (tadidy--week-open)))

(defun tadidy-zoom-in ()
  "Go back to the game on the selected day of the week view.
In the game, do nothing: the game has one zoom."
  (interactive)
  (when (eq tadidy--week 'open)
    (tadidy--week-close tadidy--week-day)))

(defun tadidy-wheel (event)
  "Zoom with the wheel EVENT: down shows the week, up goes back to the game.
Other wheel events pan the view, as `rary-wheel' does."
  (interactive "e")
  (pcase (and (not (memq 'shift (event-modifiers event))) (event-basic-type event))
    ((or 'wheel-down 'mouse-5) (tadidy-zoom-out))
    ((or 'wheel-up 'mouse-4) (tadidy-zoom-in))
    (_ (rary-wheel event))))

(defun tadidy-week-next-day ()
  "Select the next day in the week view."
  (interactive)
  (tadidy--week-select (1+ tadidy--week-day)))

(defun tadidy-week-previous-day ()
  "Select the previous day in the week view."
  (interactive)
  (tadidy--week-select (1- tadidy--week-day)))

(defun tadidy-week-next-week ()
  "Show the next week and select the same day of the week."
  (interactive)
  (tadidy--week-select (+ tadidy--week-day 7)))

(defun tadidy-week-previous-week ()
  "Show the previous week and select the same day of the week."
  (interactive)
  (tadidy--week-select (- tadidy--week-day 7)))

(defun tadidy-week-today ()
  "Show the week of today and select today."
  (interactive)
  (tadidy--week-select (- (calendar-absolute-from-gregorian (calendar-current-date)) tadidy--origin)))

(defun tadidy-week-goto-date ()
  "Read a date with `org-read-date', show its week and select it."
  (interactive)
  (pcase-let ((`(,_ ,_ ,_ ,day ,month ,year) (decode-time (org-read-date nil t))))
    (tadidy--week-select (- (calendar-absolute-from-gregorian (list month day year)) tadidy--origin))))

(defun tadidy-week-open-day ()
  "Go back to the game on the selected day of the week view."
  (interactive)
  (tadidy--week-close tadidy--week-day))

(defun tadidy-week-ignore ()
  "Tell that the keys of the game do not work in the week view."
  (interactive)
  (message "Vue semaine : RET ouvre le jour choisi, w revient au jeu"))

(defun tadidy--week-event-day (event)
  "Return the day index of the week view under the mouse EVENT, or nil."
  ;; ponytail: rary has no public function for the canvas pixel of an event.
  (pcase-let* ((`(,px . ,py) (rary--event-xy event))
               (k (floor (car (rary-pixel-to-world px py)) (tadidy--day-width))))
    (and (<= tadidy--week-first k (+ tadidy--week-first 6)) k)))

(defun tadidy-week-mouse (event)
  "Select the day under the mouse press EVENT in the week view."
  (interactive "e")
  (when-let* ((k (tadidy--week-event-day event)))
    (tadidy--week-select k)))

(defun tadidy-week-mouse-open (event)
  "Go back to the game on the day under the double click EVENT."
  (interactive "e")
  (when-let* ((k (tadidy--week-event-day event)))
    (setq tadidy--week-day k)
    (tadidy--week-close k)))

(defvar-keymap tadidy-week-mode-map
  :doc "Keys of the week view of Tadidy."
  "<remap> <tadidy-right>" #'tadidy-week-next-day
  "<remap> <tadidy-left>" #'tadidy-week-previous-day
  "<remap> <tadidy-next-day>" #'tadidy-week-next-week
  "<remap> <tadidy-previous-day>" #'tadidy-week-previous-week
  "<remap> <tadidy-today>" #'tadidy-week-today
  "<remap> <tadidy-goto-date>" #'tadidy-week-goto-date
  "<remap> <tadidy-jump>" #'tadidy-week-ignore
  "<remap> <tadidy-up>" #'tadidy-week-ignore
  "<remap> <tadidy-down>" #'tadidy-week-ignore
  "<remap> <tadidy-next>" #'tadidy-week-ignore
  "<remap> <tadidy-previous>" #'tadidy-week-ignore
  "<remap> <tadidy-done>" #'tadidy-week-ignore
  "<remap> <tadidy-capture>" #'tadidy-week-ignore
  "RET" #'tadidy-week-open-day
  "<down-mouse-1>" #'tadidy-week-mouse
  "<mouse-1>" #'ignore
  "<drag-mouse-1>" #'ignore
  "<double-mouse-1>" #'tadidy-week-mouse-open)

(define-minor-mode tadidy-week-mode
  "Minor mode of the week view of the game buffer of `tadidy'.
The week view shows the 7 days of a week, from Monday to Sunday.
Each day has its label, up to 6 images (the done entries, then the
heavy tasks, then the appointments) and a gauge of the done entries.

Keys:
- \\[tadidy-week-previous-day] and \\[tadidy-week-next-day] select a day.  \\[tadidy-week-previous-week] and \\[tadidy-week-next-week] show the
  previous and the next week, \\[tadidy-week-today] the week of today, \\[tadidy-week-goto-date] the week of a date.
- \\[tadidy-week-open-day], \\[tadidy-week] or \\`+' go back to the game on the selected day.
- \\[tadidy-month-open-from-road] shows the month of the selected day.
- A click selects a day.  A double click opens it.

The game buffer turns this mode on and off itself."
  :lighter " Semaine")

;;;;; Mode

(define-derived-mode tadidy-mode rary-mode "Tadidy"
  "Major mode that shows the Org agenda as a platform game.
The days follow one another on a road without end: the evening of a
day goes on with the morning of the next day.  The date at the top
changes when the player passes midnight.  Only the day of the player
and its neighbors have nodes: the next day loads before the player
gets to it, and the far days go away.

Org is the only source of data.  Each verb runs the Org command on
the entry, then draws the days that changed.  A change in an agenda
buffer, a save or a revert draws the days that changed after a short
idle time.

Keys:
- \\`<right>' and \\`<left>' (or \\[tadidy-right] and \\[tadidy-left]) run while the key is
  down.  \\[tadidy-jump] jumps: hold it down for a high jump.  \\`<up>' climbs a
  ladder, or jumps without a ladder.  \\`<down>' goes down a ladder, or
  goes down through a platform or a cloud.  With the key tracking of
  rary (a pgtk Emacs), two keys work together and a short press of the
  jump key gives a low jump.  Else Emacs sees only the repeats of the
  last key: see `tadidy-key-repeat-delay'.
- \\[tadidy-next] and \\[tadidy-previous] move the player to the next and the previous entry.
- The entry near the player is the selected item.
- \\[rary-activate] opens the entry of the selected item in the editor of rary:
  a floating frame over the sprite.  In the editor, \\`C-c C-d' moves it
  to the right, to the bottom, then back to the floating frame.  The
  header line has the buttons Save, Cancel and Move.  A press out of
  the floating frame saves and closes it.
- \\[tadidy-done] marks the entry as done, as `org-todo'.
- \\[tadidy-capture] makes a TODO entry at the time of the player, with `org-capture'.
- \\[tadidy-next-day] and \\[tadidy-previous-day] take the player to the start of the next and the
  previous day.  \\[tadidy-today] goes to today, \\[tadidy-goto-date] reads a date.  A far
  day starts the road again at that day.  \\[tadidy-refresh] reads the days again.
- \\[tadidy-week] shows the week: the camera goes back to show the 7 days from
  Monday to Sunday, each with its main images and a gauge.  \\`-' and the
  wheel down do the same.  See `tadidy-week-mode'.  \\[tadidy-week], \\`+', the
  wheel up or \\`RET' go back to the game on the selected day.
- \\[tadidy-month-open-from-road] shows the month of the day, see `tadidy-month'.

Mouse:
- Click an item: the player goes to it.  Double click an item to open
  its entry.
- Drag an item and release it to reschedule its entry: the x of the
  sprite gives the time, the duration stays.  Above the clouds, the
  entry has no time.  \\`<escape>' during the drag, or a release out of
  the hours of the day, changes nothing.
- Double click the ground to make an entry at that time, the sky or a
  cloud to make an entry without time.
- Point at an item to see its popover: the full title, the time, the
  place, and the buttons done, reschedule and open.
- The right button opens the menu of the item or of the day.

The edit commands of rary do nothing here.

\\{tadidy-mode-map}"
  (setq-local rary-inhibit-undo t)
  (setq-local rary-theme-function #'tadidy--theme)
  (rary-refresh-theme)
  (setq tadidy--nodes (make-hash-table :test #'equal))
  ;; Without the global functions of rary-text: its node editor and its
  ;; menu items are for cards, not for the sprites.
  (setq-local rary-node-activate-functions (list #'tadidy--activate))
  (setq-local rary-context-menu-functions (list #'tadidy--menu))
  (add-hook 'rary-selection-changed-hook #'tadidy--selection-changed nil t)
  (add-hook 'rary-hover-functions #'tadidy--hover nil t)
  (add-hook 'rary-popover-functions #'tadidy--popover-click nil t)
  (add-hook 'rary-drop-functions #'tadidy--drop nil t)
  (add-hook 'rary-change-functions #'tadidy--moved nil t)
  (add-hook 'post-command-hook #'tadidy--raise-player nil t)
  (add-hook 'kill-buffer-hook #'tadidy--unwatch nil t)
  (add-hook 'kill-buffer-hook #'tadidy--stop-keys nil t)
  (tadidy--track t)
  (add-function :after after-focus-change-function #'tadidy--focus-changed)
  (unless (or noninteractive (timerp tadidy--idle-timer))
    (setq tadidy--idle-timer (run-with-timer tadidy-motion-idle-time tadidy-motion-idle-time
                                             #'tadidy--idle-tick (current-buffer)))))

(defun tadidy--stop-keys ()
  "Stop the key tracking, the focus function, the rest images, the
timers of the road and the delay of the garbage collection.  This is
in `kill-buffer-hook' of the game buffer."
  (tadidy--cancel-timers)
  (tadidy--hold-gc nil)
  (tadidy--track nil)
  (remove-function after-focus-change-function #'tadidy--focus-changed)
  (when (timerp tadidy--idle-timer)
    (cancel-timer tadidy--idle-timer)
    (setq tadidy--idle-timer nil)))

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
