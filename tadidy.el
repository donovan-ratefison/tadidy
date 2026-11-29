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
;; This file is the core without display: it reads the entries of a
;; day with the org-agenda functions, selects an asset for each entry
;; and calculates the layout in world units.  The drawing engine is
;; in a different package.

;;; Code:

(require 'org)
(require 'org-agenda)
(require 'org-habit)
(require 'calendar)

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
    (routine 80 . 100) (task 80 . 90))
  "Alist of asset symbol to sprite size (W . H) in world units.")

(defcustom tadidy-asset-directories nil
  "List of directories with asset files.
An asset file is ASSET.svg or ASSET.png, for example person.svg.  A
file in these directories replaces the default asset of the package."
  :type '(repeat directory))

(defconst tadidy--asset-directory
  (expand-file-name "assets" (file-name-directory (macroexp-file-name)))
  "Directory of the default assets.")

(defun tadidy-asset-file (asset)
  "Return the absolute file name of the image for the symbol ASSET, or nil.
Search `tadidy-asset-directories', then the default assets."
  (when-let* ((file (locate-file (symbol-name asset)
                                 (append tadidy-asset-directories
                                         (list tadidy--asset-directory))
                                 '(".svg" ".png"))))
    (expand-file-name file)))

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
           :wood #x92400e :wood-edge #xb45309 :cloud #xf8fafc
           ;; Sky (TOP . BOTTOM) for each day of the week, Sunday first.
           :skies [(#xe879f9 . #xfae8ff) (#x60a5fa . #xdbeafe) (#x818cf8 . #xe0e7ff)
                   (#xa78bfa . #xede9fe) (#x2dd4bf . #xccfbf1) (#x22d3ee . #xcffafe)
                   (#x38bdf8 . #xe0f2fe)])
    (dark :ink #xcbd5e1 :done #x4ade80 :monster #xf87171
          :ground #x1f3a26 :grass #x2d5236 :routine-ground #x1a3121 :tick #x4b7a55
          :wood #xb45309 :wood-edge #xd97706 :cloud #x475569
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
      (push (list :id (format "h%d" h) :kind 'text :x (- x 30) :y 14 :w 60 :h 28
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
          :hud (list (list (tadidy--date-text date) 0.5 18 "center" 22 nil)))))

(provide 'tadidy)
;;; tadidy.el ends here
