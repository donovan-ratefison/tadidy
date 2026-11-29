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
  '((person 80 . 140) (phone 90 . 170) (mailbox 70 . 110)
    (clinic 180 . 170) (restaurant 200 . 170) (monster 150 . 150)
    (routine 80 . 100) (task 80 . 90) (player 70 . 120))
  "Alist of asset symbol to sprite size (W . H) in world units.")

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

(defcustom tadidy-hour-width 240
  "Width of one hour in world units."
  :type 'natnum)

(defcustom tadidy-day-start 6
  "First hour of the hours zone."
  :type 'natnum)

(defcustom tadidy-day-end 23
  "Last hour of the hours zone."
  :type 'natnum)

(defcustom tadidy-level-height 220
  "Height between two platform levels in world units."
  :type 'natnum)

(defcustom tadidy-float-height 320
  "Height above the ground of the bottom of floating entries."
  :type 'natnum)

(defcustom tadidy-routine-step 110
  "Horizontal step between two routines in world units."
  :type 'natnum)

(defcustom tadidy-default-duration 30
  "Duration in minutes of a timed entry without an end."
  :type 'natnum)

(defcustom tadidy-routine-zone 600
  "Width of the routines zone at the start of each day."
  :type 'natnum)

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

(defun tadidy--entry (item)
  "Return the entry plist for the agenda string ITEM.
Return nil if ITEM has no heading."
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
        (list :marker (copy-marker hd)
              :title (substring-no-properties
                      (org-link-display-format (org-get-heading t t t t)))
              :start start
              :end (and start duration (+ start (round duration)))
              :tags (mapcar (lambda (tag) (downcase (substring-no-properties tag)))
                            (org-get-tags))
              :todo (get-text-property 0 'todo-state item)
              :done (and (org-entry-is-done-p) t)
              :effort (and effort (round effort))
              :priority (org-element-property :priority (org-element-at-point))
              :habit (org-is-habit-p)
              :location (org-entry-get nil "LOCATION")
              :person (org-entry-get nil "PERSON")
              :links (tadidy--links)
              :kind (tadidy--kind (get-text-property 0 'type item)))))))

(defun tadidy-day-entries (date &optional files)
  "Return the agenda entries of DATE as a list of plists.
DATE is a calendar date (MONTH DAY YEAR).  FILES is a list of Org
files.  The default is the value of the function `org-agenda-files'.
Each heading gives one entry.  The entries sort by start time, then
by title.  Entries without start time come last."
  (let ((files (or files (org-agenda-files)))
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
            (when-let* ((new (tadidy--entry item)))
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
        (and (plist-get entry :habit) 'routine)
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
        'task)))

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
        (when (> level 0)
          (let* ((pw (max (- xe xs) (+ w 20)))
                 (px (if (> pw (- xe xs)) (- xs (/ pw 2)) xs)))
            (push (list px ground pw) platforms)
            (push (list px ground (+ ground tadidy-level-height)) ladders)
            (setq left (min left px) right (max right (+ px pw)))))
        (push (cons left right) busy)))
    ;; Floating entries: by priority, in the largest free range.
    (dolist (it (sort (seq-remove (lambda (it) (plist-get it :x)) items)
                      :key (lambda (it) (or (plist-get it :priority) most-positive-fixnum))))
      (let* ((w (plist-get it :w))
             (gap (tadidy--largest-gap busy hx0 hx1))
             (x (if (>= (- (cdr gap) (car gap)) (+ w 40))
                    (- (/ (+ (car gap) (cdr gap)) 2) (/ w 2))
                  (prog1 overflow-x (setq overflow-x (+ overflow-x w 40))))))
        (push (cons x (+ x w)) busy)
        (tadidy--put it :x x :y (- (+ tadidy-float-height (plist-get it :h)))
                     :floating t)))
    (list :items items
          :platforms (nreverse platforms)
          :ladders (nreverse ladders)
          :x0 x0
          :x1 (apply #'max hx1 (mapcar (lambda (it) (+ (plist-get it :x) (plist-get it :w)))
                                       items)))))

;;;; Scene

(defconst tadidy--palettes
  '((light :ink #x334155 :done #x16a34a :monster #xb91c1c
           :ground #x86b26b :grass #xa3c98a :routine-ground #x7aa35f :tick #x3f6212
           :wood #x92400e :wood-edge #xb45309 :cloud #xf8fafc :player #x2563eb
           ;; Sky (TOP . BOTTOM) for each day of the week, Sunday first.
           :skies [(#xe879f9 . #xfae8ff) (#x60a5fa . #xdbeafe) (#x818cf8 . #xe0e7ff)
                   (#xa78bfa . #xede9fe) (#x2dd4bf . #xccfbf1) (#x22d3ee . #xcffafe)
                   (#x38bdf8 . #xe0f2fe)])
    (dark :ink #xcbd5e1 :done #x4ade80 :monster #xf87171
          :ground #x1f3a26 :grass #x2d5236 :routine-ground #x1a3121 :tick #x4b7a55
          :wood #xb45309 :wood-edge #xd97706 :cloud #x475569 :player #x60a5fa
          :skies [(#x1a0820 . #x701a75) (#x0b1120 . #x1e3a8a) (#x0f0d24 . #x312e81)
                  (#x140b24 . #x4c1d95) (#x041714 . #x134e4a) (#x031519 . #x164e63)
                  (#x06121f . #x0c4a6e)]))
  "Colors #xRRGGBB of the scene for the light and the dark theme.")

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

(defun tadidy-scene (layout date &optional dark)
  "Return the scene of LAYOUT as data, without side effects.
LAYOUT is a value of `tadidy-layout'.  DATE is (MONTH DAY YEAR).
DARK non-nil gives the colors of the dark theme.  The value is
\(:nodes NODES :backdrop RECTS :hud ITEMS).
NODES is a list of node plists for `rary-add-node', with the extra
keys :image and :tint.  RECTS is a list of (X0 Y0 X1 Y1 TOP BOTTOM)
in world units, from the back to the front.  ITEMS is a list of
\(TEXT FX PY ALIGN SIZE COLOR)."
  (let* ((pal (alist-get (if dark 'dark 'light) tadidy--palettes))
         (color (lambda (key) (plist-get pal key)))
         (x0 (plist-get layout :x0))
         (x1 (plist-get layout :x1))
         (wx0 (- x0 4000))
         (wx1 (+ x1 4000))
         (sky (aref (funcall color :skies) (calendar-day-of-week date)))
         (hours (mapcar (lambda (h) (cons h (+ x0 (tadidy-time-x (* 60 h)))))
                        (number-sequence tadidy-day-start tadidy-day-end)))
         (flat (lambda (ax ay bx by key)
                 (let ((c (funcall color key))) (list ax ay bx by c c))))
         (i -1)
         nodes rects)
    ;; Entries.
    (dolist (it (plist-get layout :items))
      (push (list :id (format "e%d" (setq i (1+ i))) :kind 'image
                  :x (plist-get it :x) :y (plist-get it :y)
                  :w (plist-get it :w) :h (plist-get it :h)
                  :title (or (plist-get it :label) "")
                  :image (tadidy-asset-file (plist-get it :asset))
                  :tint (funcall color (cond ((plist-get it :done) :done)
                                             ((eq (plist-get it :asset) 'monster) :monster)
                                             (t :ink)))
                  :data (list :entry it))
            nodes))
    ;; Hour labels below the ground.
    (pcase-dolist (`(,h . ,x) hours)
      (push (list :id (format "h%d" h) :kind 'text :x (- x 30) :y 34 :w 60 :h 40
                  :title "" :text (format "%d h" h))
            nodes))
    ;; Backdrop, from the back to the front.
    (push (list wx0 -2400 wx1 0 (car sky) (cdr sky)) rects)
    (push (funcall flat wx0 0 wx1 1600 :ground) rects)
    (push (funcall flat x0 0 (+ x0 tadidy-routine-zone) 1600 :routine-ground) rects)
    (push (funcall flat wx0 0 wx1 10 :grass) rects)
    (pcase-dolist (`(,_ . ,x) hours)
      (push (funcall flat (1- x) 0 (+ x 2) 12 :tick) rects))
    (pcase-dolist (`(,x ,y ,w) (plist-get layout :platforms))
      (push (funcall flat x y (+ x w) (+ y 16) :wood) rects)
      (push (funcall flat x y (+ x w) (+ y 4) :wood-edge) rects))
    (pcase-dolist (`(,x ,top ,bottom) (plist-get layout :ladders))
      (push (funcall flat (+ x 8) top (+ x 14) bottom :wood) rects)
      (push (funcall flat (+ x 40) top (+ x 46) bottom :wood) rects)
      (dolist (y (number-sequence (+ top 16) (- bottom 5) 32))
        (push (funcall flat (+ x 8) y (+ x 46) (+ y 5) :wood) rects)))
    (dolist (it (plist-get layout :items))
      (when (plist-get it :floating)
        (let ((x (plist-get it :x)) (bottom (+ (plist-get it :y) (plist-get it :h))))
          (push (funcall flat (- x 12) bottom (+ x (plist-get it :w) 12) (+ bottom 22)
                         :cloud)
                rects))))
    (list :nodes (nreverse nodes)
          :backdrop (nreverse rects)
          :hud (list (list (tadidy--date-text date) 0.5 18 'center 22 nil)))))

;;;; Game

(defvar tadidy--need-graphic t
  "Non-nil means that `tadidy' refuses a frame that is not graphic.
The tests set it to nil.")

(defconst tadidy--buffer "*tadidy*" "Name of the game buffer.")

(defconst tadidy--entry-buffer "*tadidy-entrée*"
  "Name of the indirect buffer that shows one Org entry.")

(defconst tadidy--walk-speed 1100.0 "Walk speed of the player in world units per second.")
(defconst tadidy--jump-time 0.35 "Duration of a jump in seconds.")
(defconst tadidy--jump-height 80 "Height of a jump above the higher surface.")
(defconst tadidy--jump-run 120 "Horizontal length of a jump in world units.")

(defvar-local tadidy--date nil "Date (MONTH DAY YEAR) of the game buffer.")
(defvar-local tadidy--nodes nil
  "Hash table from node ID to the node plist of `tadidy-scene'.")
(defvar-local tadidy--at nil
  "ID of the item where the player is or walks to, or nil at the start.")
(defvar-local tadidy--hovered nil "ID of the item that shows its full title, or nil.")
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

(defun tadidy--describe (item)
  "Return the time range and the full title of ITEM, for the echo area."
  (let ((start (plist-get item :start)) (end (plist-get item :end)))
    (string-join (delq nil (list (and start (concat (tadidy--hhmm start)
                                                    (and end (concat "-" (tadidy--hhmm end)))))
                                 (plist-get item :title)))
                 " ")))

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
  (format "%s marcher   %s ouvrir   %s fait   %s/%s jour   %s aide"
          (tadidy--key 'tadidy-next) (tadidy--key 'rary-activate) (tadidy--key 'tadidy-done)
          (tadidy--key 'tadidy-next-day) (tadidy--key 'tadidy-previous-day)
          (tadidy--key 'describe-mode)))

;;;;; Scene in the board

(defun tadidy--spot (id)
  "Return the top left (X . Y) of the player on item ID.
The player center is on the item center and its feet are on the item bottom."
  (let ((item (tadidy--item id))
        (size (alist-get 'player tadidy--asset-size)))
    (cons (- (+ (plist-get item :x) (/ (plist-get item :w) 2.0)) (/ (car size) 2.0))
          (- (+ (plist-get item :y) (plist-get item :h)) (cdr size)))))

(defun tadidy--build ()
  "Read the day of the buffer and draw its scene again.
Keep the selected item and the player position when their entry
is still in the day."
  (let* ((marker (lambda (id) (and id (tadidy--item id) (plist-get (tadidy--item id) :marker))))
         (selected (funcall marker (tadidy--selected)))
         (at (funcall marker tadidy--at))
         (dark (eq (frame-parameter nil 'background-mode) 'dark))
         (layout (tadidy-layout (tadidy-day-entries tadidy--date)))
         (scene (tadidy-scene layout tadidy--date dark))
         (size (alist-get 'player tadidy--asset-size))
         (find (lambda (m)
                 (and m (seq-some (lambda (n)
                                    (and (equal m (plist-get (plist-get (plist-get n :data) :entry)
                                                             :marker))
                                         (plist-get n :id)))
                                  (plist-get scene :nodes))))))
    (rary-stop-animation 'tadidy-walk)
    (rary-clear)
    (clrhash tadidy--nodes)
    (setq tadidy--hovered nil)
    (rary-set-backdrop (plist-get scene :backdrop))
    (rary-set-hud (append (plist-get scene :hud)
                          (list (list (tadidy--help-line) 0.5 -14 'center 11 nil))))
    (dolist (n (plist-get scene :nodes))
      (puthash (plist-get n :id) n tadidy--nodes)
      (apply #'rary-add-node n))
    (setq tadidy--at (funcall find at))
    (let ((spot (if tadidy--at
                    (tadidy--spot tadidy--at)
                  (cons (- (plist-get layout :x0) (car size) 10) (- (cdr size))))))
      (rary-add-node :id "player" :kind 'image :image (tadidy-asset-file 'player)
                     :x (car spot) :y (cdr spot) :w (car size) :h (cdr size) :title ""
                     :tint (plist-get (alist-get (if dark 'dark 'light) tadidy--palettes) :player)))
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
  "Show 6 hours in the window width, the ground at 72% of the height
and the player at 1/4 of the width."
  (when-let* ((win (get-buffer-window nil t)))
    (let* ((zoom (min 1.5 (max 0.25 (/ (window-body-width win t) (* 6.0 tadidy-hour-width)))))
           (size (tadidy--window-size zoom))
           (p (rary-node "player")))
      (rary-set-view (- (+ (rary-node-x p) (/ (rary-node-w p) 2.0)) (* 0.25 (car size)))
                     (- (* 0.72 (cdr size)))
                     zoom))))

(defun tadidy--follow (surface)
  "Move the view to keep the player in sight.  Keep the zoom.
The player center stays from 20% to 60% of the width.  When SURFACE,
the y of the feet of the player, is out of 30% to 85% of the height,
put it at 72%."
  (when-let* ((size (tadidy--window-size)))
    (pcase-let* ((`(,vx ,vy ,zoom) (rary-view))
                 (`(,w . ,h) size)
                 (p (rary-node "player"))
                 (cx (+ (rary-node-x p) (/ (rary-node-w p) 2.0)))
                 (x (cond ((< cx (+ vx (* 0.2 w))) (- cx (* 0.2 w)))
                          ((> cx (+ vx (* 0.6 w))) (- cx (* 0.6 w)))
                          (t vx)))
                 (y (if (<= 0.3 (/ (- surface vy) h) 0.85) vy (- surface (* 0.72 h)))))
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
The player walks on its surface, then jumps when the item is on a
different surface.  The walk replaces a walk that runs and starts
from the current position."
  (let* ((p (rary-node "player"))
         (ph (rary-node-h p))
         (ax (rary-node-x p))
         (ay (+ (rary-node-y p) ph))
         (spot (tadidy--spot id))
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
         (start (float-time)))
    (setq tadidy--at id)
    (unless (= ax bx)
      (rary-update-node "player" :flip (< dir 0)))
    (rary-run-animation
     'tadidy-walk
     (lambda (now)
       (when now
         (let* ((s (- now start))
                (u (cond ((< s tw) (tadidy--ease (/ s tw)))
                         ((< s (+ tw tj)) (/ (- s tw) tj)))))
           (cond ((< s tw) (rary-move-node "player" (+ ax (* u (- jx ax))) (- ay ph)))
                 (u (rary-move-node "player" (+ jx (* u (- bx jx))) (- (+ ay (* b u) (* a u u)) ph)))
                 (t (rary-move-node "player" bx (- by ph))))
           (tadidy--follow (if (< s tw) ay by))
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
The player stands on the item `tadidy--at', so it gives that item."
  (if (equal id "player") tadidy--at (and (tadidy--item id) id)))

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

(defun tadidy--hover (hit _px _py)
  "Show the full title of the item under the pointer.
HIT is the element under the pointer, as `rary-hit' returns it.  The
player gives the item where it stands.  The item that the pointer
leaves gets its short label again."
  (let ((id (and (eq (car hit) 'node) (tadidy--item-id (cadr hit)))))
    (unless (equal id tadidy--hovered)
      (when (and tadidy--hovered (rary-node tadidy--hovered))
        (rary-update-node tadidy--hovered
                          :title (plist-get (gethash tadidy--hovered tadidy--nodes) :title)))
      (when id
        (rary-update-node id :title (truncate-string-to-width
                                     (plist-get (tadidy--item id) :title) 48 nil nil "…")))
      (setq tadidy--hovered id))))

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
This is in `rary-context-menu-functions'."
  (let ((map (make-sparse-keymap))
        (item (and (eq (car hit) 'node) (tadidy--item (tadidy--item-id (cadr hit))))))
    (if item
        (progn
          (define-key-after map [open]
            '(menu-item "Ouvrir" tadidy-open-entry :keys "\\[rary-activate]"))
          (define-key-after map [done]
            `(menu-item "Fait" tadidy-done :enable ,(not (plist-get item :done))))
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

(defun tadidy-done ()
  "Mark the entry of the selected item as done with `org-todo'.
Save the Org buffer when it had no changes before.  A habit gets its
next date, as in Org."
  (interactive)
  (let* ((m (plist-get (tadidy--item (tadidy--selected-or-error)) :marker))
         (buf (marker-buffer m))
         (modified (buffer-modified-p buf)))
    (org-with-point-at m
      (org-todo 'done))
    (unless modified
      (with-current-buffer buf
        (save-buffer)))
    (tadidy--build)
    (message "Fait. Dans Org : %s" (substitute-command-keys "\\<org-mode-map>\\[org-todo]"))))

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
- Point at an item to see its full title.
- The right button opens the menu of the item or of the day.

The edit commands of rary do nothing here.

\\{tadidy-mode-map}"
  (setq-local rary-inhibit-undo t)
  (setq tadidy--nodes (make-hash-table :test #'equal))
  (add-hook 'rary-selection-changed-hook #'tadidy--selection-changed nil t)
  (add-hook 'rary-node-activate-functions #'tadidy--activate nil t)
  (add-hook 'rary-hover-functions #'tadidy--hover nil t)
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
