;;; tadidy.el --- Org agenda as a 2D platform game  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Donovan

;; Author: Donovan
;; Version: 0.2.0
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
(require 'org-archive)
(require 'org-clock)
(require 'org-capture)
(require 'org-habit)
(require 'calendar)
(require 'filenotify)
(require 'ucs-normalize)
(require 'rary)
(require 'rary-text)
(require 'rary-panel)
(require 'tadidy-motion)

(defgroup tadidy nil
  "Org agenda as a 2D platform game."
  :group 'org-agenda)

;;;; Assets

(defcustom tadidy-tag-assets
  '(("meeting" . person) ("call" . phone) ("appel" . phone)
    ("mail" . mailbox) ("dentiste" . clinic) ("dentist" . clinic)
    ("medecin" . clinic) ("restaurant" . restaurant)
    ("note" . panel) ("rappel" . panel) ("reminder" . panel))
  "Alist of tag to asset symbol.  Tags compare without case."
  :type '(alist :key-type string :value-type symbol))

(defcustom tadidy-habit-assets
  `((,(regexp-opt '("sport" "gym" "courir" "marche" "marcher" "yoga"
                    "exercise" "workout" "run" "running" "walk")
                  'words)
     . habit-exercise)
    (,(regexp-opt '("arroser" "plante" "plantes" "jardin" "plant" "plants" "garden") 'words)
     . habit-plants)
    (,(regexp-opt '("lire" "lecture" "livre" "read" "reading" "book") 'words) . habit-reading)
    (,(regexp-opt '("méditer" "méditation" "respiration" "meditate" "meditation" "breathe")
                  'words)
     . habit-meditation)
    (,(regexp-opt '("eau" "boire" "hydratation" "water" "drink" "hydrate") 'words) . habit-water)
    (,(regexp-opt '("journal" "écrire" "gratitude" "journaling" "write") 'words) . habit-journal)
    (,(regexp-opt '("dormir" "coucher" "sommeil" "sleep" "bedtime") 'words) . habit-sleep))
  "Alist of regexp to asset symbol for the habits.
The first regexp that matches the title of a habit gives the asset.
A habit without a match is a `routine'.  The match ignores case."
  :type '(alist :key-type regexp :value-type symbol))

(defcustom tadidy-word-assets
  `((,(regexp-opt '("appel" "appeler" "call") 'words) . phone)
    (,(regexp-opt '("mail" "courriel" "email") 'words) . mailbox)
    (,(regexp-opt '("dentiste" "dentist" "médecin" "docteur") 'words) . clinic)
    (,(regexp-opt '("déjeuner" "dîner" "restaurant" "lunch" "dinner") 'words)
     . restaurant)
    (,(regexp-opt '("réunion" "meeting" "rdv" "rendez-vous") 'words) . person))
  "Alist of regexp to asset symbol.
The first regexp that matches the title gives the asset.  The match
ignores case.  The habits use `tadidy-habit-assets'."
  :type '(alist :key-type regexp :value-type symbol))

(defconst tadidy--asset-size
  (append
   '((person 40 . 70) (phone 45 . 85) (mailbox 35 . 55)
     (clinic 90 . 85) (restaurant 100 . 85) (monster 75 . 75)
     (routine 40 . 50) (routine-grown 40 . 50) (task 40 . 45) (task-done 40 . 53)
     (panel 45 . 55) (panel-done 45 . 55)
     (person-done 40 . 70) (phone-done 45 . 85) (mailbox-done 35 . 55)
     (clinic-done 90 . 85) (restaurant-done 100 . 85) (monster-done 75 . 75)
     (player 40 . 60) (badge 18 . 18)
     ;; The objects of the palace: the size of their viewBox.
     (palace-obj-buste 70 . 100) (palace-obj-vase 60 . 90) (palace-obj-plante 70 . 110)
     (palace-obj-livres 80 . 60) (palace-obj-horloge 70 . 100) (palace-obj-cle 90 . 80)
     (palace-obj-coffre 100 . 80) (palace-obj-globe 70 . 100) (palace-obj-tableau 110 . 90)
     (palace-obj-bougeoir 60 . 100) (palace-obj-miroir 70 . 110) (palace-obj-lanterne 50 . 100)
     (palace-pin 44 . 44) (palace-door 80 . 80)
     (palace-pedestal 70 . 80) (palace-floor-lamp 80 . 240) (cave-crystal 48 . 54) (cave-rock 90 . 50)
     (palace-column 90 . 306)
     ;; The drawings of the house, see `tadidy--palace-catalogue'.
     (home-lit 220 . 110) (home-chevet 60 . 60) (home-armoire 120 . 230) (home-commode 120 . 90)
     (home-lampe-chevet 36 . 60) (home-fenetre 120 . 150) (home-tapis 180 . 16)
     (home-canape 230 . 110) (home-fauteuil 100 . 110) (home-table-basse 130 . 45)
     (home-television 150 . 150) (home-bibliotheque 120 . 240) (home-cheminee 170 . 160)
     (home-frigo 100 . 230) (home-cuisiniere 100 . 105) (home-evier 140 . 105) (home-table 180 . 90)
     (home-chaise 60 . 110) (home-placard 160 . 90) (home-bouilloire 40 . 44)
     (home-baignoire 220 . 90) (home-lavabo 90 . 120) (home-toilettes 70 . 100)
     (home-serviette 80 . 110) (home-lave-linge 100 . 110)
     (home-bureau 190 . 95) (home-chaise-bureau 80 . 130) (home-ordinateur 80 . 70)
     (home-lampe-bureau 50 . 70) (home-classeur 70 . 150)
     (home-arbre 220 . 340) (home-banc 160 . 80) (home-fontaine 160 . 150) (home-massif 140 . 60)
     (home-boite-lettres 50 . 120) (home-barriere 200 . 80) (home-balancoire 180 . 230)
     (home-porte-manteau 80 . 220) (home-console 130 . 90) (home-meuble-chaussures 120 . 70)
     (home-parapluies 50 . 100)
     ;; The garland of a world at stage 4, see `tadidy--stage-props'.
     (world-garland 240 . 40))
   (mapcan (lambda (habit)
             (list (cons habit '(40 . 50)) (cons (intern (format "%s-done" habit)) '(40 . 50))))
           '(habit-exercise habit-plants habit-reading habit-meditation habit-water
                            habit-journal habit-sleep)))
  "Alist of asset symbol to sprite size (W . H) in world units.
At the default zoom, one world unit is about one pixel.  The size is
half the viewBox of the SVG file.")

(defconst tadidy--done-scale
  '((person-done . 1.33) (phone-done . 1.13) (mailbox-done . 1.36) (clinic-done . 1.29)
    (restaurant-done . 1.36) (monster-done . 1.34) (task-done . 1.21))
  "Alist of done asset to a size factor.
These images draw their object smaller in the box, to make room for
the flag of the victory.  The factor gives back the size of the object.")

(defconst tadidy--done-grow 1.25
  "Size factor of a done entry: the victory is larger than the task.")

(defconst tadidy--image-box '(120 . 80)
  "Largest size (W . H) in world units of an image of the user.
See `tadidy--image-size'.")

(defun tadidy--be32 (pos)
  "Return the big-endian 32-bit integer at POS in the unibyte buffer."
  (let ((v 0))
    (dotimes (i 4)
      (setq v (+ (* v 256) (char-after (+ pos i)))))
    v))

(defun tadidy--image-size (file)
  "Return the size (W . H) in world units of the image FILE.
The image fits in `tadidy--image-box' and keeps its proportions.
Read the size from the header of a PNG file, or from the viewBox (else
the width and the height) of an SVG file.  Without a size, the image
is square."
  (pcase-let* ((`(,w . ,h)
                (or (ignore-errors
                      (with-temp-buffer
                        (set-buffer-multibyte nil)
                        (insert-file-contents-literally file nil 0 4096)
                        (let ((num "[\"'] *\\([0-9.]+\\)")
                              (get (lambda (re)
                                     (goto-char (point-min))
                                     (and (re-search-forward re nil t)
                                          (string-to-number (match-string 1))))))
                          (if (looking-at "\211PNG\r\n\032\n")
                              (cons (tadidy--be32 17) (tadidy--be32 21))
                            (or (and (re-search-forward
                                      "viewBox=[\"'] *-?[0-9.]+[ ,]+-?[0-9.]+[ ,]+\\([0-9.]+\\)[ ,]+\\([0-9.]+\\)"
                                      nil t)
                                     (cons (string-to-number (match-string 1))
                                           (string-to-number (match-string 2))))
                                (cons (funcall get (concat "<svg[^>]*[ \t\n]width=" num))
                                      (funcall get (concat "<svg[^>]*[ \t\n]height=" num))))))))
                    '(1 . 1)))
               (`(,bw . ,bh) tadidy--image-box))
    (if (and (numberp w) (numberp h) (> w 0) (> h 0))
        (let ((k (min (/ bw (float w)) (/ bh (float h)))))
          (cons (max 1 (round (* k w))) (max 1 (round (* k h)))))
      (cons bh bh))))

(defun tadidy--size (asset done &optional factor)
  "Return the size (W . H) of ASSET in world units.
ASSET is a symbol, or the file name of an image of the user (see
`tadidy--image-size').  DONE non-nil grows it by `tadidy--done-grow'
and `tadidy--done-scale'.  FACTOR (default 1) multiplies the size:
see `tadidy--factor'."
  (let ((size (if (stringp asset)
                  (tadidy--image-size asset)
                (alist-get asset tadidy--asset-size '(40 . 45))))
        (k (* (or factor 1)
              (if done (* tadidy--done-grow (alist-get asset tadidy--done-scale 1.0)) 1))))
    (cons (round (* k (car size))) (round (* k (cdr size))))))

(defconst tadidy--scale-min 0.5 "Lowest value of the property TADIDY_SCALE.")

(defconst tadidy--scale-max 3.0 "Highest value of the property TADIDY_SCALE.")

(defconst tadidy--marks
  '((star "Étoile" #xf3b847) (important "Important" #xe8705e)
    (heart "Cœur" #xef6f80) (fire "Urgent" #xf08c3c))
  "Marks of the property TADIDY_MARK: (MARK LABEL COLOR), in the order of `*'.
An entry with a mark has the images mark-MARK above it, mark-halo-MARK
and mark-ring (with the tint COLOR) on the ground, and its label in
COLOR.")

(defconst tadidy--mark-grow 1.1 "Size factor of an entry with a mark.")

(defun tadidy--clamp-scale (scale)
  "Return SCALE in `tadidy--scale-min' to `tadidy--scale-max', rounded to 0.05."
  (/ (round (* 20 (min tadidy--scale-max (max tadidy--scale-min scale)))) 20.0))

(defun tadidy--parse-scale (text)
  "Return the size factor of the value TEXT of the property TADIDY_SCALE, or nil.
TEXT is a number with a point or a comma, see `tadidy--clamp-scale'.
Nil, a text that is not a number, and 1 give nil: the base size."
  (when-let* ((text (and text (string-trim text)))
              ((string-match-p "\\`[0-9]*[.,]?[0-9]+\\'" text))
              (scale (tadidy--clamp-scale (string-to-number (string-replace "," "." text))))
              ((/= scale 1.0)))
    scale))

(defun tadidy--parse-mark (text)
  "Return the mark symbol of the value TEXT of the property TADIDY_MARK, or nil.
See `tadidy--marks'."
  (and text (car (assq (intern (downcase (string-trim text))) tadidy--marks))))

(defun tadidy--factor (entry)
  "Return the size factor of ENTRY: its property TADIDY_SCALE (default 1),
times `tadidy--mark-grow' when it has a mark."
  (* (or (plist-get entry :scale) 1) (if (plist-get entry :mark) tadidy--mark-grow 1)))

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
default asset in the two themes.  ASSET can also be the absolute file
name of an image of the user (the property TADIDY_IMAGE): then return
it, in the two themes."
  (if (stringp asset)
      (and (file-readable-p asset) asset)
    (tadidy--asset-file asset dark)))

(defun tadidy--asset-file (asset dark)
  "Return the file of the symbol ASSET for `tadidy-asset-file', or nil.
DARK non-nil tries the dark file first."
  (let ((names (if dark
                   (list (format "%s-dark" asset) (symbol-name asset))
                 (list (symbol-name asset)))))
    (seq-some (lambda (dir)
                (seq-some (lambda (name)
                            (when-let* ((file (locate-file name (list dir) '(".svg" ".png"))))
                              (expand-file-name file)))
                          names))
              (append tadidy-asset-directories (list tadidy--asset-directory)))))

(defconst tadidy--frame-rates
  '((habit-water-done . 10) (person-done . 10) (mailbox-done . 10) (phone-done . 8)
    (clinic-done . 8) (restaurant-done . 8) (monster-done . 8) (task-done . 8)
    (habit-exercise-done . 6) (habit-plants-done . 8) (habit-reading-done . 8)
    (habit-meditation-done . 6) (habit-journal-done . 6) (habit-sleep-done . 6)
    (panel-done . 8) (routine-grown . 8) (restaurant . 8) (clinic . 6)
    (habit-meditation . 8) (habit-plants . 8) (routine . 8) (monster . 8) (phone . 4)
    (phone-ring . 12) (person . 4) (habit-sleep . 4) (panel . 1) (smoke . 8) (cloud-puff . 4))
  "Alist of asset symbol to the images per second of its frames.
An asset without a rate here shows its frames at 8 images per second.")

(defvar tadidy--frames-cache (make-hash-table :test #'equal)
  "Hash table from (ASSET DARK DIRECTORIES) to the frames of ASSET.
See `tadidy-asset-frames'.")

(defun tadidy-asset-frames (asset &optional dark)
  "Return the frame files of the symbol ASSET in the theme DARK, or nil.
The frames are the files NAME@0, NAME@1... (SVG or PNG) in the
directory of the still image of `tadidy-asset-file', with NAME its
name without extension: ASSET-dark in a dark theme, when this file
exists, else ASSET.  So a still file of the user has no frames from
the default assets.  Return nil when there are less than 2 frames,
and for an image of the user (a file name).  The value is cached."
  (when (symbolp asset)
    (let ((key (list asset (and dark t) tadidy-asset-directories)))
      (pcase (gethash key tadidy--frames-cache 'none)
        ('none (puthash key (tadidy--find-frames asset dark) tadidy--frames-cache))
        (frames frames)))))

(defun tadidy--find-frames (asset dark)
  "Return the frame files of ASSET in the theme DARK, see `tadidy-asset-frames'."
  (when-let* ((file (tadidy--asset-file asset dark))
              (name (regexp-quote (file-name-base file)))
              (files (directory-files (file-name-directory file) t
                                      (concat "\\`" name "@[0-9]+\\.\\(?:svg\\|png\\)\\'")))
              ((cdr files)))
    (sort files :key (lambda (f) (string-match "@\\([0-9]+\\)\\.[a-z]+\\'" f)
                       (string-to-number (match-string 1 f))))))

(defun tadidy--frame-keys (asset dark id)
  "Return the keys :frames, :fps and :phase of a node ID that shows ASSET.
DARK is the theme.  The phase in seconds comes from ID: two fountains
do not move together, and a node keeps its phase.  Return nil when
ASSET has no frames."
  (when-let* ((frames (tadidy-asset-frames asset dark)))
    (list :frames frames :fps (alist-get asset tadidy--frame-rates 8)
          :phase (/ (mod (sxhash-equal id) 1000) 400.0))))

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

(defcustom tadidy-routine-zone 340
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
        (tadidy--entry-here start (and start duration (+ start (round duration)))
                            (get-text-property 0 'todo-state item) (and effort (round effort))
                            (tadidy--kind (get-text-property 0 'type item)) day)))))

(defun tadidy--entry-here (start end todo effort kind &optional day)
  "Return the entry plist of the heading at point.
START and END are minutes after midnight or nil, TODO the keyword,
EFFORT minutes or nil, KIND a symbol of `tadidy--kind' (or `sky' for a
task without a date).  A habit with a done date on the absolute day
DAY is done.  :inner is non-nil when the heading has subheadings or
check boxes: it opens a workshop.  :room is the property TADIDY_ROOM.
:secret is non-nil with the property TADIDY_SECRET: its way in is a
hidden hatch, see `tadidy--hatches'.  :palace is the file of the
memory palace that :room opens, or nil, and :due is non-nil when the
SCHEDULED date of an entry with :palace is today or before: its review
is due, see `tadidy-revise'.  :herald is the file of the world that
:room opens, or nil: a herald stands beside the entry, see
`tadidy-scene'.  :clocking is t when the Org clock runs on the heading,
`world' when it runs in the world of :herald, else nil."
  (let* ((habit (org-is-habit-p))
         (marker (point-marker))
         (room (org-entry-get nil "TADIDY_ROOM"))
         (herald (tadidy--herald-file room marker))
         (palace (and (not herald) (tadidy--palace-file room marker))))
    (list :marker marker
          :title (substring-no-properties
                  (org-link-display-format (org-get-heading t t t t)))
          :start start
          :end end
          :tags (mapcar (lambda (tag) (downcase (substring-no-properties tag)))
                        (org-get-tags))
          :todo todo
          :done (and (or (org-entry-is-done-p)
                         (and habit day
                              (memq day (nth 4 (ignore-errors (org-habit-parse-todo))))))
                     t)
          :effort effort
          :priority (org-element-property :priority (org-element-at-point))
          :habit habit
          :location (org-entry-get nil "LOCATION")
          :person (org-entry-get nil "PERSON")
          :links (tadidy--links)
          :image (when-let* ((file (org-entry-get nil "TADIDY_IMAGE"))
                             (file (expand-file-name (string-trim file)))
                             ((file-readable-p file)))
                   file)
          :asset-name (when-let* ((name (org-entry-get nil "TADIDY_ASSET"))
                                  ((not (string-blank-p name))))
                        (intern (string-trim name)))
          :scale (tadidy--parse-scale (org-entry-get nil "TADIDY_SCALE"))
          :mark (tadidy--parse-mark (org-entry-get nil "TADIDY_MARK"))
          :inner (and (tadidy--inner-p) t)
          :room room
          :palace palace
          :due (and palace
                    (when-let* ((stamp (org-entry-get nil "SCHEDULED")))
                      (<= (org-time-string-to-absolute stamp) (org-today))))
          :secret (tadidy--secret-value (org-entry-get nil "TADIDY_SECRET"))
          :herald herald
          :clocking (cond ((tadidy--chrono-heading-p marker) t)
                          ((and herald (tadidy--chrono-file-p herald)) 'world))
          :kind kind)))

(defun tadidy--herald-file (room marker)
  "Return the file of the world of the property TADIDY_ROOM ROOM, or nil.
MARKER is the entry: see `tadidy--room-file'.  The file must exist and
open as a world: see `tadidy--world-p'."
  (when-let* (((and room (not (string-blank-p room))))
              (file (tadidy--room-file room marker))
              ((file-regular-p file))
              ((file-readable-p file))
              ((tadidy--world-p file)))
    file))

(defun tadidy--palace-file (room marker)
  "Return the file of the memory palace of the property TADIDY_ROOM ROOM, or nil.
MARKER is the entry: see `tadidy--room-file'.  The file must exist and
be a palace: #+TADIDY_ROOM palace, or no kind (see `tadidy--enter')."
  (when-let* (((and room (not (string-blank-p room))))
              (file (tadidy--room-file room marker))
              ((file-regular-p file))
              ((file-readable-p file))
              ((memq (nth 1 (tadidy--room-info file)) '(nil palace))))
    file))

(defvar tadidy--cache (make-hash-table :test #'equal)
  "Entries of one agenda file on one day, with their markers.
The key is (FILE . ABS), ABS an absolute day.  The value is (STAMP
. ENTRIES).  STAMP is (BUFFER TICK TODAY CLOCK): the buffer of FILE,
its `buffer-chars-modified-tick' and `org-today' at the read, as in the
cache of the month view, and the heading of the Org clock, see
`tadidy--stamp'.  An entry is valid while its STAMP does not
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
  "Return the cache stamp of FILE, or nil when no buffer visits FILE.
The heading of the running Org clock is in the stamp: the :clocking of
the entries changes with it, also when the clock runs in another file."
  (when-let* ((buf (find-buffer-visiting file)))
    (list buf (buffer-chars-modified-tick buf) (org-today)
          (and (org-clocking-p)
               (cons (marker-buffer org-clock-hd-marker) (marker-position org-clock-hd-marker))))))

(defun tadidy-day-entries (date &optional files)
  "Return the agenda entries of DATE as a list of plists.
DATE is a calendar date (MONTH DAY YEAR).  FILES is a list of Org
files.  The default is `tadidy--files'.
Each heading gives one entry.  The entries sort by start time, then
by title.  Entries without start time come last.  Today shows all
habits, also a habit done today.  A file that did not change since
the last read of DATE comes from `tadidy--cache': Org does not read
it again."
  (let* ((files (or files (tadidy--files)))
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

(defvar tadidy--tasks-cache (make-hash-table :test #'equal)
  "Open tasks of one agenda file: FILE to (STAMP SKY . LATE).
STAMP is as in `tadidy--cache'.  See `tadidy--read-tasks'.")

(defun tadidy--read-tasks (file)
  "Return (SKY . LATE), the open tasks of FILE in the order of the file.
A task is a heading with a TODO keyword that is not done, and not a
habit.  SKY are the tasks without a date: no SCHEDULED, no DEADLINE
and no active timestamp; their :kind is `sky'.  LATE are the tasks with
a SCHEDULED or a DEADLINE before `org-today'; their :kind is
`scheduled' or `deadline', and :abs is the absolute day of that date."
  (with-current-buffer (org-get-agenda-file-buffer file)
    (let ((today (org-today))
          sky late)
      (org-with-wide-buffer
       (org-map-entries
       (lambda ()
         (when-let* ((todo (org-get-todo-state))
                     ((not (or (org-entry-is-done-p) (org-is-habit-p)))))
           (let* ((stamps (list (cons 'scheduled (org-entry-get nil "SCHEDULED"))
                                (cons 'deadline (org-entry-get nil "DEADLINE"))))
                  (past (seq-find (lambda (s) (and (cdr s) (< (org-time-string-to-absolute (cdr s)) today)))
                                  stamps))
                  (effort (when-let* ((text (org-entry-get nil org-effort-property)))
                            (ignore-errors (round (org-duration-to-minutes text))))))
             (cond ((not (or (cdar stamps) (cdadr stamps) (org-entry-get nil "TIMESTAMP")))
                    (push (tadidy--entry-here nil nil todo effort 'sky) sky))
                   (past
                    (push (append (tadidy--entry-here nil nil todo effort (car past))
                                  (list :abs (org-time-string-to-absolute (cdr past))))
                          late))))))))
      (cons (nreverse sky) (nreverse late)))))

(defun tadidy--tasks (&optional files)
  "Return (SKY . LATE), the open tasks of FILES, see `tadidy--read-tasks'.
FILES defaults to the files of `tadidy--files'.  SKY
sorts by priority, then in the order of the files.  LATE sorts by
date, the oldest first.  A file that did not change since the last
read comes from `tadidy--tasks-cache'."
  (let (sky late)
    (dolist (file (or files (tadidy--files)))
      (let ((hit (gethash file tadidy--tasks-cache)))
        (unless (and hit (equal (car hit) (tadidy--stamp file)))
          (let ((tasks (tadidy--read-tasks file)))
            (setq hit (puthash file (cons (tadidy--stamp file) tasks) tadidy--tasks-cache))))
        (setq sky (append sky (cadr hit))
              late (append late (cddr hit)))))
    (cons (sort sky :key (lambda (e) (or (plist-get e :priority) org-priority-default)))
          (sort late :key (lambda (e) (plist-get e :abs))))))

(defcustom tadidy-month-free-hours 8
  "Hours of work in one day, for the weather of the load.
The load of a day is the sum of the minutes of its entries, see
`tadidy--minutes'.  A load under half of these hours is light (sun),
a load under these hours is medium (cloud), a larger load is heavy
\(storm).  The month view and the date of the game show it."
  :type 'number)

(defun tadidy--minutes (entry)
  "Return the load of ENTRY in minutes: its duration, its effort or a default.
The duration is the end minus the start.  The default is
`tadidy-default-duration'."
  (or (and (plist-get entry :end) (plist-get entry :start)
           (- (plist-get entry :end) (plist-get entry :start)))
      (plist-get entry :effort)
      tadidy-default-duration))

(defun tadidy--weather (entries)
  "Return (LOAD . WEATHER) for the ENTRIES of one day.
LOAD is the sum of `tadidy--minutes'.  WEATHER is `sun', `cloud' or
`storm' (see `tadidy-month-free-hours'), or nil without entries."
  (let* ((load (apply #'+ (mapcar #'tadidy--minutes entries)))
         (ratio (/ load (* 60.0 tadidy-month-free-hours))))
    (cons load (and entries (cond ((< ratio 0.5) 'sun) ((< ratio 1.0) 'cloud) (t 'storm))))))

(defun tadidy--load-text (load)
  "Return the text of the load LOAD in minutes: \"Charge : 6 h 30 sur 8 h libres\"."
  (format "Charge : %s sur %s libres" (tadidy--duration-text load)
          (tadidy--duration-text (round (* 60 tadidy-month-free-hours)))))

;;;; Asset and label

(defun tadidy--base-asset (entry)
  "Return the asset of ENTRY, as if it is not done.
The asset is a symbol, or the file name of an image of the user.
First the property TADIDY_IMAGE (an image file, see :image of
`tadidy-day-entries'), then the property TADIDY_ASSET (the name of
an asset with a file, see `tadidy-asset-file', or with a size in
`tadidy--asset-size'), then the rules: the
tags, the door of a memory palace (:palace), the habits, the links,
the words of the title, the reminders, the heavy tasks and the
appointments."
  (let* ((links (plist-get entry :links))
         (title (plist-get entry :title))
         (case-fold-search t)
         (match (lambda (rules)
                  (seq-some (lambda (rule) (and (string-match-p (car rule) title) (cdr rule))) rules))))
    (or (plist-get entry :image)
        ;; A drawing of the palace keeps its size and its place
        ;; without its file: see `tadidy--palace-catalogue'.
        (when-let* ((name (plist-get entry :asset-name))
                    ((or (assq name tadidy--asset-size) (tadidy-asset-file name))))
          name)
        (seq-some (lambda (tag) (cdr (assoc-string tag tadidy-tag-assets t)))
                  (plist-get entry :tags))
        (and (plist-get entry :palace) 'palace-door)
        (and (plist-get entry :habit) (or (funcall match tadidy-habit-assets) 'routine))
        (and (member "tel" links) 'phone)
        (and (member "mailto" links) 'mailbox)
        (funcall match tadidy-word-assets)
        ;; A reminder: no TODO keyword and no time.
        (and (not (or (plist-get entry :todo) (plist-get entry :start) (plist-get entry :done)))
             'panel)
        (and (or (>= (or (plist-get entry :effort) 0) 120)
                 (eq (plist-get entry :priority) ?A))
             'monster)
        (and (eq (plist-get entry :kind) 'timestamp) (plist-get entry :start) 'person)
        'task)))

(defun tadidy--done-asset (asset)
  "Return the victory asset of ASSET.
It is `routine-grown' for `routine', else ASSET-done.  Without a
size for ASSET-done in `tadidy--asset-size', return ASSET.  An image
of the user (a file name) stays."
  (cond ((stringp asset) asset)
        ((eq asset 'routine) 'routine-grown)
        (t (let ((done (intern (format "%s-done" asset))))
             (if (assq done tadidy--asset-size) done asset)))))

(defun tadidy-asset-for (entry)
  "Return the asset symbol for ENTRY.
A done entry gets its victory asset, see `tadidy--done-asset'."
  (let ((asset (tadidy--base-asset entry)))
    (if (plist-get entry :done) (tadidy--done-asset asset) asset)))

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
  (when-let* (((memq (tadidy--base-asset entry) '(person phone clinic restaurant)))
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

(defun tadidy--penned-p (entry)
  "Return non-nil when ENTRY is a habit without time: it is in the pen."
  (and (plist-get entry :habit) (not (plist-get entry :start))))

(defun tadidy-layout (entries &optional day-index)
  "Return the layout of ENTRIES for day DAY-INDEX (default 0).
The value is (:items ITEMS :platforms PLATFORMS :ladders LADDERS
:bands BANDS :x0 X0 :x1 X1).  Each item is the entry plus :asset :label :x :y :w
:h :level :floating.  :x and :y are the top left corner of the
sprite.  The ground is at y = 0 and y increases downward.  Each
platform is (X Y W).  Each ladder is (X Y-TOP Y-BOTTOM).  BANDS are
the duration bands of `tadidy--bands'.  A habit
without time is in the pen at the start of the day (see
`tadidy--penned-p'); a habit with a time is on the road at its time."
  (let* ((day (or day-index 0))
         (x0 (* day (tadidy--day-width)))
         (hx0 (+ x0 tadidy-routine-zone))
         (hx1 (+ x0 (tadidy--day-width)))
         ;; Floating entries go in the hours of the first view first.
         (vx0 (max hx0 (tadidy-time-x (* 60 tadidy-view-start) day)))
         (vx1 (min hx1 (tadidy-time-x (* 60 tadidy-view-end) day)))
         (overflow-x (+ hx1 40))
         (routine nil)
         (items (mapcar (lambda (e)
                          (let* ((asset (tadidy-asset-for e))
                                 (size (tadidy--size asset (plist-get e :done) (tadidy--factor e))))
                            (append e (list :asset asset :label (tadidy-label e)
                                            :x nil :y nil :w (car size) :h (cdr size)
                                            :level nil :floating nil))))
                        entries))
         ends busy platforms ladders)
    ;; Routines (habits without time): in the pen, on the ground, in a
    ;; row, in the received order.  The center of a routine stays: a
    ;; done routine grows on its feet.  A large routine pushes the next
    ;; ones.  ROUTINE is (CENTER . W) of the last routine.  A habit with
    ;; a time is on the road at its time.
    (dolist (it items)
      (when (tadidy--penned-p it)
        (let* ((w (plist-get it :w))
               (cx (if routine
                       (+ (car routine) (max tadidy-routine-step (+ (/ (+ (cdr routine) w) 2) 22)))
                     (+ x0 60))))
          (tadidy--put it :x (- cx (/ w 2)) :y (- (plist-get it :h)) :level 0)
          (setq routine (cons cx w)))))
    ;; Timed entries: greedy interval coloring gives the level.
    (dolist (it (sort (seq-filter (lambda (it) (plist-get it :start)) items)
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
          :bands (tadidy--bands items day)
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
           :label #xfff7ea :label-line #x5a3a28 :night #x1d2550 :night-sky #x2b3868 :moon #xfff7ea
           ;; Opacities.
           :haze-a 0.8 :cloud-a 0.75 :far-a 0.22 :mid-a 0.55 :veil-a 0.12
           :dirt-a0 0.12 :dirt-a1 0.5 :night-a 0.3 :night-sky-a 0.85 :gold-a 0.24)
    (dark :cream #xece4d4 :sky #x27314f :dawn #x4b3d5f :dusk #x563f69
          :leaf #x3e6a55 :forest #x24433a :wood #x8a5a40 :slate #x5c78a8
          :ink #x12121f :coral #xe8705e :gold #xf3b847 :done #x4fa374
          :hud #xece4d4 :muted #xa7a4bd :cloud #x5c78a8 :haze #x5c78a8
          :veil #x12121f :sun #xece4d4 :line #xece4d4 :float #x4a5577
          :label #xece4d4 :label-line #x2e1d14 :night #x070a1c :night-sky #x10152e :moon #xfff7ea
          :haze-a 0.35 :cloud-a 0.3 :far-a 0.3 :mid-a 0.7 :veil-a 0.18
          :dirt-a0 0.35 :dirt-a1 0.7 :night-a 0.3 :night-sky-a 0.7 :gold-a 0.2))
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

(defun tadidy--date-text (date &optional year)
  "Return DATE (MONTH DAY YEAR) as French text, for example \"Jeudi 8 octobre\".
Add the year when it is not the current year, or when YEAR is non-nil."
  (pcase-let ((`(,month ,day ,y) date))
    (concat (format "%s %d %s" (aref tadidy--day-names (calendar-day-of-week date))
                    day (aref tadidy--month-names (1- month)))
            (if (and (not year) (= y (calendar-extract-year (calendar-current-date))))
                ""
              (format " %d" y)))))

(defun tadidy--short-date (date)
  "Return DATE (MONTH DAY YEAR) as short French text, for example \"jeu. 8 octobre\"."
  (format "%s. %d %s" (downcase (substring (aref tadidy--day-names (calendar-day-of-week date)) 0 3))
          (nth 1 date) (aref tadidy--month-names (1- (car date)))))

(defun tadidy--hue (color degrees)
  "Return COLOR, an integer #xRRGGBB, with its hue turned by DEGREES."
  (pcase-let* ((`(,h ,s ,l) (apply #'color-rgb-to-hsl
                                   (mapcar (lambda (shift) (/ (logand (ash color (- shift)) 255) 255.0))
                                           '(16 8 0)))))
    (apply #'logior (cl-mapcar (lambda (c shift) (ash (round (* 255 c)) shift))
                               (color-hsl-to-rgb (mod (+ h (/ degrees 360.0)) 1.0) s l)
                               '(16 8 0)))))

(defun tadidy--scale (color k)
  "Return COLOR, an integer #xRRGGBB, with each channel times K, at most 255."
  (apply #'logior (mapcar (lambda (shift) (ash (min 255 (round (* k (logand (ash color (- shift)) 255)))) shift))
                          '(16 8 0))))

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

(defun tadidy--caption (id x y h markup &optional w)
  "Return a node plist for a caption node ID with MARKUP.
The text is centered on world X, in the box from Y to Y + H, W wide
\(default 80).  With the captions of a fixed size on the screen, the
text wraps at W logical pixels.  The pointer, the selection and TAB
skip a caption."
  (let ((w (or w 80)))
    (list :id id :kind 'caption :x (- x (/ w 2)) :y y :w w :h h
          :title "" :text markup :format 'tadidy-markup)))

(defconst tadidy--past-opacity 0.55
  "Opacity of an open TODO entry of a past day.")

(defconst tadidy--sparkle-places '((0.12 0.1 13) (0.9 0.32 10) (0.72 -0.06 11))
  "Places of the sparkles of a done entry: (FX FY SIZE).
FX and FY are parts of the width and the height of the sprite from its
top left corner, SIZE is in world units.")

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

(defconst tadidy--dusk 1170
  "Minutes after midnight of the sunset: 19:30.  See `tadidy--night-p'.")

(defconst tadidy--dawn 390
  "Minutes after midnight of the dawn: 6:30.  See `tadidy--night-p'.")

(defun tadidy--night-p (minutes)
  "Return non-nil when MINUTES after midnight is in the night.
The night is from `tadidy--dusk' to `tadidy--dawn'."
  (or (< minutes tadidy--dawn) (>= minutes tadidy--dusk)))

(defun tadidy--accomplished-p (entries)
  "Return non-nil when the day of ENTRIES is accomplished.
The day has 2 entries or more with a TODO keyword (or done), and all
of them are done.  An event without keyword does not count."
  (let ((doable (seq-filter (lambda (e) (or (plist-get e :todo) (plist-get e :done))) entries)))
    (and (cdr doable) (cl-every (lambda (e) (plist-get e :done)) doable) t)))

(defvar tadidy--screen-text nil
  "Non-nil when rary draws the captions at a fixed size on the screen.
Then the zoom does not change the size of the texts: the labels have
12 points and the hours 10 points on the screen.  Else the texts
follow the zoom.  See `tadidy--text-style'.")

(defun tadidy--escape (text)
  "Return TEXT with the special characters of Pango markup as entities."
  (replace-regexp-in-string "[&<>]" (lambda (c) (pcase c ("&" "&amp;") ("<" "&lt;") (_ "&gt;")))
                            text t t))

(defun tadidy--mark-nodes (id mark box look &optional label)
  "Return (BELOW . ABOVE): the node plists of the MARK of the item node ID.
BOX is (X Y W H), the sprite of the item.  BELOW is the halo and the
turning ring on the ground, below the item.  ABOVE is the icon above
the item and, when LABEL is non-nil, a caption of LABEL in bold in the
color of the mark.  LOOK non-nil takes the images of the dark theme.
The images are animated when they have frames.  An image without its
file gives no node; the icon then takes `fx-star', `badge-priority' or
`fx-heart'.  The nodes have :data (:of ID)."
  (pcase-let* ((`(,x ,y ,w ,h) box)
               (color (nth 2 (assq mark tadidy--marks)))
               (cx (+ x (/ w 2.0)))
               (b (+ y h))
               (own (intern (format "mark-%s" mark)))
               (icon (if (tadidy-asset-file own)
                         own
                       (alist-get mark '((star . fx-star) (important . badge-priority)
                                         (heart . fx-heart) (fire . fx-star)))))
               (hw (max 60.0 (* 1.6 w)))
               (rw (max 70.0 (* 1.75 w)))
               (size (max 24.0 (min 30.0 (* 0.25 (+ w h)))))
               (node (lambda (suffix asset nx ny nw nh &rest more)
                       (when-let* ((file (tadidy-asset-file asset look)))
                         (let ((nid (concat id suffix)))
                           (append (list :id nid :kind 'image :x nx :y ny :w nw :h nh :title ""
                                         :image file :data (list :of id))
                                   more (tadidy--frame-keys asset look nid)))))))
    (cons (delq nil (list (funcall node "-halo" (intern (format "mark-halo-%s" mark))
                                   (- cx (/ hw 2)) (- b (/ hw 8)) hw (/ hw 4))
                          (funcall node "-ring" 'mark-ring (- cx (/ rw 2)) (- b (/ rw 7)) rw (/ rw 3.5)
                                   :tint color)))
          (delq nil (list (funcall node "-mark" icon (- cx (/ size 2)) (- y size 4) size size)
                          ;; ponytail: rary has one style for all the image
                          ;; labels; a caption gives the color of the mark,
                          ;; without the outline.  Use a label color per node
                          ;; when rary has one.
                          (and label
                               (list :id (concat id "-mark-label") :kind 'caption
                                     :x (- cx 100) :y (+ b 3) :w 200 :h 22 :title "" :format 'tadidy-markup
                                     :text (format "<span size=\"%dpt\" weight=\"bold\" foreground=\"#%06x\" background=\"#%06x\" bgalpha=\"70%%\"> %s </span>"
                                                   (if tadidy--screen-text 12 13) color
                                                   (tadidy--color :label-line look) (tadidy--escape label))
                                     :data (list :of id))))))))

(defun tadidy-scene (layout date &optional dark now prefix)
  "Return the scene of LAYOUT as data, without side effects.
LAYOUT is a value of `tadidy-layout'.  DATE is (MONTH DAY YEAR).
DARK non-nil gives the colors of the dark theme.  NOW is (TODAY
. MINUTES): the current date and the minutes after midnight, or nil.
The current day has a sun, a \"now\" line, and a gray past.  A past
day is all gray.  PREFIX, a string, starts the ID of each node.

The value is (:nodes NODES :backdrop RECTS :decor ITEMS :passes
PASSES :hud HUD).  NODES is a list of node plists for
`rary-add-nodes'.  An item node has :data (:entry ITEM :late LATE
:night NIGHT :fade FADE): FADE is the opacity of an open TODO entry of
a past day, else nil.  NIGHT is non-nil for an item in the night (see
`tadidy--night-p'): it has the images of the dark theme.  An item with
frames has the keys :frames, :fps and :phase (see `tadidy--frame-keys').
A badge node has :data (:of ID), with ID the node of its
item.  A late entry, and an entry with a review of its palace due
\(:due), have the badge `badge-late'.  An item with a mark has the
nodes of `tadidy--mark-nodes'.  A done item has 3 sparkle nodes with
:data (:of ID :sparkle PHASE).
The smoke above an open restaurant or clinic has :data (:of ID), and
the door `room-door' beside an entry with the property TADIDY_ROOM too,
except when the entry is the door of a palace (`palace-door').  The door
of a world (:herald of the entry) is a herald, `herald-lit' while the
Org clock runs in the world: its :data also has :herald, the asset.  An
entry that the Org clock runs on has the badge `badge-clock'.  Three
clouds in the sky are nodes without data.  The night after
`tadidy--dusk' and before `tadidy--dawn' has a blue veil above the
nodes and stars; at night, the sun of now is a moon.  An accomplished
day (see `tadidy--accomplished-p') has a gold light in its sky.  RECTS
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
         ;; Now on the road: the hours before the start of the hours zone
         ;; are in the zone of the routines, and the end of the hours zone
         ;; is the end of the day.
         (now-x (and (numberp clock)
                     (if (< clock (* 60 tadidy-day-start))
                         (+ x0 (* tadidy-routine-zone (/ clock (* 60.0 tadidy-day-start))))
                       (min x1 (tadidy-time-x clock day)))))
         (dusk (funcall hour-x (/ tadidy--dusk 60.0)))
         (dawn (funcall hour-x (/ tadidy--dawn 60.0)))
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
      ;; The sky of the night, after the sunset and before the dawn, with
      ;; a soft edge of one hour.
      (let ((night (funcall c :night-sky))
            (alpha (funcall c :night-sky-a)))
        (add 0 'rect (list (- dusk 60) -1e6 x1 0 0)
             (list 'linear (- dusk 60) 0 (+ dusk 60) 0 night 0.0 night alpha))
        (add 0 'rect (list x0 -1e6 (+ dawn 60) 0 0)
             (list 'linear (- dawn 60) 0 (+ dawn 60) 0 night alpha night 0.0)))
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
      (when-let* ((routines (seq-filter #'tadidy--penned-p items)))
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
      ;; A soft shadow below each entry, and a gold glow below a done entry.
      (dolist (it items)
        (let* ((cx (+ (plist-get it :x) (/ (plist-get it :w) 2.0)))
               (b (+ (plist-get it :y) (plist-get it :h)))
               (rx (* 0.55 (plist-get it :w))))
          (when (plist-get it :done)
            (add 7 'ellipse (list cx b (* 1.7 rx) (* 0.5 rx))
                 (list 'radial cx b (* 1.7 rx) (funcall c :gold) 0.6 (funcall c :gold) 0.0)))
          ;; A mark without the image of its halo: a light of its color.
          (when-let* ((mark (plist-get it :mark))
                      ((not (tadidy-asset-file (intern (format "mark-halo-%s" mark))))))
            (let ((color (nth 2 (assq mark tadidy--marks))))
              (add 7 'ellipse (list cx b (* 1.5 rx) (* 0.45 rx))
                   (list 'radial cx b (* 1.5 rx) color 0.7 color 0.0))))
          (add 7 'ellipse (list cx b rx (max 3.0 (/ rx 5.0)))
               (list 'radial cx b rx (funcall c :ink) 0.4 (funcall c :ink) 0.0))))
      ;; Gray past: the decor only, so the entries keep the colors of their state.
      (when clock
        (add 7 'rect (list x0 -1e6 (or now-x x1) 1e6 0) '(#x808080 0.38) 'back 'saturation))
      ;; An accomplished day keeps a light gold light in its sky, above
      ;; the gray of the past.
      (when (tadidy--accomplished-p items)
        (add 7 'rect (list x0 -1e6 x1 0 0)
             (list 'radial xc 0 (/ w 2.0) (funcall c :gold) (funcall c :gold-a) (funcall c :gold) 0.0)))
      ;; Night: a blue veil above the nodes, with the same edges as the
      ;; sky of the night, and a few stars.
      (let ((night (funcall c :night))
            (alpha (funcall c :night-a))
            (stars (tadidy--random (+ abs 104729))))
        (add 7 'rect (list (- dusk 60) -1e6 x1 1e6 0)
             (list 'linear (- dusk 60) 0 (+ dusk 60) 0 night 0.0 night alpha) 'front)
        (add 7 'rect (list x0 -1e6 (+ dawn 60) 1e6 0)
             (list 'linear (- dawn 60) 0 (+ dawn 60) 0 night alpha night 0.0) 'front)
        (dotimes (n 12)
          (let ((x (if (< n 8)
                       (+ dusk 60 (* (- x1 dusk 60) (funcall stars)))
                     (+ x0 (* (- dawn 60 x0) (funcall stars)))))
                (y (+ -950 (* 600 (funcall stars))))
                (r (+ 1.6 (* 1.2 (funcall stars)))))
            (add 7 'ellipse (list x y r r) (list (funcall c :moon) (+ 0.5 (* 0.4 (funcall stars))))
                 'front))))
      ;; Sun, or moon at night, and the time of now.
      ;; With text of a fixed size on the screen, the caption draws its
      ;; own gold background: a pill in world units would not fit it.
      (when (and now-x (not tadidy--screen-text))
        (add 7 'rect (list (- now-x 22) 24 (+ now-x 22) 41 8.5) (list (funcall c :gold) 1.0)))
      (when now-x
        (if (tadidy--night-p clock)
            (progn
              (add 7 'ellipse (list now-x -560 80 80)
                   (list 'radial now-x -560 80 (funcall c :moon) 0.3 (funcall c :moon) 0.0) 'front)
              (add 7 'ellipse (list now-x -560 16 16) (list (funcall c :moon) 1.0) 'front)
              (pcase-dolist (`(,dx ,dy ,r) '((-5 -4 4) (5 3 3) (-3 7 2)))
                (add 7 'ellipse (list (+ now-x dx) (+ -560 dy) r r) (list (funcall c :slate) 0.25)
                     'front)))
          (add 7 'ellipse (list now-x -560 90 90)
               (list 'radial now-x -560 90 (funcall c :gold) 0.45 (funcall c :gold) 0.0) 'front)
          (add 7 'ellipse (list now-x -560 17 17) (list (funcall c :sun) 1.0) 'front)
          (add 7 'ellipse (list (- now-x 5) -565 6 6) (list (funcall c :cream) 0.45) 'front))))
    (dolist (d (tadidy--band-decor (plist-get layout :bands) dark))
      (push d (aref passes 7)))
    (dotimes (p tadidy--pass-count)
      (aset passes p (nreverse (aref passes p))))
    ;; Entries, their badges and the sparkles of the done entries.  An
    ;; open TODO entry of a past day is faded.
    ;; Clouds that breathe in the sky: below the other nodes.
    (let ((rand (tadidy--random (+ abs 7919))))
      (dotimes (n 3)
        (let ((id (format "%scloud%d" prefix n))
              (cx (+ x0 tadidy-routine-zone (* (- w tadidy-routine-zone) (/ (+ n 0.2 (* 0.6 (funcall rand))) 3)))))
          (push (append (list :id id :kind 'image :x (- cx 36) :y (+ -720 (* 240 (funcall rand)))
                              :w 72 :h 36 :title "" :image (tadidy-asset-file 'cloud-puff dark))
                        (tadidy--frame-keys 'cloud-puff dark id))
                nodes))))
    (dolist (it items)
      (let* ((id (format "%se%d" prefix (setq i (1+ i))))
             (done (plist-get it :done))
             (late (and (numberp clock) (tadidy--late-p it clock)))
             ;; The clock of a late entry also says that a review is due.
             (badges (delq nil (list (and (eq (plist-get it :clocking) t) 'badge-clock)
                                     (and (or late (plist-get it :due)) 'badge-late)
                                     (and (eq (plist-get it :priority) ?A) (not done)
                                          'badge-priority))))
             (bw (car (alist-get 'badge tadidy--asset-size)))
             (x (plist-get it :x)) (y (plist-get it :y))
             (w (plist-get it :w)) (h (plist-get it :h))
             (asset (plist-get it :asset))
             ;; An item in the night has the look of the dark theme: its
             ;; windows are lit.
             (night (tadidy--night-p (cdr (tadidy-x-time (+ x (/ w 2.0))))))
             (look (or dark night))
             (marks (and (plist-get it :mark)
                         (tadidy--mark-nodes id (plist-get it :mark) (list x y w h) look
                                             (plist-get it :label))))
             (k -1))
        ;; The halo and the ring of a mark are below the item, its icon above.
        (dolist (n (car marks))
          (push n nodes))
        (push (append (list :id id :kind 'image :x x :y y :w w :h h
                            ;; A mark shows the label in its own caption.
                            :title (if marks "" (or (plist-get it :label) ""))
                            :image (tadidy-asset-file asset look)
                            :data (list :entry it :late late :night night
                                        :fade (and (eq clock 'past) (plist-get it :todo) (not done)
                                                   tadidy--past-opacity)))
                      (tadidy--frame-keys asset look id))
              nodes)
        (dolist (n (cdr marks))
          (push n nodes))
        ;; Smoke above the roof of an open restaurant or clinic.
        (when (memq asset '(restaurant clinic))
          (let ((sid (concat id "-smoke")))
            (push (append (list :id sid :kind 'image :x (+ x (* (if (eq asset 'restaurant) 0.2 0.8) w) -9)
                                :y (- y 26) :w 18 :h 30 :title "" :image (tadidy-asset-file 'smoke look)
                                :data (list :of id))
                          (tadidy--frame-keys 'smoke look sid))
                  nodes)))
        ;; The door of the room of the entry, beside it: a herald for a world.
        (when-let* ((door-asset (cond ((not (plist-get it :herald)) 'room-door)
                                      ((eq (plist-get it :clocking) 'world) 'herald-lit)
                                      (t 'herald)))
                    (door (and (plist-get it :room) (not (plist-get it :secret))
                               (not (eq asset 'palace-door))
                               (tadidy--room-node (concat id "-door") door-asset (+ x w 4)
                                                  (- (+ y h) (cdr (tadidy--room-size door-asset))) look
                                                  :data (list :of id :herald (and (plist-get it :herald)
                                                                                  door-asset))))))
          (push door nodes))
        (dolist (badge badges)
          (push (list :id (format "%s-%s" id badge) :kind 'image
                      :x (- (+ x w) (* 0.7 bw) (* (setq k (1+ k)) (+ bw 2)))
                      :y (- y 4) :w bw :h bw :title ""
                      :image (tadidy-asset-file badge look)
                      :data (list :of id))
                nodes))
        (when done
          ;; The check is small: the victory image says it first.
          (push (list :id (format "%s-badge-done" id) :kind 'image
                      :x (- (+ x w) 7) :y (- (+ y h) 16) :w 12 :h 12 :title ""
                      :image (tadidy-asset-file 'badge-done look) :data (list :of id))
                nodes)
          (cl-loop for (fx fy size) in tadidy--sparkle-places
                   for n from 0
                   do (push (list :id (format "%s-sp%d" id n) :kind 'image
                                  :x (- (+ x (* fx w)) (/ size 2.0)) :y (- (+ y (* fy h)) (/ size 2.0))
                                  :w size :h size :title ""
                                  :image (tadidy-asset-file 'fx-sparkle look)
                                  :data (list :of id :sparkle (+ (* 2.1 n) i)))
                            nodes)))))
    ;; Hour labels below the ground, and the time of now.
    (dolist (h (number-sequence tadidy-day-start tadidy-day-end))
      (push (tadidy--caption (format "%sh%d" prefix h) (funcall hour-x h) 42 16
                             (format "<span size=\"%dpt\" foreground=\"#%06x\" alpha=\"55%%\">%d h</span>"
                                     (if tadidy--screen-text 10 8) (funcall c :cream) h))
            nodes))
    (when now-x
      (push (if tadidy--screen-text
                ;; Below the hour labels, clear of the labels of the objects.
                (tadidy--caption (concat prefix "now") now-x 60 20
                                 (format "<span size=\"9pt\" weight=\"bold\" foreground=\"#%06x\" background=\"#%06x\"> %s </span>"
                                         (tadidy--color :ink) (funcall c :gold) (tadidy--hhmm clock)))
              (tadidy--caption (concat prefix "now") now-x 24 17
                               (format "<span size=\"8pt\" weight=\"bold\" foreground=\"#%06x\">%s</span>"
                                       (tadidy--color :ink) (tadidy--hhmm clock))))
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

(defcustom tadidy-tour-done nil
  "Non-nil when the guided tour of the first start ended.
Tadidy sets it and saves it, at the end of the tour or when you skip
it.  `tadidy-tour' shows the tour again."
  :type 'boolean)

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

(defconst tadidy--gc-threshold (* 64 1024 1024)
  "Value of `gc-cons-threshold' while the motion loop runs.
A garbage collection takes about 25 ms: in the loop, the player jumps
by two frames.  The loop makes less than 1 MB of garbage each second,
so the collection comes after the loop stops, with the player at rest.")

(defvar tadidy--gc-saved nil
  "(SAVED . SET): `gc-cons-threshold' before the motion loop and the
value that the loop set, or nil while the loop does not run.")

(defvar rary-fx)
(defvar tadidy-month--cache)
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
(defvar-local tadidy--hud-night nil "Non-nil when the center of the view is in the night: the date is cream.")

(defvar-local tadidy--seen nil
  "The day index that the HUD shows: the day at the center of the view.
See `tadidy--seen-now'.")
(defvar-local tadidy--focus nil
  "(DAY . EDGE) at the last check of `tadidy--follow'.
EDGE is -1 or 1 near the left or right end of DAY, else 0.")
(defvar-local tadidy--sync-timer nil "Timer of the next `tadidy--sync-window', or nil.")
(defvar-local tadidy--zoom nil
  "Start zoom of the game view, or nil before the first view.
See `tadidy--game-zoom'.  The view has this zoom times `tadidy--zoom-factor'.")
(defvar-local tadidy--zoom-factor 1.0
  "Zoom of the game that the user chose, as a part of the start zoom.
See `tadidy--zoom-range'.")
(defvar-local tadidy--cam nil
  "The view (X Y ZOOM) of the camera of Tadidy, not rounded.
rary gets it on whole device pixels: see `tadidy--put-view'.")
(defvar-local tadidy--gliding nil
  "The target (X Y ZOOM) of the glide of the camera, or nil.
See `tadidy--glide'.")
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
(defvar-local tadidy--pinned nil
  "Non-nil when `tadidy--at' is the goal of TAB or of a click.
It stays the current item, also when a neighbor is nearer, until a key
moves the player.")
(defvar-local tadidy--dragging nil
  "Non-nil from a mouse press on the board to its release.")
(defvar-local tadidy--fixed nil
  "Non-nil when the mouse press is on the player: no drag.")
(defvar-local tadidy--click nil
  "Item that the mouse press selected: the player goes to it after a click.")
(defvar-local tadidy--dropped nil "Non-nil when the mouse press ended in a drop.")
(defvar-local tadidy--handle nil
  "ID of the item that the resize handle shows, or nil.
See `tadidy--place-handle'.")
(defvar-local tadidy--resizing nil
  "(ID SCALE0 SCALE) during a drag of the resize handle, else nil.
ID is the item, SCALE0 its size factor at the press, SCALE the size
factor that the handle gives now.")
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
(defvar-local tadidy--film nil
  "Non-nil while a film plays in the game buffer, see `tadidy-showcase'.
The keys that are down do not move the player: see `tadidy--intent'.")
(defvar-local tadidy--held nil "The keys of the game that were down at the last step.")
(defvar-local tadidy--jump-held nil "Non-nil when the jump key was down at the last step.")
(defvar-local tadidy--tour nil
  "The steps of the guided tour that are left, or nil.  See `tadidy-tour'.")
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

(defvar-local tadidy--sky-shown nil
  "(K TASKS PLACE IDS): the day index, the tasks, the place and the node
IDs of the sky.  PLACE is the value of `tadidy--sky-place'.")

(defvar-local tadidy--reminder-timer nil "Timer of `tadidy--remind', or nil.")

(defvar-local tadidy--places nil
  "Stack of the places that the player entered, the current place first.
Nil on the road.  A place is a plist (:kind KIND :source SOURCE :title
TITLE :back BACK).  KIND is a key of `tadidy--place-kinds'.  SOURCE is
the marker of the entry of a workshop, the file of a room, or nil.
BACK is (:body BODY :view VIEW :cam CAM :from FROM :entry ENTRY), the
player, the view of rary and the camera below this place, to give back
at the exit (see `tadidy--set-back-view'), the ID of the item that
opened the place, or nil, and the marker of its Org entry, or nil.")

(defvar-local tadidy--revise nil
  "State of the review of the palace, or nil: a plist.
:steps are the landmarks with a memory, in the order of the path, a
list of (N MARKER TITLE): N is the number of the landmark, MARKER its
heading and TITLE the title of its memory.  :i is the index of the
current step, :shown is non-nil when its memory shows, :again are the
titles of the memories « À revoir », the last first.  See
`tadidy-revise'.")

(defvar-local tadidy--play nil
  "State of the play of a world, or nil: a plist.
:i is the index of the current object in `tadidy--world-ids' and :page
the index of the page of its section.  :shown is non-nil when the
object presents its section; then :id is its item, :way its way (see
`tadidy--play-way'), :section its (TITLE LINES IMAGE) (see
`tadidy--play-section'), :pages its pages, :view the view (X Y ZOOM)
of the card, :u the part of the animation of the card from 0.0 to 1.0
and :nodes the node plists that show.  See `tadidy-play'.")

(defvar-local tadidy--build-mode nil
  "Non-nil while the mode Construire of the palace is on, see `tadidy-build'.")

(defvar-local tadidy--tile nil
  "The armed tile of the tile bar, (LABEL KIND FILE), or nil.
See `tadidy--build-tiles' and `tadidy--stamp-at'.")

(defvar-local tadidy--tile-boxes nil
  "The tiles of the HUD: a list of (X0 X1 Y0 Y1 TILE) in canvas pixels.
See `tadidy--tile-hud'.")

(defvar-local tadidy--tile-shown nil "The tile that the echo area names, or nil.")

(defvar-local tadidy--reorder nil
  "Nil, or (t MARKER...) while the user gives the new order of the path.
The markers are the headings of the objects, in the order of the
clicks.  See `tadidy--reorder-start'.")

(defvar-local tadidy--place-layout nil "The layout of the current place, or nil.")

(defvar-local tadidy--place-life nil
  "The ambient life of the current place: a list of `tadidy--motes-step', or nil.")

(defvar-local tadidy--place-decor nil
  "The decor items of the scene of the current place, without the dim layer.
See `tadidy--dim-decor'.")

(defvar-local tadidy--dim nil
  "The part of the dim layer of the current place, from 0.0 to 1.0, or nil.
Nil on the road and in a place without a time bar.  See
`tadidy--dim-update'.")

(defvar-local tadidy--chrono-timer nil
  "The repeated timer of the time bar and of the time chip, or nil.
See `tadidy--chrono-tick'.")

(defvar-local tadidy--chrono-box nil
  "(X0 X1 Y0 Y1 COMMAND): the box in canvas pixels of the key caps of the
time bar and their COMMAND, or nil.  See `tadidy--chrono-hud'.")

(defvar-local tadidy--passing nil
  "Time of the start of the pass to another place, or nil.
See `tadidy--pass' and `tadidy--passing-p'.")

(defvar-local tadidy--motes nil
  "The drops or the motes of dust of the place: vectors [ID X Y VX VY END].")

(defvar-local tadidy--next-mote 1.0 "Time of the life when the next mote comes.")

(defvar-local tadidy--secrets nil
  "IDs of the nodes of the secret ways that the player did not find yet.
See `tadidy--secret-hide' and `tadidy--secrets-near'.")

(defvar-local tadidy--hud-outline nil
  "The color of the outline of the texts of the HUD, nil on the road.")

(defvar-local tadidy--hud-base nil
  "The HUD items of `tadidy--set-hud', without the help near an object.")

(defvar-local tadidy--near-hud nil
  "The HUD items of the help near an object that show, or nil.
See `tadidy--near-update'.")

(defvar-local tadidy--crumb-shown nil "Non-nil when the echo area gives the full breadcrumb.")

(defvar-local tadidy--crumb-boxes nil
  "((Y0 Y1) (X0 X1 DEPTH)...): the boxes in canvas pixels of the breadcrumb.
See `tadidy--crumbs-place'.")

(defvar tadidy--life-enabled (not noninteractive)
  "Non-nil means that the timer of the ambient life can run.
Emacs in batch mode has no screen: the tests set it.")

(defconst tadidy--life-rest 60
  "Seconds without a key after which the ambient life stops until the next key.")

(defconst tadidy--life-fast 0.05
  "Seconds between two frames of the life while something moves.
A bird, a butterfly or an item moves: 20 frames per second.")

(defconst tadidy--life-slow 0.2
  "Seconds between two frames of the life when only the sparkles change.")

(defconst tadidy--reactions
  '((person person-wave) (phone phone-ring shake) (mailbox mailbox-open)
    (monster monster-growl bounce) (routine nil sway) (habit-exercise nil sway)
    (habit-plants nil sway) (habit-reading nil sway) (habit-meditation nil sway)
    (habit-water nil sway) (habit-journal nil sway) (habit-sleep nil sway))
  "Reactions of the open items near the player: (ASSET IMAGE MOTION).
IMAGE replaces the image of the item, MOTION is `shake', `bounce',
`sway' or nil.  An item without a motion here does a small `hop'.")

(defconst tadidy--reaction-time '((shake . 0.8) (bounce . 0.6) (sway . 1.6) (hop . 0.35))
  "Time in seconds of each motion of a reaction.")

(defconst tadidy--hover-scale 1.06
  "Size factor of the item under the mouse pointer.")

(defconst tadidy--hover-time 0.12
  "Time in seconds of the change of size of an item under the pointer.")

(defvar-local tadidy--hovered nil "ID of the item under the mouse pointer, or nil.")
(defvar-local tadidy--grow nil
  "Alist of item ID to the part (0.0 to 1.0) of its growth under the pointer.
See `tadidy--place-item'.")
(defvar-local tadidy--grow-clock nil "Time of the last frame of the growth animation, or nil.")
(defvar-local tadidy--greeted nil
  "Hash table of the victories that the player passed: (ABS . TITLE) to t.")

(defvar rary--board)
(declare-function rary-core-set-node-opacity "rary-core" (board id alpha))

(defvar-local tadidy--reacting nil
  "The reaction of the item near the player, or nil: a plist with :id
the item, :motion, :time the time since the start.")
(defvar-local tadidy--life-timer nil "The timer of the ambient life, or nil.")
(defvar-local tadidy--life-clock nil "Time of the last frame of the life timer.")
(defvar-local tadidy--life-time 0.0 "Time of the ambient life in seconds.")
(defvar-local tadidy--life-acc 0.0 "Time since the last step of the life in the motion loop.")
(defvar-local tadidy--idle-acc 0.0 "Time since the last rest image of the player.")
(defvar-local tadidy--last-input 0.0 "Time of the last command in the game buffer.")
(defvar-local tadidy--birds nil "The birds: vectors [ID X Y VX PHASE WING FILES].")
(defvar-local tadidy--next-birds 4.0 "Time of the life when the next birds come.")
(defvar-local tadidy--flies nil "The butterflies: vectors [ID HX HY PHASE END WING FILES].")
(defvar-local tadidy--next-fly 2.0 "Time of the life when the next butterfly comes.")
(defvar-local tadidy--life-count 0 "Count of the nodes of the life, for their IDs.")
(defvar-local tadidy--sparkle-alpha nil "Hash table from sparkle ID to its opacity on the screen.")
(defvar-local tadidy--life-dirty nil "Non-nil when the life changed the board without a redraw.")
(defvar-local tadidy--life-delay nil "The time to the next frame of the life timer, or nil.")

(defvar rary--anim-timer)
(defvar rary--in-tick)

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
  "e" #'tadidy-open-entry
  "E" #'tadidy-build
  "c" #'tadidy-capture
  "n" #'tadidy-create
  "g" #'tadidy-refresh
  "f" #'tadidy-next-day
  "F" #'tadidy-thread
  "b" #'tadidy-previous-day
  "." #'tadidy-today
  "j" #'tadidy-goto-date
  "w" #'tadidy-week
  "m" #'tadidy-month-open-from-road
  "<remap> <rary-zoom-in>" #'tadidy-zoom-in
  "<remap> <rary-zoom-out>" #'tadidy-zoom-out
  "<remap> <rary-wheel>" #'tadidy-wheel
  "<remap> <rary-zoom-reset>" #'tadidy-zoom-reset
  "<delete>" #'tadidy-delete
  "<deletechar>" #'tadidy-delete
  "DEL" #'tadidy-delete
  "<" #'tadidy-smaller
  ">" #'tadidy-larger
  "*" #'tadidy-mark
  "a" #'tadidy-agenda
  "p" #'tadidy-outline
  "P" #'tadidy-walk
  "i" #'tadidy-preview
  "r" #'tadidy-ritual
  "M" #'tadidy-sweep
  "?" #'tadidy-help
  "Q" #'tadidy-quests
  "<escape>" #'tadidy-escape
  "q" #'quit-window
  "<double-mouse-1>" #'tadidy-mouse-open
  ;; The keys of rary-text change nodes, not Org.
  "o" #'tadidy-refuse-edit
  "C-c C-f" #'tadidy-refuse-edit
  "C-c C-o" #'tadidy-refuse-edit
  "C-c C-j" #'tadidy-refuse-edit)

;; The edit commands of rary change the board only, not Org.  A remap
;; is not recursive, so the remaps of rary-mode-map need a remap too.
(dolist (command '(rary-new-node rary-rename rary-set-color rary-link
                   rary-edit-edge-label rary-layout rary-duplicate rary-copy rary-cut
                   rary-paste rary-nudge
                   kill-ring-save kill-region yank))
  (keymap-set tadidy-mode-map (format "<remap> <%s>" command) #'tadidy-refuse-edit))

;; The undo keys undo the last verb in Org, the redo keys do it again,
;; and the menu keys of rary show the menu panel of Tadidy.
(keymap-set tadidy-mode-map "<remap> <undo>" #'tadidy-undo)
(keymap-set tadidy-mode-map "<remap> <rary-undo>" #'tadidy-undo)
(keymap-set tadidy-mode-map "<remap> <rary-redo>" #'tadidy-redo)
(keymap-set tadidy-mode-map "<remap> <undo-redo>" #'tadidy-redo)
(keymap-set tadidy-mode-map "<remap> <rary-context-menu-open>" #'tadidy-context-menu)

;; The delete keys of rary delete the entry in Org.
(keymap-set tadidy-mode-map "<remap> <rary-delete-selection>" #'tadidy-delete)

;;;;; Org keys

(defconst tadidy--org-commands
  '((tadidy-done org-todo org-agenda-todo)
    (tadidy-reschedule org-schedule org-agenda-schedule)
    (tadidy-deadline org-deadline org-agenda-deadline)
    (tadidy-archive org-archive-subtree-default org-archive-subtree org-agenda-archive)
    (tadidy-delete org-cut-special org-cut-subtree org-agenda-kill)
    (tadidy-tags org-set-tags-command org-agenda-set-tags)
    (tadidy-priority org-priority org-agenda-priority)
    (tadidy-sheet org-set-property)
    (tadidy-open-entry org-edit-special)
    (tadidy-open-link org-open-at-point org-agenda-open-link)
    (tadidy-ctrl-c-ctrl-c org-ctrl-c-ctrl-c)
    (tadidy-capture org-insert-heading org-insert-heading-respect-content org-capture)
    (tadidy-move-up org-move-subtree-up org-metaup)
    (tadidy-move-down org-move-subtree-down org-metadown)
    (tadidy-refile org-refile org-agenda-refile)
    (tadidy-clock-in org-clock-in org-agenda-clock-in)
    (tadidy-clock-out org-clock-out org-agenda-clock-out)
    (tadidy-clock-goto org-clock-goto org-agenda-clock-goto)
    (tadidy-next-day org-agenda-later)
    (tadidy-previous-day org-agenda-earlier)
    (tadidy-today org-agenda-goto-today)
    (tadidy-goto-date org-agenda-goto-date)
    (tadidy-week org-agenda-week-view)
    (tadidy-month-open-from-road org-agenda-month-view)
    (tadidy-refresh org-agenda-redo org-agenda-redo-all))
  "The Org commands of the commands of the game: (COMMAND ORG...).
The keys of the Org commands ORG run COMMAND in the game, see
`tadidy--org-keys-set'.")

(defconst tadidy--org-free '(tadidy-refuse-edit rary-select-toward)
  "Commands of the boards whose keys an Org key can take.
Tadidy refuses the edit commands of rary, and does not use the
selection of rary toward a side.  See `tadidy--org-keys-set'.")

(defvar-local tadidy--org-keys nil
  "The Org keys of the board: a list of (KEY COMMAND ORG SET).
KEY is a key vector of the Org command ORG, COMMAND the command of
Tadidy for it.  SET is t when KEY works in the board, `same' when KEY
is already a key of COMMAND, nil when a key of Tadidy takes it.  See
`tadidy--org-keys-set'.")

(defun tadidy--org-keys-set (table map)
  "Give the current board the keys of the Org commands of TABLE, over MAP.
TABLE is as `tadidy--org-commands'.  The keys come from
`org-mode-map' (from `org-agenda-mode-map' for an org-agenda- command)
and from `global-map', read now: a key that the user gives to an Org
command works too.  A key that MAP binds to another command is a
conflict and stays out, except the commands of `tadidy--org-free' and
the commands that MAP remaps to `tadidy-refuse-edit'.  The other keys
run `tadidy-org-key' in a keymap over MAP, the local map of the board.
Set `tadidy--org-keys'.  The major modes of the boards call it."
  (let ((layer (make-sparse-keymap))
        (keys nil))
    (pcase-dolist (`(,command . ,orgs) table)
      (dolist (org orgs)
        (dolist (key (where-is-internal org (list (if (string-prefix-p "org-agenda-" (symbol-name org))
                                                      org-agenda-mode-map
                                                    org-mode-map)
                                                  global-map)))
          (unless (or (assoc key keys)
                      (memq (aref key 0) '(menu-bar tool-bar remap))
                      (mouse-event-p (aref key 0)))
            ;; A number: a prefix of KEY is not a prefix key in MAP.
            (let* ((old (let ((b (lookup-key map key)))
                          (if (numberp b) (lookup-key map (seq-take key b)) b)))
                   (set (cond ((eq old command) 'same)
                              ((or (null old) (memq old tadidy--org-free)
                                   (and (symbolp old)
                                        (eq (command-remapping old nil (list map)) 'tadidy-refuse-edit)))
                               t))))
              (when (eq set t)
                (define-key layer key #'tadidy-org-key))
              (push (list key command org set) keys))))))
    (setq tadidy--org-keys (nreverse keys))
    (use-local-map (make-composed-keymap layer map))))

(defun tadidy-org-key ()
  "Run the command of Tadidy for the Org key that called it.
Then tell in the echo area that the key works as in Org.  See
`tadidy--org-keys-set'."
  (interactive)
  (let* ((key (this-single-command-keys))
         (command (nth 1 (assoc key tadidy--org-keys)))
         (run (and command (or (command-remapping command) command))))
    (when run
      (setq this-command run)
      (call-interactively run)
      (unless (eq run 'tadidy-week-ignore)
        (message "%s : comme dans Org" (key-description key))))))

(defun tadidy--org-key-set-p (text)
  "Return non-nil when TEXT starts with an Org key that works in this board.
A key that is already a key of Tadidy does not count.  See
`tadidy--org-keys'."
  ;; A key is case sensitive: J is not j.
  (let ((case-fold-search nil))
    (seq-some (pcase-lambda (`(,key ,_ ,_ ,set))
                (and (eq set t)
                     (string-match-p (concat "\\`" (regexp-quote (key-description key)) "\\(?: \\|\\'\\)")
                                     text)))
              tadidy--org-keys)))

(defun tadidy--org-hint (spec)
  "Return the Org key of SPEC, a string for `substitute-command-keys'.
When the key works in this board too, add \" (marche aussi ici)\"."
  (let ((text (tadidy--keys spec)))
    (if (tadidy--org-key-set-p text) (concat text " (marche aussi ici)") text)))

(defun tadidy--org-keys-of (commands)
  "Return (SET . CONFLICTS), the Org keys of COMMANDS as text.
SET are the keys that work in this board, CONFLICTS the keys that a
key of Tadidy takes.  The keys of `org-mode-map' come first."
  (let (set conflicts)
    (pcase-dolist (`(,key ,command ,_ ,ok)
                   (seq-sort-by (lambda (k) (if (string-prefix-p "org-agenda-" (symbol-name (nth 2 k))) 1 0))
                                #'< tadidy--org-keys))
      (when (memq command commands)
        (push (key-description key) (if ok set conflicts))))
    (cons (nreverse set) (nreverse conflicts))))

(defun tadidy--dark-p ()
  "Return non-nil when the scene has the dark look.
In a board of rary, it is the look of the board (see `rary-dark-p'):
the sun and moon button, the key \\`T' and, in the appearance `auto',
the Emacs theme change it.  Out of a board, it is the background of
the frame."
  (if (derived-mode-p 'rary-mode)
      (rary-dark-p)
    (eq (frame-parameter nil 'background-mode) 'dark)))

(defvar tadidy--appearance nil
  "Appearance of the boards of Tadidy: `auto', `light' or `dark'.
Nil before the first change.  See `tadidy--appearance-changed'.")

(defun tadidy--appearance-follow ()
  "Give the board the appearance of the boards of Tadidy, and follow its changes.
This is in the body of `tadidy-mode' and of `tadidy-month-mode'."
  (when (and tadidy--appearance (not (eq tadidy--appearance (rary-appearance))))
    (rary-set-appearance tadidy--appearance))
  (add-hook 'rary-appearance-changed-hook #'tadidy--appearance-changed nil t))

(defun tadidy--appearance-changed ()
  "Draw the board again in its new light or dark look.
The other boards of Tadidy (the game and the month view) take the
same appearance and draw again too.  The crossfade of rary hides the
change.  This is in `rary-appearance-changed-hook'."
  (setq tadidy--appearance (rary-appearance))
  (dolist (buf (buffer-list))
    (with-current-buffer buf
      (when (and (derived-mode-p 'tadidy-mode 'tadidy-month-mode)
                 (not (eq (rary-appearance) tadidy--appearance)))
        (rary-set-appearance tadidy--appearance))))
  (if (derived-mode-p 'tadidy-month-mode)
      (tadidy-month-refresh)
    (tadidy--restyle)))

(defun tadidy--restyle ()
  "Draw the game again in the look of `tadidy--dark-p'.
Make all the loaded days again: the decor, the sky, the ground, the
bands, the names and the -dark images.  Then the player, the toolbar,
the labels, the HUD, the clouds of the sky and the bubble of the
current item.  No effect of rary-fx and no fade: the crossfade of the
appearance shows the change."
  (when tadidy--days
    (let ((dark (tadidy--dark-p))
          (rary-fx nil)
          (rary-animate nil))
      (tadidy--toolbar-make)
      (tadidy--text-style)
      (when (and tadidy--week tadidy--screen-text)
        (rary-set-caption-style :screen nil))
      (setq tadidy--images (tadidy--player-images dark)
            tadidy--shown nil
            ;; A new place makes the clouds again, see `tadidy--sky-show'.
            tadidy--sky-shown (cons nil (cdr tadidy--sky-shown)))
      (when (and tadidy--shadow (tadidy-asset-file 'shadow dark))
        (rary-update-node "shadow" :image (tadidy-asset-file 'shadow dark)))
      (when (and tadidy--body (rary-node "player"))
        (tadidy--place-player))
      (tadidy--build t)
      (tadidy--set-hud)
      (when (and tadidy--at (not tadidy--week) (not (rary-popover)))
        (tadidy--bubble tadidy--at)))))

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
  "Return the ID of the single selected item, else of the item near the player.
Without such an item, or when it is not an Org entry (a door, the
manhole), signal a `user-error'."
  (let ((id (or (tadidy--selected) (and tadidy--at (tadidy--item tadidy--at) tadidy--at))))
    (if (and id (plist-get (tadidy--item id) :marker))
        id
      (user-error "Choisissez d'abord une entrée"))))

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

(defconst tadidy--key-names
  '(("<left>" . "←") ("<right>" . "→") ("<up>" . "↑") ("<down>" . "↓")
    ("<delete>" . "Suppr") ("<deletechar>" . "Suppr") ("<backtab>" . "S-TAB") ("<escape>" . "Échap")
    ("+" . "+") ("C-/" . "C-/"))
  "Names of keys for the help, the tips and the messages.
A key with a name comes before the other keys of its command: + comes
before =, C-/ before C-_.")

(defun tadidy--key (command &optional map)
  "Return the keyboard key of COMMAND in MAP, as text.
MAP defaults to `tadidy-mode-map'.  A key of `tadidy--key-names' comes
first, with its name (an arrow, \"Suppr\"), else the shortest key."
  (car (sort (mapcar (lambda (key)
                       (let ((text (key-description key)))
                         (or (cdr (assoc text tadidy--key-names)) text)))
                     (seq-remove (lambda (key) (mouse-event-p (aref key 0)))
                                 (where-is-internal command (or map tadidy-mode-map))))
             :key (lambda (text) (list (if (rassoc text tadidy--key-names) 0 1) (length text))))))

(defun tadidy--help-line ()
  "Return the help line of the HUD, made from the keys of `tadidy-mode-map'."
  (format "%s%s marcher · %s sauter · %s objet suivant · %s ouvrir · %s fait · %s créer · %s quêtes · clic droit : menu"
          (tadidy--key 'tadidy-left) (tadidy--key 'tadidy-right) (tadidy--key 'tadidy-jump)
          (tadidy--key 'tadidy-next) (tadidy--key 'rary-activate) (tadidy--key 'tadidy-done)
          (tadidy--key 'tadidy-create) (tadidy--key 'tadidy-quests)))

(defun tadidy--now ()
  "Return (TODAY . MINUTES) for `tadidy-scene': the date and time of now."
  (let ((time (decode-time)))
    (cons (calendar-current-date) (+ (* 60 (decoded-time-hour time)) (decoded-time-minute time)))))

;;;;; Files that Tadidy reads

(defvar-local tadidy--local-files nil
  "Files that the game buffer reads in place of the agenda files, or nil.
The demo of the welcome panel and the film set it in the game buffer:
the agenda files of the user do not change.  See `tadidy--files'.")

(defvar tadidy--missing nil
  "Files that do not exist and that a toast named, in this session.")

(defun tadidy--files ()
  "Return the Org files that Tadidy reads, all of them on the disk.
The files are `tadidy--local-files' of the game buffer, else the value
of the function `org-agenda-files'.  A file that does not exist does
not count: Org asks no question about it.  A toast names it, one time
in the session.  All the reads of Tadidy use this list: the road, the
week and month views, the outline, the agenda of the day and the watch
of the files."
  (let* ((game (get-buffer tadidy--buffer))
         (files (or (and game (buffer-local-value 'tadidy--local-files game))
                    (org-agenda-files t))))
    (seq-filter (lambda (file)
                  (or (file-exists-p file)
                      (progn
                        (unless (member file tadidy--missing)
                          (push file tadidy--missing)
                          (if game
                              (with-current-buffer game
                                (tadidy--toast (concat "Fichier introuvable : "
                                                       (file-name-nondirectory file))))
                            (message "Fichier introuvable : %s" file)))
                        nil)))
                files)))

(defun tadidy--save-option (variable value)
  "Set VARIABLE to VALUE and save it for the next sessions.
In an Emacs without an init file (emacs -Q), only set it."
  (condition-case nil
      (customize-save-variable variable value)
    (error (customize-set-variable variable value))))

(defconst tadidy--demo
  (expand-file-name "demo/demo.org" (file-name-directory (macroexp-file-name)))
  "The demo agenda of the repository.  Tadidy reads it and never changes it.")

(defun tadidy--demo-copy ()
  "Copy the demo agenda to a new temporary directory and return the copy.
Replace each token @JN@ with the date of today plus N days, as YYYY-MM-DD.
The demo rooms (demo/rooms/) go to rooms/ in the same directory: the
property TADIDY_ROOM of a demo entry names a file there."
  (let ((file (expand-file-name "demo.org" (make-temp-file "tadidy-demo-" t)))
        (today (org-today)))
    (copy-directory (expand-file-name "rooms" (file-name-directory tadidy--demo))
                    (expand-file-name "rooms/" (file-name-directory file)) nil nil t)
    (with-temp-file file
      (insert-file-contents tadidy--demo)
      (while (re-search-forward "@J\\(-?[0-9]+\\)@" nil t)
        (pcase-let ((`(,month ,day ,year) (calendar-gregorian-from-absolute
                                           (+ today (string-to-number (match-string 1))))))
          (replace-match (format "%04d-%02d-%02d" year month day) t t))))
    file))

(defun tadidy--with-files (files)
  "Make the game buffer read FILES in place of the agenda files.
Make the game buffer when it does not exist.  When it shows days, draw
them again from FILES.  Return the game buffer."
  (with-current-buffer (get-buffer-create tadidy--buffer)
    (unless (derived-mode-p 'tadidy-mode)
      (tadidy-mode))
    (setq tadidy--local-files files)
    (when (and tadidy--days (> (hash-table-count tadidy--days) 0))
      (tadidy--build t))
    (current-buffer)))

(defun tadidy--welcome ()
  "Show the welcome panel: Tadidy has no file to read.
\"Choisir mes fichiers Org\" reads an Org file and saves it in
`org-agenda-files'.  \"Essayer avec la démo\" reads a copy of the demo
agenda in a temporary directory: the options of the user do not
change, and the verbs write in the copy."
  (let ((board (current-buffer)))
    (rary-show-panel
     '(:title "Bienvenue dans Tadidy"
       :width 460
       :sections ((:items ((:type text
                            :text "Tadidy montre votre agenda Org comme une route de jeu. Il lit les fichiers de votre agenda Org : aucun n'est défini pour le moment."))))
       :buttons ((:key demo :label "Essayer avec la démo")
                 (:key choose :label "Choisir mes fichiers Org" :hint "RET" :primary t)))
     (lambda (action _values)
       (when (buffer-live-p board)
         (with-current-buffer board
           (pcase action
             ('choose
              (let ((file (expand-file-name (read-file-name "Fichier Org de votre agenda : " nil nil t))))
                (tadidy--save-option 'org-agenda-files (list file))
                (setq tadidy--missing nil)
                (tadidy--build t)
                (tadidy--toast (concat "Tadidy lit " (file-name-nondirectory file)))
                (tadidy--tour-maybe)))
             ('demo
              (tadidy--with-files (list (tadidy--demo-copy)))
              (tadidy--toast "Démo : une copie, vos réglages ne changent pas")
              (tadidy--tour-maybe)))))))))

(defun tadidy--target-file (target)
  "Return the file of the capture TARGET, or nil when TARGET names no file.
TARGET is as in `org-capture-templates', for example (file \"x.org\")."
  (and (memq (car target) '(file file+headline file+olp file+regexp file+olp+datetree
                                  file+function))
       (stringp (nth 1 target))
       (expand-file-name (nth 1 target) org-directory)))

(defun tadidy--choose-target (then)
  "Show a panel of the files that Tadidy reads, to save the target of new entries.
The choice goes in `tadidy-capture-target', saved for the next
sessions.  Then call THEN.  Without a file to read, show the welcome
panel."
  (let ((files (tadidy--files))
        (board (current-buffer)))
    (if (not files)
        (progn (tadidy--toast "Aucun fichier d'agenda : choisissez vos fichiers Org")
               (tadidy--welcome))
      (rary-show-panel
       (list :title "Où créer les entrées ?"
             :subtitle "Ce fichier n'est pas lu par Tadidy : l'entrée ne se verrait pas."
             :width 480
             :sections
             `((:items ((:type choice :key file :value ,(car files)
                         :rows ,(mapcar (lambda (f) (list :value f :title (file-name-nondirectory f)
                                                          :detail (abbreviate-file-name f)))
                                        files)))))
             :buttons '((:key back :label "Annuler")
                        (:key ok :label "Créer ici" :hint "RET" :primary t)))
       (lambda (action values)
         (when (and (eq action 'ok) (buffer-live-p board))
           (with-current-buffer board
             (tadidy--save-option 'tadidy-capture-target
                                  (list 'file (abbreviate-file-name (alist-get 'file values))))
             (funcall then))))))))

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
`game', :entries, :ids (the node IDs), :total and :done (the counts of
the entries and of the done entries), :weather (the load and the
weather of `tadidy--weather'), :sparkles (the IDs of the
sparkles), :passes and :backdrop (of `tadidy-scene'), :bands (of
`tadidy-layout') and :world (of `tadidy--world-of').  The faded nodes
of a past day fade in 0.3 seconds.  The day has a manhole to the
sewer, see `tadidy--manhole'.  The nodes go on top: call
`tadidy--refresh-scene' after it."
  (let* ((layout (tadidy-layout entries k))
         (scene (tadidy-scene layout (tadidy--k-date k) (tadidy--dark-p) (tadidy--now)
                              (tadidy--prefix k)))
         (nodes (tadidy--secret-hide (append (tadidy--hatches layout k) (plist-get scene :nodes)
                                             (tadidy--manhole layout k)))))
    (dolist (n nodes)
      (puthash (plist-get n :id) n tadidy--nodes))
    (let ((rary-inhibit-change-hooks t))
      (rary-add-nodes nodes)
      (dolist (n nodes)
        (when-let* ((fade (plist-get (plist-get n :data) :fade)))
          (rary-fade-node (plist-get n :id) 1.0 fade 0.3)))
      (tadidy--secret-dim nodes))
    (puthash k (list :lod 'game :entries entries :ids (mapcar (lambda (n) (plist-get n :id)) nodes)
                     :total (length entries)
                     :done (seq-count (lambda (e) (plist-get e :done)) entries)
                     :weather (tadidy--weather entries)
                     :sparkles (mapcan (lambda (n) (and (plist-get (plist-get n :data) :sparkle)
                                                        (list (plist-get n :id))))
                                       nodes)
                     :passes (plist-get scene :passes) :backdrop (plist-get scene :backdrop)
                     :bands (plist-get layout :bands)
                     :world (tadidy--world-of layout))
             tadidy--days)))

(defun tadidy--manhole (layout k)
  "Return the node of the manhole of day K with LAYOUT, in a list.
The manhole lies on the ground just after the pen of the habits: an
item that is not an Org entry.  \\<tadidy-mode-map>\\[tadidy-down] on it opens the sewer."
  (let* ((x0 (plist-get layout :x0))
         (pen (seq-filter #'tadidy--penned-p (plist-get layout :items)))
         (x (if pen
                (+ (apply #'max (mapcar (lambda (it) (+ (plist-get it :x) (plist-get it :w))) pen)) 60)
              (+ x0 110)))
         (item (tadidy--room-item 'room-manhole x 0 :title "Souterrain" :subtitle "Plaque d'égout"
                                   :down (list :kind 'sewer))))
    (when-let* ((node (tadidy--room-node (concat (tadidy--prefix k) "manhole") 'room-manhole
                                         x (plist-get item :y) (tadidy--dark-p) :data (list :entry item))))
      (list node))))

(defun tadidy--unload-day (k)
  "Delete the nodes of day K and forget its record.
Forget the current item, the goal and the popover when they are in it."
  (when-let* ((day (gethash k tadidy--days)))
    (let ((ids (plist-get day :ids)))
      (when (member (rary-popover) ids)
        (rary-hide-popover))
      (when (member tadidy--at ids)
        (setq tadidy--at nil))
      (when (member (plist-get tadidy--reacting :id) ids)
        (setq tadidy--reacting nil))
      (when (member tadidy--handle ids)
        (let ((rary-inhibit-change-hooks t))
          (rary-delete-node "handle"))
        (setq tadidy--handle nil
              tadidy--resizing nil))
      (when (member tadidy--hovered ids)
        (tadidy--glow nil)
        (setq tadidy--hovered nil))
      (setq tadidy--secrets (seq-difference tadidy--secrets ids))
      (setq tadidy--grow (seq-remove (lambda (g) (member (car g) ids)) tadidy--grow))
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
    (dolist (id '("handle" "shadow" "player"))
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
        (let ((top (- (tadidy--week-height))))
          (rary-set-backdrop (list (list x0 -1e6 x1 top sky sky)
                                   (list x0 top x1 0 sky (tadidy--color :dawn dark))))
          (rary-set-decor (tadidy--week-decor)))
      (rary-set-backdrop (cons (list x0 -1e6 x1 0 sky sky)
                               (mapcan (lambda (k) (copy-sequence (plist-get (gethash k tadidy--days)
                                                                             :backdrop)))
                                       ks)))
      (rary-set-decor (tadidy--window-decor))
      (setq tadidy--world (tadidy--window-world))
      (tadidy--fix-body))
    (tadidy--names-apply)
    (tadidy--raise)))

(defconst tadidy--title-top 64
  "Distance in logical pixels from the top of the canvas to the title.
The title is below the toolbar, on its own line: a long title or a
narrow window never puts the two on the same line.")

(defun tadidy--set-hud ()
  "Show the title and the help line of the game, or of the week view.
Below the date of the game: the signs of `tadidy--hud-signs'.  Then
show the tasks without a date in the sky, see `tadidy--sky-show'.
The help line hides while a toast shows,
see `tadidy--toast'.  Then update the toolbar: see
`tadidy--update-toolbar'.  The title is below the toolbar: see
`tadidy--title-top'.
In a place, the title is the breadcrumb: the date, then the places
\(see `tadidy--crumbs'), and the help line is the line of the place.  In
the mode Construire of the palace, the tile bar is above the help
line: see `tadidy--tile-hud'.  A world and a workshop have the time
bar below the title: see `tadidy--chrono-hud'.  The help near an
object is below it: see `tadidy--near-hud-items'."
  (tadidy--update-toolbar)
  (unless tadidy--places
    (pcase-let ((`(,k . ,night) (tadidy--seen-now)))
      (setq tadidy--seen k
            tadidy--hud-night night)))
  (let* ((dark (tadidy--dark-p))
         (place (car tadidy--places))
         (title (cond (tadidy--week (tadidy--week-title))
                      (place (string-join (tadidy--crumbs-fit (tadidy--crumbs)) " › "))
                      (t (tadidy--date-text (tadidy--seen-date)))))
         (top tadidy--title-top))
    (setq tadidy--hud-base
          (append
           (list (list title 0.5 top 'center 15
                       (cond (place (tadidy--place-color (tadidy--place-look place) :hud dark))
                             ((and tadidy--hud-night (not tadidy--week)) (tadidy--color :cream dark))
                             (t (tadidy--color :hud dark)))))
           ;; A toast shows at the bottom center: no help line under it.
           (unless (tadidy--toast-p)
             (list (list (cond (tadidy--week (tadidy--week-help-line))
                               (place (tadidy--place-help-line))
                               (t (tadidy--help-line)))
                         0.5 -12 'center 10
                         (if place
                             (tadidy--place-color (tadidy--place-look place) :hud dark)
                           (tadidy--color :cream dark)))))
           (and (not tadidy--week) (not place) (tadidy--hud-signs top dark))
           (and place (tadidy--chrono-hud top dark))
           (if (tadidy--building-p)
               (tadidy--tile-hud dark)
             (setq tadidy--tile-boxes nil)))
          tadidy--near-hud (tadidy--near-hud-items dark))
    (rary-set-hud (append tadidy--hud-base tadidy--near-hud))
    ;; The texts of a place have the outline of its colors.
    (let ((outline (and place (tadidy--place-color (tadidy--place-look place) :outline dark))))
      (unless (eql outline tadidy--hud-outline)
        (setq tadidy--hud-outline outline)
        (rary-set-hud-style outline (if outline 1 0))))
    (if place
        (tadidy--crumbs-place (tadidy--crumbs-fit (tadidy--crumbs)) top)
      (setq tadidy--crumb-boxes nil)))
  (tadidy--sky-show))

(defvar-local tadidy--weather-box nil
  "(X0 X1 Y0 Y1), the box in canvas pixels of the weather below the date, or nil.
See `tadidy--weather-hover'.")

(defvar-local tadidy--weather-shown nil "Non-nil when the echo area gives the load.")

(defun tadidy--hud-signs (top dark)
  "Return the HUD items below the date, at TOP + 24 pixels, for the theme DARK.
They are the weather of the load of the day at the center of the view
\(see `tadidy--weather'), with the image weather-WEATHER of the month
view, and a gold star for an accomplished day (see
`tadidy--accomplished-p'), else the image `moon' for a day that the
evening ritual closed (see `tadidy--closed-p').  The images have 20
pixels.  With the two signs, the weather is at the left of the center.
Set `tadidy--weather-box'."
  (let* ((day (gethash tadidy--seen tadidy--days))
         (weather (cdr (plist-get day :weather)))
         (y (+ top 24))
         (image (lambda (asset fx align)
                  (list nil fx y align nil nil :image (tadidy-asset-file asset dark) :size 20)))
         (sign (cond ((tadidy--accomplished-p (plist-get day :entries))
                      (lambda (fx align) (list "★" fx y align 16 (tadidy--color :gold dark))))
                     ((tadidy--closed-p (tadidy--k-abs tadidy--seen))
                      (lambda (fx align) (funcall image 'moon fx align)))))
         (win (get-buffer-window nil t))
         (w (if win (window-body-width win t) 0))
         ;; With the two signs, each one is 5 pixels from the center.
         (gap (if (and weather sign (> w 0)) (/ 5.0 w) 0)))
    (setq tadidy--weather-box
          (and weather (> w 0)
               (list (- (/ w 2) (if sign 28 14)) (+ (/ w 2) (if sign 0 14)) (+ top 20) (+ top 48))))
    (delq nil (list (and weather
                         (funcall image (intern (format "weather-%s" weather))
                                  (- 0.5 gap) (if sign 'right 'center)))
                    (and sign (funcall sign (+ 0.5 gap) (if weather 'left 'center)))))))

(defun tadidy--weather-hover (px py)
  "Give the load of the day in the echo area while the pointer is on its weather.
PX, PY is the canvas pixel of the pointer.  This is in
`rary-pointer-move-functions'.  See `tadidy--hud-signs'."
  (let ((on (pcase (and (not (or tadidy--week tadidy--places)) tadidy--weather-box)
              (`(,x0 ,x1 ,y0 ,y1) (and (<= x0 px x1) (<= y0 py y1))))))
    (unless (eq on tadidy--weather-shown)
      (setq tadidy--weather-shown on)
      (when on
        (message "%s" (tadidy--load-text (car (plist-get (gethash tadidy--seen tadidy--days) :weather))))))))

(defun tadidy--resized (_window)
  "Place the HUD again for the new window size.
This is in `window-size-change-functions'."
  (tadidy--set-hud))

(defun tadidy--seen-now ()
  "Return (K . NIGHT) for the point at the center of the view.
K is its day index and NIGHT is non-nil when its time is in the night.
Without a window, or in the week view, the point is the player."
  (let* ((size (and (not tadidy--week) (display-graphic-p) (tadidy--window-size)))
         (x (cond (size (+ (car (rary-view)) (/ (car size) 2.0)))
                  (tadidy--body (tadidy-motion-state-x tadidy--body)))))
    (if x
        (cons (floor x (tadidy--day-width)) (and (tadidy--night-p (cdr (tadidy-x-time x))) t))
      (cons tadidy--day nil))))

(defun tadidy--seen-date ()
  "Return the date (MONTH DAY YEAR) of the day at the center of the view.
Before the first HUD, it is the date of the player."
  (if tadidy--seen (tadidy--k-date tadidy--seen) tadidy--date))

(defun tadidy--view-moved ()
  "Follow the center of the view in the HUD.  This is in `rary-view-changed-hook'.
A pan with the mouse, the wheel or the keys can show another day than
the day of the player: the date of the HUD changes with the view, and
the road loads the days around the view.  The date is cream over the
night.  The week view keeps its title, and a place its breadcrumb."
  (unless (or tadidy--week tadidy--places)
    (let ((seen (tadidy--seen-now)))
      (unless (equal seen (cons tadidy--seen tadidy--hud-night))
        (unless (eql (car seen) tadidy--seen)
          (tadidy--sync-later))
        (tadidy--set-hud)))))

(defun tadidy--sync-later ()
  "Run `tadidy--sync-window' in a timer, just after the current frame."
  (unless (timerp tadidy--sync-timer)
    (setq tadidy--sync-timer (run-with-timer 0 nil #'tadidy--sync-window (current-buffer)))))

(defun tadidy--sync-window (&optional buf)
  "Load the days that the road needs and delete the far days, in BUF.
BUF defaults to the current buffer.  See `tadidy--wanted': a day more
than 2 days from the player and from the day at the center of the
view (`tadidy--seen') goes away, and the view gets its day and its two
neighbors.  Then send the decor and the world once.  The week view
does not change."
  (let ((buf (or buf (current-buffer))))
    (when (buffer-live-p buf)
      (with-current-buffer buf
        (when (timerp tadidy--sync-timer)
          (cancel-timer tadidy--sync-timer))
        (setq tadidy--sync-timer nil)
        (unless (or tadidy--week tadidy--places)
          (let* ((k (car tadidy--focus))
                 (s (or tadidy--seen k))
                 (gone (seq-filter (lambda (d) (and (> (abs (- d k)) 2) (> (abs (- d s)) 2)))
                                   (hash-table-keys tadidy--days)))
                 (new (seq-remove (lambda (d) (gethash d tadidy--days))
                                  (seq-union (tadidy--wanted) (list (1- s) s (1+ s))))))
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
of a day from an end, plan `tadidy--sync-window' after this frame.
In a place, do nothing: see `tadidy--places'."
  (unless tadidy--places
    (let* ((x (tadidy-motion-state-x tadidy--body))
           (focus (tadidy--focus-of x)))
      (tadidy--view-moved)
      (unless (equal focus tadidy--focus)
        (setq tadidy--focus focus)
        (unless (= (car focus) tadidy--day)
          (setq tadidy--day (car focus)
                tadidy--date (tadidy--k-date tadidy--day))
          (tadidy--set-hud))
        (tadidy--sync-later)))))

(defun tadidy--cancel-timers ()
  "Cancel the timers of the game.
They are the timers of the road, the week view, the life, the toast,
the reminder and the time bar."
  (dolist (sym '(tadidy--live-timer tadidy--sync-timer tadidy--week-timer tadidy--life-timer
                 tadidy--toast-timer tadidy--reminder-timer tadidy--chrono-timer))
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

(declare-function rary-set-caption-style "rary" (&rest plist))

(defun tadidy--text-style ()
  "Set the look of the labels of the items and of the captions.
The labels are semibold text with an outline.  When rary takes the
key :screen, a label has 12 points on the screen at each zoom, else
13 points that follow the zoom.  When rary has
`rary-set-caption-style', the captions of the game (the hours, the
time of now) keep their size on the screen too: see
`tadidy--screen-text'."
  (let* ((dark (tadidy--dark-p))
         (style (list :mode 'text :color (tadidy--color :label dark)
                      :outline (tadidy--color :label-line dark))))
    ;; An older rary signals an error for an unknown key.
    (condition-case nil
        (apply #'rary-set-image-label-style (append style '(:size 12 :screen t)))
      (error (apply #'rary-set-image-label-style (append style '(:size 13)))))
    (setq tadidy--screen-text (fboundp 'rary-set-caption-style))
    (when tadidy--screen-text
      (rary-set-caption-style :screen t))))

(defun tadidy--reset (date)
  "Start the road again at DATE (MONTH DAY YEAR): DATE is the day index 0.
Load DATE and its two neighbors, put the player at the start of DATE
and show the start view.  The next day loads after the first frame."
  (tadidy--cancel-timers)
  (rary-stop-animation 'tadidy-motion)
  (rary-stop-animation 'tadidy-review)
  (rary-stop-animation 'tadidy-burst)
  (rary-hide-popover)
  (tadidy-week-mode -1)
  (let ((rary-inhibit-change-hooks t))
    (rary-clear))
  (tadidy--toolbar-make)
  (clrhash tadidy--nodes)
  (tadidy--text-style)
  (rary-set-text-min-px 4)
  ;; No outline: the title is on the sky and the help line on the ground.
  (rary-set-hud-style nil 0)
  (setq tadidy--hud-outline nil)
  (tadidy--life-forget)
  (setq tadidy--sky-shown nil)
  (tadidy--motes-clear)
  (setq tadidy--days (make-hash-table)
        tadidy--secrets nil
        tadidy--origin (calendar-absolute-from-gregorian date)
        tadidy--places nil
        tadidy--place-layout nil
        tadidy--place-life nil
        tadidy--week nil
        tadidy--at nil
        tadidy--goal nil
        tadidy--keys nil
        tadidy--latch nil
        tadidy--look 0.0
        tadidy--body nil
        tadidy--handle nil
        tadidy--resizing nil)
  (tadidy--put-player 0)
  (dolist (k '(-1 0 1))
    (tadidy--load-day k (tadidy-day-entries (tadidy--k-date k))))
  ;; After the read: the read visits the agenda files.
  (tadidy--watch)
  (tadidy--add-player)
  (tadidy--refresh-scene)
  (tadidy--set-hud)
  (tadidy--sync-later)
  (tadidy--start-view 0)
  (tadidy--reminder-start)
  (tadidy--life-wake t))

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
their nodes.  The player keeps its place.  The sky shows the tasks
without a date again, see `tadidy--sky-show'.  In the week view, draw
the week again.  In a place, draw the place again: see
`tadidy--place-build'."
  (when (timerp tadidy--live-timer)
    (cancel-timer tadidy--live-timer)
    (setq tadidy--live-timer nil))
  (tadidy--watch)
  (cond
   (tadidy--places (tadidy--place-build force))
   (tadidy--week
    (when (eq tadidy--week 'open)
      (tadidy--week-show tadidy--week-first)))
   (t
    ;; ponytail: a change of a file reads all the loaded days of that file
    ;; again (up to 5 reads, about 30 ms each for 400 headings), to find
    ;; the days that changed.  Upgrade path: read only the days that the
    ;; changed region names, when the file has no repeater and no sexp.
    (let ((changed nil)
          (accomplished nil))
      (dolist (k (tadidy--loaded))
        (let ((entries (tadidy-day-entries (tadidy--k-date k)))
              (old (plist-get (gethash k tadidy--days) :entries)))
          (when (or force (not (equal entries old)))
            (tadidy--rebuild-day k entries)
            (when (and (tadidy--accomplished-p entries) (not (tadidy--accomplished-p old)))
              (push k accomplished))
            (setq changed t))))
      (when changed
        (tadidy--refresh-scene)
        (tadidy--set-hud)
        (tadidy--hover (rary-hovered) nil nil)
        (tadidy--place-handle))
      (mapc #'tadidy--day-accomplished accomplished)
      (tadidy--sky-show)
      (tadidy--sync-later)))))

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
on the right.  In a place, the ground and the ceiling of the place
fill the window: see `tadidy--place-zoom'."
  (when-let* ((win (get-buffer-window nil t)))
    (if tadidy--place-layout
        (tadidy--place-zoom (plist-get tadidy--place-layout :ceiling))
      (/ (window-body-width win t)
         (float (+ 60 (tadidy-time-x (+ (* 60 tadidy-view-end) 30))))))))

(defun tadidy--start-view-of (k)
  "Return the start view (X Y ZOOM) of day K, or nil without a window.
The view shows the start of the day to `tadidy-view-end' at the zoom
of the game times `tadidy--zoom-factor', with the ground at 80% of the
height.  The start of the day has the player and the routines."
  (when-let* ((base (tadidy--game-zoom)))
    (setq tadidy--zoom base)
    (let ((zoom (* base tadidy--zoom-factor)))
      (list (- (* k (tadidy--day-width)) 60) (- (* 0.8 (cdr (tadidy--window-size zoom)))) zoom))))

(defun tadidy--start-view (k &optional glide)
  "Show the start view of day K, see `tadidy--start-view-of'.
GLIDE non-nil moves the view there in 0.35 seconds."
  (pcase (tadidy--start-view-of k)
    (`(,x ,y ,zoom) (if glide (tadidy--glide x y zoom 0.35) (tadidy--set-view x y zoom)))))

;;;;; Camera on whole pixels

;; Text and images are sharp when the view starts on a whole device
;; pixel.  The camera keeps its view in `tadidy--cam' without rounding,
;; so its motion stays smooth, and sends rary the view on whole device
;; pixels.

(defun tadidy--pixel-scale ()
  "Return the number of device pixels in one logical pixel of the game window."
  (if-let* ((win (get-buffer-window nil t)))
      (frame-scale-factor (window-frame win))
    1.0))

(defun tadidy--align (x y zoom)
  "Return the view (X Y ZOOM) on whole device pixels.
X times ZOOM times `tadidy--pixel-scale' is a whole number, and Y too."
  (let ((k (* zoom (tadidy--pixel-scale))))
    (list (/ (fround (* x k)) k) (/ (fround (* y k)) k) zoom)))

(defun tadidy--put-view (x y zoom)
  "Set the camera to X, Y and ZOOM, and send it to rary on whole device pixels.
`tadidy--cam' keeps X and Y without rounding.  See `tadidy--align'."
  (setq tadidy--cam (list x y zoom))
  (apply #'rary-set-view (tadidy--align x y zoom)))

(defun tadidy--set-view (x y zoom)
  "Stop the glide of the camera and set the camera to X, Y and ZOOM."
  (rary-stop-animation 'tadidy-view)
  (tadidy--put-view x y zoom))

(defun tadidy--cam-view ()
  "Return the view (X Y ZOOM) of the camera, not rounded.
It is `tadidy--cam' while rary shows it, else the view of rary: for
example after a pan of rary."
  (let ((view (rary-view)))
    (if (and tadidy--cam (equal view (apply #'tadidy--align tadidy--cam)))
        tadidy--cam
      view)))

(defun tadidy--ease-in-out (u)
  "Return the cubic ease in and out of U, from 0.0 to 1.0."
  (if (< u 0.5) (* 4 u u u) (- 1 (/ (expt (- 2 (* 2 u)) 3) 2))))

(defun tadidy--glide (x y zoom &optional seconds)
  "Move the camera to X, Y and ZOOM in SECONDS (default 0.25).
As in `rary-animate-view', the motion eases in and out, and the zoom
changes at a constant rate in log space around the world point that
has the same pixel at the start and at the end.  Each frame goes to
rary through `tadidy--put-view'.  `tadidy--gliding' is the target while
the glide runs: the camera of the player waits for its end.  Without
`rary-animate' or a window, set the view at once."
  (pcase-let* ((`(,x0 ,y0 ,z0) (tadidy--cam-view))
               (r (log (/ zoom z0)))
               ;; The fixed world point: z0 (P - V0) = z (P - V1).
               (px (and (> (abs r) 1e-4) (/ (- (* zoom x) (* z0 x0)) (- zoom z0))))
               (py (and px (/ (- (* zoom y) (* z0 y0)) (- zoom z0))))
               (seconds (or seconds 0.25))
               (start (float-time)))
    ;; The stop of the last glide sets `tadidy--gliding' to nil.
    (rary-stop-animation 'tadidy-view)
    (setq tadidy--gliding (list x y zoom))
    (rary-run-animation
     'tadidy-view
     (lambda (now)
       (if (not now)
           (setq tadidy--gliding nil)
         (let* ((u (if (= now 1.0e+INF) 1.0 (min 1.0 (max 0.0 (/ (- now start) seconds)))))
                (e (tadidy--ease-in-out u))
                (z (* z0 (exp (* r e)))))
           (cond ((= u 1.0) (tadidy--put-view x y zoom) (setq tadidy--gliding nil))
                 (px (tadidy--put-view (- px (/ (* z0 (- px x0)) z)) (- py (/ (* z0 (- py y0)) z)) z))
                 (t (tadidy--put-view (+ x0 (* e (- x x0))) (+ y0 (* e (- y y0))) z)))
           (and tadidy--gliding t)))))))

;;;;; Zoom of the game

(defconst tadidy--zoom-step 1.15 "Factor of one step of the zoom of the game.")

(defconst tadidy--zoom-range '(0.5 . 2.5)
  "Lowest and highest zoom of the game, as parts of the start zoom.
One more step out from the lowest zoom shows the week view.")

(defconst tadidy--zoom-time 0.15 "Time in seconds of one step of the zoom.")

(defun tadidy--zoom-to (factor &optional px py seconds)
  "Zoom the game to FACTOR times the start zoom, in SECONDS.
SECONDS defaults to `tadidy--zoom-time'.  FACTOR stays in
`tadidy--zoom-range', and 1 at least in a place.  With the canvas
pixel PX, PY, the world point under it stays under it.  Else the
camera goes to the player, as it follows it: see
`tadidy--camera-target'.  The camera keeps this zoom."
  (when-let* ((base (tadidy--game-zoom)))
    ;; A place fills the canvas: no zoom out of its start zoom.
    (setq tadidy--zoom base
          tadidy--zoom-factor (min (cdr tadidy--zoom-range)
                                   (max (if tadidy--places 1.0 (car tadidy--zoom-range)) factor)))
    (let ((zoom (* base tadidy--zoom-factor)))
      ;; The look ahead is a part of the width of the view: it follows the zoom.
      (unless px
        (setq tadidy--look (* tadidy--look (/ (nth 2 (tadidy--cam-view)) zoom))))
      (pcase (if px
                 (pcase-let* ((`(,vx ,vy ,z) (tadidy--cam-view))
                              (s (tadidy--pixel-scale)))
                   (list (+ vx (/ px (* z s)) (- (/ px (* zoom s))))
                         (+ vy (/ py (* z s)) (- (/ py (* zoom s))))
                         zoom))
               (tadidy--camera-target zoom))
        (`(,x ,y ,z) (tadidy--glide x y z (or seconds tadidy--zoom-time)))))))

(defun tadidy--zoom-step-by (dir &optional px py)
  "Zoom the game one step in when DIR is 1, out when DIR is -1.
PX and PY are as in `tadidy--zoom-to'.  One more step out from the
lowest zoom shows the week view."
  (if (and (< dir 0) (<= tadidy--zoom-factor (+ (car tadidy--zoom-range) 1e-6)))
      (tadidy--week-open)
    (tadidy--zoom-to (* tadidy--zoom-factor (expt tadidy--zoom-step dir)) px py)))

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
stays in the low half.  In a place, the view stays in the place: from
:x0 to :x1, below its :ceiling (see `tadidy--place-bound')."
  (when-let* ((size (tadidy--window-size zoom)))
    (pcase-let* ((`(,w . ,h) size)
                 (head (- (tadidy-motion-state-y tadidy--body) (cdr (tadidy--player-size))))
                 (x (- (+ (tadidy-motion-state-x tadidy--body) tadidy--look) (* 0.5 w)))
                 (y (min (- (* 0.8 h)) (- head (* 0.5 h)))))
      (if-let* ((layout tadidy--place-layout))
          (list (tadidy--place-bound x w (plist-get layout :x0) (plist-get layout :x1))
                (tadidy--place-bound y h (plist-get layout :ceiling) (plist-get layout :bottom))
                zoom)
        (list x y zoom)))))

(defun tadidy--place-bound (v size lo hi)
  "Return the start V of a view of SIZE moved into LO to HI.
A view larger than LO to HI is centered on it."
  (if (> size (- hi lo))
      (- (/ (+ lo hi) 2.0) (/ size 2.0))
    (max lo (min (- hi size) v))))

(defun tadidy--camera (&optional dt)
  "Move the view to the player after a step of DT seconds.  Keep the zoom.
The view looks ahead of the player in the direction of its run: the
player is `tadidy--look-ahead' of the width behind the center of the
view.  The look ahead changes only during a run, so the view does
not move after a stop.  See `tadidy--camera-target'.  The view moves
part of the way at each step; DT nil moves it all the way.  The week
view and a glide (see `tadidy--glide') do not move.  The view goes to
rary on whole device pixels: see `tadidy--put-view'.  Return non-nil
when the view must move again."
  (when-let* (((not (or tadidy--week tadidy--gliding)))
              (size (tadidy--window-size)))
    (let ((speed (tadidy-motion-state-vx tadidy--body)))
      (when (> (abs speed) (* 0.5 tadidy-motion-run-speed))
        (setq tadidy--look (tadidy--ease tadidy--look
                                         (* tadidy--look-ahead (car size) (cl-signum speed))
                                         2.5 dt))))
    (pcase-let* ((`(,vx ,vy ,zoom) (tadidy--cam-view))
                 (`(,tx ,ty) (tadidy--camera-target zoom))
                 (nx (tadidy--ease vx tx 6 dt))
                 (ny (tadidy--ease vy ty 6 dt)))
      (unless (and (= nx vx) (= ny vy))
        (tadidy--put-view nx ny zoom))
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
      ('t (unless tadidy--tracking (tadidy--track t))
          (with-current-buffer tadidy--buffer
            (tadidy--life-wake)))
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
`none' without a source, while a panel shows (its keys do not move
the player), during a pass to another place (see `tadidy--pass') and
during the play of a world (see `tadidy-play').
During a film, only `tadidy--intent-function' is a source: see
`tadidy--film'."
  (cond ((or (rary-panel) (tadidy--passing-p) tadidy--play) 'none)
        (tadidy--intent-function (funcall tadidy--intent-function))
        ((and (not tadidy--film) (tadidy--keys-seen-p)) (tadidy-motion-keys-of (rary-keys-down)))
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
    (when (consp held)
      (setq tadidy--goal nil
            tadidy--pinned nil))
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
          tadidy--goal nil
          tadidy--pinned t)
    (tadidy--arrive (plist-get goal :id))
    (when teleport
      (message "Le personnage n'a pas trouvé de chemin : il est placé à côté de l'entrée"))
    (tadidy--play-arrived (plist-get goal :id))))

(defun tadidy--motion-update (dt now)
  "Move the player for a step of DT seconds that ends at time NOW.
Then move the node, the animation, the dust, the current item and the
view.  DT nil is a step without a view on the screen: the view goes
to its end at once.  Return non-nil when the view must move again."
  (let ((before tadidy--body)
        (step (or dt (/ 1.0 60))))
    (setq tadidy--body (tadidy-motion-step before (tadidy--input now) step tadidy--world))
    ;; A place has walls at its ends.
    (when-let* ((layout tadidy--place-layout)
                (x (tadidy-motion-state-x tadidy--body))
                (x0 (+ (plist-get layout :x0) 20))
                (x1 (- (plist-get layout :x1) 20))
                ((not (<= x0 x x1))))
      (setf (tadidy-motion-state-x tadidy--body) (float (max x0 (min x1 x)))
            (tadidy-motion-state-vx tadidy--body) 0.0))
    (setq tadidy--anim (tadidy-motion-animate tadidy--anim before tadidy--body step))
    (when tadidy--secrets
      (tadidy--secrets-near))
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
  (tadidy--tile-room-check)
  (unless (or tadidy--goal (and tadidy--pinned tadidy--at))
    (setq tadidy--pinned nil)
    (let ((id (tadidy--near-item)))
      (unless (equal id tadidy--at)
        (if id (tadidy--arrive id) (setq tadidy--at nil)))))
  (let ((near (and (not tadidy--goal) tadidy--at)))
    (unless (equal near (plist-get tadidy--reacting :id))
      (tadidy--react near)))
  (tadidy--near-update)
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
        ;; The ambient life moves in the same frame, at 20 frames/s at most.
        (when screen
          (setq tadidy--life-acc (+ tadidy--life-acc dt))
          (when (>= tadidy--life-acc tadidy--life-fast)
            (when (tadidy--life-live-p)
              (tadidy--life-step (min 0.1 tadidy--life-acc)))
            (setq tadidy--life-acc 0.0)))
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

(defun tadidy--hold-gc-until-rest ()
  "Delay the garbage collection until one second of idle time, at rest.
A change between the game and the week view makes more than 1 MB of
garbage: with the default `gc-cons-threshold', a collection of about
30 ms runs in the change.  See `tadidy--gc-at-rest'."
  (tadidy--hold-gc t)
  (run-with-idle-timer 1.0 nil #'tadidy--gc-at-rest (current-buffer)))

(defun tadidy--gc-at-rest (buf)
  "End the delay of the garbage collection in BUF.
While the motion loop runs, do nothing: the end of the loop ends the
delay."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      (unless tadidy--running
        (tadidy--hold-gc nil)))))

(defun tadidy--motion-start ()
  "Start the motion loop when it does not run.
The week view and a pass to another place have no motion."
  (unless (or tadidy--running tadidy--week (tadidy--passing-p))
    (when (timerp tadidy--life-timer)
      (cancel-timer tadidy--life-timer))
    (setq tadidy--running t
          tadidy--life-timer nil
          tadidy--clock (float-time))
    (tadidy--hold-gc t)
    (rary-run-animation 'tadidy-motion #'tadidy--motion-frame)))

(defun tadidy--motion-end ()
  "Mark the motion loop as stopped and end the delay of the garbage collection.
Return nil."
  ;; ponytail: the delayed collection runs in this last frame, with the
  ;; player at rest.  Use a short timer if the late frame shows.
  (tadidy--hold-gc nil)
  (setq tadidy--running nil)
  (tadidy--life-wake))

(defun tadidy--press (key)
  "Take an event of KEY: `left', `right', `up', `down' or `jump'.
When a source gives the keys that are down (see
`tadidy--keys-seen-p'), only start the motion loop: the loop reads
the keys.  Else an event in the time where KEY is down is a repeat.
A jump starts only on the first event of a press, and keeps the
direction of the run.  The event stops the automatic control.  During
a pass to another place, do nothing."
  (unless (or (tadidy--keys-seen-p) (tadidy--passing-p))
    (let* ((now (float-time))
           (old (alist-get key tadidy--keys))
           (repeat (and old (tadidy--held-p key now))))
      (setf (alist-get key tadidy--keys) (cons (if repeat (car old) now) now))
      (when (and (eq key 'jump) (not repeat))
        (setq tadidy--jump-press t
              tadidy--latch (and (/= tadidy--move 0) (list (cl-signum tadidy--move)))))
      (setq tadidy--goal nil)))
  (setq tadidy--pinned nil)
  (when (memq key '(left right))
    (tadidy--tour-step 'walk))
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
  "Climb the ladder at the player.  Without a ladder, jump.
In front of a door, enter its place; on the exit of a place, leave it:
see `tadidy--use-at'."
  (interactive)
  (unless (tadidy--use-at 'up)
    (let ((b tadidy--body))
      (tadidy--press (if (or (eq (tadidy-motion-state-mode b) 'ladder)
                             (tadidy--held-p 'up (float-time))
                             (tadidy-motion-ladder-up tadidy--world (tadidy-motion-state-x b)
                                                      (tadidy-motion-state-y b)))
                         'up
                       'jump)))))

(defun tadidy-down ()
  "Go down the ladder, or go down through the platform or the cloud.
On a manhole, or near an entry with subheadings or check boxes, enter
its place: see `tadidy--use-at'."
  (interactive)
  (unless (tadidy--use-at 'down)
    (tadidy--press 'down)))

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
Start from the current item, else from the player.  On the road, the
items are the Org entries: the manholes do not count.  In a place, all
the items count.  In a world, the objects count, in the order of the
file: see `tadidy--world-ids'."
  (let* ((cx (lambda (id) (let ((it (tadidy--item id)))
                            (+ (plist-get it :x) (/ (plist-get it :w) 2.0)))))
         (ids (if (tadidy--in-world-p)
                  (tadidy--world-ids)
                (sort (seq-filter (lambda (id)
                                    (when-let* ((it (tadidy--item id)))
                                      (or tadidy--places (plist-get it :marker))))
                                  (hash-table-keys tadidy--nodes))
                      :key (lambda (id) (list (funcall cx id) id)))))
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
The player gives the item `tadidy--at' where it stands, the resize
handle the item `tadidy--handle', the glow the item under the pointer.
A badge, a sparkle, the smoke or a node of a mark gives the item of
its entry."
  (cond ((equal id "player") tadidy--at)
        ((equal id "handle") tadidy--handle)
        ((member id '("glow" "enter-sign")) tadidy--hovered)
        ((tadidy--item id) id)
        (t (plist-get (plist-get (gethash id tadidy--nodes) :data) :of))))

(defun tadidy--selection-changed ()
  "Keep only items in the selection.
A mouse press on the player selects its item and sets `tadidy--fixed'.
A mouse press on a node of an entry (a badge, a sparkle, a mark, the
glow) selects the item: the drag moves the item.  A mouse press that
selects one item sets `tadidy--click'.  A mouse press on the resize
handle keeps it selected and sets `tadidy--resizing'.  Then show the
handle: see `tadidy--place-handle'."
  (let* ((ids (rary-selected-nodes))
         (items (delete-dups (delq nil (mapcar #'tadidy--item-id ids)))))
    (cond ((and tadidy--dragging (equal ids '("handle")) tadidy--handle)
           ;; A press on the handle: its drag changes the size of the item.
           (let ((scale (or (plist-get (tadidy--item tadidy--handle) :scale) 1.0)))
             (setq tadidy--resizing (list tadidy--handle scale scale))))
          ((not (equal items ids))
           (when (and tadidy--dragging (member "player" ids))
             (setq tadidy--fixed t))
           (rary-select items))
          ((and (= (length ids) 1) tadidy--dragging (not tadidy--quiet))
           (setq tadidy--click (car ids))))
    (tadidy--place-handle)))

(defun tadidy--cloud-item (x y)
  "Return the ID of the item without time whose cloud is at the world point X, Y.
Return nil when no cloud is there.  The cloud is part of the decor,
see `tadidy-scene': the pointer does not hit it."
  (catch 'found
    (maphash (lambda (id n)
               (when-let* ((it (plist-get (plist-get n :data) :entry))
                           ((plist-get it :floating))
                           (half (+ (/ (plist-get it :w) 2.0) tadidy--room))
                           (cx (+ (plist-get it :x) (/ (plist-get it :w) 2.0)))
                           (b (+ (plist-get it :y) (plist-get it :h))))
                 (when (and (<= (- cx half) x (+ cx half)) (<= (- b 30) y (+ b 23)))
                   (throw 'found id))))
             tadidy--nodes)
    nil))

(defun tadidy-mouse-down (event)
  "Run `rary-mouse-down' for the mouse press EVENT.
A click on an item moves the player to it.  A drag of an item
reschedules its entry: see `tadidy--drop'.  A drag from a badge, a
sparkle, a mark or the glow moves the item.  A press on the popover
of an item, out of its buttons, hides the popover and acts as a press
on the item: the popover covers the mark above the item.  A press on
the cloud of an entry without time acts as a press on the entry, see
`tadidy--cloud-item'.  A drag of the resize handle changes the size of
the item.  A drag of the right end of a duration band changes the end
of its entry: see `tadidy--band-drag'.  A drag of a cloud of the sky
plans its task: see `tadidy--sky-drag'.  The player does not move.
In a place, a click on a title of the breadcrumb goes back to that
place: see `tadidy--crumb-depth'.  A click on the key caps of the time
bar runs their command: see `tadidy--chrono-click'.  In the mode
Construire of the palace, see `tadidy--build-click'.  During the
review of the palace, see `tadidy--revise-click'.  During the play of
a world, see `tadidy--play-click'."
  (interactive "e")
  (if-let* ((depth (tadidy--crumb-depth event)))
      (tadidy--leave depth)
    (unless (or (tadidy--chrono-click event) (tadidy--play-click event) (tadidy--revise-click event)
                (tadidy--build-click event))
      (tadidy--mouse-press event))))

(defun tadidy--mouse-press (event)
  "Take the mouse press EVENT on the board, see `tadidy-mouse-down'."
  (setq tadidy--dragging t
        tadidy--fixed nil
        tadidy--click nil
        tadidy--dropped nil)
  (unwind-protect
      (pcase-let* ((`(,px . ,py) (rary--event-xy event))
                   (id (pcase (rary-hit px py)
                         (`(popover ,id nil) (and (tadidy--item id) id))
                         ('nil (let ((w (rary-pixel-to-world px py)))
                                 (tadidy--cloud-item (car w) (cdr w)))))))
        (if (not id)
            (or (tadidy--band-drag event) (tadidy--sky-drag event) (rary-mouse-down event))
          (rary-hide-popover)
          ;; ponytail: rary has no public way to start the drag of a node.
          (cl-letf (((symbol-function 'rary-hit) (lambda (&rest _) (list 'node id 'body))))
            (rary-mouse-down event))))
    (setq tadidy--dragging nil)
    (when (rary-node "drag")
      (rary-delete-node "drag"))
    ;; A press on the handle without a drop: the item stays selected.
    (when tadidy--resizing
      (tadidy--resize-end t))
    (when (and tadidy--click (not tadidy--dropped) (tadidy--item tadidy--click))
      (tadidy--go tadidy--click))))

(defun tadidy--activate (id)
  "Open the sheet of the entry of item ID, see `tadidy--sheet'.
A check box of a workshop has its own sheet, see `tadidy--check-sheet'.
An object of the palace shows the panel of its memory: see
`tadidy--memory-panel'.  An object of a world opens its section: see
`tadidy--world-open'.  A node with :data (:of ID), as a badge,
acts as the item ID.
An item that is not an Org entry (a door, the exit, the manhole) is
used: see `tadidy--use'.  This is the only function of
`rary-node-activate-functions' in the game buffer: the node editor of
rary-text does not open."
  (when-let* ((id (if (tadidy--item id) id (plist-get (plist-get (gethash id tadidy--nodes) :data) :of)))
              (item (tadidy--item id)))
    (cond ((not (plist-get item :marker)) (tadidy--use id))
          ((and (plist-get item :object) (tadidy--in-world-p)) (tadidy--world-open id))
          ((tadidy--palace-object-p item) (tadidy--memory-panel id))
          ((plist-get item :check) (tadidy--check-sheet id))
          (t (tadidy--sheet id)))))

(defun tadidy-mouse-open (event)
  "Act on the double click EVENT.
On an item, open its entry.  On the background, show the creation
panel at the time of the point: see `tadidy--add-panel' and
`tadidy--target'.  In the palace, show the panel of a new object at
the point: see `tadidy--object-panel'.  In another place, see
`tadidy-capture'."
  (interactive "e")
  ;; ponytail: rary has no public function for the canvas pixel of an event.
  (pcase-let* ((`(,px . ,py) (rary--event-xy event))
               (w (rary-pixel-to-world px py)))
    (cond ((rary--minimap-map px py) nil)
          ((rary-hit px py) (rary-activate event))
          ((eq 'palace (plist-get (car tadidy--places) :kind)) (tadidy--object-panel (car w) (cdr w)))
          (tadidy--places (tadidy-capture))
          (t (tadidy--add-panel (tadidy--target (car w) (cdr w))
                                (tadidy--k-date (floor (car w) (tadidy--day-width))))))))

(defun tadidy--enter-button (item dark)
  "Return the button Entrer of a popover of ITEM in the theme DARK, or nil.
It is Sortir for the exit of a place.  See `tadidy--opens'."
  (when-let* ((opens (tadidy--opens item)))
    (list 'enter (or (tadidy-asset-file 'icon-enter dark) (tadidy-asset-file 'icon-open dark))
          (if (eq opens 'exit)
              (tadidy--tip "Sortir" 'tadidy-escape nil)
            (tadidy--tip "Entrer" (if (tadidy--opens item 'down) 'tadidy-down 'tadidy-up) nil)))))

(defun tadidy--popover (id)
  "Show the popover of item ID: its full title, time, place and buttons.
The buttons are done (Rouvrir for a done entry, see
`tadidy--reopen'), reschedule, open and delete, and Entrer for an
item that opens a place (see `tadidy--opens').  An item that is not
an Org entry (a door, the manhole) has only Entrer.  In a place, there
is no reschedule.  The tip of a button gives its key and the key in
Org.  An object of the
palace has its title (with its number for a landmark), then its
memory: see `tadidy--object-title' and `tadidy--memory-text'.  Its button
open is Souvenir.  An object of a world has the button Aperçu: see
`tadidy--preview'.  The door of a palace with a review due says so: see
`tadidy--due-text'."
  (let* ((node (gethash id tadidy--nodes))
         (item (tadidy--item id))
         (dark (tadidy--dark-p))
         (done (and (not (plist-get item :check)) (plist-get item :done)))
         (enter (tadidy--enter-button item dark))
         (landmark (tadidy--palace-object-p item)))
    (tadidy--show-popover
     id (if landmark (tadidy--object-title item) (plist-get item :title))
     (or (and landmark (tadidy--memory-text (plist-get item :memory)))
         (and (plist-get item :due) (tadidy--due-text item))
         (plist-get item :subtitle)
         (string-join (delq nil (list (or (tadidy--when item) "sans heure")
                                      (plist-get item :location) (plist-get item :person)))
                      " · "))
     (tadidy--color (cond (done :done)
                          ((or (eq (plist-get item :asset) 'monster)
                               (plist-get (plist-get node :data) :late))
                           :coral)
                          ((eq (plist-get item :priority) ?A) :gold)
                          (t :slate))
                    dark)
     (if (not (plist-get item :marker))
         (delq nil (list enter))
       (append (list (if done
                         (list 'done (tadidy-asset-file 'icon-reopen dark)
                               (tadidy--tip "Rouvrir" 'tadidy-done "\\<org-mode-map>\\[org-todo]"))
                       (list 'done (tadidy-asset-file 'icon-done dark)
                             (if (plist-get item :check)
                                 (tadidy--tip (if (plist-get item :done) "Décocher" "Cocher") 'tadidy-done
                                              "\\<org-mode-map>\\[org-toggle-checkbox]")
                               (tadidy--tip "Fait" 'tadidy-done "\\<org-mode-map>\\[org-todo]")))))
               (unless tadidy--places
                 (list (list 'reschedule (tadidy-asset-file 'icon-reschedule dark)
                             (tadidy--tip "Replanifier" nil "\\<org-mode-map>\\[org-schedule]"))))
               (and (plist-get item :object) (tadidy--in-world-p)
                    (list (list 'preview (tadidy-asset-file 'icon-preview dark)
                                (tadidy--tip "Aperçu" 'tadidy-preview nil))))
               (list (list 'open (tadidy-asset-file 'icon-open dark)
                           (tadidy--tip (if landmark "Souvenir" "Ouvrir") 'rary-activate nil))
                     (list 'delete (tadidy-asset-file 'icon-delete dark)
                           ;; org-cut-special runs org-cut-subtree on a heading.
                           (tadidy--tip "Supprimer" 'tadidy-delete
                                        "\\<org-mode-map>\\[org-cut-special]")))
               (and enter (list enter)))))))

(defvar tadidy--popover-tips 'unknown
  "Non-nil when `rary-show-popover' takes buttons (KEY ICON TIP).
The value `unknown' means before the first popover.")

(defun tadidy--show-popover (id title subtitle accent buttons)
  "Show the popover of `rary-show-popover' with BUTTONS (KEY ICON TIP).
A button without its icon file does not show.  When rary takes no tip
\(an older rary signals an error), give it the buttons (KEY . ICON).
ID, TITLE, SUBTITLE and ACCENT are as in `rary-show-popover'."
  (let ((buttons (seq-filter #'cadr buttons)))
    (unless (and tadidy--popover-tips
                 (condition-case nil
                     (progn (rary-show-popover id title subtitle accent buttons)
                            (setq tadidy--popover-tips t))
                   (error (setq tadidy--popover-tips nil))))
      (rary-show-popover id title subtitle accent
                         (mapcar (lambda (b) (cons (car b) (cadr b))) buttons)))))

(defun tadidy--hover (hit _px _py)
  "Show the popover of the item under the pointer.
HIT is the element under the pointer, as `rary-hit' returns it.  The
player, the badges and the resize handle give their item.  A cloud of
the sky gives its task, see `tadidy--sky-popover'.  The handle
under the pointer has its image `handle-hover'.  The popover stays
while the pointer is on it, and goes away on the rest of the board.
While a panel shows, no popover shows.  During the review of the
palace and during the play of a world, the pointer changes nothing:
see `tadidy-revise' and `tadidy-play'."
  (when-let* ((handle (rary-node "handle"))
              (file (tadidy-asset-file (if (equal (cadr hit) "handle") 'handle-hover 'handle)
                                       (tadidy--dark-p)))
              ((not (equal file (rary-node-image handle)))))
    (let ((rary-inhibit-change-hooks t))
      (rary-update-node "handle" :image file)))
  (pcase hit
    ((guard (or tadidy--revise tadidy--play)) nil)
    (`(popover . ,_) nil)
    (`(node ,(and id (guard (tadidy--sky-main id))) . ,_)
     (tadidy--hover-item nil)
     (unless (equal (tadidy--sky-main id) (rary-popover))
       (tadidy--sky-popover (tadidy--sky-main id))))
    (_ (let ((id (and (eq (car hit) 'node) (tadidy--item-id (cadr hit)))))
         (tadidy--hover-item (and (not (equal (cadr hit) "player")) id))
         ;; No popover behind a panel, see `tadidy--panel-mode'.
         (cond ((or (not id) (rary-panel)) (when (rary-popover) (rary-hide-popover)))
               ((not (equal id (rary-popover))) (tadidy--popover id)))))))

(defun tadidy--popover-click (id key)
  "Run the button KEY of the popover of item ID.
This is in `rary-popover-functions'.  A task of the sky has its own
buttons, see `tadidy--sky-click'."
  (when (and (not (tadidy--sky-click id key)) (tadidy--item id))
    (pcase key
      ('done (tadidy--done id))
      ('reschedule (tadidy--reschedule id))
      ('open (tadidy--activate id))
      ('preview (tadidy--preview id))
      ('delete (tadidy--delete id))
      ('enter (tadidy--use id)))))

(defun tadidy--put-back (id)
  "Put node ID back to its place in the scene."
  (when-let* ((n (gethash id tadidy--nodes)))
    (rary-move-node id (plist-get n :x) (plist-get n :y))))

(defun tadidy--target (x y &optional day)
  "Return the time on day index DAY of the world point X, Y.
DAY defaults to the day of X.  The value is minutes after midnight,
rounded to 5 minutes; nil (no time) when Y is above the clouds; `out'
when X is out of the hours of day DAY.  The menu and the double click
use Y; a drop does not, see `tadidy--node-target'."
  (let ((dx (- x (* (or day (floor x (tadidy--day-width))) (tadidy--day-width)))))
    (cond ((not (and (<= tadidy-routine-zone dx) (< dx (tadidy--day-width)))) 'out)
          ((< y (- 25 tadidy-float-height)) nil)
          (t (cdr (tadidy-x-time x))))))

(defun tadidy--node-target (id)
  "Return (K . MINUTES), the day index and the time of the center x of node ID.
The height of the node does not count: a drop on the ground, on a
platform or in the sky gives the time of its x.  The value is `out'
when the x is in the routines zone of a day.  See `tadidy--target'."
  (let* ((n (rary-node id))
         (x (+ (rary-node-x n) (/ (rary-node-w n) 2.0)))
         (k (floor x (tadidy--day-width)))
         (minutes (tadidy--target x 0 k)))
    (if (numberp minutes) (cons k minutes) 'out)))

(defun tadidy--sky-line ()
  "Return the y above which a drop is in the sky: the entry loses its dates.
It is 50 units below the clouds of the sky, see `tadidy--sky-place'."
  (+ (cdr (or (nth 2 tadidy--sky-shown) (tadidy--sky-place nil))) 50))

(defun tadidy--in-sky-p (id)
  "Return non-nil when the center of node ID is above `tadidy--sky-line'."
  (let ((n (rary-node id)))
    (< (+ (rary-node-y n) (/ (rary-node-h n) 2.0)) (tadidy--sky-line))))

(defun tadidy--drag-text (x y text)
  "Show TEXT in bold centered on the world point X, Y, in the caption \"drag\"."
  (let ((markup (format "<span size=\"10pt\" weight=\"bold\" foreground=\"#%06x\">%s</span>"
                        (tadidy--color :hud (tadidy--dark-p)) text)))
    (if (rary-node "drag")
        (progn (rary-move-node "drag" (- x 100) y)
               (rary-update-node "drag" :text markup))
      (apply #'rary-add-node (tadidy--caption "drag" x y 20 markup 200)))))

(defun tadidy--moved (op type id)
  "Follow the drag of item ID.  This is in `rary-change-functions'.
Show the target day and time above the sprite, \"sans heure\" for
a habit above the pen, or \"À planifier\" in the sky (see
`tadidy--in-sky-p'), and hide the popover.  When the drag started on
the player, keep the item at its place, as an item that does not move
\(see `tadidy--movable-p').  In a place, show the floor, the room or
the state of the target: see `tadidy--place-target'.  A drag of the
resize handle changes the size of its item: see
`tadidy--resize-preview'.  OP and TYPE are the change."
  (when (and tadidy--dragging (eq op 'update) (eq type 'node))
    (if (equal id "handle")
        (when tadidy--resizing
          (tadidy--resize-preview))
      (when-let* ((n (and (tadidy--item id) (gethash id tadidy--nodes)))
                  (node (rary-node id))
                  ((not (and (= (rary-node-x node) (plist-get n :x))
                             (= (rary-node-y node) (plist-get n :y))))))
        (cond
         ((or tadidy--fixed (not (tadidy--movable-p id)))
          (tadidy--put-back id))
         (tadidy--places
          (when (rary-popover)
            (rary-hide-popover))
          (tadidy--drag-text (+ (rary-node-x node) (/ (rary-node-w node) 2.0)) (- (rary-node-y node) 24)
                             (tadidy--place-target id)))
         (t
          ;; The popover would cover the target time.
          (when (rary-popover)
            (rary-hide-popover))
          (tadidy--drag-text (+ (rary-node-x node) (/ (rary-node-w node) 2.0))
                             (- (rary-node-y node) 24)
                             (pcase (if (tadidy--in-sky-p id) 'sky (tadidy--node-target id))
                               ('sky "À planifier")
                               ('out (if (plist-get (tadidy--item id) :habit)
                                         "sans heure"
                                       "hors de la journée"))
                               (`(,k . ,m) (concat (tadidy--short-date (tadidy--k-date k))
                                                   " · " (tadidy--hhmm m)))))))))))

;;;;; Size and resize handle

(defun tadidy--decimal (n)
  "Return the number N as French text, with a comma: \"1,4\"."
  (string-replace "." "," (format "%g" n)))

(defun tadidy--handle-box (item)
  "Return (X . Y), the top left corner of the resize handle of ITEM.
The handle is a little out of the top right corner of the sprite: its
center is 8 units to the right and 8 units above the corner."
  (cons (- (+ (plist-get item :x) (plist-get item :w)) 4) (- (plist-get item :y) 20)))

(defun tadidy--place-handle ()
  "Show the resize handle on the item under the pointer, else on the selected item.
The handle is the node \"handle\" (image `handle', else `dust' in the
color of the selection) at the top right corner of the sprite.
Without such an Org entry, in the week view or in a place, remove the
handle.  During a drag of the handle, do nothing."
  (unless tadidy--resizing
    (let* ((id (and (not (or tadidy--week tadidy--places)) (or tadidy--hovered (tadidy--selected))))
           (item (and id (plist-get (tadidy--item id) :marker) (tadidy--item id)))
           (rary-inhibit-change-hooks t)
           (rary-fx nil))
      (if (not item)
          (when (rary-node "handle")
            (rary-delete-node "handle"))
        (pcase-let ((`(,x . ,y) (tadidy--handle-box item)))
          (cond ((rary-node "handle") (rary-move-node "handle" x y))
                ((tadidy-asset-file 'handle)
                 (rary-add-node :id "handle" :kind 'image :x x :y y :w 24 :h 24 :title ""
                                :image (tadidy-asset-file 'handle (tadidy--dark-p))))
                ((tadidy-asset-file 'dust)
                 (rary-add-node :id "handle" :kind 'image :x x :y y :w 24 :h 24 :title ""
                                :image (tadidy-asset-file 'dust) :tint (tadidy--color :gold)))))
        (when (rary-node "handle")
          (tadidy--raise)))
      (setq tadidy--handle (and item (rary-node "handle") id)))))

(defun tadidy--handle-scale ()
  "Return the size factor that the place of the handle gives, during its drag.
The feet and the center in x of the item stay.  The handle at its
start gives the size factor of the press; the factor follows the
distance from the handle to the feet, in x and in y."
  (pcase-let* ((`(,id ,scale0) tadidy--resizing)
               (n (gethash id tadidy--nodes))
               (it (plist-get (plist-get n :data) :entry))
               (h (rary-node "handle"))
               (`(,x0 . ,y0) (tadidy--handle-box it))
               (w (plist-get it :w))
               (ht (plist-get it :h))
               (kx (/ (+ (/ w 2.0) (- (rary-node-x h) x0)) (/ w 2.0)))
               (ky (/ (- ht (- (rary-node-y h) y0)) (float ht))))
    (tadidy--clamp-scale (* scale0 (/ (+ kx ky) 2)))))

(defun tadidy--resize-preview ()
  "Show the item of the drag of the handle at the size that the handle gives.
Show the size above the item.  Org does not change before the drop."
  (let ((scale (tadidy--handle-scale))
        (id (car tadidy--resizing)))
    (setf (nth 2 tadidy--resizing) scale)
    (tadidy--place-item id)
    (let ((node (rary-node id)))
      (tadidy--drag-text (+ (rary-node-x node) (/ (rary-node-w node) 2.0))
                         (- (rary-node-y node) 30)
                         (format "Taille %s" (tadidy--decimal scale))))))

(defun tadidy--resize-end (&optional cancel)
  "End the drag of the resize handle.
Write the new size in Org, see `tadidy--set-scale'.  CANCEL non-nil,
or the same size, puts the item and the handle back."
  (pcase-let ((`(,id ,scale0 ,scale) tadidy--resizing))
    (setq tadidy--resizing nil)
    (when (rary-node "drag")
      (rary-delete-node "drag"))
    (when (tadidy--item id)
      (let ((tadidy--quiet t))
        (rary-select (list id)))
      (if (or cancel (= scale scale0))
          (progn (tadidy--place-item id)
                 (tadidy--place-handle))
        (tadidy--set-scale id scale)))))

(defun tadidy--put-property (name value)
  "Give the Org entry at point the property NAME with VALUE, a string.
VALUE nil or \"\" removes the property."
  (if (member value '(nil ""))
      (org-entry-delete nil name)
    (org-entry-put nil name value)))

(defun tadidy--put-scale (scale)
  "Give the Org entry at point the size factor SCALE in TADIDY_SCALE.
SCALE is rounded and clamped by `tadidy--clamp-scale'.  SCALE nil or 1
removes the property."
  (let ((scale (if scale (tadidy--clamp-scale scale) 1.0)))
    (tadidy--put-property "TADIDY_SCALE" (and (/= scale 1.0) (format "%g" scale)))))

(defun tadidy--set-scale (id scale)
  "Give the entry of item ID the size factor SCALE, see `tadidy--put-scale'.
Then the day draws again."
  (let ((scale (if scale (tadidy--clamp-scale scale) 1.0)))
    (tadidy--change id (lambda () (tadidy--put-scale scale))
                    (format "Taille %s" (tadidy--decimal scale)))
    (message "Taille %s. Dans Org : propriété TADIDY_SCALE (%s)" (tadidy--decimal scale)
             (substitute-command-keys "\\<org-mode-map>\\[org-set-property]"))))

(defun tadidy--scale-by (delta)
  "Add DELTA to the size factor of the current item."
  (let ((id (tadidy--selected-or-error)))
    (tadidy--set-scale id (+ (or (plist-get (tadidy--item id) :scale) 1.0) delta))))

(defun tadidy-larger ()
  "Make the current item 10 % larger: the property TADIDY_SCALE grows by 0.1."
  (interactive)
  (tadidy--scale-by 0.1))

(defun tadidy-smaller ()
  "Make the current item 10 % smaller: the property TADIDY_SCALE goes down by 0.1."
  (interactive)
  (tadidy--scale-by -0.1))

;;;;; Marks

(defun tadidy--set-mark (id mark)
  "Give the entry of item ID the MARK, with `org-entry-put'.
MARK is a symbol of `tadidy--marks', or nil to remove the property
TADIDY_MARK.  Then the day draws again."
  (let ((label (if mark (concat "Marque " (nth 1 (assq mark tadidy--marks))) "Marque retirée")))
    (tadidy--change id (lambda () (tadidy--put-property "TADIDY_MARK" (and mark (symbol-name mark))))
                    label)
    (message "%s. Dans Org : propriété TADIDY_MARK (%s)" label
             (substitute-command-keys "\\<org-mode-map>\\[org-set-property]"))))

(defun tadidy-mark ()
  "Give the current item the next mark.
The marks go round: none, star, important, heart, fire (urgent), none.
See `tadidy--marks'."
  (interactive)
  (let* ((id (tadidy--selected-or-error))
         (marks (mapcar #'car tadidy--marks))
         (mark (plist-get (tadidy--item id) :mark)))
    (tadidy--set-mark id (if mark (cadr (memq mark marks)) (car marks)))))

(defun tadidy--drop (ids)
  "Reschedule the entry of the dragged item IDS, or put IDS back.
This is in `rary-drop-functions'.  A key during the drag (for example
\`<escape>'), a drag from the player and a drag of several nodes
change nothing.  The drop of the resize handle writes the new
size: see `tadidy--resize-end'.  An item that does not move (see
`tadidy--movable-p') goes back.  In a place, see `tadidy--place-drop'."
  (setq tadidy--dropped t)
  (cond ((and (equal ids '("handle")) tadidy--resizing)
         (tadidy--resize-end (not (mouse-event-p last-input-event))))
        ((or tadidy--fixed (cdr ids) (not (tadidy--movable-p (car ids))))
         (mapc #'tadidy--put-back ids))
        ((not (mouse-event-p last-input-event))
         (tadidy--put-back (car ids))
         (tadidy--toast (if tadidy--places "Déplacement annulé" "Replanification annulée")))
        (tadidy--places (tadidy--place-drop (car ids)))
        (t (tadidy--drop-entry (car ids)))))

(defun tadidy--movable-p (id)
  "Return non-nil when a drag moves the item ID.
An item that is not an Org entry (a door, the manhole) stays.  In a
place, a floor of the workshop, an object of the palace and a house of
the district move: see `tadidy--place-drop'."
  (when-let* ((item (tadidy--item id)))
    (and (plist-get item :marker)
         (or (not tadidy--places) (plist-get item :floor)
             (memq (plist-get (car tadidy--places) :kind) '(palace district))))))

(defun tadidy--drop-entry (id)
  "Reschedule the entry of item ID to the place of its node.
The center x of the sprite gives the day and the time, at any height:
see `tadidy--node-target'.  An entry without a time gets one.  A habit
dropped in the pen loses its time.  Another entry dropped in the pen
changes nothing.  A sexp entry and a habit without SCHEDULED change
nothing.  The rules are in `tadidy--retime'.  The tile « Sans
heure » of the menu removes the time.  An entry dropped in the sky loses its
dates: see `tadidy--in-sky-p' and `tadidy--unplan'."
  (let* ((item (tadidy--item id))
         (habit (plist-get item :habit))
         (start (plist-get item :start))
         (kind (plist-get item :kind))
         (target (tadidy--node-target id)))
    (cond ((tadidy--in-sky-p id) (tadidy--unplan id))
          ((or (equal target (cons (tadidy--id-day id) start))
               (and (eq target 'out) habit (not start)))
           (tadidy--put-back id))
          ((and (eq target 'out) (not habit) (not (eq kind 'sexp)))
           (tadidy--put-back id)
           (tadidy--toast "Hors des heures de la journée : rien ne change"))
          (t (condition-case err
                 (progn (tadidy--retime id (cdr-safe target) (car-safe target))
                        (tadidy--tour-step 'drag))
               (error (tadidy--put-back id)
                      ;; The text can give the key in Org: it stays in the echo area too.
                      (message "%s" (error-message-string err))
                      (tadidy--toast (error-message-string err))))))))

(defun tadidy--raise-player ()
  "Put the player above all nodes.  A click raises the clicked node."
  (when-let* ((p (rary-node "player")))
    (unless (eq p (car (last (rary-nodes))))
      (rary-raise-node "player"))))

(defun tadidy-context-menu (&optional event)
  "Show the menu panel of the item under the mouse EVENT, or of the day.
This command takes the place of `rary-context-menu-open': the right
button, the menu key and \\`S-<f10>'.  Without a mouse EVENT, the menu is
for the selected item, else for the place of the player (in the week
view, the selected day).  See `tadidy--menu'.  In the mode Construire,
the right button disarms the tile first: see `tadidy-build'."
  (interactive (list last-nonmenu-event))
  (cond
   ((and tadidy--tile (tadidy--building-p) (mouse-event-p event))
    (setq tadidy--tile nil)
    (tadidy--set-hud))
   ((mouse-event-p event)
      ;; ponytail: rary has no public function for the canvas pixel of an event.
      (pcase-let* ((`(,px . ,py) (rary--event-xy event))
                   (hit (rary-hit px py))
                   (w (rary-pixel-to-world px py)))
        (unless (memq (car hit) '(toolbar actions panel toast))
          (tadidy--menu hit (car w) (cdr w)))))
   (t
    (let ((id (or (tadidy--selected) (and tadidy--at (tadidy--item tadidy--at) tadidy--at))))
      (cond ((and id (not tadidy--week)) (tadidy--menu (list 'node id 'body) 0 0))
            (tadidy--week (tadidy--menu nil (* (+ tadidy--week-day 0.5) (tadidy--day-width)) 0))
            (t (tadidy--menu nil (tadidy-motion-state-x tadidy--body)
                             (tadidy-motion-state-y tadidy--body))))))))

(defvar-local tadidy--menu-run nil
  "(SPEC . RUN): the menu panel SPEC that shows and its function RUN, or nil.
See `tadidy--show-menu'.")

(defun tadidy--menu-actions (spec)
  "Return the action items of the menu panel SPEC.
An action item is a choice item or a chips item of tiles (options
with :image).  See `tadidy--show-menu'."
  (seq-filter (lambda (i)
                (or (eq (plist-get i :type) 'choice)
                    (plist-member (car (plist-get i :options)) :image)))
              (mapcan (lambda (sec) (copy-sequence (plist-get sec :items)))
                      (plist-get spec :sections))))

(defun tadidy--tile-sections (groups)
  "Return the sections of a menu panel of tiles for GROUPS.
GROUPS is a list of (LABEL . TILES).  LABEL is the label of the
section or nil, and TILES a list for `tadidy--tiles'.  A group with no
tiles gives no section.  The chips items have the keys `do', `do2',
`do3' and so on, because two items cannot have the same key: see
`tadidy--show-menu'."
  (let ((n 0))
    (cl-loop for (label . tiles) in groups
             when tiles
             collect (list :label label
                           :items (list (list :type 'chips
                                              :key (if (= (cl-incf n) 1) 'do (intern (format "do%d" n)))
                                              :options (tadidy--tiles tiles)))))))

(defun tadidy--key-hints (&rest hints)
  "Return the key hints HINTS as one line, or nil.
HINTS is COMMAND LABEL COMMAND LABEL ...: each gives \"KEY LABEL\",
with the key of COMMAND from `tadidy--key'.  A command without a key
does not show.  This is the :footer of the menus of tiles."
  (when-let* ((parts (cl-loop for (command label) on hints by #'cddr
                              for key = (tadidy--key command)
                              when key collect (concat key " " label))))
    (string-join parts " · ")))

(defun tadidy--with-values (spec values)
  "Return a copy of the panel SPEC with the :value of each item from VALUES.
VALUES is an alist (KEY . VALUE).  An item without a key stays."
  (plist-put (copy-sequence spec) :sections
             (mapcar (lambda (sec)
                       (plist-put (copy-sequence sec) :items
                                  (mapcar (lambda (i)
                                            (if-let* ((k (plist-get i :key)))
                                                (plist-put (copy-sequence i) :value (alist-get k values))
                                              i))
                                          (plist-get sec :items))))
                     (plist-get spec :sections))))

(defun tadidy--show-menu (spec run &optional on-button)
  "Show the menu panel SPEC and call RUN with its values.
The actions of SPEC are the rows of a choice item or the tiles of
chips items (see `tadidy--tile-sections').  A menu acts at once: a
click on a row, a tile or a chip, or a digit, closes the panel and
calls RUN.  The arrows only select; RET then closes the panel and
calls RUN, see `tadidy--panel-mode'.  One row or tile at most is
selected in the panel: a new selection clears the others.  A row or
a tile with :disabled does nothing.  RUN is a function of the alist of
the values: in it, the key `do' has the selected action, whatever the
key of its item.  The :buttons of SPEC are for ON-BUTTON, a function
or nil: it gets the action of a button (its key) or the action
`cancel', and the values."
  (let* ((actions (tadidy--menu-actions spec))
         (last nil)
         ;; ITEM is the action item that acts, else the item with a selection.
         (pick (lambda (values &optional item)
                 (let* ((item (or item (seq-find (lambda (i) (alist-get (plist-get i :key) values))
                                                 actions)))
                        (value (alist-get (plist-get item :key) values))
                        (choice (seq-find (lambda (r) (equal (plist-get r :value) value))
                                          (or (plist-get item :rows) (plist-get item :options)))))
                   (unless (plist-get choice :disabled)
                     (rary-hide-panel)
                     (funcall run (cons (cons 'do value) values)))))))
    (setq tadidy--menu-run (cons spec pick))
    (rary-show-panel spec
                     (lambda (action values)
                       (pcase action
                         ('change
                          (let ((item (seq-find (lambda (i)
                                                  (let ((k (plist-get i :key)))
                                                    (not (equal (alist-get k values) (alist-get k last)))))
                                                actions)))
                            (setq last values)
                            (cond ((memq this-command '(rary-panel-click rary-panel-digit))
                                   (funcall pick values item))
                                  ((and item (cdr actions))
                                   (let ((key (plist-get item :key)))
                                     (setq last (mapcar (lambda (v)
                                                          (if (and (not (eq (car v) key))
                                                                   (seq-find (lambda (i) (eq (car v) (plist-get i :key)))
                                                                             actions))
                                                              (list (car v))
                                                            v))
                                                        values))
                                     ;; The RET key of `tadidy--panel-mode' needs the new spec first.
                                     (setcar tadidy--menu-run (tadidy--with-values spec last))
                                     (rary-panel-update (car tadidy--menu-run)))))))
                         ('run (funcall pick values))
                         (_ (when on-button
                              (funcall on-button action values))))))
    (setq last (rary-panel-values))))

(defun tadidy-menu-run ()
  "Run the selected row or tile of the menu panel that shows, as a click does.
This is RET in a menu panel: see `tadidy--show-menu'."
  (interactive)
  (when (eq (car tadidy--menu-run) (rary-panel))
    (funcall (cdr tadidy--menu-run) (rary-panel-values))))

(defun tadidy--panel-mode ()
  "Follow the keys of the panels of Tadidy.  This is in `rary-panel--mode-hook'.
A panel hides the toast that shows (the toast is on top of the panels)
and the popover of the item (it would show behind the panel).  In a
menu panel, RET runs the selected row or tile: see `tadidy-menu-run'.  At
the close of the panel, the toast of the guided tour shows again.  The
help near an object hides with a panel: see `tadidy--near-update'."
  (tadidy--near-update)
  (if (not rary-panel--mode)
      (when tadidy--tour
        (tadidy--tour-show))
    (rary-hide-toast)
    (when (rary-popover)
      (rary-hide-popover))
    (when-let* ((map (and (eq (car tadidy--menu-run) (rary-panel))
                          (alist-get 'rary-panel--mode minor-mode-overriding-map-alist))))
      ;; ponytail: rary has no key for the selected row of a menu; the
      ;; map is the map of the panel mode of this buffer, made at each show.
      (define-key map (kbd "RET") #'tadidy-menu-run)
      (define-key map (kbd "<return>") #'tadidy-menu-run))))

(defconst tadidy--menu-width 420
  "Width of the menu panels of tiles, in logical pixels.
The content is 40 pixels narrower: four tiles of 72 to 89 pixels and
their gaps of 8 go on a row.  See `tadidy--tile-sections'.")

(defconst tadidy--sizes
  '((0.7 "Petit") (1.0 "Normal") (1.4 "Grand") (2.0 "Très grand"))
  "Sizes of the menu panel of an item: (SCALE LABEL).")

(defvar tadidy--create-kinds)

(defun tadidy--menu (hit x y)
  "Show the menu panel of HIT at the world point X, Y.
HIT is a value of `rary-hit'.  The actions are tiles: see
`tadidy--show-menu'.  On an item (its node or its popover), the panel
is next to the item, with the tiles Entrer (for an item that opens a
place), Ouvrir (the sheet), Fait (Rouvrir for a done entry),
Replanifier, « Sans heure » (for an entry with a time), Image (the
sheet, on its section Dessin), Salle (see `tadidy--entry-room-panel'),
Archiver and Supprimer, and the chips Taille and Marquer.

Else the panel is centered, with the time of the point (see
`tadidy--target') as subtitle, and three sections.  Créer: the kinds
of `tadidy--create-kinds'.  Tâche gives `tadidy--add-panel' (« Ajouter
ce jour-là » in the week view).  The other kinds give the panel
« Créer » with that tile: see `tadidy--create-panel'.
Aller: Quêtes (see `tadidy-quests'), Aujourd'hui, « Date… » and
Souterrain (see `tadidy--to-sewer').  Jour: Ranger (see
`tadidy--tidy-day') and Actualiser.

The :footer gives the keys of the main actions.  A click on a tile, a
size or a mark runs it at once, as in a menu; the arrows select and
RET runs.  In a place, and for an item that is not an Org entry, see
`tadidy--place-item-menu' and `tadidy--place-menu'."
  (let* ((board (current-buffer))
         (id (and (memq (car hit) '(node popover)) (tadidy--item-id (cadr hit))))
         (item (and id (tadidy--item id))))
    (cond
     ((and item (or tadidy--places (not (plist-get item :marker))))
      (tadidy--place-item-menu id item))
     ((and (not item) tadidy--places)
      (tadidy--place-menu x y))
     (item
      (let* ((marker (plist-get item :marker))
             (scale (or (plist-get item :scale) 1.0))
             (mark (or (plist-get item :mark) 'none))
             (done (if (plist-get item :done) "Rouvrir" "Fait"))
             (fixed (or (eq (plist-get item :kind) 'sexp)
                        (and (plist-get item :habit) (not (eq (plist-get item :kind) 'scheduled))))))
        (tadidy--show-menu
         (list :title (plist-get item :title)
               :subtitle (or (tadidy--when item) "sans heure")
               :anchor id
               :width tadidy--menu-width
               :footer (tadidy--key-hints 'rary-activate "Ouvrir" 'tadidy-done done 'tadidy-delete "Supprimer")
               :sections
               `(,@(tadidy--tile-sections
                    `((nil ,@(and (tadidy--opens item) '((enter "Entrer" menu-enter)))
                           (open "Ouvrir" menu-open)
                           (done ,done ,(if (plist-get item :done) 'menu-reopen 'menu-done))
                           (reschedule "Replanifier" menu-reschedule ,fixed)
                           ,@(and (plist-get item :start) `((untime "Sans heure" menu-untime ,fixed)))
                           (image "Image" menu-image)
                           (room "Salle" menu-room)
                           (archive "Archiver" menu-archive)
                           (delete "Supprimer" menu-delete))))
                 (:label "Taille"
                         :items ((:type chips :key size :value ,(car (assoc scale tadidy--sizes))
                                        :options ,(mapcar (pcase-lambda (`(,v ,label)) (list :value v :label label))
                                                          tadidy--sizes))))
                 (:label "Marquer"
                         :items ((:type chips :key mark :value ,mark
                                        :options ,(append (mapcar (pcase-lambda (`(,v ,label ,color))
                                                                    (list :value v :label label
                                                                          :color (format "#%06x" color)))
                                                                  tadidy--marks)
                                                          '((:value none :label "Aucune"))))))))
         (lambda (values)
           (when (buffer-live-p board)
             (with-current-buffer board
               (let ((size (alist-get 'size values))
                     (new-mark (alist-get 'mark values))
                     (same (lambda () (equal marker (plist-get (tadidy--item id) :marker)))))
                 (when (and size (/= size scale) (funcall same))
                   (tadidy--set-scale id size))
                 (when (and new-mark (not (eq new-mark mark)) (funcall same))
                   (tadidy--set-mark id (and (not (eq new-mark 'none)) new-mark)))
                 (when (funcall same)
                   (pcase (alist-get 'do values)
                     ('enter (tadidy--use id))
                     ('open (tadidy--sheet id))
                     ('done (tadidy--done id))
                     ('reschedule (tadidy--reschedule id))
                     ('untime (tadidy--retime id nil))
                     ('image (tadidy--sheet id 'drawing))
                     ('room (tadidy--entry-room-panel id))
                     ('delete (tadidy--delete id))
                     ('archive (tadidy--archive id)))))))))))
     (t
      (let* ((k (floor x (tadidy--day-width)))
             (date (tadidy--k-date k))
             (minutes (and (not tadidy--week) (tadidy--target x y k)))
             (minutes (and (numberp minutes) minutes)))
        (tadidy--show-menu
         (list :title (tadidy--date-text date)
               :subtitle (cond (tadidy--week nil)
                               (minutes (tadidy--hhmm minutes))
                               (t "sans heure"))
               :width tadidy--menu-width
               :footer (tadidy--key-hints 'tadidy-create "Créer" 'tadidy-quests "Quêtes"
                                          'tadidy-today "Aujourd'hui")
               :sections
               (tadidy--tile-sections
                `(("Créer" ,@(mapcar (lambda (k) (seq-take k 3)) tadidy--create-kinds))
                  ("Aller" (tadidy-quests "Quêtes" menu-quests)
                           (tadidy-today "Aujourd'hui" menu-today)
                           (tadidy-goto-date "Date…" menu-date)
                           (sewer "Souterrain" menu-sewer))
                  ("Jour" (tidy "Ranger" menu-tidy)
                          (tadidy-refresh "Actualiser" menu-refresh)))))
         (lambda (values)
           (when (buffer-live-p board)
             (with-current-buffer board
               (pcase (alist-get 'do values)
                 ('nil nil)
                 ('task (tadidy--add-panel minutes date))
                 ((and kind (guard (assq kind tadidy--create-kinds)))
                  (tadidy--create-panel kind minutes date))
                 ('tidy (tadidy--tidy-day date))
                 ('sewer (tadidy--to-sewer k))
                 ;; In the week view, a command of the week view runs, as for its key.
                 (command (call-interactively (or (command-remapping command) command)))))))))))))

(defun tadidy--place-item-menu (id item)
  "Show the menu panel of item ID of a place, or of ITEM that is not an Org entry.
The actions are tiles (see `tadidy--show-menu'): Entrer (or Sortir),
then for an Org entry Ouvrir, Fait (Rouvrir for a done entry, Cocher
or Décocher for a check box) and Supprimer.  An object of the palace
has Souvenir in place of Ouvrir (see `tadidy--memory-panel'), and
also Modifier (see `tadidy--object-panel') and the chips Taille.  An
object of a world also has Aperçu: see `tadidy--preview'.  The
sign of a room of the palace has Décor: see `tadidy--decor-panel'.
The door of a file of the list :worlds in the sewer has Retirer: see
`tadidy--world-forget'.  The file stays in its place, the :footer
says it.  Else the :footer gives the keys of the main actions."
  (let* ((board (current-buffer))
         (marker (plist-get item :marker))
         (object (plist-get item :object))
         (scale (or (plist-get item :scale) 1.0))
         (opens (tadidy--opens item))
         (open (if (tadidy--palace-object-p item) "Souvenir" "Ouvrir"))
         (world (and object (tadidy--in-world-p)))
         (done (cond ((plist-get item :check) (if (plist-get item :done) "Décocher" "Cocher"))
                     ((plist-get item :done) "Rouvrir")
                     (t "Fait")))
         (room (and (eq (plist-get item :asset) 'room-sign)
                    (eq 'palace (tadidy--place-look (car tadidy--places)))
                    (tadidy--palace-room-at (+ (plist-get item :x) (/ (plist-get item :w) 2.0))))))
    (tadidy--show-menu
     (list :title (plist-get item :title)
           :subtitle (plist-get item :subtitle)
           :anchor id
           :width tadidy--menu-width
           :footer (cond (world (tadidy--key-hints 'rary-activate open 'tadidy-preview "Aperçu"
                                                   'tadidy-done done 'tadidy-delete "Supprimer"))
                         (marker (tadidy--key-hints 'rary-activate open 'tadidy-done done
                                                    'tadidy-delete "Supprimer"))
                         ((plist-get item :world-file) "Retirer : le fichier reste à sa place")
                         ((eq opens 'exit) (tadidy--key-hints 'tadidy-escape "Sortir")))
           :sections
           `(,@(tadidy--tile-sections
                `((nil ,@(pcase opens
                           ('nil nil)
                           ('exit '((enter "Sortir" menu-leave)))
                           (_ '((enter "Entrer" menu-enter))))
                       ,@(and marker
                              `((open ,open ,(if (tadidy--palace-object-p item) 'menu-memory 'menu-open))
                                ,@(and world '((preview "Aperçu" menu-preview)))
                                ,@(and object '((edit "Modifier" menu-edit)))
                                (done ,done ,(if (plist-get item :done) 'menu-reopen 'menu-done))
                                (delete "Supprimer" menu-delete)))
                       ,@(and room '((decor "Décor" menu-decor)))
                       ,@(and (plist-get item :world-file) '((forget "Retirer" menu-forget))))))
             ,@(and object
                    `((:label "Taille"
                       :items ((:type chips :key size :value ,(car (assoc scale tadidy--sizes))
                                :options ,(mapcar (pcase-lambda (`(,v ,label)) (list :value v :label label))
                                                  tadidy--sizes))))))))
     (lambda (values)
       (when (buffer-live-p board)
         (with-current-buffer board
           (when (equal marker (plist-get (tadidy--item id) :marker))
             (let ((size (alist-get 'size values)))
               (when (and size (/= size scale))
                 (tadidy--set-scale id size)))
             (when (equal marker (plist-get (tadidy--item id) :marker))
               (pcase (alist-get 'do values)
                 ('enter (tadidy--use id))
                 ('open (tadidy--activate id))
                 ('preview (tadidy--preview id))
                 ('edit (tadidy--object-panel nil nil id))
                 ('done (tadidy--done id))
                 ('delete (tadidy--delete id))
                 ('decor (tadidy--decor-panel room))
                 ('forget (tadidy--world-forget (plist-get item :world-file) (plist-get item :title))))))))))))

;;;;; Verbs

(defun tadidy--show (id)
  "Open the entry of item ID in the editor of rary, and return the editor.
`rary-text-edit-display' gives the place: by default a floating frame
over the sprite.  The editor has the focus.  At its close, the day
draws again."
  (let* ((item (tadidy--item id))
         (buf (rary-text-edit-entry (plist-get item :marker) nil (plist-get item :title) id)))
    ;; A side window makes the board window narrower: keep the player in sight.
    (tadidy--camera)
    (tadidy--tour-step 'open)
    buf))

(defun tadidy--editor-closed (_base)
  "Draw the days that changed.  This is in `rary-text-edit-closed-functions'."
  (when-let* ((buf (get-buffer tadidy--buffer)))
    (with-current-buffer buf
      (tadidy--build))))

(defconst tadidy--editor-fixed-faces
  '(org-table org-formula org-code org-verbatim org-block org-block-begin-line
    org-block-end-line org-meta-line org-document-info-keyword org-drawer
    org-special-keyword org-property-value org-date)
  "Faces that keep a fixed pitch in an editor of the game.
They are the tables, the code and the metadata: a table stays a grid.")

(defun tadidy--editor-look ()
  "Give the current editor the look of a card.
The text has the family of `variable-pitch', the tables and the code
keep a fixed pitch (`tadidy--editor-fixed-faces'), the headings have
the sizes 1.44, 1.2 and 1.0, the lines have more space, and margins
of 20 pixels have the color of the text background.  All the changes
are local to the buffer."
  (face-remap-add-relative 'default 'variable-pitch)
  (dolist (face tadidy--editor-fixed-faces)
    (face-remap-add-relative face 'fixed-pitch))
  (dotimes (i 8)
    (face-remap-add-relative (intern (format "org-level-%d" (1+ i)))
                             :height (pcase i (0 1.44) (1 1.2) (_ 1.0)) :weight 'bold))
  ;; The fringes are the margins: they get the background of the text.
  (face-remap-add-relative 'fringe 'default)
  (setq-local line-spacing 0.25
              left-fringe-width 20
              right-fringe-width 20))

(defconst tadidy--editor-labels
  '(("Save" . "Enregistrer") ("Cancel" . "Annuler") ("To right" . "À droite")
    ("To bottom" . "En bas") ("To float" . "Flottant") (" Wrap" . " Couper")
    ("Edit: " . "Section : ")
    ("Save the text and close the editor" . "Enregistrer le texte et revenir au jeu")
    ("Close the editor without a save" . "Revenir au jeu sans enregistrer")
    ("Insert an image file at point" . "Insérer une image ici")
    ("Move the editor to a side window at the right" . "Mettre l'éditeur à droite")
    ("Move the editor to a side window at the bottom" . "Mettre l'éditeur en bas")
    ("Move the editor to a floating frame next to the node" . "Mettre l'éditeur dans un cadre flottant")
    ("Do not wrap long lines" . "Ne pas couper les longues lignes")
    ("Wrap long lines at the window edge" . "Couper les longues lignes au bord de la fenêtre"))
  "The French labels of the header line of an editor of the game.
See `rary-text-edit-labels'.")

(defun tadidy--editor-on (_buf _id)
  "Set up an editor of the game: its close hook, its labels and its look.
Add `tadidy--editor-closed' to the local close hook, give the header
line the labels of `tadidy--editor-labels', and call
`tadidy--editor-look'.  This is in `rary-text-edit-functions': rary
runs it for a new editor and again after a major mode change (for
example \\[org-mode]), which kills the local hooks and the look."
  (when (and (buffer-live-p rary-text--edit-board)
             (eq (buffer-local-value 'major-mode rary-text--edit-board) 'tadidy-mode))
    (add-hook 'rary-text-edit-closed-functions #'tadidy--editor-closed nil t)
    (setq rary-text-edit-labels tadidy--editor-labels)
    (tadidy--editor-look)))

(add-hook 'rary-text-edit-functions #'tadidy--editor-on)

(defun tadidy-open-entry ()
  "Open the Org entry of the selected item in the editor of rary: Org brut.
\\<tadidy-mode-map>\\[rary-activate] opens the sheet of the entry, see `tadidy--sheet'.
Return the editor buffer."
  (interactive)
  (tadidy--show (tadidy--selected-or-error)))

(defvar tadidy--undo-extra nil
  "The :extra function of the next undo step, see `tadidy--undo-steps'.
The function of `tadidy--change' sets it.  The value `none' means no
undo step for this verb.")

(defvar tadidy--group nil
  "Nil, or a cons (group . STEPS) while `tadidy--grouped' runs.
Then `tadidy--undo-push' puts the steps in STEPS, and
`tadidy--change-at' does not draw and shows no toast.")

(defun tadidy--change (id fn label &optional whole)
  "Call FN at the entry of item ID, save, and draw the days that changed.
See `tadidy--change-at' for WHOLE."
  (tadidy--change-at (plist-get (tadidy--item id) :marker) fn label whole))

(defun tadidy--change-at (marker fn label &optional whole)
  "Call FN at the Org heading MARKER, save, and draw the days that changed.
This is the single point of the verbs that write in Org.  Save the Org
buffer only when it had no changes before.  Only the days with other
entries get new nodes: see `tadidy--build'.  Keep the subtree of the
entry for `tadidy-undo' (see `tadidy--undo-steps'), and show LABEL in a
toast with the button Annuler.  FN can set `tadidy--undo-extra'.  In
`tadidy--grouped', only call FN, save and keep the subtree.  WHOLE
non-nil keeps the whole buffer in place of the subtree: for a verb
that changes two subtrees, or that adds text after the last one.  A
MARKER before the first heading (the room of a world) keeps the whole
buffer too."
  (let* ((buf (marker-buffer marker))
         (modified (buffer-modified-p buf))
         (tadidy--undo-extra nil)
         (region (org-with-point-at marker
                   (if (or whole (org-before-first-heading-p))
                       (cons (copy-marker (point-min)) (copy-marker (point-max) t))
                     (tadidy--subtree-region))))
         (before (tadidy--region-text region)))
    (org-with-point-at marker
      (funcall fn))
    (unless modified
      (with-current-buffer buf
        (save-buffer)))
    (let ((undo (not (eq tadidy--undo-extra 'none))))
      (if undo
          (tadidy--undo-push label region before)
        (set-marker (car region) nil)
        (set-marker (cdr region) nil))
      ;; The toast first: a toast of the new drawing (a day or a world
      ;; that grows) takes its place and keeps its button.
      (unless tadidy--group
        (tadidy--toast label undo)
        (tadidy--build)))))

(defun tadidy--grouped (label fn)
  "Call FN, which runs verbs of `tadidy--change-at', as one undo step LABEL.
Then draw the days that changed and show LABEL in one toast, with the
button Annuler when a verb changed Org.  `tadidy-undo' undoes all the
verbs together."
  (let ((group (list 'group)))
    (let ((tadidy--group group))
      (funcall fn))
    (when (cdr group)
      (tadidy--undo-add (list :label label :group (cdr group))))
    (tadidy--build)
    (tadidy--toast label (and (cdr group) t))))

(defun tadidy--done (id &optional fn)
  "Mark the entry of item ID as done with `org-todo'.
FN, when non-nil, runs first at the entry, in the same undo step: the
sheet gives its changes.  Then celebrate: a burst of confetti from
the item, a hop of the player and, when `tadidy-sound' is non-nil, a
short sound.  A check box of a workshop toggles with
`org-toggle-checkbox': a check celebrates, an uncheck does not.  A
done entry opens again: see `tadidy--reopen'."
  (if (and (not (plist-get (tadidy--item id) :check)) (plist-get (tadidy--item id) :done))
      (tadidy--reopen id fn)
    (tadidy--do-done id fn)))

(defun tadidy--reopen (id &optional fn)
  "Give the done entry of item ID the first open keyword of its file.
This is the first word of `org-not-done-keywords' in the Org buffer of
the entry, \"TODO\" by default.  `org-todo' removes the line CLOSED, as
in Org with `org-log-done' on: the reopen turns it on.  FN is as in
`tadidy--done'.  One undo step, and the toast \"Rouvert : TITLE\"."
  (tadidy--change id (lambda ()
                       (when fn (funcall fn))
                       (let ((org-log-done (or org-log-done 'time)))
                         (org-todo (or (car org-not-done-keywords) "TODO"))))
                  (concat "Rouvert : " (plist-get (tadidy--item id) :title)))
  (message "Rouvert. Dans Org : %s" (tadidy--org-hint "\\<org-mode-map>\\[org-todo]")))

(defun tadidy--do-done (id fn)
  "Mark the entry of item ID as done, see `tadidy--done' for FN."
  (let* ((item (tadidy--item id))
         (check (plist-get item :check))
         (party (not (and check (plist-get item :done))))
         (x (+ (plist-get item :x) (/ (plist-get item :w) 2.0)))
         (y (+ (plist-get item :y) (* 0.3 (plist-get item :h)))))
    ;; The burst says it: no second burst when the player passes it.
    (puthash (cons (tadidy--k-abs (tadidy--id-day id)) (plist-get item :title)) t tadidy--greeted)
    (tadidy--change id (lambda ()
                         (when fn (funcall fn))
                         (if check (org-toggle-checkbox) (org-todo 'done)))
                    (concat (cond ((not check) "Fait : ") (party "Cochée : ") (t "Décochée : "))
                            (plist-get item :title)))
    (when party
      (tadidy--celebrate x y)
      (tadidy--hop)
      (tadidy--sound))
    (tadidy--tour-step 'done)
    (message "%s. Dans Org : %s" (if check "Case" "Fait")
             (tadidy--org-hint (if check "\\<org-mode-map>\\[org-toggle-checkbox]"
                                 "\\<org-mode-map>\\[org-todo]")))))

(defun tadidy--reschedule (id)
  "Read a date in the date panel and move the entry of item ID to it.
The time stays.  `tadidy--retime' picks the Org command for the kind
of the entry: an appointment keeps its timestamp, with no SCHEDULED.
See `tadidy--read-date'."
  (let ((marker (plist-get (tadidy--item id) :marker)))
    (tadidy--read-date
     (format "Replanifier « %s »" (plist-get (tadidy--item id) :title))
     (tadidy--k-date (tadidy--id-day id))
     (lambda (date)
       (if (not (equal marker (plist-get (tadidy--item id) :marker)))
           (tadidy--toast "L'entrée a changé : rien n'est replanifié")
         (condition-case err
             (tadidy--retime id (plist-get (tadidy--item id) :start)
                             (- (calendar-absolute-from-gregorian date) tadidy--origin))
           (user-error (tadidy--toast (error-message-string err)))))))))

(defcustom tadidy-confirm-delete nil
  "Non-nil means that Tadidy asks before it deletes an entry from Org.
The question is a panel that names the entry, and tells when its
repeat goes too.  Nil (the default) deletes at once: the toast has the
button Annuler, see `tadidy-undo'."
  :type 'boolean)

(defconst tadidy--vanish-time 0.25
  "Time in seconds of the animation of an entry that goes away.")

(defun tadidy--vanish (id)
  "Show item ID shrink and fade out in `tadidy--vanish-time' seconds, with dust.
A copy of the node does it: the day can draw again at once, without
the item."
  (when-let* ((node (rary-node id)))
    (let* ((gid (format "gone-%d" (cl-incf tadidy--dust-count)))
           (x (rary-node-x node)) (y (rary-node-y node))
           (w (rary-node-w node)) (h (rary-node-h node))
           (start (float-time))
           (rary-inhibit-change-hooks t))
      (rary-add-node :id gid :kind 'image :x x :y y :w w :h h :title ""
                     :image (rary-node-image node) :flip (rary-node-flip node))
      (rary-fade-node gid 1.0 0.0 tadidy--vanish-time)
      (rary-run-animation
       (cons 'tadidy-vanish gid)
       (lambda (now)
         (let ((u (if (and now (/= now 1.0e+INF))
                      (min 1.0 (/ (- now start) tadidy--vanish-time))
                    1.0))
               (rary-inhibit-change-hooks t)
               (rary-fx nil))
           (when (rary-node gid)
             (if (>= u 1.0)
                 (progn (rary-delete-node gid) nil)
               ;; The copy shrinks to a fifth of its size, around its center.
               (let ((k (- 1 (* 0.8 u))))
                 (rary-update-node gid :x (+ x (* 0.5 w (- 1 k))) :y (+ y (* 0.5 h (- 1 k)))
                                   :w (* k w) :h (* k h)))
               t)))))
      (tadidy--dust (+ x (/ w 2.0)) (+ y h) 0 4 1.3)
      (tadidy--motion-start))))

(defun tadidy--delete (id)
  "Delete the entry of item ID from its Org file with `org-cut-subtree'.
When `tadidy-confirm-delete' is non-nil, a panel asks first.  For a
habit or an entry with a repeat, the panel tells that all the repeat
goes.  The text goes to the kill ring: `org-yank' in Org puts it back,
and the button Annuler of the toast too.  Then save, draw the days that
changed, and show the key in Org."
  (if (not tadidy-confirm-delete)
      (tadidy--delete-now id)
    (let* ((item (tadidy--item id))
           (board (current-buffer))
           (marker (plist-get item :marker))
           (repeat (org-with-point-at marker (org-get-repeat))))
      (rary-show-panel
       (list :title (format "Supprimer « %s » ?" (plist-get item :title))
             :sections
             `((:items ((:type text
                         :text ,(concat (if (or repeat (plist-get item :habit))
                                            "L'entrée et toute sa répétition quittent vos fichiers Org."
                                          "L'entrée quitte vos fichiers Org.")
                                        " Annuler (C-/) la remet.")))))
             :buttons '((:key keep :label "Garder")
                        (:key delete :label "Supprimer" :hint "RET" :primary t)))
       (lambda (action _values)
         (when (and (eq action 'delete) (buffer-live-p board))
           (with-current-buffer board
             ;; The scene can change under the panel: act on the same entry only.
             (when (equal marker (plist-get (tadidy--item id) :marker))
               (tadidy--delete-now id)))))))))

(defun tadidy--delete-now (id)
  "Delete the entry of item ID with `org-cut-subtree', with no question.
A check box of a workshop loses its item of the list.  See
`tadidy--delete'."
  (let ((title (plist-get (tadidy--item id) :title)))
    (tadidy--vanish id)
    (tadidy--change id (if (plist-get (tadidy--item id) :check) #'tadidy--cut-item #'org-cut-subtree)
                    (concat "Supprimé : " title))
    ;; org-cut-subtree has no key: C-c C-x C-w is org-cut-special.
    (message "Supprimé (%s dans Org pour le remettre). Dans Org : %s"
             (substitute-command-keys "\\<org-mode-map>\\[org-yank]")
             (tadidy--org-hint "\\<org-mode-map>\\[org-cut-special]"))))

(defun tadidy--archive (id)
  "Archive the entry of item ID with `org-archive-subtree-default'.
There is no question.  Then save, draw the days that changed, and
show the key in Org.  With the default command `org-archive-subtree',
the button Annuler of the toast puts the entry back and removes its
copy from the archive file: see `tadidy--archive-undo'.  The other
archive commands have no undo."
  (tadidy--vanish id)
  (tadidy--change id #'tadidy--archive-here (concat "Archivé : " (plist-get (tadidy--item id) :title)))
  (message "Archivé. Dans Org : %s"
           (tadidy--org-hint "\\<org-mode-map>\\[org-archive-subtree-default]")))

(defun tadidy--archive-here ()
  "Archive the entry at point with `org-archive-subtree-default'.
Set `tadidy--undo-extra' for `tadidy--change-at', see `tadidy--archive'."
  (if (not (eq org-archive-default-command 'org-archive-subtree))
      (progn (org-archive-subtree-default)
             ;; ponytail: the undo knows the archive file only.
             (setq tadidy--undo-extra 'none))
    (let ((file (car (org-archive--compute-location
                      (or (org-entry-get nil "ARCHIVE" 'inherit) org-archive-location))))
          (title (org-get-heading t t t t)))
      (org-archive-subtree-default)
      (setq tadidy--undo-extra (tadidy--archive-undo file title)))))

(defun tadidy--archived (title)
  "Return a marker on the last heading TITLE with an ARCHIVE_TIME, or nil.
The search is in the current buffer, from its end."
  (org-with-wide-buffer
   (goto-char (point-max))
   (catch 'found
     (while (re-search-backward org-heading-regexp nil t)
       (when (and (equal (org-get-heading t t t t) title) (org-entry-get nil "ARCHIVE_TIME"))
         (throw 'found (point-marker))))
     nil)))

(defun tadidy--archive-undo (file title)
  "Return the :extra function of the undo of the archive of TITLE to FILE.
The function deletes the copy of the entry in the archive file, and
saves the file when it had no changes before.  It refuses when the
copy is not the last heading TITLE of the file any more: the user
changed the archive, or archived another entry with the same title."
  (let ((copy (when-let* ((buf (find-buffer-visiting file)))
                (with-current-buffer buf (tadidy--archived title)))))
    (lambda ()
      (let* ((buf (and copy (marker-buffer copy)))
             (last (and (buffer-live-p buf) (with-current-buffer buf (tadidy--archived title)))))
        (prog1
            (if (not (and last (= last copy)))
                (format "La copie archivée de « %s » a changé : rien n'est annulé" title)
              (with-current-buffer buf
                (let ((modified (buffer-modified-p)))
                  (org-with-wide-buffer
                   (goto-char copy)
                   (delete-region (point) (progn (org-end-of-subtree t t) (point))))
                  (unless modified
                    (save-buffer))))
              nil)
          (when last
            (set-marker last nil)))))))

(defun tadidy-delete ()
  "Delete the entry of the current item from Org, see `tadidy--delete'."
  (interactive)
  (tadidy--delete (tadidy--selected-or-error)))

(defun tadidy-archive ()
  "Archive the entry of the current item, see `tadidy--archive'."
  (interactive)
  (tadidy--archive (tadidy--selected-or-error)))

(defun tadidy-reschedule ()
  "Move the entry of the current item to another date, see `tadidy--reschedule'."
  (interactive)
  (tadidy--reschedule (tadidy--selected-or-error)))

(defun tadidy-deadline ()
  "Read a date in the date panel and make it the DEADLINE of the current entry.
The Org command is `org-deadline'.  One undo step."
  (interactive)
  (let* ((id (tadidy--selected-or-error))
         (title (plist-get (tadidy--item id) :title))
         (marker (plist-get (tadidy--item id) :marker)))
    (tadidy--read-date
     (format "Échéance de « %s »" title)
     (tadidy--k-date (tadidy--id-day id))
     (lambda (date)
       (if (not (equal marker (plist-get (tadidy--item id) :marker)))
           (tadidy--toast "L'entrée a changé : rien n'est changé")
         (tadidy--change id (lambda () (org-deadline nil (tadidy--org-date date nil)))
                         (format "Échéance au %s : %s" (tadidy--short-date date) title))
         (message "Échéance au %s. Dans Org : %s" (tadidy--short-date date)
                  (tadidy--org-hint "\\<org-mode-map>\\[org-deadline]")))))))

(defun tadidy-sheet (&optional focus)
  "Open the sheet of the current entry, with the focus on the item FOCUS.
A check box of a workshop has its own sheet.  See `tadidy--sheet'."
  (interactive)
  (let ((id (tadidy--selected-or-error)))
    (if (plist-get (tadidy--item id) :check)
        (tadidy--check-sheet id)
      (tadidy--sheet id focus))))

(defun tadidy-tags ()
  "Open the sheet of the current entry on its tags, as `org-set-tags-command'."
  (interactive)
  (tadidy-sheet 'tags))

(defun tadidy-priority ()
  "Open the sheet of the current entry on its priority, as `org-priority'."
  (interactive)
  (tadidy-sheet 'priority))

(defun tadidy-open-link ()
  "Open the first link of the current entry with `org-open-at-point'.
The link is in the heading or in the body before the next heading."
  (interactive)
  (let ((marker (plist-get (tadidy--item (tadidy--selected-or-error)) :marker)))
    (if (org-with-point-at marker
          (let ((end (save-excursion (outline-next-heading) (point))))
            (when (re-search-forward org-link-any-re end t)
              (goto-char (match-beginning 0))
              (org-open-at-point)
              t)))
        (message "Lien ouvert. Dans Org : %s" (tadidy--org-hint "\\<org-mode-map>\\[org-open-at-point]"))
      (tadidy--toast "Cette entrée n'a pas de lien"))))

(defun tadidy-ctrl-c-ctrl-c ()
  "Act on the current entry as `org-ctrl-c-ctrl-c'.
A check box of a workshop toggles, see `tadidy--done'.  Another entry
shows its sheet."
  (interactive)
  (let ((id (tadidy--selected-or-error)))
    (if (plist-get (tadidy--item id) :check)
        (tadidy--done id)
      (tadidy-sheet))))

(defun tadidy--org-date (date start &optional end)
  "Return DATE (MONTH DAY YEAR) with the time START to END as text.
START and END are minutes after midnight or nil.  The text is for
`org-read-date', for example \"2026-10-08 15:30-16:30\"."
  (pcase-let ((`(,month ,day ,year) date))
    (concat (format "%04d-%02d-%02d" year month day)
            (and start (concat " " (tadidy--hhmm start)))
            (and start end (concat "-" (tadidy--hhmm end))))))

(defun tadidy--stamp-time (stamp start end &optional date)
  "Return the Org timestamp STAMP with the time START to END.
START and END are minutes after midnight or nil.  START nil removes
the time.  DATE (MONTH DAY YEAR), when non-nil, replaces the date and
the day name.  Else the date and the day name stay.  The repeater
stays."
  (unless (string-match org-ts-regexp0 stamp)
    (error "Not an Org timestamp: %s" stamp))
  (let ((from (match-beginning 2))
        (head (or (match-end 5) (match-end 4)))
        (rest (match-end 0)))
    (when (and (match-end 6)
               (eql rest (string-match "-[0-9]\\{1,2\\}:[0-9]\\{2\\}" stamp rest)))
      (setq rest (match-end 0)))
    (concat (substring stamp 0 from)
            (if date
                (pcase-let ((`(,month ,day ,year) date))
                  (substring (format-time-string (org-time-stamp-format)
                                                 (encode-time (list 0 0 12 day month year)))
                             1 -1))
              (substring stamp from head))
            (and start (concat " " (tadidy--hhmm start)))
            (and start end (concat "-" (tadidy--hhmm end)))
            (substring stamp rest))))

(defun tadidy--retime-stamp (start end &optional date)
  "Set the time START to END in the first active timestamp of the entry at point.
DATE non-nil sets the date too, see `tadidy--stamp-time'.  The
timestamps of the planning line do not count.  A date range signals a
`user-error'."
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
    (replace-match (save-match-data (tadidy--stamp-time (match-string 0) start end date)) t t)))

(defun tadidy--retime (id start &optional k)
  "Give the entry of item ID the time START on day index K, or no time.
START is minutes after midnight, or nil to remove the time.  K
defaults to the day of the item.  The duration stays.  The Org
command depends on the kind of the entry: SCHEDULED uses
`org-schedule' and a deadline uses `org-deadline', with the date of
the buffer.  A habit keeps the date of its SCHEDULED on its own day,
and takes the date of day K on another day; Org keeps the repeater.
A done entry keeps its CLOSED line.  An active timestamp gets the new
time (and the new date on another day), as `org-timestamp' does.  Then
save, draw the days that changed and show the key.  A sexp entry and
a habit without SCHEDULED signal a `user-error'."
  (let* ((item (tadidy--item id))
         (_ (cond ((eq (plist-get item :kind) 'sexp)
                   (user-error "Date calculée par une expression : modifiez-la dans Org"))
                  ((and (plist-get item :habit) (not (eq (plist-get item :kind) 'scheduled)))
                   (user-error "Habitude sans date planifiée : planifiez-la dans Org (%s)"
                               (substitute-command-keys "\\<org-mode-map>\\[org-schedule]")))))
         (k (or k (tadidy--id-day id)))
         (old (plist-get item :start))
         (duration (and start old (plist-get item :end) (- (plist-get item :end) old)))
         (start (and start (min start (- (* 24 60) 5 (or duration 0)))))
         (end (and duration (+ start duration)))
         ;; The function of `tadidy--change' runs in the Org buffer: the
         ;; buffer-local values of the board are not there.
         (day (and (/= k (tadidy--id-day id)) (tadidy--k-date k)))
         (keep (and (plist-get item :habit) (not day)))
         (date (tadidy--org-date (tadidy--k-date k) start end))
         (command (pcase (plist-get item :kind)
                    ('scheduled 'org-schedule)
                    ('deadline 'org-deadline)
                    (_ 'org-timestamp)))
         (label (cond ((and day start) (format "Replanifié au %s à %s" (tadidy--short-date day)
                                               (tadidy--hhmm start)))
                      (day (format "Replanifié au %s" (tadidy--short-date day)))
                      (start (format "Replanifié à %s" (tadidy--hhmm start)))
                      (t "Heure retirée"))))
    (tadidy--change id (lambda ()
                         (if (eq command 'org-timestamp)
                             (tadidy--retime-stamp start end day)
                           ;; org-schedule and org-deadline remove CLOSED.
                           (let ((closed (org-entry-get nil "CLOSED")))
                             (funcall command nil
                                      (if keep
                                          (tadidy--org-date (calendar-gregorian-from-absolute
                                                             (time-to-days (org-get-scheduled-time nil)))
                                                            start end)
                                        date))
                             (when (and closed (not (org-entry-get nil "CLOSED")))
                               (org-add-planning-info 'closed (org-time-string-to-time closed))))))
                    label)
    (message "%s. Dans Org : %s" label
             (tadidy--org-hint (format "\\<org-mode-map>\\[%s]" command)))))

(defun tadidy--capture-target ()
  "Return the capture target of the new entries.  See `tadidy-capture-target'.
With the files of the demo (`tadidy--local-files'), the target is the
first of them: the options of the user stay out of the demo."
  (let ((game (get-buffer tadidy--buffer)))
    (or (when-let* ((local (and game (buffer-local-value 'tadidy--local-files game))))
          (list 'file (car local)))
        tadidy-capture-target
        (let ((files (tadidy--files))
              (notes (and org-default-notes-file (expand-file-name org-default-notes-file))))
          (list 'file (if (or (member notes files) (not files)) notes (car files)))))))

(defconst tadidy--kinds
  '(("Tâche" task t) ("Rendez-vous" person nil "meeting") ("Appel" phone t "appel")
    ("Courrier" mailbox t "mail") ("Rappel" panel nil "rappel") ("Repas" restaurant nil "restaurant")
    ("Médecin" clinic nil "medecin") ("Tâche lourde" monster t))
  "Kinds of the new entries of the menu: (LABEL ASSET TODO TAG).
TODO non-nil gives the keyword TODO.  TAG, when non-nil, gives the
asset by the rules of `tadidy-tag-assets'.  Without TAG, an asset
other than `task' goes in the property TADIDY_ASSET.")

(defconst tadidy--habit-kinds
  '(("Sport" habit-exercise) ("Plantes" habit-plants) ("Lecture" habit-reading)
    ("Méditation" habit-meditation) ("Eau" habit-water) ("Journal" habit-journal)
    ("Sommeil" habit-sleep))
  "Kinds of the new habits of the menu: (LABEL ASSET).
A new habit has the keyword TODO, the property STYLE habit, a repeat
of one day and its asset in the property TADIDY_ASSET.")

(defun tadidy--kind-spec (kind)
  "Return the plist of the new entry of KIND for `tadidy--create'.
KIND is an element of `tadidy--kinds' or `tadidy--habit-kinds', or
\(image FILE) for an image of the user.  The plist has :todo, :tags,
:props (an alist of property to value) and :repeat."
  (pcase kind
    (`(image ,file) (list :todo t :props `(("TADIDY_IMAGE" . ,(abbreviate-file-name file)))))
    (`(,_ ,asset) (list :todo t :repeat ".+1d"
                        :props `(("STYLE" . "habit") ("TADIDY_ASSET" . ,(symbol-name asset)))))
    (`(,_ ,asset ,todo . ,tag)
     (list :todo todo :tags tag
           :props (and (not tag) (not (eq asset 'task))
                       `(("TADIDY_ASSET" . ,(symbol-name asset))))))))

(defun tadidy--target-unread-p ()
  "Return non-nil when the capture target is a file that Tadidy does not read.
An entry there would not show."
  (when-let* ((file (tadidy--target-file (tadidy--capture-target))))
    (not (seq-some (lambda (f) (file-equal-p f file)) (tadidy--files)))))

(defun tadidy--create (minutes &optional date spec title)
  "Make an entry on DATE with `org-capture'.
DATE defaults to the day of the player.  MINUTES is the time, minutes
after midnight, or nil or `out' for no time.  A temporary template
gives the entry: the variable `org-capture-templates' of the user does
not change.  Without TITLE, the entry is a TODO and the capture buffer
waits for its title.  With TITLE, the capture ends at once: SPEC, a
plist of `tadidy--kind-spec', gives the keyword, the tags, the
properties and the repeat, and with `tadidy--add-more' the end time
\(:end, minutes after midnight) and the priority (:priority, a
character).  After the capture, the board draws again,
and a toast with the button Annuler names the entry: the undo deletes
it, see `tadidy-undo'.  The toast starts with the :label of SPEC,
\"Créée : \" by default.  When the target file is not a file that Tadidy
reads, a panel asks for one first: see `tadidy--choose-target'."
  (if (tadidy--target-unread-p)
      ;; The entry would not show: no entry goes out of sight.
      (tadidy--choose-target (lambda () (tadidy--create minutes date spec title)))
    (let* ((board (current-buffer))
           (minutes (and (numberp minutes) minutes))
           (time (pcase-let ((`(,month ,day ,year) (or date tadidy--date)))
                   (encode-time (list 0 (% (or minutes 0) 60) (/ (or minutes 0) 60) day month year))))
           (stamp (format-time-string (org-time-stamp-format minutes) time))
           (stamp (concat (substring stamp 0 -1)
                          (and minutes (plist-get spec :end) (concat "-" (tadidy--hhmm (plist-get spec :end))))
                          (and (plist-get spec :repeat) (concat " " (plist-get spec :repeat)))
                          ">"))
           ;; The title comes in by %i: Org does not expand its % signs.
           (org-capture-initial title)
           ;; A % sign of a text of the user does not start a placeholder
           ;; of the template: see `org-capture-escaped-%'.
           (escape (lambda (text)
                    (replace-regexp-in-string "%\\([][(:<^?{\\\\aAcfFikKlLntTuUx]\\)" "\\\\%\\1" text t)))
           (head (if title
                     (concat (and (plist-get spec :todo) "TODO ")
                             (and (plist-get spec :priority) (format "[#%c] " (plist-get spec :priority)))
                             "%i"
                             (and (plist-get spec :tags)
                                  (concat " :" (funcall escape (string-join (plist-get spec :tags) ":")) ":")))
                   "TODO %?"))
           (props (and (plist-get spec :props)
                       (concat "\n:PROPERTIES:\n"
                               (mapconcat (pcase-lambda (`(,key . ,value))
                                            (format ":%s: %s\n" key (funcall escape value)))
                                          (plist-get spec :props) "")
                               ":END:")))
           (target (tadidy--capture-target))
           ;; The capture of a (file FILE) target goes at the end of the
           ;; file, and changes the empty lines there: the undo puts them back.
           (tail (and (eq (car target) 'file)
                      (with-current-buffer (find-file-noselect (expand-file-name (nth 1 target)))
			(org-with-wide-buffer
			 (goto-char (point-max))
			 (skip-chars-backward " \t\n")
			 (cons (point-marker) (buffer-substring-no-properties (point) (point-max)))))))
           (org-capture-templates
            `(("tadidy" "Tadidy" entry ,target
               ,(concat "* " head "\nSCHEDULED: " stamp props)
               ,@(and title '(:immediate-finish t))
               :after-finalize
               ,(lambda ()
                  (let ((label nil))
                    (when (and (not org-note-abort) (marker-buffer org-capture-last-stored-marker))
                      (org-with-point-at org-capture-last-stored-marker
					 (setq label (concat (or (plist-get spec :label) "Créée : ")
                                                            (org-get-heading t t t t)))
					 ;; The undo of a new entry deletes its subtree, and at
					 ;; the end of a file puts the old end back.
					 (let ((tadidy--undo-extra nil)
					       (end (copy-marker (save-excursion (org-end-of-subtree t t) (point)) t)))
					   (if (and tail (eq (marker-buffer (car tail)) (current-buffer))
						    (> (point) (car tail)))
					       (tadidy--undo-push label (cons (car tail) end) (cdr tail))
					     (tadidy--undo-push label (cons (point-marker) end) "")))))
                    (when (buffer-live-p board)
                      (with-current-buffer board
			(cond ((derived-mode-p 'tadidy-mode) (tadidy--build))
                              ((fboundp 'tadidy-month-refresh) (tadidy-month-refresh)))
			(when label
                          (tadidy--toast label t))))
                    (when label
                      (message "Créée. Dans Org : %s" (tadidy--org-hint "\\[org-capture]"))))))))
           (org-capture-templates-contexts nil))
      (org-capture nil "tadidy"))))

(defcustom tadidy-image-library (locate-user-emacs-file "tadidy/images/")
  "Directory of the images of the user, for quick access.
The creation panel and the section Dessin of the sheet list its SVG
and PNG images.  \"Image personnelle…\" of the creation panel can keep
a copy of the image here.  `tadidy-images' adds, renames or removes an
image.  Tadidy makes the directory when it keeps the first image."
  :type 'directory)

(defconst tadidy--image-regexp "\\.\\(?:svg\\|png\\)\\'"
  "Regexp of the names of the image files of the user.")

(defun tadidy--read-image (&optional prompt jpeg)
  "Read the file name of an SVG or PNG image in the minibuffer, and return it.
PROMPT comes before the kinds of image.  JPEG non-nil accepts a JPEG
image too, when ImageMagick can crop it for a wall: see
`tadidy--wall-image'."
  (let* ((magick (and jpeg (tadidy--magick)))
         (regexp (if magick "\\.\\(?:svg\\|png\\|jpe?g\\)\\'" tadidy--image-regexp))
         (file (expand-file-name
                (read-file-name (concat (or prompt "Image ") (if magick "(SVG, PNG ou JPEG) : " "(SVG ou PNG) : "))
                                nil nil t nil
                                (lambda (f) (or (file-directory-p f) (string-match-p regexp f)))))))
    (cond ((and (file-regular-p file) (string-match-p regexp file)) file)
          ((and jpeg (string-match-p "\\.jpe?g\\'" file))
           (user-error "Une photo JPEG demande ImageMagick (magick ou convert) pour son recadrage : choisissez un PNG"))
          (t (user-error (if magick "Choisissez une image SVG, PNG ou JPEG" "Choisissez une image SVG ou PNG"))))))

(defun tadidy--library-images ()
  "Return the image files of `tadidy-image-library'.
The order is the order of the names without extension."
  (and (file-directory-p tadidy-image-library)
       (sort (seq-filter #'file-regular-p
                         (directory-files tadidy-image-library t tadidy--image-regexp))
             :key #'file-name-base)))

(defun tadidy--in-library-p (file)
  "Return non-nil when the image FILE is in `tadidy-image-library'."
  (and (file-directory-p tadidy-image-library)
       (file-equal-p (file-name-directory file) tadidy-image-library)))

(defun tadidy--copy-image (file)
  "Copy the image FILE to `tadidy-image-library' and return the copy.
A FILE that is in the library stays: return FILE.  The copy keeps the
name of FILE, with -2, -3... when the library has this name."
  (if (tadidy--in-library-p file)
      file
    (make-directory tadidy-image-library t)
    (let ((n 1) copy)
      (while (file-exists-p
              (setq copy (expand-file-name (concat (file-name-base file)
                                                   (and (> n 1) (format "-%d" n))
                                                   (file-name-extension file t))
                                           tadidy-image-library)))
        (cl-incf n))
      (copy-file file copy)
      copy)))

(defun tadidy--image-users (file)
  "Return the markers of the entries of `tadidy--files' that use the image FILE.
An entry uses FILE when its property TADIDY_IMAGE names FILE."
  ;; ponytail: reads all the headings of the agenda files, and compares
  ;; the names, not the files (a link to FILE does not count).
  (let ((file (expand-file-name file))
        (files (tadidy--files)))
    ;; Without a file, the scope nil of org-map-entries is the current buffer.
    (and files
         (delq nil (org-map-entries
                    (lambda ()
                      (when-let* ((value (org-entry-get nil "TADIDY_IMAGE")))
                        (and (equal (expand-file-name (string-trim value)) file) (point-marker))))
                    nil files)))))

(defun tadidy--images-changed ()
  "Read the entries again and draw the boards of Tadidy.
The caches keep the image file of each entry: after a change of the
image library, they must go."
  (clrhash tadidy--cache)
  (when (boundp 'tadidy-month--cache)
    (clrhash tadidy-month--cache))
  (tadidy--redraw t))

(defun tadidy--users-text (n)
  "Return the text of the image library for N entries that use an image."
  (pcase n
    (0 "Aucune entrée ne l'utilise")
    (1 "1 entrée l'utilise")
    (_ (format "%d entrées l'utilisent" n))))

(defun tadidy--use-counts (files)
  "Return the alist (FILE . N): N entries of the agenda files use the image FILE.
See `tadidy--image-users'."
  ;; ponytail: one read of the agenda files for each image.
  (mapcar (lambda (file)
            (let ((users (tadidy--image-users file)))
              (dolist (m users)
                (set-marker m nil))
              (cons file (length users))))
          files))

(defun tadidy--rename-image (file name)
  "Give the image FILE of the library the NAME, without extension.
The entries of the agenda files that use FILE get the new name in
their property TADIDY_IMAGE.  Return the new file name.  An empty
NAME, a NAME with a slash and a name of the library signal a
`user-error'."
  (let* ((name (string-trim name))
         (target (expand-file-name (concat name (file-name-extension file t)) tadidy-image-library)))
    (cond ((string-empty-p name) (user-error "Écrivez un nom"))
          ((string-search "/" name) (user-error "Écrivez un nom sans /"))
          ((file-exists-p target)
           (user-error "La bibliothèque a déjà « %s »" (file-name-nondirectory target))))
    (let* ((users (tadidy--image-users file))
           (clean (seq-uniq (seq-remove #'buffer-modified-p (mapcar #'marker-buffer users)))))
      (rename-file file target)
      (dolist (m users)
        (org-with-point-at m
          (org-entry-put nil "TADIDY_IMAGE" (abbreviate-file-name target)))
        (set-marker m nil))
      (dolist (buf clean)
        (with-current-buffer buf
          (save-buffer)))
      (tadidy--images-changed)
      (tadidy--toast (format "Image renommée en « %s »" (file-name-nondirectory target)))
      (message "Image renommée en « %s ». Dans Org : propriété TADIDY_IMAGE (%s)"
               (file-name-nondirectory target)
               (substitute-command-keys "\\<org-mode-map>\\[org-set-property]"))
      target)))

(defvar tadidy--undo-steps)

(defun tadidy--remove-image (file)
  "Remove the image FILE from the library, with an undo step.
The file goes to a temporary file: the button Annuler of the toast and
`tadidy-undo' put it back.  The entries that use FILE keep their
property TADIDY_IMAGE: they show their default image until the undo.
Return the text of the toast."
  (let* ((name (file-name-nondirectory file))
         (label (format "Image « %s » retirée" name))
         ;; ponytail: the temporary file stays until the system cleans it.
         (keep (make-temp-file "tadidy-image-" nil (file-name-extension file t)))
         (tadidy--undo-extra
          (lambda ()
            (if (file-exists-p file)
                (format "La bibliothèque a de nouveau « %s » : rien n'est annulé" name)
              (make-directory (file-name-directory file) t)
              (rename-file keep file)
              (tadidy--images-changed)
              nil))))
    (rename-file file keep t)
    (tadidy--undo-push label nil nil)
    (tadidy--images-changed)
    (tadidy--toast label t)
    label))

(defun tadidy-images (&optional back)
  "Show the panel of the image library `tadidy-image-library'.
The field Chercher filters the images by name.  The list shows each
image with a thumbnail and the count of the entries of the agenda
files that use it.  The buttons:
- Ajouter… reads an SVG or PNG file and copies it to the library;
- Renommer gives the selected image the name of the field Nom.  The
  entries that use it get the new name in their property
  TADIDY_IMAGE.  See `tadidy--rename-image';
- Retirer removes the selected image from the library.  When entries
  use it, the panel asks first: they get their default image.  Then
  the button Annuler puts the file back.  See `tadidy--remove-image'.
A line below the list tells the result of the last action: no toast
covers the panel.  BACK, when non-nil, is a function that runs at the
close of the panel: the sheet of an entry shows again."
  (interactive)
  (unless (derived-mode-p 'rary-mode)
    (user-error "Ouvrez d'abord Tadidy : M-x tadidy"))
  (let ((counts (tadidy--use-counts (tadidy--library-images)))
        (search "") (pick nil) (named 'none) (name "") (error nil) (confirm nil)
        ;; The text of the last action, and the undo label of a removal.
        (notice nil) (removed nil))
    (cl-labels
        ((spec ()
           (let ((rows (mapcar (pcase-lambda (`(,file . ,n))
                                 (list :value file :title (file-name-nondirectory file)
                                       :detail (tadidy--users-text n) :image file))
                               (seq-filter (lambda (c)
                                             (string-search (downcase (string-trim search))
                                                            (downcase (file-name-nondirectory (car c)))))
                                           counts))))
             (unless (member pick (mapcar (lambda (r) (plist-get r :value)) rows))
               (setq pick (plist-get (car rows) :value)))
             ;; A new selected image gives its name to the field Nom.
             (unless (equal named pick)
               (setq named pick name (if pick (file-name-base pick) "") error nil))
             (list :title "Mes images"
                   :subtitle (abbreviate-file-name tadidy-image-library)
                   :width 480
                   :sections
                   `((:items ((:type field :key search :label "Chercher" :value ,search
                               :placeholder "Nom de l'image" :list pick)
                              ,(if rows
                                   `(:type choice :key pick :value ,pick :rows ,rows)
                                 `(:type text :face dim
                                   :text ,(if counts "Aucune image ne correspond"
                                            "Aucune image : « Ajouter… » en copie une dans la bibliothèque")))))
                     ,(if confirm
                          `(:label ,(format "Retirer « %s » ?" (file-name-nondirectory confirm))
                            :items ((:type text
                                     :text ,(format "%s. Sans elle, ces entrées reprennent leur image par défaut. Annuler (C-/) remet l'image."
                                                    (tadidy--users-text (alist-get confirm counts nil nil #'equal))))
                                    (:type buttons :buttons ((:key keep :label "Garder")
                                                             (:key remove-now :label "Retirer quand même")))))
                        `(:label "Image choisie"
                          :items ((:type field :key name :label "Nom" :value ,name :error ,error
                                   :placeholder "Nouveau nom, sans extension")
                                  (:type buttons
                                   :buttons ((:key add :label "Ajouter…")
                                             (:key rename :label "Renommer" :disabled ,(not pick))
                                             (:key remove :label "Retirer" :disabled ,(not pick))
                                             ,@(and removed
                                                    (equal removed (plist-get (car tadidy--undo-steps) :label))
                                                    '((:key undo :label "Annuler le retrait")))))
                                  ,@(and notice `((:type text :face dim :text ,notice)))))))
                   :buttons '((:key close :label "Fermer" :hint "RET" :primary t))
                   :focus 'search)))
         (refresh ()
           (setq counts (tadidy--use-counts (tadidy--library-images)))
           (rary-panel-update (spec)))
         (answer (action values)
           (setq search (alist-get 'search values search)
                 pick (alist-get 'pick values pick)
                 name (alist-get 'name values name))
           (pcase action
             ('change (rary-panel-update (spec)))
             ('add (condition-case err
                       (let ((copy (tadidy--copy-image (tadidy--read-image))))
                         (setq pick copy search ""
                               notice (format "Image « %s » ajoutée" (file-name-nondirectory copy)))
                         (refresh))
                     (user-error (tadidy--toast (error-message-string err)))))
             ('rename (when pick
                        (condition-case err
                            (progn (setq pick (tadidy--rename-image pick name)
                                         notice (format "Image renommée en « %s »"
                                                        (file-name-nondirectory pick)))
                                   (refresh))
                          (user-error (setq error (error-message-string err))
                                      (rary-panel-update (spec))))))
             ('remove (when pick
                        (if (zerop (alist-get pick counts 0 nil #'equal))
                            (progn (setq removed (tadidy--remove-image pick) notice removed)
                                   (refresh))
                          (setq confirm pick)
                          (rary-panel-update (spec)))))
             ('remove-now (setq removed (tadidy--remove-image confirm) notice removed confirm nil)
                          (refresh))
             ('undo (setq notice (tadidy-undo) removed nil)
                    (refresh))
             ('keep (setq confirm nil)
                    (rary-panel-update (spec)))
             ((or 'close 'cancel) (when back (funcall back))))))
      (rary-show-panel (spec) #'answer))))

(defun tadidy--add-groups ()
  "Return the groups of kinds of the creation panel: ((KEY LABEL OPTIONS) ...).
KEY is the key of a chips item, OPTIONS its options: tiles with the
drawing of the kind in the theme of now.  The values are the elements
of `tadidy--kinds' (Type) and `tadidy--habit-kinds' (Habitude), (image
FILE) for the images of `tadidy-image-library' and `image' for \"Image
personnelle…\" (Mes images), with a golden frame.  The images of the
library show by their file name: the user names them."
  (let* ((dark (tadidy--dark-p))
         (options (lambda (kinds)
                    (mapcar (lambda (k) (list :value k :label (car k)
                                              :image (tadidy-asset-file (nth 1 k) dark)))
                            kinds))))
    `((kind "Type" ,(funcall options tadidy--kinds))
      (habit "Habitude" ,(funcall options tadidy--habit-kinds))
      (image "Mes images"
             ,(append (mapcar (lambda (f) (list :value (list 'image f) :label (file-name-base f) :image f))
                              (tadidy--library-images))
                      `((:value image :label "Image personnelle…"
                         :image ,(tadidy-asset-file 'palace-frame dark))))))))

(defun tadidy--kind-sections (kind keep)
  "Return the sections of the kinds of a panel: one for each group.
See `tadidy--add-groups'.  KIND is the selected kind, in one group.
When KIND is `image', the group Mes images has the switch \"Garder
l'image dans ma bibliothèque\", with the value KEEP."
  (mapcar (pcase-lambda (`(,key ,label ,options))
            `(:label ,label
              :items ((:type chips :key ,key
                       :value ,(and (cl-find kind options :key (lambda (o) (plist-get o :value))
                                             :test #'equal)
                                    kind)
                       :options ,options)
                      ,@(and (eq key 'image) (eq kind 'image)
                             `((:type toggle :key keep :value ,keep
                                :label "Garder l'image dans ma bibliothèque"
                                :detail ,(abbreviate-file-name tadidy-image-library)))))))
          (tadidy--add-groups)))

(defun tadidy--kind-pick (values old kind)
  "Return the kind of the panel VALUES: a new choice of a group, else KIND.
A choice is new when it is not the value of its group in the values
OLD.  A new choice in a group clears the choice of the other groups."
  (or (seq-some (lambda (g)
                  (let ((v (alist-get (car g) values)))
                    (and v (not (equal v (alist-get (car g) old))) v)))
                (tadidy--add-groups))
      kind))

(defun tadidy--kind-resolve (kind keep)
  "Return KIND, with an image file in place of `image'.
For `image' (\"Image personnelle…\"), read the file in the minibuffer;
with KEEP non-nil, copy it to the library first, see
`tadidy--copy-image'."
  (if (not (eq kind 'image))
      kind
    (let ((file (tadidy--read-image)))
      (list 'image (if keep (tadidy--copy-image file) file)))))

(defvar tadidy--durations)

(defun tadidy--add-spec (date minutes values kind &optional errors focus)
  "Return the spec of the creation panel of an entry on DATE.
The panel has the form of the sheet (see `tadidy--sheet'), in two
columns.  At the left: Titre, Quand (the date and the time, the chips
of the time, the button \"Changer la date…\"), Durée, Lieu, Priorité
and Étiquettes.  At the right: the tiles of the kinds (see
`tadidy--kind-sections'), Taille, Marque and the button \"Gérer mes
images…\".  MINUTES is the time of the point, or nil: then the panel
has no chips of the time and no Durée.  VALUES is an alist of the
values of the panel, with the keys of its items.  KIND is the
selected kind of one of the groups of `tadidy--add-groups'.  ERRORS is
an alist (KEY . TEXT) of `tadidy--sheet-errors'.  FOCUS is the key of
the item with the focus, `title' by default."
  (let* ((value (lambda (key default) (alist-get key values default)))
         (when (funcall value 'when minutes))
         (start (and (numberp when) when))
         (duration (funcall value 'duration 'none))
         (tags (mapcar (lambda (tag) (substring-no-properties (car tag)))
                       (org-global-tags-completion-table))))
    (list :title "Nouvelle entrée"
          :subtitle (concat (tadidy--date-text date)
                            (and minutes (concat " · " (tadidy--hhmm minutes))))
          ;; As the sheet: the panel fits a canvas of 1600 x 950 with no scroll.
          :columns '(380 570)
          :sections
          `((:label "Titre"
             :items ((:type field :key title :value ,(funcall value 'title "")
                      :placeholder "Appeler le garage" :submit t :error ,(alist-get 'title errors))))
            (:label "Quand"
             :items ((:type text
                      :text ,(concat (tadidy--date-text date)
                                     (cond ((not start) " · sans heure")
                                           ((numberp duration)
                                            (format " · %s-%s" (tadidy--hhmm start)
                                                    (tadidy--hhmm (min (+ start duration) 1439))))
                                           (t (concat " · " (tadidy--hhmm start))))))
                     ,@(and minutes
                            `((:type chips :key when :value ,when
                               :options ,(append
                                          (mapcar (lambda (m) (list :value m :label (tadidy--hhmm m)))
                                                  (seq-uniq (mapcar (lambda (d) (min (+ minutes d) (- (* 24 60) 5)))
                                                                    '(0 30 60))))
                                          '((:value none :label "Sans heure"))))))
                     (:type buttons :buttons ((:key date :label "Changer la date…")))))
            ,@(and minutes
                   `((:label "Durée"
                      :items ((:type chips :key duration :value ,duration
                               :options ,(append (mapcar (lambda (m) (list :value m :label (tadidy--duration-text m)))
                                                         tadidy--durations)
                                                 '((:value none :label "Aucune"))))))))
            (:label "Lieu"
             :items ((:type field :key location :value ,(funcall value 'location "") :submit t
                      :placeholder "Salle B, 12 rue du Port")))
            (:label "Priorité"
             :items ((:type chips :key priority :value ,(funcall value 'priority 'none)
                      :options ((:value ?A :label "A") (:value ?B :label "B") (:value ?C :label "C")
                                (:value none :label "Aucune")))))
            (:label "Étiquettes"
             :items ((:type field :key tags :value ,(funcall value 'tags "") :submit t :completions ,tags
                      :placeholder "travail appel" :detail "Séparées par des espaces"
                      :error ,(alist-get 'tags errors))))
            ,@(mapcar (lambda (section) (append section '(:column 2)))
                      (tadidy--kind-sections kind (funcall value 'keep t)))
            (:label "Taille" :column 2
             :items ((:type chips :key size :value ,(funcall value 'size 1.0)
                      :options ,(mapcar (pcase-lambda (`(,v ,label)) (list :value v :label label))
                                        tadidy--sizes))))
            (:label "Marque" :column 2
             :items ((:type chips :key mark :value ,(funcall value 'mark 'none)
                      :options ,(append (mapcar (pcase-lambda (`(,v ,label ,color))
                                                  (list :value v :label label :color (format "#%06x" color)))
                                                tadidy--marks)
                                        '((:value none :label "Aucune"))))))
            (:column 2
             :items ((:type buttons :buttons ((:key images :label "Gérer mes images…"))))))
          :buttons '((:key back :label "Annuler")
                     (:key create :label "Créer" :hint "RET" :primary t))
          :footer (concat "Dans Org : " (tadidy--org-hint "\\[org-capture]"))
          :focus (or focus 'title))))

(defun tadidy--add-more (spec values start)
  "Return SPEC of `tadidy--kind-spec' with the other VALUES of the creation panel.
START is the time of the entry, or nil.  The duration gives :end, the
priority :priority, the tags go after the tag of the kind, and the
place, the size and the mark go in the properties LOCATION,
TADIDY_SCALE and TADIDY_MARK.  A default value writes nothing."
  (let ((duration (alist-get 'duration values))
        (priority (alist-get 'priority values 'none))
        (location (string-trim (alist-get 'location values "")))
        (size (alist-get 'size values 1.0))
        (mark (alist-get 'mark values 'none)))
    (append (list :end (and start (numberp duration) (min (+ start duration) 1439))
                  :priority (and (not (eq priority 'none)) priority)
                  :tags (seq-uniq (append (plist-get spec :tags) (split-string (alist-get 'tags values ""))))
                  :props (append (plist-get spec :props)
                                 (and (not (string-empty-p location)) `(("LOCATION" . ,location)))
                                 (and (/= size 1.0) `(("TADIDY_SCALE" . ,(format "%g" size))))
                                 (and (not (eq mark 'none)) `(("TADIDY_MARK" . ,(symbol-name mark))))))
            spec)))

(defun tadidy--add-panel (minutes &optional date)
  "Show the creation panel of an entry at MINUTES on DATE.
MINUTES is minutes after midnight, or nil or `out' for no time.  DATE
defaults to the day of the player.  The panel has the form of the
sheet, see `tadidy--add-spec': the title (RET creates the entry), the
time (the time of the point, 30 minutes or one hour later, or no
time), the date, the duration, the place, the priority, the tags, the
kind (a type, a habit or an image, one of them for all the groups),
the size and the mark.  \"Changer la date…\" shows the date panel (see
`tadidy--read-date') and \"Gérer mes images…\" the image library (see
`tadidy-images'): at their close, the panel shows again with the
values of the user.  \"Image personnelle…\" reads an image file after
the panel, and a switch keeps a copy in `tadidy-image-library'.  A bad
value (an empty title, a bad tag) shows an error under its field, and
nothing is written.  Then `tadidy--create' makes the entry at once, in
one undo step: see `tadidy--add-more'."
  (let ((board (current-buffer))
        (date (or date tadidy--date))
        (minutes (and (numberp minutes) minutes))
        (kind (car tadidy--kinds))
        (values nil)
        (last (list (cons 'kind (car tadidy--kinds)))))
    (cl-labels
        ((spec (&optional errors focus)
           (tadidy--add-spec date minutes values kind errors focus))
         (reopen (&optional focus)
           (when (buffer-live-p board)
             (with-current-buffer board
               (rary-show-panel (spec nil focus) #'answer))))
         (answer (action new)
           (setq kind (tadidy--kind-pick new last kind)
                 last new)
           (dolist (v new)
             (setf (alist-get (car v) values) (cdr v)))
           (pcase action
             ('change (rary-panel-update (spec)))
             ('date (tadidy--read-date "Date de la nouvelle entrée" date
                                       (lambda (new-date) (setq date new-date) (reopen))
                                       #'reopen))
             ('images (tadidy-images (lambda () (reopen 'kind))))
             ('create
              (if-let* ((errors (tadidy--sheet-errors values)))
                  (rary-show-panel (spec errors (caar errors)) #'answer)
                (when (buffer-live-p board)
                  (with-current-buffer board
                    (let* ((when (alist-get 'when values minutes))
                           (start (and (numberp when) when))
                           (kind (tadidy--kind-resolve kind (alist-get 'keep values t))))
                      (tadidy--create start date
                                      (tadidy--add-more (tadidy--kind-spec kind) values start)
                                      (string-trim (alist-get 'title values)))))))))))
      (rary-show-panel (spec) #'answer))))

(defun tadidy--put-image (kind)
  "Give the Org entry at point the image of KIND.
KIND is an element of `tadidy--kinds' or `tadidy--habit-kinds': its
asset goes in TADIDY_ASSET.  KIND (image FILE) is an image file of the
user: it goes in TADIDY_IMAGE.  The other property goes away.  KIND nil
removes the two properties: the entry gets its default image."
  (let ((file (pcase kind (`(image ,file) (abbreviate-file-name file)))))
    (tadidy--put-property "TADIDY_IMAGE" file)
    (tadidy--put-property "TADIDY_ASSET" (and kind (not file) (symbol-name (nth 1 kind))))))

(defun tadidy-capture ()
  "Make a TODO entry at the time of the player with `org-capture'.
On a cloud, or out of the hours of the day, the entry has no time.
In a workshop, make a subtask (see `tadidy--subtask-panel'); in the
sewer, a room (the panel « Créer » with the tile Palais, see
`tadidy--create-panel'); in the palace, an object (see
`tadidy--object-panel'), and in a world a section (see
`tadidy--section-panel'); in the district, a TODO entry (see
`tadidy--house-panel').  The panel « Créer » of `tadidy-create' also
makes a task, a world, a palace or a district."
  (interactive)
  (pcase (plist-get (car tadidy--places) :kind)
    ('workshop (tadidy--subtask-panel))
    ('sewer (tadidy--create-panel 'palace))
    ('palace (if (tadidy--in-world-p) (tadidy--section-panel) (tadidy--object-panel)))
    ('district (tadidy--house-panel))
    (_ (tadidy--create (tadidy--target (tadidy-motion-state-x tadidy--body)
                                       (tadidy-motion-state-y tadidy--body))))))

(defun tadidy-create ()
  "Show the panel « Créer », for a task, a world, a palace or a district.
This is on the road and in the sewer: see `tadidy--create-panel'.  In
the other places, make what the place makes: see `tadidy-capture'."
  (interactive)
  (if (memq (plist-get (car tadidy--places) :kind) '(nil sewer))
      (tadidy--create-panel)
    (tadidy-capture)))

(defun tadidy-done ()
  "Mark the entry of the selected item as done with `org-todo'.
Save the Org buffer when it had no changes before.  A habit gets its
next date, as in Org.  A done entry opens again: see `tadidy--reopen'."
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
                (1+ (calendar-absolute-from-gregorian (tadidy--seen-date))))))

(defun tadidy-previous-day ()
  "Show the previous day."
  (interactive)
  (tadidy-goto (calendar-gregorian-from-absolute
                (1- (calendar-absolute-from-gregorian (tadidy--seen-date))))))

(defun tadidy-today ()
  "Show today."
  (interactive)
  (tadidy-goto (calendar-current-date)))

(defun tadidy-goto-date ()
  "Read a date in the date panel and show it.  See `tadidy--read-date'."
  (interactive)
  (tadidy--read-date "Aller à une date" (tadidy--seen-date) #'tadidy-goto))

(defun tadidy-refuse-edit ()
  "Refuse an edit command of rary.  Tadidy changes Org only with its verbs."
  (interactive)
  (tadidy--toast "Tadidy modifie Org par ses verbes"))

;;;;; Toasts and undo

(defvar-local tadidy--toast-timer nil
  "Timer that shows the help line of the HUD again after a toast, or nil.")

(defun tadidy--toast (text &optional undo &rest props)
  "Show TEXT in a toast of rary at the bottom of the current board.
With UNDO non-nil, the toast has the button \"Annuler\" (hint C-/),
which runs `tadidy-undo'.  PROPS are more keys of `rary-show-toast',
for example :action, :callback and :icon.  Out of a board of rary,
show TEXT in the echo area.  In the game, the help line of the HUD
hides while the toast shows: the two are at the bottom center."
  (tadidy--show-toast text (append (and undo (list :action "Annuler" :hint "C-/" :callback #'tadidy-undo))
                                   props)))

(defun tadidy--show-toast (text props)
  "Show TEXT in a toast with PROPS of `rary-show-toast', as `tadidy--toast'.
While a panel shows, TEXT goes to the echo area: a toast would cover
the bottom of the panel."
  (if (or (not (derived-mode-p 'rary-mode)) (rary-panel))
      (message "%s" text)
    (apply #'rary-show-toast text props)
    (when (derived-mode-p 'tadidy-mode)
      (tadidy--set-hud)
      (unless (timerp tadidy--toast-timer)
        (setq tadidy--toast-timer
              (run-with-timer 0.5 0.5 #'tadidy--toast-check (current-buffer)))))))

(defun tadidy--toast-p ()
  "Return non-nil while a toast shows on the current board."
  ;; ponytail: rary has no public function that tells if a toast shows.
  (bound-and-true-p rary-toast--props))

(defun tadidy--toast-to-echo ()
  "Give the text of the toast that shows to the echo area.
Call it before a panel shows: the panel hides the toast, see
`tadidy--panel-mode'."
  (when (tadidy--toast-p)
    (message "%s" (plist-get rary-toast--props :text))))

(defun tadidy--toast-check (buf)
  "Show the help line of the game BUF again when its toast is gone.
This is the repeated timer `tadidy--toast-timer'."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      (unless (tadidy--toast-p)
        (when (timerp tadidy--toast-timer)
          (cancel-timer tadidy--toast-timer))
        (setq tadidy--toast-timer nil)
        (tadidy--set-hud)))))

(defvar tadidy--undo-steps nil
  "Undo steps of the verbs of Tadidy, the last step first.
A step is a plist:
- :label, the text of the toast of the verb;
- :start and :end, markers around the subtree of the entry in its Org
  buffer, or nil for a step out of Org (a removed image): then :extra
  does all the undo;
- :before, the text of the subtree before the verb (\"\" for a new entry);
- :after, the text between :start and :end after the verb (\"\" for a
  deleted or archived entry);
- :extra, nil or a function that `tadidy-undo' calls before it puts
  :before back.  It undoes a change in another place (the copy of an
  archived entry) and returns nil, or a text that tells why it cannot.
A grouped step is a plist (:label LABEL :group STEPS): STEPS are steps
as above, the last step first.  `tadidy--grouped' makes it.
`tadidy--undo-push' adds a step, `tadidy-undo' takes the first step.")

(defvar tadidy--redo-steps nil
  "Steps that `tadidy-redo' does again, the last undone step first.
A step is a step of `tadidy--undo-steps' with :before and :after
swapped: see `tadidy--undo-flip'.  A new verb empties the list, see
`tadidy--undo-push'.")

(defconst tadidy--undo-limit 50 "Maximum number of steps in `tadidy--undo-steps'.")

(defun tadidy--subtree-region ()
  "Return (START . END), markers around the subtree of the heading at point.
END moves with the text that comes at its place, so it stays at the
end of the subtree after a verb that adds text."
  (save-excursion
    (org-back-to-heading t)
    (cons (point-marker)
          (copy-marker (save-excursion (org-end-of-subtree t t) (point)) t))))

(defun tadidy--region-text (region)
  "Return the text between the markers of REGION (START . END), as plain text."
  (with-current-buffer (marker-buffer (car region))
    (save-restriction
      (widen)
      (buffer-substring-no-properties (car region) (cdr region)))))

(defun tadidy--undo-push (label region before)
  "Add the undo step LABEL for REGION (START . END), with the text BEFORE.
The text of REGION now is the text :after of the step.  REGION nil
makes a step out of Org: `tadidy--undo-extra' does all the undo.  Keep
`tadidy--undo-limit' steps at most.  From now on, a text that comes at
START or at END is out of REGION: the undo of a step next to it does
not change REGION.  A new step empties `tadidy--redo-steps'."
  (when region
    (set-marker-insertion-type (car region) t)
    (set-marker-insertion-type (cdr region) nil))
  (tadidy--redo-clear)
  (let ((step (list :label label :start (car region) :end (cdr region) :before before
                    :after (and region (tadidy--region-text region)) :extra tadidy--undo-extra)))
    (if tadidy--group
        (push step (cdr tadidy--group))
      (tadidy--undo-add step))))

(defun tadidy--undo-add (step)
  "Put STEP first in `tadidy--undo-steps'.
Keep `tadidy--undo-limit' steps at most: free the markers of the others."
  (push step tadidy--undo-steps)
  (when-let* ((old (nthcdr (1- tadidy--undo-limit) tadidy--undo-steps)))
    (tadidy--free-steps (cdr old))
    (setcdr old nil)))

(defun tadidy--free-steps (steps)
  "Free the markers of the undo or redo STEPS."
  (dolist (step steps)
    (dolist (s (or (plist-get step :group) (list step)))
      (when (plist-get s :start)
        (set-marker (plist-get s :start) nil)
        (set-marker (plist-get s :end) nil)))))

(defun tadidy--undo-refusal (step &optional redo)
  "Return why the simple STEP cannot be undone, or nil.
The buffer is closed, or the text changed since the verb.  A step out
of Org (no :start) has no refusal here: its :extra function decides.
REDO non-nil gives the text for `tadidy-redo'."
  (let ((start (plist-get step :start)))
    (cond ((not start) nil)
          ((not (buffer-live-p (marker-buffer start)))
           (if redo "Impossible de rétablir : le fichier de l'entrée est fermé"
             "Le fichier de l'entrée est fermé : rien n'est annulé"))
          ((not (equal (plist-get step :after) (tadidy--region-text (cons start (plist-get step :end)))))
           (if redo "Impossible de rétablir : l'entrée a changé depuis"
             "L'entrée a changé depuis : rien n'est annulé")))))

(defun tadidy--undo-step (step &optional redo)
  "Put the text :before of STEP back in its Org buffer, and save it.
Save only when the buffer had no changes before.  Return nil, or a
text that tells why nothing changes: the buffer is closed, the text
changed since the verb, or the :extra function refuses.  A grouped
step undoes its steps one by one, the last step first, and stops at
the first step that cannot be undone.  So a step in the subtree of
another step goes back first.  REDO non-nil is for `tadidy-redo'."
  (seq-some (lambda (s) (or (tadidy--undo-refusal s redo) (tadidy--undo-put s)))
            (or (plist-get step :group) (list step))))

(defun tadidy--undo-put (step)
  "Undo the simple STEP, see `tadidy--undo-step'.
Then the markers of STEP are around the text :before, for `tadidy-redo'."
  (let ((start (plist-get step :start))
        (end (plist-get step :end)))
    (cond ((not start) (funcall (plist-get step :extra)))
          ((and (plist-get step :extra) (funcall (plist-get step :extra))))
          (t (with-current-buffer (marker-buffer start)
               (let ((modified (buffer-modified-p))
                     (from (marker-position start)))
                 (save-excursion
                   (save-restriction
                     (widen)
                     (goto-char start)
                     (delete-region start end)
                     (insert (plist-get step :before))
                     (set-marker start from)
                     (set-marker end (point))))
                 (unless modified
                   (save-buffer))))
             nil))))

(defun tadidy-undo ()
  "Undo the last verb of Tadidy that wrote in Org.
The verbs are done, reschedule, drag, remove the time, size, mark,
image, sheet, delete, archive and create.  Each one keeps the text of
its subtree before the change (see `tadidy--undo-steps'): the undo
puts it back, saves the file and draws the boards again.  An archive
also loses its copy in the archive file.  The removal of an image of
the library gets its file back, see `tadidy--remove-image'.  When the
entry changed since the verb, nothing changes and a toast tells why.
Without a step, the toast says \"Rien à annuler\".  Return the text
of the toast.  The button Annuler of a toast runs this command too.
A step that goes back goes to `tadidy--redo-steps': `tadidy-redo'
does it again."
  (interactive)
  (let* ((step (pop tadidy--undo-steps))
         (text (if (not step)
                   "Rien à annuler"
                 (let ((why (tadidy--undo-step step)))
                   (unless why
                     (push (tadidy--undo-flip step) tadidy--redo-steps))
                   (tadidy--redraw)
                   (or why (concat "Annulé : " (plist-get step :label)))))))
    (tadidy--toast text)
    text))

(defun tadidy--undo-flip (step)
  "Return STEP with its texts :before and :after swapped.
The undo of the value does the verb of STEP again.  A grouped step
also gets its steps in the opposite order."
  (if-let* ((group (plist-get step :group)))
      (list :label (plist-get step :label) :group (reverse (mapcar #'tadidy--undo-flip group)))
    (list :label (plist-get step :label) :start (plist-get step :start) :end (plist-get step :end)
          :before (plist-get step :after) :after (plist-get step :before) :extra (plist-get step :extra))))

(defun tadidy--redo-clear ()
  "Empty `tadidy--redo-steps' and free the markers of its steps."
  (tadidy--free-steps tadidy--redo-steps)
  (setq tadidy--redo-steps nil))

(defun tadidy-redo ()
  "Do again the last verb that `tadidy-undo' undid.
The step goes back to `tadidy--undo-steps': the button Annuler of the
toast undoes it again.  A step with an :extra function (an archive, an
image of the library) also changed a file out of the entry: it is not
done again, and the toast says why.  When the entry changed since the
undo, nothing changes and the toast says why.  Without a step, the
toast says \"Rien à rétablir\".  Return the text of the toast."
  (interactive)
  (let* ((step (pop tadidy--redo-steps))
         (steps (or (plist-get step :group) (list step)))
         (why (cond ((not step) "Rien à rétablir")
                    ((seq-some (lambda (s) (plist-get s :extra)) steps)
                     (tadidy--free-steps (list step))
                     (format "Impossible de rétablir « %s » : l'action change aussi un fichier hors de l'entrée"
                             (plist-get step :label)))
                    ((tadidy--undo-step step t))))
         (text (or why (concat "Rétabli : " (plist-get step :label)))))
    (unless why
      (tadidy--undo-add (tadidy--undo-flip step))
      (tadidy--redraw))
    (tadidy--toast text (not why))
    text))

(defun tadidy--redraw (&optional force)
  "Draw the boards of Tadidy again: the game and the month.
FORCE non-nil makes new nodes for all the loaded days of the game."
  (dolist (buf (buffer-list))
    (with-current-buffer buf
      (cond ((derived-mode-p 'tadidy-mode) (tadidy--build force))
            ((and (derived-mode-p 'tadidy-month-mode) (fboundp 'tadidy-month-refresh))
             (tadidy-month-refresh))))))

;;;;; Date panel

(defconst tadidy--date-words
  '(("lundi" . "mon") ("lun" . "mon") ("mardi" . "tue") ("mar" . "tue")
    ("mercredi" . "wed") ("mer" . "wed") ("jeudi" . "thu") ("jeu" . "thu")
    ("vendredi" . "fri") ("ven" . "fri") ("samedi" . "sat") ("sam" . "sat")
    ("dimanche" . "sun") ("dim" . "sun") ("aujourd'hui" . ".") ("demain" . "+1d"))
  "French words of a date and the words of `org-read-date' for them.")

(defun tadidy--parse-date (text)
  "Return the date (MONTH DAY YEAR) of TEXT for `org-read-date', or nil.
TEXT is in the syntax of the prompt of `org-read-date', for example
\"+2d\", \"fri\" or \"2027-01-15\", and also takes the French day
names (\"ven\", \"lundi\"), \"demain\" and \"aujourd'hui\".  Nil means
that TEXT has no date."
  (let ((s (downcase (string-trim text))))
    (pcase-dolist (`(,fr . ,org) tadidy--date-words)
      (setq s (replace-regexp-in-string (concat "\\_<" (regexp-quote fr) "\\_>") org s t t)))
    ;; ponytail: org-read-date gives today for a text that it does not
    ;; know.  A date needs a digit, a sign, a dot or a day name.
    (when (string-match-p "[0-9.+-]\\|\\_<\\(?:mon\\|tue\\|wed\\|thu\\|fri\\|sat\\|sun\\)" s)
      (condition-case nil
          (pcase-let ((`(,_ ,_ ,_ ,day ,month ,year) (decode-time (org-read-date nil t s))))
            (list month day year))
        (error nil)))))

(defun tadidy--date-picks ()
  "Return the quick dates of the date panel: ((KEY LABEL DATE) ...)."
  (let* ((today (calendar-absolute-from-gregorian (calendar-current-date)))
         (monday (+ today (- 7 (mod (1- (calendar-day-of-week (calendar-gregorian-from-absolute today))) 7)))))
    (mapcar (pcase-lambda (`(,key ,label ,abs)) (list key label (calendar-gregorian-from-absolute abs)))
            `((today "Aujourd'hui" ,today) (tomorrow "Demain" ,(1+ today))
              (monday "Lundi prochain" ,monday) (week "Dans une semaine" ,(+ today 7))))))

(defun tadidy--ymd (date)
  "Return DATE (MONTH DAY YEAR) as (YEAR MONTH DAY), the dates of rary, or nil."
  (and date (list (nth 2 date) (car date) (nth 1 date))))

(defun tadidy--date-marks (month)
  "Return the days (YEAR MONTH DAY) of MONTH with an open entry.
MONTH is (YEAR MONTH).  The read uses the cache of the month view,
see `tadidy-month-entries'."
  ;; ponytail: the first read of a month costs about 30 ms a day for
  ;; 400 headings (0.2 s for a month of a real agenda), then the cache
  ;; answers.  Upgrade path: a deadline and a timer, as in
  ;; `tadidy-month--build'.
  (require 'tadidy-month)
  (pcase-let* ((`(,year ,month) month)
               (one (calendar-absolute-from-gregorian (list month 1 year))))
    (cl-loop for (abs . entries) in (tadidy-month-entries
                                     (number-sequence one (+ one (calendar-last-day-of-month month year) -1)))
             when (seq-some (lambda (e) (not (plist-get e :done))) entries)
             collect (tadidy--ymd (calendar-gregorian-from-absolute abs)))))

(defun tadidy--date-spec (title date pick text &optional error day month)
  "Return the spec of the date panel TITLE.
DATE is the date that the panel gives now, PICK the key of the quick
date or nil, TEXT the text of the field and ERROR its error or nil.
DAY is the selected day of the calendar, default DATE.  The calendar
shows MONTH (YEAR MONTH), default the month of DAY, and marks its days
with an open entry."
  (let* ((day (or day date))
         (today (calendar-current-date))
         (month (or month (take 2 (tadidy--ymd (or day today))))))
    (list :title title
          :width 440
          :sections
          `((:items ((:type chips :key pick :value ,pick
                      :options ,(mapcar (pcase-lambda (`(,key ,label ,_)) (list :value key :label label))
                                        (tadidy--date-picks)))
                     (:type calendar :key day :value ,(tadidy--ymd day)
                      :month ,month :today ,(tadidy--ymd today)
                      :first-day 1 :day-names ("L" "M" "M" "J" "V" "S" "D")
                      :month-names ,(mapcar #'capitalize tadidy--month-names)
                      :marks ,(tadidy--date-marks month))
                     (:type field :key text :label "Autre date" :value ,text
                      :placeholder "+2d, ven, 2027-01-15" :submit t
                      :detail ,(and date (concat "Date : " (tadidy--date-text date t)))
                      :error ,error))))
          :buttons '((:key back :label "Annuler")
                     (:key ok :label "Choisir" :hint "RET" :primary t))
          :focus (if (string-empty-p text) 'day 'text))))

(defun tadidy--read-date (title default callback &optional cancel)
  "Show a panel TITLE that reads a date, then call CALLBACK with it.
The date is (MONTH DAY YEAR).  The panel has quick dates (today,
tomorrow, next Monday, in a week), a calendar of the month and a
field with the syntax of `org-read-date': \"+2d\", \"ven\",
\"2027-01-15\".  A quick date, a day of the calendar or a text gives
the date: the calendar selects it, and the detail of the field shows
it, or an error.  A new month of the calendar gets its marks.  A
double click on a day chooses it at once.  DEFAULT
is the date when the user picks nothing.  CALLBACK runs in the current
buffer.  A cancel calls CANCEL with no argument, when it is non-nil."
  (let ((board (current-buffer))
        (pick nil)
        (day default))
    (cl-labels
        ((date-of (key) (nth 2 (assq key (tadidy--date-picks))))
         ;; Return (PICK TEXT DATE ERROR) for the VALUES of the panel.  A
         ;; new quick date or a new day clears the text; a text clears
         ;; the quick date.
         (state (values)
           (let ((text (or (alist-get 'text values) ""))
                 (new (alist-get 'pick values))
                 (cal (pcase (alist-get 'day values) (`(,y ,m ,d) (list m d y)))))
             (cond ((and new (not (eq new pick)))
                    (list new "" (date-of new) nil))
                   ((and cal (not (equal cal day)))
                    (list nil "" cal nil))
                   ((not (string-empty-p (string-trim text)))
                    (let ((date (tadidy--parse-date text)))
                      (list nil text date
                            (and (not date) "Date inconnue : essayez +2d, ven ou 2027-01-15"))))
                   (t (list new "" (or cal day) nil)))))
         (answer (action values)
           (pcase-let ((`(,new ,text ,date ,error) (state values)))
             (setq pick new
                   day (or date day))
             (pcase action
               ('change (rary-panel-update (tadidy--date-spec title date new text error day)))
               ;; The buttons of the calendar show another month: its marks.
               ('month (rary-panel-update (tadidy--date-spec title date new text error day
                                                             (alist-get 'day-month values))))
               ('ok (if error
                        (rary-show-panel (tadidy--date-spec title nil new text error day) #'answer)
                      (when (buffer-live-p board)
                        (with-current-buffer board
                          (funcall callback date)))))
               ((or 'back 'cancel)
                (when (and cancel (buffer-live-p board))
                  (with-current-buffer board
                    (funcall cancel))))))))
      (rary-show-panel (tadidy--date-spec title default nil "") #'answer))))

;;;;; Entry sheet

(defconst tadidy--durations '(15 30 60 120)
  "Durations of the chips Durée of the sheet, in minutes.")

(defconst tadidy--sheet-tiles 30
  "Maximum number of tiles of the section Dessin of the sheet.
Five rows of six tiles: the sheet fits a canvas of 1600 x 950 pixels
with no scroll.")

(defun tadidy--parse-hhmm (text)
  "Return the time of TEXT in minutes after midnight, nil, or `bad'.
TEXT is \"HH:MM\" or \"HHhMM\", for example \"9:30\" or \"14h05\".  An
empty TEXT gives nil: no time.  Another TEXT gives `bad'."
  (let ((text (string-trim (or text ""))))
    (cond ((string-empty-p text) nil)
          ((string-match "\\`\\([01]?[0-9]\\|2[0-3]\\)[:h]\\([0-5][0-9]\\)\\'" text)
           (+ (* 60 (string-to-number (match-string 1 text))) (string-to-number (match-string 2 text))))
          (t 'bad))))

(defun tadidy--marker-id (marker)
  "Return the ID of an item of the entry at MARKER, or nil."
  (seq-find (lambda (id) (equal marker (plist-get (tadidy--item id) :marker)))
            (hash-table-keys tadidy--nodes)))

(defun tadidy--sheet-values (item day)
  "Return the values of the sheet of ITEM on day index DAY, as an alist.
The keys are the keys of the items of the sheet, and `date'.  The
title, the place, the priority and the tags come from Org."
  (let ((start (plist-get item :start))
        (end (plist-get item :end))
        ;; The Org buffer does not have the buffer-local values of the board.
        (date (tadidy--k-date day)))
    (org-with-point-at (plist-get item :marker)
      `((title . ,(substring-no-properties (org-get-heading t t t t)))
        (date . ,date)
        (time . ,(if start (tadidy--hhmm start) ""))
        (duration . ,(if (and start end) (- end start) 'none))
        (location . ,(or (org-entry-get nil "LOCATION") ""))
        (priority . ,(or (org-element-property :priority (org-element-at-point)) 'none))
        (tags . ,(substring-no-properties (string-join (org-get-tags nil t) " ")))
        (drawing . current)
        (size . ,(car (assoc (or (plist-get item :scale) 1.0) tadidy--sizes)))
        (mark . ,(or (plist-get item :mark) 'none))))))

(defun tadidy--sheet-errors (values)
  "Return the errors of the sheet VALUES, an alist (KEY . TEXT), or nil."
  (let ((bad-tag (seq-find (lambda (tag) (not (string-match-p (concat "\\`" org-tag-re "\\'") tag)))
                           (split-string (alist-get 'tags values "")))))
    (delq nil
          (list (and (string-blank-p (alist-get 'title values "")) '(title . "Écrivez un titre"))
                (and (eq (tadidy--parse-hhmm (alist-get 'time values)) 'bad)
                     '(time . "Écrivez l'heure en HH:MM, par exemple 09:30, ou rien pour sans heure"))
                (and bad-tag
                     (cons 'tags (format "Étiquette invalide : %s. Lettres, chiffres, _ @ # %% seulement"
                                         bad-tag)))))))

(defun tadidy--sheet-writes (item old new)
  "Return a function that writes the changes of the sheet of ITEM in Org.
OLD and NEW are values of the sheet, see `tadidy--sheet-values'.  The
function runs at the heading of the entry, in its Org buffer.  Return
nil when nothing changed."
  (let* ((changed (lambda (key) (not (equal (alist-get key old) (alist-get key new)))))
         (start (tadidy--parse-hhmm (alist-get 'time new)))
         (duration (alist-get 'duration new))
         ;; An Org timestamp has no time range over midnight.
         (end (and start (numberp duration) (min (+ start duration) (1- (* 24 60)))))
         (date (and (funcall changed 'date) (alist-get 'date new)))
         (kind (plist-get item :kind))
         (writes nil))
    ;; The time first: a date range refuses it before any other change.
    (when (or date (funcall changed 'time) (and start (funcall changed 'duration)))
      (push (lambda () (tadidy--write-time kind start end date)) writes))
    (pcase-dolist (`(,key . ,fn)
                   `((title . org-edit-headline)
                     (priority . ,(lambda (p) (org-priority (if (eq p 'none) 'remove p))))
                     (tags . ,(lambda (tags) (org-set-tags (split-string tags))))
                     (location . ,(lambda (place) (tadidy--put-property "LOCATION" place)))
                     (drawing . ,(lambda (kind) (tadidy--put-image (and (not (eq kind 'default)) kind))))
                     (size . tadidy--put-scale)
                     (mark . ,(lambda (mark)
                                (tadidy--put-property "TADIDY_MARK" (and (not (eq mark 'none))
                                                                         (symbol-name mark)))))))
      (when (funcall changed key)
        (let ((value (alist-get key new)))
          (push (lambda () (funcall fn value)) writes))))
    (when writes
      (setq writes (nreverse writes))
      (lambda ()
        (dolist (write writes)
          (save-excursion (funcall write)))))))

(defun tadidy--sheet-drawings (item)
  "Return the tiles of the section Dessin of the sheet of ITEM.
The tiles are the drawing of now, the drawings of the kinds of the
creation panel, the images of `tadidy-image-library' and the default
drawing of the entry: `tadidy--sheet-tiles' at most."
  (let ((file (lambda (asset) (tadidy-asset-file asset (tadidy--dark-p)))))
    (seq-filter
     (lambda (o) (plist-get o :image))
     (append
      (list (list :value 'current :label "Actuel" :image (funcall file (tadidy-asset-for item))))
      (mapcar (lambda (k) (list :value k :label (car k) :image (funcall file (nth 1 k))))
              (append tadidy--kinds tadidy--habit-kinds))
      ;; ponytail: the first images of the library only; tadidy-images shows all.
      (mapcar (lambda (f) (list :value (list 'image f) :label (file-name-base f) :image f))
              (seq-take (tadidy--library-images)
                        (- tadidy--sheet-tiles 2 (length tadidy--kinds) (length tadidy--habit-kinds))))
      (list (list :value 'default :label "Par défaut"
                  :image (funcall file (tadidy-asset-for (append '(:image nil :asset-name nil) item)))))))))

(defun tadidy--sheet-save (id old new &optional done)
  "Write the changes of the sheet of item ID from OLD to NEW, in one undo step.
The toast says \"Fiche enregistrée : TITLE\".  Without a change,
nothing is written.  DONE non-nil also marks the entry as done, in
the same step: see `tadidy--done'.  A refusal of Org (a date range)
shows in a toast."
  (let* ((new `((title . ,(string-trim (alist-get 'title new)))
                (tags . ,(string-join (split-string (alist-get 'tags new)) " "))
                (location . ,(string-trim (alist-get 'location new)))
                ,@new))
         (write (tadidy--sheet-writes (tadidy--item id) old new)))
    (condition-case err
        (cond (done (tadidy--done id write))
              (write (tadidy--change id write (concat "Fiche enregistrée : " (alist-get 'title new)))))
      (user-error (tadidy--toast (error-message-string err))))))

(defun tadidy--sheet (id &optional focus values)
  "Show the sheet of the entry of item ID: a panel next to the item.
The sections are in two columns.  At the left: Titre, Quand (the
date, the field Heure and the button \"Changer la date…\"), Durée,
Lieu (the property LOCATION), Priorité and Étiquettes.  At the right:
Dessin (tiles of the drawings), Taille, Marque and the button \"Gérer
mes images…\".  An entry that Tadidy cannot move (see `tadidy--refusal') has
no field Heure and no Durée.  The buttons:
- Fait (for an open entry) writes the changes and marks it as done;
- Org brut opens the entry in the editor of rary, see `tadidy--show';
- Annuler (\\`<escape>') closes the sheet;
- Enregistrer (\\`RET') writes all the changes in one undo step, see
  `tadidy--sheet-save'.
A bad value (an empty title, a bad time or tag) shows an error under
its field, and nothing is written.  FOCUS is the key of the item with
the focus first, for example `drawing'.  VALUES are the values to
show, else the values of Org: see `tadidy--sheet-values'.  The date
panel and the image library replace the sheet for a moment: at their
close, the sheet shows again with the values of the user."
  (let* ((board (current-buffer))
         (item (tadidy--item id))
         (marker (plist-get item :marker))
         (old (tadidy--sheet-values item (tadidy--id-day id)))
         (values (copy-alist (or values old)))
         (refusal (tadidy--refusal item))
         (drawings (tadidy--sheet-drawings item))
         (tags (mapcar (lambda (tag) (substring-no-properties (car tag)))
                       (org-global-tags-completion-table)))
         (span (and (plist-get item :start) (plist-get item :end)
                    (- (plist-get item :end) (plist-get item :start)))))
    (cl-labels
        ((value (key) (alist-get key values))
         (spec (&optional errors focus)
           (let ((start (tadidy--parse-hhmm (value 'time)))
                 (drawing (value 'drawing)))
             (list
              :title (plist-get item :title)
              :subtitle (buffer-name (marker-buffer marker))
              :anchor id
              ;; Two columns: the sheet fits a canvas of 1600 x 950 with no scroll.
              :columns '(380 570)
              :sections
              `((:label "Titre"
                 :items ((:type field :key title :value ,(value 'title) :submit t
                          :error ,(alist-get 'title errors))))
                (:label "Quand"
                 :items ((:type text
                          :text ,(concat (tadidy--date-text (value 'date))
                                         (cond ((not (numberp start)) " · sans heure")
                                               ((numberp (value 'duration))
                                                (format " · %s-%s" (tadidy--hhmm start)
                                                        (tadidy--hhmm (min (+ start (value 'duration)) 1439))))
                                               (t (concat " · " (tadidy--hhmm start))))))
                         ,@(if refusal
                               `((:type text :face dim :text ,refusal))
                             `((:type field :key time :label "Heure" :value ,(value 'time)
                                :placeholder "HH:MM, vide : sans heure" :submit t
                                :error ,(alist-get 'time errors))
                               (:type buttons :buttons ((:key date :label "Changer la date…")))))))
                ,@(unless refusal
                    `((:label "Durée"
                       :items ((:type chips :key duration :value ,(value 'duration)
                                :options ,(append
                                           (mapcar (lambda (m) (list :value m :label (tadidy--duration-text m)))
                                                   (sort (seq-uniq (if span (cons span tadidy--durations)
                                                                     tadidy--durations))
                                                         #'<))
                                           '((:value none :label "Aucune"))))))))
                (:label "Lieu"
                 :items ((:type field :key location :value ,(value 'location) :submit t
                          :placeholder "Salle B, 12 rue du Port")))
                (:label "Priorité"
                 :items ((:type chips :key priority :value ,(value 'priority)
                          :options ((:value ?A :label "A") (:value ?B :label "B") (:value ?C :label "C")
                                    (:value none :label "Aucune")))))
                ;; ponytail: TAB completes the full text with one tag, not
                ;; the last word; a rary field has no completion by word.
                (:label "Étiquettes"
                 :items ((:type field :key tags :value ,(value 'tags) :submit t :completions ,tags
                          :placeholder "travail appel" :detail "Séparées par des espaces"
                          :error ,(alist-get 'tags errors))))
                (:label "Dessin" :column 2
                 :items ((:type chips :key drawing
                          :value ,(if (member drawing (mapcar (lambda (o) (plist-get o :value)) drawings))
                                      drawing
                                    'current)
                          :options ,drawings)))
                (:label "Taille" :column 2
                 :items ((:type chips :key size :value ,(value 'size)
                          :options ,(mapcar (pcase-lambda (`(,v ,label)) (list :value v :label label))
                                            tadidy--sizes))))
                (:label "Marque" :column 2
                 :items ((:type chips :key mark :value ,(value 'mark)
                          :options ,(append (mapcar (pcase-lambda (`(,v ,label ,color))
                                                      (list :value v :label label
                                                            :color (format "#%06x" color)))
                                                    tadidy--marks)
                                            '((:value none :label "Aucune"))))))
                (:column 2
                 :items ((:type buttons :buttons ((:key images :label "Gérer mes images…"))))))
              :buttons `(,@(unless (plist-get item :done) '((:key done :label "Fait")))
                         (:key raw :label "Org brut")
                         (:key back :label "Annuler" :hint "Échap")
                         (:key save :label "Enregistrer" :hint "RET" :primary t))
              :focus focus)))
         ;; Call FN with the ID of the entry now in the board: the
         ;; scene can change under the panel.
         (again (fn)
           (when (buffer-live-p board)
             (with-current-buffer board
               (if-let* ((now (if (equal marker (plist-get (tadidy--item id) :marker))
                                  id
                                (tadidy--marker-id marker))))
                   (funcall fn now)
                 (tadidy--toast "L'entrée n'est plus dans la vue : rien ne change")))))
         (reopen (focus)
           (again (lambda (now) (tadidy--sheet now focus values))))
         (answer (action new)
           (dolist (v new)
             (setf (alist-get (car v) values) (cdr v)))
           (pcase action
             ('change (rary-panel-update (spec)))
             ('date (tadidy--read-date (format "Date de « %s »" (plist-get item :title)) (value 'date)
                                       (lambda (date)
                                         (setf (alist-get 'date values) date)
                                         (reopen (and (not refusal) 'time)))
                                       (lambda () (reopen (and (not refusal) 'time)))))
             ('images (tadidy-images (lambda () (reopen 'drawing))))
             ('raw (again #'tadidy--show))
             ((or 'save 'done)
              (if-let* ((errors (tadidy--sheet-errors values)))
                  (rary-show-panel (spec errors (caar errors)) #'answer)
                (again (lambda (now) (tadidy--sheet-save now old values (eq action 'done)))))))))
      (rary-show-panel (spec nil focus) #'answer)
      (tadidy--tour-step 'open))))
;;;;; Guided tour

(defconst tadidy--tour-steps
  '((walk "Visite 1/4 : tenez %s ou %s pour marcher" nil tadidy-left tadidy-right)
    (open "Visite 2/4 : %s ouvre l'entrée%s"
          "\\<org-agenda-mode-map>\\[org-agenda-switch-to]" rary-activate)
    (done "Visite 3/4 : %s%s marque l'entrée comme faite" "\\<org-mode-map>\\[org-todo]" tadidy-done)
    (drag "Visite 4/4 : glissez pour replanifier%s" "\\<org-mode-map>\\[org-schedule]"))
  "Steps of the guided tour: (GESTURE FORMAT ORG COMMAND...).
The toast of a step is FORMAT with the keys of the COMMANDs, then the
Org key of ORG, a spec for `substitute-command-keys' (see
`tadidy--tour-org').  The step ends when the user makes GESTURE: see
`tadidy--tour-step'.")

(defun tadidy--tour-org (org short)
  "Return the text of the Org key of ORG for a toast of the tour.
SHORT is the key of Tadidy for the same verb.  The same key as SHORT
gives \", comme dans l'agenda d'Org\", another key \" (Org : KEY)\".
A toast holds about 60 characters: keep the steps short."
  (let ((key (tadidy--keys org)))
    (if (equal key short) ", comme dans l'agenda d'Org" (format " (Org : %s)" key))))

(defconst tadidy--tour-pause 1.5
  "Seconds between the end of a step of the tour and the next step.
The toast of the verb of the gesture shows in this time.")

(defun tadidy-tour ()
  "Show the guided tour of the game, in four toasts.
Walk with the arrows, open an entry, mark it as done, drag an entry.
Each step ends when you make its gesture.  \\`<escape>' or the button
Passer of the toast ends the tour for good: see `tadidy-tour-done'.
The first start of `tadidy' shows the tour; the help panel shows it
again."
  (interactive)
  (setq tadidy--tour (copy-sequence tadidy--tour-steps))
  (tadidy--tour-show))

(defun tadidy--tour-show ()
  "Show the toast of the current step of the tour, with the button Passer."
  (pcase (car tadidy--tour)
    (`(,_ ,text ,org . ,commands)
     (let ((keys (mapcar #'tadidy--key commands)))
       (tadidy--show-toast (apply #'format text (append keys (and org (list (tadidy--tour-org org (car keys))))))
                           (list :action "Passer" :callback #'tadidy-tour-skip :timeout nil))))))

(defun tadidy--tour-step (gesture)
  "End the current step of the tour when GESTURE is its gesture.
GESTURE is `walk', `open', `done' or `drag'.  The next step shows after
`tadidy--tour-pause' seconds.  After the last step, the tour ends."
  (when (eq gesture (car (car tadidy--tour)))
    (pop tadidy--tour)
    (run-with-timer tadidy--tour-pause nil #'tadidy--tour-next (current-buffer))))

(defun tadidy--tour-next (buf)
  "Show the next step of the tour in the game BUF, or end the tour."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      (if tadidy--tour
          (tadidy--tour-show)
        (tadidy--tour-end)))))

(defun tadidy--tour-end ()
  "End the tour for good: set and save `tadidy-tour-done'."
  (setq tadidy--tour nil)
  (tadidy--save-option 'tadidy-tour-done t)
  (tadidy--toast (format "Visite terminée : %s montre toutes les touches" (tadidy--key 'tadidy-help))))

(defun tadidy-tour-skip ()
  "End the guided tour for good.  `tadidy-tour' shows it again."
  (interactive)
  (when tadidy--tour
    (tadidy--tour-end)))

(defun tadidy-escape ()
  "End the guided tour when it shows, else leave the place, else unselect all.
In the mode Construire of the palace, end the order of the path, else
disarm the tile, else end the mode: see `tadidy--build-escape'.  See
`tadidy-leave' and `rary-select-none'."
  (interactive)
  (cond (tadidy--tour (tadidy-tour-skip))
        ((tadidy--building-p) (tadidy--build-escape))
        (tadidy--places (tadidy-leave))
        (t (call-interactively #'rary-select-none))))

;;;;; Celebration

(defcustom tadidy-sound nil
  "Non-nil means a short sound when an entry becomes done.
Tadidy plays the sound \"complete\" of freedesktop with paplay or
pw-play when they exist, else it rings the bell of Emacs."
  :type 'boolean)

(defconst tadidy--sound-file "/usr/share/sounds/freedesktop/stereo/complete.oga"
  "Sound file of `tadidy-sound'.")

(defconst tadidy--burst-count 20 "Number of particles of the burst of a done entry.")

(defconst tadidy--burst-gravity 1500.0 "Gravity of the particles in world units per second squared.")

(defvar-local tadidy--burst nil
  "Particles of the burst: vectors [ID X Y VX VY AGE LIFE SIZE DRAG].
X, Y is the bottom center, AGE and LIFE are in seconds, DRAG is a
part of the speed per second.")
(defvar-local tadidy--burst-clock nil "Time of the last frame of the burst, or nil.")
(defvar-local tadidy--fx-count 0 "Count of the particles, for their IDs.")

(defun tadidy--sound ()
  "Play the short sound of a done entry when `tadidy-sound' is non-nil."
  (when tadidy-sound
    (if-let* ((player (and (file-readable-p tadidy--sound-file)
                           (or (executable-find "paplay") (executable-find "pw-play")))))
        (start-process "tadidy-sound" nil player tadidy--sound-file)
      (ding t))))

(defconst tadidy--bursts
  '((nil 20 1.2 380 360 0.8 0.3 (fx-star fx-star fx-star fx-star fx-star fx-star
                                 fx-confetti-0 fx-confetti-1 fx-confetti-2))
    (small 8 1.4 180 140 0.5 0.2 (fx-sparkle fx-star))
    (firework 26 3.2 220 200 0.9 0.3 (fx-star fx-sparkle fx-confetti-0 fx-star fx-sparkle
                                      fx-confetti-1 fx-confetti-2)))
  "Kinds of bursts: (KIND COUNT SPREAD SPEED SPEED+ LIFE LIFE+ IMAGES).
COUNT particles go in a fan of SPREAD radians around the top, at a
speed from SPEED to SPEED + SPEED+ units per second, and live LIFE to
LIFE + LIFE+ seconds.  The particle N has the image N of the cycle
IMAGES.  A star or a sparkle is 16 units and slows down a little, a
confetto is 11 units and slows down more.")

(defconst tadidy--banner-time 4.0 "Time in seconds of the banner of an accomplished day.")

(defvar-local tadidy--salvos nil
  "Salvos of fireworks to come: a list of (DELAY X Y), DELAY in seconds.")
(defvar-local tadidy--banner nil
  "The banner of an accomplished day: its age in seconds, or nil.")

(defvar rary--anims)

(defun tadidy--burst-run ()
  "Start the animation `tadidy-burst' when it does not run."
  ;; ponytail: rary has no public call that tells if an animation runs;
  ;; a new `rary-run-animation' stops the old one, and its stop deletes
  ;; the particles.  Use a public call when rary has one.
  (unless (assoc 'tadidy-burst rary--anims)
    (setq tadidy--burst-clock nil)
    (rary-run-animation 'tadidy-burst #'tadidy--burst-frame)))

(defun tadidy--celebrate (x y &optional kind)
  "Throw a burst of particles from the world point X, Y.
KIND is nil (the confetti and the stars of a done entry), `small' (a
few sparkles from a victory) or `firework' (a salvo in all
directions).  See `tadidy--bursts'.  The particles fly, fall back and
go away.  The animation `tadidy-burst' of `rary-run-animation' moves
them."
  (tadidy--spawn x y kind)
  (tadidy--burst-run))

(defun tadidy--spawn (x y kind)
  "Add the particles of a burst of KIND at the world point X, Y.
See `tadidy--celebrate'."
  (pcase-let ((dark (tadidy--dark-p))
              (rand (tadidy--random (+ (round x) tadidy--fx-count)))
              (`(,count ,spread ,speed ,more ,life ,longer ,images) (alist-get kind tadidy--bursts))
              (nodes nil))
    (dotimes (i count)
      (let* ((image (nth (% i (length images)) images))
             (star (memq image '(fx-star fx-sparkle)))
             (size (if star (if (eq kind 'small) 12.0 16.0) 11.0))
             (angle (+ (* -0.5 float-pi) (* spread (- (funcall rand) 0.5))))
             (v (+ speed (* more (funcall rand))))
             (p (vector (format "fx-%d" (cl-incf tadidy--fx-count)) x y
                        (* v (cos angle)) (* v (sin angle)) 0.0
                        (+ life (* longer (funcall rand))) size (if star 0.8 2.4))))
        (push p tadidy--burst)
        (push (list :id (aref p 0) :kind 'image :x (- x (/ size 2)) :y (- y size) :w size :h size
                    :title "" :image (tadidy-asset-file image dark))
              nodes)))
    (let ((rary-inhibit-change-hooks t)
          (rary-fx nil))
      (rary-add-nodes (nreverse nodes)))))

(defun tadidy--day-accomplished (k)
  "Celebrate day K, where all the entries are now done.
Three salvos of fireworks in 2 seconds above the day, in the part of
the view that shows it, and a banner \"Journée accomplie\" for
`tadidy--banner-time' seconds.  The gold light of the sky and the
star of the HUD stay: see `tadidy-scene' and `tadidy--set-hud'."
  (let* ((w (tadidy--day-width))
         (view (tadidy--view-box))
         (a (if view (max (nth 0 view) (* k w)) (* k w)))
         (b (if view (min (nth 2 view) (* (1+ k) w)) (* (1+ k) w)))
         (a (if (< a b) a (* k w)))
         (b (if (< a b) b (* (1+ k) w))))
    (tadidy--fireworks a b "Journée accomplie")
    (tadidy--set-hud)
    ;; The toast takes the place of the toast of the last verb: it keeps its button.
    (tadidy--toast "Journée accomplie : toutes les entrées du jour sont faites"
                   (and tadidy--undo-steps t))))

(defun tadidy--fireworks (a b text &optional part)
  "Fire three salvos of fireworks from A to B in x, and show the banner TEXT.
The salvos go off in 2 seconds, at the PART of the height of the view
\(default 0.3).  The banner « ★ TEXT ★ » stays `tadidy--banner-time'
seconds above them.  See `tadidy--burst-frame'."
  (let* ((view (tadidy--view-box))
         (y (if view (+ (nth 1 view) (* (or part 0.3) (- (nth 3 view) (nth 1 view)))) -420.0))
         (xc (/ (+ a b) 2.0))
         (rary-inhibit-change-hooks t)
         (rary-fx nil))
    (setq tadidy--salvos (list (list 0.0 (+ a (* 0.3 (- b a))) y)
                               (list 0.7 (+ a (* 0.72 (- b a))) (- y 50))
                               (list 1.4 xc (- y 90)))
          tadidy--banner 0.0)
    (when (rary-node "banner")
      (rary-delete-node "banner"))
    (rary-add-node :id "banner" :kind 'caption :x (- xc 300) :y (- y 170) :w 600 :h 60 :title ""
                   :format 'tadidy-markup
                   :text (format "<span size=\"20pt\" weight=\"bold\" foreground=\"#%06x\" background=\"#%06x\"> ★ %s ★ </span>"
                                 (tadidy--color :ink) (tadidy--color :gold) (tadidy--escape text)))
    (rary-fade-node "banner" 0.0 1.0 0.3)
    (tadidy--burst-run)))

(defun tadidy--burst-frame (now)
  "Move the particles of the bursts at time NOW.
This is the animation `tadidy-burst'.  It also fires the salvos of
`tadidy--salvos' at their time, and fades out and deletes the banner
of an accomplished day.  NOW 1.0e+INF is a step of 1/60 second
without a screen.  NOW nil deletes all the particles and the banner.
A particle fades in its last 0.25 seconds, then goes away.  Return
non-nil while particles, salvos or the banner stay."
  (let ((rary-inhibit-change-hooks t)
        (rary-fx nil))
    (if (not now)
        (progn (dolist (p tadidy--burst)
                 (when (rary-node (aref p 0))
                   (rary-delete-node (aref p 0))))
               (when (rary-node "banner")
                 (rary-delete-node "banner"))
               (setq tadidy--burst nil
                     tadidy--salvos nil
                     tadidy--banner nil))
      (let ((dt (cond ((= now 1.0e+INF) (/ 1.0 60))
                      (tadidy--burst-clock (min 0.05 (- now tadidy--burst-clock)))
                      (t 0.0))))
        (unless (= now 1.0e+INF)
          (setq tadidy--burst-clock now))
        (setq tadidy--burst
              (seq-filter
               (lambda (p)
                 (let ((age (+ (aref p 5) dt))
                       (k (max 0.0 (- 1 (* (aref p 8) dt)))))
                   (if (>= age (aref p 6))
                       (progn (rary-delete-node (aref p 0)) nil)
                     (when (and (< (aref p 5) (- (aref p 6) 0.25)) (>= age (- (aref p 6) 0.25)))
                       (rary-fade-node (aref p 0) 1.0 0.0 0.25))
                     (aset p 3 (* k (aref p 3)))
                     (aset p 4 (+ (* k (aref p 4)) (* tadidy--burst-gravity dt)))
                     (aset p 1 (+ (aref p 1) (* (aref p 3) dt)))
                     (aset p 2 (+ (aref p 2) (* (aref p 4) dt)))
                     (aset p 5 age)
                     (rary-move-node (aref p 0) (- (aref p 1) (/ (aref p 7) 2)) (- (aref p 2) (aref p 7)))
                     t)))
               tadidy--burst))
        ;; The salvos: the burst of a salvo moves from the next frame.
        (let ((due nil))
          (setq tadidy--salvos
                (seq-remove (lambda (s)
                              (setcar s (- (car s) dt))
                              (and (<= (car s) 0) (push s due)))
                            tadidy--salvos))
          (pcase-dolist (`(,_ ,x ,y) (nreverse due))
            (tadidy--spawn x y 'firework)))
        (when tadidy--banner
          (let ((age (+ tadidy--banner dt)))
            (cond ((>= age tadidy--banner-time)
                   (when (rary-node "banner")
                     (rary-delete-node "banner"))
                   (setq age nil))
                  ((and (< tadidy--banner (- tadidy--banner-time 0.4))
                        (>= age (- tadidy--banner-time 0.4))
                        (rary-node "banner"))
                   (rary-fade-node "banner" 1.0 0.0 0.4)))
            (setq tadidy--banner age)))))
    (or tadidy--burst tadidy--salvos tadidy--banner)))

(defun tadidy--hop ()
  "Make the player do a small hop of joy when it stands still on a surface."
  (let ((b tadidy--body))
    (when (and b (not tadidy--week) (eq (tadidy-motion-state-mode b) 'ground)
               (tadidy-motion-rest-p b))
      (setq b (tadidy-motion-state-copy b))
      (setf (tadidy-motion-state-vy b) (- (sqrt (* 2 tadidy-motion-gravity 70)))
            (tadidy-motion-state-from b) (tadidy-motion-state-surface b)
            (tadidy-motion-state-surface b) nil
            (tadidy-motion-state-mode b) 'air)
      (cl-incf (tadidy-motion-state-jumps b))
      (setq tadidy--body b)
      (tadidy--motion-start))))

;;;;; Toolbar, side views and help

(defconst tadidy--toolbar-buttons
  '((undo tb-undo tadidy-undo nil nil)
    (redo tb-redo tadidy-redo nil nil)
    nil
    (goto tb-calendar tadidy-goto-date "Aller à un jour"
          "\\<org-agenda-mode-map>\\[org-agenda-goto-date] dans l'agenda")
    (prev tb-prev tadidy-previous-day "Jour précédent"
          "\\<org-agenda-mode-map>\\[org-agenda-earlier] dans l'agenda")
    (today tb-today tadidy-today "Aujourd'hui"
           "\\<org-agenda-mode-map>\\[org-agenda-goto-today] dans l'agenda")
    (next tb-next tadidy-next-day "Jour suivant"
          "\\<org-agenda-mode-map>\\[org-agenda-later] dans l'agenda")
    nil
    (week tb-week tadidy-week "Semaine" "\\<org-agenda-mode-map>\\[org-agenda-week-view] dans l'agenda")
    (month tb-map tadidy-month-open-from-road "Mois"
           "\\<org-agenda-mode-map>\\[org-agenda-month-view] dans l'agenda")
    nil
    (agenda tb-agenda tadidy-agenda "Agenda du jour" "\\[org-agenda] a")
    (outline tb-outline tadidy-outline "Plan des fichiers" "\\<org-mode-map>\\[org-shifttab]")
    (capture tb-capture tadidy-create "Créer" "\\[org-capture]")
    (review tb-review tadidy-ritual "Rituel du jour" nil)
    (quests tb-quests tadidy-quests "Quêtes" nil)
    nil
    (progress icon-done tadidy-review nil nil)
    (help tb-help tadidy-help "Aide" nil))
  "Buttons of the toolbar: (KEY ICON COMMAND LABEL ORG), nil for a separator.
The tip is LABEL, the key of COMMAND and the Org key ORG, a string
for `substitute-command-keys'.  The button `capture' shows the panel
« Créer » (see `tadidy-create'), the button `quests' the panel
« Quêtes » (see `tadidy-quests').  The buttons `progress', `undo' and
`redo' have their own tip, see `tadidy--update-toolbar'.")

(defconst tadidy--palace-buttons
  '((build tb-build tadidy-build "Construire")
    (thread tb-thread tadidy-thread "Fil rouge"))
  "Buttons of the toolbar in the palace: (KEY ICON COMMAND LABEL).
They come after the buttons of `tadidy--toolbar-buttons'.  The button
is on while its mode is on.")

(defvar-local tadidy--toolbar-static nil
  "Buttons of the toolbar with their tips, without the progress.")
(defvar-local tadidy--toolbar-shown nil "The last buttons sent to `rary-set-toolbar'.")

(defun tadidy--keys (text)
  "Return TEXT with its key specs as keys, as `substitute-command-keys' does.
The value has no faces and keeps the straight quotes of French text."
  (let ((text-quoting-style 'straight))
    (substitute-command-keys text t)))

(defun tadidy--tip (label command org)
  "Return the tip of a button: LABEL, the key of COMMAND, and the Org key ORG.
COMMAND and ORG can be nil.  See `tadidy--org-hint' for ORG."
  (concat label
          (when-let* ((key (and command (tadidy--key command)))) (format " (%s)" key))
          (and org (concat " · Dans Org : " (tadidy--org-hint org)))))

(defun tadidy--toolbar-make ()
  "Set `tadidy--toolbar-static' from `tadidy--toolbar-buttons' and the theme."
  (let ((dark (tadidy--dark-p)))
    (setq tadidy--toolbar-static
          (mapcar (pcase-lambda (`(,key ,icon ,command ,label ,org))
                    (and key (list :key key :icon (tadidy-asset-file icon dark)
                                   :tip (and label (tadidy--tip label command org)))))
                  tadidy--toolbar-buttons)
          tadidy--toolbar-shown nil)))

(defun tadidy--progress ()
  "Return (DONE . TOTAL) of the day of the player.
In the week view, it is the selected day."
  (let ((day (gethash (if tadidy--week tadidy--week-day tadidy--day) tadidy--days)))
    (cons (or (plist-get day :done) 0) (or (plist-get day :total) 0))))

(defun tadidy--update-toolbar ()
  "Show the toolbar with the progress of the day and the state of the week button.
The tips of the buttons Annuler and Rétablir give the label of their
step, and the buttons are gray without a step: see `tadidy-undo' and
`tadidy-redo'.  In the palace, the buttons of
`tadidy--palace-buttons' come at the end.  While the Org clock runs,
the time chip is at the left of the progress: see
`tadidy--chrono-chip'.  Send it only when it changed.  A change of the
progress moves the ring from the old value to the new one: see
`tadidy--ring-to'."
  (unless tadidy--toolbar-static
    (tadidy--toolbar-make))
  (pcase-let* ((`(,done . ,total) (tadidy--progress))
               (buttons (mapcar (lambda (b)
                                  (pcase (plist-get b :key)
                                    ('progress
                                     (append b (if (> total 0)
                                                   (list :progress (/ done (float total))
                                                         :badge (format "%d/%d" done total)
                                                         :tip (format "Faits du jour : %d sur %d. Clic : revue du jour"
                                                                      done total))
                                                 (list :tip "Rien de prévu ce jour"))))
                                    ('week (append b (and tadidy--week (list :state 'on))))
                                    ((and (or 'undo 'redo) key)
                                     (let ((step (car (if (eq key 'undo) tadidy--undo-steps tadidy--redo-steps)))
                                           (verb (if (eq key 'undo) "Annuler" "Rétablir")))
                                       (plist-put (plist-put (copy-sequence b) :state (if step 'normal 'off))
                                                  :tip (if step
                                                           (tadidy--tip (concat verb " : " (plist-get step :label))
                                                                        (if (eq key 'undo) 'tadidy-undo 'tadidy-redo) nil)
                                                         (concat "Rien à " (downcase verb))))))
                                    (_ b)))
                                tadidy--toolbar-static))
               (chip (tadidy--chrono-chip))
               (buttons (if chip
                            (mapcan (lambda (b) (if (eq (plist-get b :key) 'progress) (list chip b) (list b)))
                                    buttons)
                          buttons))
               (buttons (if (not (tadidy--in-palace-p))
                            buttons
                          (append buttons
                                  (cons nil (mapcar (pcase-lambda (`(,key ,icon ,command ,label))
                                                      (list :key key :icon (tadidy-asset-file icon (tadidy--dark-p))
                                                            :tip (tadidy--tip label command nil)
                                                            :state (if (if (eq key 'build) tadidy--build-mode (tadidy--thread-p))
                                                                       'on 'normal)))
                                                    tadidy--palace-buttons))))))
    (unless (equal buttons tadidy--toolbar-shown)
      (let* ((ring (lambda (bs) (plist-get (seq-find (lambda (b) (eq (plist-get b :key) 'progress)) bs)
                                           :progress)))
             (from (and tadidy--toolbar-shown (funcall ring (cadr (rary-toolbar)))))
             (to (funcall ring buttons)))
        (setq tadidy--toolbar-shown buttons)
        (if (and from to (/= from to))
            (progn
              (rary-set-toolbar 'top-right (mapcar (lambda (b) (if (eq (plist-get b :key) 'progress)
                                                                   (plist-put (copy-sequence b) :progress from)
                                                                 b))
                                                   buttons))
              (tadidy--ring-to from to))
          (rary-stop-animation 'tadidy-ring)
          (rary-set-toolbar 'top-right buttons))))))

(defconst tadidy--ring-time 0.4 "Time in seconds of a change of the progress ring.")

(defun tadidy--ring-to (from to)
  "Move the progress ring of the toolbar from FROM to TO, with an ease-out.
This is the animation `tadidy-ring', of `tadidy--ring-time' seconds."
  (let ((start nil))
    (rary-run-animation
     'tadidy-ring
     (lambda (now)
       (when now
         (let ((u (if (= now 1.0e+INF)
                      1.0
                    (min 1.0 (/ (- now (or start (setq start now))) tadidy--ring-time)))))
           (rary-update-toolbar-button 'progress :progress (+ from (* (- to from) (- 1 (expt (- 1 u) 3)))))
           (< u 1.0)))))))

(defun tadidy--toolbar-click (key)
  "Run the command of the toolbar button KEY.  This is in `rary-toolbar-functions'.
In the week view, the command of the week view runs, as for its key."
  (when-let* ((command (nth 2 (assq key (append tadidy--toolbar-buttons tadidy--palace-buttons
                                                '((chrono tb-clock tadidy-clock-goto)))))))
    (call-interactively (or (command-remapping command) command))))

(defun tadidy--side-window (buffer)
  "Show BUFFER in a window at the right of the frame and select it."
  (select-window (display-buffer buffer '((display-buffer-in-side-window)
                                          (side . right) (window-width . 0.33)))))

(defun tadidy-agenda ()
  "Show the Org agenda of the day of the game in a window beside the game.
This is the agenda of Org, with all its keys."
  (interactive)
  (let ((board (current-buffer))
        (org-agenda-window-setup 'other-window)
        (org-agenda-files (tadidy--files)))
    (org-agenda-list nil (calendar-absolute-from-gregorian (tadidy--focus-date)) 'day)
    (when (buffer-live-p board)
      (with-current-buffer board
        (unless tadidy--week
          (tadidy--camera))))
    (message "Dans Org : %s" (substitute-command-keys "\\[org-agenda] a"))))

(defconst tadidy--outline-buffer "*Tadidy plan*" "Name of the buffer of `tadidy-outline'.")

(defun tadidy--outline-visit (button)
  "Show the heading of the outline BUTTON in its Org buffer."
  (let ((m (button-get button 'tadidy-marker)))
    (pop-to-buffer (marker-buffer m))
    (goto-char m)
    (org-fold-show-context)
    (org-fold-show-entry)))

(defun tadidy-outline ()
  "Show the headings of level 1 and 2 of the agenda files beside the game.
RET or a click on a heading shows it in its Org buffer.  In Org,
`org-shifttab' shows the outline of a file."
  (interactive)
  (let ((buf (get-buffer-create tadidy--outline-buffer))
        (files (tadidy--files)))
    (with-current-buffer buf
      (let ((inhibit-read-only t))
        (erase-buffer)
        (special-mode)
        (use-local-map (make-composed-keymap button-buffer-map special-mode-map))
        (insert (propertize "Plan des fichiers d'agenda\n" 'face 'bold)
                (tadidy--keys
                 "RET ouvre le titre. Dans Org, \\<org-mode-map>\\[org-shifttab] montre le plan d'un fichier.\n"))
        (dolist (file files)
          (insert "\n" (propertize (file-name-nondirectory file) 'face 'org-document-title) "\n")
          (with-current-buffer (org-get-agenda-file-buffer file)
            (org-with-wide-buffer
             (goto-char (point-min))
             (while (re-search-forward "^\\*\\{1,2\\} " nil t)
               (let ((level (org-current-level))
                     (title (org-link-display-format (org-get-heading t nil t t)))
                     (m (copy-marker (line-beginning-position))))
                 (with-current-buffer buf
                   (insert (make-string (* 2 level) ?\s))
                   (insert-text-button title 'tadidy-marker m 'action #'tadidy--outline-visit
                                       'follow-link t 'face (if (= level 1) 'org-level-1 'org-level-2))
                   (insert "\n")))))))
        (goto-char (point-min))
        (forward-button 1 nil nil t)))
    (tadidy--side-window buf)
    (message "Dans Org : %s montre le plan d'un fichier"
             (tadidy--keys "\\<org-mode-map>\\[org-shifttab]"))))

(defconst tadidy--help-rows
  '(("Se déplacer")
    (tadidy-left tadidy-right "courir")
    (tadidy-jump nil "sauter (tenir : plus haut)")
    (tadidy-up tadidy-down "monter, descendre")
    (tadidy-next tadidy-previous "objet suivant, précédent")
    ("Agir sur l'entrée")
    (rary-activate nil "ouvrir la fiche" (tadidy-priority tadidy-tags))
    (tadidy-open-entry nil "ouvrir en Org brut")
    (tadidy-done nil "marquer fait, rouvrir")
    (tadidy-reschedule nil "replanifier")
    (tadidy-deadline nil "échéance")
    (tadidy-capture nil "nouvelle entrée")
    (tadidy-delete nil "supprimer")
    (tadidy-archive nil "archiver")
    (tadidy-open-link nil "ouvrir le lien")
    (tadidy-undo nil "annuler la dernière action" "\\<org-mode-map>\\[undo]")
    (tadidy-redo nil "rétablir l'action annulée")
    (tadidy-smaller tadidy-larger "plus petit, plus grand" "\\<org-mode-map>\\[org-set-property]")
    (tadidy-mark nil "marque suivante" "\\<org-mode-map>\\[org-set-property]")
    ("glisser" nil "replanifier ; semaine, mois : autre jour" "\\<org-mode-map>\\[org-schedule]")
    ("bande" nil "glisser son bout droit : heure de fin" "\\<org-mode-map>\\[org-schedule]")
    ("poignée" nil "changer la taille")
    ("clic droit" nil "menu de l'entrée ou du jour")
    ("fiche" nil "Gérer mes images… (M-x tadidy-images)")
    ("Voir")
    (tadidy-previous-day tadidy-next-day "jour précédent, suivant")
    (tadidy-today tadidy-goto-date "aujourd'hui, aller à une date")
    (tadidy-zoom-in tadidy-zoom-out "zoom (molette : au pointeur)")
    (tadidy-zoom-reset quit-window "zoom de départ, quitter")
    (tadidy-week tadidy-month-open-from-road "semaine, mois")
    (tadidy-refresh nil "relire Org")
    (tadidy-agenda tadidy-outline "agenda du jour, plan des fichiers" "\\[org-agenda] a")
    ("anneau, bande rouge" nil "survol du jour, conflit d'horaires")
    (tadidy-search tadidy-names "chercher, noms (Alt tenu : les montrer)")
    ("Planifier")
    (tadidy-create nil "créer : tâche, projet, article, palais")
    (tadidy-ritual nil "rituel du matin ou du soir")
    (tadidy-sweep nil "grand ménage du retard")
    ("nuage du ciel" nil "glisser sur la route : planifier" "\\<org-mode-map>\\[org-schedule]")
    ("vers le ciel" nil "glisser : retirer les dates" "C-u \\<org-mode-map>\\[org-schedule]")
    ("Salles secrètes")
    (tadidy-down tadidy-escape "entrer (porte : ↑), sortir")
    ("clic droit" nil "créer une salle ; palais : objet, décor" "TADIDY_ROOM")
    (tadidy-capture nil "créer" "M-x org-insert-subheading")
    (tadidy-move-up tadidy-move-down "étage, objet : monter, descendre")
    (tadidy-refile nil "palais : objet vers une autre pièce")
    (tadidy-ctrl-c-ctrl-c nil "atelier : cocher la case")
    ("glisser" nil "étage, objet : placer ; maison : état" "\\<org-mode-map>\\[org-todo]")
    ("passage secret" nil "s'en approcher le révèle" "TADIDY_SECRET")
    ("Palais de mémoire")
    (tadidy-build nil "construire : objets, catégories, largeur")
    (tadidy-thread tadidy-preview "fil rouge ; monde : aperçu d'un objet")
    (tadidy-ritual tadidy-walk "réviser, promenade libre")
    ("double clic" nil "objet : son souvenir (RET aussi)"))
  "Rows of `tadidy-help': (COMMAND COMMAND2 TEXT ORG), or (TITLE).
COMMAND and COMMAND2 give the keys in `tadidy-mode-map'.  COMMAND can
be a string, the name of a gesture of the mouse; nil is \"souris\".
ORG is a string for `substitute-command-keys': the key in Org.  ORG
nil, or a list of commands, gives the Org keys of `tadidy--org-keys'
for COMMAND and COMMAND2, or for these commands.  Keep TEXT and ORG
short: the row is one line of the help panel.  The panel fits a canvas
of 1600 x 1000 with no scroll.")

(defun tadidy--help-row (row map)
  "Return (KEYS TEXT CONFLICTS) for the help ROW, with the keys of MAP.
ROW is as in `tadidy--help-rows'.  KEYS is the text of the key cap.
TEXT ends with the Org keys that work in the board too.  CONFLICTS is
the text of the Org keys that a key of Tadidy takes, or nil."
  (pcase-let* ((`(,a ,b ,text ,org) row)
               (own (delq nil (list (cond ((stringp a) a) ((null a) "souris") (t (tadidy--key a map)))
                                    (and b (tadidy--key b map)))))
               (`(,set . ,conflicts) (and (not (stringp org))
                                          (tadidy--org-keys-of (or org (list a b)))))
               ;; Without a key of Tadidy, the first Org key of each command.
               (cap (or own (delq nil (mapcar (lambda (c) (car (car (tadidy--org-keys-of (list c)))))
                                              (list a b)))))
               ;; ponytail: two Org keys at most, for one line of 440 pixels.
               (shown (seq-take (or (seq-difference set cap) set) 2)))
    (list (string-join (or cap '("M-x")) " ")
          (concat text (cond ((stringp org) (concat " · Org : " (tadidy--keys org)))
                             ((not own) (and cap " · Org"))
                             (shown (concat " · Org : " (string-join shown ", ")))))
          (and conflicts (format "%s (%s)" (string-join conflicts ", ") text)))))

(defun tadidy--help-panel (title rows map &optional buttons callback)
  "Show the help panel TITLE: the ROWS with the keys of MAP, in two columns.
ROWS are as in `tadidy--help-rows'.  Each group of rows is a section
with one keys item: a row shows its keys in a key cap, its text, and
the Org keys that work here too after \"·\", see `tadidy--help-row'.
The Org keys that a key of Tadidy takes are in a dim line \"Org
seulement\" under the group.  A group goes in the column with the
fewer lines.  BUTTONS are more buttons before the button Fermer, and
CALLBACK gets the action and the values of the panel, as in
`rary-show-panel'."
  (let ((groups nil)
        (counts (list 0 0)))
    (dolist (row rows)
      (if (null (cdr row))
          (push (list (car row) nil nil) groups)
        (pcase-let ((`(,keys ,text ,conflict) (tadidy--help-row row map)))
          (push (cons keys text) (nth 1 (car groups)))
          (when conflict
            (push conflict (nth 2 (car groups)))))))
    (rary-show-panel
     (list :title title
           :columns '(440 440)
           :sections
           (mapcar (pcase-lambda (`(,label ,keys ,conflicts))
                     (let ((column (if (<= (car counts) (cadr counts)) 1 2)))
                       (cl-incf (nth (1- column) counts) (+ (length keys) (if conflicts 2 1)))
                       (list :label label :column column
                             :items `((:type keys :rows ,(reverse keys))
                                      ,@(and conflicts
                                             `((:type text :face dim
                                                :text ,(concat "Org seulement : "
                                                               (string-join (reverse conflicts) " · ")))))))))
                   (reverse groups))
           :footer "Les touches Org marchent aussi ici"
           :buttons (append buttons '((:key close :label "Fermer" :hint "RET" :primary t))))
     (or callback #'ignore))))

(defun tadidy-help ()
  "Show the panel of the keys of the game, in two columns.
Each row gives the key, what it does and the key of the same command
in Org.  See `tadidy--help-rows'.  The button
\"Revoir la visite\" shows the guided tour again, see `tadidy-tour'."
  (interactive)
  (let ((board (current-buffer)))
    (tadidy--help-panel "Tadidy : les touches" tadidy--help-rows tadidy-mode-map
                        '((:key tour :label "Revoir la visite"))
                        (lambda (action _values)
                          (when (and (eq action 'tour) (buffer-live-p board))
                            (with-current-buffer board
                              (tadidy-tour)))))))

;;;;; Review of the day

(defconst tadidy--review-seconds 6.0 "Time in seconds of the flight over the day, without the stops.")

(defconst tadidy--review-stop 0.6 "Time in seconds of a stop on an entry in the review.")

(defvar-local tadidy--review nil
  "State of the review of the day, or nil: a plist with :x the center
of the view, :x1 the end, :speed, :stops ((X . ID) ...), :stop the
time of a stop, :pause the time left of the stop, :clock the time of
the last frame.  See `tadidy--review-run'.")

(defun tadidy-review ()
  "Fly the camera over the day of the player, from the morning to the night.
The camera stops `tadidy--review-stop' seconds on each entry and shows
its popover.  Any key stops the review.  In a place, go back to the
road first."
  (interactive)
  (tadidy--to-road)
  (unless tadidy--week
    (let* ((k tadidy--day)
           (x0 (+ (* k (tadidy--day-width)) 60))
           (x1 (tadidy-time-x (* 60 tadidy-day-end) k)))
      (tadidy--review-run x0 x1 (/ (- x1 x0) tadidy--review-seconds) tadidy--review-stop
                          (sort (mapcan (lambda (id)
                                          (when-let* ((it (and (eql (tadidy--id-day id) k) (tadidy--item id))))
                                            (list (cons (+ (plist-get it :x) (/ (plist-get it :w) 2.0)) id))))
                                        (plist-get (gethash k tadidy--days) :ids))
                                :key #'car)))))

(defun tadidy--review-run (x0 x1 speed stop stops)
  "Fly the camera from X0 to X1 at SPEED world units per second.
On the way, stop STOP seconds on each item of STOPS, ((X . ID) ...) in
their order, and show its popover.  Any key stops the flight.  See
`tadidy--review-frame'."
  (setq tadidy--review (list :x x0 :x1 x1 :speed speed :stop stop :pause 0.0 :clock nil :stops stops))
  (rary-hide-popover)
  (add-hook 'pre-command-hook #'tadidy--review-input nil t)
  (rary-run-animation 'tadidy-review #'tadidy--review-frame))

(defun tadidy--review-input ()
  "Stop the review of the day.  This is in `pre-command-hook' during the review."
  (unless (mouse-movement-p last-input-event)
    (rary-stop-animation 'tadidy-review)))

(defun tadidy--review-end (glide)
  "End the review: hide the popover and show the player again.
GLIDE non-nil moves the view in 0.4 seconds."
  (remove-hook 'pre-command-hook #'tadidy--review-input t)
  (setq tadidy--review nil)
  (rary-hide-popover)
  (when-let* ((view (tadidy--camera-target (nth 2 (tadidy--cam-view)))))
    (if glide (apply #'tadidy--glide (append view '(0.4))) (apply #'tadidy--set-view view)))
  nil)

(defun tadidy--review-frame (now)
  "Move the camera of the review at time NOW.
This is the animation `tadidy-review'.  The camera goes to the next
stop, in its direction, then to the end.  NOW 1.0e+INF goes to the
end, NOW nil stops the review.  Return non-nil while the review goes
on."
  (cond ((not now) (tadidy--review-end t))
        ((or (= now 1.0e+INF) (not tadidy--review) (not (tadidy--window-size)))
         (tadidy--review-end nil))
        (t
         (let* ((r tadidy--review)
                (dt (if (plist-get r :clock) (min 0.05 (- now (plist-get r :clock))) 0.0))
                (stop (car (plist-get r :stops)))
                (x (plist-get r :x))
                (to (if stop (car stop) (plist-get r :x1)))
                (step (* dt (plist-get r :speed))))
           (plist-put r :clock now)
           (cond ((> (plist-get r :pause) 0)
                  (plist-put r :pause (- (plist-get r :pause) dt))
                  (when (<= (plist-get r :pause) 0)
                    (rary-hide-popover)))
                 ((and stop (<= (abs (- to x)) step))
                  (plist-put r :x to)
                  (plist-put r :stops (cdr (plist-get r :stops)))
                  (plist-put r :pause (plist-get r :stop))
                  (tadidy--popover (cdr stop)))
                 (t (plist-put r :x (if (<= (abs (- to x)) step) to (+ x (if (< to x) (- step) step))))))
           (pcase-let ((`(,_ ,vy ,zoom) (tadidy--cam-view))
                       (`(,w . ,_) (tadidy--window-size)))
             (tadidy--set-view (- (plist-get r :x) (/ w 2.0)) vy zoom))
           (if (and (not (plist-get r :stops)) (= (plist-get r :x) (plist-get r :x1))
                    (<= (plist-get r :pause) 0))
               (tadidy--review-end t)
             t)))))

;;;;; Living world

;; The items react when the player gets near them, and a few birds and
;; butterflies live in the scene.  One timer moves them, at 20 frames
;; per second at most, only while a window shows the game, the frame
;; has the focus and a key came in the last `tadidy--life-rest'
;; seconds.  While the motion loop runs, the timer stops and the loop
;; moves the life in its frames.  The timer also shows the rest images
;; of the player.

;;;;;; Reactions

(defun tadidy--hovered-item ()
  "Return the item under the mouse pointer, or nil."
  (pcase (rary-hovered)
    (`(node ,id . ,_) (tadidy--item-id id))
    (`(popover ,id . ,_) id)))

(defun tadidy--closed (item)
  "Return the time \"HH:MM\" when the entry of ITEM was done, or nil.
The time comes from CLOSED, else from the LAST_REPEAT of a habit."
  (when-let* ((m (plist-get item :marker))
              ((buffer-live-p (marker-buffer m)))
              (stamp (or (org-entry-get m "CLOSED") (org-entry-get m "LAST_REPEAT")))
              ((string-match "\\([0-9]\\{1,2\\}:[0-9]\\{2\\}\\)" stamp)))
    (match-string 1 stamp)))

(defun tadidy--panel-text (item)
  "Return the first two lines of the body of the entry of ITEM, as one line.
Skip the empty lines, the lists, the tables, the drawers and the
timestamps.  Return nil without such a line."
  (when-let* ((m (plist-get item :marker))
              ((buffer-live-p (marker-buffer m))))
    (org-with-point-at m
      (let ((end (save-excursion (outline-next-heading) (point)))
            lines)
        (org-end-of-meta-data t)
        (while (and (< (point) end) (< (length lines) 2))
          (let ((line (string-trim (buffer-substring-no-properties (point) (line-end-position)))))
            (unless (or (string-empty-p line)
                        (string-match-p "\\`\\(?:[-+*] \\|[0-9]+[.)] \\|[|#:<[]\\)" line))
              (push (truncate-string-to-width (org-link-display-format line) 60 nil nil "…") lines)))
          (forward-line 1))
        (and lines (string-join (nreverse lines) " · "))))))

(defun tadidy--bubble (id)
  "Show the small popover of item ID near the player.
It gives the full title and the time; for a done entry, \"Fait\" and
the time of the close when Org knows it; for a reminder, the first
lines of its body; for an item of a place, its :subtitle; for an
object of the palace, the text of its popover (see
`tadidy--popover').  An item
that opens a place has the button Entrer, see `tadidy--enter-button'.
The door of a palace with a review due says so: see
`tadidy--due-text'.  An entry with a herald gives its world: see
`tadidy--herald-text'.  Do nothing when the mouse points at an item,
during the review of the palace and during the play of a world: see
`tadidy-revise' and `tadidy-play'."
  (unless (or tadidy--revise tadidy--play (tadidy--hovered-item))
    (let* ((item (tadidy--item id))
           (done (plist-get item :done))
           (landmark (tadidy--palace-object-p item)))
      (tadidy--show-popover
       id (if landmark (tadidy--object-title item) (plist-get item :title))
       (cond (landmark (tadidy--memory-text (plist-get item :memory)))
             ((plist-get item :due) (tadidy--due-text item))
             ((plist-get item :herald) (tadidy--herald-text (plist-get item :herald)))
             ((plist-get item :subtitle))
             (done (concat "Fait" (when-let* ((time (tadidy--closed item))) (concat " à " time))))
             ((eq (tadidy--base-asset item) 'panel) (or (tadidy--panel-text item) "Rappel"))
             (t (or (tadidy--when item) (if (plist-get item :habit) "Habitude" "sans heure"))))
       (tadidy--color (cond (done :done) ((eq (plist-get item :asset) 'monster) :coral) (t :slate))
                      (tadidy--dark-p))
       (delq nil (list (tadidy--enter-button item (tadidy--dark-p))))))))

;; The node of an item has one place: `tadidy--place-item' puts it
;; there with its growth under the pointer and the offset of its
;; reaction.

(defun tadidy--place-item (id)
  "Put the node of item ID at its place in the scene.
The growth under the pointer (`tadidy--grow') makes the node up to
`tadidy--hover-scale' times larger: its feet and its center in x stay.
An object that opens during the play of a world (see `tadidy-play')
grows by 8 % more.
The reaction (`tadidy--reacting') moves it by its :dx and :dy.  During
a drag of the resize handle (`tadidy--resizing'), the item has the size
of the handle, without growth.  During a drag of the item, it stays
under the pointer."
  (when-let* (((not (and tadidy--dragging (not tadidy--dropped)
                          (member id (rary-selected-nodes)))))
              (n (gethash id tadidy--nodes))
              (node (rary-node id)))
    (let* ((u (alist-get id tadidy--grow 0.0 nil #'equal))
           (k (* (if (equal id (plist-get tadidy--play :id)) (+ 1 (* 0.08 (or (plist-get tadidy--play :grow) 0))) 1)
                 (if (equal id (car tadidy--resizing))
                     ;; The preview of a drag of the resize handle, without growth.
                     (/ (nth 2 tadidy--resizing) (nth 1 tadidy--resizing))
                   (+ 1 (* (- tadidy--hover-scale 1) (- 1 (expt (- 1 u) 3)))))))
           (r (and (equal id (plist-get tadidy--reacting :id)) tadidy--reacting))
           (w (plist-get n :w)) (h (plist-get n :h))
           (nw (* k w)) (nh (* k h))
           (x (+ (plist-get n :x) (or (plist-get r :dx) 0) (/ (- w nw) 2)))
           (y (+ (plist-get n :y) (or (plist-get r :dy) 0) (- h nh)))
           (rary-inhibit-change-hooks t))
      (if (and (= nw (rary-node-w node)) (= nh (rary-node-h node)))
          (rary-move-node id x y)
        (rary-update-node id :x x :y y :w nw :h nh)))))

(defun tadidy--glow (id)
  "Show a gold glow on the ground below item ID.  ID nil removes the glow.
The glow is the node \"glow\", below the item: the item and its
badges go on top, then the player.  An entry with subheadings or check
boxes also gets the sign \"enter-sign\" (the image `badge-enter'): it
opens a workshop."
  (let ((rary-inhibit-change-hooks t)
        (rary-fx nil))
    (dolist (old '("glow" "enter-sign"))
      (when (rary-node old)
        (rary-delete-node old)))
    ;; The sign of an entry with a workshop: a small badge at its top left.
    (when-let* ((it (and id (tadidy--item id)))
                ((plist-get it :inner))
                ((not (plist-get it :secret)))
                (file (or (tadidy-asset-file 'badge-enter (tadidy--dark-p)) (tadidy-asset-file 'icon-open))))
      ;; Without its image, the sign is the icon Ouvrir in gold.
      (rary-add-node :id "enter-sign" :kind 'image :x (- (plist-get it :x) 9) :y (- (plist-get it :y) 9)
                     :w 18 :h 18 :title "" :image file
                     :tint (and (not (tadidy-asset-file 'badge-enter)) (tadidy--color :gold)))
      (rary-fade-node "enter-sign" 0.0 1.0 tadidy--hover-time))
    (when-let* ((it (and id (tadidy--item id)))
                (file (tadidy-asset-file 'shadow)))
      (let* ((w (* 2.0 (plist-get it :w)))
             (h (/ w 5))
             (cx (+ (plist-get it :x) (/ (plist-get it :w) 2.0)))
             (b (+ (plist-get it :y) (plist-get it :h)))
             (own (concat id "-")))
        (rary-add-node :id "glow" :kind 'image :x (- cx (/ w 2)) :y (- b (/ h 2)) :w w :h h
                       :title "" :image file :tint (tadidy--color :gold))
        (rary-raise-node id)
        ;; In a place, the parts of the item (the number and the memory of
        ;; a landmark) are not in a day: they keep their order of the scene.
        (dolist (other (if tadidy--places
                           (mapcar #'rary-node-id (rary-nodes))
                         (plist-get (gethash (tadidy--id-day id) tadidy--days) :ids)))
          (when (string-prefix-p own other)
            (rary-raise-node other)))
        (tadidy--raise)
        (rary-fade-node "glow" 0.0 1.0 tadidy--hover-time)))))

(defun tadidy--hover-item (id)
  "Make item ID the item under the pointer, or no item when ID is nil.
The item grows a little in `tadidy--hover-time' seconds, its glow and
its resize handle show; the last item goes back to its size.  During a
drag, do nothing."
  (unless (or (equal id tadidy--hovered) tadidy--dragging)
    (setq tadidy--hovered id)
    (tadidy--glow id)
    (tadidy--place-handle)
    (when (and id (not (assoc id tadidy--grow)))
      (push (cons id 0.0) tadidy--grow))
    (when tadidy--grow
      (setq tadidy--grow-clock nil)
      (rary-run-animation 'tadidy-grow #'tadidy--grow-frame))))

(defun tadidy--grow-frame (now)
  "Change the size of the items of `tadidy--grow' at time NOW.
This is the animation `tadidy-grow'.  The item under the pointer grows,
the others shrink back and leave the list.  NOW 1.0e+INF goes to the
end, NOW nil stops.  Return non-nil while an item changes."
  (when now
    (let ((dt (cond ((= now 1.0e+INF) tadidy--hover-time)
                    (tadidy--grow-clock (- now tadidy--grow-clock))
                    (t 0.0)))
          (step (lambda (g) (if (equal (car g) tadidy--hovered) 1.0 0.0))))
      (unless (= now 1.0e+INF)
        (setq tadidy--grow-clock now))
      (dolist (g tadidy--grow)
        (let ((to (funcall step g))
              (du (/ dt tadidy--hover-time)))
          (setcdr g (if (< (cdr g) to) (min to (+ (cdr g) du)) (max to (- (cdr g) du))))
          (tadidy--place-item (car g))))
      (setq tadidy--grow (seq-remove (lambda (g) (and (= (cdr g) 0) (= (funcall step g) 0)))
                                     tadidy--grow))
      (seq-some (lambda (g) (/= (cdr g) (funcall step g))) tadidy--grow))))

(defun tadidy--react-end ()
  "Put the item of the reaction back to its image, its frames and its place.
Hide its bubble."
  (when-let* ((r tadidy--reacting)
              (id (plist-get r :id))
              (n (gethash id tadidy--nodes)))
    (setq tadidy--reacting nil)
    (tadidy--herald-raise id nil)
    (when (and (plist-get r :image) (rary-node id))
      (let ((rary-inhibit-change-hooks t))
        (rary-update-node id :image (plist-get n :image) :frames (plist-get n :frames)
                          :fps (plist-get n :fps) :phase (plist-get n :phase))))
    (tadidy--place-item id)
    (when (and (equal (rary-popover) id) (not (tadidy--hovered-item)))
      (rary-hide-popover)))
  (setq tadidy--reacting nil))

(defun tadidy--greet (id)
  "Throw a small burst of sparkles from the victory ID.
Do it only the first time that the player passes this victory."
  (let* ((item (tadidy--item id))
         (key (cons (tadidy--k-abs (tadidy--id-day id)) (plist-get item :title))))
    (unless (gethash key tadidy--greeted)
      (puthash key t tadidy--greeted)
      (tadidy--celebrate (+ (plist-get item :x) (/ (plist-get item :w) 2.0))
                         (+ (plist-get item :y) (* 0.4 (plist-get item :h)))
                         'small))))

(defun tadidy--react (id)
  "End the last reaction, and make item ID react to the player near it.
An open item changes its image (and its frames) or moves a little, see
`tadidy--reactions'.  The other items do a small hop.  A victory
throws a few sparkles the first time.  The herald of a world beside
the item raises its scroll: see `tadidy--herald-raise'.  The item shows
its bubble.  ID nil only ends the last reaction."
  (tadidy--react-end)
  (when-let* ((item (and id (tadidy--item id))))
    (pcase-let* ((done (plist-get item :done))
                 (`(,image ,motion) (and (not done) (not (plist-get item :place))
                                         (alist-get (tadidy--base-asset item) tadidy--reactions)))
                 (look (or (tadidy--dark-p)
                           (plist-get (plist-get (gethash id tadidy--nodes) :data) :night)))
                 (file (and image (tadidy-asset-file image look))))
      (when file
        (let ((rary-inhibit-change-hooks t))
          (apply #'rary-update-node id :image file
                 (or (tadidy--frame-keys image look id) '(:frames nil)))))
      (setq tadidy--reacting (list :id id :motion (or motion 'hop) :time 0.0 :image file
                                   :dx 0 :dy 0))
      (when done
        (tadidy--greet id))
      (tadidy--herald-raise id t)
      (tadidy--bubble id)
      (tadidy--life-wake))))

(defun tadidy--herald-raise (id up)
  "Show the herald of item ID with its scroll up when UP is non-nil, else down.
The herald is the door of a world beside the entry, see `tadidy-scene':
its image ASSET-raise holds the scroll higher.  Do nothing when item ID
has no herald."
  (when-let* ((hid (concat id "-door"))
              (asset (plist-get (plist-get (gethash hid tadidy--nodes) :data) :herald))
              ((rary-node hid))
              (file (tadidy-asset-file (if up (intern (format "%s-raise" asset)) asset)
                                       (tadidy--dark-p))))
    (let ((rary-inhibit-change-hooks t))
      (rary-update-node hid :image file))))

(defun tadidy--react-step (dt)
  "Move the item of the reaction for a step of DT seconds.
Return non-nil while it moves."
  (when-let* ((r tadidy--reacting)
              (motion (plist-get r :motion))
              (time (plist-get r :time))
              ((< time (alist-get motion tadidy--reaction-time))))
    (let* ((time (+ time dt))
           (end (>= time (alist-get motion tadidy--reaction-time))))
      (plist-put r :time time)
      (plist-put r :dx (if end 0 (pcase motion
                                   ('shake (* 2.5 (sin (* 55 time))))
                                   ('sway (* 2.0 (sin (* 7 time))))
                                   (_ 0))))
      (plist-put r :dy (if end 0 (pcase motion
                                   ('bounce (- (* 9 (abs (sin (* 10.5 time))))))
                                   ('hop (- (* 8 (sin (/ (* float-pi time) 0.35)))))
                                   (_ 0))))
      (tadidy--place-item (plist-get r :id))
      (not end))))

;;;;;; Birds, butterflies and sparkles

(defun tadidy--view-box ()
  "Return the box of the view in world units (X0 Y0 X1 Y1).
Return nil without a window."
  (when-let* ((size (tadidy--window-size)))
    (pcase-let ((`(,x ,y ,_) (rary-view)))
      (list x y (+ x (car size)) (+ y (cdr size))))))

(defun tadidy--life-node (id files x y w h &optional flip)
  "Add the node ID of the ambient life with the first image of FILES.
FILES is a vector of the image files of the wings.  The node is at X,
Y with the size W, H.  FLIP non-nil mirrors the image."
  (rary-add-node :id id :kind 'image :x x :y y :w w :h h :title "" :image (aref files 0) :flip flip))

(defun tadidy--wings (a b)
  "Return the vector of the files of the images A and B in the theme of the frame."
  (let ((dark (tadidy--dark-p)))
    (vector (tadidy-asset-file a dark) (tadidy-asset-file b dark))))

(defun tadidy--flap (v wing)
  "Show the image WING (0 or 1) of the bird or butterfly V when it changes.
V is a vector of `tadidy--birds' or `tadidy--flies'."
  (unless (= wing (aref v 5))
    (aset v 5 wing)
    (rary-update-node (aref v 0) :image (aref (aref v 6) wing))))

(defun tadidy--birds-step (dt view)
  "Move the birds for a step of DT seconds in the VIEW box.
A flock of 2 or 3 birds crosses the sky from time to time.  Return
non-nil while birds fly."
  (when (and (not tadidy--birds) view (>= tadidy--life-time tadidy--next-birds))
    (pcase-let* ((`(,x0 ,y0 ,x1 ,y1) view)
                 (dir (if (zerop (random 2)) 1 -1))
                 (y (+ y0 (* (- y1 y0) (+ 0.1 (* 0.01 (random 18))))))
                 (speed (+ 110 (random 40)))
                 (files (tadidy--wings 'bird-0 'bird-1)))
      (dotimes (i (+ 2 (random 2)))
        (let ((b (vector (format "bird-%d" (cl-incf tadidy--life-count))
                         (- (if (> dir 0) (- x0 40) (+ x1 40)) (* dir 30 i)) (+ y (* 14 (% i 2)) (* 6 i))
                         (* dir speed) (* 1.7 i) 0 files)))
          (tadidy--life-node (aref b 0) files (aref b 1) (aref b 2) 30 20 (< dir 0))
          (push b tadidy--birds)))))
  (when tadidy--birds
    (let ((t0 tadidy--life-time))
      (dolist (b tadidy--birds)
        (aset b 1 (+ (aref b 1) (* dt (aref b 3))))
        (if (and view (if (> (aref b 3) 0) (> (aref b 1) (+ (nth 2 view) 200))
                        (< (aref b 1) (- (nth 0 view) 200))))
            (progn (rary-delete-node (aref b 0))
                   (setq tadidy--birds (delq b tadidy--birds)))
          (tadidy--flap b (mod (floor (* 7 (+ t0 (aref b 4)))) 2))
          (rary-move-node (aref b 0) (aref b 1) (+ (aref b 2) (* 5 (sin (* 2.5 (+ t0 (aref b 4))))))))))
    (unless tadidy--birds
      (setq tadidy--next-birds (+ tadidy--life-time 14 (random 16))))
    t))

(defun tadidy--fly-home (view)
  "Return the top center (X . Y) of a habit in the VIEW box, or nil."
  (pcase-let ((`(,x0 ,_ ,x1 ,_) view)
              (best nil))
    (dolist (k (tadidy--loaded))
      (dolist (id (plist-get (gethash k tadidy--days) :ids))
        (when-let* ((it (tadidy--item id))
                    ((plist-get it :habit))
                    (cx (+ (plist-get it :x) (/ (plist-get it :w) 2.0)))
                    ((< (+ x0 40) cx (- x1 40))))
          (push (cons cx (plist-get it :y)) best))))
    (and best (nth (random (length best)) best))))

(defun tadidy--flies-step (view)
  "Move the butterflies in the VIEW box.
From time to time, a butterfly flies around a habit for 10 seconds.
Return non-nil while a butterfly flies."
  (when-let* (((and (not tadidy--flies) view (>= tadidy--life-time tadidy--next-fly)))
              (home (tadidy--fly-home view)))
    (let ((f (vector (format "fly-%d" (cl-incf tadidy--life-count)) (car home) (- (cdr home) 20)
                     (* 0.1 (random 60)) (+ tadidy--life-time 10) 0
                     (tadidy--wings 'butterfly-0 'butterfly-1))))
      (tadidy--life-node (aref f 0) (aref f 6) (aref f 1) (aref f 2) 26 20)
      (push f tadidy--flies)))
  (when tadidy--flies
    (let ((t0 tadidy--life-time))
      (dolist (f tadidy--flies)
        (if (>= t0 (aref f 4))
            (progn (rary-delete-node (aref f 0))
                   (setq tadidy--flies (delq f tadidy--flies)))
          (let ((u (+ t0 (aref f 3))))
            (tadidy--flap f (mod (floor (* 9 t0)) 2))
            (rary-move-node (aref f 0)
                            (+ (aref f 1) -9 (* 28 (sin (* 1.3 u))) (* 9 (sin (* 3.1 u))))
                            (+ (aref f 2) -14 (* 14 (sin (* 2.2 u)))))))))
    (unless tadidy--flies
      (setq tadidy--next-fly (+ tadidy--life-time 15 (random 12))))
    t))

(defun tadidy--sparkles-step (view)
  "Make the sparkles of the done entries in the VIEW box twinkle slowly.
Return non-nil when a sparkle is in the view."
  ;; ponytail: rary has no public call to set the opacity of a node
  ;; without an animation of the board clock (60 frames/s).  This calls
  ;; the module, then the life redraws once.  Use a public setter when
  ;; rary has one.
  (when view
    (let ((seen nil))
      (unless tadidy--sparkle-alpha
        (setq tadidy--sparkle-alpha (make-hash-table :test #'equal)))
      (dolist (k (tadidy--loaded))
        (dolist (id (plist-get (gethash k tadidy--days) :sparkles))
          (when-let* ((n (gethash id tadidy--nodes))
                      ((< (- (nth 0 view) 20) (plist-get n :x) (+ (nth 2 view) 20))))
            (setq seen t)
            (let* ((wave (sin (+ (* 1.8 tadidy--life-time) (plist-get (plist-get n :data) :sparkle))))
                   (alpha (/ (round (* 20 (+ 0.65 (* 0.35 wave)))) 20.0)))
              (unless (eql alpha (gethash id tadidy--sparkle-alpha))
                (puthash id alpha tadidy--sparkle-alpha)
                (rary-core-set-node-opacity rary--board id alpha)
                (setq tadidy--life-dirty t))))))
      seen)))

(defun tadidy--life-step (dt)
  "Move the ambient life and the reaction for a step of DT seconds.
In a place, the drops, the dust or the leaves of `tadidy--motes-step'
take the place of the birds and the butterflies; the district keeps
the birds.  Return the time to the next
step: `tadidy--life-fast' while something moves, `tadidy--life-slow'
for the sparkles, else `tadidy-motion-idle-time'."
  (setq tadidy--life-time (+ tadidy--life-time dt))
  (let* ((rary-inhibit-change-hooks t)
         (rary-fx nil)
         (view (tadidy--view-box))
         ;; A place has its own life in place of the butterflies, and
         ;; only the district has birds.
         (motes (and tadidy--places (tadidy--motes-step dt view)))
         (birds (and (memq (plist-get (car tadidy--places) :kind) '(nil district))
                     (tadidy--birds-step dt view)))
         (flies (and (not tadidy--places) (tadidy--flies-step view)))
         (react (tadidy--react-step dt))
         (sparkles (tadidy--sparkles-step view)))
    (cond ((or motes birds flies react) tadidy--life-fast)
          (sparkles tadidy--life-slow)
          (t tadidy-motion-idle-time))))

(defun tadidy--life-clear ()
  "Delete the birds and the butterflies and end the reaction."
  (let ((rary-inhibit-change-hooks t)
        (rary-fx nil))
    (dolist (v (append tadidy--birds tadidy--flies))
      (when (rary-node (aref v 0))
        (rary-delete-node (aref v 0)))))
  (when tadidy--reacting
    (tadidy--react-end))
  (tadidy--motes-clear)
  (setq tadidy--birds nil
        tadidy--flies nil))

(defun tadidy--life-forget ()
  "Forget the life without a change of the board: after `rary-clear'."
  (setq tadidy--birds nil
        tadidy--flies nil
        tadidy--motes nil
        tadidy--reacting nil
        tadidy--hovered nil
        tadidy--grow nil
        tadidy--sparkle-alpha nil))

(defun tadidy--life-live-p ()
  "Return non-nil when the ambient life can move.
A window on a visible frame shows the game, the frame has the focus
\(or Emacs does not know), the week view is closed and a key came in
the last `tadidy--life-rest' seconds."
  (when-let* (((not tadidy--week))
              (win (get-buffer-window (current-buffer) 'visible)))
    (and (frame-focus-state (window-frame win))
         (< (- (float-time) tadidy--last-input) tadidy--life-rest))))

(defun tadidy--life-tick (buf)
  "Run one frame of the ambient life in the game buffer BUF and plan the next one.
This is the function of `tadidy--life-timer'.  Without a visible
window, the focus or a recent key, stop: after a long rest, delete
the birds and the butterflies.  While the motion loop runs, stop: the
loop moves the life."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      ;; One timer: a call out of the timer cancels the planned frame.
      (when (timerp tadidy--life-timer)
        (cancel-timer tadidy--life-timer))
      (setq tadidy--life-timer nil)
      (cond ((not (tadidy--life-live-p))
             (when (or tadidy--week (>= (- (float-time) tadidy--last-input) tadidy--life-rest))
               (tadidy--life-clear)
               ;; After a long rest the animated images stop too: the
               ;; clock of rary stops and Emacs uses no CPU.
               (unless tadidy--week
                 (setq-local rary-ambient-fps 0))))
            ((not tadidy--running)
             ;; ponytail: with the clock of rary on (animated images in the
             ;; view), a slow frame of the life (sparkles, breath) draws in
             ;; the next frame of that clock, at most 1/12 s later: no second
             ;; draw.  This binds internal variables of rary; use a public
             ;; call when rary has one.
             (let* ((ambient (and rary--anim-timer (not (eql tadidy--life-delay tadidy--life-fast))))
                    (rary--in-tick (if ambient (current-buffer) rary--in-tick))
                    (now (float-time))
                    (dt (min 0.1 (max 0.0 (- now (or tadidy--life-clock now)))))
                    (delay (tadidy--life-step dt)))
               (setq tadidy--life-delay delay)
               (setq tadidy--life-clock now
                     tadidy--idle-acc (+ tadidy--idle-acc dt))
               ;; During a pass, the player node is not at its place.
               (when (and tadidy--anim (not tadidy--passing) (>= tadidy--idle-acc tadidy-motion-idle-time))
                 (setq tadidy--idle-acc 0.0)
                 (cl-incf (tadidy-motion-anim-idle tadidy--anim) tadidy-motion-idle-time)
                 (let ((rary-inhibit-change-hooks t))
                   (tadidy--place-player)))
               (when tadidy--life-dirty
                 (setq tadidy--life-dirty nil)
                 (unless ambient
                   (rary-redraw)))
               (setq tadidy--life-timer (run-with-timer delay nil #'tadidy--life-tick buf))))))))

(defun tadidy--life-wake (&optional key)
  "Start the timer of the ambient life when it can run and does not run.
KEY non-nil records a key: see `tadidy--life-rest'."
  (when key
    (setq tadidy--last-input (float-time))
    (when (local-variable-p 'rary-ambient-fps)
      (kill-local-variable 'rary-ambient-fps)
      (rary-redraw)))
  (when (and tadidy--life-enabled (not tadidy--life-timer) (not tadidy--running)
             (tadidy--life-live-p))
    (setq tadidy--life-clock (float-time)
          tadidy--life-timer (run-with-timer tadidy--life-fast nil #'tadidy--life-tick
                                             (current-buffer)))))

(defun tadidy--life-input ()
  "Record a key and wake the ambient life and the time bar.
This is in `post-command-hook'.  See `tadidy--chrono-timer-start'."
  (tadidy--life-wake t)
  (tadidy--chrono-timer-start))

(defun tadidy--life-shown (_window)
  "Wake the ambient life and the time bar when a window shows the game again.
This is in `window-buffer-change-functions' of the game buffer."
  (tadidy--life-wake)
  (tadidy--chrono-timer-start))

;;;;; Live update

(defvar tadidy--file-watches nil
  "Alist (FILE . DESCRIPTOR) of the watches of `file-notify-add-watch'.")

(defvar tadidy--file-changed nil "Files that changed on the disk, for the next check.")

(defvar tadidy--file-timer nil "Timer of `tadidy--files-changed', or nil.")

(defconst tadidy--watch-hooks '(after-change-functions after-save-hook after-revert-hook)
  "Local hooks of the agenda buffers that start a new scene.")

(defun tadidy--watch ()
  "Watch the files of `tadidy--files': a change draws the day again.
A change in a buffer of a file runs the hooks of
`tadidy--watch-hooks'.  A change of a file on the disk, out of Emacs,
comes from `file-notify-add-watch': see `tadidy--file-event'."
  (mapc #'tadidy--watch-file (tadidy--files)))

(defun tadidy--watch-file (file)
  "Watch FILE and its buffer, see `tadidy--watch'."
  (when-let* ((buf (find-buffer-visiting file)))
    (with-current-buffer buf
      (dolist (hook tadidy--watch-hooks)
        (add-hook hook #'tadidy--source-changed nil t))))
  (unless (assoc file tadidy--file-watches)
    (condition-case nil
        (push (cons file (file-notify-add-watch file '(change) #'tadidy--file-event))
              tadidy--file-watches)
      (file-notify-error nil))))

(defun tadidy--unwatch ()
  "Stop the watch of all buffers and files, and cancel the next scene.
This is in `kill-buffer-hook' of the game buffer."
  (when (timerp tadidy--live-timer)
    (cancel-timer tadidy--live-timer)
    (setq tadidy--live-timer nil))
  (when (timerp tadidy--file-timer)
    (cancel-timer tadidy--file-timer))
  (mapc (lambda (w) (file-notify-rm-watch (cdr w))) tadidy--file-watches)
  (setq tadidy--file-watches nil
        tadidy--file-timer nil
        tadidy--file-changed nil)
  (dolist (buf (buffer-list))
    (with-current-buffer buf
      (dolist (hook tadidy--watch-hooks)
        (remove-hook hook #'tadidy--source-changed t)))))

(defun tadidy--source-changed (&rest _)
  "Draw the day again after `tadidy--live-delay' seconds of idle time.
A new change starts the delay again."
  (when (or (get-buffer tadidy--buffer)
            (and (boundp 'tadidy-month--buffer) (get-buffer tadidy-month--buffer)))
    (tadidy--live-schedule t)))

;; Keep the watch when the agenda buffer changes its major mode, for
;; example at a revert.
(put 'tadidy--source-changed 'permanent-local-hook t)

(defconst tadidy--file-delay 0.5
  "Seconds after a change of a file on the disk before Tadidy reads it.
More changes in this time give one read.")

(defun tadidy--file-event (event)
  "Note the file of EVENT, a change on the disk, and check it soon.
This is the callback of `file-notify-add-watch'.  See
`tadidy--files-changed'."
  (pcase event
    (`(,desc ,_action ,_file . ,_)
     (when-let* ((file (car (rassoc desc tadidy--file-watches))))
       (push file tadidy--file-changed)
       (unless (timerp tadidy--file-timer)
         (setq tadidy--file-timer (run-with-timer tadidy--file-delay nil #'tadidy--files-changed)))))))

(defun tadidy--files-changed ()
  "Take the changes on the disk of the files of `tadidy--file-changed'.
A buffer that visits the file and has no change gets the file again
\(`revert-buffer', with no question).  A buffer with changes keeps
them: a toast tells that the file changed out of Emacs.  A file
without a buffer leaves the cache of the reads.  Then the boards
draw the days that changed.  A save of Tadidy or of Emacs is not a
change: the buffer knows the time of its file."
  (setq tadidy--file-timer nil)
  (let ((files (seq-uniq tadidy--file-changed))
        (game (get-buffer tadidy--buffer)))
    (setq tadidy--file-changed nil)
    (dolist (file files)
      (let ((buf (find-buffer-visiting file)))
        (cond ((not buf)
               (dolist (cache (list tadidy--cache (bound-and-true-p tadidy-month--cache)))
                 (when (hash-table-p cache)
                   (maphash (lambda (key _) (when (equal (car key) file) (remhash key cache))) cache))))
              ((verify-visited-file-modtime buf))
              ((buffer-modified-p buf)
               (when game
                 (with-current-buffer game
                   (tadidy--toast (concat (file-name-nondirectory file) " modifié hors d'Emacs")))))
              (t (with-current-buffer buf
                   (revert-buffer t t t))))))
    (when files
      (tadidy--redraw))))

(defun tadidy--live-schedule (idle)
  "Start the timer of the next scene, in `tadidy--live-delay' seconds.
IDLE non-nil means seconds of idle time."
  (when (timerp tadidy--live-timer)
    (cancel-timer tadidy--live-timer))
  (setq tadidy--live-timer
        (funcall (if idle #'run-with-idle-timer #'run-with-timer)
                 tadidy--live-delay nil #'tadidy--live-update)))

(defun tadidy--live-update ()
  "Draw the days that changed, and the month view.
During a drag or an automatic walk, try again later: the scene does
not change under the pointer or under the player."
  (setq tadidy--live-timer nil)
  (when-let* ((buf (get-buffer tadidy--buffer)))
    (with-current-buffer buf
      (if (or tadidy--dragging tadidy--goal)
          (tadidy--live-schedule nil)
        (tadidy--build))))
  (tadidy--month-live))

;;;;; Glance: bands, conflicts, search and names

;; Four helps to read a day at a glance.  A thin band on the ruler of
;; the hours, just below the ground, shows the time range of each
;; entry with an end (or an effort); its right end drags to change the
;; end in Org.  Two open entries of a day whose bands overlap have red
;; bands.  `/' searches the entries of all the agenda files.  Alt held
;; (or `v') shows the titles of all the items.

(declare-function rary-panel "rary-panel" ())
(declare-function rary-show-panel "rary-panel" (spec callback))
(declare-function rary-panel-update "rary-panel" (spec))
(declare-function rary-hide-panel "rary-panel" ())
(declare-function rary-panel-edit "rary-panel" (key))
(declare-function tadidy-month-refresh "tadidy-month" ())
(defvar tadidy-month--buffer)

(defconst tadidy--band-top 16 "Top of the duration bands in world units, below the ground.")

(defconst tadidy--band-bottom 24 "Bottom of the duration bands in world units.")

(defconst tadidy--conflict-colors '(#xc81e1e . #xff6b5e)
  "Colors #xRRGGBB of a band in conflict: (LIGHT . DARK).")

(defvar tadidy--drag-loop nil "Non-nil while `tadidy--track-mouse' reads the moves of a drag.")

(defvar-local tadidy--band-shown nil "The band of the last conflict message, or nil.")

(defun tadidy--bands (items day)
  "Return the duration bands of the ITEMS of day index DAY.
An item with a start and an end, or a start and an effort, has a band:
a plist (:item IT :start S :end E :x0 X0 :x1 X1 :conflict C).  X0 and
X1 stay in the hours of the day.  C is nil, or (TITLE FROM TO) for an
open item whose range meets the range of another open item: TITLE is
the title of the other item, FROM and TO the common minutes."
  (let* ((w (tadidy--day-width))
         (bands (mapcan (lambda (it)
                          (when-let* ((s (plist-get it :start))
                                      (e (or (plist-get it :end)
                                             (and (plist-get it :effort) (+ s (plist-get it :effort)))))
                                      ((> e s)))
                            (list (list :item it :start s :end e
                                        :x0 (max (tadidy-time-x s day) (tadidy-time-x (* 60 tadidy-day-start) day))
                                        :x1 (min (tadidy-time-x e day) (* (1+ day) w))))))
                        items))
         (open (seq-remove (lambda (b) (plist-get (plist-get b :item) :done)) bands)))
    (dolist (a open)
      (when-let* ((b (seq-find (lambda (b) (and (not (eq a b))
                                                (< (plist-get a :start) (plist-get b :end))
                                                (< (plist-get b :start) (plist-get a :end))))
                               open)))
        (plist-put a :conflict (list (plist-get (plist-get b :item) :title)
                                     (max (plist-get a :start) (plist-get b :start))
                                     (min (plist-get a :end) (plist-get b :end))))))
    bands))

(defun tadidy--band-decor (bands dark)
  "Return the decor items of BANDS for the theme DARK.
A band is a thin bar with a light edge.  Its color tells its kind: red
for a conflict, gold for a priority A or a heavy task, slate for an
appointment, cream for the others.  A done entry has a pale band."
  (mapcan (lambda (b)
            (let* ((it (plist-get b :item))
                   (x0 (plist-get b :x0))
                   (x1 (max (+ x0 4) (plist-get b :x1)))
                   (alpha (if (plist-get it :done) 0.4 1.0))
                   (color (cond ((plist-get b :conflict)
                                 (if dark (cdr tadidy--conflict-colors) (car tadidy--conflict-colors)))
                                ((or (eq (plist-get it :priority) ?A) (eq (plist-get it :asset) 'monster))
                                 (tadidy--color :gold dark))
                                ((eq (plist-get it :kind) 'timestamp) (tadidy--color :slate dark))
                                (t (tadidy--color :cream dark)))))
              (list (list 'back 'rect (list x0 tadidy--band-top x1 tadidy--band-bottom 4)
                          (list (tadidy--color :cream dark) (* 0.6 alpha)) 1.0 'over)
                    (list 'back 'rect (list (+ x0 1) (1+ tadidy--band-top) (- x1 1) (1- tadidy--band-bottom) 3)
                          (list color alpha) 1.0 'over))))
          bands))

(defun tadidy--band-at (x y &optional edge)
  "Return (K . BAND), the duration band at the world point X, Y, or nil.
K is the day index of the band.  EDGE non-nil: only a band whose right
end is near X.  The tolerance is 8 pixels on the screen."
  (let ((tol (/ 8.0 (* (nth 2 (rary-view)) (tadidy--pixel-scale)))))
    (when (<= (- tadidy--band-top tol) y (+ tadidy--band-bottom tol))
      (seq-some (lambda (k)
                  (when-let* ((b (seq-find (lambda (b)
                                             (if edge
                                                 (<= (abs (- x (plist-get b :x1))) tol)
                                               (<= (plist-get b :x0) x (plist-get b :x1))))
                                           (plist-get (gethash k tadidy--days) :bands))))
                    (cons k b)))
                (let ((k (floor x (tadidy--day-width)))) (list k (1- k)))))))

(defun tadidy--band-hover (px py)
  "Tell the conflict of the band under the pointer at the canvas pixel PX, PY.
The echo area gives the two titles and the common time, once for each
band.  This is in `rary-pointer-move-functions'."
  (unless tadidy--week
    (let* ((w (rary-pixel-to-world px py))
           (band (cdr (tadidy--band-at (car w) (cdr w)))))
      (unless (eq band tadidy--band-shown)
        (setq tadidy--band-shown band)
        (pcase (plist-get band :conflict)
          (`(,other ,from ,to)
           (message "Conflit : %s et %s, de %s à %s" (plist-get (plist-get band :item) :title)
                    other (tadidy--hhmm from) (tadidy--hhmm to))))))))

(defun tadidy--duration-text (minutes)
  "Return MINUTES as French text: \"45 min\", \"2 h\" or \"1 h 30\"."
  (cond ((< minutes 60) (format "%d min" minutes))
        ((zerop (% minutes 60)) (format "%d h" (/ minutes 60)))
        (t (format "%d h %02d" (/ minutes 60) (% minutes 60)))))

(defun tadidy--org-command (kind)
  "Return the Org command that sets the time of an entry of KIND."
  (pcase kind
    ('scheduled 'org-schedule)
    ('deadline 'org-deadline)
    (_ 'org-timestamp)))

(defun tadidy--write-time (kind start end &optional date)
  "Set the time START to END of the Org entry of KIND at point.
START and END are minutes after midnight or nil.  DATE (MONTH DAY YEAR)
is the new date; nil keeps the date of the timestamp.  A `scheduled'
entry uses `org-schedule', a `deadline' entry `org-deadline' and the
other kinds the first active timestamp of the entry (see
`tadidy--retime-stamp').  A done entry keeps its CLOSED line."
  (if (not (memq kind '(scheduled deadline)))
      (tadidy--retime-stamp start end date)
    ;; org-schedule and org-deadline remove CLOSED.
    (let ((closed (org-entry-get nil "CLOSED"))
          (date (or date (calendar-gregorian-from-absolute
                          (time-to-days (if (eq kind 'scheduled)
                                            (org-get-scheduled-time nil)
                                          (org-get-deadline-time nil)))))))
      (funcall (tadidy--org-command kind) nil (tadidy--org-date date start end))
      (when (and closed (not (org-entry-get nil "CLOSED")))
        (org-add-planning-info 'closed (org-time-string-to-time closed))))))

(defun tadidy--refusal (item)
  "Return the reason why Tadidy cannot change the time of ITEM, or nil.
A sexp entry and a habit without SCHEDULED change in Org only."
  (cond ((eq (plist-get item :kind) 'sexp) "Date calculée par une expression : modifiez-la dans Org")
        ((and (plist-get item :habit) (not (eq (plist-get item :kind) 'scheduled)))
         (format "Habitude sans date planifiée : planifiez-la dans Org (%s)"
                 (substitute-command-keys "\\<org-mode-map>\\[org-schedule]")))))

(defun tadidy--set-end (id end)
  "Give the entry of item ID the end time END, minutes after midnight.
The start and the date in Org stay.  Then save and draw the days that
changed, see `tadidy--change'."
  (let* ((item (tadidy--item id))
         (kind (plist-get item :kind))
         (start (plist-get item :start)))
    (tadidy--change id (lambda () (tadidy--write-time kind start end))
                    (format "Fin à %s (%s)" (tadidy--hhmm end) (tadidy--duration-text (- end start))))
    (message "Fin à %s (%s). Dans Org : %s" (tadidy--hhmm end) (tadidy--duration-text (- end start))
             (substitute-command-keys (format "\\<org-mode-map>\\[%s]" (tadidy--org-command kind))))))

(defun tadidy--track-mouse (event fn)
  "Read the mouse moves after the press EVENT, up to the release.
Call FN with the world point (X . Y) of each move, once the pointer
moved more than `double-click-fuzz' pixels.  Return the world point of
the release, `click' when the pointer did not move, or nil when a key
\(for example `<escape>') ends the drag."
  (let* ((start (rary--event-xy event))
         (echo-keystrokes 0)
         ;; Without this, Emacs sends no movement events while the
         ;; pointer stays on the same glyph (the whole canvas).
         (mouse-fine-grained-tracking t)
         (tadidy--drag-loop t)
         (moved nil)
         ev)
    (track-mouse
      (while (mouse-movement-p (setq ev (read-event)))
        (let ((xy (rary--event-xy ev)))
          (when (or moved (> (max (abs (- (car xy) (car start))) (abs (- (cdr xy) (cdr start))))
                             double-click-fuzz))
            (setq moved t)
            (funcall fn (rary-pixel-to-world (car xy) (cdr xy)))
            (rary-redraw)
            (redisplay)))))
    (cond ((not (mouse-event-p ev)) nil)
          ((not moved) 'click)
          (t (let ((xy (rary--event-xy ev))) (rary-pixel-to-world (car xy) (cdr xy)))))))

(defun tadidy--band-drag (event)
  "Drag the right end of the duration band under the press EVENT.
Return nil when no band end is under the press.  During the drag, the
band follows the pointer and a label gives the end and the duration,
for example \"fin 14:30 · 1 h 30\".  The minutes round as at a drop:
see `tadidy-x-time'.  The end stays on the day of the band, 5 minutes
after the start at least.  The release writes the end in Org, see
`tadidy--set-end'; a key (`<escape>') changes nothing."
  (pcase-let* ((`(,px . ,py) (rary--event-xy event))
               (w (rary-pixel-to-world px py))
               (`(,k . ,band) (tadidy--band-at (car w) (cdr w) t)))
    (when band
      (select-window (posn-window (event-start event)))
      (let* ((item (plist-get band :item))
             (id (seq-find (lambda (id) (eq (tadidy--item id) item)) (plist-get (gethash k tadidy--days) :ids)))
             (start (plist-get band :start))
             (end (plist-get band :end))
             (dark (tadidy--dark-p))
             (own (tadidy--band-decor (list band) dark))
             (base (seq-remove (lambda (d) (member d own)) (tadidy--window-decor)))
             (minutes (lambda (x)
                        (pcase-let ((`(,d . ,m) (tadidy-x-time (- x (* k (tadidy--day-width))))))
                          (min (- (* 24 60) 5) (max (+ start 5) (+ m (* d 24 60)))))))
             (show (lambda (x)
                     (setq end (funcall minutes x))
                     (let ((x1 (min (tadidy-time-x end k) (* (1+ k) (tadidy--day-width)))))
                       (rary-set-decor (append base (tadidy--band-decor
                                                     (list (append (list :x1 x1) band)) dark)))
                       (tadidy--drag-text x1 -30 (format "fin %s · %s" (tadidy--hhmm end)
                                                         (tadidy--duration-text (- end start))))))))
        (if-let* ((why (tadidy--refusal item)))
            (message "%s" why)
          (let ((at (tadidy--track-mouse event (lambda (p) (funcall show (car p))))))
            (when (consp at)
              (setq end (funcall minutes (car at))))
            (if (and (consp at) id (/= end (plist-get band :end)))
                (condition-case err
                    (tadidy--set-end id end)
                  (error (rary-set-decor (tadidy--window-decor))
                         (message "%s" (error-message-string err))))
              (rary-set-decor (tadidy--window-decor))
              (unless at
                (message "Heure de fin inchangée")))))
        t))))

;;;;;; Search

(defvar-local tadidy--search-all nil
  "The dated headings of the agenda files at the open of the search panel.
See `tadidy--search-entries'.")
(defvar-local tadidy--search-found nil "The headings that the search panel shows.")
(defvar-local tadidy--search-query nil "The text of the search field, or nil.")
(defvar-local tadidy--search-alpha nil "Hash table from node ID to the opacity that the search gave.")

(defconst tadidy--search-rows 12 "Most rows of the search panel.")

(defun tadidy--search-entries ()
  "Return the headings of the agenda files with a date, as plists.
A plist has :title, :tags (in lower case), :abs (the absolute day of
SCHEDULED, else DEADLINE, else the first active timestamp; the next
repeat from today for a repeated date), :start (minutes after midnight
or nil), :buffer and :pos (the heading).  The headings sort by their
distance to today, the next days first."
  (let ((today (org-today))
        found)
    (org-map-entries
     (lambda ()
       (when-let* ((stamp (or (org-entry-get nil "SCHEDULED") (org-entry-get nil "DEADLINE")
                              (org-entry-get nil "TIMESTAMP")))
                   ;; A diary sexp has no date of its own.
                   (abs (ignore-errors (org-time-string-to-absolute stamp today 'future))))
         (push (list :title (org-link-display-format (org-get-heading t t t t))
                     :tags (mapcar #'downcase (org-get-tags))
                     :abs abs
                     :start (and (string-match "\\([0-9]\\{1,2\\}\\):\\([0-9]\\{2\\}\\)" stamp)
                                 (+ (* 60 (string-to-number (match-string 1 stamp)))
                                    (string-to-number (match-string 2 stamp))))
                     :buffer (current-buffer) :pos (point))
               found)))
     nil 'agenda)
    (sort found :key (lambda (e) (let ((d (- (plist-get e :abs) today)))
                                   (list (if (< d 0) 1 0) (abs d) (or (plist-get e :start) 1440)))))))

(defun tadidy--search-match-p (query title tags)
  "Return non-nil when QUERY is in TITLE or in one of the TAGS, without case."
  (string-search (downcase query) (downcase (string-join (cons title tags) " "))))

(defun tadidy--search-spec (rows &optional query)
  "Return the spec of the search panel with ROWS.
QUERY non-nil gives the text of the field: at the open only."
  (list :title "Rechercher une entrée"
        :sections
        (list (list :items
                    (list (append (list :type 'field :key 'query :label "Titre ou étiquette"
                                        :placeholder "Texte à chercher" :submit t :list 'hit)
                                  (and query (list :value query)))
                          (list :type 'choice :key 'hit :radio nil :rows rows
                                :value (plist-get (car rows) :value)))))
        :buttons '((:key go :label "Aller" :primary t :hint "RET"))
        :footer "Échap pour fermer"))

(defun tadidy--search-rows (query)
  "Set `tadidy--search-found' for QUERY and return the rows of the panel.
An empty QUERY gives the next entries."
  (setq tadidy--search-found
        (take tadidy--search-rows
              (seq-filter (lambda (e) (tadidy--search-match-p query (plist-get e :title) (plist-get e :tags)))
                          tadidy--search-all)))
  (or (seq-map-indexed (lambda (e i)
                         (list :value i :title (plist-get e :title)
                               :detail (concat (tadidy--short-date (calendar-gregorian-from-absolute
                                                                    (plist-get e :abs)))
                                               (and (plist-get e :start)
                                                    (concat " · " (tadidy--hhmm (plist-get e :start)))))))
                       tadidy--search-found)
      (list (list :value 'none :title "Aucune entrée trouvée" :disabled t))))

(defun tadidy--search-dim (query)
  "Show the items of the loaded days that QUERY finds, and fade the others.
The found items keep their opacity and are selected: they have the
selection halo.  The other items and their parts fade.  QUERY nil or
empty gives all items their opacity back and clears the selection."
  (let* ((on (and query (not (string-empty-p query))))
         (alpha (or tadidy--search-alpha (setq tadidy--search-alpha (make-hash-table :test #'equal))))
         (rary-inhibit-change-hooks t)
         found)
    (maphash (lambda (id n)
               (let* ((data (plist-get n :data))
                      (owner (if (plist-get data :entry) id (plist-get data :of)))
                      (it (and owner (not (plist-get data :sparkle)) (tadidy--item owner))))
                 (when it
                   (let* ((base (or (plist-get (plist-get (gethash owner tadidy--nodes) :data) :fade) 1.0))
                          (hit (and on (tadidy--search-match-p query (plist-get it :title) (plist-get it :tags))))
                          (to (if (or hit (not on)) base (* 0.25 base)))
                          (from (gethash id alpha base)))
                     (unless (= from to)
                       (rary-fade-node id from to 0.15)
                       (puthash id to alpha))
                     (when (and hit (equal owner id))
                       (push id found))))))
             tadidy--nodes)
    (let ((tadidy--quiet t))
      (rary-select found))))

(defun tadidy--search-update (query)
  "Show the entries that QUERY finds in the search panel and in the view."
  (setq tadidy--search-query query)
  (rary-panel-update (tadidy--search-spec (tadidy--search-rows query)))
  (tadidy--search-dim query))

(defun tadidy--search-go (index)
  "Go to the found heading INDEX of `tadidy--search-found'.
Show its day (see `tadidy-goto'), move the player to its item (see
`tadidy--go'), select the item and show its popover."
  (tadidy--search-dim nil)
  (when-let* ((e (and (integerp index) (nth index tadidy--search-found))))
    (tadidy-goto (calendar-gregorian-from-absolute (plist-get e :abs)))
    (if-let* ((id (seq-find (lambda (id)
                              (when-let* ((m (plist-get (tadidy--item id) :marker)))
                                (and (eq (marker-buffer m) (plist-get e :buffer)) (= m (plist-get e :pos)))))
                            (plist-get (gethash (- (plist-get e :abs) tadidy--origin) tadidy--days) :ids))))
        (progn (tadidy--go id)
               (let ((tadidy--quiet t))
                 (rary-select (list id)))
               (tadidy--popover id))
      (message "« %s » ne se montre pas ce jour-là" (plist-get e :title)))))

(defun tadidy--search-action (action values)
  "Act on the ACTION of the search panel with its VALUES.
A change of the text finds the entries again.  A click on a row, the
button or `RET' goes to the selected entry.  A cancel gives the items
their opacity back."
  (let ((index (alist-get 'hit values)))
    (pcase action
      ('change
       (let ((query (alist-get 'query values)))
         (cond ((not (equal query tadidy--search-query)) (tadidy--search-update query))
               ;; ponytail: the panel gives `change' for a click on a row
               ;; and for the arrows; the mouse event tells them apart.
               ((mouse-event-p last-input-event)
                (rary-hide-panel)
                (tadidy--search-go index)))))
      ('go (tadidy--search-go index))
      (_ (tadidy--search-dim nil)))))

(defun tadidy-search ()
  "Search the entries of all the agenda files by title or tag.
A panel with a field and a list of 12 entries at most shows; the list
changes as you type.  In the view, the items found stay bright and the
others fade.  `RET' or a click on a row goes to the entry: its day,
its item, its popover.  `<escape>' closes the panel."
  (interactive)
  (setq tadidy--search-all (tadidy--search-entries)
        tadidy--search-query "")
  (rary-show-panel (tadidy--search-spec (tadidy--search-rows "") "") #'tadidy--search-action)
  (rary-panel-edit 'query))

;;;;;; Names

(defvar-local tadidy--names-on nil "Non-nil when the key `tadidy-names' shows the titles.")
(defvar-local tadidy--names-held nil "Non-nil while the Alt key is down: the titles show.")
(defvar-local tadidy--names-timer nil "Timer that reads the Alt key, or nil.")
(defvar-local tadidy--names-shown nil
  "The zoom of the titles that show, or nil when they do not show.")
(defvar-local tadidy--names-ids nil "The IDs of the caption nodes of the titles.")

(defconst tadidy--name-char 9.0
  "Estimated width in logical pixels of one character of a title.
A title is bold text of 12 points: 9 pixels covers the wide letters.")

(defconst tadidy--name-line 20 "Height in logical pixels of one line of titles.")

(defconst tadidy--name-gap 6 "Least space in logical pixels between two titles.")

(defun tadidy--name-width (text)
  "Return the estimated width of the title TEXT in logical pixels.
The title has a space at each side."
  (* tadidy--name-char (+ 2 (length text))))

(defun tadidy--names-layout (zoom)
  "Return the places of the titles of the items at ZOOM, without overlap.
A place is (ID TEXT LINE X0 X1 BOTTOM): the item node ID, the text, the
line 0 or 1 below the item, the x range of the text box and the bottom
of the item, in world units.  The items with the same bottom share a
row.  From left to right, a title goes on line 0 when it does not meet
the last title of line 0, else on line 1.  When it meets the two lines,
it goes on the line that ends first, with an ellipsis, and keeps only
the characters that fit; with less than 2 characters, it does not
show.  The widths come from `tadidy--name-width'."
  (let* ((k (if tadidy--screen-text (/ 1.0 zoom) 1.0))
         (gap (* k tadidy--name-gap))
         (rows (make-hash-table :test #'equal))
         places)
    (maphash (lambda (id n)
               (when-let* ((it (plist-get (plist-get n :data) :entry)))
                 (push (list id it (+ (plist-get n :x) (/ (plist-get n :w) 2.0)))
                       (gethash (+ (plist-get n :y) (plist-get n :h)) rows))))
             tadidy--nodes)
    (maphash
     (lambda (bottom row)
       (let ((ends (vector -1.0e+INF -1.0e+INF)))
         (pcase-dolist (`(,id ,it ,cx) (sort row :key #'caddr))
           (let* ((text (truncate-string-to-width (plist-get it :title) 28 nil nil "…"))
                  (half (/ (* k (tadidy--name-width text)) 2))
                  (line (cond ((>= (- cx half) (+ (aref ends 0) gap)) 0)
                              ((>= (- cx half) (+ (aref ends 1) gap)) 1)
                              ((<= (aref ends 0) (aref ends 1)) 0)
                              (t 1))))
             (when (< (- cx half) (+ (aref ends line) gap))
               ;; The free room, centered on the item: keep what fits.
               (let ((chars (- (floor (- cx (aref ends line) gap) (* k tadidy--name-char 0.5)) 2)))
                 (setq text (and (>= chars 2) (truncate-string-to-width text chars nil nil "…"))
                       half (and text (/ (* k (tadidy--name-width text)) 2)))))
             (when text
               (aset ends line (+ cx half))
               (push (list id text line (- cx half) (+ cx half) bottom) places))))))
     rows)
    places))

(defun tadidy--names-apply ()
  "Show the titles of all items, or give them back their usual labels.
The titles show while `tadidy--names-on' or `tadidy--names-held' is
non-nil, out of the week view.  Each title is a caption below its
item, at the place of `tadidy--names-layout': two titles never meet.
The image labels and the label captions of the marks hide during that
time.  The days that load get the titles too: `tadidy--refresh-scene'
calls this function, and a change of the zoom places them again."
  (let* ((on (and (not tadidy--week) (or tadidy--names-on tadidy--names-held)))
         (zoom (nth 2 (rary-view)))
         (k (if tadidy--screen-text (/ 1.0 zoom) 1.0))
         (dark (tadidy--dark-p))
         (rary-inhibit-change-hooks t)
         (rary-fx nil))
    (when (or on tadidy--names-shown)
      (setq tadidy--names-shown (and on zoom))
      (dolist (id tadidy--names-ids)
        (when (rary-node id)
          (rary-delete-node id)))
      (setq tadidy--names-ids nil)
      (maphash (lambda (id n)
                 (when-let* ((node (rary-node id))
                             (text (cond ((string-suffix-p "-mark-label" id) (if on "" (plist-get n :text)))
                                         ((plist-get (plist-get n :data) :entry)
                                          (if on "" (plist-get n :title))))))
                   (if (eq (rary-node-kind node) 'caption)
                       (unless (equal text (rary-node-text node))
                         (rary-update-node id :text text))
                     (unless (equal text (rary-node-title node))
                       (rary-update-node id :title text)))))
               tadidy--nodes)
      (when on
        (let ((nodes (mapcar
                      (pcase-lambda (`(,id ,text ,line ,x0 ,x1 ,bottom))
                        (append
                         (tadidy--caption (concat id "-name") (/ (+ x0 x1) 2.0)
                                          (+ bottom (* k (+ 2 (* line tadidy--name-line))))
                                          (* k tadidy--name-line)
                                          (format "<span size=\"%dpt\" weight=\"bold\" foreground=\"#%06x\" background=\"#%06x\" bgalpha=\"70%%\"> %s </span>"
                                                  (if tadidy--screen-text 12 13) (tadidy--color :label dark)
                                                  (tadidy--color :label-line dark) (tadidy--escape text))
                                          (+ (tadidy--name-width text) 10))
                         (list :data (list :of id))))
                      (tadidy--names-layout zoom))))
          (rary-add-nodes nodes)
          (setq tadidy--names-ids (mapcar (lambda (n) (plist-get n :id)) nodes)))))))

(defun tadidy--names-zoomed ()
  "Place the titles again after a change of the zoom.
This is in `rary-view-changed-hook'."
  (when (and tadidy--names-shown (/= tadidy--names-shown (nth 2 (rary-view))))
    (tadidy--names-apply)))

(defun tadidy-names ()
  "Show the titles of all the items, or hide them.
On a pgtk Emacs, the titles also show while Alt is held down."
  (interactive)
  (setq tadidy--names-on (not tadidy--names-on))
  (tadidy--names-apply)
  (message (if tadidy--names-on "Noms visibles" "Noms cachés")))

(defun tadidy--names-poll (buf)
  "Show the titles in BUF while Alt is held down, and hide them at the release.
This is the function of `tadidy--names-timer'."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      (let ((held (and (seq-intersection '("Alt_L" "Alt_R") (rary-keys-down)) t)))
        (unless (eq held tadidy--names-held)
          (setq tadidy--names-held held)
          (tadidy--names-apply))))))

(defun tadidy--glance-stop ()
  "Cancel the timer of the names.  This is in `kill-buffer-hook'."
  (when (timerp tadidy--names-timer)
    (cancel-timer tadidy--names-timer))
  (setq tadidy--names-timer nil))

(defun tadidy--glance-setup ()
  "Set the hooks of the bands and the timer of the names in the game buffer.
With the key tracking of rary (a pgtk Emacs), a timer reads the Alt key
10 times per second.  This is in `tadidy-mode-hook'."
  (add-hook 'rary-pointer-move-functions #'tadidy--band-hover nil t)
  (add-hook 'rary-view-changed-hook #'tadidy--names-zoomed nil t)
  (add-hook 'kill-buffer-hook #'tadidy--glance-stop nil t)
  (tadidy--glance-stop)
  (when tadidy--tracking
    (setq tadidy--names-timer (run-with-timer 0.1 0.1 #'tadidy--names-poll (current-buffer)))))

(add-hook 'tadidy-mode-hook #'tadidy--glance-setup)
(keymap-set tadidy-mode-map "/" #'tadidy-search)
(keymap-set tadidy-mode-map "v" #'tadidy-names)

;;;;;; Move an entry to another day

(defun tadidy--month-live ()
  "Draw the month view again after a change of Org, when a window shows it.
During a drag, try again later.  See `tadidy--live-update'."
  (when-let* ((buf (and (boundp 'tadidy-month--buffer) (get-buffer tadidy-month--buffer)))
              ((get-buffer-window buf t)))
    (if tadidy--drag-loop
        (tadidy--live-schedule nil)
      (with-current-buffer buf
        (tadidy-month-refresh)))))

(defun tadidy--source-entry (source abs)
  "Return the entry of day ABS with a marker that is the same as SOURCE, or nil.
SOURCE is an entry without a marker, of `tadidy-month-entries'.  The
same entry has the title, the start and the kind of SOURCE."
  ;; ponytail: two entries of a day with the same title, start and kind
  ;; give the first one.  Keep a marker in the month entries if it shows.
  (seq-find (lambda (e) (and (equal (plist-get e :title) (plist-get source :title))
                             (eql (plist-get e :start) (plist-get source :start))
                             (eq (plist-get e :kind) (plist-get source :kind))))
            (tadidy-day-entries (calendar-gregorian-from-absolute abs))))

(defun tadidy--move-entry (source from to)
  "Give the entry SOURCE of the absolute day FROM the absolute day TO.
The time stays.  SOURCE is as in `tadidy--source-entry'.  Save the Org
buffer when it had no changes before.  Return non-nil when Org changed,
else show why in the echo area."
  (let ((entry (tadidy--source-entry source from))
        (date (calendar-gregorian-from-absolute to)))
    (cond ((= from to) nil)
          ((not entry) (message "Entrée introuvable dans Org") nil)
          ((tadidy--refusal entry) (message "%s" (tadidy--refusal entry)) nil)
          (t (let* ((m (plist-get entry :marker))
                    (buf (marker-buffer m))
                    (modified (buffer-modified-p buf))
                    (tadidy--undo-extra nil)
                    (region (org-with-point-at m (tadidy--subtree-region)))
                    (before (tadidy--region-text region))
                    (label (format "Replanifié au %s : %s" (tadidy--short-date date)
                                   (plist-get entry :title))))
               (condition-case err
                   (progn
                     (org-with-point-at m
                       (tadidy--write-time (plist-get entry :kind) (plist-get entry :start)
                                           (plist-get entry :end) date))
                     (unless modified
                       (with-current-buffer buf
                         (save-buffer)))
                     (tadidy--undo-push label region before)
                     (tadidy--toast label t)
                     (message "Replanifié au %s. Dans Org : %s" (tadidy--short-date date)
                              (tadidy--org-hint
                               (format "\\<org-mode-map>\\[%s]"
                                       (tadidy--org-command (plist-get entry :kind)))))
                     t)
                 (error (message "%s" (error-message-string err)) nil)))))))

(defun tadidy--week-drag (event)
  "Drag the image under the press EVENT to another day of the week view.
The image follows the pointer.  At the release, the center of the
image gives the day: its entry gets that day and keeps its time (see
`tadidy--move-entry'), and the week draws again.  Return nil when the
press is not on an image of an entry, or when the pointer did not
move: then the press selects a day."
  (pcase-let* ((`(,px . ,py) (rary--event-xy event))
               (`(,kind ,id . ,_) (rary-hit px py))
               (n (and (eq kind 'node) (gethash id tadidy--nodes)))
               (source (plist-get (plist-get n :data) :source)))
    (when source
      (let* ((w0 (rary-pixel-to-world px py))
             (x (plist-get n :x)) (y (plist-get n :y))
             (rary-inhibit-change-hooks t)
             ;; The live update waits for the end of the drag.
             (tadidy--dragging t)
             (at (tadidy--track-mouse
                  event (lambda (p) (rary-move-node id (+ x (- (car p) (car w0))) (+ y (- (cdr p) (cdr w0))))))))
        (unless (eq at 'click)
          (let* ((from (plist-get (plist-get n :data) :day))
                 (to (and (consp at) (floor (+ x (/ (plist-get n :w) 2.0) (- (car at) (car w0)))
                                            (tadidy--day-width)))))
            (if (and to (<= tadidy--week-first to (+ tadidy--week-first 6))
                     (tadidy--move-entry source (tadidy--k-abs from) (tadidy--k-abs to)))
                (tadidy--build)
              (tadidy--put-back id)))
          t)))))

;;;;; Rituals and the sky of tasks

;; The open tasks without a date float as small clouds high in the sky,
;; above the day at the center of the view.  A drag gives them a date,
;; and a drag of an entry up into the sky takes its dates away.  The
;; morning ritual shows the load of the day, the late tasks and the
;; tasks to plan.  The evening ritual goes through the open entries of
;; the day, one card at a time, and closes the day.  `tadidy-sweep'
;; moves all the late tasks at once, and a toast reminds an entry a few
;; minutes before its start.

(defcustom tadidy-morning-ritual t
  "Non-nil means the morning ritual at the first \\[tadidy] of the day.
The morning ritual is the panel \"Votre journée\", see `tadidy-ritual'.
The day of the last morning ritual is in `tadidy--state-file'."
  :type 'boolean)

(defcustom tadidy-evening-hour 17
  "Hour from which `tadidy-ritual' shows the evening ritual.
Before this hour, it shows the morning ritual."
  :type 'natnum)

(defcustom tadidy-reminder-minutes 10
  "Minutes before the start of an entry when a toast reminds it.
Nil means no reminder.  See `tadidy--remind'."
  :type '(choice (const :tag "Aucun rappel" nil) natnum))

(defvar tadidy--state-file (locate-user-emacs-file "tadidy/state.eld")
  "File of the state of the rituals, a plist (:morning ABS :closed DAYS).
:morning is the absolute day of the last morning ritual, :closed the
absolute days that the evening ritual closed.")

(defvar tadidy--state-cache nil "(FILE . PLIST): the last read of `tadidy--state-file'.")

(defun tadidy--state ()
  "Return the plist of `tadidy--state-file', or nil without a file.
Read the file only when it is not the file of `tadidy--state-cache'.
The file is the value of `tadidy--state-file' in the current buffer:
the film gives the game buffer its own file."
  (let ((file tadidy--state-file))
    (unless (equal (car tadidy--state-cache) file)
      (setq tadidy--state-cache
            (cons file
                  (ignore-errors (with-temp-buffer
                                   (insert-file-contents file)
                                   (read (current-buffer))))))))
  (cdr tadidy--state-cache))

(defun tadidy--state-put (key value)
  "Give KEY the VALUE in the state of the rituals, and write `tadidy--state-file'."
  (let ((state (plist-put (copy-sequence (tadidy--state)) key value))
        (print-length nil)
        (print-level nil))
    (make-directory (file-name-directory tadidy--state-file) t)
    (with-temp-file tadidy--state-file
      (prin1 state (current-buffer)))
    (setcdr tadidy--state-cache state)))

(defun tadidy--closed-p (abs)
  "Return non-nil when the evening ritual closed the absolute day ABS."
  (memq abs (plist-get (tadidy--state) :closed)))

(defun tadidy--today (&optional n)
  "Return the date (MONTH DAY YEAR) of `org-today', plus N days."
  (calendar-gregorian-from-absolute (+ (org-today) (or n 0))))

;;;;;; Sky of tasks

(defconst tadidy--sky-count 8
  "Most tasks with a cloud in the sky.  A cloud \"+N\" gives the others.")

(defconst tadidy--sky-step 84 "Horizontal step between two clouds of the sky.")

(defun tadidy--sky-place (k)
  "Return (CX . BOTTOM), the center x and the bottom of the sky of day K.
CX and BOTTOM are for the clouds of the tasks without a date.  They
are at the top of the start view of day K (see
`tadidy--start-view-of'), 170 pixels below its top: below the date and
its weather, above the clouds of the decor and the platforms, from
y = -1100 to y = -430.  Without a graphic window, or for K nil, they
are above 13:30 at y = -790."
  ;; ponytail: the place comes from the window size when the sky shows:
  ;; a low window puts the sky lower, near the platforms of level 3.
  (pcase (and k (display-graphic-p) (tadidy--start-view-of k))
    (`(,x ,y ,zoom) (cons (+ x (/ (car (tadidy--window-size zoom)) 2.0))
                          (max -1100.0 (min -430.0 (+ y (/ 170.0 zoom))))))
    (_ (cons (tadidy-time-x 810 (or k 0)) -790))))

(defun tadidy--sky-nodes (place tasks)
  "Return the node plists of the sky at PLACE with TASKS.
PLACE is (CX . BOTTOM), see `tadidy--sky-place'.  The first
`tadidy--sky-count' TASKS have a cloud with their image (see
`tadidy-asset-for') at 0.75 of its size, and the others one cloud
\"+N\".  The clouds are in a row centered on CX, one up and one down.
They breathe with the frames of `cloud-puff'.  A node has :data (:sky
INDEX :main ID): INDEX in TASKS, or `more' for the cloud \"+N\", and
ID the node of its popover."
  (let* ((dark (tadidy--dark-p))
         (shown (take tadidy--sky-count tasks))
         (more (- (length tasks) (length shown)))
         (n (+ (length shown) (if (> more 0) 1 0)))
         (cx (car place))
         (bottom (cdr place))
         (place (lambda (i) (+ cx (* tadidy--sky-step (- i (/ (1- n) 2.0))))))
         (cloud (lambda (id x b data)
                  (append (list :id id :kind 'image :x (- x 34) :y (- b 34) :w 68 :h 34 :title ""
                                :image (tadidy-asset-file 'cloud-puff dark) :data data)
                          (tadidy--frame-keys 'cloud-puff dark id))))
         nodes)
    (cl-loop for e in shown
             for i from 0
             do (let* ((x (funcall place i))
                       (b (- bottom (* 14 (% i 2))))
                       (id (format "sky%d" i))
                       (data (list :sky i :main id))
                       (asset (tadidy-asset-for e))
                       (size (tadidy--size asset nil (* 0.75 (tadidy--factor e)))))
                  (push (funcall cloud (concat id "-c") x b data) nodes)
                  (push (append (list :id id :kind 'image :x (- x (/ (car size) 2.0))
                                      :y (- b 14 (cdr size)) :w (car size) :h (cdr size) :title ""
                                      :image (tadidy-asset-file asset dark) :data data)
                                (tadidy--frame-keys asset dark id))
                        nodes)))
    (when (> more 0)
      (let ((x (funcall place (length shown))))
        (push (funcall cloud "sky-more" x bottom (list :sky 'more :main "sky-more")) nodes)
        (push (tadidy--caption "sky-more-n" x (- bottom 28) 20
                               (format "<span size=\"11pt\" weight=\"bold\" foreground=\"#%06x\">+%d</span>"
                                       (tadidy--color :ink) more)
                               60)
              nodes)))
    (nreverse nodes)))

(defun tadidy--sky-show ()
  "Show the open tasks without a date as clouds high in the sky.
See `tadidy--tasks' and `tadidy--sky-nodes'.  The sky is above the day
at the center of the view (`tadidy--seen'): it follows the date at the
top.  Its place is `tadidy--sky-place'.  The clouds are not platforms.
The week view and the places have no sky.  Do nothing when the day,
the tasks and the place did not change."
  (let* ((k (and (not (or tadidy--week tadidy--places)) tadidy--days (or tadidy--seen tadidy--day)))
         (tasks (and k (car (tadidy--tasks))))
         (place (and k (tadidy--sky-place k))))
    (unless (equal (list k tasks place) (take 3 tadidy--sky-shown))
      (let ((old (nth 3 tadidy--sky-shown))
            (nodes (and tasks (tadidy--sky-nodes place tasks)))
            (rary-inhibit-change-hooks t)
            (rary-fx nil))
        (when (member (rary-popover) old)
          (rary-hide-popover))
        (dolist (id old)
          (remhash id tadidy--nodes))
        (rary-delete-nodes (seq-filter #'rary-node old))
        (dolist (n nodes)
          (puthash (plist-get n :id) n tadidy--nodes))
        (rary-add-nodes nodes)
        (setq tadidy--sky-shown (list k tasks place (mapcar (lambda (n) (plist-get n :id)) nodes)))
        (tadidy--raise)))))

(defun tadidy--sky-main (id)
  "Return the node ID of the popover of the sky node ID, or nil for another node."
  (plist-get (plist-get (gethash id tadidy--nodes) :data) :main))

(defun tadidy--sky-entry (id)
  "Return the task of the sky node ID, or nil."
  (let ((i (plist-get (plist-get (gethash id tadidy--nodes) :data) :sky)))
    (and (integerp i) (nth i (nth 1 tadidy--sky-shown)))))

(defun tadidy--sky-popover (id)
  "Show the popover of the sky node ID.
A task has its title and the buttons Planifier aujourd'hui, Choisir
une date and Ouvrir.  The cloud \"+N\" tells that a click lists them."
  (let ((dark (tadidy--dark-p)))
    (if-let* ((e (tadidy--sky-entry id)))
        (tadidy--show-popover
         id (plist-get e :title) "À planifier"
         (tadidy--color (cond ((eq (plist-get e :priority) ?A) :gold)
                              ((eq (tadidy-asset-for e) 'monster) :coral)
                              (t :slate))
                        dark)
         (list (list 'sky-today (tadidy-asset-file 'tb-today dark)
                     (tadidy--tip "Planifier aujourd'hui" nil "\\<org-mode-map>\\[org-schedule]"))
               (list 'sky-date (tadidy-asset-file 'tb-calendar dark) "Choisir une date")
               (list 'sky-open (tadidy-asset-file 'icon-open dark) "Ouvrir")))
      (rary-show-popover id (format "%d autres tâches à planifier"
                                    (- (length (nth 1 tadidy--sky-shown)) tadidy--sky-count))
                         "Clic : les choisir" (tadidy--color :slate dark) nil))))

(defun tadidy--sky-click (id key)
  "Run the button KEY of the popover of the sky node ID.
Return non-nil when ID is a task of the sky."
  (when-let* ((e (tadidy--sky-entry id)))
    (pcase key
      ('sky-today (tadidy--plan e (tadidy--today)))
      ('sky-date (tadidy--triage e 'other #'ignore))
      ('sky-open (rary-text-edit-entry (plist-get e :marker) nil (plist-get e :title) id)))
    t))

(defun tadidy--sky-target (x y)
  "Return the drop target of a task at the world point X, Y.
The value is `sky' above `tadidy--sky-line'; (K) for the day index K
without a time, above the ground zone of `tadidy--target'; (K
. MINUTES) on the road; `out' out of the hours of a day."
  (let ((k (floor x (tadidy--day-width))))
    (cond ((< y (tadidy--sky-line)) 'sky)
          ((< y (- 25 tadidy-float-height)) (list k))
          ((numberp (tadidy--target x y k)) (cons k (tadidy--target x y k)))
          (t 'out))))

(defun tadidy--sky-text (target)
  "Return the text of the drop TARGET of `tadidy--sky-target', for the drag."
  (pcase target
    ('sky "À planifier")
    ('out "hors de la journée")
    (`(,k . ,m) (concat (tadidy--short-date (tadidy--k-date k)) " · "
                        (if m (tadidy--hhmm m) "sans heure")))))

(defun tadidy--sky-drag (event)
  "Drag the cloud of a task of the sky under the press EVENT.
Return nil when the press is not on the sky.  The image and its cloud
follow the pointer, with the target above them (see
`tadidy--sky-target').  A release on the road gives the task a
SCHEDULED on that day at that time; on the zone of the clouds of the
day, a SCHEDULED without a time (see `tadidy--plan').  A release in the
sky, out of the hours or after a key changes nothing.  A click on the
cloud \"+N\" shows the panel of all the tasks, see `tadidy--sky-panel'."
  (pcase-let* ((`(,px . ,py) (rary--event-xy event))
               (`(,kind ,hit . ,_) (rary-hit px py))
               (main (and (eq kind 'node) (tadidy--sky-main hit))))
    (when main
      (select-window (posn-window (event-start event)))
      (rary-hide-popover)
      (let* ((entry (tadidy--sky-entry main))
             (ids (list main (concat main "-c")))
             (n (gethash main tadidy--nodes))
             (w0 (rary-pixel-to-world px py))
             (center (lambda (p) (cons (+ (plist-get n :x) (/ (plist-get n :w) 2.0) (- (car p) (car w0)))
                                       (+ (plist-get n :y) (/ (plist-get n :h) 2.0) (- (cdr p) (cdr w0))))))
             (rary-inhibit-change-hooks t)
             (tadidy--dragging t)
             (at (tadidy--track-mouse
                  event
                  (lambda (p)
                    (when entry
                      (dolist (id ids)
                        (let ((m (gethash id tadidy--nodes)))
                          (rary-move-node id (+ (plist-get m :x) (- (car p) (car w0)))
                                          (+ (plist-get m :y) (- (cdr p) (cdr w0))))))
                      (pcase-let ((`(,x . ,y) (funcall center p)))
                        (tadidy--drag-text x (- y 40) (tadidy--sky-text (tadidy--sky-target x y)))))))))
        (when (rary-node "drag")
          (rary-delete-node "drag"))
        (cond ((eq at 'click)
               (if entry (tadidy--sky-popover main) (tadidy--sky-panel)))
              ((and entry (consp at))
               (pcase (pcase-let ((`(,x . ,y) (funcall center at))) (tadidy--sky-target x y))
                 (`(,k . ,m) (tadidy--plan entry (tadidy--k-date k) m))
                 ('out (tadidy--toast "Hors des heures de la journée : rien ne change")))))
        ;; The nodes go back to the sky; a planned task left it.
        (dolist (id ids)
          (when (rary-node id)
            (tadidy--put-back id)))
        t))))

(defun tadidy--sky-panel ()
  "Show the panel \"À planifier\" of all the tasks without a date.
See `tadidy--pick-panel'."
  (tadidy--pick-panel
   (lambda ()
     (list "À planifier" "Les tâches sans date" nil
           (list (list 'sky "Tâches" (car (tadidy--tasks))))))
   '((today "Aujourd'hui" "a") (tomorrow "Demain" "d") (other "Choisir une date…" "o"))
   (cons "Fermer" #'ignore)))

(defun tadidy--unplan (id)
  "Take the dates of the entry of item ID away: it goes to the sky.
`org-schedule' and `org-deadline' with a prefix argument remove
SCHEDULED and DEADLINE.  A sexp entry, a habit, an entry with an active
timestamp (an appointment) and an entry that is not an open task stay
where they are: a toast tells why.  See `tadidy--change'."
  (let* ((item (tadidy--item id))
         (why (cond ((eq (plist-get item :kind) 'sexp)
                     "Date calculée par une expression : modifiez-la dans Org")
                    ((plist-get item :habit) "Une habitude garde sa date")
                    ((org-entry-get (plist-get item :marker) "TIMESTAMP")
                     "Rendez-vous à date fixe : son horodatage reste, modifiez-le dans Org")
                    ((or (not (plist-get item :todo)) (plist-get item :done))
                     "Seule une tâche ouverte va dans le ciel"))))
    (if why
        (progn (tadidy--put-back id)
               (tadidy--toast why))
      (tadidy--change id (lambda () (org-schedule '(4)) (org-deadline '(4)))
                      (concat "À planifier : " (plist-get item :title)))
      (message "À planifier. Dans Org : C-u %s"
               (substitute-command-keys "\\<org-mode-map>\\[org-schedule]")))))

;;;;;; Plan, drop and pick

(defun tadidy--stamp-minutes (stamp)
  "Return (START . END) of the Org timestamp STAMP, minutes after midnight or nil."
  (if (string-match "\\([0-9]\\{1,2\\}\\):\\([0-9]\\{2\\}\\)\\(?:-\\([0-9]\\{1,2\\}\\):\\([0-9]\\{2\\}\\)\\)?"
                    stamp)
      (let ((minutes (lambda (h m) (+ (* 60 (string-to-number (match-string h stamp)))
                                      (string-to-number (match-string m stamp))))))
        (cons (funcall minutes 1 2) (and (match-beginning 3) (funcall minutes 3 4))))
    (list nil)))

(defun tadidy--move-here (date &optional minutes)
  "Give the entry at point the DATE (MONTH DAY YEAR).
Each SCHEDULED and DEADLINE on or before `org-today' gets DATE, with
its time and its repeater (see `tadidy--write-time').  Without them,
the first active timestamp gets DATE and keeps its time.  Without a
timestamp, the entry gets a SCHEDULED on DATE at MINUTES (minutes after
midnight, or nil for no time)."
  (let ((moved nil))
    (dolist (kind '(scheduled deadline))
      (when-let* ((stamp (org-entry-get nil (if (eq kind 'scheduled) "SCHEDULED" "DEADLINE")))
                  ((<= (org-time-string-to-absolute stamp) (org-today))))
        (pcase-let ((`(,start . ,end) (tadidy--stamp-minutes stamp)))
          (tadidy--write-time kind start end date))
        (setq moved t)))
    (cond (moved)
          ((org-entry-get nil "TIMESTAMP")
           (pcase-let ((`(,start . ,end) (tadidy--stamp-minutes (org-entry-get nil "TIMESTAMP"))))
             (tadidy--retime-stamp start end date)))
          (t (org-schedule nil (tadidy--org-date date minutes))))))

(defun tadidy--plan (entry date &optional minutes)
  "Give the task ENTRY the DATE, see `tadidy--move-here', with undo and toast.
MINUTES is the time of a task without a date.  An error shows in a
toast."
  (condition-case err
      (let ((m (plist-get entry :marker)))
        (unless (and (markerp m) (buffer-live-p (marker-buffer m)))
          (user-error "L'entrée a changé : rien n'est replanifié"))
        (tadidy--change-at m (lambda () (tadidy--move-here date minutes))
                           (concat (format "Planifié au %s" (tadidy--short-date date))
                                   (and minutes (concat " à " (tadidy--hhmm minutes)))
                                   " : " (plist-get entry :title))))
    (error (tadidy--toast (error-message-string err)))))

(defun tadidy--cancel-word (marker)
  "Return the keyword of a dropped task in the file of MARKER, or nil.
It is the first done keyword of `org-todo-keywords' in that file that
is not DONE, for example CANCELLED, CANCELED or ANNULÉ."
  (and (markerp marker) (buffer-live-p (marker-buffer marker))
       (with-current-buffer (marker-buffer marker)
         (seq-find (lambda (k) (not (equal k "DONE"))) org-done-keywords))))

(defun tadidy--drop-task (entry)
  "Drop the task ENTRY: it gets the keyword of `tadidy--cancel-word'.
Without that keyword in its file, archive it (see
`tadidy--archive-here').  With undo and toast."
  (condition-case err
      (let ((m (plist-get entry :marker))
            (title (plist-get entry :title)))
        (unless (and (markerp m) (buffer-live-p (marker-buffer m)))
          (user-error "L'entrée a changé : rien ne change"))
        (if-let* ((word (tadidy--cancel-word m)))
            (tadidy--change-at m (lambda () (org-todo word)) (concat "Abandonné : " title))
          (tadidy--change-at m #'tadidy--archive-here (concat "Archivé : " title))))
    (error (tadidy--toast (error-message-string err)))))

(defun tadidy--triage (entry action then)
  "Run ACTION on the task ENTRY, then call THEN with no argument.
ACTION is `today' or `tomorrow' (see `tadidy--plan'), `other' (a date
of the date panel, see `tadidy--read-date'; a cancel calls nothing),
`drop' (see `tadidy--drop-task') or `keep' (no change)."
  (pcase action
    ('today (tadidy--plan entry (tadidy--today)))
    ('tomorrow (tadidy--plan entry (tadidy--today 1)))
    ('drop (tadidy--drop-task entry)))
  (if (eq action 'other)
      (tadidy--read-date (format "Replanifier « %s »" (plist-get entry :title)) (tadidy--today 1)
                         (lambda (date)
                           (tadidy--plan entry date)
                           (funcall then)))
    (funcall then)))

(defun tadidy--pick-detail (task)
  "Return the detail of the row of TASK in a panel of `tadidy--pick-panel'."
  (pcase (plist-get task :kind)
    ('sky "Sans date")
    (kind (format "%s le %s" (if (eq kind 'deadline) "Échéance" "Prévue")
                  (tadidy--short-date (calendar-gregorian-from-absolute (plist-get task :abs)))))))

(defun tadidy--pick-panel (make actions primary &optional other)
  "Show a panel of lists of tasks, with buttons that act on the chosen task.
MAKE returns (TITLE SUBTITLE ICON GROUPS).  GROUPS is a list of (KEY
LABEL TASKS): a section LABEL with the list KEY of the TASKS, or a dim
text without TASKS.  One task of all the lists is chosen: a choice in
a list clears the choice of the other lists.  ACTIONS are the buttons
below the lists, (ACTION LABEL HINT): see `tadidy--triage'.  The label
of `drop' is Archiver when the file of the task has no keyword of
`tadidy--cancel-word'.  The HINT is also a key.  After an action, the
panel shows the lists of MAKE again.  PRIMARY is (LABEL . FUNCTION):
the primary button (RET) closes the panel and calls FUNCTION in the
board.  OTHER, (LABEL HINT FUNCTION) or nil, is a second button that
does the same."
  (let ((board (current-buffer))
        (cur 0)
        groups tasks)
    (cl-labels
        ((choice (key es base)
           (if (not es)
               (list :type 'text :face 'dim :text "Rien.")
             (list :type 'choice :key key :radio nil
                   :value (and cur (<= base cur) (< cur (+ base (length es))) cur)
                   :rows (seq-map-indexed (lambda (e i) (list :value (+ base i) :title (plist-get e :title)
                                                              :detail (tadidy--pick-detail e)))
                                          es))))
         (spec ()
           (pcase-let ((`(,title ,subtitle ,icon ,gs) (funcall make))
                       (base 0))
             (setq groups gs
                   tasks (mapcan (lambda (g) (copy-sequence (nth 2 g))) gs)
                   cur (and tasks (min (or cur 0) (1- (length tasks)))))
             (let ((task (and cur (nth cur tasks))))
               (list :title title :subtitle subtitle :image icon :width 520
                     :sections
                     (append
                      (mapcar (pcase-lambda (`(,key ,label ,es))
                                (prog1 (list :label label :items (list (choice key es base)))
                                  (setq base (+ base (length es)))))
                              gs)
                      (list (list :items
                                  (list (list :type 'buttons
                                              :buttons
                                              (mapcar (pcase-lambda (`(,key ,label ,hint))
                                                        (list :key key :hint hint :disabled (not task)
                                                              :label (if (and (eq key 'drop) task
                                                                              (not (tadidy--cancel-word
                                                                                    (plist-get task :marker))))
                                                                         "Archiver"
                                                                       label)))
                                                      actions))))))
                     :buttons (append (and other (list (list :key 'other :label (car other) :hint (nth 1 other))))
                                      (list (list :key 'primary :label (car primary) :hint "RET" :primary t)))))))
         (again ()
           (when (buffer-live-p board)
             (with-current-buffer board
               (if (rary-panel)
                   (rary-panel-update (spec))
                 (tadidy--toast-to-echo)
                 (rary-show-panel (spec) #'answer)))))
         (answer (action values)
           (when (buffer-live-p board)
             (with-current-buffer board
               (pcase action
                 ('change
                  (when-let* ((new (seq-find (lambda (v) (and v (not (eql v cur))))
                                             (mapcar (lambda (g) (alist-get (car g) values)) groups))))
                    (setq cur new)
                    (rary-panel-update (spec))))
                 ('primary (funcall (cdr primary)))
                 ('other (funcall (nth 2 other)))
                 ('cancel nil)
                 (_ (when-let* ((task (and cur (nth cur tasks))))
                      (tadidy--triage task action #'again))))))))
      (rary-show-panel (spec) #'answer))))

;;;;;; Morning and evening

(defun tadidy--morning ()
  "Show the morning ritual: the panel \"Votre journée\".
At the top, the load of today and its weather, see `tadidy--weather'.
Then the late tasks and the first 5 tasks without a date (see
`tadidy--tasks'), with the buttons Aujourd'hui, Demain, Autre date… and
Abandonner for the chosen task (see `tadidy--pick-panel').  The button
« Commencer la journée » closes the panel and starts `tadidy-review'.
The button « Ranger la journée dans le palais » puts the tasks of today
in the palace of the day: see `tadidy--tidy-day'."
  (tadidy--pick-panel
   (lambda ()
     (let* ((today (tadidy--today))
            (weather (tadidy--weather (tadidy-day-entries today)))
            (tasks (tadidy--tasks)))
       (list "Votre journée"
             (concat (tadidy--date-text today) " · " (tadidy--load-text (car weather)))
             (and (cdr weather)
                  (tadidy-asset-file (intern (format "weather-%s" (cdr weather))) (tadidy--dark-p)))
             (list (list 'late "En retard" (cdr tasks))
                   (list 'sky "À planifier" (take 5 (car tasks)))))))
   '((today "Aujourd'hui" "a") (tomorrow "Demain" "d") (other "Autre date…" "o") (drop "Abandonner" "x"))
   (cons "Commencer la journée" #'tadidy-review)
   (list "Ranger la journée dans le palais" "p" (lambda () (tadidy--tidy-day (tadidy--today))))))

(defun tadidy--morning-auto ()
  "Show the morning ritual once a day, when `tadidy-morning-ritual' is non-nil.
Note the day in `tadidy--state-file'."
  (when (and tadidy-morning-ritual (not (eql (plist-get (tadidy--state) :morning) (org-today))))
    (tadidy--state-put :morning (org-today))
    (tadidy--morning)))

(defun tadidy--evening ()
  "Show the evening ritual: the open entries of today, one card at a time.
The entries have a TODO keyword, are not done and are not habits.  A
card gives the title, the time and the place in the list (\"2 sur 5\"),
and the buttons Demain, Autre date…, Abandonner (or Archiver, see
`tadidy--drop-task') and Garder.  After the last card, the day is
closed: see `tadidy--close-day'.  Escape stops the ritual."
  (let* ((board (current-buffer))
         (entries (seq-filter (lambda (e) (and (plist-get e :todo) (not (plist-get e :done))
                                               (not (plist-get e :habit))))
                              (tadidy-day-entries (tadidy--today))))
         (n (length entries))
         (i 0))
    (cl-labels
        ((card ()
           (when (buffer-live-p board)
             (with-current-buffer board
               (if (>= i n)
                   (tadidy--close-day)
                 (let ((e (nth i entries)))
                   (tadidy--toast-to-echo)
                   (rary-show-panel
                    (list :title (plist-get e :title)
                          :subtitle (format "%s · %d sur %d" (or (tadidy--when e) "sans heure") (1+ i) n)
                          :image (tadidy-asset-file 'moon (tadidy--dark-p))
                          :width 460
                          :buttons `((:key tomorrow :label "Demain" :hint "d")
                                     (:key other :label "Autre date…" :hint "o")
                                     (:key drop :label ,(if (tadidy--cancel-word (plist-get e :marker))
                                                            "Abandonner"
                                                          "Archiver")
                                           :hint "x")
                                     (:key keep :label "Garder" :hint "RET" :primary t))
                          :footer "Échap : arrêter")
                    #'answer))))))
         (answer (action _values)
           (when (and (memq action '(tomorrow other drop keep)) (buffer-live-p board))
             (with-current-buffer board
               (let ((e (nth i entries)))
                 (setq i (1+ i))
                 (tadidy--triage e action #'card))))))
      (card))))

(defun tadidy--close-day ()
  "Close today: note it in `tadidy--state-file', show « Journée close ».
A closed day that is not accomplished has a moon below its date, see
`tadidy--hud-signs'."
  (let ((today (org-today)))
    (tadidy--state-put :closed (cons today (take 365 (remq today (plist-get (tadidy--state) :closed))))))
  (tadidy--set-hud)
  (apply #'tadidy--toast "Journée close" nil
         (and (tadidy-asset-file 'moon) (list :image (tadidy-asset-file 'moon (tadidy--dark-p))))))

(defun tadidy-ritual ()
  "Show the ritual of the moment of the day.
Before `tadidy-evening-hour', the morning ritual: the load of the day,
the late tasks and the tasks to plan, see `tadidy--morning'.  After
it, the evening ritual: the open entries of today, one card at a time,
see `tadidy--evening'.  In the palace, the review of the memories:
see `tadidy-revise'.  In another place, go back to the road first."
  (interactive)
  (if (eq 'palace (plist-get (car tadidy--places) :kind))
      (tadidy-revise)
    (tadidy--to-road)
    (if (< (decoded-time-hour (decode-time)) tadidy-evening-hour)
        (tadidy--morning)
      (tadidy--evening))))

;;;;;; Sweep

(defun tadidy-sweep ()
  "Show the panel « Grand ménage » with the number of late tasks.
The buttons « Tout à aujourd'hui » and « Tout à demain » move all the
late tasks (see `tadidy--tasks' and `tadidy--move-here'), in one undo
step: one toast, and \\[tadidy-undo] puts them all back."
  (interactive)
  (let* ((board (current-buffer))
         (late (cdr (tadidy--tasks)))
         (n (length late))
         (s (if (= n 1) "" "s")))
    (rary-show-panel
     (list :title "Grand ménage"
           :sections `((:items ((:type text
                                 :text ,(if late (format "%d entrée%s en retard." n s)
                                          "Aucune entrée en retard.")))))
           :buttons (append (and late '((:key today :label "Tout à aujourd'hui" :hint "a")
                                        (:key tomorrow :label "Tout à demain" :hint "d")))
                            '((:key close :label "Fermer" :hint "RET" :primary t))))
     (lambda (action _values)
       (when (and (memq action '(today tomorrow)) (buffer-live-p board))
         (with-current-buffer board
           (let ((date (tadidy--today (if (eq action 'today) 0 1))))
             (tadidy--grouped (format "%d entrée%s replanifiée%s au %s" n s s (tadidy--short-date date))
                              (lambda ()
                                (dolist (task late)
                                  (tadidy--plan task date)))))))))))

;;;;;; Reminder

(defvar-local tadidy--reminded nil
  "Hash table of the entries that had their reminder: (ABS TITLE START) to t.")

(defun tadidy--reminder-start ()
  "Start the timer of `tadidy--remind' at each minute.
Do nothing when `tadidy-reminder-minutes' is nil or the timer runs."
  (when (and tadidy-reminder-minutes (not (timerp tadidy--reminder-timer)))
    (setq tadidy--reminder-timer
          (run-with-timer (- 60 (mod (float-time) 60)) 60 #'tadidy--remind (current-buffer)))))

(defun tadidy--entry-id (entry abs)
  "Return the item ID of ENTRY on the absolute day ABS.
Return nil when the day is not loaded."
  (seq-find (lambda (id) (equal (plist-get (tadidy--item id) :marker) (plist-get entry :marker)))
            (plist-get (gethash (- abs tadidy--origin) tadidy--days) :ids)))

(defun tadidy--reach (entry date)
  "Show DATE and move the player to the item of ENTRY, see `tadidy--go'."
  (let ((abs (calendar-absolute-from-gregorian date)))
    (unless (and (not tadidy--week) (tadidy--entry-id entry abs))
      (tadidy-goto date))
    (when-let* ((id (tadidy--entry-id entry abs)))
      (tadidy--go id))))

(defun tadidy--remind (buf)
  "Remind the next entry of today in the game BUF, when a window shows it.
An entry with a time that is not done, and starts in
`tadidy-reminder-minutes' or less, gets a toast « Dans 10 min : TITRE »
with the button « Y aller » (see `tadidy--reach'), and its item reacts
as when the player is near (see `tadidy--react').  An entry gets one
reminder a day.  This is the function of `tadidy--reminder-timer'."
  (when (and (buffer-live-p buf) tadidy-reminder-minutes (get-buffer-window buf 'visible))
    (with-current-buffer buf
      (pcase-let* ((`(,date . ,now) (tadidy--now))
                   (abs (calendar-absolute-from-gregorian date))
                   (key (lambda (e) (list abs (plist-get e :title) (plist-get e :start)))))
        (unless tadidy--reminded
          (setq tadidy--reminded (make-hash-table :test #'equal)))
        (when-let* ((e (seq-find (lambda (e)
                                   (and (plist-get e :start) (not (plist-get e :done))
                                        (<= 0 (- (plist-get e :start) now) tadidy-reminder-minutes)
                                        (not (gethash (funcall key e) tadidy--reminded))))
                                 (tadidy-day-entries date))))
          (puthash (funcall key e) t tadidy--reminded)
          (tadidy--toast (format "Dans %d min : %s" (- (plist-get e :start) now) (plist-get e :title))
                         nil :action "Y aller" :callback (lambda () (tadidy--reach e date)))
          (when-let* ((id (and (not tadidy--week) (tadidy--entry-id e abs))))
            (tadidy--react id)))))))

;;;;; Week view

;; The week view is a semantic zoom of the road: the camera goes back
;; to show the 7 days from Monday to Sunday.  Each day of the week
;; view is light: a label, up to 6 large images and a gauge, on a
;; simple decor.  The days of the game go away at the start of the
;; zoom out, and come back at the end of the zoom in.

(declare-function tadidy-month-entries "tadidy-month" (days &optional files deadline))
(declare-function tadidy-month-summary "tadidy-month" (entries))
(autoload 'tadidy-month-open-from-road "tadidy-month" nil t)

(defconst tadidy--week-seconds 0.6
  "Time in seconds of the zoom between the game and the week view.")

(defconst tadidy--week-image 760
  "Size in world units of an image of the week view.
The image of a done entry is `tadidy--done-grow' times larger.")

(defconst tadidy--week-step '(980 . 980)
  "Space (DX . DY) between the centers of two images of the week view.
A day has 2 columns and up to 3 rows of images.  The two columns stay
in the middle 1930 units of a day: the zoom limit of rary cuts the
ends of the week in a window of 1600 pixels, but not the images.")

(defconst tadidy--week-ground 0.78
  "Height of the ground in the week view, a part of the window.")

(defun tadidy--monday (k)
  "Return the day index of the Monday on or before day index K."
  (- k (mod (+ (mod (tadidy--k-abs k) 7) 6) 7)))

(defun tadidy--week-images (entries)
  "Return up to 6 images for the ENTRIES of one day, as the month view does.
Each image is (ASSET DONE MARK ENTRY).  First the entries with a mark,
then the done entries (their victory asset), then the monsters, then
the open appointments."
  (let* ((image (lambda (e) (list (tadidy-asset-for e) (plist-get e :done) (plist-get e :mark) e)))
         (rest (seq-remove (lambda (e) (plist-get e :mark)) entries))
         (open (seq-remove (lambda (e) (plist-get e :done)) rest)))
    (take 6 (append (mapcar image (seq-filter (lambda (e) (plist-get e :mark)) entries))
                    (mapcar image (seq-filter (lambda (e) (plist-get e :done)) rest))
                    (mapcar image (seq-filter (lambda (e) (eq (tadidy-asset-for e) 'monster)) open))
                    (mapcar image (seq-filter (lambda (e) (eq (plist-get e :kind) 'timestamp)) open))))))

(defun tadidy--week-height ()
  "Return the height of the week view in world units, 6000 at least.
Without a window, return the height of a window of 950 pixels."
  (max 6000.0 (if-let* ((view (tadidy--week-view-of))) (nth 3 view) 9500.0)))

(defun tadidy--week-rows (count)
  "Return the number of rows of COUNT images in a day of the week view."
  (max 1 (ceiling count 2.0)))

(defun tadidy--load-light (k entries rows)
  "Add the nodes of day K with its ENTRIES, at the level of detail of the week.
The nodes are up to 6 images on the ground, larger than in the game
\(see `tadidy--week-images'), in 2 columns and up to 3 rows, with the
icon of their mark at their top right corner; above
them a label, for example \"Lun 30\"; above the label, the weather of
the load of the day (see `tadidy-month-summary').  ROWS is the number
of rows of the fullest day of the week: the labels of the week are on
one line, just above its highest images.  An accomplished day has a
crown above its weather.  The record of the day has
:lod `week', :ids, :images (the images as (X Y W DONE)), :label-y,
:top (the top of the weather) and :total and :done for the gauge of
`tadidy--week-decor'."
  (let* ((dark (tadidy--dark-p))
         (date (tadidy--k-date k))
         (prefix (tadidy--prefix k))
         (w (tadidy--day-width))
         (xc (+ (* k w) (/ w 2.0)))
         (big (* tadidy--done-grow tadidy--week-image))
         (label-y (- (+ (* (1- rows) (cdr tadidy--week-step)) big 100 300)))
         (top (- label-y 680))
         (summary (tadidy-month-summary entries))
         (images (tadidy--week-images entries))
         (nodes (list (list :id (concat prefix "label") :kind 'caption
                            :x (- xc 900) :y label-y :w 1800 :h 300 :title ""
                            :text (format "<span size=\"150pt\" weight=\"bold\" foreground=\"#%06x\">%s %d</span>"
                                          (tadidy--color (if (= (tadidy--k-abs k)
                                                                (calendar-absolute-from-gregorian
                                                                 (calendar-current-date)))
                                                             :ink :hud)
                                                         dark)
                                          (substring (aref tadidy--day-names (calendar-day-of-week date)) 0 3)
                                          (nth 1 date))
                            :format 'tadidy-markup :data (list :day k))))
         placed)
    (when-let* ((weather (plist-get summary :weather)))
      (push (list :id (concat prefix "weather") :kind 'image :x (- xc 320) :y top
                  :w 640 :h 640 :title ""
                  :image (tadidy-asset-file (intern (format "weather-%s" weather)) dark)
                  :data (list :day k))
            nodes))
    (cl-loop for (asset done mark entry) in images
             for i from 0
             ;; Two images on the ground, then two above them, and so on.
             for row = (/ i 2)
             for count = (min 2 (- (length images) (* 2 row)))
             for col = (- (% i 2) (/ (1- count) 2.0))
             for size = (if done big tadidy--week-image)
             for x = (- (+ xc (* col (car tadidy--week-step))) (/ size 2.0))
             for y = (- (+ size (* row (cdr tadidy--week-step))))
             for id = (format "%sw%d" prefix i)
             do (push (list x y size done) placed)
             (push (append (list :id id :kind 'image
                                 :x x :y y :w size :h size :title "" :image (tadidy-asset-file asset dark)
                                 :data (list :day k :source entry))
                           (tadidy--frame-keys asset dark id))
                   nodes)
             ;; A mark: its icon at the top right corner of the image.
             (when-let* ((icon (and mark (intern (format "mark-%s" mark))))
                         (file (tadidy-asset-file icon dark))
                         (mid (format "%sm%d" prefix i)))
               (push (append (list :id mid :kind 'image :x (+ x size -200) :y (- y 60) :w 260 :h 260
                                   :title "" :image file :data (list :day k))
                             (tadidy--frame-keys icon dark mid))
                     nodes)))
    ;; An accomplished day has a crown above its weather.
    (when (plist-get summary :accomplished)
      (push (list :id (concat prefix "crown") :kind 'image :x (- xc 240) :y (- top 400)
                  :w 480 :h 360 :title "" :image (tadidy-asset-file 'crown dark) :data (list :day k))
            nodes))
    (setq nodes (nreverse nodes))
    (dolist (n nodes)
      (puthash (plist-get n :id) n tadidy--nodes))
    (let ((rary-inhibit-change-hooks t))
      (rary-add-nodes nodes))
    (puthash k (list :lod 'week :ids (mapcar (lambda (n) (plist-get n :id)) nodes)
                     :images (nreverse placed) :label-y label-y :top top
                     :total (plist-get summary :total) :done (plist-get summary :done)
                     :accomplished (plist-get summary :accomplished))
             tadidy--days)))

(defun tadidy--week-decor ()
  "Return the decor of the week view, in the flat style of the game.
Back to front: a light column for each day in the hue of the day,
clouds, a far and a middle range of hills, a hill for each day, a
light box behind the selected day, a gold frame around an
accomplished day, a gold pill behind the label of today, a gold glow
below each done image, the ground of wood with its grass, and a gauge
of the done entries under each day."
  (let* ((dark (tadidy--dark-p))
         (c (lambda (key) (tadidy--color key dark)))
         (w (tadidy--day-width))
         (first tadidy--week-first)
         (a0 (* w first))
         (a1 (* w (+ first 7)))
         (x0 (- a0 1e5))
         (x1 (+ a1 1e5))
         (today (- (calendar-absolute-from-gregorian (calendar-current-date)) tadidy--origin))
         (shift (- (* (tadidy--k-abs first) w) a0))
         items)
    (cl-flet ((add (kind coords fill) (push (list 'back kind coords fill 1.0 'over) items)))
      (dotimes (i 7)
        (let* ((k (+ first i))
               (a (* w k))
               (rand (tadidy--random (tadidy--k-abs k)))
               (day (gethash k tadidy--days))
               (top (or (plist-get day :top) -3000)))
          ;; The sky of the day: a column in its own hue.
          (add 'rect (list (+ a 30) (- top 2000) (+ a w -30) 0 140)
               (list (tadidy--day-hue :sky 14 (tadidy--k-abs k) dark) (if dark 0.5 0.45)))
          ;; Two clouds.
          (dotimes (_ 2)
            (let* ((cx (+ a 300 (* (- w 600) (funcall rand))))
                   (cy (- top 700 (* 1800 (funcall rand))))
                   (s (+ 4.0 (* 2.0 (funcall rand))))
                   (fill (list (funcall c :cloud) (funcall c :cloud-a))))
              (add 'ellipse (list (- cx (* 22 s)) cy (* 16 s) (* 16 s)) fill)
              (add 'ellipse (list (+ cx (* 6 s)) (- cy (* 10 s)) (* 22 s) (* 22 s)) fill)
              (add 'ellipse (list (+ cx (* 32 s)) (+ cy (* 2 s)) (* 14 s) (* 14 s)) fill)
              (add 'rect (list (- cx (* 44 s)) cy (+ cx (* 50 s)) (+ cy (* 18 s)) (* 9 s)) fill)))))
      ;; The far and the middle range: one piece for the week.
      (add 'path (tadidy--hill-path a0 a1 shift '(2600 0.4 (520 1500 0.0) (240 610 1.7)))
           (tadidy--blend a0 a1 (funcall c :slate) (tadidy--hue (funcall c :slate) 40) (funcall c :far-a)))
      (add 'path (tadidy--hill-path a0 a1 shift '(1500 2.2 (320 1150 0.6) (130 470 2.4)))
           (tadidy--blend a0 a1 (funcall c :leaf) (tadidy--hue (funcall c :leaf) 30) (funcall c :mid-a)))
      (dotimes (i 7)
        (let* ((k (+ first i))
               (a (* w k))
               (day (gethash k tadidy--days)))
          ;; The hill of the day.
          (add 'path (append (mapcan (lambda (j)
                                       (list (+ a (* j (/ w 24.0)))
                                             (- (+ 120 (* 900 (sin (* float-pi (/ j 24.0))))))))
                                     (number-sequence 0 24))
                             (list (+ a w) 300 a 300))
               (list (tadidy--day-hue :leaf 7 (tadidy--k-abs k) dark) 1.0))
          (when (= k tadidy--week-day)
            (add 'rect (list (+ a 40) (- (or (plist-get day :top) -3000) 120) (+ a w -40) 520 140)
                 (list (funcall c :cream) (if dark 0.16 0.4))))
          ;; A gold frame around an accomplished day.
          (when (plist-get day :accomplished)
            (let ((y0 (- (plist-get day :top) 200)) (bx0 (+ a 20)) (bx1 (+ a w -20)))
              (dolist (r (list (list bx0 y0 bx1 (+ y0 50)) (list bx0 490 bx1 540)
                               (list bx0 y0 (+ bx0 50) 540) (list (- bx1 50) y0 bx1 540)))
                (add 'rect (append r '(20)) (list (funcall c :gold) 0.95)))))
          (when (= k today)
            (let ((y (or (plist-get day :label-y) -2400))
                  (xc (+ a (/ w 2.0))))
              (add 'ellipse (list xc (+ y 150) 900 900)
                   (list 'radial xc (+ y 150) 900 (funcall c :gold) 0.5 (funcall c :gold) 0.0))
              (add 'rect (list (- xc 620) (+ y 10) (+ xc 620) (+ y 290) 140) (list (funcall c :gold) 1.0))))
          ;; A gold glow at the feet of each done image.
          (pcase-dolist (`(,x ,y ,size ,done) (plist-get day :images))
            (when done
              (let ((cx (+ x (/ size 2.0))) (b (+ y size)))
                (add 'ellipse (list cx b (* 0.75 size) (* 0.22 size))
                     (list 'radial cx b (* 0.75 size) (funcall c :gold) 0.7 (funcall c :gold) 0.0)))))))
      ;; The ground: wood, darker below, a strip of grass and a light edge.
      (add 'rect (list x0 0 x1 1e6 0) (list (funcall c :wood) 1.0))
      (add 'rect (list x0 0 x1 1e6 0)
           (list 'linear 0 0 0 1500 (funcall c :ink) (funcall c :dirt-a0)
                 (funcall c :ink) (funcall c :dirt-a1)))
      (add 'rect (list x0 -2 x1 110 0) (list (funcall c :leaf) 1.0))
      (add 'rect (list x0 -2 x1 16 0) (list (funcall c :cream) 0.35))
      ;; The gauges, in the ground.
      (dotimes (i 7)
        (let* ((day (gethash (+ first i) tadidy--days))
               (total (or (plist-get day :total) 0))
               (gx0 (+ (* w (+ first i)) (/ w 2.0) -800)))
          (when (> total 0)
            (add 'rect (list gx0 260 (+ gx0 1600) 420 80)
                 (list (funcall c (if dark :cream :ink)) (if dark 0.2 0.18)))
            (when (> (plist-get day :done) 0)
              (add 'rect (list gx0 260 (+ gx0 (* 1600 (/ (plist-get day :done) (float total)))) 420 80)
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
  "Return the view (X Y ZOOM HEIGHT) of the 7 days of the week view, or nil.
HEIGHT is the height of the view in world units.  The zoom is at least
0.1, the lowest zoom of rary.  The ground is at `tadidy--week-ground'
of the height: the images, the labels and the weather are above it."
  (when-let* ((win (get-buffer-window nil t)))
    (let* ((w (tadidy--day-width))
           (pw (window-body-width win t))
           (zoom (max 0.1 (/ pw (+ (* 7 w) 300.0))))
           (height (/ (window-body-height win t) zoom)))
      ;; ponytail: under 1700 pixels the zoom of 0.1 cuts a part of
      ;; Monday morning and of Sunday night.  Lower the limit of rary to
      ;; show all of it.  Under 560 pixels of height, the weather of a
      ;; week with 3 rows of images goes out of the top of the view.
      (list (- (* w (+ tadidy--week-first 3.5)) (/ pw 2.0 zoom))
            (- (* tadidy--week-ground height))
            zoom height))))

(defun tadidy--week-show (first)
  "Show the light days of the week that starts on day index FIRST.
The days of the game go away.  The entries come from the cache of the
month view: `tadidy-month-entries'."
  (mapc #'tadidy--unload-day (hash-table-keys tadidy--days))
  (setq tadidy--week-first first)
  (let* ((days (tadidy-month-entries (number-sequence (tadidy--k-abs first) (tadidy--k-abs (+ first 6)))))
         (rows (apply #'max (mapcar (lambda (day) (tadidy--week-rows (length (tadidy--week-images (cdr day)))))
                                    days))))
    (pcase-dolist (`(,abs . ,entries) days)
      (tadidy--load-light (- abs tadidy--origin) entries rows)))
  (tadidy--refresh-scene))

(defun tadidy--week-open ()
  "Show the week view of the day of the player, with a zoom out.
The level of detail changes at the start of the zoom.  In a place, go
back to the road first: see `tadidy--to-road'."
  (require 'tadidy-month)
  (tadidy--to-road)
  (rary-stop-animation 'tadidy-motion)
  (rary-stop-animation 'tadidy-review)
  (rary-stop-animation 'tadidy-burst)
  ;; After the end of the motion loop: its end ends the delay.
  (tadidy--hold-gc-until-rest)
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
  (tadidy--life-clear)
  (tadidy-week-mode 1)
  ;; The labels of the week are small on the screen: no bars.  They
  ;; follow the zoom.
  (rary-set-text-min-px 0)
  (when tadidy--screen-text
    (rary-set-caption-style :screen nil))
  (tadidy--week-show (tadidy--monday tadidy--day))
  (tadidy--set-hud)
  (pcase (tadidy--week-view-of)
    (`(,x ,y ,zoom ,_) (tadidy--glide x y zoom tadidy--week-seconds)))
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
                      (tadidy--camera-target (* (or (tadidy--game-zoom) 1.0) tadidy--zoom-factor))
                    (tadidy--start-view-of k))))
        (if (and rary-animate view (get-buffer-window nil t))
            (progn (apply #'tadidy--glide (append view (list tadidy--week-seconds)))
                   (setq tadidy--week-timer
                         (run-with-timer tadidy--week-seconds nil #'tadidy--week-end (current-buffer) view)))
          (tadidy--week-end (current-buffer) view))))))

(defun tadidy--week-end (buf view)
  "End the week view in BUF: show the days of the game and set VIEW.
VIEW is (X Y ZOOM) or nil."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      (tadidy--hold-gc-until-rest)
      (setq tadidy--week-timer nil
            tadidy--week nil)
      (tadidy-week-mode -1)
      (mapc #'tadidy--unload-day (hash-table-keys tadidy--days))
      (rary-set-text-min-px 4)
      (when tadidy--screen-text
        (rary-set-caption-style :screen t))
      (dolist (d (list (1- tadidy--day) tadidy--day (1+ tadidy--day)))
        (tadidy--load-day d (tadidy-day-entries (tadidy--k-date d))))
      (tadidy--refresh-scene)
      (tadidy--set-hud)
      (when view
        (apply #'tadidy--set-view view))
      (tadidy--sync-later)
      (tadidy--life-wake))))

(defun tadidy--week-select (k)
  "Select day K in the week view.  A day of another week shows that week."
  (when (eq tadidy--week 'open)
    (setq tadidy--week-day k)
    (if (<= tadidy--week-first k (+ tadidy--week-first 6))
        (progn (rary-set-decor (tadidy--week-decor))
               (tadidy--update-toolbar))
      (tadidy--week-show (tadidy--monday k))
      (tadidy--set-hud)
      (pcase (tadidy--week-view-of)
        (`(,x ,y ,zoom ,_) (tadidy--glide x y zoom 0.3))))
    (message "%s" (tadidy--week-describe k))))

(defun tadidy--focus-date ()
  "Return the date of the road: the selected day of the week view, else the
day at the center of the view.  The month view opens on this date."
  (if tadidy--week (tadidy--k-date tadidy--week-day) (tadidy--seen-date)))

(defun tadidy-week ()
  "Show the week of the day of the player, from Monday to Sunday.
In the week view, go back to the game on the selected day."
  (interactive)
  (pcase tadidy--week
    ('nil (tadidy--week-open))
    ('open (tadidy--week-close tadidy--week-day))))

(defun tadidy-zoom-in ()
  "Zoom the game in one step, around the player.
See `tadidy--zoom-step' and `tadidy--zoom-range'.  In the week view,
go back to the game on the selected day."
  (interactive)
  (pcase tadidy--week
    ('nil (tadidy--zoom-step-by 1))
    ('open (tadidy--week-close tadidy--week-day))))

(defun tadidy-zoom-out ()
  "Zoom the game out one step, around the player.
One more step from the lowest zoom shows the week view.  In the week
view, do nothing."
  (interactive)
  (unless tadidy--week
    (tadidy--zoom-step-by -1)))

(defun tadidy-zoom-reset ()
  "Go back to the start zoom of the game.
In the week view, go back to the game on the selected day, at this zoom."
  (interactive)
  (pcase tadidy--week
    ('nil (tadidy--zoom-to 1.0))
    ('open (setq tadidy--zoom-factor 1.0)
           (tadidy--week-close tadidy--week-day))))

(defun tadidy-wheel (event)
  "Zoom with the wheel EVENT, with or without Control, around the pointer.
The wheel up zooms in, the wheel down zooms out: one more step from the
lowest zoom shows the week view.  In the week view, the wheel up goes
back to the game.  Other wheel events pan the view, as `rary-wheel'
does."
  (interactive "e")
  (pcase (and (not (memq 'shift (event-modifiers event))) (event-basic-type event))
    ((and (or 'wheel-down 'mouse-5 'wheel-up 'mouse-4) type)
     (let ((dir (if (memq type '(wheel-up mouse-4)) 1 -1)))
       (pcase tadidy--week
         ;; ponytail: rary has no public function for the canvas pixel of an event.
         ('nil (pcase-let ((`(,px . ,py) (rary--event-xy event)))
                 (tadidy--zoom-step-by dir px py)))
         ('open (when (> dir 0)
                  (tadidy--week-close tadidy--week-day))))))
    ;; ponytail: the pan of rary does not go through `tadidy--put-view':
    ;; the view is on whole pixels again at the next step of the camera.
    ;; Call `tadidy--glide' here if a pan must stay sharp.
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
  "Read a date in the date panel, show its week and select it."
  (interactive)
  (tadidy--read-date "Aller à une semaine" (tadidy--k-date tadidy--week-day)
                     (lambda (date)
                       (tadidy--week-select (- (calendar-absolute-from-gregorian date) tadidy--origin)))))

(defun tadidy-week-open-day ()
  "Go back to the game on the selected day of the week view."
  (interactive)
  (tadidy--week-close tadidy--week-day))

(defun tadidy-week-ignore ()
  "Tell that the keys of the game do not work in the week view."
  (interactive)
  (message "Vue semaine : RET ouvre le jour choisi, w revient au jeu"))

(defun tadidy--week-event-day (event)
  "Return the day index of the week view under the mouse EVENT, or nil.
The toolbar and the popover are above the days: there, the value is nil."
  ;; ponytail: rary has no public function for the canvas pixel of an event.
  (pcase-let* ((`(,px . ,py) (rary--event-xy event))
               (k (floor (car (rary-pixel-to-world px py)) (tadidy--day-width))))
    (and (not (memq (car (rary-hit px py)) '(toolbar popover)))
         (<= tadidy--week-first k (+ tadidy--week-first 6))
         k)))

(defun tadidy-week-mouse (event)
  "Select the day under the mouse press EVENT in the week view.
A drag of an image moves its entry to another day: see
`tadidy--week-drag'.  On the toolbar or the popover, run
`rary-mouse-down': a click on a button runs its command, as in the
game."
  (interactive "e")
  ;; ponytail: rary has no public function for the canvas pixel of an event.
  (pcase-let ((`(,px . ,py) (rary--event-xy event)))
    (if (memq (car (rary-hit px py)) '(toolbar popover))
        (rary-mouse-down event)
      (when-let* ((k (tadidy--week-event-day event)))
        (unless (tadidy--week-drag event)
          (tadidy--week-select k))))))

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
  "<remap> <tadidy-create>" #'tadidy-week-ignore
  "<remap> <tadidy-review>" #'tadidy-week-ignore
  "<remap> <tadidy-ritual>" #'tadidy-week-ignore
  "<remap> <tadidy-sweep>" #'tadidy-week-ignore
  "<remap> <tadidy-delete>" #'tadidy-week-ignore
  "<remap> <tadidy-smaller>" #'tadidy-week-ignore
  "<remap> <tadidy-larger>" #'tadidy-week-ignore
  "<remap> <tadidy-mark>" #'tadidy-week-ignore
  "<remap> <tadidy-open-entry>" #'tadidy-week-ignore
  "<remap> <tadidy-archive>" #'tadidy-week-ignore
  "<remap> <tadidy-reschedule>" #'tadidy-week-ignore
  "<remap> <tadidy-deadline>" #'tadidy-week-ignore
  "<remap> <tadidy-sheet>" #'tadidy-week-ignore
  "<remap> <tadidy-tags>" #'tadidy-week-ignore
  "<remap> <tadidy-priority>" #'tadidy-week-ignore
  "<remap> <tadidy-open-link>" #'tadidy-week-ignore
  "<remap> <tadidy-ctrl-c-ctrl-c>" #'tadidy-week-ignore
  "<remap> <tadidy-move-up>" #'tadidy-week-ignore
  "<remap> <tadidy-move-down>" #'tadidy-week-ignore
  "<remap> <tadidy-refile>" #'tadidy-week-ignore
  "RET" #'tadidy-week-open-day
  "<down-mouse-1>" #'tadidy-week-mouse
  "<mouse-1>" #'ignore
  "<drag-mouse-1>" #'ignore
  "<double-mouse-1>" #'tadidy-week-mouse-open)

(define-minor-mode tadidy-week-mode
  "Minor mode of the week view of the game buffer of `tadidy'.
The week view shows the 7 days of a week, from Monday to Sunday.
Each day has its label (on gold for today), the weather of its load,
up to 6 images (the done entries, larger, then the heavy tasks, then
the appointments) and a gauge of the done entries.

Keys:
- \\[tadidy-week-previous-day] and \\[tadidy-week-next-day] select a day.  \\[tadidy-week-previous-week] and \\[tadidy-week-next-week] show the
  previous and the next week, \\[tadidy-week-today] the week of today, \\[tadidy-week-goto-date] the week of a date.
- \\[tadidy-week-open-day], \\[tadidy-week], \\`+', \\`0' or the wheel up go back to the game on
  the selected day.
- \\[tadidy-month-open-from-road] shows the month of the selected day.
- A click selects a day.  A double click opens it.  A drag of an image
  to another day moves its entry to that day, at the same time.

The game buffer turns this mode on and off itself."
  :lighter " Semaine")

;;;;; Rooms

;; A place is a view of Org under the road, never a base of its own.
;; The player enters a place from an item: the manhole of each day
;; opens the sewer, an entry with subheadings or check boxes opens its
;; workshop.  `tadidy--places' is the stack of the places, the current
;; place first; nil is the road.  A place has a binding: a function
;; from the place to a layout of the same form as `tadidy-layout', so
;; the motion, the popover, the bubble, the sheet, the verbs and the
;; undo work as on the road.  The decor of the place has its own
;; backdrop, ground, colors, objects, light and ambient life.

(defcustom tadidy-rooms-directory (expand-file-name "tadidy/" org-directory)
  "Directory of the Org files of the rooms.
The sewer under the road has a door for each Org file of this
directory.  Tadidy makes the directory when it makes a room."
  :type 'directory)

(defcustom tadidy-room-templates-directory (locate-user-emacs-file "tadidy/templates/")
  "Directory of the room templates of the user.
A file here replaces the template of the package with the same name.
The tile Modèle of the menu of the palace writes here.
See `tadidy--room-templates'."
  :type 'directory)

(defconst tadidy--template-directory
  (expand-file-name "templates" (file-name-directory (macroexp-file-name)))
  "Directory of the room templates of the package.")

(defconst tadidy--place-kinds
  '((sewer tadidy--sewer-layout tadidy--sewer-decor "Souterrain")
    (workshop tadidy--workshop-layout tadidy--workshop-decor nil)
    (palace tadidy--palace-layout tadidy--palace-decor nil)
    (district tadidy--district-layout tadidy--district-decor nil)
    (cave nil tadidy--cave-decor "Grotte"))
  "The kinds of places: (KIND LAYOUT DECOR TITLE).
LAYOUT is a function of the place that returns its layout: a plist
\(:items ITEMS :platforms PLATFORMS :ladders LADDERS :x0 X0 :x1 X1
:ceiling Y0 :bottom Y1 ...) as `tadidy-layout', or nil when the source
of the place is gone.  The view stays from X0 to X1 and from Y0 to Y1,
see `tadidy--camera-target'.  An
item without :marker is not an Org entry: a door or the exit.  DECOR
is a function of the layout, the theme and the start of the node IDs
that returns (:backdrop RECTS :decor ITEMS :nodes NODES :life LIFE),
see `tadidy--place-scene'.  TITLE is the title of the
place in the breadcrumb, nil for the title of its source.  `cave' is
a decor only: a secret place has :look cave, see `tadidy--place-look'.")

(defconst tadidy--place-palettes
  '((sewer
     (light :rock #x2b3240 :wall #x4d5a6e :wall2 #x3c4759 :brick #x63728a :brick2 #x37414f
            :mortar #x343d4b :pillar #x414c5e :floor #x6b7484 :curb #x394150 :water #x2f5f74
            :deep #x1b3442 :foam #x9fc4d4 :lamp #xf3c77a :drop #x9cc3d6 :shade #x0d1118 :hud #xece4d4
            :outline #x2b3240)
     (dark :rock #x161b24 :wall #x2c3442 :wall2 #x222935 :brick #x3d4859 :brick2 #x1f2630
           :mortar #x1e252f :pillar #x262f3d :floor #x454d5b :curb #x20262f :water #x1d3d4c
           :deep #x0f2029 :foam #x6f97a8 :lamp #xf3b847 :drop #x7fa6b8 :shade #x05070b :hud #xece4d4
           :outline #x161b24))
    (workshop
     (light :wall #xd9ac7a :wall2 #xc4915c :plank #x9c6a3e :beam #x6e4529 :post #x82552f
            :floor #xa8703f :floor2 #x7f5230 :window #xfff4d2 :frame #x5e3b22 :ray #xfff1c4
            :wood #x8a5a38 :cream #xfff7ea :shade #x3a2414 :dust #xfff4d2 :hud #xfff7ea
            :outline #x5e3b22)
     (dark :wall #x6e4a32 :wall2 #x553826 :plank #x3f2819 :beam #x2f1c10 :post #x3b2416
           :floor #x5a3a24 :floor2 #x3e2717 :window #xf6c76a :frame #x241509 :ray #xf3b847
           :wood #x5c3a24 :cream #xece4d4 :shade #x0c0703 :dust #xf6d58f :hud #xece4d4
           :outline #x2f1c10))
    (palace
     (light :marble #xe7e1d5 :marble2 #xdbd2c1 :vein #xd8c9ae :ceiling #xd4c8b2 :floor #xe3dacb
            :floor2 #xbbac90 :carpet #xa8443c :gold #xe2b04a :sky #xd7ecf6 :night #x27335e
            :frame #xcdbb98 :shade #x6b5a40 :lamp #xffd98a :dust #xf3c96a :hud #x3a3852
            :outline #xfff7ea)
     (dark :marble #x4b453a :marble2 #x3d382f :vein #x5d5646 :ceiling #x332f27 :floor #x4f483b
           :floor2 #x37312a :carpet #x6e2a26 :gold #xd9a53a :sky #x51657d :night #x161d38
           :frame #x6b604c :shade #x0d0b08 :lamp #xf6c46a :dust #xf6d58f :hud #xece4d4
           :outline #x332f27))
    (palace-library
     (light :ceiling #x3f2a1c :frame #x4a3222 :gold #xc9a050 :shade #x1a100a :wood #x6b4a32
            :wood2 #x563a26 :back #x2e1f15 :shelf #x3f2a1c :book #x9a5548 :brass #xb8913e
            :lamp #xffd98a :floor #x7a5638 :floor2 #x5e412a)
     (dark :ceiling #x24170e :frame #x2c1d12 :gold #xb08a3a :shade #x0a0604 :wood #x3e2a1c
           :wood2 #x2f1f14 :back #x1a110b :shelf #x24170e :book #x6e3e36 :brass #x9a7834
           :lamp #xf6c46a :floor #x4a3322 :floor2 #x36251a))
    (palace-home
     (light :lin #xdccdb8 :sauge #xc5cfba :brume #xc3ccd6 :faience #xd3dde1 :tile #xeef1f2
            :plinth #xf2ece3 :oak #xa87a50 :stone #xc4c9cc :vide #xffffff :shade #x2a241e)
     (dark :lin #x4a4237 :sauge #x3c4639 :brume #x3a424d :faience #x38424a :tile #x4f5960
           :plinth #x55504a :oak #x3a2b1f :stone #x33383c :vide #x1e2227 :shade #x080706))
    (district
     (light :sky #x5f6fae :sky2 #xf6b98c :night #x1b2148 :night2 #x4a3d6b :sun #xffd27a
            :far #xb48e98 :near #x96707e :window #xffe3a3 :walk #xd8cfc2 :curb #xa89d90
            :road #x847b78 :cobble #x968c87 :lamp #xffd27a :leaf #xd9822b :hud #xfff7ea :iron #x77738a
            :outline #x3a4270)
     (dark :sky #x283058 :sky2 #xa8606a :night #x0c1028 :night2 #x2a2442 :sun #xf3b847
           :far #x4b3d55 :near #x3c3046 :window #xf3c06a :walk #x6d665e :curb #x4f4943
           :road #x3d3936 :cobble #x47423f :lamp #xf6c46a :leaf #xc06a2a :hud #xece4d4 :iron #x45425a
           :outline #x1b2148))
    (cave
     (light :rock #x2a1d45 :wall #x4b3470 :wall2 #x2e2148 :stone #x5d4688 :floor #x3d2c5e
            :floor2 #x221838 :crystal #x4fd1c5 :violet #xa78bfa :shade #x120b1f :fly #x8ff5e6
            :hud #xece4d4 :outline #x2a1d45)
     (dark :rock #x170f28 :wall #x31224d :wall2 #x1c1430 :stone #x43316a :floor #x2a1f44
           :floor2 #x140e24 :crystal #x3cb8ad :violet #x8b6fe0 :shade #x07040d :fly #x6fe0d2
           :hud #xece4d4 :outline #x1c1430)))
  "Colors #xRRGGBB of the places, for each kind, in the light and the dark theme.
The sewer is dark in the two themes: lamps light it.  :hud is the color
of the texts of the HUD and :outline their thin outline, a dark tone
of the place.  The light palace has dark texts with a light outline:
its rooms can be light or dark, see `tadidy--palace-decor'.
`palace-library' is the decor `bibliotheque' of a room of the
palace.  `palace-home' has the decors of a house (the color of
the wall of each one, see `tadidy--palace-decor'), the color of
the decor `vide' without TADIDY_COLOR, and :shade, the ink of the
shadows of all the rooms of the palace.")

(defconst tadidy--room-assets
  '((room-manhole 132 36 panel) (room-door 60 60 panel) (room-exit 45 85 panel)
    (palace-exit 90 96 room-exit) (palace-grip 28 720 nil)
    (sewer-door 72 90 panel) (sewer-lamp 30 35 nil) (sewer-pipe 60 87 nil)
    (sewer-grate 80 21 nil) (room-sign 64 40 nil) (tower-base 180 48 nil)
    (tower-floor 180 72 task) (tower-floor-done 180 72 task-done) (tower-roof 180 77 nil)
    (workbench 120 80 nil) (badge-enter 18 18 nil) (sewer-drop 5 8 fx-sparkle)
    (dust-mote 7 7 fx-sparkle) (palace-column 90 306 nil) (palace-arch 204 216 nil)
    (palace-frame 100 86 nil) (palace-pedestal 70 80 nil) (palace-lamp 132 120 nil)
    (district-house-todo 132 132 task) (district-house-doing 132 132 task)
    (district-house-wait 132 132 task) (district-house-done 132 132 task-done)
    (district-street-lamp 44 150 nil) (district-leaf 10 8 fx-confetti-0)
    (room-hatch 110 32 panel) (sewer-crack 72 90 sewer-door)
    (cave-crystal 48 54 nil) (cave-rock 90 50 nil) (cave-glow 120 120 nil)
    (herald 40 70 room-door) (herald-lit 40 70 herald)
    (firefly 6 6 fx-sparkle) (room-hole-front 132 77 nil)
    (room-hatch-slit 120 14 nil))
  "Assets of the places: (ASSET W H FALLBACK).
W and H are the size in world units, with the proportions of the
viewBox of the SVG file: rary keeps the proportions of an image.
While the file of ASSET is missing, the node shows FALLBACK; FALLBACK
nil gives no node.")

(defconst tadidy--tower '(560 180 72 48)
  "The tower of a workshop: (CENTER WIDTH FLOOR BASE).
CENTER is its x, WIDTH the width of a floor, FLOOR the height of a
floor and BASE the height of its base, in world units.")

(defconst tadidy--pass-time 0.3
  "Time in seconds of the player that goes into a place or comes out of it.")

(defconst tadidy--crumb-char 10.5
  "Estimated width in pixels of one character of the title of the HUD.
The title is in bold, 15 points: 9.6 to 10.9 pixels a character on the
screens of the film.")

(defconst tadidy--ceiling -760
  "Y of the ceiling of a place: the view shows the place from the ground to it.")

(defun tadidy--place-zoom (ceiling)
  "Return the zoom where the ground and CEILING are 80% of the window.
CEILING is a y above the ground.  Return nil without a window."
  (when-let* ((win (get-buffer-window nil t)))
    (/ (* 0.8 (window-body-height win t)) (float (- ceiling)))))

(defun tadidy--place-view-width (ceiling)
  "Return the width in world units of the view of a place with CEILING.
See `tadidy--place-zoom'.  Without a window, the window is 16 by 10."
  (if-let* ((win (get-buffer-window nil t))
            ((> (window-body-height win t) 0)))
      (/ (window-body-width win t) (tadidy--place-zoom ceiling))
    (/ (* 1.6 (- ceiling)) 0.8)))

(defconst tadidy--checkbox-re
  "^[ \t]*\\(?:[-+*]\\|[0-9]+[.)]\\)[ \t]+\\[\\([ X-]\\)\\][ \t]*\\(.*\\)$"
  "Regexp of an item of a list with a check box.
Group 1 is the state of the box, group 2 the text.")

(defun tadidy--place-color (kind key dark)
  "Return the color KEY of the place KIND in the theme DARK."
  (plist-get (alist-get (if dark 'dark 'light) (alist-get kind tadidy--place-palettes)) key))

(defun tadidy--room-size (asset)
  "Return the size (W . H) of the place ASSET, see `tadidy--room-assets'."
  (let ((spec (alist-get asset tadidy--room-assets)))
    (cons (nth 0 spec) (nth 1 spec))))

(defun tadidy--room-node (id asset x y dark &rest more)
  "Return the node plist ID of the place ASSET at X, Y in the theme DARK, or nil.
X, Y is the top left corner.  The size comes from `tadidy--room-assets'.
A missing file of ASSET gives its fallback, or no node.  MORE are more
keys of the node."
  (pcase-let* ((`(,w ,h ,fallback) (alist-get asset tadidy--room-assets))
               (shown (if (tadidy-asset-file asset) asset fallback)))
    (when-let* ((file (and shown (tadidy-asset-file shown dark))))
      (append (list :id id :kind 'image :x x :y y :w w :h h :title "" :image file)
              more (tadidy--frame-keys shown dark id)))))

(defun tadidy--room-item (asset x bottom &rest props)
  "Return an item of a place: ASSET at X, on the surface BOTTOM, with PROPS.
The item has :asset, :x, :y, :w, :h and :place t."
  (pcase-let ((`(,w . ,h) (tadidy--room-size asset)))
    (append (list :asset asset :x x :y (- bottom h) :w w :h h :place t) props)))

;;;;;; Read the rooms and the workshops

(defun tadidy--room-files ()
  "Return the Org files of `tadidy-rooms-directory', sorted by name."
  (and (file-directory-p tadidy-rooms-directory)
       (directory-files tadidy-rooms-directory t "\\`[^.#].*\\.org\\'")))

(defun tadidy--room-info (file)
  "Return (TITLE KIND SECRET) of the room FILE.
TITLE is its #+TITLE, else the name of the file.  KIND is the symbol
of its #+TADIDY_ROOM, or nil.  SECRET is non-nil with #+TADIDY_SECRET."
  (with-temp-buffer
    (insert-file-contents file nil 0 4096)
    (let ((case-fold-search t))
      (list (if (re-search-forward "^#\\+TITLE:[ \t]*\\(.*[^ \t\n]\\)" nil t)
                (match-string 1)
              (file-name-base file))
            (progn (goto-char (point-min))
                   (and (re-search-forward "^#\\+TADIDY_ROOM:[ \t]*\\([[:alpha:]]+\\)" nil t)
                        (intern (downcase (match-string 1)))))
            (progn (goto-char (point-min))
                   (and (re-search-forward "^#\\+TADIDY_SECRET:[ \t]*\\(.*\\)$" nil t)
                        (tadidy--secret-value (match-string 1))))))))

(defun tadidy--room-place (file title kind &rest more)
  "Return the place of the room FILE with TITLE and KIND, with the keys MORE.
KIND is the kind of `tadidy--room-info'.  No KIND gives a palace.  A
world (KIND `world', or a file of the list :worlds of the state, see
`tadidy--world-file-p') is a palace with :world t: see
`tadidy--palace-rooms'."
  (let ((world (or (eq kind 'world) (tadidy--world-file-p file))))
    (append (list :kind (if (or world (not kind)) 'palace kind) :source file :title title)
            (and world '(:world t))
            more)))

(defun tadidy--world-p (file)
  "Return non-nil when the room FILE opens as a world: see `tadidy--room-place'."
  (plist-get (tadidy--room-place file nil (nth 1 (tadidy--room-info file))) :world))

(defun tadidy--world-file-p (file)
  "Return non-nil when FILE is in the list :worlds of `tadidy--state-file'."
  (member (expand-file-name file) (mapcar #'expand-file-name (plist-get (tadidy--state) :worlds))))

(defun tadidy--worlds ()
  "Return the files of the list :worlds of the state that exist.
The names are absolute."
  (seq-filter #'file-exists-p (mapcar #'expand-file-name (plist-get (tadidy--state) :worlds))))

(defun tadidy--room-file (path marker)
  "Return the file of the property TADIDY_ROOM PATH of the entry at MARKER.
PATH is relative to the directory of the file of the entry when that
file exists, else to `tadidy-rooms-directory'."
  (let* ((path (string-trim path))
         (own (and marker (buffer-file-name (marker-buffer marker))))
         (here (and own (expand-file-name path (file-name-directory own)))))
    (if (and here (file-exists-p here)) here (expand-file-name path tadidy-rooms-directory))))

(defun tadidy--inner-p ()
  "Return non-nil when the heading at point has a subheading or a check box."
  (save-excursion
    (or (save-excursion (org-goto-first-child))
        (let ((end (save-excursion (outline-next-heading) (point))))
          (forward-line 1)
          (re-search-forward tadidy--checkbox-re end t)))))

(defun tadidy--workshop-read (marker title)
  "Return (FLOORS . CHECKS) of the entry at MARKER, or nil when it is gone.
The entry is gone when its buffer is dead, or when MARKER is not on a
heading with TITLE.  FLOORS are the entries of the direct subheadings,
in the order of the file.  CHECKS are the items with a check box in
the body of the entry: plists with :marker (the start of the line),
:title (the text) and :done (the box is checked)."
  (when (buffer-live-p (marker-buffer marker))
    (org-with-point-at marker
      (when (and (org-at-heading-p)
                 (equal title (substring-no-properties
                               (org-link-display-format (org-get-heading t t t t)))))
        (let ((end (save-excursion (outline-next-heading) (point)))
              (floor (lambda ()
                       (tadidy--entry-here nil nil (org-get-todo-state) nil
                                           (cond ((org-entry-get nil "SCHEDULED") 'scheduled)
                                                 ((org-entry-get nil "DEADLINE") 'deadline)
                                                 (t 'sky)))))
              floors checks)
          (save-excursion
            (forward-line 1)
            (while (re-search-forward tadidy--checkbox-re end t)
              (push (list :marker (copy-marker (line-beginning-position))
                          :title (org-link-display-format (match-string-no-properties 2))
                          :done (equal (match-string 1) "X"))
                    checks)))
          (save-excursion
            (when (org-goto-first-child)
              (push (funcall floor) floors)
              (while (org-get-next-sibling)
                (push (funcall floor) floors))))
          (cons (nreverse floors) (nreverse checks)))))))

;;;;;; Bindings: the layouts of the places

(defun tadidy--exit-item (x &optional asset)
  "Return the exit of a place at X: the item ASSET, `room-exit' by default.
The exit `room-exit' is a ladder to a hole of light: the player goes
up it.  Another exit (the door `palace-exit' of a palace) is a door:
the player goes through it, see `tadidy--pass'."
  (tadidy--room-item (or asset 'room-exit) x 0 :title "Sortie" :exit t
                      :subtitle (format "%s ou %s : retour" (tadidy--key 'tadidy-up)
                                        (tadidy--key 'tadidy-escape))))

(defun tadidy--sewer-layout (_place)
  "Return the layout of the sewer: the exit, a door for each room, and a new door.
The sewer is a corridor of arches of 600 units, 1.5 times as wide as
the view at least.  The doors stand at the center of the arches, from
the second arch.  The rooms are the Org files of
`tadidy-rooms-directory', then the files of the list :worlds of the
state (see `tadidy--worlds') that are not in this directory.  The
door of a file of :worlds has :world-file: its menu can remove it from
the list, see `tadidy--place-item-menu'.  A secret room
\(#+TADIDY_SECRET) has a crack in the wall, hidden until the player
finds it: it opens the cave.  The last door makes a new room: the
panel « Créer » with the tile Palais, see `tadidy--create-panel'."
  (let* ((x 900)
         (w (car (tadidy--room-size 'sewer-door)))
         (items (list (tadidy--exit-item 40)))
         (rooms (tadidy--room-files))
         (worlds (tadidy--worlds)))
    (dolist (file (append rooms (seq-remove (lambda (f) (member f rooms)) worlds)))
      (pcase-let ((`(,title ,kind ,secret) (tadidy--room-info file)))
        (push (append
               (if secret
                   ;; A crack in the wall, hidden until the player finds it.
                   (tadidy--room-item 'sewer-crack (- x (/ w 2)) 0 :title title :subtitle "Fissure"
                                      :secret (abbreviate-file-name file)
                                      :up (tadidy--room-place file title kind :look 'cave))
                 (let ((up (tadidy--room-place file title kind)))
                   (tadidy--room-item 'sewer-door (- x (/ w 2)) 0 :title title
                                      :subtitle (if (plist-get up :world) "Monde" "Salle") :up up)))
               (and (member file worlds) (list :world-file file)))
              items)
        (setq x (+ x 600))))
    (push (tadidy--room-item 'sewer-door (- x (/ w 2)) 0 :title "Nouvelle salle…" :subtitle "Créer une salle"
                              :up 'new-room)
          items)
    (list :items (nreverse items) :platforms nil :ladders nil :x0 0
          :x1 (* 600 (ceiling (max (+ x 600) (* 1.5 (tadidy--place-view-width tadidy--ceiling))) 600))
          :ceiling tadidy--ceiling :bottom 320)))

(defun tadidy--workshop-layout (place)
  "Return the layout of the workshop of PLACE, or nil when its entry is gone.
A tower stands at the center: its base, then a floor for each direct
subheading, from the bottom to the top in the order of the file,
`tower-floor-done' for a done subtask.  Each floor has a platform, and
a ladder goes up to it.  The check boxes of the body are small objects
on the workbench, at the right: its top is a platform.  The layout
also has :tower (CENTER TOP DONE), the center x of the tower, the y
of its top and non-nil when all is done, and :bench (X Y W).  The
workshop is as wide as the view at least; its :ceiling is above the
tower."
  (when-let* ((parts (tadidy--workshop-read (plist-get place :source) (plist-get place :title))))
    (pcase-let* ((floors (car parts))
                 (checks (cdr parts))
                 (`(,tc ,tw ,fh ,base) tadidy--tower)
                 (left (- tc (/ tw 2)))
                 (bx (+ left tw 200))
                 ;; The workbench: images of 120 units, two boxes on each.
                 (bw (* 120 (ceiling (length checks) 2.0)))
                 (items (list (tadidy--exit-item 40)))
                 (platforms nil)
                 (ladders nil)
                 (ceiling nil))
      (cl-loop for f in floors
               for i from 0
               for yb = (- (+ base (* i fh)))
               do (push (append f (list :asset (if (plist-get f :done) 'tower-floor-done 'tower-floor)
                                        :x left :y (- yb fh) :w tw :h fh :index i :floor t :place t
                                        :subtitle (if (plist-get f :done) "Sous-tâche faite" "Sous-tâche")))
                        items)
               (push (list (- left 70) yb (+ tw 140)) platforms)
               (push (list (- left 66) yb (if (= i 0) 0 (+ yb fh))) ladders))
      ;; A check box is a small task on the top of a workbench, at
      ;; y -45 (see `workbench.svg'): two on each, in a row.
      (cl-loop for c in checks
               for j from 0
               do (push (append c (list :asset (if (plist-get c :done) 'task-done 'task)
                                        :x (+ bx (* 120 (/ j 2)) (if (cl-evenp j) 22 70)) :y -77 :w 28 :h 32
                                        :check t :place t
                                        :subtitle (if (plist-get c :done) "Case cochée" "Case à cocher")))
                        items))
      (when checks
        (push (list bx -45 bw) platforms))
      (setq ceiling (min tadidy--ceiling (- (+ base (* (length floors) fh)) 260)))
      (list :items (reverse items)
            :platforms (nreverse platforms)
            :ladders (nreverse ladders)
            :x0 0
            :x1 (max (if checks (+ bx bw 220) (+ left tw 320)) (tadidy--place-view-width ceiling))
            :ceiling ceiling :bottom 300
            :tower (list tc (- (+ base (* (length floors) fh)))
                         (and floors (cl-every (lambda (it) (plist-get it :done)) (append floors checks))
                              t))
            :bench (and checks (list bx -45 bw))))))

(defun tadidy--file-layout (place)
  "Return the layout of the room file of PLACE: its entries in a row, or nil.
Each heading of level 1 of the file :source is an Org object on the
ground, with the image of `tadidy-asset-for', from left to right in the
order of the file.  The room is 1.5 times as wide as the view at
least.  A change of the buffer of the file draws the room again.
Return nil when the file does not exist."
  ;; ponytail: the binding of the sewer for the secret rooms, until
  ;; the bindings of `palace' and `district' exist.
  (when-let* ((file (plist-get place :source))
              ((file-exists-p file))
              ;; The width of the view, in the game buffer.
              (view (tadidy--place-view-width tadidy--ceiling)))
    (with-current-buffer (find-file-noselect file)
      (add-hook 'after-change-functions #'tadidy--source-changed nil t)
      (let ((x 300)
            (items (list (tadidy--exit-item 40))))
        (org-with-wide-buffer
         (org-map-entries
          (lambda ()
            (let* ((e (tadidy--entry-here nil nil (org-get-todo-state) nil 'sky))
                   (asset (tadidy-asset-for e))
                   (size (tadidy--size asset (plist-get e :done) (tadidy--factor e))))
              (push (append e (list :asset asset :x x :y (- (cdr size)) :w (car size) :h (cdr size)))
                    items)
              (setq x (+ x (car size) 180))))
          "LEVEL=1" 'file))
        (list :items (nreverse items) :platforms nil :ladders nil :x0 0
              :x1 (max (+ x 300) (* 1.5 view))
              :ceiling tadidy--ceiling :bottom 320)))))

(defun tadidy--place-read (place)
  "Return the layout of PLACE with its binding, or nil when its source is gone.
A secret room (:look cave) of a kind with no binding yet takes the
binding of a file: see `tadidy--file-layout'."
  (if-let* ((fn (nth 1 (assq (plist-get place :kind) tadidy--place-kinds))))
      (funcall fn place)
    (tadidy--file-layout place)))

(defun tadidy--place-open-p (place)
  "Return non-nil when PLACE can open: its kind has a binding, or it is secret.
See `tadidy--place-kinds' and `tadidy--place-read'."
  (or (nth 1 (assq (plist-get place :kind) tadidy--place-kinds))
      (and (plist-get place :look) (plist-get place :source))))

(defun tadidy--place-look (place)
  "Return the kind of the decor of PLACE: its :look, else its :kind."
  (or (plist-get place :look) (plist-get place :kind)))

;;;;;; Environments: the decor of the places

(defun tadidy--sewer-decor (layout dark prefix)
  "Return the decor of the sewer of LAYOUT in the theme DARK.
See `tadidy--place-kinds'.  A corridor of blue-gray bricks: a pillar
every 600 units with a lamp and its light, an arch of the vault
between two pillars, a pipe and a grate on the quay in each arch, a
quay of stone above the water that runs, a shade below the vault, and
drops that fall.  The vault starts at the :ceiling of LAYOUT.  The node IDs
start with PREFIX.  Each door has a sign above it."
  (let* ((c (lambda (key) (tadidy--place-color 'sewer key dark)))
         (x0 (plist-get layout :x0))
         (x1 (plist-get layout :x1))
         (a (- x0 1500))
         (b (+ x1 1500))
         (top (plist-get layout :ceiling))
         (busy (tadidy--busy layout))
         (rand (tadidy--random 4241))
         (between (lambda (lo hi) (+ lo (* (- hi lo) (funcall rand)))))
         items nodes)
    (cl-flet ((add (kind coords fill &optional (layer 'back))
                (push (list layer kind coords fill 1.0 'over) items))
              (node (name asset x y &rest more)
                (when-let* ((n (apply #'tadidy--room-node (concat prefix "-" name) asset x y dark more)))
                  (push n nodes))))
      ;; Bricks: the mortar lines, and some bricks of another tone.
      (cl-loop for y from (+ top 40) below -30 by 34
               for row from 0
               do (add 'rect (list a y b (+ y 2) 0) (list (funcall c :mortar) 0.8))
               (cl-loop for x from (+ a (* 45 (% row 2))) below b by 90
                        when (< (funcall rand) 0.18)
                        do (add 'rect (list (+ x 2) (+ y 3) (+ x 88) (+ y 33) 3)
                                (list (funcall c (if (< (funcall rand) 0.5) :brick :brick2)) 0.75))))
      ;; Pillars and the arches of the vault between them, with a lamp
      ;; and its light on each pillar, a pipe and a grate in each arch.
      ;; A door stands at the center of an arch, between them.  A pipe
      ;; comes out of the wall low: its water falls on the quay.  The
      ;; grates lie on the quay.
      (cl-loop for px from (* 600 (floor a 600)) to b by 600
               for n from 0
               for ly = (+ top 300)
               do (add 'rect (list (- px 30) top (+ px 30) 0 0) (list (funcall c :pillar) 1.0))
               (add 'rect (list (- px 30) top (- px 24) 0 0) (list (funcall c :brick) 0.5))
               (add 'path (append (list (+ px 30) (- top 300) (+ px 570) (- top 300))
                                  (mapcan (lambda (i)
                                            (let ((u (/ i 16.0)))
                                              (list (- (+ px 570) (* 540 u))
                                                    (+ top 150 (* -130 (sin (* float-pi u)))))))
                                          (number-sequence 0 16)))
                    (list (funcall c :wall2) 1.0))
               (add 'ellipse (list px ly 240 240)
                    (list 'radial px ly 240 (funcall c :lamp) 0.3 (funcall c :lamp) 0.0))
               (add 'ellipse (list px 6 220 22)
                    (list 'radial px 6 220 (funcall c :lamp) 0.35 (funcall c :lamp) 0.0))
               (node (format "lamp%d" n) 'sewer-lamp (- px 15) (- ly 17))
               (node (format "pipe%d" n) 'sewer-pipe (+ px 100) -87)
               (when (cl-oddp n)
                 (node (format "pipe%db" n) 'sewer-pipe (+ px 480) -87))
               (when-let* ((gx (tadidy--free-x busy (+ px 380) 80)))
                 (node (format "grate%d" n) 'sewer-grate gx -21)))
      ;; The quay with its stones, its edge and its curb, then the water
      ;; with streaks.
      (add 'rect (list a 0 b 26 0) (list (funcall c :floor) 1.0))
      (add 'rect (list a 0 b 3 0) (list (funcall c :foam) 0.3))
      (cl-loop for x from (* 80 (floor a 80)) to b by 80
               do (add 'rect (list x 3 (+ x 2) 26 0) (list (funcall c :curb) 0.6)))
      (add 'rect (list a 26 b 34 0) (list (funcall c :curb) 1.0))
      (add 'rect (list a 34 b 300 0) (list 'linear 0 34 0 300 (funcall c :water) 1.0 (funcall c :deep) 1.0))
      (dotimes (_ (round (- b a) 160))
        (let ((x (funcall between a b))
              (y (funcall between 44 200)))
          (add 'rect (list x y (+ x (funcall between 40 140)) (+ y 2) 1) (list (funcall c :foam) 0.22))))
      ;; Above the vault, rock; the shade of the vault and the walls at the ends.
      (add 'rect (list a -1e6 b (- top 300) 0) (list (funcall c :rock) 1.0))
      (add 'rect (list a (- top 300) b (+ top 260) 0)
           (list 'linear 0 top 0 (+ top 260) (funcall c :shade) 0.6 (funcall c :shade) 0.0) 'front)
      (add 'rect (list a -1e6 (- x0 10) 1e6 0) (list (funcall c :wall2) 1.0) 'front)
      (add 'rect (list (+ x1 10) -1e6 b 1e6 0) (list (funcall c :wall2) 1.0) 'front)
      ;; A sign above each door.
      (cl-loop for door in (plist-get layout :items)
               for n from 0
               when (and (plist-get door :up) (not (plist-get door :secret)))
               do (node (format "sign%d" n) 'room-sign (- (+ (plist-get door :x) (/ (plist-get door :w) 2.0)) 32)
                        (- (plist-get door :y) 46) :data (list :of (format "%s%d" prefix n)))))
    (list :backdrop (list (list a -1e6 b top (funcall c :rock) (funcall c :rock))
                          (list a top b 0 (funcall c :wall) (funcall c :wall2))
                          (list a 0 b 1e6 (funcall c :deep) (funcall c :deep)))
          :decor (nreverse items)
          :nodes (nreverse nodes)
          :life (list 'sewer-drop 0.0 620.0 1.4 1.6 (list x0 (+ top 40) x1 (+ top 41)) (funcall c :drop)))))

(defun tadidy--workshop-decor (layout dark prefix)
  "Return the decor of the workshop of LAYOUT in the theme DARK.
See `tadidy--place-kinds'.  A room of warm wood: planks on the walls,
beams and posts, a window with a ray of light and dust in it, a floor
of planks.  The beams are at the :ceiling of LAYOUT.  The node IDs
start with PREFIX.  The tower, the workbench, the platforms and the
ladders are in each decor: see `tadidy--structure'."
  (pcase-let* ((c (lambda (key) (tadidy--place-color 'workshop key dark)))
               (x0 (plist-get layout :x0))
               (x1 (plist-get layout :x1))
               (a (- x0 1500))
               (b (+ x1 1500))
               (wx (+ x0 300))
               ;; The heights of the room follow its ceiling.
               (dy (+ (plist-get layout :ceiling) 900))
               (rand (tadidy--random 7907))
               (items nil) (nodes nil))
    (cl-flet ((add (kind coords fill &optional (layer 'back))
                (push (list layer kind coords fill 1.0 'over) items))
              (node (name asset x y &rest more)
                (when-let* ((n (apply #'tadidy--room-node (concat prefix "-" name) asset x y dark more)))
                  (push n nodes))))
      ;; Planks on the walls, with a few knots.
      (cl-loop for x from a below b by 64
               do (add 'rect (list x (+ dy -860) (+ x 3) 0 0) (list (funcall c :plank) 0.35))
               (when (< (funcall rand) 0.25)
                 (add 'ellipse (list (+ x 30) (+ (+ dy -800) (* 700 (funcall rand))) 6 4)
                      (list (funcall c :plank) 0.5))))
      ;; Beams, posts and braces.
      (add 'rect (list a (+ dy -900) b (+ dy -860) 0) (list (funcall c :beam) 1.0))
      (cl-loop for px from (* 700 (floor a 700)) to b by 700
               do (add 'rect (list (- px 18) (+ dy -860) (+ px 18) 0 0) (list (funcall c :post) 1.0))
               (add 'path (list (+ px 18) (+ dy -860) (+ px 130) (+ dy -860) (+ px 18) (+ dy -748)) (list (funcall c :beam) 1.0))
               (add 'path (list (- px 18) (+ dy -860) (- px 130) (+ dy -860) (- px 18) (+ dy -748)) (list (funcall c :beam) 1.0)))
      ;; The window, its ray of light down to the floor.
      (add 'path (list (- wx 90) (+ dy -510) (+ wx 90) (+ dy -510) (+ wx 610) 0 (+ wx 250) 0)
           (list 'linear wx (+ dy -510) (+ wx 330) 0 (funcall c :ray) 0.4 (funcall c :ray) 0.04))
      (add 'rect (list (- wx 100) (+ dy -760) (+ wx 100) (+ dy -500) 6) (list (funcall c :frame) 1.0))
      (add 'rect (list (- wx 90) (+ dy -750) (+ wx 90) (+ dy -510) 3) (list (funcall c :window) 1.0))
      (add 'rect (list (- wx 3) (+ dy -750) (+ wx 3) (+ dy -510) 0) (list (funcall c :frame) 1.0))
      (add 'rect (list (- wx 90) (+ dy -633) (+ wx 90) (+ dy -627) 0) (list (funcall c :frame) 1.0))
      (add 'ellipse (list wx (+ dy -630) 260 200)
           (list 'radial wx (+ dy -630) 260 (funcall c :window) 0.35 (funcall c :window) 0.0))
      ;; The floor of planks.
      (add 'rect (list a 0 b 3 0) (list (funcall c :cream) 0.3))
      (dolist (y '(22 48))
        (add 'rect (list a y b (+ y 2) 0) (list (funcall c :floor2) 0.8)))
      (cl-loop for x from a below b by 160
               for row from 0
               do (add 'rect (list (+ x (* 80 (% row 2))) 3 (+ x (* 80 (% row 2)) 2) 22 0)
                       (list (funcall c :floor2) 0.6)))
      ;; Platforms of wood, as on the road, and the ladders.
      ;; A shade below the beams, and the walls at the ends.
      (add 'rect (list a (+ dy -900) b (+ dy -600) 0)
           (list 'linear 0 (+ dy -900) 0 (+ dy -600) (funcall c :shade) 0.35 (funcall c :shade) 0.0) 'front)
      (add 'rect (list a -1e6 (- x0 10) 1e6 0) (list (funcall c :wall2) 1.0) 'front)
      (add 'rect (list (+ x1 10) -1e6 b 1e6 0) (list (funcall c :wall2) 1.0) 'front))
    (list :backdrop (list (list a -1e6 b (+ dy -900) (funcall c :beam) (funcall c :beam))
                          (list a (+ dy -900) b 0 (funcall c :wall) (funcall c :wall2))
                          (list a 0 b 1e6 (funcall c :floor) (funcall c :floor2)))
          :decor (nreverse items)
          :nodes (nreverse nodes)
          :life (list 'dust-mote 14.0 -8.0 4.0 2.5 (list wx (+ dy -480) (+ wx 420) -40) (funcall c :dust)))))

(defun tadidy--cave-decor (layout dark prefix)
  "Return the decor of the cave of LAYOUT in the theme DARK.
See `tadidy--place-kinds'.  A cave of violet rock: stalactites below
the :ceiling, a rocky ground, crystals `cave-crystal' on the ground
that move with their halos `cave-glow' and a turquoise light, rocks
`cave-rock', and fireflies in place of the drops.  The node IDs start
with PREFIX."
  (let* ((c (lambda (key) (tadidy--place-color 'cave key dark)))
         (x0 (plist-get layout :x0))
         (x1 (plist-get layout :x1))
         (a (- x0 1500))
         (b (+ x1 1500))
         (top (plist-get layout :ceiling))
         (busy (tadidy--busy layout))
         (rand (tadidy--random 6151))
         (between (lambda (lo hi) (+ lo (* (- hi lo) (funcall rand)))))
         items nodes)
    (cl-flet ((add (kind coords fill &optional (layer 'back))
                (push (list layer kind coords fill 1.0 'over) items))
              (node (name asset x y &rest more)
                (when-let* ((n (apply #'tadidy--room-node (concat prefix "-" name) asset x y dark more)))
                  (push n nodes))))
      ;; Far walls of rock: soft blobs of stone.
      (dotimes (_ (round (- b a) 220))
        (let ((x (funcall between a b))
              (y (funcall between (+ top 80) -80))
              (r (funcall between 60 160)))
          (add 'ellipse (list x y r (* 0.6 r)) (list (funcall c :stone) (funcall between 0.15 0.35)))))
      ;; Stalactites below the ceiling.
      (cl-loop for x from (* 90 (floor a 90)) to b by 90
               do (let ((w (funcall between 30 70))
                        (h (funcall between 60 200)))
                    (add 'path (list (- x w) top (+ x w) top (+ x (funcall between -10 10)) (+ top h))
                         (list (funcall c :wall2) 1.0))))
      (add 'rect (list a -1e6 b (+ top 2) 0) (list (funcall c :rock) 1.0))
      ;; Crystals on the ground with their halo and their light, every
      ;; 500 units.  A crystal and a rock keep away from the objects,
      ;; the ladders and the platforms: see `tadidy--free-x'.
      (cl-loop for x from (* 500 (floor a 500)) to b by 500
               for n from 0
               do (let* ((cx (when-let* ((fx (tadidy--free-x busy (+ x (funcall between 56 396)) 48)))
                               (+ fx 24)))
                         (rx (tadidy--free-x busy (+ x (funcall between 0 60)) 90)))
                    (when cx
                      (add 'ellipse (list cx -40 200 160)
                           (list 'radial cx -40 200 (funcall c :crystal) 0.25 (funcall c :crystal) 0.0))
                      (node (format "glow%d" n) 'cave-glow (- cx 60) -100)
                      (node (format "crystal%d" n) 'cave-crystal (- cx 24) -54))
                    (when rx
                      (node (format "rock%d" n) 'cave-rock rx -50))))
      ;; A rocky ground, and its edge.
      (add 'path (append (list b 400 a 400)
                         (cl-loop for x from (* 40 (floor a 40)) to b by 40
                                  append (list x (funcall between -4 6))))
           (list 'linear 0 0 0 300 (funcall c :floor) 1.0 (funcall c :floor2) 1.0))
      (add 'rect (list a -2 b 2 0) (list (funcall c :violet) 0.35))
      ;; The shade below the ceiling, and the walls at the ends.
      (add 'rect (list a top b (+ top 300) 0)
           (list 'linear 0 top 0 (+ top 300) (funcall c :shade) 0.6 (funcall c :shade) 0.0) 'front)
      (add 'rect (list a -1e6 (- x0 10) 1e6 0) (list (funcall c :wall2) 1.0) 'front)
      (add 'rect (list (+ x1 10) -1e6 b 1e6 0) (list (funcall c :wall2) 1.0) 'front))
    (list :backdrop (list (list a -1e6 b top (funcall c :rock) (funcall c :rock))
                          (list a top b 0 (funcall c :wall2) (funcall c :wall))
                          (list a 0 b 1e6 (funcall c :floor2) (funcall c :floor2)))
          :decor (nreverse items)
          :nodes (nreverse nodes)
          :life (list 'firefly 18.0 -10.0 5.0 1.2 (list x0 (+ top 150) x1 -40) (funcall c :fly)))))

(defun tadidy--structure (layout dark prefix)
  "Return (ITEMS . NODES), the structure of LAYOUT in the theme DARK.
ITEMS are decor items: the platforms and the ladders of wood, as on
the road.  NODES are the base of the tower, its roof when all is done
and the workbench under the check boxes.  Each decor of a place has
them: a workshop in the cave keeps its tower.  The node IDs start with
PREFIX."
  (pcase-let ((c (lambda (key) (tadidy--place-color 'workshop key dark)))
              (`(,tc ,ttop ,all) (plist-get layout :tower))
              (bench (plist-get layout :bench))
              (items nil)
              (nodes nil))
    (cl-flet ((add (coords fill) (push (list 'back 'rect coords fill 1.0 'over) items))
              (node (name asset x y)
                (when-let* ((n (tadidy--room-node (concat prefix "-" name) asset x y dark)))
                  (push n nodes))))
      (pcase-dolist (`(,x ,y ,w) (plist-get layout :platforms))
        (unless (equal (list x y w) bench)
          (add (list x y (+ x w) (+ y 15) 4) (list (funcall c :wood) 1.0))
          (add (list (+ x 2) (+ y 1) (+ x w -2) (+ y 4) 1.5) (list (funcall c :cream) 0.35))
          (add (list (+ x 1) (+ y 10) (+ x w -1) (+ y 15) 2.5) (list (funcall c :shade) 0.3))))
      (pcase-dolist (`(,x ,ltop ,bottom) (plist-get layout :ladders))
        (dolist (rx (list x (+ x 14)))
          (add (list rx (+ ltop 10) (+ rx 4) bottom 2) (list (funcall c :wood) 1.0)))
        (dolist (y (number-sequence (+ ltop 28) (- bottom 6) 22))
          (add (list (+ x 1) y (+ x 17) (+ y 3.5) 1.5) (list (funcall c :wood) 1.0))))
      (when tc
        (node "base" 'tower-base (- tc 90) -48)
        (when all
          (node "roof" 'tower-roof (- tc 90) (- ttop 77))))
      (when bench
        (dotimes (i (/ (nth 2 bench) 120))
          (node (format "bench%d" i) 'workbench (+ (nth 0 bench) (* i 120)) -80))))
    (cons (nreverse items) (nreverse nodes))))

(defun tadidy--busy (layout)
  "Return the ranges (X0 . X1) of LAYOUT where no prop of the ground stands.
They are the objects, the platforms, the ladders, the base of the
tower and the workbench.  See `tadidy--free-x'."
  (append (mapcar (lambda (it) (cons (plist-get it :x) (+ (plist-get it :x) (plist-get it :w))))
                  (plist-get layout :items))
          (mapcar (pcase-lambda (`(,x ,_ ,w)) (cons x (+ x w))) (plist-get layout :platforms))
          (mapcar (lambda (l) (cons (car l) (+ (car l) tadidy-motion-ladder-width))) (plist-get layout :ladders))
          (when-let* ((tc (car (plist-get layout :tower))))
            (list (cons (- tc 90) (+ tc 90))))))

(defun tadidy--free-x (busy x w)
  "Return X, or an x at most 200 units to its right, for a prop W units wide.
The prop keeps 40 units from each range of BUSY (see `tadidy--busy').
Return nil without such an x: the prop does not show."
  (cl-loop for nx from x to (+ x 200) by 20
           unless (seq-some (lambda (r) (and (< (- (car r) 40) (+ nx w)) (< nx (+ (cdr r) 40)))) busy)
           return nx))

(defun tadidy--place-scene (place layout dark)
  "Return the scene of PLACE with LAYOUT in the theme DARK.
The value is (:nodes NODES :backdrop RECTS :decor ITEMS :life LIFE).
A palace has the numbers and the red thread of `tadidy--palace-path'
in NODES and ITEMS, but not during the play of a world (see
`tadidy-play'), and the images of the memories of
`tadidy--palace-memories' in NODES.  A world has the props of its
stage behind its objects: see `tadidy--world-props'.
NODES are the nodes of the decor of the look of PLACE, the nodes of
`tadidy--structure', then a node for each item, with :data (:entry
ITEM).  The ID of item N
of the layout is PREFIX followed by N, with PREFIX \"dK:p\" and K the
day of the player: the sheet and the verbs give it the date of that
day.  An item has no label: its title shows in its popover."
  (let* ((prefix (concat (tadidy--prefix tadidy--day) "p"))
         (decor (funcall (nth 2 (assq (tadidy--place-look place) tadidy--place-kinds)) layout dark prefix))
         (items (cl-loop for it in (plist-get layout :items)
                         for n from 0
                         for id = (format "%s%d" prefix n)
                         for asset = (plist-get it :asset)
                         for spec = (alist-get asset tadidy--room-assets)
                         for shown = (if (or (not spec) (tadidy-asset-file asset)) asset (nth 2 spec))
                         collect (append (list :id id :kind 'image :x (plist-get it :x) :y (plist-get it :y)
                                               :w (plist-get it :w) :h (plist-get it :h) :title ""
                                               :image (tadidy-asset-file shown dark)
                                               :data (list :entry it))
                                         (tadidy--frame-keys shown dark id)))))
    (let* ((structure (tadidy--structure layout dark prefix))
           (palace (eq (plist-get place :kind) 'palace))
           (path (and palace (not tadidy--play) (tadidy--palace-path (plist-get layout :items) prefix dark)))
           (props (tadidy--world-props layout dark prefix)))
      (list :nodes (append (plist-get decor :nodes) (car props) (cdr structure) items
                           (and palace (tadidy--palace-memories (plist-get layout :items) prefix dark))
                           (car path))
            :backdrop (plist-get decor :backdrop)
            :decor (append (plist-get decor :decor) (cdr props) (car structure) (cdr path))
            :life (plist-get decor :life)))))

;;;;;; Draw a place

(defun tadidy--board-clear ()
  "Delete all the nodes of the board and forget the items, the days and the life."
  (rary-hide-popover)
  (tadidy--life-clear)
  (tadidy--motes-clear)
  (let ((rary-inhibit-change-hooks t)
        (rary-fx nil))
    (rary-clear))
  (clrhash tadidy--nodes)
  (tadidy--life-forget)
  (setq tadidy--days (make-hash-table)
        tadidy--secrets nil
        tadidy--sky-shown nil
        tadidy--names-ids nil
        tadidy--at nil
        tadidy--goal nil
        tadidy--handle nil
        tadidy--resizing nil))

(defun tadidy--place-draw (layout &optional back keep)
  "Draw the current place with its LAYOUT on the board.
BACK is the state of `tadidy--places' to give back, else the player
comes out of the exit of LAYOUT and the camera follows it.  KEEP
non-nil keeps the player and the view: a new drawing of the same
place.  Then the current item and the selection stay on their entries.
A new place starts out of the mode Construire: see `tadidy-build'.  A
new world or workshop is dim while the Org clock does not run in it,
see `tadidy--dim-update'; a new drawing keeps the dim layer.  A new
drawing keeps the card of the play of a world too, see `tadidy-play'."
  (unless keep
    (setq tadidy--build-mode nil
          tadidy--tile nil
          tadidy--reorder nil
          tadidy--play nil))
  (let* ((place (car tadidy--places))
         (dark (tadidy--dark-p))
         (scene (tadidy--place-scene place layout dark))
         (nodes (plist-get scene :nodes))
         (marker (lambda (id) (and id (plist-get (tadidy--item id) :marker))))
         (at (and keep (funcall marker tadidy--at)))
         (selected (and keep (funcall marker (tadidy--selected))))
         (old (and keep tadidy--place-layout))
         (exit (seq-find (lambda (it) (plist-get it :exit)) (plist-get layout :items))))
    (tadidy--board-clear)
    (tadidy--secret-hide nodes)
    (dolist (n nodes)
      (puthash (plist-get n :id) n tadidy--nodes))
    (let ((rary-inhibit-change-hooks t))
      (rary-add-nodes nodes)
      (tadidy--secret-dim nodes)
      (rary-set-backdrop (plist-get scene :backdrop))
      (setq tadidy--place-decor (plist-get scene :decor))
      (unless keep
        (setq tadidy--dim (tadidy--dim-target)))
      (rary-set-decor (tadidy--dim-decor)))
    (setq tadidy--place-layout layout
          tadidy--place-life (plist-get scene :life)
          tadidy--world (tadidy--world-of layout))
    (cond (keep)
          (back (setq tadidy--body (tadidy-motion-state-copy (plist-get back :body))))
          (t (setq tadidy--body (tadidy-motion-state-make
                                 :x (+ (plist-get exit :x) (/ (plist-get exit :w) 2.0)))
                   tadidy--look 0.0)))
    (setq tadidy--keys nil tadidy--latch nil)
    (tadidy--fix-body)
    (let ((rary-inhibit-change-hooks t))
      (tadidy--add-player))
    (tadidy--names-apply)
    (tadidy--raise)
    (setq tadidy--at (or (and at (tadidy--marker-id at)) (tadidy--near-item)))
    (when-let* ((id (and selected (tadidy--marker-id selected))))
      (let ((tadidy--quiet t))
        (rary-select (list id))))
    (cond (keep)
          (back (tadidy--set-back-view back))
          ((tadidy--game-zoom)
           (apply #'tadidy--set-view (tadidy--camera-target (* (tadidy--game-zoom)
                                                               (max 1.0 tadidy--zoom-factor))))))
    (when (plist-get tadidy--play :shown)
      (plist-put tadidy--play :nodes nil)
      (tadidy--play-draw (plist-get tadidy--play :u)))
    (tadidy--world-grow nodes old)
    (tadidy--set-hud)
    (tadidy--chrono-timer-start)
    (tadidy--life-wake)))

(defconst tadidy--sketch 0.45
  "Opacity of an object of a world that is not complete: a sketch.")

(defun tadidy--world-grow (nodes old)
  "Show the objects of NODES of a world as sketches or in color, and its growth.
An object that is not complete (see `tadidy--palace-rooms') is a
sketch: it has the opacity `tadidy--sketch'.  rary has no filter of
the colors of a node, so the sketch keeps its colors.  OLD is the
layout of the world before this drawing, or nil for a new place.
With OLD:
- an object that becomes complete goes to its full colors in 0.4 s,
  with a small burst of sparkles;
- a stage up (see `tadidy--palace-layout') gives a halo and the
  toast « Le monde grandit », or at stage 4 the fireworks and the
  banner « Monde accompli » (see `tadidy--fireworks').
A stage down and a new place celebrate nothing."
  (when-let* ((new (plist-get tadidy--place-layout :stage)))
    (let ((done (and old (mapcan (lambda (it) (and (plist-get it :complete) (list (plist-get it :marker))))
                                 (plist-get old :items))))
          (rary-inhibit-change-hooks t))
      (dolist (n nodes)
        (when-let* ((it (plist-get (plist-get n :data) :entry))
                    ((plist-get it :object)))
          (cond ((not (plist-get it :complete))
                 (rary-fade-node (plist-get n :id) tadidy--sketch tadidy--sketch))
                ((and old (not (member (plist-get it :marker) done)))
                 (rary-fade-node (plist-get n :id) tadidy--sketch 1.0 0.4)
                 (tadidy--celebrate (+ (plist-get it :x) (/ (plist-get it :w) 2.0))
                                    (+ (plist-get it :y) (* 0.3 (plist-get it :h)))
                                    'small)))))
      (when-let* ((before (plist-get old :stage))
                  ((> new before))
                  (view (or (tadidy--view-box) (list 0 -760 1600 0))))
        (if (= new 4)
            ;; Lower than on the road: the time bar is at the top.
            (progn (tadidy--fireworks (nth 0 view) (nth 2 view) "Monde accompli" 0.45)
                   (tadidy--toast "Monde accompli"))
          (tadidy--halo (/ (+ (nth 0 view) (nth 2 view)) 2.0) (/ (+ (nth 1 view) (nth 3 view)) 2.0) 400)
          (tadidy--toast "Le monde grandit"))))))

(defun tadidy--place-build (force)
  "Draw the current place again when its layout changed, or when FORCE is non-nil.
When the source of the place is gone, go back to the place below it,
with a toast."
  (let* ((place (car tadidy--places))
         (layout (tadidy--place-read place)))
    (cond ((not layout)
           (tadidy--toast (format "« %s » n'existe plus : retour au lieu précédent"
                                  (plist-get place :title)))
           (tadidy--leave (1- (length tadidy--places))))
          ((or force (not (equal layout tadidy--place-layout)))
           (tadidy--place-draw layout nil t)
           (tadidy--hover (rary-hovered) nil nil)))))

(defun tadidy--set-back-view (back)
  "Give back the view and the camera of BACK, see `tadidy--places'.
The view is the same view of rary as before, not rounded again."
  (rary-stop-animation 'tadidy-view)
  (apply #'rary-set-view (plist-get back :view))
  (setq tadidy--cam (plist-get back :cam)))

(defun tadidy--road-back (back)
  "Draw the road again, with the player and the camera of BACK.
BACK is as in `tadidy--places'.  The origin of
the road does not change: the player gets its place on its day."
  (setq tadidy--dim nil)
  (tadidy--reset (tadidy--k-date 0))
  (let ((x (tadidy-motion-state-x (plist-get back :body))))
    (setq tadidy--body (tadidy-motion-state-copy (plist-get back :body))
          tadidy--focus (tadidy--focus-of x)
          tadidy--day (car tadidy--focus)
          tadidy--date (tadidy--k-date tadidy--day)))
  (tadidy--set-back-view back)
  (tadidy--set-hud)
  (tadidy--sync-window)
  (let ((rary-inhibit-change-hooks t))
    (tadidy--place-player))
  (setq tadidy--at (tadidy--near-item)))

;;;;;; Enter and leave

(defun tadidy--passing-p ()
  "Return non-nil while the player passes to another place.
A pass lasts 3 seconds at most: a transition that never ends does not
keep the keys."
  (and tadidy--passing (< (- (float-time) tadidy--passing) 3.0)))

(defun tadidy--player-at (dy &optional pose)
  "Put the node of the player DY units below its place.
POSE non-nil gives it the image POSE of `tadidy--images'.  The next
`tadidy--place-player' sends all its keys again."
  (when-let* ((node (rary-node "player")))
    (rary-move-node "player" (- (tadidy-motion-state-x tadidy--body) (/ (rary-node-w node) 2.0))
                    (+ (- (tadidy-motion-state-y tadidy--body) (rary-node-h node)) dy))
    (when pose
      (rary-update-node "player" :image (alist-get pose tadidy--images)))
    (setq tadidy--shown nil)))

(defun tadidy--slide (dy0 dy1 a0 a1 key then &optional ladder)
  "Move the player from DY0 to DY1 units below its place.
Fade it from A0 to A1.  LADDER non-nil shows the ladder images of the
player in turn: it climbs.  It takes `tadidy--pass-time' seconds, in
the animation KEY.  Then call THEN."
  (let ((start nil)
        (rary-inhibit-change-hooks t))
    (when (rary-node "player")
      (rary-fade-node "player" a0 a1 tadidy--pass-time))
    (rary-run-animation
     key
     (lambda (now)
       (when now
         (let* ((u (if (= now 1.0e+INF)
                       1.0
                     (min 1.0 (/ (- now (or start (setq start now))) tadidy--pass-time))))
                (dy (+ dy0 (* u (- dy1 dy0))))
                (rary-inhibit-change-hooks t))
           (tadidy--player-at dy (and ladder (if (cl-evenp (floor dy 18)) 'player-walk1 'player-walk2)))
           (or (< u 1.0) (progn (funcall then) nil))))))))

(defun tadidy--walk (x then)
  "Run the player on its surface to X, then call THEN.
The run takes 0.5 to 0.8 times `tadidy--pass-time' seconds (0.15 to
0.25 seconds), with the run images, in the animation `tadidy-pass-walk'."
  (let* ((b tadidy--body)
         (x0 (tadidy-motion-state-x b))
         (s0 (tadidy-motion-state-stride b))
         (dx (- x x0))
         (time (* tadidy--pass-time (min 0.8 (max 0.5 (/ (abs dx) 160.0)))))
         (start nil))
    (if (< (abs dx) 2)
        (funcall then)
      (setf (tadidy-motion-state-dir b) (if (< dx 0) -1 1)
            (tadidy-motion-state-vx b) (/ dx time))
      (rary-run-animation
       'tadidy-pass-walk
       (lambda (now)
         (when now
           (let ((u (if (= now 1.0e+INF)
                        1.0
                      (min 1.0 (/ (- now (or start (setq start now))) time))))
                 (rary-inhibit-change-hooks t))
             (setf (tadidy-motion-state-x b) (+ x0 (* u dx))
                   (tadidy-motion-state-stride b) (+ s0 (abs (* u dx))))
             (when (>= u 1.0)
               (setf (tadidy-motion-state-vx b) 0.0))
             (tadidy--place-player)
             (or (< u 1.0) (progn (funcall then) nil)))))))))

(defun tadidy--pass-x (id)
  "Return the x where the player stands to use item ID.
It is the center of the door of the room of an entry (see
`tadidy-scene'), else the center of the item."
  (if-let* ((door (rary-node (concat id "-door"))))
      (+ (rary-node-x door) (/ (rary-node-w door) 2.0))
    (let ((it (tadidy--item id)))
      (+ (plist-get it :x) (/ (plist-get it :w) 2.0)))))

(defvar-local tadidy--hole nil
  "Non-nil while the ground of the road hides the player in a hole.
See `tadidy--hole-front'.")

(defun tadidy--clip-path (coords x0 y0 x1 y1)
  "Return the polygon COORDS cut to the box X0 Y0 X1 Y1, or nil when empty.
COORDS is (X0 Y0 X1 Y1 ...).  Each side of the box cuts the polygon
in turn (Sutherland-Hodgman)."
  (let ((pts (cl-loop for (x y) on coords by #'cddr collect (cons x y))))
    (pcase-dolist (`(,get ,v ,in) (list (list #'car x0 #'>=) (list #'car x1 #'<=)
                                        (list #'cdr y0 #'>=) (list #'cdr y1 #'<=)))
      (let ((prev (car (last pts)))
            (out nil))
        (dolist (p pts)
          (let ((a (funcall get prev))
                (b (funcall get p)))
            (unless (eq (funcall in a v) (funcall in b v))
              (let ((u (/ (- v a) (float (- b a)))))
                (push (cons (+ (car prev) (* u (- (car p) (car prev))))
                            (+ (cdr prev) (* u (- (cdr p) (cdr prev)))))
                      out)))
            (when (funcall in b v)
              (push p out))
            (setq prev p)))
        (setq pts (nreverse out))))
    (and (cddr pts) (cl-loop for (x . y) in pts append (list x y)))))

(defun tadidy--clip-decor (items x0 y0 x1 y1)
  "Return the parts of the decor ITEMS in the box X0 Y0 X1 Y1.
The parts of the items of the layer `back' go in the layer `front',
above the nodes.  The rectangles,
the ellipses (as polygons of 32 points) and the paths without parallax
are cut to the box.  The lines are left out."
  (cl-loop for (layer kind coords fill parallax op) in items
           ;; The front items stay where they are, above the parts.
           for cut = (and (eq layer 'back) (= parallax 1.0)
                          (pcase kind
                            ('rect (pcase-let ((`(,a ,b ,c ,d) coords))
                                     (let ((a (max a x0)) (b (max b y0)) (c (min c x1)) (d (min d y1)))
                                       (and (< a c) (< b d) (list a b c d 0)))))
                            ('path (tadidy--clip-path coords x0 y0 x1 y1))
                            ('ellipse
                             (pcase-let ((`(,cx ,cy ,rx ,ry) coords))
                               (tadidy--clip-path (cl-loop for i below 32
                                                           for a = (* i (/ float-pi 16))
                                                           append (list (+ cx (* rx (cos a))) (+ cy (* ry (sin a)))))
                                                  x0 y0 x1 y1)))))
           when cut collect (list 'front (if (eq kind 'rect) 'rect 'path) cut fill parallax op)))

(defun tadidy--hole-front (id)
  "Hide the part of the player under the surface in the hole of item ID.
The holes are a manhole or a hatch on the ground of the road, and the
slit of a hatch on a cloud or a platform (`room-hatch-slit').  The
decor of the surface below the hole goes in front of the player, see
`tadidy--clip-decor'.  Above the ground, the node \"hole-front\" is the
front of the rim of the open manhole (`room-hole-front').  Return the
depth of the hole in world units, or nil when ID is not a hole.  A
cloud is thin: the player fades in it.  See `tadidy--hole-close'."
  (when-let* ((it (and id (not tadidy--places) (tadidy--item id)))
              (bottom (+ (plist-get it :y) (plist-get it :h)))
              (depth (pcase (plist-get it :asset)
                       ((and (or 'room-manhole 'room-hatch) (guard (< (abs bottom) 1)))
                        (+ (cdr (tadidy--player-size)) 10))
                       ;; The base of a cloud is 17 units below its surface.
                       ('room-hatch-slit 16))))
    (pcase-let* ((cx (+ (plist-get it :x) (/ (plist-get it :w) 2.0)))
                 (decor (tadidy--window-decor))
                 (`(,vx ,vy ,z) (rary-view))
                 ;; A side of the box on a pixel: no light seam.
                 (snap (lambda (v v0) (+ v0 (/ (fround (* (- v v0) z)) z))))
                 (rary-inhibit-change-hooks t))
      (tadidy--hole-close)
      (setq tadidy--hole t)
      ;; The front items draw in order: the night veil stays above.
      (rary-set-decor (append (tadidy--clip-decor decor (funcall snap (- cx 22) vx) (funcall snap bottom vy)
                                                  (funcall snap (+ cx 22) vx)
                                                  (funcall snap (+ bottom (if (< depth 20) 17 80)) vy))
                              decor))
      (when-let* (((eq 'room-manhole (plist-get it :asset)))
                  (node (tadidy--room-node "hole-front" 'room-hole-front (- cx 66) -77 (tadidy--dark-p))))
        (apply #'rary-add-node node)
        (rary-raise-node "hole-front"))
      depth)))

(defun tadidy--hole-close ()
  "Show the ground of the road as before, see `tadidy--hole-front'."
  (let ((rary-inhibit-change-hooks t))
    (when (rary-node "hole-front")
      (rary-delete-node "hole-front"))
    (when tadidy--hole
      (setq tadidy--hole nil)
      (unless tadidy--places
        (rary-set-decor (tadidy--window-decor))))))

(declare-function rary-run-transition "rary" (kind &rest props))

(defun tadidy--manhole-look (id open)
  "Show the manhole of item ID open when OPEN is non-nil, else closed.
The image `room-manhole-open' has the same hole and the same ground
as `room-manhole', and the same width: it is higher.  Do nothing for
another item, or without the image."
  (when-let* ((n (gethash id tadidy--nodes))
              ((eq 'room-manhole (plist-get (plist-get (plist-get n :data) :entry) :asset)))
              ((rary-node id))
              (file (tadidy-asset-file 'room-manhole-open (tadidy--dark-p))))
    ;; The viewBox of `room-manhole-open' is 110 by 64.
    (let ((rary-inhibit-change-hooks t)
          (bottom (+ (plist-get n :y) (plist-get n :h)))
          (h (* (plist-get n :w) (/ 64 110.0))))
      (if open
          (rary-update-node id :image file :frames nil :y (- bottom h) :h h)
        (rary-update-node id :image (plist-get n :image) :frames (plist-get n :frames)
                          :fps (plist-get n :fps) :phase (plist-get n :phase)
                          :y (plist-get n :y) :h (plist-get n :h))))))

(defun tadidy--secret-value (text)
  "Return non-nil when TEXT, the value of TADIDY_SECRET, says yes.
Nil, an empty text, \"nil\", \"no\" and \"non\" say no."
  (and text (not (member (downcase (string-trim text)) '("" "nil" "no" "non"))) t))

(defun tadidy--found-p (key)
  "Return non-nil when the player found the secret way KEY.
The keys are in the list :found of `tadidy--state-file'."
  (member key (plist-get (tadidy--state) :found)))

(defun tadidy--hatches (layout k)
  "Return the nodes of the hatches of the secret entries of day K with LAYOUT.
A secret entry (property TADIDY_SECRET) with the property TADIDY_ROOM or
with subheadings or check boxes has a hatch `room-hatch' at its right,
on the ground.  On a cloud or a platform, the hatch is a glowing slit
`room-hatch-slit' under the entry, 20 units wider on each side: it
stays on its support.  The nodes go first: the entry draws above
them.  The hatch opens the room of TADIDY_ROOM, else the workshop of
the entry, in the decor of the cave.  Its :secret is the key of
`tadidy--found-p': the file and the title of the entry."
  (cl-loop
   for entry in (plist-get layout :items)
   for n from 0
   for marker = (plist-get entry :marker)
   for room = (plist-get entry :room)
   when (and (plist-get entry :secret) (or room (plist-get entry :inner)) marker)
   collect
   (let* ((file (tadidy--room-file (or room "") marker))
          (info (and room (file-exists-p file) (tadidy--room-info file)))
          (bottom (+ (plist-get entry :y) (plist-get entry :h)))
          (ground (< (abs bottom) 1))
          (asset (if ground 'room-hatch 'room-hatch-slit))
          ;; The slit is 20 units wider than the entry on each side: the
          ;; cloud has `tadidy--room' units there.
          (sw (+ (plist-get entry :w) 40))
          (item (tadidy--room-item
                 asset (if ground
                           (+ (plist-get entry :x) (plist-get entry :w) 24)
                         (- (plist-get entry :x) 20))
                 bottom
                 :title "Passage secret" :subtitle (plist-get entry :title)
                 :secret (format "%s::%s" (abbreviate-file-name (or (buffer-file-name (marker-buffer marker)) ""))
                                 (plist-get entry :title))
                 :down (if room
                           (tadidy--room-place file (or (car info) (plist-get entry :title)) (nth 1 info)
                                               :look 'cave)
                         (list :kind 'workshop :source marker :title (plist-get entry :title) :look 'cave)))))
     (unless ground
       ;; The viewBox of `room-hatch-slit' is 120 by 14.
       (setq item (plist-put (plist-put (plist-put item :w sw) :h (* sw (/ 14 120.0)))
                             :y (- bottom (* sw (/ 14 120.0))))))
     (when-let* ((node (tadidy--room-node (format "%shatch%d" (tadidy--prefix k) n) asset
                                          (plist-get item :x) (plist-get item :y) (tadidy--dark-p)
                                          :data (list :entry item))))
       (plist-put (plist-put node :w (plist-get item :w)) :h (plist-get item :h))))
   into nodes
   finally return (delq nil nodes)))

(defun tadidy--secret-hide (nodes)
  "Return NODES, with the secret ways that the player did not find hidden.
Such a node has :data (:hidden ITEM) in place of (:entry ITEM): it is
not an item, so no popover and no verb finds it.  Its ID goes in
`tadidy--secrets'.  See `tadidy--secret-dim'."
  (dolist (n nodes)
    (when-let* ((it (plist-get (plist-get n :data) :entry))
                (key (plist-get it :secret))
                ((stringp key))
                ((not (tadidy--found-p key))))
      (setq n (plist-put n :data (list :hidden it)))
      (push (plist-get n :id) tadidy--secrets)))
  nodes)

(defun tadidy--secret-dim (nodes)
  "Make the hidden secret ways of NODES transparent, see `tadidy--secret-hide'."
  (dolist (n nodes)
    (when (plist-get (plist-get n :data) :hidden)
      (rary-fade-node (plist-get n :id) 0.0 0.0))))

(defun tadidy--secrets-near ()
  "Reveal the hidden secret ways at less than 120 units from the player.
This runs in the motion loop while `tadidy--secrets' is non-nil.  See
`tadidy--secret-found'."
  (let ((x (tadidy-motion-state-x tadidy--body))
        (y (tadidy-motion-state-y tadidy--body)))
    (dolist (id tadidy--secrets)
      (when-let* ((n (gethash id tadidy--nodes))
                  (dx (- (+ (plist-get n :x) (/ (plist-get n :w) 2.0)) x))
                  (dy (- (+ (plist-get n :y) (plist-get n :h)) y))
                  ((< (+ (* dx dx) (* dy dy)) 14400)))
        (tadidy--secret-found id)))))

(defun tadidy--secret-found (id)
  "Reveal the secret way of node ID: it becomes an item, and stays found.
A halo `cave-glow' flashes and a few sparkles fly; the way fades in.
The key goes in the list :found of `tadidy--state-file'.  A toast
says « Passage secret trouvé »."
  (let* ((n (gethash id tadidy--nodes))
         (it (plist-get (plist-get n :data) :hidden))
         (key (plist-get it :secret))
         (cx (+ (plist-get n :x) (/ (plist-get n :w) 2.0)))
         (cy (+ (plist-get n :y) (/ (plist-get n :h) 2.0)))
         (rary-inhibit-change-hooks t))
    (setq tadidy--secrets (delete id tadidy--secrets))
    (plist-put n :data (list :entry it))
    (unless (tadidy--found-p key)
      (tadidy--state-put :found (cons key (plist-get (tadidy--state) :found))))
    (when (rary-node id)
      (rary-fade-node id 0.0 1.0 0.6))
    (tadidy--halo cx cy 60)
    (tadidy--celebrate cx cy 'small)
    (tadidy--toast "Passage secret trouvé")))

(defun tadidy--halo (cx cy r)
  "Flash the halo `cave-glow' of radius R at the world point CX, CY.
The halo fades out in one second, then goes away."
  (let ((glow (format "secret-glow-%d" (cl-incf tadidy--fx-count)))
        (start nil)
        (rary-inhibit-change-hooks t))
    (when-let* ((node (tadidy--room-node glow 'cave-glow (- cx r) (- cy r) (tadidy--dark-p))))
      (apply #'rary-add-node (plist-put (plist-put node :w (* 2 r)) :h (* 2 r)))
      (rary-fade-node glow 1.0 0.0 1.0)
      ;; The halo goes away after its fade.
      (rary-run-animation
       (cons 'tadidy-glow glow)
       (lambda (now)
         (let ((rary-inhibit-change-hooks t)
               (rary-fx nil))
           (if (and now (/= now 1.0e+INF) (< (- now (or start (setq start now))) 1.0))
               t
             (when (rary-node glow)
               (rary-delete-node glow))
             nil)))))))

(defun tadidy--pass (from to out switch &optional from-id to-id then)
  "Change the place with SWITCH, a function that draws the new place.
THEN, a function or nil, runs at the end of the pass.
Without `rary-run-transition', call SWITCH at once.  Else the pass is a
short scene:

- The way in (OUT nil) from item FROM-ID: the player runs to the
  place where it uses the item (see `tadidy--pass-x').  On a manhole
  or a hatch, the manhole opens and the player goes down the ladder
  into the hole, behind its front edge (see `tadidy--hole-front'); in
  the slit of a cloud, it fades too.  Else it fades in front of the
  item.
- The way out (OUT non-nil) by the exit FROM-ID: the player runs to
  the exit and goes up its ladder to the light, and fades.  The door
  of a palace (`palace-exit') has no ladder: the player fades in front
  of it.  Without FROM-ID, it fades where it is.

Then an iris closes on the world point FROM, SWITCH draws the new place
while the screen is covered, and the iris opens on the world point TO.
On the way in, the player comes down the ladder of the exit of the new
place, or shows in front of its door.  On the way out, it comes up the
ladder of the hole of item TO-ID, behind its front edge, and the
manhole closes; else it shows where it is.  During the pass, the keys
of the game do not move the player, and a second pass does nothing."
  (cond
   ((tadidy--passing-p) nil)
   ((not (fboundp 'rary-run-transition)) (funcall switch) (when then (funcall then)))
   (t
    (let* ((buf (current-buffer))
           (h (cdr (tadidy--player-size)))
           ;; The feet at the top of the ladder of an exit.  A door has no ladder.
           (top (lambda () (when-let* ((it (seq-find (lambda (it) (plist-get it :exit))
                                                     (plist-get tadidy--place-layout :items)))
                                       ((eq (plist-get it :asset) 'room-exit)))
                             (- 20 (plist-get it :h)))))
           (shadow (lambda (a0 a1)
                     (when (rary-node "shadow")
                       (let ((rary-inhibit-change-hooks t))
                         (rary-fade-node "shadow" a0 a1 0.15)))))
           (end (lambda ()
                  (setq tadidy--passing nil)
                  (tadidy--hole-close)
                  (tadidy--manhole-look to-id nil)
                  (let ((rary-inhibit-change-hooks t))
                    (tadidy--place-player))
                  (funcall shadow 0.0 1.0)
                  (when then (funcall then))))
           (iris
            (lambda ()
              (rary-run-transition
               'iris :x (car from) :y (cdr from) :x2 (car to) :y2 (cdr to)
               :midpoint
               (lambda ()
                 (when (buffer-live-p buf)
                   (with-current-buffer buf
                     (funcall switch)
                     (tadidy--hole-close)
                     (let ((rary-inhibit-change-hooks t))
                       (rary-fade-node "shadow" 0.0 0.0)
                       (rary-fade-node "player" 0.0 0.0)
                       (if out
                           (tadidy--manhole-look to-id t)
                         (tadidy--player-at (or (funcall top) 0) 'player-walk1))))))
               :done
               (lambda ()
                 (when (buffer-live-p buf)
                   (with-current-buffer buf
                     ;; ponytail: the ground in front hides the captions of
                     ;; the hole too, during the climb only.  Give the
                     ;; captions a layer above the decor if it shows.
                     (let ((d (and out (tadidy--hole-front to-id))))
                       (cond ((not out)
                              (tadidy--slide (or (funcall top) 0) 0 0.0 1.0 'tadidy-pass-in end
                                             (and (funcall top) t)))
                             (d (tadidy--slide d 0 (if (< d h) 0.0 1.0) 1.0 'tadidy-pass-in end t))
                             (t (tadidy--slide 0 0 0.0 1.0 'tadidy-pass-in end))))))))))
           (item (and from-id (tadidy--item from-id)))
           (depth nil))
      (rary-stop-animation 'tadidy-motion)
      (rary-hide-popover)
      (setq tadidy--passing (float-time)
            tadidy--goal nil
            tadidy--keys nil)
      (tadidy--walk
       (if item (tadidy--pass-x from-id) (tadidy-motion-state-x tadidy--body))
       (lambda ()
         (funcall shadow 1.0 0.0)
         (cond ((and out item)
                (tadidy--slide 0 (or (funcall top) 0) 1.0 0.0 'tadidy-pass-out iris (and (funcall top) t)))
               ((and (not out) (progn (tadidy--manhole-look from-id t)
                                      (setq depth (tadidy--hole-front from-id))))
                ;; A cloud is thin: the player fades in its hole.
                (tadidy--slide 0 depth 1.0 (if (< depth h) 0.0 1.0) 'tadidy-pass-out
                               (lambda ()
                                 (let ((rary-inhibit-change-hooks t))
                                   (rary-fade-node "player" 0.0 0.0))
                                 (tadidy--hole-close)
                                 (funcall iris))
                               t))
               (t (tadidy--slide 0 0 1.0 0.0 'tadidy-pass-out iris)))))))))

(defun tadidy--item-point (id)
  "Return the center (X . Y) of item ID, else of the player."
  (if-let* ((it (and id (tadidy--item id))))
      (cons (+ (plist-get it :x) (/ (plist-get it :w) 2.0)) (+ (plist-get it :y) (/ (plist-get it :h) 2.0)))
    (cons (tadidy-motion-state-x tadidy--body) (- (tadidy-motion-state-y tadidy--body) 30))))

(defun tadidy--opens (item &optional way)
  "Return what ITEM opens with the key WAY, `down' or `up', or nil.
WAY nil takes the place of `down', else of `up': RET, the bubble and
the menu.  The value is a place (see `tadidy--places'), `exit' for the
exit of a place, or `new-room' for the door of a new room.  With
`down': the place of :down (the manhole), else the workshop of an
entry with subheadings or check boxes.  With `up': the place of :up (a
door), the exit, else the room of the property TADIDY_ROOM.  A secret
entry (:secret) opens only by its hatch, see `tadidy--hatches'."
  (let ((down (or (plist-get item :down)
                  (and (plist-get item :inner) (plist-get item :marker) (not (plist-get item :secret))
                       (list :kind 'workshop :source (plist-get item :marker)
                             :title (plist-get item :title)))))
        (up (or (plist-get item :up)
                (and (plist-get item :exit) 'exit)
                (when-let* ((room (and (not (plist-get item :secret)) (plist-get item :room))))
                  (list :kind 'room :source (tadidy--room-file room (plist-get item :marker))
                        :title (plist-get item :title))))))
    (pcase way
      ('down down)
      ('up up)
      (_ (or down up)))))

(defun tadidy--use (id &optional way)
  "Use item ID with the key WAY: enter its place, leave, or make a room.
See `tadidy--opens'.  Return non-nil when the item has a use."
  (pcase (tadidy--opens (tadidy--item id) way)
    ('nil nil)
    ('exit (tadidy-leave) t)
    ('new-room (tadidy--create-panel 'palace) t)
    (place (tadidy--enter place id) t)))

(defun tadidy--use-at (way)
  "Use the item near the player with the key WAY, see `tadidy--use'.
Return non-nil when the player stands on the ground near an item with
a use for WAY."
  (and tadidy--at (not (tadidy--passing-p))
       (eq (tadidy-motion-state-mode tadidy--body) 'ground)
       (tadidy--item tadidy--at)
       (tadidy--use tadidy--at way)))

(defun tadidy--to-sewer (k)
  "Go down to the sewer by the manhole of the day of the player.
In the week view, go back to the game on day K first, at once.  The
player uses the manhole as \\<tadidy-mode-map>\\[tadidy-down] on it does, see `tadidy--use'.
Without a manhole, enter the sewer at once."
  (when (eq tadidy--week 'open)
    (let ((rary-animate nil))
      (tadidy--week-close k)))
  (let ((manhole (concat (tadidy--prefix tadidy--day) "manhole")))
    (unless (and (tadidy--item manhole) (tadidy--use manhole))
      (tadidy--enter (list :kind 'sewer)))))

(defun tadidy--enter (place &optional from then)
  "Enter PLACE from item FROM: put it on top of `tadidy--places' and draw it.
FROM nil is the player.  THEN, a function or nil, runs in the place
at the end of the pass.  See `tadidy--pass'.  The place keeps the
player and the camera when it opens, for the exit.  A room of the
property TADIDY_ROOM (kind `room') gets the kind of its file, `palace'
by default, and the title of its file (see `tadidy--room-info' and
`tadidy--room-place').  A
place of a kind that is not open yet (see `tadidy--place-open-p'), or
a room without its file, shows a toast; from the road, it opens the
sewer."
  ;; The room of a property TADIDY_ROOM has the kind of its file.
  (when-let* (((eq 'room (plist-get place :kind)))
              (file (plist-get place :source))
              ((file-readable-p file)))
    (pcase-let ((`(,title ,kind) (tadidy--room-info file)))
      (setq place (append (tadidy--room-place file title kind) place))))
  (if (not (tadidy--place-open-p place))
      (progn
        (unless tadidy--places
          (tadidy--enter (list :kind 'sewer) from))
        (tadidy--toast "Salle bientôt disponible"))
    (let* ((place (append (list :title (or (plist-get place :title)
                                           (nth 3 (assq (plist-get place :kind) tadidy--place-kinds))))
                          place))
           (layout (tadidy--place-read place))
           (exit (seq-find (lambda (it) (plist-get it :exit)) (plist-get layout :items))))
      (when layout
        (tadidy--pass (tadidy--item-point from)
                      (cons (+ (plist-get exit :x) (/ (plist-get exit :w) 2.0))
                            (+ (plist-get exit :y) (/ (plist-get exit :h) 2.0)))
                      nil
                      (lambda ()
                        ;; The player and the camera after its run to FROM.
                        (push (append place (list :back (list :body (tadidy-motion-state-copy tadidy--body)
                                                              :view (rary-view) :cam tadidy--cam
                                                              :from from
                                                              :entry (plist-get (tadidy--item from) :marker))))
                              tadidy--places)
                        (tadidy--place-draw layout))
                      from nil then)))))

(defun tadidy--leave (depth &optional now)
  "Leave the places down to DEPTH places on the stack: 0 is the road.
See `tadidy--leave-places' for NOW.  When the Org clock runs in a world
or a workshop that the player leaves, a panel asks first, unless NOW
is non-nil: see `tadidy--chrono-exit-panel'."
  (unless (and (not now) (tadidy--chrono-exit-panel depth))
    (tadidy--leave-places depth now)))

(defun tadidy--leave-places (depth &optional now)
  "Leave the places down to DEPTH places on the stack: 0 is the road.
The player and the camera get their places of before.  NOW non-nil
changes the place at once, with no transition.  A review of the
palace and the play of a world stop: see `tadidy-revise' and
`tadidy-play'."
  (setq tadidy--revise nil
        tadidy--play nil)
  (let ((n (length tadidy--places)))
    (when (< -1 depth n)
      (let* ((back (plist-get (nth (- n depth 1) tadidy--places) :back))
             (body (plist-get back :body))
             (switch (lambda ()
                       (setq tadidy--places (nthcdr (- n depth) tadidy--places))
                       (let ((layout (and tadidy--places (tadidy--place-read (car tadidy--places)))))
                         (cond (layout (tadidy--place-draw layout back))
                               ;; The source of the place below is gone too: the road.
                               (tadidy--places
                                (let ((first (car (last tadidy--places))))
                                  (setq tadidy--places nil)
                                  (tadidy--road-back (plist-get first :back))))
                               (t (tadidy--road-back back)))))))
        (if now
            (funcall switch)
          ;; Near the exit, the player goes up its ladder: the iris
          ;; closes on the light at its top, or on the center of a door.
          (let* ((exit (seq-find (lambda (id) (plist-get (tadidy--item id) :exit))
                                 (hash-table-keys tadidy--nodes)))
                 (it (and exit (tadidy--item exit)))
                 (cx (and it (+ (plist-get it :x) (/ (plist-get it :w) 2.0))))
                 (near (and cx (eq (tadidy-motion-state-mode tadidy--body) 'ground)
                            (< (abs (- cx (tadidy-motion-state-x tadidy--body))) 160))))
            (tadidy--pass (if near
                              (cons cx (+ (plist-get it :y)
                                          (if (eq (plist-get it :asset) 'room-exit) 15 (/ (plist-get it :h) 2.0))))
                            (tadidy--item-point nil))
                          (cons (tadidy-motion-state-x body) (- (tadidy-motion-state-y body) 30))
                          t switch (and near exit) (plist-get back :from))))))))

(defun tadidy-leave ()
  "Leave the current place: go back to the place below it, or to the road."
  (interactive)
  (if tadidy--places
      (tadidy--leave (1- (length tadidy--places)))
    (message "Vous êtes sur la route")))

(defun tadidy--to-road ()
  "Go back to the road at once, with no transition, when the player is in a place."
  (when tadidy--places
    (tadidy--leave 0 t)))

;;;;;; Breadcrumb and help

(defun tadidy--crumbs ()
  "Return the titles of the breadcrumb: the date of the road, then the places."
  (cons (tadidy--date-text (tadidy--seen-date))
        (mapcar (lambda (p) (plist-get p :title)) (reverse tadidy--places))))

(defun tadidy--crumbs-cut (crumbs max)
  "Return CRUMBS with MAX characters at most, \" › \" between them included.
First the titles of the middle become \"…\", from the second one,
then the last title ends with \"…\".  The first title (the date)
stays.  The value can be longer than MAX: then the date and the last
title do not fit."
  (let* ((cut (copy-sequence crumbs))
         (size (lambda () (length (string-join cut " › "))))
         (i 1))
    (while (and (> (funcall size) max) (< i (1- (length cut))))
      (setf (nth i cut) "…")
      (cl-incf i))
    (let ((room (- max (- (funcall size) (length (car (last cut)))))))
      (when (and (> (funcall size) max) (cdr cut) (>= room 4))
        (setcar (last cut) (truncate-string-to-width (car (last cut)) room nil nil "…"))))
    cut))

(defun tadidy--crumbs-fit (crumbs)
  "Return CRUMBS, cut so that the centered title fits in the window.
The title has its own line below the toolbar (see
`tadidy--title-top') and a margin of 24 pixels on each side.  See
`tadidy--crumbs-cut'.  When the cut titles do not fit, return CRUMBS.
The full title shows under the pointer, see `tadidy--crumb-hover'."
  (if-let* ((win (get-buffer-window nil t))
            ;; The centered title ends 8 pixels before the toolbar at most.
            (max (floor (- (window-body-width win t) 48) tadidy--crumb-char))
            (cut (tadidy--crumbs-cut crumbs max))
            ((<= (length (string-join cut " › ")) max)))
      cut
    crumbs))

(defun tadidy--crumb-hover (px py)
  "Give the full breadcrumb in the echo area while the pointer is on the title.
PX, PY is the canvas pixel of the pointer.  This is in
`rary-pointer-move-functions'.  See `tadidy--crumbs-place'."
  (let ((on (pcase (and tadidy--places tadidy--crumb-boxes)
              (`((,y0 ,y1) . ,boxes)
               (and (<= y0 py y1) (<= (car (car boxes)) px (cadr (car (last boxes)))))))))
    (unless (eq on tadidy--crumb-shown)
      (setq tadidy--crumb-shown on)
      (when on
        (message "%s" (string-join (tadidy--crumbs) " › "))))))

(defun tadidy--crumbs-place (crumbs top)
  "Set `tadidy--crumb-boxes' for the breadcrumb CRUMBS of the HUD at TOP pixels.
The breadcrumb is centered, with \" › \" between the titles."
  ;; ponytail: the widths are estimates of `tadidy--crumb-char' pixels
  ;; per character; a click near a separator can take the next title.
  ;; Measure the text when rary gives the size of a HUD text.
  (let* ((win (get-buffer-window nil t))
         (w (if win (window-body-width win t) 0))
         (x (- (/ w 2.0) (/ (* tadidy--crumb-char (length (string-join crumbs " › "))) 2)))
         (depth -1)
         boxes)
    (dolist (crumb crumbs)
      (let ((cw (* tadidy--crumb-char (length crumb))))
        (push (list x (+ x cw) (cl-incf depth)) boxes)
        (setq x (+ x cw (* 3 tadidy--crumb-char)))))
    (setq tadidy--crumb-boxes (cons (list top (+ top 24)) (nreverse boxes)))))

(defun tadidy--crumb-depth (event)
  "Return the depth of the title of the breadcrumb under the mouse EVENT, or nil.
See `tadidy--leave'.  The title of the current place gives nil."
  (when tadidy--places
    ;; ponytail: rary has no public function for the canvas pixel of an event.
    (pcase-let ((`(,px . ,py) (rary--event-xy event)))
      (pcase tadidy--crumb-boxes
        (`((,y0 ,y1) . ,boxes)
         (when-let* (((<= y0 py y1))
                     (depth (nth 2 (seq-find (lambda (b) (<= (car b) px (cadr b))) boxes)))
                     ((< depth (length tadidy--places))))
           depth))))))

(defun tadidy--place-help-line ()
  "Return the help line of the HUD in the current place.
In the mode Construire, see `tadidy--build-help-line'.  During the
review of the palace, see `tadidy--revise-help-line'.  During the play
of a world, see `tadidy--play-help-line'."
  (cond
   (tadidy--play (tadidy--play-help-line))
   ((tadidy--building-p) (tadidy--build-help-line))
   (tadidy--revise (tadidy--revise-help-line))
   (t
    (concat (format "%s%s marcher · " (tadidy--key 'tadidy-left) (tadidy--key 'tadidy-right))
          (pcase (plist-get (car tadidy--places) :kind)
            ('workshop (format "%s%s monter, descendre · %s fait · %s sous-tâche · "
                               (tadidy--key 'tadidy-up) (tadidy--key 'tadidy-down)
                               (tadidy--key 'tadidy-done) (tadidy--key 'tadidy-capture)))
            ('sewer (format "%s entrer · %s créer · %s quêtes · "
                            (tadidy--key 'tadidy-up) (tadidy--key 'tadidy-create) (tadidy--key 'tadidy-quests)))
            ((and 'palace (guard (tadidy--in-world-p)))
             (format "%s%s objet suivant, précédent · %s jouer · %s aperçu · %s section · glisser : placer · "
                     (tadidy--key 'tadidy-next) (tadidy--key 'tadidy-previous)
                     (tadidy--key 'tadidy-walk) (tadidy--key 'tadidy-preview) (tadidy--key 'tadidy-capture)))
            ('palace (format "%s réviser · %s promenade · %s objet · glisser : placer · "
                             (tadidy--key 'tadidy-ritual) (tadidy--key 'tadidy-walk)
                             (tadidy--key 'tadidy-capture)))
            ('district (format "%s fait · %s entrée · glisser : changer l'état · "
                               (tadidy--key 'tadidy-done) (tadidy--key 'tadidy-capture))))
          (format "%s %s · %s sortir" (tadidy--key 'rary-activate)
                  (if (and (tadidy--in-palace-p) (not (tadidy--in-world-p))) "souvenir" "ouvrir")
                  (tadidy--key 'tadidy-escape))))))

;;;;;; Ambient life of the places

(defun tadidy--motes-step (dt view)
  "Move the drops or the motes of dust of the place for a step of DT seconds.
VIEW is the box of the view.  `tadidy--place-life' gives (ASSET VX VY
SECONDS EVERY BOX TINT): a mote of ASSET goes at the speed VX, VY
for SECONDS, from a random point of BOX (X0 Y0 X1 Y1) in the view;
one comes every EVERY seconds or so, three at most.  The motes have
the color TINT.  While the place is dim (see `tadidy--dim'), no new
mote comes.  Return non-nil while a mote moves."
  (pcase-let ((`(,asset ,vx ,vy ,seconds ,every (,bx0 ,by0 ,bx1 ,by1) ,tint) tadidy--place-life))
    (when-let* (((and asset view (>= tadidy--life-time tadidy--next-mote) (< (length tadidy--motes) 3)
                      (not (and tadidy--dim (> tadidy--dim 0)))))
                (x0 (max bx0 (nth 0 view)))
                (x1 (min bx1 (nth 2 view)))
                ((< x0 x1)))
      (let* ((id (format "mote-%d" (cl-incf tadidy--life-count)))
             (x (+ x0 (* (- x1 x0) (/ (random 1000) 1000.0))))
             (y (+ by0 (* (- by1 by0) (/ (random 1000) 1000.0))))
             ;; The tint gives its color to the fallback image only.
             (node (apply #'tadidy--room-node id asset x y (tadidy--dark-p)
                          (unless (tadidy-asset-file asset) (list :tint tint)))))
        (when node
          (apply #'rary-add-node node)
          (rary-fade-node id 0.0 0.8 0.3)
          (push (vector id x y vx vy (+ tadidy--life-time seconds)) tadidy--motes))
        (setq tadidy--next-mote (+ tadidy--life-time (* every (+ 0.5 (/ (random 100) 100.0))))))))
  (when tadidy--motes
    (dolist (m tadidy--motes)
      (if (>= tadidy--life-time (aref m 5))
          (progn (rary-delete-node (aref m 0))
                 (setq tadidy--motes (delq m tadidy--motes)))
        (aset m 1 (+ (aref m 1) (* dt (aref m 3)) (* 0.3 (sin (* 2.0 tadidy--life-time)))))
        (aset m 2 (+ (aref m 2) (* dt (aref m 4))))
        (rary-move-node (aref m 0) (aref m 1) (aref m 2))))
    t))

(defun tadidy--motes-clear ()
  "Delete the motes of the place."
  (let ((rary-inhibit-change-hooks t)
        (rary-fx nil))
    (dolist (m tadidy--motes)
      (when (rary-node (aref m 0))
        (rary-delete-node (aref m 0)))))
  (setq tadidy--motes nil))

;;;;;; Verbs of the places

(defun tadidy--cut-item ()
  "Delete the item of the list at point, with its text."
  (let ((start (line-beginning-position)))
    (delete-region start (org-list-get-item-end start (org-list-struct)))))

(defun tadidy--add-subtask (title)
  "Add the subtask TODO TITLE at the end of the subheadings of the workshop.
The subtask is a subheading made by `org-insert-subheading'.  One
undo step."
  (tadidy--change-at (plist-get (car tadidy--places) :source)
                     (lambda ()
                       (let ((org-insert-heading-respect-content t))
                         (org-insert-subheading nil)
                         (insert "TODO " title)))
                     (concat "Sous-tâche créée : " title)))

(defun tadidy--title-panel (title placeholder org make)
  "Show the panel TITLE of a new entry of the current place: a field for its title.
PLACEHOLDER is the example in the field, ORG the key in Org for
`tadidy--keys'.  RET calls MAKE with the title in the game buffer."
  (let ((board (current-buffer))
        (place (plist-get (car tadidy--places) :title)))
    (cl-labels ((spec (value &optional error)
                  (list :title title
                        :subtitle place
                        :width 460
                        :sections `((:items ((:type field :key title :label "Titre" :value ,value
                                              :placeholder ,placeholder :submit t :error ,error))))
                        :buttons '((:key back :label "Annuler")
                                   (:key create :label "Créer" :hint "RET" :primary t))
                        :footer (concat "Dans Org : " (tadidy--keys org))
                        :focus 'title))
                (answer (action values)
                  (when (eq action 'create)
                    (let ((value (string-trim (or (alist-get 'title values) ""))))
                      (cond ((string-empty-p value) (rary-show-panel (spec "" "Écrivez un titre") #'answer))
                            ((buffer-live-p board)
                             (with-current-buffer board
                               (funcall make value))))))))
      (rary-show-panel (spec "") #'answer))))

(defun tadidy--subtask-panel ()
  "Show the panel of a new subtask of the workshop: a field for its title.
RET makes it: see `tadidy--add-subtask'."
  (tadidy--title-panel "Nouvelle sous-tâche" "Écrire le plan"
                       "\\<org-mode-map>\\[org-insert-subheading]" #'tadidy--add-subtask))

(defun tadidy--reorder (id target)
  "Move the subtask of the floor ID to the floor TARGET, an index from 0.
The subtree moves with `org-move-subtree-down' or `org-move-subtree-up'.
The undo step keeps the subtree of the workshop entry."
  (let* ((item (tadidy--item id))
         (steps (- target (plist-get item :index)))
         (marker (plist-get item :marker)))
    (if (= steps 0)
        (tadidy--put-back id)
      (tadidy--change-at (plist-get (car tadidy--places) :source)
                         (lambda ()
                           (goto-char marker)
                           (if (> steps 0) (org-move-subtree-down steps) (org-move-subtree-up (- steps))))
                         (format "Sous-tâche déplacée : %s" (plist-get item :title)))
      (message "Dans Org : %s" (tadidy--org-hint "\\<org-mode-map>\\[org-metaup] \\[org-metadown]")))))

(defun tadidy--move (up)
  "Move the current floor of a workshop or object of a palace, UP non-nil up.
A floor goes one floor up or down, see `tadidy--reorder'.  An object
goes before the object before it, or after the object after it, with
`org-move-subtree-up' or `org-move-subtree-down': the walk of memory
follows the order of the file.  An object of a world moves among the
headings of its level, with its subtree; without such a heading, a
toast tells it.  Elsewhere, only tell it."
  (let* ((id (tadidy--selected-or-error))
         (item (tadidy--item id)))
    (cond ((plist-get item :floor)
           (let ((target (+ (plist-get item :index) (if up 1 -1))))
             (if (< -1 target (seq-count (lambda (it) (plist-get it :floor))
                                         (plist-get tadidy--place-layout :items)))
                 (tadidy--reorder id target)
               (user-error (if up "Cet étage est en haut" "Cet étage est en bas")))))
          ((and (plist-get item :object) (tadidy--in-world-p)
                (not (org-with-point-at (plist-get item :marker)
                       (if up (org-get-previous-sibling) (org-get-next-sibling)))))
           (tadidy--toast (if up "Aucun objet de même niveau avant" "Aucun objet de même niveau après")))
          ((plist-get item :object)
           (unless (org-with-point-at (plist-get item :marker)
                     (if up (org-get-previous-sibling) (org-get-next-sibling)))
             (user-error (if up "Cet objet est le premier de sa pièce" "Cet objet est le dernier de sa pièce")))
           (tadidy--change id (if up #'org-move-subtree-up #'org-move-subtree-down)
                           (concat "Objet déplacé : " (plist-get item :title)) t)
           (message "Dans Org : %s" (tadidy--org-hint (if up "\\<org-mode-map>\\[org-metaup]"
                                                       "\\<org-mode-map>\\[org-metadown]"))))
          (t (user-error "Seuls un étage d'atelier et un objet de palais se déplacent ainsi")))))

(defun tadidy-move-up ()
  "Move the current floor up, or the current object before the previous one.
See `tadidy--move'."
  (interactive)
  (tadidy--move t))

(defun tadidy-move-down ()
  "Move the current floor down, or the current object after the next one.
See `tadidy--move'."
  (interactive)
  (tadidy--move nil))

(defun tadidy-refile ()
  "Move the current object of a palace to another room, as `org-refile'.
A menu panel gives the other rooms.  The object loses its place in its
room (TADIDY_X and TADIDY_Y): it stands on the floor at the next free
place of the new room.  See `tadidy--refile'."
  (interactive)
  (let* ((id (tadidy--selected-or-error))
         (item (tadidy--item id))
         (board (current-buffer))
         (here (tadidy--palace-room-at (+ (plist-get item :x) (/ (plist-get item :w) 2.0))))
         (rooms (and (plist-get item :object) (remove here (plist-get tadidy--place-layout :rooms)))))
    (cond ((not (plist-get item :object))
           (user-error "Seul un objet de palais change de pièce ici"))
          ((tadidy--in-world-p)
           (user-error "Un monde a un seul lieu : %s et %s changent l'ordre"
                       (tadidy--key 'tadidy-move-up) (tadidy--key 'tadidy-move-down)))
          ((not rooms) (user-error "Le palais n'a pas d'autre pièce"))
          (t (tadidy--show-menu
              (list :title (format "Déplacer « %s »" (plist-get item :title))
                    :subtitle "Vers la pièce"
                    :anchor id
                    :width 340
                    :sections `((:items ((:type choice :key do :radio nil :value nil
                                          :rows ,(seq-map-indexed (lambda (r i) (list :value i :title (nth 3 r)))
                                                                  rooms))))))
              (lambda (values)
                (when-let* ((i (alist-get 'do values))
                            (room (nth i rooms))
                            ((buffer-live-p board)))
                  (with-current-buffer board
                    (when (equal (plist-get item :marker) (plist-get (tadidy--item id) :marker))
                      (tadidy--change id (lambda ()
                                           (org-entry-delete nil "TADIDY_X")
                                           (org-entry-delete nil "TADIDY_Y")
                                           (tadidy--refile (nth 2 room)))
                                      (format "Objet déplacé dans « %s » : %s" (nth 3 room) (plist-get item :title))
                                      t)
                      (message "Dans Org : %s" (tadidy--org-hint "\\<org-mode-map>\\[org-refile]")))))))))))

(defun tadidy--floor-target (id)
  "Return the index of the floor at the center of the node ID, in the floors."
  (pcase-let* ((n (rary-node id))
               (count (seq-count (lambda (it) (plist-get it :floor)) (plist-get tadidy--place-layout :items)))
               (cy (+ (rary-node-y n) (/ (rary-node-h n) 2.0)))
               (`(,_ ,_ ,fh ,base) tadidy--tower))
    (max 0 (min (1- count) (floor (- (- cy) base) fh)))))

(defun tadidy--place-drop (id)
  "Drop the item ID in a place.
A floor moves to the floor under it, see `tadidy--reorder'.  An object
of the palace gets its new place, see `tadidy--palace-drop'.  A house
of the district gets the state of its block, see
`tadidy--district-drop'.  Another item goes back."
  (pcase (plist-get (car tadidy--places) :kind)
    ('palace (tadidy--palace-drop id))
    ('district (tadidy--district-drop id))
    (_ (if (plist-get (tadidy--item id) :floor)
           (tadidy--reorder id (tadidy--floor-target id))
         (tadidy--put-back id)))))

(defun tadidy--node-cx (id)
  "Return the center x of the node ID on the board."
  (let ((n (rary-node id)))
    (+ (rary-node-x n) (/ (rary-node-w n) 2.0))))

(defun tadidy--place-target (id)
  "Return the text of the target of the drag of item ID in a place.
It is the floor of the workshop, the room of the palace or the state
of the district under the center of its node."
  (pcase (plist-get (car tadidy--places) :kind)
    ('palace (nth 3 (tadidy--palace-room-at (tadidy--node-cx id))))
    ('district (tadidy--block-at (tadidy--node-cx id)))
    (_ (format "Étage %d" (1+ (tadidy--floor-target id))))))

(defun tadidy--check-sheet (id)
  "Show the sheet of the check box of item ID: its text, and the buttons.
Cocher or Décocher toggles the box, Supprimer deletes the item of the
list, Enregistrer writes the new text."
  (let* ((board (current-buffer))
         (item (tadidy--item id))
         (marker (plist-get item :marker))
         (done (plist-get item :done)))
    (rary-show-panel
     (list :title (plist-get item :title)
           :subtitle "Case à cocher"
           :anchor id
           :width 420
           :sections `((:label "Texte"
                        :items ((:type field :key title :value ,(plist-get item :title) :submit t))))
           :buttons `((:key toggle :label ,(if done "Décocher" "Cocher"))
                      (:key delete :label "Supprimer")
                      (:key back :label "Annuler" :hint "Échap")
                      (:key save :label "Enregistrer" :hint "RET" :primary t)))
     (lambda (action values)
       (when (buffer-live-p board)
         (with-current-buffer board
           (when-let* ((now (tadidy--marker-id marker)))
             (pcase action
               ('toggle (tadidy--done now))
               ('delete (tadidy--delete now))
               ('save
                (let ((text (string-trim (or (alist-get 'title values) ""))))
                  (unless (or (string-empty-p text) (equal text (plist-get item :title)))
                    (tadidy--change now
                                    (lambda ()
                                      (when (re-search-forward "\\[[ X-]\\][ \t]*" (line-end-position) t)
                                        (delete-region (point) (line-end-position))
                                        (insert text)))
                                    (concat "Case modifiée : " text)))))))))))))

;;;;;; Create a room

(defun tadidy--file-base (name)
  "Return NAME in lower case, with dashes, for the name of a file, or nil."
  (let ((base (string-trim (replace-regexp-in-string "[^[:alnum:]]+" "-" (downcase name)) "-+" "-+")))
    (and (not (string-empty-p base)) base)))

(defun tadidy--room-path (name)
  "Return the file of the new room NAME in `tadidy-rooms-directory', or nil.
The name of the file is NAME in lower case, with dashes."
  (when-let* ((base (tadidy--file-base name)))
    (expand-file-name (concat base ".org") tadidy-rooms-directory)))

(defun tadidy--create-room (name kind &optional secret sections)
  "Make the Org file of the room NAME of KIND, and return the file.
KIND is `palace', `district', or the kind of a world: `project',
`article' or `presentation'.  The file has #+TITLE, #+TADIDY_ROOM
and, with SECRET non-nil, #+TADIDY_SECRET: t.  A palace has its first
room: the room of the template « entree » (see
`tadidy--room-templates'), else the heading \"* Entrée\".  A world has
#+TADIDY_ROOM: world, #+TADIDY_KIND: KIND and a section for each title
of SECTIONS: see `tadidy--world-text'.  The sections of a project are
TODO entries.  Make the directory first.  The undo of Tadidy does not
delete the file."
  (let ((file (tadidy--room-path name))
        (entree (assoc "entree" (tadidy--room-templates)))
        (world (not (memq kind '(palace district)))))
    (make-directory (file-name-directory file) t)
    (with-temp-file file
      (insert (format "#+TITLE: %s\n#+TADIDY_ROOM: %s\n" name (if world 'world kind))
              (if world (format "#+TADIDY_KIND: %s\n" kind) "")
              (if secret "#+TADIDY_SECRET: t\n" "")
              (pcase kind
                ('palace
                 (concat (or (and entree (tadidy--template-room (nth 3 entree) (nth 1 entree))) "* Entrée") "\n"))
                ('district "")
                (_ (tadidy--world-text sections (eq kind 'project))))))
    file))

(defconst tadidy--world-templates
  '(("Trois étapes" (project)
     ("Définir le but" palace-obj-cle) ("Première étape" home-bureau) ("Livrer" palace-obj-coffre))
    ("Classique" (article)
     ("Accroche" home-boite-lettres) ("Problème" cave-rock) ("Idée" palace-floor-lamp)
     ("Preuve" home-bibliotheque) ("Exemple" palace-obj-globe) ("Appel à l'action" palace-obj-cle))
    ("SCQA" (presentation)
     ("Situation" home-fauteuil) ("Complication" cave-rock) ("Question" palace-obj-buste)
     ("Réponse" palace-floor-lamp))
    ("Récit" (article presentation)
     ("Avant" home-arbre) ("Déclencheur" home-boite-lettres) ("Épreuve" cave-rock)
     ("Changement" home-balancoire) ("Après" home-banc)))
  "The built-in templates of a new world: (NAME KINDS (TITLE ASSET) ...).
NAME is the label of its chip Modèle in the panel « Créer », for the
kinds of world KINDS: see `tadidy--world-models'.  Each (TITLE ASSET)
is a section: a heading of level 1, with ASSET, a drawing of
`tadidy--palace-catalogue', see `tadidy--section-asset'.")

(defconst tadidy--section-drawings
  '(palace-pedestal home-fauteuil palace-floor-lamp home-bibliotheque palace-obj-coffre
                    home-arbre home-banc home-fontaine)
  "The drawings of the sections with a free title, in turn.
Each drawing stands on the floor: see `tadidy--palace-catalogue' and
`tadidy--section-asset'.")

(defun tadidy--world-models (kind)
  "Return the templates of a new world of KIND: ((NAME TITLE ...) ...).
First « Libre », with no title, then the templates of
`tadidy--world-templates' for KIND, then the templates of the user:
the list :world-templates of `tadidy--state-file' (see
`tadidy--world-template-panel').  A name shows one time: the first
wins.  The panel « Créer » shows them as the chips Modèle."
  (seq-uniq (append '(("Libre"))
                    (cl-loop for (name kinds . sections) in tadidy--world-templates
                             when (memq kind kinds) collect (cons name (mapcar #'car sections)))
                    (plist-get (tadidy--state) :world-templates))
            (lambda (a b) (equal (car a) (car b)))))

(defun tadidy--section-asset (title i)
  "Return the drawing of the section TITLE, at the place I of its world.
A title of `tadidy--world-templates' keeps the drawing of its
template.  Another title gets the drawing I of
`tadidy--section-drawings', in turn."
  (or (cl-loop for (_ _ . sections) in tadidy--world-templates thereis (cadr (assoc title sections)))
      (nth (mod i (length tadidy--section-drawings)) tadidy--section-drawings)))

(defun tadidy--section-text (title todo x i)
  "Return the heading of level 1 of the section TITLE of a world.
With TODO non-nil, the heading is a TODO entry.  The section stands on
the floor at X: TADIDY_X is X and TADIDY_Y is 0.  TADIDY_ASSET is the
drawing of `tadidy--section-asset' for TITLE and I."
  (format "* %s%s\n:PROPERTIES:\n:TADIDY_X: %d\n:TADIDY_Y: 0\n:TADIDY_ASSET: %s\n:END:\n"
          (if todo "TODO " "") title x (tadidy--section-asset title i)))

(defun tadidy--world-text (titles &optional todo)
  "Return the headings of a new world, one for each string of TITLES.
The sections stand on the floor, 250 units apart, from the left to the
right in the order of TITLES.  See `tadidy--section-text' for TODO."
  (cl-loop for title in titles
           for i from 0
           concat (tadidy--section-text title todo (* 250 (1+ i)) i)))

(defun tadidy--note-found (key)
  "Put the secret way KEY in the list :found of `tadidy--state-file'.
See `tadidy--found-p'."
  (unless (tadidy--found-p key)
    (tadidy--state-put :found (cons key (plist-get (tadidy--state) :found)))))

(defun tadidy--tiles (kinds)
  "Return the tiles of a chips item, for KINDS.
KINDS is a list of (VALUE LABEL ASSET DISABLED): the tile shows ASSET
in the theme of now.  DISABLED, optional, non-nil makes the tile
disabled.  The panels of the rooms and the menus use these tiles."
  (let ((dark (tadidy--dark-p)))
    (mapcar (pcase-lambda (`(,value ,label ,asset ,disabled))
              (append (list :value value :label label :image (tadidy-asset-file asset dark))
                      (and disabled '(:disabled t))))
            kinds)))

(defconst tadidy--room-kinds
  '((palace "Palais de mémoire" palace-obj-buste)
    (district "Quartier de projet" district-house-todo))
  "The kinds of a new room file: (KIND LABEL ASSET).
ASSET is the drawing of its tile in the room panels.")

(defun tadidy--make-room (name kind secret sections minutes date &optional then)
  "Make the room NAME of KIND, then enter it at once, as its door in the sewer.
The Org file goes in `tadidy-rooms-directory': see
`tadidy--create-room' for KIND, SECRET and SECTIONS.  A secret room has
a crack in the wall of the sewer: it is found at once.  THEN, a
function or nil, runs in the room at the end of the entry: see
`tadidy--enter'.

With DATE, also make an entry on DATE at MINUTES (minutes after
midnight, or nil for no time): its title is NAME and its property
TADIDY_ROOM opens the room.  See `tadidy--create'.  The undo deletes
the entry; the file stays.  When the target of the entries is a file
that Tadidy does not read, the panel of `tadidy--choose-target' comes
first: Annuler there makes nothing."
  (if (and date (tadidy--target-unread-p))
      ;; No room file without its entry.
      (tadidy--choose-target (lambda () (tadidy--make-room name kind secret sections minutes date then)))
    (let ((board (current-buffer))
          (file (tadidy--create-room name kind secret sections)))
      (when secret
        (tadidy--note-found (abbreviate-file-name file)))
      (if date
          ;; The capture draws the board again and shows the toast.
          (tadidy--create minutes date
                          `(:label "Salle créée : "
                            :props (("TADIDY_ROOM" . ,(file-name-nondirectory file))))
                          name)
        (tadidy--toast (concat "Salle créée : " name)))
      (when (buffer-live-p board)
        (with-current-buffer board
          (tadidy--enter (append (list :kind 'room :source file :title name)
                                 (and secret '(:look cave)))
                         nil then))))))

(defconst tadidy--create-kinds
  '((task "Tâche" menu-task "Appeler le garage")
    (project "Projet" menu-project "Lancer le site")
    (article "Article" menu-article "Pourquoi Org")
    (presentation "Présentation" menu-presentation "Bilan du trimestre")
    (palace "Palais" menu-palace "Capitales d'Europe")
    (district "Quartier" menu-new-room "Rénovation")
    (import "Importer" menu-import))
  "The tiles of the panel « Créer »: (KIND LABEL ASSET PLACEHOLDER).
PLACEHOLDER is the example in the field Nom.  The kinds `project',
`article' and `presentation' make a world.  See `tadidy--create-panel'.")

(defvar recentf-list)

(defun tadidy--org-files ()
  "Return the Org files that the user knows, abbreviated, with no duplicate.
These are the files of `tadidy--files', the Org files of
`org-directory' (three levels of directories and 200 files at most,
with no hidden directory), and the Org files of `recentf-list' when
recentf is loaded.  The field Fichier of the panel « Créer » proposes
them."
  (seq-uniq
   (mapcar #'abbreviate-file-name
           (append (tadidy--files)
                   (and (file-directory-p org-directory)
                        (seq-take (directory-files-recursively
                                   org-directory "\\`[^.].*\\.org\\'" nil
                                   (lambda (dir)
                                     (and (not (string-prefix-p "." (file-name-nondirectory dir)))
                                          (< (cl-count ?/ (file-relative-name dir org-directory)) 2))))
                                  200))
                   (and (boundp 'recentf-list)
                        (seq-filter (lambda (f) (string-suffix-p ".org" f)) recentf-list))))))

(defun tadidy--create-panel (&optional kind minutes date)
  "Show the panel « Créer »: tiles of what to make, and the fields of the tile.
KIND, a key of `tadidy--create-kinds', is the selected tile, `task' by
default.  A click on a tile changes the fields in the same panel: the
text of the field Nom stays.  Créer (or \\`RET' in a field) makes:

- `task': a TODO entry with the title Nom on DATE at MINUTES, at
  once, as the panel « Nouvelle entrée » does: see `tadidy--create'.
- `project', `article', `presentation': a world with a section for
  each title of the field Sections (Étapes for a project), separated
  by commas; with no title, a world with no section.  The sections of
  a project are TODO entries.  The chips Modèle (see
  `tadidy--world-models') put the titles of a template in the field,
  and the user can change them.  « Libre » clears the field when it
  has the titles of a template.  The player enters the world, and a
  toast tells what to do next.
- `palace', `district': a memory palace or a district.  The player
  enters it.
- `import': the button is Importer.  It opens the Org file of the
  field Fichier as a world: see `tadidy--world-enter'.  The field
  proposes the files of `tadidy--org-files'.

A room comes from `tadidy--make-room', with the switch « Salle
secrète ».  On the road, it also gets an entry: DATE defaults to the
day of the player, MINUTES to the time at the place of the player.  In
the sewer, a room gets no entry.  An empty Nom, a room file that is
already there, an empty Fichier, or a file that is not there shows an
error under the field."
  (let* ((board (current-buffer))
         (road (not tadidy--places))
         (minutes (if (and road (not date))
                      (or minutes (tadidy--target (tadidy-motion-state-x tadidy--body)
                                                  (tadidy-motion-state-y tadidy--body)))
                    minutes))
         (date (or date (and road tadidy--date)))
         (worlds '(project article presentation))
         ;; A fresh alist: `setf' changes its cells.
         (values (list (cons 'kind (or kind 'task)) (cons 'name "") (cons 'file "") (cons 'template "Libre")
                       (cons 'sections "") (cons 'secret nil))))
    (cl-labels
        ((value (key) (alist-get key values))
         (titles (text) (split-string (or text "") "," t "[ \t]+"))
         (spec (&optional error)
           (let* ((kind (value 'kind))
                  (import (eq kind 'import))
                  (project (eq kind 'project)))
             (list :title "Créer"
                   :width 560
                   :sections
                   `((:items ((:type chips :key kind :value ,kind
                               :options ,(tadidy--tiles (mapcar (lambda (k) (seq-take k 3)) tadidy--create-kinds)))))
                     (:items (,(if import
                                   `(:type field :key file :label "Fichier" :value ,(value 'file)
                                     :placeholder "~/org/notes.org" :completions ,(tadidy--org-files)
                                     :submit t :error ,error)
                                 `(:type field :key name :label "Nom" :value ,(value 'name)
                                   :placeholder ,(nth 3 (assq kind tadidy--create-kinds))
                                   :submit t :error ,error))))
                     ,@(and (memq kind worlds)
                            `((:label "Modèle"
                               :items ((:type chips :key template :value ,(value 'template)
                                        :options ,(mapcar (lambda (m) (list :value (car m) :label (car m)))
                                                          (tadidy--world-models kind)))))
                              (:items ((:type field :key sections :label ,(if project "Étapes" "Sections")
                                        :value ,(value 'sections)
                                        :placeholder ,(if project "Maquette, Développement, Mise en ligne"
                                                        "Introduction, Méthode, Conclusion")
                                        :detail "Séparées par des virgules" :submit t)))))
                     ,@(unless (memq kind '(task import))
                         `((:items ((:type toggle :key secret :label "Salle secrète"
                                     :detail "Une fissure cachée dans le mur du souterrain"
                                     :value ,(value 'secret)))))))
                   :buttons `((:key back :label "Annuler" :hint "Échap")
                              (:key create :label ,(if import "Importer" "Créer") :hint "RET" :primary t))
                   :focus (if import 'file 'name))))
         (answer (action new)
           (let ((was (list (value 'kind) (value 'template))))
             (dolist (v new)
               (setf (alist-get (car v) values) (cdr v)))
             (pcase action
               ('change
                (let* ((kind (value 'kind))
                       (models (tadidy--world-models kind))
                       (template (if (assoc (value 'template) models) (value 'template) "Libre")))
                  ;; A template fills the field; Libre clears the titles of a template.
                  (when (and (memq kind worlds) (not (equal template (nth 1 was))))
                    (setf (alist-get 'template values) template
                          (alist-get 'sections values)
                          (cond ((cdr (assoc template models)) (string-join (cdr (assoc template models)) ", "))
                                ((member (titles (value 'sections))
                                         (mapcar #'cdr (seq-mapcat #'tadidy--world-models worlds)))
                                 "")
                                (t (value 'sections)))))
                  (unless (equal was (list kind (value 'template)))
                    (rary-panel-update (spec)))))
               ('create
                (let* ((kind (value 'kind))
                       (name (string-trim (value 'name)))
                       (path (string-trim (value 'file)))
                       (file (and (not (memq kind '(task import))) (tadidy--room-path name)))
                       (problem
                        (cond ((not (eq kind 'import))
                               (cond ((or (string-empty-p name) (and (not (eq kind 'task)) (not file)))
                                      "Écrivez un nom")
                                     ((and file (file-exists-p file)) "Une salle porte déjà ce nom")))
                              ((string-empty-p path) "Choisissez un fichier Org")
                              ((not (and (file-regular-p (expand-file-name path))
                                         (file-readable-p (expand-file-name path))))
                               "Fichier introuvable"))))
                  (cond (problem (rary-show-panel (spec problem) #'answer))
                        ((not (buffer-live-p board)))
                        (t
                         (with-current-buffer board
                           (pcase kind
                             ('import (tadidy--world-enter (expand-file-name path)))
                             ('task (tadidy--create minutes date (tadidy--kind-spec (car tadidy--kinds)) name))
                             (_ (let ((sections (titles (value 'sections))))
                                  (tadidy--make-room
                                   name kind (value 'secret) sections minutes date
                                   (and (memq kind worlds)
                                        (lambda ()
                                          (tadidy--toast (if sections
                                                             "Clic sur un objet : écrire sa section"
                                                           "c : ajouter une section")))))))))))))))))
      (rary-show-panel (spec) #'answer))))

(defun tadidy--entry-room-spec (item kind values files &optional error)
  "Return the spec of the panel « Salle de l'entrée » of ITEM.
KIND is the selected kind: `workshop', `palace', `district' or
`existing'.  VALUES is an alist of the values of the panel.  FILES are
the files of `tadidy-rooms-directory': the kind `existing' shows only
with FILES.  ERROR is (KEY . TEXT) or nil.  See
`tadidy--entry-room-panel'."
  (let ((value (lambda (key) (alist-get key values)))
        (dark (tadidy--dark-p)))
    (list :title "Salle de l'entrée"
          :subtitle (plist-get item :title)
          :width 520
          :sections
          `((:label "Sorte"
             :items ((:type chips :key kind :value ,kind
                      :options ,(tadidy--tiles
                                 `((workshop "Atelier" tower-floor-done)
                                   ,@tadidy--room-kinds
                                   ,@(and files '((existing "Salle existante" sewer-door))))))))
            ,@(pcase kind
                ('workshop
                 `((:items (,(if (plist-get item :inner)
                                 '(:type text :face dim
                                   :text "L'entrée a déjà des sous-tâches : Créer ouvre son atelier.")
                               `(:type field :key subtask :label "Première sous-tâche"
                                 :value ,(or (funcall value 'subtask) "") :placeholder "Écrire le plan"
                                 :submit t :error ,(and (eq (car error) 'subtask) (cdr error))))))))
                ('existing
                 `((:label "Salle"
                    :items ((:type choice :key file :value ,(funcall value 'file)
                             :rows ,(mapcar (lambda (f)
                                              (pcase-let ((`(,title ,room) (tadidy--room-info f)))
                                                (list :value f :title title :detail (file-name-nondirectory f)
                                                      :image (tadidy-asset-file
                                                              (nth 2 (or (assq room tadidy--room-kinds)
                                                                         (car tadidy--room-kinds)))
                                                              dark))))
                                            files))))))
                (_
                 `((:items ((:type field :key name :label "Nom" :value ,(or (funcall value 'name) "")
                             :placeholder "Projet Atlas" :submit t
                             :detail ,(abbreviate-file-name tadidy-rooms-directory)
                             :error ,(and (eq (car error) 'name) (cdr error))))))))
            (:items ((:type toggle :key secret :label "Passage secret"
                      :detail "Une trappe cachée près de l'entrée, révélée quand vous passez près d'elle"
                      :value ,(funcall value 'secret)))))
          :anchor (plist-get item :id)
          :buttons `(,@(and (plist-get item :room) '((:key remove :label "Retirer la salle")))
                     (:key back :label "Annuler" :hint "Échap")
                     (:key create :label "Créer" :hint "RET" :primary t))
          :footer (concat "Dans Org : " (tadidy--keys "\\<org-mode-map>\\[org-set-property]")))))

(defun tadidy--entry-room-panel (id)
  "Show the panel « Salle de l'entrée » of the entry of item ID.
The kinds are tiles:
- Atelier: the workshop of the subheadings.  An entry with no
  subheading and no check box needs the field « Première sous-tâche »:
  Créer adds it with `org-insert-subheading';
- Palais de mémoire, Quartier de projet: the field Nom, with the title
  of the entry first.  Créer makes the room file (see
  `tadidy--create-room') and gives the entry the property TADIDY_ROOM
  with the name of the file: `tadidy--room-file' finds it in
  `tadidy-rooms-directory';
- Salle existante (when `tadidy-rooms-directory' has files): a list of
  the rooms.  Créer gives the entry the property TADIDY_ROOM.
The switch « Passage secret » writes TADIDY_SECRET: t, or removes it.
\"Retirer la salle\" removes TADIDY_ROOM; the file stays.  The changes
of the entry are one undo step (see `tadidy--change'); the undo does
not delete a new room file.  Then the player enters the room or the
workshop at once: a secret way is found at once."
  (let* ((board (current-buffer))
         (item (append (list :id id) (tadidy--item id)))
         (marker (plist-get item :marker))
         (title (plist-get item :title))
         (files (tadidy--room-files))
         (room (and (plist-get item :room) (tadidy--room-file (plist-get item :room) marker)))
         (values `((name . ,title)
                   (file . ,(if (member room files) room (car files)))
                   (secret . ,(plist-get item :secret))))
         (kind (cond ((and room (member room files)) 'existing)
                     (room 'palace)
                     (t 'workshop))))
    (cl-labels
        ((show (&optional error)
           (rary-show-panel (tadidy--entry-room-spec item kind values files error) #'answer))
         ;; The ID of the entry now in the board: the scene can change under the panel.
         (now () (if (equal marker (plist-get (tadidy--item id) :marker)) id (tadidy--marker-id marker)))
         (make ()
           (let* ((secret (alist-get 'secret values))
                  (name (string-trim (or (alist-get 'name values) "")))
                  (subtask (and (eq kind 'workshop) (not (plist-get item :inner))
                                (string-trim (or (alist-get 'subtask values) ""))))
                  (file (pcase kind
                          ('existing (alist-get 'file values))
                          ('workshop nil)
                          (_ (tadidy--room-path name))))
                  (error (cond ((equal subtask "") '(subtask . "Écrivez une sous-tâche"))
                               ((memq kind '(workshop existing)) nil)
                               ((not file) '(name . "Écrivez un nom"))
                               ((file-exists-p file)
                                '(name . "Une salle porte déjà ce nom : choisissez Salle existante")))))
             (if error
                 (show error)
               (when (memq kind '(palace district))
                 (tadidy--create-room name kind))
               (when secret
                 ;; The key of the hatch, see `tadidy--hatches'.
                 (tadidy--note-found (format "%s::%s" (abbreviate-file-name
                                                       (or (buffer-file-name (marker-buffer marker)) ""))
                                             title)))
               (when (or file subtask (not (eq secret (plist-get item :secret))))
                 (tadidy--change (now)
                                 (lambda ()
                                   (when file
                                     (save-excursion
                                       (tadidy--put-property "TADIDY_ROOM" (file-name-nondirectory file))))
                                   (save-excursion
                                     (tadidy--put-property "TADIDY_SECRET" (and secret "t")))
                                   (when subtask
                                     (let ((org-insert-heading-respect-content t))
                                       (org-insert-subheading nil)
                                       (insert "TODO " subtask))))
                                 (if file
                                     (concat "Salle ajoutée : " (car (tadidy--room-info file)))
                                   (concat "Atelier ajouté : " title))))
               ;; The first way in ignores the secret: the player just made it.
               (when-let* (((not tadidy--week))
                           (id (now))
                           (place (tadidy--opens (plist-put (copy-sequence (tadidy--item id)) :secret nil)
                                                 (if file 'up 'down))))
                 (tadidy--enter (append place (and secret '(:look cave))) id)))))
         (answer (action new)
           (dolist (v new)
             (setf (alist-get (car v) values) (cdr v)))
           (pcase action
             ('change (setq kind (or (alist-get 'kind new) kind))
                      (rary-panel-update (tadidy--entry-room-spec item kind values files)))
             ((or 'create 'remove)
              (when (buffer-live-p board)
                (with-current-buffer board
                  (if (not (now))
                      (tadidy--toast "L'entrée n'est plus dans la vue : rien ne change")
                    (if (eq action 'create)
                        (make)
                      (tadidy--change (now) (lambda () (tadidy--put-property "TADIDY_ROOM" nil))
                                      (concat "Salle retirée : " title))))))))))
      (show))))

(defvar tadidy-day-palace)

(defun tadidy--place-menu (&optional x y)
  "Show the menu panel of the current place: create, then leave.
X, Y is the world point of the menu, or nil.  The actions are tiles:
see `tadidy--show-menu'.  The workshop has « Sous-tâche » (see
`tadidy-capture'), the district has Entrée.  The sewer has Créer (the
panel « Créer », see `tadidy--create-panel'), Importer (the panel
« Créer » with the tile Importer) and Quêtes (see `tadidy-quests').

The palace has four sections.  Parcourir: Réviser (see `tadidy-revise'),
Promenade (see `tadidy-walk').  Créer: Objet (see
`tadidy--object-panel', at X, Y, else at the place of the player),
Pièce (see `tadidy--room-panel') and Modèle (see
`tadidy--save-template').  Construire: Construire, or Terminer in
the mode Construire (see `tadidy-build'), Ordre in the mode
Construire (see `tadidy--reorder-start'), Décor (see
`tadidy--decor-panel'), Agrandir (see `tadidy--room-wider') and « Fil
rouge », or « Cacher le fil » when it shows (see `tadidy-thread').
Souvenirs: Remplir (see `tadidy--fill-panel'), Vider (see
`tadidy--palace-clear'), disabled with no memory, and « Du jour » (see
`tadidy--day-palace'), disabled when this palace is the palace of the
day or the option `tadidy-day-palace' is set.  Modèle, Décor and
Agrandir are for the room at X, else the room of the player: its name
is the subtitle.  A secret palace has the decor of the cave: no Décor.

A world (see `tadidy-world') has the section Présenter, with Jouer
\(see `tadidy-play') in place of Promenade and Publier (see
`tadidy--play-publish'), Section in place of Objet (see
`tadidy--section-panel'), and Modèle saves its sections as a template
\(see `tadidy--world-template-panel').  It has no Réviser, Pièce, Ordre
and no section Souvenirs, and no subtitle: the room is the world.
All places end with Sortir.  The :footer gives the keys of the main actions."
  (let* ((board (current-buffer))
         (place (car tadidy--places))
         (kind (plist-get place :kind))
         (world (plist-get place :world))
         (here (and (eq kind 'palace) (tadidy--palace-room-at (or x (tadidy-motion-state-x tadidy--body)))))
         (room (and (not (plist-get place :look)) here))
         (leave '(leave "Sortir" menu-leave)))
    (tadidy--show-menu
     (list :title (plist-get place :title)
           :subtitle (and (not world) (nth 3 here))
           :width tadidy--menu-width
           :footer (pcase kind
                     ('palace (apply #'tadidy--key-hints
                                     `(,@(unless world '(tadidy-ritual "Réviser"))
                                       tadidy-walk ,(if world "Jouer" "Promenade")
                                       tadidy-build "Construire" tadidy-escape "Sortir")))
                     ('sewer (tadidy--key-hints 'tadidy-create "Créer" 'tadidy-quests "Quêtes"
                                                'tadidy-escape "Sortir"))
                     (_ (tadidy--key-hints 'tadidy-capture "Créer" 'tadidy-escape "Sortir")))
           :sections
           (tadidy--tile-sections
            (pcase kind
              ('workshop `((nil (create "Sous-tâche" menu-subtask) ,leave)))
              ('sewer `((nil (create "Créer" menu-add)
                             (import "Importer" menu-import)
                             (quests "Quêtes" menu-quests)
                             ,leave)))
              ('district `((nil (create "Entrée" menu-add) ,leave)))
              ('palace
               `((,(if world "Présenter" "Parcourir") ,@(unless world '((revise "Réviser" menu-revise)))
                          ,@(if world
                                '((walk "Jouer" menu-play) (publish "Publier" menu-publish))
                              '((walk "Promenade" menu-walk))))
                 ("Créer" (create ,(if world "Section" "Objet") menu-add)
                          ,@(unless world '((room "Pièce" menu-new-room)))
                          ,@(and here '((template "Modèle" menu-template))))
                 ("Construire" (build ,(if tadidy--build-mode "Terminer" "Construire") menu-build)
                               ,@(and tadidy--build-mode (not world) '((reorder "Ordre" menu-reorder)))
                               ,@(and room '((decor "Décor" menu-decor)))
                               ,@(and here '((wider "Agrandir" menu-wider)))
                               (thread ,(if (tadidy--thread-p) "Cacher le fil" "Fil rouge") menu-thread))
                 ,@(unless world
                     `(("Souvenirs"
                        (fill "Remplir" menu-fill)
                        (clear "Vider" menu-clear
                               ,(not (seq-some (lambda (it) (plist-get it :memory))
                                               (plist-get tadidy--place-layout :items))))
                        (day "Du jour" menu-day-palace
                             ,(or tadidy-day-palace
                                  (let ((day (plist-get (tadidy--state) :day-palace)))
                                    (and day (file-equal-p day (plist-get place :source)))))))))
                 (nil ,leave)))
              (_ `((nil ,leave))))))
     (lambda (values)
       (when (buffer-live-p board)
         (with-current-buffer board
           (pcase (alist-get 'do values)
             ('create (pcase kind
                        ('palace (if world (tadidy--section-panel) (tadidy--object-panel x y)))
                        ('sewer (tadidy--create-panel))
                        (_ (tadidy-capture))))
             ('room (tadidy--room-panel))
             ('template (if world (tadidy--world-template-panel) (tadidy--save-template here)))
             ('decor (tadidy--decor-panel room))
             ('wider (tadidy--room-wider here))
             ('build (tadidy-build))
             ('reorder (tadidy--reorder-start))
             ('thread (tadidy-thread))
             ('fill (tadidy--fill-panel))
             ('import (tadidy--create-panel 'import))
             ('quests (tadidy-quests))
             ('revise (tadidy-revise))
             ('walk (tadidy-walk))
             ('publish (tadidy--play-publish))
             ('clear (tadidy--palace-clear (plist-get place :source)))
             ('day (tadidy--state-put :day-palace (plist-get place :source))
                   (tadidy--toast (concat "Palais du jour : " (plist-get place :title))))
             ('leave (tadidy-leave)))))))))

;;;;;; Files of the rooms

(defun tadidy--room-buffer (file)
  "Return the buffer of the room FILE, or nil when FILE is not readable.
Visit FILE when no buffer visits it.  Watch the buffer and the file:
a change draws the room again, see `tadidy--watch-file'."
  (when (file-readable-p file)
    (let ((buf (or (find-buffer-visiting file) (find-file-noselect file))))
      (tadidy--watch-file file)
      buf)))

(defun tadidy--append-heading (heading label)
  "Add the line HEADING at the end of the file of the current place.
The change is one undo step with the toast LABEL: see
`tadidy--change-at'."
  (tadidy--change-at (with-current-buffer (tadidy--room-buffer (plist-get (car tadidy--places) :source))
                       (save-restriction (widen) (point-max-marker)))
                     (lambda ()
                       (goto-char (point-max))
                       (unless (bolp)
                         (insert "\n"))
                       (insert heading "\n"))
                     label t))

;;;;;; Worlds

;; A world is an Org file as one room of the palace: each heading, at
;; any level, is an object, and the order of the file is the path.
;; The file stays in its place: the list :worlds of the state keeps
;; its name.  See `tadidy-world' and `tadidy--palace-rooms'.

(defun tadidy--world-add (file)
  "Put FILE in the list :worlds of `tadidy--state-file'.
Write nothing when FILE is in the list.  Return the absolute name of
FILE."
  (unless (tadidy--world-file-p file)
    (tadidy--state-put :worlds (append (plist-get (tadidy--state) :worlds)
                                       (list (abbreviate-file-name (expand-file-name file))))))
  (expand-file-name file))

(defun tadidy--world-forget (file title)
  "Remove FILE from the list :worlds of the state: the file stays.
Show a toast with TITLE and draw the place again: the sewer loses the
door of FILE."
  (tadidy--state-put :worlds (seq-remove (lambda (f) (equal (expand-file-name f) (expand-file-name file)))
                                         (plist-get (tadidy--state) :worlds)))
  (tadidy--toast (concat "Monde retiré : " title))
  (when tadidy--places
    (tadidy--place-build t)))

(defun tadidy--world-enter (file)
  "Put FILE in the list :worlds, then enter it as a world.
See `tadidy--world-add' and `tadidy--enter'."
  (tadidy--enter (list :kind 'room :source (tadidy--world-add file))))

(defun tadidy--section-add (title)
  "Add the section TITLE at the end of the world, in one undo step.
The heading of level 1 goes at the end of the file, on the floor 250
units at the right of the last object, with the next drawing of
`tadidy--section-drawings': see `tadidy--section-text'.  The world
grows with its objects: see `tadidy--palace-layout'.  In the world of
a project (#+TADIDY_KIND: project), the heading is a TODO entry.  See
`tadidy--append-heading'."
  (let* ((x0 (car (car (plist-get tadidy--place-layout :rooms))))
         (objects (seq-filter (lambda (it) (plist-get it :object)) (plist-get tadidy--place-layout :items)))
         (right (apply #'max 0 (mapcar (lambda (it) (round (- (+ (plist-get it :x) (/ (plist-get it :w) 2.0)) x0)))
                                       objects)))
         (todo (with-current-buffer (tadidy--room-buffer (plist-get (car tadidy--places) :source))
                 (org-with-wide-buffer
                  (goto-char (point-min))
                  (let ((case-fold-search t))
                    (re-search-forward "^#\\+TADIDY_KIND:[ \t]*project[ \t]*$" nil t))))))
    (tadidy--append-heading (string-trim-right (tadidy--section-text title todo (+ right 250) (length objects)))
                            (concat "Section ajoutée : " title))))

(defun tadidy--section-panel ()
  "Show the panel « Nouvelle section » of the world: one field Titre.
Ajouter (or \\`RET' in the field) adds the section (see
`tadidy--section-add').  The button has :stay: the panel stays, with
no fade, and its field is empty for the next section.  While the
panel shows, the text of the toast goes to the echo area: see
`tadidy--toast'.  \\[tadidy-undo] removes the last section.
Terminer (or \\`<escape>') closes it.
The key \\`c' and the tile Section of the menu of a world show it.
The tile Modifier of an object shows its full panel: see
`tadidy--object-panel'."
  (let ((board (current-buffer)))
    (cl-labels ((spec (&optional error)
                  (list :title "Nouvelle section"
                        :subtitle (plist-get (car tadidy--places) :title)
                        :width 420
                        :sections `((:items ((:type field :key title :label "Titre" :value ""
                                              :placeholder "Conclusion" :submit t :error ,error))))
                        :buttons '((:key back :label "Terminer" :hint "Échap")
                                   (:key add :label "Ajouter" :hint "RET" :primary t :stay t))
                        :focus 'title))
                (answer (action values)
                  (let ((title (string-trim (or (alist-get 'title values) ""))))
                    (cond ((not (and (eq action 'add) (buffer-live-p board))))
                          ((string-empty-p title) (rary-panel-update (spec "Écrivez un titre")))
                          (t (with-current-buffer board
                               (tadidy--section-add title)
                               (rary-panel-update (spec))))))))
      (rary-show-panel (spec) #'answer))))

(defun tadidy--world-template-panel ()
  "Show the panel « Modèle » of the world: save its sections as a template.
The field « Nom du modèle » has the title of the world first.
Enregistrer puts (NAME TITLE ...) in the list :world-templates of
`tadidy--state-file'.  The TITLE are the headings of level 1 of the
world, with no TODO keyword.  It replaces the template with the same
NAME.  The chips Modèle of the panel « Créer » show the template: see
`tadidy--world-models'."
  (let ((board (current-buffer))
        (place (car tadidy--places)))
    (cl-labels ((spec (name &optional error)
                  (list :title "Modèle"
                        :width 420
                        :sections `((:items ((:type field :key name :label "Nom du modèle" :value ,name
                                              :submit t :error ,error))))
                        :buttons '((:key back :label "Annuler" :hint "Échap")
                                   (:key save :label "Enregistrer" :hint "RET" :primary t))
                        :focus 'name))
                (answer (action values)
                  (let ((name (string-trim (or (alist-get 'name values) ""))))
                    (cond ((not (and (eq action 'save) (buffer-live-p board))))
                          ((string-empty-p name) (rary-show-panel (spec name "Écrivez un nom") #'answer))
                          (t
                           (with-current-buffer board
                             (let ((titles (with-current-buffer (tadidy--room-buffer (plist-get place :source))
                                             (org-with-wide-buffer
                                              (org-map-entries
                                               (lambda () (substring-no-properties (org-get-heading t t t t)))
                                               "LEVEL=1")))))
                               (tadidy--state-put :world-templates
                                                  (append (seq-remove (lambda (m) (equal (car m) name))
                                                                      (plist-get (tadidy--state) :world-templates))
                                                          (list (cons name titles))))
                               (tadidy--toast (concat "Modèle enregistré : " name)))))))))
      (rary-show-panel (spec (plist-get place :title)) #'answer))))

(defun tadidy--world-ids ()
  "Return the node IDs of the objects of the world, in the order of the file."
  (delq nil (mapcar (lambda (it) (and (plist-get it :object) (tadidy--marker-id (plist-get it :marker))))
                    (plist-get tadidy--place-layout :items))))

(defun tadidy--world-progress (room)
  "Return the progress (N TOTAL RATIO WORDS GOAL) of the world ROOM.
ROOM is the room of a world of `tadidy--palace-rooms'.  N is the
number of its complete objects (:complete), TOTAL the number of its
objects.  WORDS is the number of the words of all its sections, GOAL
the number of #+TADIDY_WORDS, or nil.  RATIO goes from 0.0 to 1.0:
WORDS / GOAL with a GOAL, else N / TOTAL, 0.0 with no object."
  (let* ((objects (plist-get room :objects))
         (n (seq-count (lambda (o) (plist-get o :complete)) objects))
         (total (length objects))
         (words (apply #'+ (mapcar (lambda (o) (plist-get o :words)) objects)))
         (goal (plist-get room :goal)))
    (list n total
          (cond (goal (min 1.0 (/ words (float goal))))
                ((> total 0) (/ n (float total)))
                (t 0.0))
          words goal)))

(defun tadidy--progress-text (progress)
  "Return the text of PROGRESS, a value of `tadidy--world-progress'.
It is « 5/7 complets », « 820/1500 mots » with a goal of words, or
« 0 objet » with no object and no goal."
  (pcase-let ((`(,n ,total ,_ ,words ,goal) progress))
    (cond (goal (format "%d/%d mot%s" words goal (if (> words 1) "s" "")))
          ((= total 0) "0 objet")
          (t (format "%d/%d complet%s" n total (if (> n 1) "s" ""))))))

(defun tadidy--world-open (id)
  "Open the section of the object of item ID in the editor of rary.
The editor is a side window at the right of the game, and gets the
focus.  It is an indirect buffer of the file of the world, narrowed to
the subtree of the object, with the drawers hidden.  Its header line
has the buttons of rary: Save saves the file, closes the editor and
gives the focus back to the game; Cancel closes it without a save.
Each file has one editor: the editor of the next object replaces it.
A change in it draws the world again: see `tadidy--source-changed'.
Return the editor buffer."
  (let* ((item (tadidy--item id))
         (marker (plist-get item :marker))
         (board (current-buffer))
         (buf (rary-text-edit-entry marker 'side-window (plist-get item :title) id)))
    ;; rary keeps one editor per heading: close the editor of the object before.
    (dolist (old (buffer-list))
      (when (and (not (eq old buf))
                 (eq (buffer-local-value 'rary-text--edit-board old) board)
                 (eq (buffer-base-buffer old) (buffer-base-buffer buf)))
        (kill-buffer old)))
    (with-current-buffer buf
      ;; The drawers keep the place of the objects: hide them for the text.
      (org-fold-hide-drawer-all)
      ;; The hooks of the base buffer do not run for a change here.
      (dolist (hook tadidy--watch-hooks)
        (add-hook hook #'tadidy--source-changed nil t)))
    ;; The game window is narrower now: keep the object in its view.
    (when-let* ((size (tadidy--window-size)))
      (pcase-let ((`(,_ ,y ,zoom) (tadidy--cam-view)))
        (tadidy--glide (- (+ (plist-get item :x) (/ (plist-get item :w) 2.0)) (/ (car size) 2.0))
                       y zoom 0.4)))
    buf))

;;;###autoload
(defun tadidy-world (file)
  "Open the Org FILE as a world: one room where each heading is an object.
Interactively, FILE is the file of the current Org buffer, else a file
that you choose.  The file stays in its place: its name goes in the
list :worlds of `tadidy--state-file', and the sewer shows its door.
Nothing is written in FILE.  The agenda files are not necessary.  Show
the game as `tadidy' does, then enter the world: its exit goes back to
the road.  Return the game buffer."
  (interactive (list (if (and (derived-mode-p 'org-mode) buffer-file-name)
                         buffer-file-name
                       (read-file-name "Monde (fichier Org) : " nil nil t))))
  (let ((buf (tadidy--board)))
    (with-current-buffer buf
      (tadidy--to-road)
      (tadidy-goto (calendar-current-date))
      (tadidy--world-enter file))
    buf))

;;;;;; The quest board

(defun tadidy--quest (file)
  "Return the quest of the world FILE, a plist.
:file is FILE, :title the title of the world, :progress its
`tadidy--world-progress', :minutes the minutes of its CLOCK lines
\(see `tadidy--chrono-total'), :index the place in the order of the
file of the first object that is not complete, or nil, :next the
title of this object, and :date its SCHEDULED, else its DEADLINE, as
\(MONTH DAY YEAR), or nil.  Read FILE with `find-file-noselect' when
no buffer visits it, and kill this buffer after the read."
  (let* ((live (find-buffer-visiting file))
         (buf (or live (find-file-noselect file))))
    (unwind-protect
        (let* ((title (car (tadidy--room-info file)))
               (room (car (tadidy--palace-rooms buf title)))
               (objects (plist-get room :objects))
               (i (cl-position-if-not (lambda (o) (plist-get o :complete)) objects))
               (next (and i (nth i objects))))
          (list :file file :title title :progress (tadidy--world-progress room)
                :minutes (tadidy--chrono-total (list :world t :source file) buf)
                :index i :next (plist-get next :title)
                :date (and next
                           (org-with-point-at (plist-get next :marker)
                             (when-let* ((ts (or (org-entry-get nil "SCHEDULED") (org-entry-get nil "DEADLINE"))))
                               (pcase-let ((`(,_ ,_ ,_ ,d ,m ,y) (org-parse-time-string ts)))
                                 (list m d y)))))))
      (unless live
        (kill-buffer buf)))))

(defun tadidy-quests ()
  "Show the panel « Quêtes »: the worlds, their progress and their next step.
The worlds are the files of the list :worlds (see `tadidy--worlds')
and the files of `tadidy-rooms-directory' of the kind `world', each
once.  The worlds with a next step come first, then the order is the
order of the titles.  A row gives the title of the world, its
progress (see `tadidy--progress-text'), the time of its CLOCK lines
and « Prochaine étape : TITLE · DATE », or « Accompli » when all its
objects are complete: see `tadidy--quest'.  A click or \`RET' on a row
enters the world at its next step: see `tadidy--quest-go'.  With no
world, the panel says « Aucune quête ».  The button « Nouvelle quête… »
\(or \`n') shows the panel « Créer » with the tile Projet: see
`tadidy--create-panel'."
  (interactive)
  (let* ((board (current-buffer))
         (files (delete-dups (mapcar #'expand-file-name
                                     (append (tadidy--worlds)
                                             (seq-filter (lambda (f) (eq 'world (nth 1 (tadidy--room-info f))))
                                                         (tadidy--room-files))))))
         (quests (sort (mapcar #'tadidy--quest files)
                       :key (lambda (q) (list (if (plist-get q :index) 0 1) (plist-get q :title))))))
    (tadidy--show-menu
     (list :title "Quêtes"
           :width 460
           :sections
           (if (not quests)
               '((:items ((:type text :text "Aucune quête" :face dim))))
             `((:items ((:type choice :key do :radio nil :value nil
                               :rows ,(mapcar
                                       (lambda (q)
                                         (let ((minutes (plist-get q :minutes))
                                               (date (plist-get q :date)))
                                           (list :value (plist-get q :file) :title (plist-get q :title)
                                                 :badge (car (split-string (tadidy--progress-text (plist-get q :progress))))
                                                 :detail (string-join
                                                          (delq nil
                                                                (list (and (> minutes 0) (tadidy--duration-text minutes))
                                                                      (if (plist-get q :index)
                                                                          (concat "Prochaine étape : " (plist-get q :next)
                                                                                  (and date (concat " · " (tadidy--short-date date))))
                                                                        (if (> (cadr (plist-get q :progress)) 0)
                                                                            "Accompli"
                                                                          "Aucun objet"))))
                                                          " · "))))
                                       quests))))))
           :buttons '((:key new :label "Nouvelle quête…" :hint "n")))
     (lambda (values)
       (when-let* (((buffer-live-p board))
                   (q (seq-find (lambda (q) (equal (plist-get q :file) (alist-get 'do values))) quests)))
         (with-current-buffer board
           (tadidy--quest-go (plist-get q :file) (plist-get q :index)))))
     (lambda (action _values)
       (when (and (eq action 'new) (buffer-live-p board))
         (with-current-buffer board
           (tadidy--create-panel 'project)))))))

(defun tadidy--quest-go (file index)
  "Enter the world FILE, then go to its object INDEX in the order of the file.
INDEX nil goes to no object.  In the world FILE, only go.  Out of the
sewer, go back to the road first, as `tadidy-clock-goto' does."
  (let ((go (lambda ()
              (when-let* ((id (and index (nth index (tadidy--world-ids)))))
                (tadidy--go id))
              t))
        (place (car tadidy--places)))
    (if (and (plist-get place :world) (file-equal-p file (plist-get place :source)))
        (funcall go)
      (unless (eq 'sewer (plist-get place :kind))
        (tadidy--to-road))
      (tadidy--enter (list :kind 'room :source file) nil go))))

;;;;;; Org clock: the herald and the time bar

;; The clock is the clock of Org: `org-clock-in', `org-clock-out' and
;; `org-clock-cancel' write the CLOCK lines.  Tadidy reads the state of
;; Org (`org-clocking-p', `org-clock-hd-marker', `org-clock-start-time',
;; `org-clock-heading', `org-clock-effort') and keeps no copy of it.
;; The game never starts the clock by itself: it shows the Org key to
;; type, and the user types it.

(defconst tadidy--chrono-period 30
  "Seconds between two updates of the time bar and of the time chip.")

(defconst tadidy--chrono-char 7.6
  "Estimated width in pixels of one character of the time bar.
The bar has bold text of 10 and 11 points.")

(defconst tadidy--dim-time 0.6 "Time in seconds of the fade of the dim layer of a place.")

(defun tadidy--chrono-buffer ()
  "Return the buffer of the heading of the running Org clock, or nil.
An indirect buffer gives its base buffer."
  (when-let* (((org-clocking-p))
              (buf (marker-buffer org-clock-hd-marker)))
    (or (buffer-base-buffer buf) buf)))

(defun tadidy--chrono-heading-p (marker)
  "Return non-nil when the Org clock runs on the heading at MARKER."
  (when-let* ((buf (tadidy--chrono-buffer))
              (own (marker-buffer marker)))
    (and (eq buf (or (buffer-base-buffer own) own))
         (= marker org-clock-hd-marker))))

(defun tadidy--chrono-file-p (file)
  "Return non-nil when the Org clock runs on a heading of FILE."
  (when-let* ((buf (tadidy--chrono-buffer))
              (name (buffer-file-name buf)))
    (file-equal-p name file)))

(defun tadidy--chrono-place-p (&optional place)
  "Return non-nil when PLACE has a time bar: a world or a workshop.
PLACE defaults to the current place."
  (let ((place (or place (car tadidy--places))))
    (or (plist-get place :world) (eq (plist-get place :kind) 'workshop))))

(defun tadidy--chrono-in-place-p (place)
  "Return non-nil when the Org clock runs on a heading of PLACE.
In a world, it is a heading of its file.  In a workshop, it is its
entry or one of its subheadings."
  (cond ((plist-get place :world) (tadidy--chrono-file-p (plist-get place :source)))
        ((eq (plist-get place :kind) 'workshop)
         (when-let* ((buf (tadidy--chrono-buffer))
                     (m (plist-get place :source))
                     (own (marker-buffer m))
                     ((eq buf (or (buffer-base-buffer own) own))))
           (org-with-point-at m
             (and (<= (point) org-clock-hd-marker)
                  (< org-clock-hd-marker (save-excursion (org-end-of-subtree t t) (point)))))))))

(defun tadidy--chrono-minutes ()
  "Return the minutes of the session of the running Org clock, else 0."
  (if (org-clocking-p)
      (max 0 (floor (float-time (time-since org-clock-start-time)) 60))
    0))

(defun tadidy--chrono-hmm (minutes)
  "Return MINUTES as \"H:MM\", for example \"0:42\"."
  (format "%d:%02d" (/ minutes 60) (% minutes 60)))

(defun tadidy--chrono-title ()
  "Return the title of the heading of the running Org clock, as Org gives it."
  (substring-no-properties (or org-clock-heading "")))

(defun tadidy--chrono-key (command)
  "Return the key of the Org COMMAND in `org-mode-map' as text.
A TAB after a prefix key is C-i, as the Org manual writes it:
\"C-c C-x C-i\" for `org-clock-in'."
  (string-replace " TAB" " C-i" (tadidy--keys (format "\\<org-mode-map>\\[%s]" command))))

(defun tadidy--chrono-hint (command)
  "Return the key of the Org COMMAND for a message, as `tadidy--org-hint' does.
See `tadidy--chrono-key' for the TAB."
  (string-replace " TAB" " C-i" (tadidy--org-hint (format "\\<org-mode-map>\\[%s]" command))))

(defun tadidy--chrono-total (place &optional buf)
  "Return the minutes of all the CLOCK lines of PLACE, with the running session.
PLACE is a world (all its file) or a workshop (the subtree of its
entry).  `org-clock-sum' counts the closed CLOCK lines: the session of
`tadidy--chrono-minutes' comes on top when the clock runs in PLACE.
BUF, when non-nil, is the buffer of the file of the world."
  (+ (or (if (plist-get place :world)
             (when-let* ((buf (or buf (tadidy--room-buffer (plist-get place :source)))))
               (with-current-buffer buf
                 (org-with-wide-buffer
                  (org-clock-sum)
                  org-clock-file-total-minutes)))
           (when-let* ((m (plist-get place :source))
                       ((buffer-live-p (marker-buffer m))))
             (org-with-point-at m
               (org-clock-sum-current-item))))
         0)
     (if (tadidy--chrono-in-place-p place) (tadidy--chrono-minutes) 0)))

(defun tadidy--herald-text (file)
  "Return the text of the bubble of an entry with a herald of the world FILE.
It is « 5/7 complets · Total DURATION · TITLE »: the progress of the
world (see `tadidy--progress-text'), the time of its CLOCK lines (see
`tadidy--chrono-total') and its title.  The title comes last: a long
title is cut, the numbers stay."
  (let* ((title (car (tadidy--room-info file)))
         (buf (tadidy--room-buffer file)))
    (format "%s · Total %s · %s"
            (tadidy--progress-text (tadidy--world-progress (and buf (car (tadidy--palace-rooms buf title)))))
            (tadidy--duration-text (tadidy--chrono-total (list :world t :source file)))
            title)))

(defun tadidy--chrono-target ()
  "Return the marker of the heading that `tadidy-clock-in' clocks, or nil.
It is the entry of the selected item, else of the item near the
player, as for `tadidy-done'.  A check box of a workshop is not a
heading: the entry of the workshop is.  Without such an item, in a
world: the object nearest to the player, so that the time goes in the
file of the world.  In another place: the entry of the workshop, else
the entry that opened the place, the entry with TADIDY_ROOM (see
`tadidy--places')."
  (let* ((place (car tadidy--places))
         (id (or (tadidy--selected) (and tadidy--at (tadidy--item tadidy--at) tadidy--at)))
         (item (and id (tadidy--item id)))
         (workshop (and (eq (plist-get place :kind) 'workshop) (plist-get place :source))))
    (cond ((plist-get item :check) workshop)
          ((plist-get item :marker))
          ((plist-get place :world)
           (when-let* ((px (tadidy-motion-state-x tadidy--body))
                       (near (car (seq-sort-by (lambda (i) (abs (- (tadidy--node-cx i) px))) #'<
                                               (tadidy--world-ids)))))
             (plist-get (tadidy--item near) :marker)))
          (workshop)
          (place (plist-get (plist-get place :back) :entry)))))

(defun tadidy--chrono-run (marker fn)
  "Call FN at the Org heading MARKER, then save its buffer.
Save only when the buffer had no changes before, as the verbs do: see
`tadidy--change-at'.  The clock is not an undo step of Tadidy."
  (let* ((buf (marker-buffer marker))
         (modified (buffer-modified-p buf)))
    (org-with-point-at marker
      (funcall fn))
    (unless modified
      (with-current-buffer buf
        (save-buffer)))))

(defun tadidy--chrono-changed ()
  "Show the new state of the Org clock.
Draw the days or the place that changed (see `tadidy--build'), the
HUD and the toolbar, and the dim layer of the place (see
`tadidy--dim-update'), then start the timer of the time bar."
  (tadidy--build)
  (tadidy--set-hud)
  (tadidy--dim-update)
  (tadidy--chrono-timer-start))

(defun tadidy--chrono-start (marker)
  "Start the Org clock on the heading at MARKER with `org-clock-in'.
Show the toast « Chrono lancé : TITLE » with the button Annuler: see
`tadidy--chrono-cancel'."
  (tadidy--chrono-run marker #'org-clock-in)
  (tadidy--chrono-changed)
  (tadidy--toast (concat "Chrono lancé : " (tadidy--chrono-title)) nil
                 :action "Annuler" :hint (tadidy--chrono-key 'org-clock-cancel)
                 :callback #'tadidy--chrono-cancel)
  (message "Chrono lancé. Dans Org : %s" (tadidy--chrono-hint 'org-clock-in)))

(defun tadidy--chrono-cancel ()
  "Cancel the running Org clock with `org-clock-cancel': its CLOCK line goes away.
This is the button Annuler of the toast of `tadidy-clock-in'."
  (when (org-clocking-p)
    (tadidy--chrono-run (copy-marker org-clock-hd-marker) #'org-clock-cancel)
    (tadidy--chrono-changed)
    (tadidy--toast "Chrono annulé")))

(defun tadidy-clock-in ()
  "Start the Org clock on the current entry with `org-clock-in'.
On the road, the entry is the selected item, else the item near the
player.  In a place, it is the object or the floor near the player,
else the entry of the place: see `tadidy--chrono-target'.  Without an
entry, a toast tells to go near an object.  The game never starts the
clock by itself: the keys of `org-clock-in' run this command."
  (interactive)
  (if-let* ((marker (tadidy--chrono-target)))
      (tadidy--chrono-start marker)
    (tadidy--toast (if tadidy--places
                       "Approchez un objet pour pointer"
                     "Approchez une entrée pour pointer"))))

(defun tadidy-clock-out ()
  "Stop the Org clock with `org-clock-out'.
The toast gives the time of the session, for example « 42 min sur
TITLE », with the button Reprendre: it starts the clock again on the
same heading.  Without a running clock, the toast says « Aucun chrono
en cours »."
  (interactive)
  (if (not (org-clocking-p))
      (tadidy--toast "Aucun chrono en cours")
    (let ((marker (copy-marker org-clock-hd-marker))
          (text (format "%s sur %s" (tadidy--duration-text (tadidy--chrono-minutes))
                        (tadidy--chrono-title))))
      (tadidy--chrono-run marker #'org-clock-out)
      (tadidy--chrono-changed)
      (tadidy--toast text nil :action "Reprendre" :hint (tadidy--chrono-key 'org-clock-in)
                     :callback (lambda ()
                                 (if (buffer-live-p (marker-buffer marker))
                                     (tadidy--chrono-start marker)
                                   (tadidy--toast "Cette entrée n'existe plus"))))
      (message "Chrono arrêté. Dans Org : %s" (tadidy--chrono-hint 'org-clock-out)))))

(defun tadidy-clock-goto ()
  "Go to the heading of the running Org clock.
In the place of the heading, the player goes to its item.  A heading
of a world: the player enters the world and goes to its object.  An
entry of a day of the road: the player goes to it.  Else
`org-clock-goto' shows the heading in a window at the right of the
game.  Without a running clock, the toast says « Aucun chrono en
cours »."
  (interactive)
  (if (not (org-clocking-p))
      (tadidy--toast "Aucun chrono en cours")
    (let* ((hd org-clock-hd-marker)
           (file (buffer-file-name (tadidy--chrono-buffer)))
           (go (lambda ()
                 (when-let* ((id (tadidy--marker-id hd)))
                   (tadidy--go id)
                   t))))
      (cond ((and tadidy--places (tadidy--chrono-in-place-p (car tadidy--places)) (funcall go)))
            ((and file (tadidy--world-p file))
             (tadidy--to-road)
             (tadidy--enter (list :kind 'room :source file) nil go))
            ((progn (tadidy--to-road) (funcall go)))
            (t (let ((display-buffer-overriding-action
                      '(display-buffer-in-side-window (side . right) (window-width . 0.33))))
                 (org-clock-goto)))))))

;; The key caps of the HUD: the time bar and the help near an object.

(defun tadidy--keycap-width (key)
  "Return the width in pixels of the cap of KEY, one key as text.
A cap of 40 pixels holds 3 characters.  A longer key has a cap of 58
pixels."
  (if (> (length key) 3) 58 40))

(defun tadidy--keycaps-width (keys)
  "Return the width in pixels of the caps of KEYS, see `tadidy--keycaps'."
  (let ((ks (split-string keys)))
    (+ (apply #'+ (mapcar #'tadidy--keycap-width ks)) (* 4 (1- (length ks))))))

(defun tadidy--keycaps (keys x y w dark)
  "Return (X1 . ITEMS): the HUD items of the key caps of KEYS, and their end.
KEYS is a key sequence as text, for example \"C-c C-x C-i\": each key
has its cap, with 4 pixels between two caps (see
`tadidy--keycap-width').  The first cap has its top left at X, Y in
pixels.  W is the width of the canvas in pixels.  X1 is the right of
the last cap.  The caps are 28 pixels high, light with dark text in
the light theme, dark with light text in the theme DARK."
  (let ((ink (if dark #xf4f2fa #x1e1c28))
        (fx (lambda (x) (min 1.0 (max 0.0 (/ x (float w))))))
        items)
    (dolist (key (split-string keys))
      (let ((cw (tadidy--keycap-width key)))
        (push (list nil (funcall fx x) y 'left nil nil
                    :image (tadidy-asset-file (if (> cw 40) 'keycap-wide 'keycap) dark) :size cw)
              items)
        (push (list key (funcall fx (+ x (/ cw 2.0))) (+ y 3) 'center 10 ink) items)
        (setq x (+ x cw 4))))
    (cons (- x 4) (nreverse items))))

;; The help near an object: the key caps of its actions, below it.

(defun tadidy--near-actions (id)
  "Return the actions of the help near item ID: a list of (KEY . LABEL).
KEY is the key of the action, from `tadidy--key'.  The actions are, in
this order: Entrer for an item that opens a place, Sortir for the exit
\(see `tadidy--opens'); for an Org entry, Ouvrir (Souvenir for an
object of the palace) and Fait (Rouvrir for a done entry, Cocher or
Décocher for a check box); Aperçu for an object of a world (see
`tadidy--preview').  An action without a key does not show."
  (let* ((item (tadidy--item id))
         (opens (tadidy--opens item))
         (marker (plist-get item :marker))
         (done (plist-get item :done)))
    (seq-filter #'car
                (list (pcase opens
                        ('nil nil)
                        ('exit (cons (tadidy--key 'tadidy-escape) "Sortir"))
                        (_ (cons (tadidy--key (if (tadidy--opens item 'down) 'tadidy-down 'tadidy-up))
                                 "Entrer")))
                      (and marker (cons (tadidy--key 'rary-activate)
                                        (if (tadidy--palace-object-p item) "Souvenir" "Ouvrir")))
                      (and marker (cons (tadidy--key 'tadidy-done)
                                        (cond ((plist-get item :check) (if done "Décocher" "Cocher"))
                                              (done "Rouvrir")
                                              (t "Fait"))))
                      (and (plist-get item :object) (tadidy--in-world-p)
                           (cons (tadidy--key 'tadidy-preview) "Aperçu"))))))

(defun tadidy--near-hud-items (dark)
  "Return the HUD items of the help near the current item in the theme DARK.
The help shows when the player stands still on the ground near the
item `tadidy--at': with no automatic control, no play of a world, no
review, no panel, no week view and not in the mode Construire.  It is
one line of key caps with their labels, for example « ↑ Entrer ·
RET Ouvrir », below the feet of the item: the bubble of the item is
above it.  See `tadidy--near-actions' and `tadidy--keycaps'.  The
labels have the color of the help line, or the color of the title for
an item above the ground of the road.  Return nil when the help does
not show."
  (when-let* ((id tadidy--at)
              (item (tadidy--item id))
              (b tadidy--body)
              ((not (or tadidy--goal tadidy--play tadidy--revise tadidy--review tadidy--week
                        (rary-panel) (tadidy--building-p))))
              ((eq (tadidy-motion-state-mode b) 'ground))
              ((tadidy-motion-rest-p b))
              (actions (tadidy--near-actions id)))
    (pcase-let* ((`(,vx ,vy ,zoom) (rary-view))
                 (`(,w . ,h) (tadidy--play-canvas))
                 (place (car tadidy--places))
                 (bottom (+ (plist-get item :y) (plist-get item :h)))
                 (color (cond (place (tadidy--place-color (tadidy--place-look place) :hud dark))
                              ((or (>= bottom 0) tadidy--hud-night) (tadidy--color :cream dark))
                              (t (tadidy--color :hud dark))))
                 ;; A label is 6 pixels after its caps, 16 pixels before the next caps.
                 (widths (mapcar (pcase-lambda (`(,key . ,label))
                                   (+ (tadidy--keycaps-width key) 6 (* tadidy--chrono-char (length label))))
                                 actions))
                 (total (+ (apply #'+ widths) (* 16 (1- (length widths)))))
                 (cx (* zoom (- (+ (plist-get item :x) (/ (plist-get item :w) 2.0)) vx)))
                 (x (max 8 (min (- w total 8) (- cx (/ total 2)))))
                 ;; Below the labels of the items, above the help line.
                 (y (max 0 (min (- h 72) (+ (* zoom (- bottom vy)) 30))))
                 (items nil))
      (cl-loop for (key . label) in actions
               for width in widths
               do (pcase-let ((`(,x1 . ,caps) (tadidy--keycaps key x y w dark)))
                    (setq items (append items caps
                                        (list (list label (min 1.0 (/ (+ x1 6) (float w))) (+ y 5) 'left 10 color)))
                          x (+ x width 16))))
      items)))

(defun tadidy--near-update ()
  "Show the help near the current item, or hide it, when it changes.
See `tadidy--near-hud-items'.  Only the HUD changes: see
`tadidy--hud-base'.  The motion loop, the panels and the moves of the
view call it: `rary-view-changed-hook'."
  (let ((items (tadidy--near-hud-items (tadidy--dark-p))))
    (unless (equal items tadidy--near-hud)
      (setq tadidy--near-hud items)
      (rary-set-hud (append tadidy--hud-base items)))))

;; The time bar: the HUD of a world and of a workshop.

(defun tadidy--chrono-hud (top dark)
  "Return the HUD items of the time bar in the theme DARK, or nil.
Only a world and a workshop have a time bar: see
`tadidy--chrono-place-p'.  TOP is the top of the title in pixels: the
bar is below it, at the center.
The first line gives the hour, « Séance H:MM » (the session of the Org
clock when it runs in the place, see `tadidy--chrono-in-place-p') and
« Total » (see `tadidy--chrono-total').  While the clock runs in the
place, a sun on an arc is at its right: the sun goes from the left to
the right during the Effort of the heading (1 h without Effort), and
it is orange after it.  The second line gives the key caps of the Org
key to type now and its label: « Pointer l'entrée » (`org-clock-in'),
« Pointer la sortie » (`org-clock-out') when the clock runs in the
place, else « Pointer ici » when it runs elsewhere, with « Chrono :
TITLE ailleurs » below.  The keys come from `org-mode-map': see
`tadidy--chrono-key'.  A click on the caps or on the label runs the
command: see `tadidy--chrono-click'.  For the caps, see
`tadidy--keycaps'.  Set `tadidy--chrono-box'.  The widths of the
texts are estimates, see `tadidy--chrono-char'."
  (setq tadidy--chrono-box nil)
  (when (tadidy--chrono-place-p)
    (let* ((place (car tadidy--places))
           (win (get-buffer-window nil t))
           (w (float (if win (window-body-width win t) 1600)))
           (fx (lambda (x) (min 1.0 (max 0.0 (/ x w)))))
           (color (tadidy--place-color (tadidy--place-look place) :hud dark))
           (here (tadidy--chrono-in-place-p place))
           (session (if here (tadidy--chrono-minutes) 0))
           (line (format "%s · Séance %s · Total %s" (format-time-string "%H:%M")
                         (tadidy--chrono-hmm session)
                         (tadidy--duration-text (tadidy--chrono-total place))))
           (y1 (+ top 30))
           (y2 (+ y1 24))
           (keys (tadidy--chrono-key (if here 'org-clock-out 'org-clock-in)))
           (label (cond (here "Pointer la sortie") ((org-clocking-p) "Pointer ici") (t "Pointer l'entrée")))
           (x0 (- (/ w 2) (/ (+ (tadidy--keycaps-width keys) 8 (* tadidy--chrono-char (length label))) 2)))
           (items (list (list line 0.5 y1 'center 11 color))))
      (when here
        (let* ((ax (+ (/ w 2) (/ (* tadidy--chrono-char (length line)) 2) 12))
               (effort (or (ignore-errors (org-duration-to-minutes org-clock-effort)) 60))
               (a (* float-pi (- 1 (min 1.0 (/ session (float (max 1 effort))))))))
          ;; The arc has a radius of 14 pixels, its center 16 pixels below its top.
          (push (list nil (funcall fx ax) (1- y1) 'left nil nil
                      :image (tadidy-asset-file 'chrono-arc dark) :size 36)
                items)
          (push (list nil (funcall fx (+ ax 18 (* 14 (cos a)))) (- (+ y1 15) (* 14 (sin a)) 4) 'center nil nil
                      :image (tadidy-asset-file (if (> session effort) 'chrono-sun-late 'chrono-sun) dark)
                      :size 8)
                items)))
      (pcase-let ((`(,x . ,caps) (tadidy--keycaps keys x0 y2 w dark)))
        (setq items (append (reverse caps) items))
        (push (list label (funcall fx (+ x 8)) (+ y2 5) 'left 10 color) items)
        (setq tadidy--chrono-box (list x0 (+ x 8 (* tadidy--chrono-char (length label))) y2 (+ y2 28)
                                       (if here 'tadidy-clock-out 'tadidy-clock-in))))
      (when (and (org-clocking-p) (not here))
        (push (list (format "Chrono : %s ailleurs" (tadidy--chrono-title)) 0.5 (+ y2 32) 'center 9 color)
              items))
      (nreverse items))))

(defun tadidy--chrono-click (event)
  "Run the command of the key caps of the time bar under the mouse EVENT.
Return non-nil when EVENT is on the caps or on their label: see
`tadidy--chrono-box'."
  ;; ponytail: rary has no public function for the canvas pixel of an event.
  (pcase-let ((`(,px . ,py) (rary--event-xy event)))
    (pcase tadidy--chrono-box
      (`(,x0 ,x1 ,y0 ,y1 ,command)
       (when (and (<= x0 px x1) (<= y0 py y1))
         (call-interactively command)
         t)))))

(defun tadidy--chrono-chip ()
  "Return the button of the time chip of the toolbar, or nil without a clock.
Its badge is the session of the running Org clock, « 0:42 ».  A click
runs `tadidy-clock-goto'."
  (when (org-clocking-p)
    (list :key 'chrono :icon (tadidy-asset-file 'tb-clock (tadidy--dark-p))
          :badge (tadidy--chrono-hmm (tadidy--chrono-minutes))
          :tip (format "Chrono : %s · %s" (tadidy--chrono-title) (tadidy--chrono-key 'org-clock-goto)))))

(defun tadidy--chrono-timer-start ()
  "Start the timer of the time bar when it does not run and has work.
It has work while the Org clock runs (the time chip of the toolbar),
and in a world or a workshop (the time bar).  See
`tadidy--chrono-tick'."
  (when (and tadidy--life-enabled (not tadidy--chrono-timer)
             (or (org-clocking-p) (tadidy--chrono-place-p)))
    (setq tadidy--chrono-timer (run-with-timer tadidy--chrono-period tadidy--chrono-period
                                               #'tadidy--chrono-tick (current-buffer)))))

(defun tadidy--chrono-tick (buf)
  "Show the time bar, the time chip and the dim layer of the game BUF again.
This is the function of `tadidy--chrono-timer'.  Stop when no window
shows the game, or when there is no work: see
`tadidy--chrono-timer-start'.  Without the focus, do nothing, as the
ambient life.  Only the HUD, the toolbar and the decor change: the
scene stays."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      (let ((win (get-buffer-window buf 'visible)))
        (if (not (and win (or (org-clocking-p) (tadidy--chrono-place-p))))
            (progn (when (timerp tadidy--chrono-timer)
                     (cancel-timer tadidy--chrono-timer))
                   (setq tadidy--chrono-timer nil))
          (when (frame-focus-state (window-frame win))
            (tadidy--set-hud)
            (tadidy--dim-update)))))))

;; The dim layer: the time is the fuel of the world.

(defun tadidy--dim-target ()
  "Return the dim of the current place: nil without a time bar.
It is 0.0 while the Org clock runs in the place and during the play of
a world (see `tadidy-play'), else 1.0."
  (when (tadidy--chrono-place-p)
    (if (or tadidy--play (tadidy--chrono-in-place-p (car tadidy--places))) 0.0 1.0)))

(defun tadidy--dim-decor ()
  "Return the decor of the place, `tadidy--place-decor', with the dim layer.
The dim layer is a dark rectangle above the nodes, with the opacity
`tadidy--dim' times 0.2, 0.3 in the dark theme.  As decor, it is below
the HUD, the toolbar, the panels, the popover and the toasts."
  (append tadidy--place-decor
          (and tadidy--dim (> tadidy--dim 0)
               (list (list 'front 'rect '(-1e6 -1e6 1e6 1e6 0)
                           (list #x12121f (* tadidy--dim (if (tadidy--dark-p) 0.3 0.2)))
                           1.0 'over)))))

(defun tadidy--dim-update ()
  "Fade the dim layer of the place to its state in `tadidy--dim-time' seconds.
See `tadidy--dim-target': a clock in turns the lights on, a clock out
turns them down.  This is the animation `tadidy-dim'.  It stops when
the place changes."
  (let ((place (car tadidy--places))
        (from tadidy--dim)
        (to (tadidy--dim-target))
        (start nil))
    (if (not (and from to))
        (setq tadidy--dim to)
      ;; A fade to the other state stops.
      (rary-stop-animation 'tadidy-dim)
      (unless (= from to)
        (rary-run-animation
         'tadidy-dim
         (lambda (now)
           (when (and now (eq place (car tadidy--places)))
             (let* ((u (if (= now 1.0e+INF)
                           1.0
                         (min 1.0 (/ (- now (or start (setq start now))) tadidy--dim-time))))
                    ;; Steps of 5 %: the decor changes 20 times at most.
                    (v (/ (fround (* 20 (+ from (* u (- to from))))) 20.0)))
               (unless (= v tadidy--dim)
                 (setq tadidy--dim v)
                 (let ((rary-inhibit-change-hooks t))
                   (rary-set-decor (tadidy--dim-decor))))
               (< u 1.0)))))))))

;; Leave a place while the clock runs in it.

(defun tadidy--chrono-exit-panel (depth)
  "Ask what to do with the Org clock before the player leaves down to DEPTH.
Return non-nil when the panel shows: the clock runs in a world or a
workshop that the player leaves.  The panel « Le chrono tourne » gives
the session and the key of `org-clock-out'.  « Pointer la sortie »
\(RET) stops the clock, then leaves.  « Laisser tourner » leaves, and
the clock runs.  `<escape>' stays.  See `tadidy--leave-places'."
  (when (seq-some #'tadidy--chrono-in-place-p
                  (seq-take tadidy--places (- (length tadidy--places) depth)))
    (let ((board (current-buffer)))
      (rary-show-panel
       (list :title "Le chrono tourne"
             :sections
             `((:items ((:type text
                         :text ,(format "%s sur %s" (tadidy--duration-text (tadidy--chrono-minutes))
                                        (tadidy--chrono-title)))
                        (:type keys :rows ((,(tadidy--chrono-key 'org-clock-out)
                                            . "Pointer la sortie, dans Org aussi"))))))
             :buttons '((:key go :label "Laisser tourner")
                        (:key out :label "Pointer la sortie" :hint "RET" :primary t)))
       (lambda (action _values)
         (when (and (memq action '(out go)) (buffer-live-p board))
           (with-current-buffer board
             (when (and (eq action 'out) (org-clocking-p))
               (tadidy-clock-out))
             (tadidy--leave-places depth))))))
    t))

;;;;;; Play a world

;; To play a world presents its sections one by one, in the order of
;; the file, for example in front of people.  The player walks to each
;; object, then the object presents the title and the text of its
;; section on a card: a bubble, a card that opens, a parchment, a board
;; or the full screen.  The play waits for the keys of the presenter.
;; See `tadidy-play'.

(defconst tadidy--play-ways
  '((person . bubble) (person-done . bubble) (person-wave . bubble) (monster . bubble)
    (monster-done . bubble) (herald . bubble) (palace-obj-buste . bubble)
    (mailbox . open) (mailbox-open . open) (mailbox-done . open) (home-boite-lettres . open)
    (palace-obj-coffre . open) (home-armoire . open) (home-commode . open) (home-placard . open)
    (home-classeur . open) (home-bibliotheque . open) (palace-obj-livres . open)
    (habit-reading . open))
  "The way to present the section of an object, from its drawing: (ASSET . WAY).
A person, an animal and a bust talk: `bubble'.  A container opens:
`open'.  The other drawings and the images of the user give `board'.
The property TADIDY_SHOW of the heading wins: see `tadidy--play-way'.")

(defconst tadidy--play-labels
  '((auto . "Auto") (bubble . "Bulle") (open . "Ouvrir") (scroll . "Parchemin")
    (board . "Tableau") (full . "Plein écran"))
  "The labels of the ways to present a section, in the order of the panel.
`auto' is no property TADIDY_SHOW: the drawing gives the way.")

(defconst tadidy--play-looks
  '((bubble 380 6 17 nil) (open 400 8 17 0.35) (scroll 420 8 17 0.4)
    (board 640 8 18 0.25) (full nil 14 nil 0.3))
  "The look of each way to present a section: (WAY WIDTH LINES SIZE TIME).
WIDTH is the width of the card in pixels on the screen, nil for 80 %
of the canvas.  LINES is the number of lines of a page.  SIZE is the
size of the text in pixels on the screen, nil for a size from the
height of the card.  TIME is the time in seconds of the animation of
the card.  A bubble types its text at `tadidy--play-speed'.")

(defconst tadidy--play-speed 40.0 "Characters per second of the text of a bubble.")

(defconst tadidy--play-char 0.48
  "Estimated width of a character, as a part of the size of the text.")

(defconst tadidy--play-image-re
  "\\[\\[\\(?:file:\\)?\\([^]\n]+\\.\\(?:png\\|svg\\|jpe?g\\|gif\\)\\)\\]\\(?:\\[[^]\n]*\\]\\)?\\]"
  "Regexp of an Org link to an image file.  Group 1 is the file name.")

(defconst tadidy--play-bullet "\\` *\\(•\\|\\[[ X-]\\]\\) "
  "Regexp of the start of a list item in the lines of a section.")

;;;;;;; The content of a section

(defun tadidy--play-plain (text)
  "Return TEXT with its links as their description and with no emphasis.
The markers of the emphasis are *, /, _, +, = and ~: see `org-emph-re' and
`org-verbatim-re'."
  (let ((text (org-link-display-format text)))
    (dolist (re (list org-emph-re org-verbatim-re) text)
      (let ((start 0))
        (while (string-match re text start)
          (let ((inner (match-string 4 text)))
            (setq start (+ (match-beginning 2) (length inner))
                  text (replace-match inner t t text 2))))))))

(defun tadidy--play-section (marker)
  "Return (TITLE LINES IMAGE), the content of the section of MARKER.
MARKER is a heading.  The section is the body up to the next
heading.  The planning line, the drawers and the lines that start
with # (#+ and comments) do not show.  A paragraph is one line, and
an empty line separates two paragraphs.  A list item (-, +, 1. or 1))
is one line that starts with « • », a check box with its Org box
« [ ] », « [-] » or « [X] »; its indent stays.  The links show as
their description, with no emphasis markers: see
`tadidy--play-plain'.  IMAGE is the absolute
name of the file of the first image link (png, svg, jpg, jpeg or gif,
relative to the Org file), or nil when the file is not readable.  That
link does not show in LINES."
  (org-with-point-at marker
    (let ((title (tadidy--play-plain (org-get-heading t t t t)))
          (end (save-excursion (outline-next-heading) (point)))
          (dir (file-name-directory (buffer-file-name (or (buffer-base-buffer) (current-buffer)))))
          (case-fold-search t)
          lines image seen drawer)
      (org-end-of-meta-data t)
      (while (< (point) end)
        (let ((line (buffer-substring-no-properties (point) (line-end-position))))
          (cond (drawer (when (string-match-p "\\`[ \t]*:END:[ \t]*\\'" line)
                          (setq drawer nil)))
                ((string-match-p org-drawer-regexp line) (setq drawer t))
                ((string-match-p "\\`[ \t]*#\\(?:[+ \t]\\|\\'\\)" line))
                ((string-blank-p line)
                 (when (and lines (not (equal (car lines) "")))
                   (push "" lines)))
                (t
                 (when (and (not seen) (string-match (concat tadidy--play-image-re "[ \t]*") line))
                   (let ((file (expand-file-name (match-string 1 line) dir)))
                     (setq seen t
                           image (and (file-readable-p file) file)
                           line (replace-match "" t t line))))
                 (cond ((string-blank-p line))
                       ((string-match "\\`\\([ \t]*\\)\\(?:[-+]\\|[0-9]+[.)]\\)[ \t]+\\(?:\\[\\([ Xx-]\\)\\][ \t]+\\)?"
                                      line)
                        (push (concat (make-string (min 6 (length (match-string 1 line))) ?\s)
                                      (pcase (match-string 2 line)
                                        ('nil "• ")
                                        (" " "[ ] ")
                                        ("-" "[-] ")
                                        (_ "[X] "))
                                      (string-trim (substring line (match-end 0))))
                              lines))
                       ;; The next line of a paragraph, or the indented next line of a list item.
                       ((and lines (not (equal (car lines) ""))
                             (or (not (string-match-p tadidy--play-bullet (car lines)))
                                 (string-match-p "\\`[ \t]" line)))
                        (setcar lines (concat (car lines) " " (string-trim line))))
                       (t (push (string-trim line) lines))))))
        (forward-line 1))
      (while (equal (car lines) "")
        (pop lines))
      (list title (mapcar #'tadidy--play-plain (nreverse lines)) image))))

(defun tadidy--play-wrap (line width)
  "Return LINE cut at its spaces into lines of WIDTH characters at most.
The next lines of a list item start below its text, after its bullet.
A word longer than WIDTH stays whole."
  (let* ((head (if (string-match tadidy--play-bullet line) (match-string 0 line) ""))
         (hang (make-string (length head) ?\s))
         (cur head)
         out)
    (dolist (word (split-string (substring line (length head)) " +" t))
      (cond ((member cur (list head hang)) (setq cur (concat cur word)))
            ((<= (+ (length cur) 1 (length word)) width) (setq cur (concat cur " " word)))
            (t (push cur out)
               (setq cur (concat hang word)))))
    (nreverse (cons cur out))))

(defun tadidy--play-pages (lines width n)
  "Return the pages of LINES cut at WIDTH characters: lists of N lines at most.
See `tadidy--play-wrap'.  A page does not start with an empty line.
Without a line, return one empty page."
  (or (mapcar (lambda (page) (if (equal (car page) "") (cdr page) page))
              (seq-split (mapcan (lambda (line) (tadidy--play-wrap line width)) lines) n))
      (list nil)))

(defun tadidy--play-show-value (text)
  "Return the way of the value TEXT of the property TADIDY_SHOW, or nil.
A way is a key of `tadidy--play-looks'.  Another value gives nil."
  (let ((way (and text (intern-soft (downcase (string-trim text))))))
    (and way (assq way tadidy--play-looks) way)))

(defun tadidy--play-way (item)
  "Return the way to present the section of the object ITEM.
It is its :show (the property TADIDY_SHOW), else the way of its
drawing in `tadidy--play-ways', else `board'."
  (or (plist-get item :show)
      (alist-get (tadidy--base-asset item) tadidy--play-ways)
      'board))

;;;;;;; The card

(defun tadidy--play-canvas ()
  "Return (W . H), the size in pixels of the window of the game.
Without a window on a graphic display, it is 1600 by 1000."
  (if-let* ((win (get-buffer-window nil t))
            ((display-graphic-p (window-frame win))))
      (cons (window-body-width win t) (window-body-height win t))
    '(1600 . 1000)))

(defun tadidy--play-top ()
  "Return the top in pixels of the free part of the canvas.
It is below the time bar (see `tadidy--chrono-box') and its line
« Chrono : TITLE ailleurs »."
  (+ (if tadidy--chrono-box (nth 3 tadidy--chrono-box) 100) 36))

(defun tadidy--play-pt (size)
  "Return SIZE in world units as a size of Pango markup.
The size of Pango markup is in 1024ths of a point."
  (round (* 1024 0.75 size)))

(defun tadidy--play-measure ()
  "Measure the card of the current object of the play, and cut its pages.
Set :view, :w, :h, :size, :title-size and :pages of `tadidy--play'.
The view is the view where the camera goes.  The sizes are in world
units at the zoom of this view: the card has the same size on the
screen at each zoom.  See `tadidy--play-looks'.  On a board, each line
is a list item.  The :rows of `tadidy--play', when non-nil, is the
number of lines of a page in place of LINES: see `tadidy--play-nodes'."
  (pcase-let* ((p tadidy--play)
               (way (plist-get p :way))
               (`(,_ ,wpx ,n ,fpx ,_) (assq way tadidy--play-looks))
               (n (or (plist-get p :rows) n))
               (`(,cw . ,ch) (tadidy--play-canvas))
               (view (or (tadidy--camera-target (nth 2 (tadidy--cam-view))) (tadidy--cam-view)))
               (s (/ 1.0 (nth 2 view)))
               (hpx (min (* 0.8 ch) (- ch (tadidy--play-top) 44)))
               (f (* s (or fpx (max 14 (min 30 (/ hpx (+ (* 1.45 n) 5)))))))
               (w (* s (if wpx (min wpx (- cw 32)) (* 0.8 cw))))
               (`(,_ ,lines ,image) (plist-get p :section))
               (lines (if (eq way 'board)
                          (mapcan (lambda (l)
                                    (cond ((string-empty-p l) nil)
                                          ((string-match-p tadidy--play-bullet l) (list l))
                                          (t (list (concat "• " l)))))
                                  lines)
                        lines))
               (text-w (* (- w 20) (if (and image (memq way '(board full))) 0.58 1.0))))
    (plist-put p :view view)
    (plist-put p :w w)
    (plist-put p :h (* s hpx))
    (plist-put p :size f)
    (plist-put p :title-size (* f (if (memq way '(board full)) 1.6 1.2)))
    (plist-put p :pages (tadidy--play-pages lines (floor text-w (* tadidy--play-char f)) n))
    (plist-put p :page (min (plist-get p :page) (1- (length (plist-get p :pages)))))))

(defun tadidy--play-nodes (u)
  "Return the node plists of the card of the current object of the play.
U is the part of its animation and goes from 0.0 to 1.0.  The card is
above the object and above the other objects of the world under it,
in the free part of the view: below the time bar (see
`tadidy--play-top') and above the help line.  When it does not fit
there, it goes beside the object, at the right, else at the left, on
a side where no other object is under the card.  With no such side,
it stays above with fewer lines on a page: the :rows of
`tadidy--play', see `tadidy--play-measure'.
It has the title of the section in bold, then the text of its page.
An empty section says « Section vide ».  With more than one page, the
number of the page is at the bottom right, for example « 2/3 ».  The
image of the section is at the right on a board and in the full
screen, else below the text of the last page.  The ways, see
`tadidy--play-looks':
- `bubble': a speech bubble with its tail to the object; the text
  comes letter by letter.
- `open': a card that rises from the object.
- `scroll': a parchment with two rolls that unrolls down.
- `board': a white board with a frame.
- `full': a card of 80 % of the canvas, at its center."
  (pcase-let* ((p tadidy--play)
               (way (plist-get p :way))
               (bubble (eq way 'bubble))
               (`(,title ,lines ,image) (plist-get p :section))
               (pages (plist-get p :pages))
               (k (plist-get p :page))
               (page (nth k pages))
               (more (cdr pages))
               (`(,vx ,vy ,zoom) (plist-get p :view))
               (s (/ 1.0 zoom))
               (`(,cw . ,ch) (tadidy--play-canvas))
               (item (tadidy--item (plist-get p :id)))
               (f (plist-get p :size))
               (tf (plist-get p :title-size))
               (w (plist-get p :w))
               (e (- 1 (expt (- 1 u) 3)))
               (side (and image (memq way '(board full))))
               (below (and image (not side) (= k (1- (length pages)))))
               (tlines (length (tadidy--play-wrap title (floor (- w 20) (* tadidy--play-char tf)))))
               (head (+ 10 (* 1.45 tf tlines) (* 0.45 f)))
               (rows (if more (or (plist-get p :rows) (nth 2 (assq way tadidy--play-looks))) (max 1 (length page))))
               (`(,iw0 . ,ih0) (if image (tadidy--image-size image) '(1 . 1)))
               (ratio (/ (float ih0) (max 1 iw0)))
               (cap (cond ((eq way 'full) (- (plist-get p :h) head 20))
                          (side (* 300 s))
                          (t (* 150 s))))
               (iw (if image (min (if side (* 0.38 (- w 20)) (- w 20)) (/ cap ratio)) 0))
               (ih (* iw ratio))
               (h (if (eq way 'full)
                      (plist-get p :h)
                    (max (+ head (* 1.45 f rows) (if below (+ ih 12) 0) (if more (* 1.45 f) 0) 10)
                         (if side (+ head ih 10) 0))))
               (top (+ vy (* s (tadidy--play-top))))
               (bottom (+ vy (* s (- ch 44))))
               (left (+ vx (* 16 s)))
               (right (- (+ vx (* s cw)) (* 16 s)))
               (roll (if (eq way 'scroll) (* 12 s) 0))
               (ox (plist-get item :x))
               (oy (plist-get item :y))
               (cx (+ ox (/ (plist-get item :w) 2.0)))
               ;; The tail of a bubble is 14 units from its side.
               (flip (and bubble (> (+ cx -14 w) right)))
               (gap (if bubble 16 (* 14 s)))
               (others (and (not (eq way 'full))
                            (delq nil (mapcar (lambda (id) (and (not (equal id (plist-get p :id))) (tadidy--item id)))
                                              (tadidy--world-ids)))))
               (under (lambda (x) (seq-filter (lambda (o) (and (< (plist-get o :x) (+ x w))
                                                               (< x (+ (plist-get o :x) (plist-get o :w)))))
                                              others)))
               ;; Above: over the object and over the other objects under the card.
               (ax (max left (min (- right w) (cond ((not bubble) (- cx (/ w 2)))
                                                    (flip (- (+ cx 14) w))
                                                    (t (- cx 14))))))
               (base (apply #'min oy (mapcar (lambda (o) (plist-get o :y)) (funcall under ax))))
               (above (- base gap roll h))
               (high (and (not (eq way 'full)) (< above (+ top roll))))
               (by (max (+ top roll) (min (- bottom roll h) (- (+ oy (/ (plist-get item :h) 2.0)) (/ h 2)))))
               ;; Beside: at the right, else at the left, with no object under the card.
               (beside (and high
                            (seq-find (lambda (x)
                                        (and (<= left x) (<= (+ x w) right)
                                             (not (seq-some (lambda (o)
                                                              (and (< (plist-get o :y) (+ by h))
                                                                   (< by (+ (plist-get o :y) (plist-get o :h)))))
                                                            (funcall under x)))))
                                      (list (+ ox (plist-get item :w) (* 12 s)) (- ox (* 12 s) w)))))
               ;; Above with no room: the lines of a page that fit.
               (fit (and high (not beside)
                         (- rows (ceiling (- h (- base gap roll top roll)) (* 1.45 f)))))
               (x0 (cond ((eq way 'full) (+ vx (/ (- (* s cw) w) 2)))
                         (beside)
                         (t ax)))
               (y0 (cond ((eq way 'full) (+ top (max 0 (/ (- bottom top h) 2))))
                         (beside by)
                         (t above)))
               (x0 (max left (min (- right w) x0)))
               (y0 (+ (max (+ top roll) (min (- bottom roll h) y0))
                      (if (eq way 'open) (* (- 1 e) 40 s) 0)))
               (hc (if (eq way 'scroll) (max 1 (* e h)) h))
               (text (string-join page "\n"))
               (text (if bubble (substring text 0 (round (* u (length text)))) text))
               (markup (concat
                        (format "<span size=\"%d\" weight=\"bold\">%s</span>\n<span size=\"%d\"> </span>\n"
                                (tadidy--play-pt tf) (tadidy--escape title) (tadidy--play-pt (* 0.3 f)))
                        (cond ((or lines image)
                               (format "<span size=\"%d\">%s</span>" (tadidy--play-pt f) (tadidy--escape text)))
                              (t (format "<span size=\"%d\" alpha=\"55%%\">Section vide</span>"
                                         (tadidy--play-pt f))))
                        (and below (format "\n<img src=\"%s\" width=\"%d\"/>"
                                           (string-replace "\"" "&quot;" (tadidy--escape image)) (round iw)))))
               (label (format "%d/%d" (1+ k) (length pages)))
               (lw (+ 8 (* tadidy--play-char 0.85 f (length label))))
               (roll-file (tadidy-asset-file 'play-roll (tadidy--dark-p))))
    (if (and fit (< (max 1 fit) rows))
        (progn (plist-put p :rows (max 1 fit))
               (tadidy--play-measure)
               (tadidy--play-nodes u))
      (delq nil
            (list (list :id "play-card" :kind 'card :x x0 :y y0 :w w :h hc :title "" :text markup
                        :format 'tadidy-markup
                        :color (pcase way ('scroll #xf3e4c0) ('board #xffffff))
                        :style (pcase way
                                 ('bubble (list :silhouette (if flip 'bubble-right 'bubble-left)))
                                 ('board '(:outline rail))
                                 ('scroll nil)
                                 (_ '(:presence raised))))
                  (and (eq way 'scroll) roll-file
                       (list :id "play-roll-top" :kind 'image :x (- x0 (* 12 s)) :y (- y0 (* 11 s))
                             :w (+ w (* 24 s)) :h (* 22 s) :title "" :image roll-file))
                  (and (eq way 'scroll) roll-file
                       (list :id "play-roll-bottom" :kind 'image :x (- x0 (* 12 s)) :y (- (+ y0 hc) (* 11 s))
                             :w (+ w (* 24 s)) :h (* 22 s) :title "" :image roll-file))
                  (and side
                       (list :id "play-image" :kind 'image :x (- (+ x0 w) 10 iw) :y (+ y0 head)
                             :w iw :h ih :title "" :image image))
                  (and more (= u 1.0)
                       (list :id "play-page" :kind 'caption :x (- (+ x0 w) 8 lw) :y (- (+ y0 hc) 6 (* 1.3 f))
                             :w lw :h (* 1.3 f) :title "" :format 'tadidy-markup
                             :text (format "<span size=\"%d\" alpha=\"60%%\">%s</span>"
                                           (tadidy--play-pt (* 0.85 f)) label))))))))

(defun tadidy--play-draw (u)
  "Show the card of the current object of the play at the part U of its animation.
U goes from 0.0 to 1.0.  Add, change or delete the nodes of
`tadidy--play-nodes', above the other nodes.  A new card that opens,
a board and the full screen fade in.  An object that opens grows: see
`tadidy--place-item'."
  (let* ((p tadidy--play)
         (way (plist-get p :way))
         (old (plist-get p :nodes))
         (nodes (tadidy--play-nodes u))
         (fade (and (not old) (memq way '(open board full)) (nth 4 (assq way tadidy--play-looks))))
         (rary-inhibit-change-hooks t)
         (rary-fx nil))
    (dolist (o old)
      (unless (seq-find (lambda (n) (equal (plist-get n :id) (plist-get o :id))) nodes)
        (when (rary-node (plist-get o :id))
          (rary-delete-node (plist-get o :id)))))
    (dolist (n nodes)
      (let* ((id (plist-get n :id))
             (o (seq-find (lambda (o) (equal id (plist-get o :id))) old)))
        (cond ((not (rary-node id))
               (apply #'rary-add-node n)
               (rary-raise-node id)
               (when fade
                 (rary-fade-node id 0.0 1.0 fade)))
              ((not (equal n o))
               (apply #'rary-update-node id
                      (cl-loop for (key v) on n by #'cddr
                               unless (or (memq key '(:id :kind)) (equal v (plist-get o key)))
                               append (list key v)))))))
    (plist-put p :nodes nodes)
    (plist-put p :u u)
    (when (eq way 'open)
      (plist-put p :grow (- 1 (expt (- 1 u) 3)))
      (tadidy--place-item (plist-get p :id)))))

(defun tadidy--play-animate (&optional page)
  "Show the card of the current object of the play with its animation.
See `tadidy--play-looks' and `tadidy--play-draw'.  PAGE non-nil is a
new page of the same card: a bubble types its text again, the other
cards change at once."
  (let* ((p tadidy--play)
         (way (plist-get p :way))
         (time (cond ((eq way 'bubble)
                      (/ (length (string-join (nth (plist-get p :page) (plist-get p :pages)) "\n"))
                         tadidy--play-speed))
                     (page 0)
                     (t (nth 4 (assq way tadidy--play-looks)))))
         (start nil))
    (rary-stop-animation 'tadidy-play)
    (if (<= time 0)
        (tadidy--play-draw 1.0)
      (tadidy--play-draw 0.0)
      (rary-run-animation
       'tadidy-play
       (lambda (now)
         (when (and now (eq p tadidy--play) (plist-get p :shown))
           (let ((u (if (= now 1.0e+INF) 1.0 (min 1.0 (/ (- now (or start (setq start now))) time)))))
             (tadidy--play-draw u)
             (< u 1.0))))))))

(defun tadidy--play-hide ()
  "Remove the card of the current object of the play, its growth and its glow."
  (when-let* ((p tadidy--play))
    (rary-stop-animation 'tadidy-play)
    (let ((rary-inhibit-change-hooks t)
          (rary-fx nil))
      (dolist (n (plist-get p :nodes))
        (when (rary-node (plist-get n :id))
          (rary-delete-node (plist-get n :id)))))
    (let ((id (plist-get p :id)))
      (plist-put p :nodes nil)
      (plist-put p :shown nil)
      (plist-put p :id nil)
      (when (and id (tadidy--item id))
        (tadidy--place-item id)
        (when (eq (plist-get p :way) 'open)
          (tadidy--glow nil))))))

;;;;;;; Commands of the play

(defun tadidy-play ()
  "Play the world: present its sections one by one, in the order of the file.
Start at the object near the player, else at the first object.  For
each object, the player walks to it, then the object presents the
title and the text of its section in its way: see `tadidy--play-way'
and `tadidy--play-nodes'.  The play waits for the keys of
`tadidy--play-map': \\<tadidy--play-map>\\[tadidy-play-next] shows the next page, else the next object;
\\[tadidy-play-space] shows all the text first; \\[tadidy-play-previous] goes back; \\[tadidy-play-open] opens the section in
Org; \\[tadidy-play-stop] stops.  A click on an object goes to it.  During the play,
the place is not dim: see `tadidy--dim-target'.  After the last
object, the card « Fin » shows: see `tadidy--play-end'.
To present one object only, see `tadidy-preview'."
  (interactive)
  (unless (tadidy--in-world-p)
    (user-error "Jouer : entrez d'abord dans un monde"))
  (let ((ids (tadidy--world-ids)))
    (if (not ids)
        (message "Aucun objet dans ce monde")
      (tadidy--play-start (or (seq-position ids tadidy--at) 0)))))

(defun tadidy-preview ()
  "Present only the object near the player, else the selected object.
This is the play of one object: see `tadidy--preview'.  Out of a
world, or without an object of the world, signal a `user-error'."
  (interactive)
  (unless (tadidy--in-world-p)
    (user-error "Aperçu : entrez d'abord dans un monde"))
  (let ((ids (tadidy--world-ids)))
    (tadidy--preview (or (seq-find (lambda (id) (member id ids)) (list tadidy--at (tadidy--selected)))
                         (user-error "Aperçu : approchez-vous d'un objet du monde")))))

(defun tadidy--preview (id)
  "Present the section of the object ID of the world, as the play does.
The player walks to the object, then the object presents its pages.
The keys are the keys of the play: see `tadidy-play'.  To go out of
the object, before its first page or after its last page, stops the
play with no card « Fin »: see `tadidy--play-goto'.  When ID is not an
object of the world, do nothing."
  (when-let* ((i (seq-position (tadidy--world-ids) id)))
    (tadidy--play-start i t)))

(defun tadidy--play-start (i &optional only)
  "Start the play of the world at the object I, see `tadidy-play'.
ONLY non-nil plays the object I only: see `tadidy--preview'.
The mode Construire ends, and the numbers and the red thread hide:
see `tadidy--place-scene'."
  (rary-hide-popover)
  (setq tadidy--build-mode nil
        tadidy--tile nil
        tadidy--reorder nil
        tadidy--play (list :i i :page 0 :only only))
  (tadidy--palace-redraw)
  (tadidy--dim-update)
  (tadidy--play-goto i))

(defun tadidy--play-goto (i &optional last)
  "Go to the object I of the play: the player walks to it, then it presents.
Show its first page, or its last page when LAST is non-nil: see
`tadidy--play-arrived'.  After the last object, end the play: see
`tadidy--play-end'.  The play of one object (see `tadidy--preview')
stops when I is another object, with no card « Fin »."
  (let ((ids (tadidy--world-ids)))
    (cond
     ((and (plist-get tadidy--play :only) (/= i (plist-get tadidy--play :i)))
      (tadidy-play-stop))
     ((>= i (length ids))
      (tadidy--play-end))
     (t
      (tadidy--play-hide)
      (plist-put tadidy--play :i i)
      (plist-put tadidy--play :page (if last -1 0))
      (tadidy--set-hud)
      (tadidy--go (nth i ids))))))

(defun tadidy--play-arrived (id)
  "Present the section of item ID when it is the current object of the play.
The player arrived at it: see `tadidy--goal-done'."
  (when (and tadidy--play (equal id (nth (plist-get tadidy--play :i) (tadidy--world-ids))))
    (tadidy--play-show id)))

(defun tadidy--play-show (id)
  "Make the object of item ID present its section: see `tadidy--play-nodes'.
A bubble makes the object react (see `tadidy--react'), an object that
opens glows (see `tadidy--glow'), and for the full screen the camera
goes to the object."
  (let* ((p tadidy--play)
         (item (tadidy--item id))
         (way (tadidy--play-way item)))
    (plist-put p :id id)
    (plist-put p :way way)
    (plist-put p :section (tadidy--play-section (plist-get item :marker)))
    (plist-put p :shown t)
    (plist-put p :rows nil)
    (pcase way
      ('bubble (tadidy--react id))
      ('open (tadidy--glow id))
      ('full (setq tadidy--look (- (tadidy--node-cx id) (tadidy-motion-state-x tadidy--body)))
             (when-let* ((view (tadidy--camera-target (nth 2 (tadidy--cam-view)))))
               (apply #'tadidy--glide (append view '(0.4))))))
    (tadidy--play-measure)
    (when (< (plist-get p :page) 0)
      (plist-put p :page (1- (length (plist-get p :pages)))))
    (tadidy--play-animate)))

(defun tadidy-play-next ()
  "Show the next page of the section, else go to the next object of the play."
  (interactive)
  (when-let* ((p tadidy--play))
    (if (and (plist-get p :shown) (< (1+ (plist-get p :page)) (length (plist-get p :pages))))
        (progn (plist-put p :page (1+ (plist-get p :page)))
               (tadidy--play-animate t))
      (tadidy--play-goto (1+ (plist-get p :i))))))

(defun tadidy-play-space ()
  "Show all the text of the card at once, else do `tadidy-play-next'."
  (interactive)
  (if (and (plist-get tadidy--play :shown) (< (plist-get tadidy--play :u) 1.0))
      (rary-stop-animation 'tadidy-play t)
    (tadidy-play-next)))

(defun tadidy-play-previous ()
  "Show the page before, else go to the last page of the object before."
  (interactive)
  (when-let* ((p tadidy--play))
    (cond ((and (plist-get p :shown) (> (plist-get p :page) 0))
           (plist-put p :page (1- (plist-get p :page)))
           (tadidy--play-animate t))
          ((or (> (plist-get p :i) 0) (plist-get p :only)) (tadidy--play-goto (1- (plist-get p :i)) t))
          (t (message "Premier objet du monde")))))

(defun tadidy-play-open ()
  "Stop the play, then open the section of the current object in an Org window.
See `tadidy--world-open'."
  (interactive)
  (when-let* ((id (and tadidy--play (nth (plist-get tadidy--play :i) (tadidy--world-ids)))))
    (tadidy-play-stop)
    (tadidy--world-open id)))

(defun tadidy-play-stop ()
  "Stop the play of the world.
The numbers and the red thread show again, and the dim layer comes
back when no clock runs."
  (interactive)
  (when tadidy--play
    (tadidy--play-hide)
    (setq tadidy--play nil)
    (tadidy--palace-redraw)
    (tadidy--dim-update)))

(defun tadidy--play-end ()
  "End the play after the last object, and show the card « Fin ».
The card gives the title of the world.  « Rejouer » plays again
from the first object.  « Publier… » exports the world: see
`tadidy--play-publish'.  « Fermer » (\\`RET', \\`<escape>') closes
the card."
  (let ((board (current-buffer))
        (title (plist-get (car tadidy--places) :title)))
    (tadidy-play-stop)
    (rary-show-panel
     (list :title "Fin"
           :subtitle title
           :width 380
           :sections nil
           :buttons '((:key again :label "Rejouer")
                      (:key publish :label "Publier…")
                      (:key close :label "Fermer" :hint "RET" :primary t)))
     (lambda (action _values)
       (when (buffer-live-p board)
         (with-current-buffer board
           (pcase action
             ('again (tadidy--play-start 0))
             ('publish (tadidy--play-publish)))))))))

(defun tadidy--play-publish ()
  "Run `org-export-dispatch' in the buffer of the file of the world.
The buffer shows in a window at the right of the game.  The user
chooses the export there: HTML, Markdown, a blog..."
  (when-let* ((buf (tadidy--room-buffer (plist-get (car tadidy--places) :source)))
              (win (display-buffer buf '(display-buffer-in-direction (direction . right)
                                                                     (window-width . 0.4)))))
    (select-window win)
    (with-current-buffer buf
      (org-export-dispatch))))

(defun tadidy--play-click (event)
  "Take the mouse press EVENT during the play of a world, and return non-nil.
A press on another object of the world goes to it: see
`tadidy--play-goto'.  The play of one object stops there.  The other
presses do nothing.  Out of the play,
return nil."
  (when tadidy--play
    ;; ponytail: rary has no public function for the canvas pixel of an event.
    (pcase-let* ((`(,px . ,py) (rary--event-xy event))
                 (hit (rary-hit px py))
                 (id (and (eq (car hit) 'node) (tadidy--item-id (cadr hit))))
                 (i (and id (seq-position (tadidy--world-ids) id))))
      (when (and i (/= i (plist-get tadidy--play :i)))
        (tadidy--play-goto i)))
    t))

(defun tadidy--play-help-line ()
  "Return the help line of the HUD during the play of a world.
It gives the number of the object, its title and the keys of the
play: « 3 / 7 · TITLE · → suivant · ← précédent · Espace page · Échap fin ».
The play of one object gives « Aperçu » in place of the number: see
`tadidy--preview'."
  (let* ((ids (tadidy--world-ids))
         (i (plist-get tadidy--play :i)))
    (format "%s · %s · → suivant · ← précédent · Espace page · Échap fin"
            (if (plist-get tadidy--play :only) "Aperçu" (format "%d / %d" (1+ i) (length ids)))
            (or (plist-get (tadidy--item (nth i ids)) :title) ""))))

(defvar-keymap tadidy--play-map
  :doc "Keys during the play of a world, see `tadidy-play'.
The map is active while `tadidy--play' is non-nil, above the keys of
the game: see `emulation-mode-map-alists'.  The other keys do nothing,
but the press of the mouse, \\`C-x', \\`M-x', \\`C-g' and \\`C-h' keep
their command."
  "<right>" #'tadidy-play-next
  "SPC" #'tadidy-play-space
  "<left>" #'tadidy-play-previous
  "RET" #'tadidy-play-open
  "<return>" #'tadidy-play-open
  "<escape>" #'tadidy-play-stop
  "q" #'tadidy-play-stop
  "<down-mouse-1>" nil
  "C-x" nil
  "M-x" nil
  "C-g" nil
  "C-h" nil
  "<switch-frame>" nil
  "<select-window>" nil
  "<mouse-movement>" nil)

(define-key tadidy--play-map [t] #'ignore)

(defvar tadidy--play-alist (list (cons 'tadidy--play tadidy--play-map))
  "The keys of the play of a world for `emulation-mode-map-alists'.")

(add-to-list 'emulation-mode-map-alists 'tadidy--play-alist)

;;;;;; Memory palace

;; A file of the rooms with #+TADIDY_ROOM: palace, or with no kind.  The
;; headings of level 1 are rooms, side by side, with an arch between
;; two rooms.  The headings of level 2 are the objects of their room.

(defconst tadidy--palace-slot 200
  "Distance in world units between two places of a room of the palace.
An object without a place in Org stands on the floor at the next free
place: see `tadidy--palace-layout'.")

(defconst tadidy--palace-snap 40
  "Height in world units above a surface where an object of the palace stands.
See `tadidy--palace-hold'.")

(defconst tadidy--palace-chain 160
  "Distance in world units below the ceiling where an object of the palace hangs.
See `tadidy--palace-hold'.")

(defconst tadidy--palace-catalogue
  '(("Chambre"
     ("Lit" home-lit floor 55) ("Table de chevet" home-chevet floor 60) ("Armoire" home-armoire floor 230)
     ("Commode" home-commode floor 90) ("Lampe de chevet" home-lampe-chevet free nil)
     ("Fenêtre" home-fenetre wall nil) ("Tapis" home-tapis floor nil))
    ("Salon"
     ("Canapé" home-canape floor nil) ("Fauteuil" home-fauteuil floor nil)
     ("Table basse" home-table-basse floor 45) ("Télévision" home-television floor nil)
     ("Bibliothèque" home-bibliotheque floor 240) ("Cheminée" home-cheminee floor 160))
    ("Cuisine"
     ("Réfrigérateur" home-frigo floor 230) ("Cuisinière" home-cuisiniere floor 105)
     ("Évier" home-evier floor 105) ("Table" home-table floor 90) ("Chaise" home-chaise floor nil)
     ("Placard mural" home-placard wall nil) ("Bouilloire" home-bouilloire free nil))
    ("Salle de bain"
     ("Baignoire" home-baignoire floor nil) ("Lavabo" home-lavabo floor nil)
     ("Toilettes" home-toilettes floor nil) ("Porte-serviette" home-serviette wall nil)
     ("Lave-linge" home-lave-linge floor 110))
    ("Bureau"
     ("Bureau" home-bureau floor 95) ("Chaise de bureau" home-chaise-bureau floor nil)
     ("Ordinateur" home-ordinateur free nil) ("Lampe de bureau" home-lampe-bureau free nil)
     ("Classeur" home-classeur floor 150))
    ("Jardin"
     ("Arbre" home-arbre floor nil) ("Banc" home-banc floor nil) ("Fontaine" home-fontaine floor nil)
     ("Massif de fleurs" home-massif floor nil) ("Boîte aux lettres" home-boite-lettres floor nil)
     ("Barrière" home-barriere floor nil) ("Balançoire" home-balancoire floor nil))
    ("Entrée"
     ("Porte-manteau" home-porte-manteau floor nil) ("Console" home-console floor 90)
     ("Meuble à chaussures" home-meuble-chaussures floor 70) ("Parapluies" home-parapluies floor nil))
    ("Palais"
     ("Socle" palace-pedestal floor 80) ("Lampadaire" palace-floor-lamp floor nil)
     ("Buste" palace-obj-buste free nil) ("Vase" palace-obj-vase free nil)
     ("Plante" palace-obj-plante free nil) ("Livres" palace-obj-livres free nil)
     ("Horloge" palace-obj-horloge free nil) ("Clé" palace-obj-cle free nil)
     ("Coffre" palace-obj-coffre floor nil) ("Globe" palace-obj-globe free nil)
     ("Tableau" palace-obj-tableau free nil) ("Bougeoir" palace-obj-bougeoir free nil)
     ("Miroir" palace-obj-miroir free nil) ("Lanterne" palace-obj-lanterne ceiling nil)
     ("Pastille" palace-pin wall nil) ("Cristal" cave-crystal floor nil) ("Rocher" cave-rock floor nil)
     ("Colonne" palace-column floor nil)))
  "The drawings of the objects of the palace, by category.
Each element is (CATEGORY (LABEL ASSET PLACE TOP) ...).  A drawing
is as `tadidy--habit-kinds': `tadidy--put-image' writes ASSET in the
property TADIDY_ASSET.  PLACE tells where the object goes:
- `floor': on the floor, always (its y is 0).
- `wall': on the wall at the height of the drop, with no hanger.
- `ceiling': on a chain from the ceiling, at the height of the drop.
- `free': the rules of `tadidy--palace-hold'.
TOP, a number or nil, is the height in world units of the top of the
drawing above its bottom: a platform where the player and the free
objects stand.  See `tadidy--palace-place' and `tadidy--palace-layout'.
The tile bar of the mode Construire shows one category: see
`tadidy--build-tiles'.")

(defun tadidy--palace-place (asset)
  "Return (PLACE . TOP) of the drawing ASSET of the palace.
See `tadidy--palace-catalogue'.  An image of the user (a file name)
and an asset out of the catalogue are `free', with no top."
  (or (seq-some (lambda (category)
                  (when-let* ((drawing (seq-find (lambda (d) (eq asset (nth 1 d))) (cdr category))))
                    (cons (nth 2 drawing) (nth 3 drawing))))
                tadidy--palace-catalogue)
      '(free)))

(defconst tadidy--palace-tour-stop 1.5
  "Time in seconds of a stop on an object in the walk of memory.")

(defconst tadidy--palace-tour-speed 600
  "Speed in world units per second of the camera in the walk of memory.")

(defconst tadidy--palace-decors
  '((lin "Lin") (sauge "Sauge") (brume "Brume") (faience "Faïence") (vide "Vide")
    (jardin "Jardin") (marbre "Marbre") (jade "Jade") (rose "Rose poudré") (ardoise "Ardoise")
    (bibliotheque "Bibliothèque") (grotte "Grotte") (image "Image"))
  "The decors of a room of the palace: (DECOR LABEL).
DECOR is a value of the property TADIDY_DECOR of the heading of the
room.  `lin', `sauge', `brume' and `faience' are the rooms of a
house.  `vide' is a plain wall in the color of the property
TADIDY_COLOR, above a floor.  `marbre', `jade', `rose' and `ardoise'
are marble: see `tadidy--palace-tints'.  The decor `image' shows the
image file of the property TADIDY_BACKGROUND on the wall.  See
`tadidy--palace-decor'.")

(defconst tadidy--palace-tints '((marbre . 0) (jade . 120) (rose . -45) (ardoise . 180))
  "The marble decors of the palace: (DECOR . DEGREES).
DEGREES turns the hue of the marble colors of the palette `palace':
see `tadidy--palace-color'.")

(defun tadidy--palace-room-decor (decor background rank &optional color)
  "Return (DECOR FILE COLOR), the decor of a room of the palace.
DECOR, BACKGROUND and COLOR are the values of the properties
TADIDY_DECOR, TADIDY_BACKGROUND and TADIDY_COLOR, strings or nil.
FILE is the absolute name of the image of the decor `image', else
nil.  COLOR is the color #xRRGGBB of the wall of the decor `vide',
else nil.  The property is #rrggbb or a color name of Emacs (see
`color-values'): nil when Emacs cannot read it.  A missing or
unknown DECOR, or `image' without a readable file, gives the house of
RANK, the rank of the room from 0: `lin', `sauge' and `brume' in
turn."
  (let ((decor (and decor (car (assq (intern-soft (downcase (string-trim decor)))
                                     tadidy--palace-decors))))
        (file (and background (expand-file-name (string-trim background))))
        ;; A #rrggbb does not depend on the frame: also in batch.
        (rgb (and color (or (color-values-from-color-spec (string-trim color))
                            (color-values (string-trim color))))))
    (cond ((and (eq decor 'image) file (file-readable-p file) (not (file-directory-p file)))
           (list 'image file nil))
          ((eq decor 'vide)
           (list 'vide nil (and rgb (apply #'logior (cl-mapcar (lambda (c shift) (ash (ash c -8) shift))
                                                               rgb '(16 8 0))))))
          ((and decor (not (eq decor 'image))) (list decor nil nil))
          (t (list (nth (mod rank 3) '(lin sauge brume)) nil nil)))))

(defun tadidy--first-line ()
  "Return the first line of text of the body of the heading at point, or nil.
The planning line, the properties and the drawers do not count."
  (save-excursion
    (let ((end (save-excursion (outline-next-heading) (point))))
      (org-end-of-meta-data t)
      (and (< (point) end)
           (re-search-forward "^[ \t]*\\([^ \t\n].*?\\)[ \t]*$" end t)
           (org-link-display-format (match-string-no-properties 1))))))

(defun tadidy--palace-rooms (buf &optional world)
  "Return the rooms of the palace in the Org buffer BUF, in the order of the file.
A room is a plist (:marker MARKER :title TITLE :objects OBJECTS
:decor DECOR :background FILE :color COLOR :width WIDTH), with DECOR,
FILE and COLOR of `tadidy--palace-room-decor'.  WIDTH is the number
of the property TADIDY_WIDTH in world units, or nil: see
`tadidy--palace-layout'.
An object is an entry of `tadidy--entry-here' (with :inner nil: it
opens no workshop) with :at (X . Y), from its properties TADIDY_X
and TADIDY_Y, or nil without them, and :subtitle, the first line of
its body.  Y is 0 or less.  :memory is its memory, the first
subheading of its heading, or nil.  An object with a memory is a
landmark: a step of the path.
The memory is a plist (:marker MARKER :title TITLE :image FILE :note
NOTE): FILE is the absolute name of its property TADIDY_IMAGE, or nil,
and NOTE the first line of its body, or nil.  The other subheadings
do not count.
WORLD, a string or nil, is the title of a world: then the file is one
room with this title.  Its marker is the start of the buffer, so its
properties are in the property drawer of the file, before the first
heading.  Each heading, at any level, is an object of the room, in
the order of the file, with no memory.  Its :subtitle is the first
line of its section (the body up to the next heading), else
« Section vide ».  Its :show is the way of its property TADIDY_SHOW,
or nil: see `tadidy--play-show-value'.  Then the label of the way
ends the :subtitle, for example « · Bulle ».  Its :complete is
non-nil when its TODO keyword is a done keyword, or, with no keyword,
when its section has text (see `tadidy--play-section').  Its :words
is the number of the words of its section.  The room of a world has
:goal, the number of the keyword #+TADIDY_WORDS when it is more than
0, else nil: see `tadidy--world-progress'.  A world that starts
with a heading has no file
drawer: its room has no properties, see `tadidy--room-prop'."
  (with-current-buffer buf
    (org-with-wide-buffer
     (goto-char (point-min))
     (let* (rooms
            (bare (and world (org-at-heading-p)))
            (get (lambda (property) (unless bare (org-entry-get nil property))))
            (room (lambda (title)
                    (pcase-let ((`(,decor ,file ,color) (tadidy--palace-room-decor (funcall get "TADIDY_DECOR")
                                                                                    (funcall get "TADIDY_BACKGROUND")
                                                                                    (length rooms)
                                                                                    (funcall get "TADIDY_COLOR"))))
                      (push (list :marker (point-marker) :title title
                                  :objects nil :decor decor :background file :color color
                                  :width (when-let* ((w (funcall get "TADIDY_WIDTH")))
                                           (and (> (string-to-number w) 0) (string-to-number w))))
                            rooms)))))
       (when world
         (funcall room world)
         (let ((case-fold-search t))
           (when (re-search-forward "^#\\+TADIDY_WORDS:[ \t]*\\([0-9]+\\)" nil t)
             (plist-put (car rooms) :goal (and (> (string-to-number (match-string 1)) 0)
                                               (string-to-number (match-string 1)))))
           (goto-char (point-min))))
       (while (re-search-forward (if world "^\\(\\*+\\) " "^\\(\\*\\*?\\) ") nil t)
         (goto-char (match-beginning 0))
         (if (and (not world) (= 1 (length (match-string 1))))
             (funcall room (substring-no-properties (org-link-display-format (org-get-heading t t t t))))
           (when rooms
             (let* ((x (org-entry-get nil "TADIDY_X"))
                    (y (org-entry-get nil "TADIDY_Y"))
                    (show (and world (tadidy--play-show-value (org-entry-get nil "TADIDY_SHOW"))))
                    (todo (org-get-todo-state))
                    (lines (and world (nth 1 (tadidy--play-section (point))))))
               ;; Its subheadings are its memory, not a workshop.
               (push (append (plist-put (tadidy--entry-here nil nil todo nil 'sky) :inner nil)
                             (list :at (and x y (cons (string-to-number x) (min 0 (string-to-number y))))
                                   :subtitle (concat (or (tadidy--first-line) (if world "Section vide" "Objet"))
                                                     (and show (concat " · " (alist-get show tadidy--play-labels))))
                                   :show show
                                   :memory (and (not world)
                                                (save-excursion (and (org-goto-first-child) (tadidy--memory-here)))))
                             (and world
                                  (list :complete (if todo (and (member todo org-done-keywords) t) (and lines t))
                                        :words (seq-count (lambda (w) (string-match-p "[[:alnum:]]" w))
                                                          (split-string (string-join lines " "))))))
                     (plist-get (car rooms) :objects)))))
         (forward-line 1))
       (nreverse (mapcar (lambda (r) (plist-put r :objects (nreverse (plist-get r :objects)))) rooms))))))

(defun tadidy--memory-here ()
  "Return the memory of the heading at point, see `tadidy--palace-rooms'."
  (let ((image (org-entry-get nil "TADIDY_IMAGE")))
    (list :marker (point-marker)
          :title (substring-no-properties (org-link-display-format (org-get-heading t t t t)))
          :image (and image (not (string-blank-p image)) (expand-file-name (string-trim image)))
          :note (tadidy--first-line))))

(defun tadidy--palace-hold (world x bottom h ceiling &optional asset)
  "Return (HOLD . BOTTOM) of an object of the palace of height H at X, BOTTOM.
X is the center of the object, BOTTOM the y of its bottom.  WORLD is a
world of the motion engine with the surfaces of the palace, CEILING
the y of the ceiling.  The new BOTTOM stays from CEILING + H to 0.
The place of the drawing ASSET (see `tadidy--palace-place') gives the
rule:
- `floor': on the floor, HOLD is nil and BOTTOM is 0.
- `wall': at BOTTOM, with no surface and no hanger: HOLD is `fixed'.
- `ceiling': at BOTTOM, on a chain from the ceiling: HOLD is `ceiling'.
- `free' (the default): an object less than `tadidy--palace-snap'
  units above a surface (or 24 units in it) stands on it: HOLD is nil
  and BOTTOM is the surface.  Else, an object with its top less than
  `tadidy--palace-chain' units below the ceiling hangs from it on a
  chain: HOLD is `ceiling'.  Else, it hangs on the wall as a picture:
  HOLD is `wall'.
See `tadidy--palace-hangers'."
  (let ((bottom (min 0 (max (+ ceiling h) bottom))))
    (pcase (car (tadidy--palace-place asset))
      ('floor '(nil . 0))
      ('wall (cons 'fixed bottom))
      ('ceiling (cons 'ceiling bottom))
      (_ (let ((surface (tadidy-motion-surface-below world x (- bottom 24))))
           (cond ((< (- surface bottom) tadidy--palace-snap) (cons nil surface))
                 ((< (- bottom h ceiling) tadidy--palace-chain) (cons 'ceiling bottom))
                 (t (cons 'wall bottom))))))))

(defun tadidy--palace-layout (place)
  "Return the layout of the palace of PLACE, or nil when its file is gone.
The exit (the door `palace-exit'), then the rooms from the left to the
right, with an arch between two rooms.  A room has a sign with its
title on the wall, and the number of its objects and of its
memories.  A world (:world in PLACE) has one room, see
`tadidy--palace-rooms', and its sign gives its progress, see
`tadidy--progress-text'.  The layout of a world also has :progress,
the value of `tadidy--world-progress', and :stage, from 0 to 4: 0
below 25 %, then one more each 25 %, 4 at 100 %.  See
`tadidy--world-props'.
An object with :at has its place: X is its center from the left of
its room, Y its bottom, and `tadidy--palace-hold' gives its :hang
and its bottom for its drawing.  An object without :at stands
on the floor at the next free place of its room,
`tadidy--palace-slot' units apart.  The top of a drawing with a TOP
\(see `tadidy--palace-place') is a platform, as wide as the object, TOP
units above its bottom (more with its size): a free object just above
it stands on it.  Nothing is written in Org.  A
secret palace (see `tadidy--place-look') has no platforms and no
hangers: its objects stand on the ground.
A room is as wide as three places, and its objects with 100 units
after the last one: this is its BASE width.  The property TADIDY_WIDTH
of the room (its :width) makes it wider, never narrower.  The palace
is as wide as the view at least.  The layout also has :rooms
\((X0 X1 MARKER TITLE DECOR BACKGROUND BASE COLOR) ...), with the
:decor, the :background and the :color of `tadidy--palace-rooms'."
  (when-let* ((buf (tadidy--room-buffer (plist-get place :source))))
    (let* ((secret (plist-get place :look))
           (world (and (plist-get place :world) (plist-get place :title)))
           (arch (car (tadidy--room-size 'palace-arch)))
           (slot (lambda (i) (+ 150 (* tadidy--palace-slot i))))
           (x 160)
           (items (list (tadidy--exit-item 40 'palace-exit)))
           platforms rooms progress)
      (dolist (room (tadidy--palace-rooms buf world))
        (when world
          (setq progress (tadidy--world-progress room)))
        (let* ((objects (plist-get room :objects))
               (free (seq-filter (lambda (o) (plist-get o :at)) objects))
               (taken (lambda (cx) (seq-some (lambda (o) (< (abs (- (car (plist-get o :at)) cx)) 60)) free)))
               (i 0)
               (right 0)
               placed tops)
          ;; The sign hangs on the wall, above the frieze of the windows.
          (let ((n (length objects))
                (m (seq-count (lambda (o) (plist-get o :memory)) objects)))
            (push (tadidy--room-item 'room-sign (+ x 40) -500 :title (plist-get room :title)
                                      :subtitle (if world
                                                    (concat "Monde · " (tadidy--progress-text progress))
                                                  (format "Pièce · %d objet%s · %d souvenir%s"
                                                          n (if (> n 1) "s" "") m (if (> m 1) "s" ""))))
                  items))
          ;; First the places and the tops of the drawings, then the holds.
          (dolist (o objects)
            (pcase-let* ((asset (tadidy-asset-for o))
                         (`(,w . ,h) (tadidy--size asset (plist-get o :done) (tadidy--factor o)))
                         (`(,ox . ,oy)
                          (or (plist-get o :at)
                              (progn (while (funcall taken (funcall slot i))
                                       (cl-incf i))
                                     (prog1 (cons (funcall slot i) 0)
                                       (cl-incf i))))))
              (setq right (max right (+ ox (/ w 2))))
              (pcase-let ((`(,place . ,top) (tadidy--palace-place asset)))
                (when (and top (not secret))
                  (push (list (round (- (+ x ox) (/ w 2.0)))
                              (round (- (if (eq place 'floor) 0 oy) (* top (tadidy--factor o))))
                              w)
                        tops)))
              (push (list o asset w h ox oy) placed)))
          (let ((world (tadidy--world-of (list :platforms tops))))
            (pcase-dolist (`(,o ,asset ,w ,h ,ox ,oy) (nreverse placed))
              (pcase-let ((`(,hang . ,bottom)
                           (cond (secret '(nil . 0))
                                 ((plist-get o :at) (tadidy--palace-hold world (+ x ox) oy h tadidy--ceiling asset))
                                 (t (cons nil oy)))))
                (push (append o (list :asset asset :x (round (- (+ x ox) (/ w 2.0))) :y (- bottom h) :w w :h h
                                      :object t :place t :hang hang))
                      items)))
            (setq platforms (append platforms (nreverse tops)))
            (let* ((base (max (+ (funcall slot (1- (max 3 i))) 150) (+ right 100)))
                   (x1 (+ x (max base (or (plist-get room :width) 0)))))
              (push (list x x1 (plist-get room :marker) (plist-get room :title)
                          (plist-get room :decor) (plist-get room :background) base
                          (plist-get room :color))
                    rooms)
              (setq x (+ x1 arch))))))
      (append (list :items (nreverse items) :platforms platforms :ladders nil
                    :x0 0 :x1 (max (if rooms (- x arch -100) 700) (tadidy--place-view-width tadidy--ceiling))
                    :ceiling tadidy--ceiling :bottom 320 :rooms (nreverse rooms))
              (and progress
                   (list :progress progress :stage (min 4 (floor (* 4 (nth 2 progress))))))))))

(defun tadidy--palace-room-at (x)
  "Return the room of the palace at X.
The room is (X0 X1 MARKER TITLE DECOR BACKGROUND BASE COLOR): see
`tadidy--palace-layout'.  The half of an arch goes with each room
beside it.  Out of the rooms, the nearest room.  Without a room,
return nil."
  (let ((rooms (plist-get tadidy--place-layout :rooms))
        (half (/ (car (tadidy--room-size 'palace-arch)) 2)))
    (or (seq-find (lambda (r) (< x (+ (nth 1 r) half))) rooms)
        (car (last rooms)))))

(defun tadidy--palace-color (decor key dark)
  "Return the color KEY of the marble DECOR of the palace in the theme DARK.
DECOR is a key of `tadidy--palace-tints'.  The colors of the marble,
of the ceiling, of the floor and of the frames turn their hue.  The
other keys are the colors of the palette `palace'."
  (let ((color (tadidy--place-color 'palace key dark))
        (degrees (alist-get decor tadidy--palace-tints 0)))
    (if (and (/= degrees 0) (memq key '(:marble :marble2 :vein :ceiling :floor :floor2 :frame)))
        (tadidy--hue color degrees)
      color)))

(defun tadidy--wall-image (file w h)
  "Return an image file that covers a wall of W by H units with the image FILE.
rary keeps the proportions of an image and draws no raster image in
an SVG file.  So ImageMagick (or GraphicsMagick) crops FILE at its
center to the proportions of W by H, at two pixels for each unit.
The crop goes in \"tadidy/backgrounds/\" of `user-emacs-directory',
with a name from the name of FILE, its time of change, its size, W
and H: a crop that exists is not made again.  Without the program,
or when it fails, return FILE: rary shows it whole, at the bottom
center of the wall.  Return nil when FILE cannot be read."
  (when (and (file-readable-p file) (not (file-directory-p file)))
    (let* ((w (round w))
           (h (round h))
           (attrs (file-attributes file))
           (dir (expand-file-name "tadidy/backgrounds/" user-emacs-directory))
           (out (expand-file-name
                 (format "%s.%s"
                         (sha1 (format "%s %S %d %d %d" file (file-attribute-modification-time attrs)
                                       (file-attribute-size attrs) w h))
                         (if (string-match-p "\\.jpe?g\\'" (downcase file)) "jpg" "png"))
                 dir))
           (magick (tadidy--magick))
           (size (format "%dx%d" (* 2 w) (* 2 h))))
      (cond ((file-exists-p out) out)
            ((not magick) file)
            (t (make-directory dir t)
               (if (and (eql 0 (call-process magick nil nil nil (expand-file-name file) "-auto-orient"
                                             "-resize" (concat size "^") "-gravity" "center"
                                             "-extent" size out))
                        (file-exists-p out))
                   out
                 file))))))

(defun tadidy--palace-decor (layout dark prefix)
  "Return the decor of the palace of LAYOUT in the theme DARK.
See `tadidy--place-kinds'.  Each room has its decor (see
`tadidy--palace-decors') from the middle of the arch at its left to
the middle of the arch at its right.  The first and the last room go
to the walls at the ends.  A palace without rooms has the decor `lin'.
- `lin', `sauge', `brume', `faience': a room of a house.  A plain wall
  in the color of the palette `palace-home', a ceiling band lighter
  than the wall with a thin molding, a light skirting board and a
  floor darker than the wall: oak planks, or gray tiles for
  `faience'.  `faience' has white tiles on the wall up to 360 units.
- `vide': a plain wall in the color of the room (TADIDY_COLOR, else
  the color :vide of `palace-home') and a low platform as the floor.
  No ceiling and no shade.
- Marble: a hall of marble with veins, tall windows with the sky of
  the day or of the night, chandeliers with their warm light
  (stronger at night), a carpet and a floor of checks.  The colors
  come from `tadidy--palace-color'.
- `bibliotheque': dark wood, bookcases full of books of varied
  heights and colors, and a floor of planks.
- `jardin': the sky of the day or of the night, far hills, trees,
  hedges, grass and flowers.  The sign of the room is on a post.
- `grotte': the rock and the stalactites of the cave, as in
  `tadidy--cave-decor'.
- `image': the wall shows the image of the room (see
  `tadidy--wall-image') from the ceiling to the wainscot, above a
  plain floor.  Without the image, the room has the house of its rank.
Each room has its three rectangles in :backdrop, from the left to the
right.  The rooms of marble, of the library and of the image have a
ceiling with a cornice.  Each room but `vide' has a shade below the
ceiling, at the foot of the wall, on the floor near the wall and
along each partition.  The partition between two rooms has the style
of the room at its left: a house has a wall in the color of its wall,
a little darker, with a door in a light frame; `vide' has a wall in
its color with the thin outline of a door; the other decors have an
arch in a wall of cream marble.  No decor has things on the floor in
front of the wall: they are objects (see `tadidy--palace-catalogue').
An object on a surface has a soft shadow below it, an object on the
wall a soft shadow behind it, an object on a chain none.  A floor
lamp has its warm light around it.  An image of the user has a frame
behind it.  In the mode Construire, each room has the grip
`palace-grip' on its right wall: see `tadidy--grip-drag'.  Golden
dust floats in the light.  The node IDs start with PREFIX."
  (let* ((c (lambda (key) (tadidy--place-color 'palace key dark)))
         (h (lambda (key) (tadidy--place-color 'palace-home key dark)))
         (ink (funcall h :shade))
         (night (tadidy--night-p (cdr (tadidy--now))))
         (x0 (plist-get layout :x0))
         (x1 (plist-get layout :x1))
         (a (- x0 1500))
         (b (+ x1 1500))
         (top (plist-get layout :ceiling))
         (half (/ (car (tadidy--room-size 'palace-arch)) 2))
         (rooms (plist-get layout :rooms))
         (arches (mapcar (lambda (r) (+ (nth 1 r) half)) (butlast rooms)))
         ;; The objects and the signs: no tree stands behind them.
         (things (tadidy--busy (list :items (plist-get layout :items))))
         backdrop items nodes)
    (cl-flet* ((add (kind coords fill &optional (layer 'back))
                 (push (list layer kind coords fill 1.0 'over) items))
               (node (name asset x y &rest more)
                 (when-let* ((n (apply #'tadidy--room-node (concat prefix "-" name) asset x y dark more)))
                   (push n nodes)))
               ;; The backdrop of a room from SA to SB: above the
               ;; ceiling, the wall, the floor.
               (back (sa sb ceiling wall0 wall1 floor0 floor1)
                 (push (list sa -1e6 sb top ceiling ceiling) backdrop)
                 (push (list sa top sb 0 wall0 wall1) backdrop)
                 (push (list sa 0 sb 1e6 floor0 floor1) backdrop))
               ;; The ceiling from DA to DB and its cornice.
               (roof (da db color)
                 (add 'rect (list da (- top 40) db top 0) (list (funcall color :frame) 1.0))
                 (add 'rect (list da top db (+ top 6) 0) (list (funcall color :gold) 0.8)))
               ;; The ink of the lines on the wall COLOR of `vide': dark on a light wall.
               (pen (color)
                 (if (> (+ (ash color -16) (logand (ash color -8) 255) (logand color 255)) 382) #x000000 #xffffff))
               ;; The wall of the house DECOR.
               (home-wall (decor)
                 (funcall h (intern (format ":%s" decor)))))
      (cl-loop
       for tail on (or rooms (list (list x0 x1 nil nil 'lin nil)))
       for i from 0
       do
       (pcase-let* ((`(,rx0 ,rx1 ,_ ,_ ,decor ,file ,_ ,color) (car tail))
                    (sa (if (= i 0) a (- rx0 half)))
                    (sb (if (cdr tail) (+ rx1 half) b))
                    ;; The part of the room out of the walls at the ends.
                    (da (max sa (- x0 10)))
                    (db (min sb (+ x1 10)))
                    ;; The ceiling and its shade stop at the walls of the arches.
                    (ra (if (= i 0) da rx0))
                    (rb (if (cdr tail) rx1 db))
                    ;; The image is a mural above the wainscot.
                    (wall (and (eq decor 'image) (tadidy--wall-image file (- rb ra) (- -114 top))))
                    (decor (if (and (eq decor 'image) (not wall))
                               (car (tadidy--palace-room-decor nil nil i))
                             decor))
                    (rand (tadidy--random (+ 2861 i)))
                    (between (lambda (lo hi) (+ lo (* (- hi lo) (funcall rand))))))
         (pcase decor
           ((or 'lin 'sauge 'brume 'faience)
            (let* ((wall (home-wall decor))
                   (light (tadidy--scale wall 1.08))
                   (oak (not (eq decor 'faience)))
                   (floor (funcall h (if oak :oak :stone)))
                   (joint (tadidy--scale floor 0.6)))
              (back sa sb light wall wall (tadidy--scale floor 0.8) (tadidy--scale floor 0.8))
              ;; The ceiling band, a little lighter than the wall, and its molding.
              (add 'rect (list da top db (+ top 30) 0) (list light 1.0))
              (add 'rect (list da (+ top 30) db (+ top 34) 0) (list (funcall h :plinth) 1.0))
              (add 'rect (list da (+ top 34) db (+ top 36) 0) (list ink 0.12))
              ;; The white tiles of the faience, with thin joints.
              (when (eq decor 'faience)
                (let ((tile (funcall h :tile)))
                  (add 'rect (list da -360 db 0 0) (list tile 1.0))
                  (cl-loop for y from -360 below 0 by 40
                           do (add 'rect (list da y db (+ y 1) 0) (list (tadidy--scale tile 0.7) 0.35)))
                  (cl-loop for x from (* 40 (ceiling da 40)) below db by 40
                           do (add 'rect (list x -360 (+ x 1) 0 0) (list (tadidy--scale tile 0.7) 0.35)))))
              ;; The skirting board with a thin shade above it.
              (add 'rect (list da -16 db -14 0) (list ink 0.2))
              (add 'rect (list da -14 db 0 0) (list (funcall h :plinth) 1.0))
              ;; The floor: two rows of oak planks of 120 to 200 units, or tiles of 60 units.
              (add 'rect (list da 0 db 60 0) (list floor 1.0))
              (if oak
                  (dolist (y '(0 30))
                    (add 'rect (list da (+ y 29) db (+ y 30) 0) (list joint 0.35))
                    (let ((x (- da (funcall between 0 200))))
                      (while (< x db)
                        (when (> x da)
                          (add 'rect (list x y (+ x 1.5) (+ y 29) 0) (list joint 0.35)))
                        (setq x (+ x (funcall between 120 200))))))
                (add 'rect (list da 29.5 db 30.5 0) (list joint 0.35))
                (cl-loop for x from (* 60 (ceiling da 60)) below db by 60
                         do (add 'rect (list x 0 (+ x 1) 60 0) (list joint 0.35))))))
           ('vide
            (let ((wall (or color (funcall h :vide))))
              (back sa sb wall wall wall wall wall)
              (add 'rect (list da 0 db 28 0) (list (pen wall) 0.12))
              (add 'rect (list da 0 db 2 0) (list (pen wall) 0.25))))
           ('bibliotheque
            (let ((l (lambda (key) (tadidy--place-color 'palace-library key dark))))
              (back sa sb (funcall l :ceiling) (funcall l :wood) (funcall l :wood2)
                    (funcall l :floor) (funcall l :floor2))
              (roof ra rb l)
              ;; Bookcases of 240 units with a post between two: four
              ;; shelves full of books, some with a gold band.
              (cl-loop for px from (* 240 (floor da 240)) below db by 240
                       for p0 = (max da px)
                       for p1 = (min db (+ px 240))
                       do
                       (add 'rect (list p0 (+ top 60) p1 -150 0) (list (funcall l :back) 1.0))
                       (dolist (sy '(-590 -460 -330 -200))
                         (let ((x (+ p0 12)))
                           (while (< (+ x 9) (- p1 12))
                             (let ((w (min (funcall between 9 18) (- p1 12 x)))
                                   (h (funcall between 70 108)))
                               (if (< (funcall rand) 0.05)
                                   (setq w (funcall between 14 30))
                                 (add 'rect (list x (- sy h) (+ x w -1) sy 0)
                                      (list (tadidy--hue (funcall l :book)
                                                         (nth (floor (funcall between 0 7)) '(0 20 35 150 195 215 335)))
                                            (funcall between 0.55 0.95)))
                                 (when (< (funcall rand) 0.4)
                                   (add 'rect (list x (- sy (* 0.75 h)) (+ x w -1) (- sy (* 0.75 h) -3) 0)
                                        (list (funcall l :gold) 0.55))))
                               (setq x (+ x w))))
                           (add 'rect (list p0 sy p1 (+ sy 9) 0) (list (funcall l :shelf) 1.0))))
                       (when (<= da px)
                         (add 'rect (list (- px 7) (+ top 40) (+ px 7) -150 0) (list (funcall l :frame) 1.0))))
              ;; The low cabinet with its panels, and the floor of planks.
              (add 'rect (list da -150 db 0 0) (list (funcall l :wood) 1.0))
              (add 'rect (list da -156 db -146 0) (list (funcall l :shelf) 1.0))
              (cl-loop for px from (* 120 (floor da 120)) below db by 120
                       when (and (<= da (+ px 12)) (<= (+ px 108) db))
                       do (add 'rect (list (+ px 12) -128 (+ px 108) -16 4) (list (funcall l :shade) 0.25)))
              (add 'rect (list da 0 db 3 0) (list (funcall l :gold) 0.35))
              (dolist (y '(22 48))
                (add 'rect (list da y db (+ y 2) 0) (list (funcall l :floor2) 0.8)))))
           ('jardin
            (let* ((g (lambda (key) (tadidy--color key dark)))
                   (sky (funcall g (if night :night :sky))))
              (back sa sb sky sky (funcall g (if night :night-sky :cloud)) (funcall g :forest) (funcall g :forest))
              ;; Stars at night, the far hill and the middle hill.
              (when night
                (dotimes (_ (round (- db da) 90))
                  (let ((r (funcall between 1.2 2.2)))
                    (add 'ellipse (list (funcall between da db) (funcall between (- top 60) -330) r r)
                         (list (funcall g :moon) (funcall between 0.4 0.8))))))
              (add 'path (tadidy--hill-path da db 0 (cdr (nth 0 tadidy--hills)))
                   (list (funcall g :slate) (funcall g :far-a)))
              (add 'path (tadidy--hill-path da db 0 (cdr (nth 1 tadidy--hills)))
                   (list (funcall g :leaf) (funcall g :mid-a)))
              ;; Trees, not behind an object or a sign, then hedges.
              (let ((x (+ ra (funcall between 40 160))))
                (while (< x (- rb 60))
                  (let ((k (funcall between 0.8 1.15)))
                    (unless (seq-some (lambda (r) (< (- (car r) 40) x (+ (cdr r) 40))) things)
                      (add 'rect (list (- x (* 7 k)) (* -150 k) (+ x (* 7 k)) 0 2) (list (funcall g :wood) 1.0))
                      (add 'ellipse (list x (* -190 k) (* 62 k) (* 70 k)) (list (funcall g :forest) 1.0))
                      (add 'ellipse (list (- x (* 34 k)) (* -150 k) (* 38 k) (* 34 k)) (list (funcall g :forest) 1.0))
                      (add 'ellipse (list (+ x (* 16 k)) (* -214 k) (* 30 k) (* 26 k)) (list (funcall g :leaf) 0.45))))
                  (setq x (+ x (funcall between 240 420)))))
              (cl-loop for hx from (* 180 (floor da 180)) below db by 180
                       for h0 = (max da (+ hx 6))
                       for h1 = (min db (+ hx 174))
                       when (< (+ h0 20) h1)
                       do (add 'rect (list h0 -70 h1 6 22) (list (funcall g :forest) 1.0))
                       (add 'rect (list (+ h0 10) -62 (- h1 10) -52 5) (list (funcall g :leaf) 0.35)))
              ;; The post of the sign, the grass and the flowers.
              (when rooms
                (add 'rect (list (+ rx0 69) -500 (+ rx0 75) 0 1) (list (funcall g :wood) 1.0)))
              (add 'rect (list da -4 db 16 0) (list (funcall g :leaf) 1.0))
              (add 'rect (list da -4 db -1 0) (list (funcall g :cream) 0.25))
              (dotimes (_ (round (- db da) 45))
                (let ((x (funcall between da db))
                      (y (funcall between -6 6)))
                  (add 'rect (list (- x 0.8) y (+ x 0.8) (+ y 8) 0) (list (funcall g :forest) 1.0))
                  (add 'ellipse (list x y 3.5 3.5)
                       (list (funcall g (nth (floor (funcall between 0 3)) '(:coral :gold :cream))) 1.0))))))
           ('grotte
            (let ((k (lambda (key) (tadidy--place-color 'cave key dark))))
              (back sa sb (funcall k :rock) (funcall k :wall2) (funcall k :wall) (funcall k :floor2) (funcall k :floor2))
              ;; Far walls of rock: soft blobs of stone.
              (dotimes (_ (round (- db da) 220))
                (let* ((r (funcall between 60 160))
                       (x (funcall between (+ da r) (- db r))))
                  (add 'ellipse (list x (funcall between (+ top 80) -80) r (* 0.6 r))
                       (list (funcall k :stone) (funcall between 0.15 0.35)))))
              ;; Stalactites below the ceiling, and the rock above it.
              (cl-loop for x from (* 90 (ceiling da 90)) to db by 90
                       do (let ((w (funcall between 30 70))
                                (h (funcall between 60 200)))
                            (add 'path (list (max da (- x w)) top (min db (+ x w)) top
                                             (+ x (funcall between -10 10)) (+ top h))
                                 (list (funcall k :wall2) 1.0))))
              (add 'rect (list da -1e6 db (+ top 2) 0) (list (funcall k :rock) 1.0))
              ;; A rocky ground, its edge, and the shade below the ceiling.
              (add 'path (append (list db 400 da 400)
                                 (cl-loop for x from (* 40 (ceiling da 40)) to db by 40
                                          append (list x (funcall between -4 6))))
                   (list 'linear 0 0 0 300 (funcall k :floor) 1.0 (funcall k :floor2) 1.0))
              (add 'rect (list da -2 db 2 0) (list (funcall k :violet) 0.35))
              (add 'rect (list ra top rb (+ top 300) 0)
                   (list 'linear 0 top 0 (+ top 300) (funcall k :shade) 0.6 (funcall k :shade) 0.0) 'front)))
           ('image
            (back sa sb (funcall c :ceiling) (funcall c :marble) (funcall c :marble2)
                  (funcall c :floor) (funcall c :floor2))
            (push (list :id (format "%s-wall%d" prefix i) :kind 'image :x ra :y top
                        :w (round (- rb ra)) :h (- -114 top) :title "" :image wall)
                  nodes)
            (roof ra rb c)
            (add 'rect (list da -114 db 0 0) (list (funcall c :marble2) 1.0))
            (add 'rect (list da -114 db -110 0) (list (funcall c :gold) 0.7))
            (add 'rect (list da 0 db 3 0) (list (funcall c :gold) 0.5)))
           (_
            (let ((m (lambda (key) (tadidy--palace-color decor key dark))))
              (back sa sb (funcall m :ceiling) (funcall m :marble) (funcall m :marble2)
                    (funcall m :floor) (funcall m :floor2))
              ;; Veins in the marble.
              (dotimes (_ (round (- db da) 260))
                (let ((x (funcall between da (- db 92)))
                      (y (funcall between (+ top 60) (+ top 480))))
                  (add 'path (list x y (+ x 90) (+ y 50) (+ x 92) (+ y 53) (+ x 2) (+ y 3))
                       (list (funcall m :vein) 0.6))))
              ;; The ceiling, a frieze above the windows and the wainscot.
              (roof ra rb m)
              (add 'rect (list da -486 db -470 0) (list (funcall m :marble2) 1.0))
              (add 'rect (list da -489 db -486 0) (list (funcall m :gold) 0.7))
              (add 'rect (list da -110 db 0 0) (list (funcall m :marble2) 1.0))
              (add 'rect (list da -114 db -110 0) (list (funcall m :gold) 0.7))
              ;; A window and a chandelier every 400 units, in the room only.
              (cl-loop for px from (* 400 (floor da 400)) to db by 400
                       for n from 0
                       for wx = (+ px 200)
                       do
                       (when (and (<= da (- wx 66)) (<= (+ wx 66) db))
                         (add 'ellipse (list wx -380 66 66) (list (funcall m :frame) 1.0))
                         (add 'rect (list (- wx 66) -380 (+ wx 66) -64 0) (list (funcall m :frame) 1.0))
                         (add 'ellipse (list wx -380 58 58) (list (funcall m (if night :night :sky)) 1.0))
                         (add 'rect (list (- wx 58) -380 (+ wx 58) -72 0)
                              (list 'linear 0 -438 0 -72 (funcall m (if night :night :sky)) 1.0
                                    (funcall m (if night :night :marble)) (if night 1.0 0.6)))
                         (add 'rect (list (- wx 2) -438 (+ wx 2) -72 0) (list (funcall m :frame) 1.0))
                         (add 'rect (list (- wx 58) -232 (+ wx 58) -228 0) (list (funcall m :frame) 1.0))
                         (unless (or night (> (+ wx 360) db))
                           (add 'path (list (- wx 58) -340 (+ wx 58) -340 (+ wx 360) 0 (+ wx 60) 0)
                                (list 'linear wx -200 (+ wx 180) 0 (funcall m :sky) 0.35 (funcall m :sky) 0.0)))
                         (add 'ellipse (list wx (+ top 100) 260 200)
                              (list 'radial wx (+ top 100) 260 (funcall m :lamp) (if night 0.45 0.18)
                                    (funcall m :lamp) 0.0))
                         (when night
                           (add 'ellipse (list wx 0 240 26)
                                (list 'radial wx 0 240 (funcall m :lamp) 0.35 (funcall m :lamp) 0.0)))
                         ;; The top of the chain (y 4 of 100 in its image) is on the ceiling.
                         (node (format "lamp%d-%d" i n) 'palace-lamp (- wx 66) (- top 5))))
              ;; The floor of soft checks, and the carpet.
              (add 'rect (list da 0 db 3 0) (list (funcall m :gold) 0.5))
              (cl-loop for x from (* 60 (floor da 60)) below db by 60
                       for even = (cl-evenp (floor x 60))
                       do (add 'rect (list (max x da) (if even 3 33) (min (+ x 60) db) (if even 33 63) 0)
                               (list (funcall m :floor2) 0.7)))
              (when rooms
                (add 'rect (list (+ rx0 30) -3 (- rx1 30) 4 2) (list (funcall m :carpet) 1.0))
                (add 'rect (list (+ rx0 30) -3 (- rx1 30) -1 0) (list (funcall m :gold) 0.8))))))
         ;; The shade below the ceiling, at the foot of the wall and on the floor near the wall.
         (unless (eq decor 'vide)
           (add 'rect (list da top db (+ top 220) 0) (list 'linear 0 top 0 (+ top 220) ink 0.18 ink 0.0) 'front)
           (add 'rect (list da -60 db 0 0) (list 'linear 0 -60 0 0 ink 0.0 ink 0.22))
           (add 'rect (list da 0 db 20 0) (list 'linear 0 0 0 20 ink 0.25 ink 0.0)))))
      ;; The walls at the ends.
      (add 'rect (list a -1e6 (- x0 10) 1e6 0) (list (funcall c :ceiling) 1.0) 'front)
      (add 'rect (list (+ x1 10) -1e6 b 1e6 0) (list (funcall c :ceiling) 1.0) 'front)
      ;; The partitions, in the style of the room at their left, and
      ;; the shade along them.  The arch of marble is in a wall of
      ;; cream marble with a cornice and a threshold: its opening is a
      ;; passage in the shade.
      (cl-loop for ax in arches
               for (left right) on rooms
               for n from 0
               do (pcase (nth 4 left)
                    ((and decor (or 'lin 'sauge 'brume 'faience))
                     (let ((wall (tadidy--scale (home-wall decor) 0.9)))
                       (add 'rect (list (- ax half) top (+ ax half) 0 0) (list wall 1.0))
                       (add 'rect (list (- ax half) -16 (+ ax half) -14 0) (list ink 0.2))
                       (add 'rect (list (- ax half) -14 (+ ax half) 0 0) (list (funcall h :plinth) 1.0))
                       (add 'rect (list (- ax 69) -200 (+ ax 69) 0 0) (list (funcall h :plinth) 1.0))
                       (add 'rect (list (- ax 59) -190 (+ ax 59) 0 0) (list wall 1.0))
                       (add 'rect (list (- ax 59) -190 (+ ax 59) 0 0) (list 'linear 0 -190 0 0 ink 0.45 ink 0.15))))
                    ('vide
                     (let* ((wall (or (nth 7 left) (funcall h :vide)))
                            (line (list (pen wall) 0.2)))
                       (add 'rect (list (- ax half) top (+ ax half) 0 0) (list wall 1.0))
                       (add 'rect (list (- ax 59) -190 (- ax 57) 0 0) line)
                       (add 'rect (list (+ ax 57) -190 (+ ax 59) 0 0) line)
                       (add 'rect (list (- ax 57) -190 (+ ax 57) -188 0) line)))
                    (_
                     (add 'rect (list (- ax half) top (+ ax half) 0 0) (list (funcall c :marble2) 1.0))
                     (add 'rect (list (- ax half 6) (- top 40) (+ ax half 6) top 0) (list (funcall c :frame) 1.0))
                     (dolist (x (list (- ax half) (+ ax half -3)))
                       (add 'rect (list x top (+ x 3) 0 0) (list (funcall c :gold) 0.7)))
                     (add 'rect (list (- ax 59) -180 (+ ax 59) 0 0)
                          (list 'linear 0 -180 0 0 (funcall c :shade) 0.35 (funcall c :shade) 0.1))
                     (add 'rect (list (- ax half) 0 (+ ax half) 8 0) (list (funcall c :frame) 1.0))
                     (node (format "arch%d" n) 'palace-arch (- ax half) -216)))
               (unless (eq (nth 4 left) 'vide)
                 (add 'rect (list (- ax half 120) top (- ax half) 0 0)
                      (list 'linear (- ax half 120) 0 (- ax half) 0 ink 0.0 ink 0.15)))
               (unless (eq (nth 4 right) 'vide)
                 (add 'rect (list (+ ax half) top (+ ax half 120) 0 0)
                      (list 'linear (+ ax half) 0 (+ ax half 120) 0 ink 0.15 ink 0.0))))
      ;; The shadow of each object: below an object on a surface, behind
      ;; an object on the wall.  None for an object on a chain.  Then the
      ;; light of each floor lamp, and a frame behind each image of the user.
      (dolist (obj (plist-get layout :items))
        (when (plist-get obj :object)
          (let* ((w (plist-get obj :w))
                 (oh (plist-get obj :h))
                 (cx (+ (plist-get obj :x) (/ w 2.0))))
            (pcase (plist-get obj :hang)
              ('nil (let ((y (+ (plist-get obj :y) oh)))
                      (add 'ellipse (list cx y (* 0.45 w) (max 6 (* 0.06 w)))
                           (list 'radial cx y (* 0.45 w) ink 0.28 ink 0.0))))
              ((or 'fixed 'wall)
               (let ((x (+ cx 4))
                     (y (+ (plist-get obj :y) (/ oh 2.0) 6)))
                 (add 'ellipse (list x y (* 0.55 w) (* 0.55 oh))
                      (list 'radial x y (* 0.55 (max w oh)) ink 0.16 ink 0.0))))))))
      (dolist (obj (plist-get layout :items))
        (when (eq (plist-get obj :asset) 'palace-floor-lamp)
          (let* ((l (lambda (key) (tadidy--place-color 'palace-library key dark)))
                 (lx (+ (plist-get obj :x) (/ (plist-get obj :w) 2.0)))
                 (ly (+ (plist-get obj :y) (* 0.2 (plist-get obj :h))))
                 (b (+ (plist-get obj :y) (plist-get obj :h))))
            (add 'ellipse (list lx ly 240 220)
                 (list 'radial lx ly 240 (funcall l :lamp) (if night 0.5 0.3) (funcall l :lamp) 0.0))
            (add 'path (list (- lx 30) ly (+ lx 30) ly (+ lx 120) b (- lx 120) b)
                 (list 'linear lx ly lx b (funcall l :lamp) 0.3 (funcall l :lamp) 0.0)))))
      (when (tadidy--building-p)
        (cl-loop for (_ rx1) in rooms
                 for n from 0
                 for last = (= n (1- (length rooms)))
                 do (node (format "grip%d" n) 'palace-grip (- (if last x1 rx1) 14) (+ top 40))))
      (cl-loop for obj in (plist-get layout :items)
               for n from 0
               when (stringp (plist-get obj :asset))
               do (when-let* ((file (tadidy-asset-file 'palace-frame dark)))
                    (let* ((w (plist-get obj :w))
                           (h (plist-get obj :h))
                           (k (max (/ (+ w 24) 100.0) (/ (+ h 24) 86.0))))
                      (push (list :id (format "%s-frame%d" prefix n) :kind 'image
                                  :x (- (+ (plist-get obj :x) (/ w 2.0)) (* 50 k))
                                  :y (- (+ (plist-get obj :y) (/ h 2.0)) (* 43 k))
                                  :w (* 100 k) :h (* 86 k) :title "" :image file
                                  :data (list :of (format "%s%d" prefix n)))
                            nodes))))
      (setq items (nconc (reverse (tadidy--palace-hangers layout dark prefix)) items)))
    (list :backdrop (nreverse backdrop)
          :decor (nreverse items)
          :nodes (nreverse nodes)
          :life (list 'dust-mote 8.0 -6.0 5.0 1.5 (list x0 -500 x1 -120) (funcall c :dust)))))

(defun tadidy--palace-hangers (layout dark _prefix)
  "Return the decor of the hangers of the objects of the palace of LAYOUT.
See `tadidy--palace-hold' and `tadidy--palace-decor'.  An object that
hangs from the ceiling has a golden chain from the ceiling to the
center of its top.  An object on the wall hangs as a picture: a wire
in V from a nail to the two corners of its top.  The colors are the
colors of the theme DARK.  The items are in the layer `back': behind
the objects and their frames.  In a room with an image on the wall
\(the decor `image'), they are in the layer `front': the image is a
node, and it hides the layer `back'."
  (let ((c (lambda (key) (tadidy--place-color 'palace key dark)))
        (ceiling (plist-get layout :ceiling))
        (half (/ (car (tadidy--room-size 'palace-arch)) 2))
        layer items)
    (cl-flet ((add (kind coords color &optional (alpha 1.0))
                (push (list layer kind coords (list color alpha) 1.0 'over) items)))
      (dolist (o (plist-get layout :items))
        (let* ((x (plist-get o :x))
               (y (plist-get o :y))
               (w (plist-get o :w))
               (cx (+ x (/ w 2.0)))
               (room (seq-find (lambda (r) (< cx (+ (nth 1 r) half))) (plist-get layout :rooms))))
          (setq layer (if (eq (nth 4 room) 'image) 'front 'back))
          (pcase (plist-get o :hang)
            ('ceiling
             ;; A rose on the ceiling, then links in turn: a ring and a bar.
             (add 'ellipse (list cx ceiling 10 5) (funcall c :gold))
             (cl-loop for ly from (+ ceiling 4) below (+ y 2) by 12
                      for ring = t then (not ring)
                      do (if ring
                             (progn (add 'ellipse (list cx (+ ly 6) 3.5 6.5) (funcall c :gold))
                                    (add 'ellipse (list cx (+ ly 6) 1.5 4) (funcall c :shade) 0.6))
                           (add 'rect (list (- cx 1) ly (+ cx 1) (+ ly 12) 1) (funcall c :gold))))
             (add 'ellipse (list cx (+ y 2) 5 3) (funcall c :gold)))
            ('wall
             ;; The nail is above the object, at a third of its width.
             (let ((ny (- y (max 16 (/ w 3.0)))))
               (add 'line (list cx ny (+ x (* 0.12 w)) (+ y 3) 1.4) (funcall c :shade) 0.8)
               (add 'line (list cx ny (+ x (* 0.88 w)) (+ y 3) 1.4) (funcall c :shade) 0.8)
               (add 'ellipse (list cx ny 3.5 3.5) (funcall c :gold))
               (add 'ellipse (list cx ny 1.5 1.5) (funcall c :shade) 0.7)))))))
    (nreverse items)))

(defconst tadidy--stage-props
  '((1 home-tapis 26 1.0 900) (1 palace-obj-plante nil 0.8 360)
    (2 home-fenetre -580 1.0 480) (2 palace-floor-lamp nil 0.75 600)
    (3 palace-obj-tableau -550 1.0 420) (3 palace-obj-vase nil 0.7 320)
    (4 world-garland -716 1.0 0))
  "The props of the stages of a world: (STAGE ASSET TOP SCALE SPACING).
The props of STAGE show from this stage up, see
`tadidy--palace-layout'.  TOP is the y of the top of the prop: on the
wall below 0, on the planks of the floor in front of the objects
above 0 (the rug), nil for a prop that stands on the floor.  The
windows and the pictures share a band of the wall, below the time
bar.  SCALE multiplies the size of the
drawing (see `tadidy--asset-size').  SPACING is the least distance
in world units between two props of ASSET.  The order is the order of
the choice of the places: a large prop first.")

(defun tadidy--world-props (layout dark prefix)
  "Return (NODES . ITEMS), the props of the stage of the world of LAYOUT.
A world furnishes its room when its sections fill: see
`tadidy--stage-props' for the props of each stage.  Stage 1 has a rug
and plants, stage 2 windows and lit floor lamps, stage 3 pictures and
vases, stage 4 a garland of lights below the ceiling and golden dust.
A stage keeps the props of the stages below it.  The props are not
items: no hover, no click, no platform.  Their NODES go behind the
objects, with :data (:prop STAGE).  ITEMS are decor items of the
layer `back': the light of the windows and of the lamps, the dust.
A prop goes from the left to the right of the room at the first
place where it is 24 units from each item and from each other prop,
SPACING units after the last prop of its drawing: the same layout
gives the same props.  The theme is DARK, the node IDs start with
PREFIX.  Out of a world, return nil."
  (when-let* ((stage (plist-get layout :stage))
              ((> stage 0))
              (room (car (plist-get layout :rooms))))
    (let* ((rx0 (nth 0 room))
           (rx1 (nth 1 room))
           (lamp (tadidy--place-color 'palace :lamp dark))
           (gold (tadidy--place-color 'palace :gold dark))
           (taken (mapcar (lambda (it) (list (plist-get it :x) (plist-get it :y)
                                             (+ (plist-get it :x) (plist-get it :w))
                                             (+ (plist-get it :y) (plist-get it :h))))
                          (plist-get layout :items)))
           (free (lambda (x0 y0 x1 y1)
                   (not (seq-some (pcase-lambda (`(,a ,b ,c ,d))
                                    (and (< (- a 24) x1) (< x0 (+ c 24)) (< (- b 24) y1) (< y0 (+ d 24))))
                                  taken))))
           (n 0)
           nodes items)
      (pcase-dolist (`(,from ,asset ,top ,scale ,spacing) tadidy--stage-props)
        (when-let* (((<= from stage))
                    (file (tadidy-asset-file asset dark)))
          (pcase-let* ((`(,w . ,h) (alist-get asset tadidy--asset-size))
                       (w (* scale w))
                       (h (* scale h))
                       (y (or top (- h)))
                       (x (+ rx0 30))
                       (next x))
            (while (<= (+ x w) (- rx1 30))
              (if (not (and (>= x next) (funcall free x y (+ x w) (+ y h))))
                  (setq x (+ x 20))
                (push (list x y (+ x w) (+ y h)) taken)
                (push (list :id (format "%s-prop%d" prefix (cl-incf n)) :kind 'image :x x :y y :w w :h h
                            :title "" :image file :data (list :prop from))
                      nodes)
                (let ((cx (+ x (/ w 2.0))))
                  (pcase asset
                    ('home-fenetre
                     (push (list 'back 'ellipse (list cx (+ y (/ h 2.0)) 150 150)
                                 (list 'radial cx (+ y (/ h 2.0)) 150 lamp 0.3 lamp 0.0) 1.0 'over)
                           items))
                    ('palace-floor-lamp
                     (push (list 'back 'ellipse (list cx (+ y (* 0.12 h)) 200 180)
                                 (list 'radial cx (+ y (* 0.12 h)) 200 lamp 0.35 lamp 0.0) 1.0 'over)
                           items))))
                (setq next (+ x w spacing)
                      x next))))))
      ;; The golden dust floats in the air of the room.
      (when (= stage 4)
        (let ((rand (tadidy--random (round rx1))))
          (dotimes (_ (round (- rx1 rx0) 40))
            (let ((r (+ 1.2 (* 1.8 (funcall rand)))))
              (push (list 'back 'ellipse (list (+ rx0 (* (- rx1 rx0) (funcall rand))) (+ -680 (* 520 (funcall rand))) r r)
                          (list gold (+ 0.35 (* 0.5 (funcall rand)))) 1.0 'over)
                    items)))))
      (cons (nreverse nodes) (nreverse items)))))

(defun tadidy--palace-drop (id)
  "Drop the object of item ID in the palace, and write its place in Org.
The room under the center of its node takes it.  Its x stays in the
room.  Its drawing gives its hold: on the floor, on the wall, on a
chain, or near a surface or the floor below it, on it; else it stays
at its height, and hangs from the ceiling or on the wall: see
`tadidy--palace-hold'.  In a secret palace, it stands on the
ground.  The properties TADIDY_X and
TADIDY_Y get its place in its room.  In another room, the subtree
goes under the heading of that room too: the undo step keeps the
whole file."
  (pcase-let* ((item (tadidy--item id))
               (node (rary-node id))
               (cx (tadidy--node-cx id))
               (room (tadidy--palace-room-at cx))
               (`(,rx0 ,rx1 ,marker ,title) room)
               (x (round (max 40 (min (- rx1 rx0 40) (- cx rx0)))))
               (y (if (plist-get (car tadidy--places) :look)
                      0
                    (round (cdr (tadidy--palace-hold tadidy--world (+ rx0 x)
                                                     (+ (rary-node-y node) (rary-node-h node))
                                                     (rary-node-h node) (plist-get tadidy--place-layout :ceiling)
                                                     (plist-get item :asset))))))
               (put (lambda ()
                      (org-entry-put nil "TADIDY_X" (number-to-string x))
                      (org-entry-put nil "TADIDY_Y" (number-to-string y))))
               (same (eq room (tadidy--palace-room-at (+ (plist-get item :x) (/ (plist-get item :w) 2.0))))))
    (cond ((not room) (tadidy--put-back id))
          (same (tadidy--change id put (concat "Objet déplacé : " (plist-get item :title))))
          (t (tadidy--change id (lambda ()
                                  (funcall put)
                                  (tadidy--refile marker))
                             (format "Objet déplacé dans « %s » : %s" title (plist-get item :title))
                             t)))
    (message "Dans Org : propriétés TADIDY_X et TADIDY_Y (%s)"
             (substitute-command-keys "\\<org-mode-map>\\[org-set-property]"))))

(defun tadidy--refile (marker)
  "Move the subtree at point to the end of the subtree of the room at MARKER.
The subtree gets the level 2, as an object.  The text moves with no
change of the kill ring."
  (org-back-to-heading t)
  (let* ((start (point))
         (end (save-excursion (org-end-of-subtree t t) (point)))
         (text (buffer-substring start end)))
    (delete-region start end)
    (goto-char marker)
    (org-end-of-subtree t t)
    (unless (bolp)
      (insert "\n"))
    (org-paste-subtree 2 text)))

(defun tadidy--palace-tour ()
  "Walk through the memory of the palace: the camera goes from object to object.
The order is the order of the file.  The camera stops
`tadidy--palace-tour-stop' seconds on each object and shows its
popover: its number, its title and its memory (see `tadidy--popover').
This is the free walk: all shows.  An object without a memory is not
a stop.  Any key stops the walk.  See `tadidy--review-run'."
  (let ((stops (delq nil (mapcar (lambda (it)
                                   (when-let* (((tadidy--palace-object-p it))
                                               ((plist-get it :memory))
                                               (id (tadidy--marker-id (plist-get it :marker))))
                                     (cons (+ (plist-get it :x) (/ (plist-get it :w) 2.0)) id)))
                                 (plist-get tadidy--place-layout :items)))))
    (if (not stops)
        (message "Aucun souvenir dans le palais")
      (tadidy--review-run (tadidy-motion-state-x tadidy--body) (car (car (last stops)))
                          tadidy--palace-tour-speed tadidy--palace-tour-stop stops))))

(defun tadidy--object-drawings (item)
  "Return the tiles of the section Dessin of the panel of an object.
ITEM is the item of the object to change, or nil for a new object.
The tiles are the drawing of now (for ITEM only), the drawings of
the category of the tile bar (see `tadidy--palace-category'; the
category « Palais » for « Mes images »), the images of
`tadidy-image-library', \"Image personnelle…\" and the default
drawing: `tadidy--sheet-tiles' at most."
  (let ((file (lambda (asset) (tadidy-asset-file asset (tadidy--dark-p))))
        (drawings (cdr (or (assoc (tadidy--palace-category) tadidy--palace-catalogue)
                           (assoc "Palais" tadidy--palace-catalogue)))))
    (append
     (and item (list (list :value 'current :label "Actuel" :image (funcall file (plist-get item :asset)))))
     (mapcar (lambda (k) (list :value k :label (car k) :image (funcall file (nth 1 k))))
             drawings)
     ;; ponytail: the first images of the library only; tadidy-images shows all.
     (mapcar (lambda (f) (list :value (list 'image f) :label (file-name-base f) :image f))
             (seq-take (tadidy--library-images) (- tadidy--sheet-tiles 3 (length drawings))))
     (list '(:value image :label "Image personnelle…")
           (list :value 'default :label "Par défaut"
                 :image (funcall file (tadidy-asset-for (append '(:image nil :asset-name nil)
                                                                (or item '(:title ""))))))))))

(defun tadidy--object-panel (&optional x y id)
  "Show the panel of a new object of the palace at the world point X, Y.
X, Y is the center of the bottom of the object, by default the place
of the player: see `tadidy--object-create'.  Without a room, show the
panel of a new room: see `tadidy--room-panel'.  With ID, show the same
panel for the object of item ID, with its values, to change it.
The panel has two columns.  At the left: Titre (the heading) and Note
\(the first line of the body, the subtitle of the popover).  At the
right: Dessin (the tiles of `tadidy--object-drawings'), with the
switch \"Garder l'image dans ma bibliothèque\" for \"Image
personnelle…\", then Taille (TADIDY_SCALE), in a world Présentation
\(TADIDY_SHOW, see `tadidy--play-labels': « Auto » removes it), and
the button \"Gérer mes images…\".  Créer, or Enregistrer for ID,
writes all in one undo step.  \"Image personnelle…\" reads an image
file after the panel."
  (let* ((board (current-buffer))
         (item (and id (tadidy--item id)))
         (marker (plist-get item :marker))
         (x (or x (tadidy-motion-state-x tadidy--body)))
         (y (or y (tadidy-motion-state-y tadidy--body)))
         (old (if item
                  (org-with-point-at marker
                    `((title . ,(substring-no-properties (org-get-heading t t t t)))
                      (note . ,(or (tadidy--first-line) ""))
                      (drawing . current)
                      (size . ,(car (assoc (or (plist-get item :scale) 1.0) tadidy--sizes)))
                      (show . ,(or (plist-get item :show) 'auto))
                      (keep . t)))
                '((title . "") (note . "") (drawing . default) (size . 1.0) (show . auto) (keep . t))))
         (values (copy-alist old)))
    (cl-labels
        ((value (key) (alist-get key values))
         (spec (&optional error)
           (let* ((drawings (tadidy--object-drawings item))
                  (drawing (if (member (value 'drawing) (mapcar (lambda (o) (plist-get o :value)) drawings))
                               (value 'drawing)
                             (if item 'current 'default))))
             (list
              :title (if item "Modifier l'objet" "Nouvel objet")
              :subtitle (nth 3 (tadidy--palace-room-at (if item (tadidy--node-cx id) x)))
              :anchor id
              :columns '(340 570)
              :sections
              `((:label "Titre"
                 :items ((:type field :key title :value ,(value 'title) :placeholder "Clé de la cave"
                          :submit t :error ,error)))
                (:label "Note"
                 :items ((:type field :key note :value ,(value 'note) :placeholder "Sous le pot de fleurs"
                          :detail "Facultative : la ligne sous le titre" :submit t)))
                (:label "Dessin" :column 2
                 :items ((:type chips :key drawing :value ,drawing :options ,drawings)
                         ,@(and (eq drawing 'image)
                                `((:type toggle :key keep :value ,(value 'keep)
                                   :label "Garder l'image dans ma bibliothèque"
                                   :detail ,(abbreviate-file-name tadidy-image-library))))))
                (:label "Taille" :column 2
                 :items ((:type chips :key size :value ,(value 'size)
                          :options ,(mapcar (pcase-lambda (`(,v ,label)) (list :value v :label label))
                                            tadidy--sizes))))
                ,@(and (tadidy--in-world-p)
                       `((:label "Présentation" :column 2
                          :items ((:type chips :key show :value ,(value 'show)
                                   :options ,(mapcar (pcase-lambda (`(,v . ,label)) (list :value v :label label))
                                                     tadidy--play-labels))))))
                (:column 2
                 :items ((:type buttons :buttons ((:key images :label "Gérer mes images…"))))))
              :buttons (if item
                           '((:key back :label "Annuler" :hint "Échap")
                             (:key save :label "Enregistrer" :hint "RET" :primary t))
                         '((:key back :label "Annuler")
                           (:key create :label "Créer" :hint "RET" :primary t)))
              :footer (concat "Dans Org : " (tadidy--keys "\\<org-mode-map>\\[org-insert-subheading]"))
              :focus 'title)))
         (answer (action new)
           (dolist (v new)
             (setf (alist-get (car v) values) (cdr v)))
           (pcase action
             ('change (rary-panel-update (spec)))
             ('images (tadidy-images (lambda ()
                                       (when (buffer-live-p board)
                                         (with-current-buffer board
                                           (rary-show-panel (spec) #'answer))))))
             ((or 'create 'save)
              (let ((title (string-trim (or (value 'title) "")))
                    (note (string-trim (or (value 'note) ""))))
                (cond ((string-empty-p title) (rary-show-panel (spec "Écrivez un titre") #'answer))
                      ((buffer-live-p board)
                       (with-current-buffer board
                         (let ((kind (pcase (value 'drawing)
                                       ('current 'current)
                                       ('default nil)
                                       (d (tadidy--kind-resolve d (value 'keep))))))
                           (if item
                               (tadidy--object-save marker old title note kind (value 'size) (value 'show))
                             (tadidy--object-create x y title note kind (value 'size) nil (value 'show))))))))))))
      (if (or item (tadidy--palace-room-at x))
          (rary-show-panel (spec) #'answer)
        (tadidy--room-panel)))))

(defun tadidy--object-save (marker old title note kind size &optional show)
  "Write the changes of the object at MARKER in one undo step.
OLD are the values of the panel of `tadidy--object-panel' before the
changes.  TITLE, NOTE, SIZE and SHOW are the new values; KIND is the
new drawing for `tadidy--put-image', or `current' for no change.  SHOW
is the way of TADIDY_SHOW, `auto' to remove it, or nil out of a world.
Without a change, write nothing."
  (let* ((changed (lambda (key v) (not (equal v (alist-get key old)))))
         (title-p (funcall changed 'title title))
         (note-p (funcall changed 'note note))
         (size-p (funcall changed 'size size))
         (show-p (funcall changed 'show show)))
    (when (or title-p note-p size-p show-p (not (eq kind 'current)))
      (tadidy--change-at marker
                         (lambda ()
                           (when title-p
                             (org-edit-headline title))
                           (when note-p
                             (tadidy--put-first-line note))
                           (unless (eq kind 'current)
                             (tadidy--put-image kind))
                           (when size-p
                             (tadidy--put-scale size))
                           (when show-p
                             (tadidy--put-property "TADIDY_SHOW" (and (not (eq show 'auto)) (symbol-name show)))))
                         (concat "Objet modifié : " title)))))

(defun tadidy--object-create (x y title &optional note kind scale label show)
  "Make the object TITLE of the palace at the world point X, Y.
X, Y is the center of the bottom of the object.  Its room is the room
at X, and its x stays in the room.  Its y gets the hold of
`tadidy--palace-hold' for its height and its drawing; in a secret
palace, it is 0.  Its heading goes after the last object of its
room that is at its left: the path goes from the left to the right.
In a world, it goes after the object with the largest x at its left,
at the level of that object: see `tadidy--add-object'.
See `tadidy--add-object' for NOTE, KIND, SCALE, LABEL and SHOW."
  (pcase-let* ((`(,rx0 ,rx1 ,marker) (tadidy--palace-room-at x))
               (rx (round (max 40 (min (- rx1 rx0 40) (- x rx0)))))
               (asset (tadidy-asset-for (list :title title
                                              :image (pcase kind (`(image ,file) file))
                                              :asset-name (and (stringp (car-safe kind)) (nth 1 kind)))))
               (h (cdr (tadidy--size asset nil scale)))
               (y (if (plist-get (car tadidy--places) :look)
                      0
                    (cdr (tadidy--palace-hold tadidy--world (+ rx0 rx) y h
                                              (plist-get tadidy--place-layout :ceiling) asset))))
               (cx (lambda (it) (+ (plist-get it :x) (/ (plist-get it :w) 2.0))))
               (left (seq-filter (lambda (it)
                                   (let ((cx (funcall cx it)))
                                     (and (plist-get it :object) (< rx0 cx rx1) (< cx (+ rx0 rx)))))
                                 (plist-get tadidy--place-layout :items)))
               (after (plist-get (car (last (if (tadidy--in-world-p) (sort left :key cx) left))) :marker)))
    (tadidy--add-object marker rx (round y) title note kind scale after label show)))

(defun tadidy--add-object (marker x y title &optional note kind scale after label show)
  "Add the object TITLE at X, Y in the room at MARKER.
Its heading goes after the subtree of the object at AFTER, a marker,
at the level of that object.  Else it is the first subheading of the
room; in a world, a heading of level 1 before the first heading, and
the undo step keeps the whole buffer.  X and Y go in the
properties TADIDY_X and TADIDY_Y.  NOTE is the first line of its body,
KIND its drawing for `tadidy--put-image', SCALE its size for
`tadidy--put-scale' and SHOW its way in TADIDY_SHOW (see
`tadidy-play'), with nothing for `auto'.  Nil gives nothing.  One
undo step, with the
toast LABEL, \"Objet créé : TITLE\" by default."
  (let ((world (tadidy--in-world-p)))
    (tadidy--change-at
     marker
     (lambda ()
       (let ((level (cond (after (save-excursion (goto-char after) (org-outline-level)))
                          (world 1)
                          (t 2))))
         (cond (after (goto-char after)
                      (org-end-of-subtree t t))
               (world (goto-char (point-min))
                      (unless (org-at-heading-p)
                        (outline-next-heading)))
               (t (let ((end (save-excursion (org-end-of-subtree t t) (point))))
                    (outline-next-heading)
                    (goto-char (min (point) end)))))
         (unless (bolp)
           (insert "\n"))
         (insert (make-string level ?*) " " title "\n"))
       (forward-line -1)
       (org-entry-put nil "TADIDY_X" (number-to-string x))
       (org-entry-put nil "TADIDY_Y" (number-to-string y))
       (when kind
         (tadidy--put-image kind))
       (when (and scale (/= scale 1.0))
         (tadidy--put-scale scale))
       (when (and show (not (eq show 'auto)))
         (org-entry-put nil "TADIDY_SHOW" (symbol-name show)))
       (tadidy--put-first-line note))
     (or label (concat "Objet créé : " title))
     world)))

(defun tadidy--put-first-line (text)
  "Give the heading at point the first line TEXT in its body.
TEXT replaces the line of `tadidy--first-line', or goes after the
properties.  TEXT nil or blank removes the line."
  (let ((text (string-trim (or text ""))))
    (save-excursion
      (org-back-to-heading t)
      (let ((end (save-excursion (outline-next-heading) (point))))
        (org-end-of-meta-data t)
        (cond ((and (< (point) end) (re-search-forward "^[ \t]*\\([^ \t\n].*?\\)[ \t]*$" end t))
               (if (string-empty-p text)
                   (delete-region (line-beginning-position) (min (point-max) (1+ (line-end-position))))
                 (replace-match text t t nil 1)))
              ((not (string-empty-p text))
               (unless (bolp)
                 (insert "\n"))
               (insert text "\n")))))))

(defun tadidy--dnd (uri action)
  "Make an object of the palace for the image file URI dropped on the game.
In the palace, the object stands at the pointer: its title is the
name of the file, its image a copy in `tadidy-image-library' (see
`tadidy--copy-image') in TADIDY_IMAGE.  See `tadidy--object-create'.
On an object, the copy is the image of its memory, and an object
without a memory gets one with the name of the file as title: see
`tadidy--put-memory'.
Else the next handler of `dnd-protocol-alist' takes URI with ACTION.
This is in the buffer-local `dnd-protocol-alist' of the game."
  ;; ponytail: rary has no public function for the canvas pixel of the pointer.
  (let* ((file (dnd-get-local-file-name uri t))
         (xy (rary--pointer-xy))
         (w (and xy (rary-pixel-to-world (car xy) (cdr xy))))
         (hit (and xy (rary-hit (car xy) (cdr xy))))
         (id (and (eq (car hit) 'node) (tadidy--item-id (cadr hit))))
         (landmark (and id (not (equal (cadr hit) "player")) (tadidy--palace-object-p (tadidy--item id))
                        (tadidy--item id))))
    (if (and file w (string-match-p tadidy--image-regexp file)
             (eq 'palace (plist-get (car tadidy--places) :kind))
             (tadidy--palace-room-at (car w)))
        (let ((kind (list 'image (tadidy--copy-image file)))
              (memory (plist-get landmark :memory)))
          (if landmark
              (tadidy--put-memory (plist-get landmark :marker) (unless memory (file-name-base file)) nil kind
                                  (concat "Image du souvenir : " (or (plist-get memory :title) (file-name-base file))))
            (tadidy--object-create (car w) (cdr w) (file-name-base file) nil kind))
          'copy)
      (let ((dnd-protocol-alist (remove '("^file:" . tadidy--dnd) dnd-protocol-alist)))
        (dnd-handle-multiple-urls (selected-window) (list uri) action)))))

(defun tadidy--dnd-setup ()
  "Take the drops of image files in the palace, see `tadidy--dnd'.
This is in `tadidy-mode-hook': it runs after the setup of rary-image."
  (setq-local dnd-protocol-alist (cons '("^file:" . tadidy--dnd) dnd-protocol-alist)))

(add-hook 'tadidy-mode-hook #'tadidy--dnd-setup)

(defun tadidy--room-panel ()
  "Show the panel « Nouvelle pièce » of the palace: a template and a title.
The tiles are the templates of `tadidy--room-templates', with their
drawing; the first one is selected.  The field Titre has the title
of the selected template, with a suffix « 2 », « 3 »… when a room of
the palace has this title: it follows the selected tile while the
user does not change it.  Créer adds the room at the end of the
palace: see `tadidy--room-create'."
  (let* ((board (current-buffer))
         (templates (tadidy--room-templates))
         (titles (mapcar (lambda (room) (nth 3 room)) (plist-get tadidy--place-layout :rooms)))
         (auto (lambda (name)
                 (let ((title (nth 1 (assoc name templates)))
                       (n 1))
                   (while (member (if (= n 1) title (format "%s %d" title n)) titles)
                     (cl-incf n))
                   (if (= n 1) title (format "%s %d" title n)))))
         (name (car (car templates)))
         (title (funcall auto name)))
    (cl-labels
        ((spec (&optional error)
           (list :title "Nouvelle pièce"
                 :subtitle (plist-get (car tadidy--places) :title)
                 :width 620
                 :sections `((:label "Modèle"
                              :items ((:type chips :key template :value ,name
                                       :options ,(tadidy--tiles (mapcar (lambda (tpl) (seq-take tpl 3)) templates)))))
                             (:items ((:type field :key title :label "Titre" :value ,title
                                       :placeholder "Bibliothèque" :submit t :error ,error))))
                 :buttons '((:key back :label "Annuler")
                            (:key create :label "Créer" :hint "RET" :primary t))
                 :footer (concat "Mes modèles : " (abbreviate-file-name tadidy-room-templates-directory))
                 :focus 'template))
         (answer (action values)
           (let ((new (alist-get 'template values name))
                 (text (alist-get 'title values title)))
             ;; The title follows the tile while the user does not change it.
             (setq title (if (and (not (equal new name)) (equal text (funcall auto name)))
                             (funcall auto new)
                           text)
                   name new))
           (pcase action
             ('change (rary-panel-update (spec)))
             ('create
              (let ((text (string-trim title)))
                (cond ((string-empty-p text) (rary-show-panel (spec "Écrivez un titre") #'answer))
                      ((buffer-live-p board)
                       (with-current-buffer board
                         (tadidy--room-create (nth 3 (assoc name templates)) text)))))))))
      (rary-show-panel (spec) #'answer))))

;;;;;; Room templates

;; A room template is an Org file as a palace, with one room: a heading
;; of level 1 with its objects.  Its header has #+TITLE, the name of
;; the template, and #+TADIDY_ICON, the drawing of its tile.

(defun tadidy--room-templates ()
  "Return the room templates: a list of (NAME TITLE ICON FILE).
They are the Org files of `tadidy--template-directory' and of
`tadidy-room-templates-directory': a file of the user replaces the
file of the package with the same name.  NAME is the name of the file
without extension, TITLE its #+TITLE (else NAME), ICON the symbol of
its #+TADIDY_ICON (else `palace-pedestal') and FILE its absolute name.
The template « vide » comes first, then the others by title."
  (let (files)
    (dolist (dir (list tadidy--template-directory tadidy-room-templates-directory))
      (when (file-directory-p dir)
        (dolist (file (directory-files dir t "\\`[^.#].*\\.org\\'"))
          (setf (alist-get (file-name-base file) files nil nil #'equal) file))))
    (sort (mapcar (pcase-lambda (`(,name . ,file))
                    (with-temp-buffer
                      (insert-file-contents file)
                      (let ((get (lambda (key)
                                   (goto-char (point-min))
                                   (and (re-search-forward (format "^#\\+%s:[ \t]*\\(.*?\\)[ \t]*$" key) nil t)
                                        (not (string-empty-p (match-string 1)))
                                        (match-string 1)))))
                        (list name (or (funcall get "TITLE") name)
                              (intern (or (funcall get "TADIDY_ICON") "palace-pedestal"))
                              file))))
                  files)
          :key (lambda (template) (if (equal "vide" (car template)) "" (nth 1 template))))))

(defun tadidy--template-room (file title)
  "Return the room of the template FILE with the title TITLE, as Org text.
It is the text from the first heading of level 1 to the end, without
the last newline.  Return nil when FILE has no heading of level 1."
  (with-temp-buffer
    (insert-file-contents file)
    (goto-char (point-min))
    (when (re-search-forward "^\\* .*$" nil t)
      (replace-match (concat "* " title) t t)
      (string-trim-right (buffer-substring (line-beginning-position) (point-max))))))

(defun tadidy--room-create (file title)
  "Add the room of the template FILE at the end of the palace, with TITLE.
One undo step, with the toast « Pièce créée : TITLE ».  Then the
player and the view go to the new room."
  (tadidy--append-heading (or (tadidy--template-room file title) (concat "* " title))
                          (concat "Pièce créée : " title))
  (when-let* ((room (car (last (plist-get tadidy--place-layout :rooms))))
              ((equal title (nth 3 room))))
    (setf (tadidy-motion-state-x tadidy--body) (float (+ (car room) 100)))
    (tadidy--place-player)
    (tadidy--camera)
    (tadidy--tile-room-check)))

(defun tadidy--save-template (room)
  "Save ROOM of the palace as a room template of the user.
ROOM is (X0 X1 MARKER TITLE), see `tadidy--palace-layout'.  The file
is `tadidy-room-templates-directory'/NAME.org, with NAME the title in
lower case with dashes (see `tadidy--file-base').  It has #+TITLE,
#+TADIDY_ICON (the drawing of the first object with a TADIDY_ASSET,
else `palace-pedestal') and the room with its objects, without the
memories: no heading of level 3 or more.  The room gets the property
TADIDY_TEMPLATE: NAME.  When the file exists, a panel asks first.
The toast says « Modèle enregistré : TITLE »."
  (pcase-let* ((board (current-buffer))
               (`(,_ ,_ ,marker ,title) room)
               (name (or (tadidy--file-base title) "piece"))
               (file (expand-file-name (concat name ".org") tadidy-room-templates-directory))
               (write
                (lambda ()
                  (let ((text (org-with-point-at marker
                                (org-with-wide-buffer
                                 (org-back-to-heading t)
                                 (buffer-substring-no-properties
                                  (point) (progn (org-end-of-subtree t t) (point)))))))
                    (with-temp-buffer
                      (insert text)
                      (delay-mode-hooks (org-mode))
                      (goto-char (point-min))
                      (while (re-search-forward "^\\*\\{3,\\} " nil t)
                        (let ((start (match-beginning 0)))
                          (delete-region start (if (re-search-forward "^\\*\\{1,2\\} " nil t)
                                                   (match-beginning 0)
                                                 (point-max)))
                          (goto-char start)))
                      (goto-char (point-min))
                      (org-entry-put nil "TADIDY_TEMPLATE" name)
                      (goto-char (point-min))
                      (let ((icon (and (re-search-forward "^[ \t]*:TADIDY_ASSET:[ \t]*\\(\\S-+\\)" nil t)
                                       (match-string 1))))
                        (goto-char (point-min))
                        (insert (format "#+TITLE: %s\n#+TADIDY_ICON: %s\n" title (or icon "palace-pedestal"))))
                      (goto-char (point-max))
                      (unless (bolp)
                        (insert "\n"))
                      (make-directory (file-name-directory file) t)
                      (write-region nil nil file nil 'silent)))
                  (tadidy--toast (concat "Modèle enregistré : " title)))))
    (if (not (file-exists-p file))
        (funcall write)
      (rary-show-panel
       (list :title "Remplacer le modèle"
             :subtitle title
             :width 440
             :sections `((:items ((:type text :text ,(format "Le modèle « %s » existe déjà : il sera remplacé." name)))))
             :buttons '((:key back :label "Annuler" :hint "Échap")
                        (:key replace :label "Remplacer" :hint "RET" :primary t)))
       (lambda (action _values)
         (when (and (eq action 'replace) (buffer-live-p board))
           (with-current-buffer board
             (funcall write))))))))

(defun tadidy--room-prop (marker property)
  "Return the PROPERTY of the room of the palace at MARKER, or nil.
The room of a world has its properties in the property drawer of the
file only: a world that starts with a heading has none.  The heading
of its first object does not count."
  (unless (and (tadidy--in-world-p) (org-with-point-at marker (org-at-heading-p)))
    (org-entry-get marker property)))

(defun tadidy--room-change (marker fn label)
  "Call FN at the room of the palace at MARKER, in one undo step.
LABEL is the text of the toast, see `tadidy--change-at'.  In a
world, FN writes the property drawer of the file, before the first
heading: when the buffer starts with a heading, an empty line goes
first, in the same undo step.  When FN writes no drawer, the empty
line goes away."
  (if (not (tadidy--in-world-p))
      (tadidy--change-at marker fn label)
    (tadidy--change-at marker
                       (lambda ()
                         (goto-char (point-min))
                         (let ((added (org-at-heading-p)))
                           (when added
                             (insert "\n")
                             (goto-char (point-min)))
                           (funcall fn)
                           (goto-char (point-min))
                           (when (and added (looking-at "\n\\*+ "))
                             (delete-char 1))))
                       label t)))

(defun tadidy--room-noun (palace world)
  "Return the text WORLD in a world, else the text PALACE.
The labels of a room of the palace say « pièce »: a world is not a
room of a house."
  (if (tadidy--in-world-p) world palace))

(defun tadidy--set-decor (marker title decor &optional color)
  "Give the room TITLE of the palace at MARKER the decor DECOR, in one undo step.
DECOR is a key of `tadidy--palace-decors', (image FILE) for an image
file, or `default'.  It goes in the properties TADIDY_DECOR and
TADIDY_BACKGROUND of the heading of the room: `default' removes the
two.  COLOR, a string or nil, goes in the property TADIDY_COLOR for
the decor `vide'; other decors and nil remove it.  The toast says
\"Décor changé : TITLE\".  In a world, the properties go in the
property drawer of the file: see `tadidy--room-change'."
  (let ((file (pcase decor (`(image ,file) (abbreviate-file-name file)))))
    (tadidy--room-change marker
                       (lambda ()
                         (tadidy--put-property "TADIDY_DECOR" (cond (file "image")
                                                                    ((eq decor 'default) nil)
                                                                    (t (symbol-name decor))))
                         (tadidy--put-property "TADIDY_BACKGROUND" file)
                         (tadidy--put-property "TADIDY_COLOR" (and (eq decor 'vide) color)))
                       (concat "Décor changé : " title))))

(defconst tadidy--vide-colors '("#F5F2EB" "#EADFCC" "#DADBD8" "#DDE8F1" "#DDEEE5" "#F4E1E1" "#23272E")
  "The colors of the line « Couleur » of the decor `vide'.
See `tadidy--decor-panel'.")

(defun tadidy--decor-panel (room)
  "Show the panel « Décor de la pièce » of ROOM of the palace.
ROOM is (X0 X1 MARKER TITLE DECOR BACKGROUND), see
`tadidy--palace-layout'.  The tiles are the decors of
`tadidy--palace-decors' with their thumbnails decor-DECOR, then
\"Image personnelle…\", the image of the room and the images of
`tadidy-image-library', and \"Par défaut\" with the house of the rank
of the room.  \"Image personnelle…\" reads an image file after the
panel, and a switch keeps a copy in the library: see
`tadidy--kind-resolve'.  With the tile Vide, the line « Couleur »
shows: Auto (no TADIDY_COLOR), the swatches of `tadidy--vide-colors',
and the color of the room when it is not in the list.  Appliquer
\(\\`RET') writes the decor and the color: see `tadidy--set-decor'."
  (pcase-let* ((board (current-buffer))
               (dark (tadidy--dark-p))
               (`(,_ ,_ ,marker ,title ,decor ,file) room)
               (rank (or (cl-position room (plist-get tadidy--place-layout :rooms)) 0))
               (thumb (lambda (d) (tadidy-asset-file (intern (format "decor-%s" d)) dark)))
               (own (org-with-point-at marker (org-entry-get nil "TADIDY_DECOR")))
               (own-color (org-with-point-at marker
                            (when-let* ((c (org-entry-get nil "TADIDY_COLOR"))
                                        ((not (string-blank-p c))))
                              (string-trim c))))
               (color (or (and own-color
                               (seq-find (lambda (c) (string-equal-ignore-case c own-color)) tadidy--vide-colors))
                          own-color
                          'auto))
               (colors (cons '(:value auto :label "Auto")
                             (mapcar (lambda (c) (list :value c :label "" :color c))
                                     (append tadidy--vide-colors
                                             (and (stringp color) (not (member color tadidy--vide-colors))
                                                  (list color))))))
               (value (cond ((not own) 'default)
                            (file (list 'image file))
                            ((equal (downcase (string-trim own)) (symbol-name decor)) decor)
                            (t 'default)))
               (keep t)
               (options
                (append
                 (mapcar (pcase-lambda (`(,d ,label)) (list :value d :label label :image (funcall thumb d)))
                         (seq-remove (lambda (d) (eq (car d) 'image)) tadidy--palace-decors))
                 (list (list :value 'image :label "Image personnelle…" :image (funcall thumb 'image)))
                 (mapcar (lambda (f)
                           (list :value (list 'image f) :label (file-name-base f)
                                 :image (and (string-match-p "\\.\\(svg\\|png\\|jpe?g\\|gif\\)\\'" (downcase f))
                                             f)))
                         (seq-uniq (append (and file (list file)) (tadidy--library-images))))
                 (list (list :value 'default :label "Par défaut"
                             :image (funcall thumb (car (tadidy--palace-room-decor nil nil rank))))))))
    (cl-labels
        ((spec ()
           (list :title (tadidy--room-noun "Décor de la pièce" "Décor du monde")
                 :subtitle title
                 :width 600
                 :sections `((:items ((:type chips :key decor :value ,value :options ,options)
                                      ,@(and (eq value 'image)
                                             `((:type toggle :key keep :value ,keep
                                                :label "Garder l'image dans ma bibliothèque"
                                                :detail ,(abbreviate-file-name tadidy-image-library))))))
                             ,@(and (eq value 'vide)
                                    `((:label "Couleur"
                                       :items ((:type chips :key color :value ,color :options ,colors))))))
                 :buttons '((:key back :label "Annuler")
                            (:key apply :label "Appliquer" :hint "RET" :primary t))
                 :footer (concat "Dans Org : " (tadidy--keys "\\<org-mode-map>\\[org-set-property]")
                                 ", TADIDY_DECOR et TADIDY_COLOR")))
         (answer (action values)
           (setq value (alist-get 'decor values value)
                 keep (alist-get 'keep values keep)
                 color (alist-get 'color values color))
           (pcase action
             ('change (rary-panel-update (spec)))
             ('apply (when (buffer-live-p board)
                       (with-current-buffer board
                         (tadidy--set-decor marker title (tadidy--kind-resolve value keep)
                                            (and (stringp color) color))))))))
      (rary-show-panel (spec) #'answer))))

;;;;;; Build the palace

;; The mode Construire puts the objects (images) in the rooms with a
;; tile bar at the bottom of the window.  Each landmark (an object
;; with a memory) has its number, its rank on the path, and the red
;; thread goes from each landmark to the next one, in the order of the
;; file.

(defconst tadidy--tile-size 48 "Size in pixels of a tile of the tile bar.")

(defconst tadidy--tile-gap 6 "Space in pixels between two tiles of the tile bar.")

(defconst tadidy--tile-bottom 74
  "Distance in pixels from the bottom of the window to the bottom of the tiles.
The help line of the HUD and the toast are below the tiles: a toast
does not hide a tile.")

(defconst tadidy--thread-colors '(#xC0392B . #xE06C5A)
  "Colors of the red thread and of the numbers: (LIGHT . DARK).")

(defun tadidy--in-palace-p ()
  "Return non-nil when the current place is a memory palace, or a world."
  (eq 'palace (plist-get (car tadidy--places) :kind)))

(defun tadidy--in-world-p ()
  "Return non-nil when the current place is a world: see `tadidy-world'."
  (plist-get (car tadidy--places) :world))

(defun tadidy--building-p ()
  "Return non-nil when the mode Construire is on in the palace."
  (and tadidy--build-mode (tadidy--in-palace-p)))

(defun tadidy--thread-p ()
  "Return non-nil when the red thread and the numbers show.
The value is the key :thread of `tadidy--state-file', t by default."
  (let ((state (tadidy--state)))
    (if (plist-member state :thread) (plist-get state :thread) t)))

(defun tadidy--palace-redraw ()
  "Draw the palace again, with the player and the view where they are."
  (tadidy--place-draw tadidy--place-layout nil t))

(defun tadidy-build ()
  "Turn the mode Construire of the memory palace on or off.
In the mode, a tile bar shows at the bottom of the window: a click
on a tile arms it, then each click in a room puts an object of the
tile there (see `tadidy--stamp-at').  The numbers of the objects show
too.  \\[tadidy-escape] disarms the tile, then ends the mode."
  (interactive)
  (unless (tadidy--in-palace-p)
    (user-error "Construire : entrez d'abord dans un palais de mémoire"))
  (setq tadidy--build-mode (not tadidy--build-mode)
        tadidy--tile nil
        tadidy--reorder nil)
  (tadidy--palace-redraw)
  (message (if tadidy--build-mode "Construire : choisissez une tuile en bas" "Construction terminée")))

(defun tadidy-thread ()
  "Show or hide the red thread and the numbers of the objects of the palace.
The value stays in `tadidy--state-file', under the key :thread.  In
the mode Construire, the numbers always show."
  (interactive)
  (unless (tadidy--in-palace-p)
    (user-error "Fil rouge : entrez d'abord dans un palais de mémoire"))
  (tadidy--state-put :thread (not (tadidy--thread-p)))
  (tadidy--palace-redraw)
  (tadidy--toast (if (tadidy--thread-p) "Fil rouge affiché" "Fil rouge caché")))

(defvar tadidy--category nil
  "The category of the tile bar chosen by the user, or nil.
It is a category of `tadidy--palace-catalogue' or « Mes images », and
it stays for the session.  See `tadidy--palace-category'.")

(defvar-local tadidy--tile-room nil
  "The heading of the room of the player at the last check of the tile bar.
See `tadidy--tile-room-check'.")

(defun tadidy--tile-room-check ()
  "Draw the tile bar again when the player goes to another room of the palace.
Without a choice of the user, the category of the tile bar is the
category of the room of the player: see `tadidy--palace-category'."
  (when (and (not tadidy--category) (tadidy--building-p))
    (let ((room (nth 2 (tadidy--palace-room-at (tadidy-motion-state-x tadidy--body)))))
      (unless (eq room tadidy--tile-room)
        (setq tadidy--tile-room room)
        (tadidy--set-hud)))))

(defun tadidy--palace-category ()
  "Return the category of the tile bar of the mode Construire.
It is `tadidy--category', else the category of the template of the
room of the player: the category with the name of its property
TADIDY_TEMPLATE, without accents (see `tadidy--room-templates'), else
« Palais »."
  (or tadidy--category
      (when-let* ((room (and tadidy--body (tadidy--palace-room-at (tadidy-motion-state-x tadidy--body))))
                  (template (tadidy--room-prop (nth 2 room) "TADIDY_TEMPLATE")))
        (car (seq-find (lambda (category)
                         (equal (string-trim template)
                                (replace-regexp-in-string
                                 "[^[:ascii:]]" "" (ucs-normalize-NFD-string (tadidy--file-base (car category))))))
                       tadidy--palace-catalogue)))
      "Palais"))

(defun tadidy--build-tiles ()
  "Return the tiles of the tile bar: a list of (LABEL KIND FILE) and nil.
The first tile is the category of now (see `tadidy--palace-category'),
with the drawing of its first object.  Then come the drawings of the
category and the armed tile, then « Importer une image… », a gap and
« Fond de la pièce… ».  For « Mes images », the drawings are the images
of `tadidy-image-library' that the window has space for (4 at least).
In a narrow window, the tiles are smaller: see `tadidy--tile-hud'.  A
nil is a gap.  KIND is `category' for the first tile (see
`tadidy--category-menu'), the drawing for `tadidy--object-create',
`import' for « Importer une image… » (see `tadidy--tile-import') and
`background' for the last tile (see `tadidy--room-background').  FILE
is the image of the tile in the theme of now, or nil."
  (let* ((dark (tadidy--dark-p))
         (win (get-buffer-window nil t))
         (fit (/ (- (if win (window-body-width win t) 1600) 32) (+ tadidy--tile-size tadidy--tile-gap)))
         (category (tadidy--palace-category))
         (drawings (cdr (assoc category tadidy--palace-catalogue)))
         (tiles (if drawings
                    (mapcar (lambda (k) (list (car k) k (tadidy-asset-file (nth 1 k) dark))) drawings)
                  ;; The category, Importer, Fond and the half of a gap.
                  (mapcar (lambda (f) (list (file-name-base f) (list 'image f) f))
                          (seq-take (tadidy--library-images) (max 4 (- fit 4)))))))
    (when (and tadidy--tile (not (seq-find (lambda (tile) (equal (nth 1 tile) (nth 1 tadidy--tile))) tiles)))
      (setq tiles (append tiles (list tadidy--tile))))
    (append (list (list category 'category (if drawings
                                                (tadidy-asset-file (nth 1 (car drawings)) dark)
                                              (or (car (tadidy--library-images))
                                                  (tadidy-asset-file 'tile-import dark)))))
            tiles
            (list (list "Importer une image…" 'import (tadidy-asset-file 'tile-import dark))
                  nil
                  (list (tadidy--room-noun "Fond de la pièce…" "Fond du monde…") 'background
                        (tadidy-asset-file 'tile-background dark))))))

(defun tadidy--category-menu ()
  "Show the menu of the categories of the tile bar.
The rows are the categories of `tadidy--palace-catalogue', with the
drawing of their first object, and « Mes images ».  A row sets
`tadidy--category' and draws the tile bar again."
  (let ((board (current-buffer))
        (dark (tadidy--dark-p)))
    (tadidy--show-menu
     (list :title "Catégorie"
           :width 320
           :sections `((:items ((:type choice :key do :radio nil :value ,(tadidy--palace-category)
                                 :rows ,(append
                                         (mapcar (lambda (category)
                                                   (list :value (car category) :title (car category)
                                                         :image (tadidy-asset-file (nth 1 (cadr category)) dark)))
                                                 tadidy--palace-catalogue)
                                         (list (list :value "Mes images" :title "Mes images"
                                                     :detail (abbreviate-file-name tadidy-image-library)))))))))
     (lambda (values)
       (when (buffer-live-p board)
         (with-current-buffer board
           (setq tadidy--category (alist-get 'do values))
           (tadidy--set-hud)))))))

(defun tadidy--tile-hud (dark)
  "Return the HUD items of the tile bar in the theme DARK.
The tiles are in a row at the bottom center, above the help line.  A
tile has `tadidy--tile-size' pixels, less in a narrow window.  A gap
between two groups of tiles is half a tile.  The armed tile has the
frame `build-tile-on'.  The name of the category is above its tile,
and a chevron `tile-category' in its top right corner tells that it
opens a menu.  Set `tadidy--tile-boxes'."
  (let* ((win (get-buffer-window nil t))
         (w (if win (window-body-width win t) 1600))
         (h (if win (window-body-height win t) 1000))
         (tiles (tadidy--build-tiles))
         (units (- (length tiles) (/ (seq-count #'null tiles) 2.0)))
         (step (min (+ tadidy--tile-size tadidy--tile-gap) (/ (- w 16.0) units)))
         (size (max 4 (round (- step tadidy--tile-gap))))
         (x (- (/ w 2.0) (/ (- (* step units) tadidy--tile-gap) 2.0)))
         items boxes)
    (dolist (tile tiles)
      (if (not tile)
          (setq x (+ x (/ step 2.0)))
        (let ((fx (min 1.0 (max 0.0 (/ (+ x (/ size 2.0)) w))))
              (on (and tadidy--tile (equal (nth 1 tile) (nth 1 tadidy--tile)))))
          (push (list nil fx (- tadidy--tile-bottom) 'center nil nil
                      :image (tadidy-asset-file (if on 'build-tile-on 'build-tile) dark) :size size)
                items)
          (when (nth 2 tile)
            (push (list nil fx (- (+ tadidy--tile-bottom (round size 7))) 'center nil nil
                        :image (nth 2 tile) :size (max 1 (round (* size 0.7))))
                  items))
          (when (eq (nth 1 tile) 'category)
            (push (list (car tile) fx (- (+ tadidy--tile-bottom size 4)) 'center 9
                        (tadidy--place-color (tadidy--place-look (car tadidy--places)) :hud dark))
                  items)
            (let ((b (max 1 (round size 3))))
              (push (list nil (min 1.0 (/ (- (+ x size) 2 (/ b 2.0)) w)) (- (+ 2 b) tadidy--tile-bottom size)
                          'center nil nil :image (tadidy-asset-file 'tile-category dark) :size b)
                    items)))
          (push (list x (+ x size) (- h tadidy--tile-bottom size) (- h tadidy--tile-bottom) tile) boxes)
          (setq x (+ x step)))))
    (setq tadidy--tile-boxes (nreverse boxes))
    (nreverse items)))

(defun tadidy--tile-at (px py)
  "Return the tile at the canvas pixel PX, PY, or nil.  See `tadidy--tile-boxes'."
  (and (tadidy--building-p)
       (nth 4 (seq-find (pcase-lambda (`(,x0 ,x1 ,y0 ,y1)) (and (<= x0 px x1) (<= y0 py y1)))
                        tadidy--tile-boxes))))

(defun tadidy--tile-hover (px py)
  "Give the name of the tile under the pointer in the echo area.
PX, PY is the canvas pixel of the pointer.  This is in
`rary-pointer-move-functions'."
  (let ((tile (tadidy--tile-at px py)))
    (unless (eq tile tadidy--tile-shown)
      (setq tadidy--tile-shown tile)
      (when tile
        (message "%s" (pcase (nth 1 tile)
                        ('background (tadidy--room-noun "Fond de la pièce… : Met une image sur tout le mur de la pièce"
                                                        "Fond du monde… : Met une image sur tout le mur du monde"))
                        ('import "Importer une image… : une image de votre disque, posée comme objet")
                        ('category (concat (car tile) " : clic pour choisir une autre catégorie"))
                        (`(,label ,_ ,place . ,_)
                         (concat label (tadidy--room-noun " : clic, puis clic dans la pièce pour le poser"
                                                          " : clic, puis clic dans le monde pour le poser")
                                 (pcase place ('floor " · au sol") ('wall " · au mur") ('ceiling " · au plafond"))))
                        (_ (concat (car tile) (tadidy--room-noun " : clic, puis clic dans la pièce pour le poser"
                                                                 " : clic, puis clic dans le monde pour le poser")))))))))

(defun tadidy--tile-press (tile)
  "Take a click on TILE of the tile bar.
A click arms TILE, a click on the armed tile disarms it.  The tile of
the category, « Importer une image… » and « Fond de la pièce… » act at
once: see `tadidy--category-menu', `tadidy--tile-import' and
`tadidy--room-background'."
  (if (not (memq (nth 1 tile) '(category import background)))
      (progn (setq tadidy--tile (unless (and tadidy--tile (equal (nth 1 tile) (nth 1 tadidy--tile))) tile))
             (tadidy--set-hud))
    (setq tadidy--tile nil)
    (tadidy--set-hud)
    ;; The release of the press comes after the press: read it
    ;; first, else it selects the board and the keys miss the
    ;; minibuffer.
    (when-let* (((mouse-event-p last-input-event))
                (event (read-event nil nil 0.5))
                ((not (and (mouse-event-p event) (memq (car (event-modifiers event)) '(click drag))))))
      (push event unread-command-events))
    (pcase (nth 1 tile)
      ('category (tadidy--category-menu))
      ('import (tadidy--tile-import))
      (_ (tadidy--room-background)))))

(defun tadidy--tile-import (&optional file)
  "Read an image FILE, copy it to the library and arm its tile.
The copy goes to `tadidy-image-library' (see `tadidy--copy-image'),
its tile shows in the tile bar, and the next click in a room puts it
there as an object: see `tadidy--stamp-at'."
  (let* ((copy (tadidy--copy-image (or file (tadidy--read-image "Importer une image "))))
         (label (file-name-base copy)))
    (setq tadidy--tile (list label (list 'image copy) copy))
    (tadidy--set-hud)
    (message "Image importée : %s · clic dans %s pour la poser" label (tadidy--room-noun "la pièce" "le monde"))))

(defun tadidy--build-click (event)
  "Take the mouse press EVENT in the mode Construire, and return non-nil.
A press on a tile: see `tadidy--tile-press'.  A press on the grip of
a room changes its width: see `tadidy--grip-drag'.  While the user gives
the order of the path, a press on an object gives it the next number:
see `tadidy--reorder-add'.  With an armed tile, a press out of the
items (on the wall, the floor, a pedestal or the red thread) puts an
object there: see `tadidy--stamp-at'.  Else return nil: the press
selects or drags, as out of the mode."
  (when (tadidy--building-p)
    ;; ponytail: rary has no public function for the canvas pixel of an event.
    (pcase-let* ((`(,px . ,py) (rary--event-xy event))
                 (tile (tadidy--tile-at px py))
                 (hit (rary-hit px py))
                 (id (and (eq (car hit) 'node) (not (equal (cadr hit) "player"))
                          (tadidy--item-id (cadr hit)))))
      (cond (tile (tadidy--tile-press tile) t)
            ((and (eq (car hit) 'node) (string-match "-grip\\([0-9]+\\)\\'" (cadr hit)))
             (tadidy--grip-drag event (cadr hit) (string-to-number (match-string 1 (cadr hit))))
             t)
            ((and tadidy--reorder id (tadidy--palace-object-p (tadidy--item id)))
             (tadidy--reorder-add id)
             t)
            ((and tadidy--tile (not tadidy--reorder) (not id) (memq (car hit) '(nil node edge)))
             (let ((w (rary-pixel-to-world px py)))
               (tadidy--stamp-at (car w) (cdr w)))
             t)))))

(defun tadidy--stamp-at (x y)
  "Put an object of the armed tile with its center at the world point X, Y.
Its title is the label of the tile, its drawing the drawing of the
tile.  No panel: see `tadidy--object-create'.  The tile stays armed."
  (pcase-let* ((`(,label ,kind) tadidy--tile)
               (asset (pcase kind (`(image ,file) file) (_ (nth 1 kind)))))
    (if (not (tadidy--palace-room-at x))
        (message "Ce palais n'a pas de pièce : faites d'abord une pièce")
      (tadidy--object-create x (+ y (/ (cdr (tadidy--size asset nil)) 2.0)) label nil kind nil
                             (concat "Objet posé : " label)))))

(defun tadidy--magick ()
  "Return the program of ImageMagick (magick or convert), or nil."
  (or (executable-find "magick") (executable-find "convert")))

(defun tadidy--room-background ()
  "Put an image on the whole wall of the room of the player, or remove it.
Read an image file: it goes to `tadidy-image-library' (see
`tadidy--copy-image'), then in the decor `image' of the room: see
`tadidy--set-decor'.  A JPEG image needs ImageMagick for its crop: see
`tadidy--wall-image'.  A room with an image first shows the panel
« Fond de la pièce »: « Retirer le fond » gives back the decor of
base (`default'), « Changer l'image… » reads a new image.  A secret
palace keeps the decor of the cave."
  (if (plist-get (car tadidy--places) :look)
      (message "Un palais secret garde le décor de la grotte")
    (pcase-let* ((board (current-buffer))
                 (`(,_ ,_ ,marker ,title ,decor) (or (tadidy--palace-room-at (tadidy-motion-state-x tadidy--body))
                                                     (user-error "Ce palais n'a pas de pièce")))
                 (read (lambda ()
                         (let ((file (tadidy--read-image (format "%s « %s » " (tadidy--room-noun "Fond de la pièce"
                                                                                                  "Fond du monde")
                                                                 title)
                                                         t)))
                           (tadidy--set-decor marker title (list 'image (tadidy--copy-image file)))))))
      (if (not (eq decor 'image))
          (funcall read)
        (rary-show-panel
         (list :title (tadidy--room-noun "Fond de la pièce" "Fond du monde")
               :subtitle title
               :width 420
               :sections `((:items ((:type text :text ,(tadidy--room-noun "Une image couvre tout le mur de cette pièce."
                                                                           "Une image couvre tout le mur de ce monde.")))))
               :buttons '((:key remove :label "Retirer le fond")
                          (:key back :label "Annuler" :hint "Échap")
                          (:key pick :label "Changer l'image…" :hint "RET" :primary t)))
         (lambda (action _values)
           (when (buffer-live-p board)
             (with-current-buffer board
               (pcase action
                 ('remove (tadidy--set-decor marker title 'default))
                 ('pick (funcall read)))))))))))

(defun tadidy--width-text (width)
  "Return the text of the WIDTH of a room: « Largeur : 2,5 écrans »."
  (format "Largeur : %s écran%s"
          (string-replace "." "," (string-remove-suffix ".0" (format "%.1f" (/ width (float (tadidy--place-view-width tadidy--ceiling))))))
          (if (>= width (* 1.95 (tadidy--place-view-width tadidy--ceiling))) "s" "")))

(defun tadidy--room-width (room width)
  "Give ROOM of the palace the WIDTH in world units, in one undo step.
ROOM is (X0 X1 MARKER TITLE ...) of `tadidy--palace-layout'.  WIDTH
goes in the property TADIDY_WIDTH of the heading of the room; nil
removes it.  The toast says « Pièce agrandie : TITLE », or « Pièce
réduite : TITLE »; « Monde agrandi », « Monde réduit » in a world,
where the width goes in the property drawer of the file (see
`tadidy--room-change').  Without a change, write nothing and draw the
palace again."
  (pcase-let* ((`(,x0 ,x1 ,marker ,title) room)
               (value (and width (number-to-string (round width)))))
    (if (equal value (tadidy--room-prop marker "TADIDY_WIDTH"))
        (tadidy--palace-redraw)
      (tadidy--room-change marker (lambda () (tadidy--put-property "TADIDY_WIDTH" value))
                           (concat (if (> (or width 0) (- x1 x0))
                                       (tadidy--room-noun "Pièce agrandie : " "Monde agrandi : ")
                                     (tadidy--room-noun "Pièce réduite : " "Monde réduit : "))
                                   title)))))

(defun tadidy--room-wider (room)
  "Make ROOM of the palace wider by the width of the view.
See `tadidy--room-width'."
  (tadidy--room-width room (+ (- (nth 1 room) (nth 0 room)) (tadidy--place-view-width tadidy--ceiling))))

(defun tadidy--grip-drag (event id n)
  "Drag the grip ID of the room N of the palace from the press EVENT.
The grip is on the right wall of the room; the grip of the last room
is on the wall at the end, 100 units after the room.  The grip follows
the pointer, with the width of the room above it (see
`tadidy--width-text').  The release writes the width: see
`tadidy--room-width'.  The room is not narrower than its base width
\(see `tadidy--palace-layout'), nor the last room than the view: at
this width, the property TADIDY_WIDTH goes away.  A key (`<escape>')
changes nothing."
  (pcase-let* ((rooms (plist-get tadidy--place-layout :rooms))
               (room (nth n rooms))
               (`(,x0 ,_ ,_ ,_ ,_ ,_ ,base) room)
               (pad (if (= n (1- (length rooms))) 100 0))
               (least (if (> pad 0)
                          (max base (- (tadidy--place-view-width tadidy--ceiling) pad x0))
                        base))
               (y (rary-node-y (rary-node id)))
               (width (lambda (x) (max least (round (- x x0 pad)))))
               (at (tadidy--track-mouse
                    event
                    (lambda (p)
                      (let ((gx (+ x0 pad (funcall width (car p)))))
                        (rary-move-node id (- gx 14) y)
                        (tadidy--drag-text gx (+ tadidy--ceiling 80) (tadidy--width-text (funcall width (car p)))))))))
    (when (rary-node "drag")
      (rary-delete-node "drag"))
    (if (consp at)
        (let ((w (funcall width (car at))))
          (tadidy--room-width room (and (> w least) w)))
      (tadidy--palace-redraw))))

(defun tadidy--build-help-line ()
  "Return the help line of the HUD in the mode Construire."
  (if tadidy--reorder
      (format "clic sur les objets dans l'ordre du chemin · RET ou %s : fin" (tadidy--key 'tadidy-escape))
    (concat (and tadidy--tile (format "Tampon : %s · " (car tadidy--tile)))
            (format "clic sur une tuile, puis dans %s : poser · glisser : déplacer · poignée : largeur · %s : retirer · %s : fin"
                    (tadidy--room-noun "la pièce" "le monde") (tadidy--key 'tadidy-delete) (tadidy--key 'tadidy-escape)))))

(defun tadidy--build-escape ()
  "End the order of the path, else disarm the tile, else end the mode Construire."
  (cond (tadidy--reorder (tadidy-reorder-end))
        (tadidy--tile (setq tadidy--tile nil)
                      (tadidy--set-hud))
        (t (tadidy-build))))

;;;;;; Numbers and red thread

(defconst tadidy--digit-paths
  ["M3 0Q6 0 6 5Q6 10 3 10Q0 10 0 5Q0 0 3 0Z" "M1.2 2.2L3.6 0V10"
   "M0.4 2.6Q0.6 0 3 0Q5.6 0 5.6 2.6Q5.6 4.6 3 6.8L0.3 10H5.9"
   "M0.4 1.2Q1.6 0 3 0Q5.6 0 5.6 2.5Q5.6 5 2.6 5Q5.9 5 5.9 7.5Q5.9 10 3 10Q1.2 10 0.2 8.8"
   "M4.4 10V0L0 7H6" "M5.4 0H1.1L0.7 4.6Q1.8 3.8 3 3.8Q5.9 3.8 5.9 6.9Q5.9 10 3 10Q1.2 10 0.2 8.9"
   "M5 0.6Q4.1 0 3 0Q0.2 0 0.2 5.4Q0.2 10 3 10Q5.8 10 5.8 7Q5.8 4.2 3 4.2Q1.1 4.2 0.3 6"
   "M0 0H6L2.2 10"
   "M3 5Q0.6 5 0.6 2.5Q0.6 0 3 0Q5.4 0 5.4 2.5Q5.4 5 3 5Q0 5 0 7.5Q0 10 3 10Q6 10 6 7.5Q6 5 3 5Z"
   "M1 9.4Q1.9 10 3 10Q5.8 10 5.8 4.6Q5.8 0 3 0Q0.2 0 0.2 3Q0.2 5.8 3 5.8Q4.9 5.8 5.7 4"]
  "Paths of the digits 0 to 9 in a box of 6 by 10, for `tadidy--number-file'.
The SVG renderer of rary has no fonts: a number is lines.")

(defun tadidy--number-file (n dark &optional dot)
  "Return an SVG file of the number N in a round badge of the theme DARK.
The badge is 24 units high, in the color of the red thread.  DOT
non-nil adds a full dot after the digits: the landmark has a memory.
The file goes in \"tadidy-numbers/\" of `temporary-file-directory'; a
file that exists is not made again."
  (let* ((text (number-to-string n))
         (file (expand-file-name (format "tadidy-numbers/%s%s%s.svg" text (if dot "m" "") (if dark "-dark" ""))
                                 temporary-file-directory)))
    (unless (file-exists-p file)
      (let ((w (+ 16 (* 8 (length text)) (if dot 8 0)))
            (fill (format "#%06X" (if dark (cdr tadidy--thread-colors) (car tadidy--thread-colors))))
            (ink (if dark "#1B1C20" "#FFFFFF")))
        (make-directory (file-name-directory file) t)
        (with-temp-file file
          (insert (format "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 %d 24\" width=\"%d\" height=\"24\">" w w)
                  (format "<rect x=\"1\" y=\"1\" width=\"%d\" height=\"22\" rx=\"11\" fill=\"%s\" stroke=\"%s\" stroke-width=\"2\"/>"
                          (- w 2) fill ink)
                  (format "<g fill=\"none\" stroke=\"%s\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\">" ink)
                  (mapconcat (lambda (i)
                               (format "<path transform=\"translate(%d 7)\" d=\"%s\"/>"
                                       (+ 9 (* 8 i)) (aref tadidy--digit-paths (- (aref text i) ?0))))
                             (number-sequence 0 (1- (length text))) "")
                  "</g>"
                  (if dot (format "<circle cx=\"%d\" cy=\"12\" r=\"3\" fill=\"%s\"/>" (- w 11) ink) "")
                  "</svg>"))))
    file))

(defun tadidy--thread-segment (a b color)
  "Return the decor items of the red thread from item A to item B, in COLOR.
The thread goes from the center of A to the center of B, from the edge
of A to the edge of B: dashes of 12 units with gaps of 8, and a head at
B.  The items are in the layer `front': an image on the wall of a room
is a node, and it hides the layer `back' and the edges of rary.  Two
items that touch have no thread."
  (cl-flet ((box (it) (list (+ (plist-get it :x) (/ (plist-get it :w) 2.0))
                            (+ (plist-get it :y) (/ (plist-get it :h) 2.0))
                            (+ 4 (/ (plist-get it :w) 2.0)) (+ 4 (/ (plist-get it :h) 2.0)))))
    (pcase-let* ((`(,ax ,ay ,aw ,ah) (box a))
                 (`(,bx ,by ,bw ,bh) (box b))
                 (dx (- bx ax))
                 (dy (- by ay))
                 (len (sqrt (+ (* dx dx) (* dy dy))))
                 ;; The part of the line in a box of half sizes W, H.
                 (part (lambda (w h) (if (zerop len) 1.0
                                       (min (if (zerop dx) 1.0e9 (/ w (abs dx)))
                                            (if (zerop dy) 1.0e9 (/ h (abs dy)))))))
                 (t0 (funcall part aw ah))
                 (t1 (- 1 (funcall part bw bh))))
      (when (< (+ t0 (/ 20.0 (max len 1))) t1)
        (let* ((ux (/ dx len))
               (uy (/ dy len))
               (x1 (+ ax (* t1 dx)))
               (y1 (+ ay (* t1 dy)))
               (stop (- (* t1 len) 9))
               items)
          (cl-loop for d from (* t0 len) below stop by 20
                   for e = (min (+ d 12) stop)
                   do (push (list 'front 'line (list (+ ax (* d ux)) (+ ay (* d uy)) (+ ax (* e ux)) (+ ay (* e uy)) 2.5)
                                  (list color 0.9) 1.0 'over)
                            items))
          (push (list 'front 'path (list x1 y1 (- x1 (* 11 ux) (* 5 uy)) (+ (- y1 (* 11 uy)) (* 5 ux))
                                         (+ (- x1 (* 11 ux)) (* 5 uy)) (- y1 (* 11 uy) (* 5 ux)))
                      (list color 0.9) 1.0 'over)
                items)
          (nreverse items))))))

(defun tadidy--palace-path (items prefix dark)
  "Return (NODES . DECOR): the numbers and the red thread of the palace.
ITEMS are the items of the layout; the node of item N is PREFIX
followed by N.  The path goes through the landmarks (the objects with
a memory) in the order of the file: the number of a landmark is its
rank among them, from 1.  An object without a memory has no number.
In a world, the path goes through all the objects, in the order of
the file.
While the user gives a new order (see `tadidy--reorder'), the path
has only the objects of the clicks, in their order, with or without
a memory.  A number is a
badge at the top left corner of its object, with :data (:of ID), and
a dot when the object has a memory.
The red thread goes from each object to the next one: see
`tadidy--thread-segment'.  Its color is the color of
`tadidy--thread-colors' for the theme DARK.  The thread shows when
`tadidy--thread-p' is non-nil, the numbers too, and in the mode
Construire always."
  (let* ((objects (cl-loop for item in items
                           for n from 0
                           when (plist-get item :object)
                           collect (cons (format "%s%d" prefix n) item)))
         (path (if tadidy--reorder
                   (delq nil (mapcar (lambda (m) (seq-find (lambda (o) (equal m (plist-get (cdr o) :marker))) objects))
                                     (cdr tadidy--reorder)))
                 (if (tadidy--in-world-p)
                     objects
                   (seq-filter (lambda (o) (plist-get (cdr o) :memory)) objects))))
         (thread (tadidy--thread-p))
         (color (if dark (cdr tadidy--thread-colors) (car tadidy--thread-colors))))
    (cons (and (or thread (tadidy--building-p))
               (cl-loop for (id . obj) in path
                        for k from 1
                        for dot = (and (plist-get obj :memory) t)
                        collect (list :id (concat id "-num") :kind 'image
                                      :x (- (plist-get obj :x) 8) :y (- (plist-get obj :y) 8)
                                      :w (+ 16 (* 8 (length (number-to-string k))) (if dot 8 0)) :h 24 :title ""
                                      :image (tadidy--number-file k dark dot) :data (list :of id))))
          (and thread
               (cl-loop for (a b) on path
                        while b
                        append (tadidy--thread-segment (cdr a) (cdr b) color))))))

(defun tadidy--palace-memories (items prefix dark)
  "Return the nodes of the images of the memories of the palace.
ITEMS are the items of the layout; the node of item N is PREFIX
followed by N.  An object with a memory that has a readable image
\(see `tadidy--palace-rooms') has a card on its top, with a tack, and
the image on the card.  The image is 60 % of the width of the object
and 48 units at least.  The card and the image have :data (:of ID):
they act as their object.  The card is `palace-card' of the theme
DARK.  During a review, a hidden memory (see `tadidy--revise-veiled-p')
has the card turned over `palace-veil', with or without an image, and
no image."
  (cl-loop for obj in items
           for n from 0
           for memory = (and (plist-get obj :object) (plist-get obj :memory))
           for veil = (and memory (tadidy--revise-veiled-p (plist-get obj :marker)))
           for file = (if veil (tadidy-asset-file 'palace-veil dark) (plist-get memory :image))
           when (and file (file-readable-p file) (not (file-directory-p file)))
           append (pcase-let* ((id (format "%s%d" prefix n))
                               (side (max 48 (* 0.6 (plist-get obj :w))))
                               (`(,iw . ,ih) (tadidy--size file nil))
                               (k (/ side (float (max iw ih 1))))
                               (card (/ (* side 64) 48.0))
                               (cx (+ (plist-get obj :x) (/ (plist-get obj :w) 2.0)))
                               (y (- (plist-get obj :y) (* 0.65 card))))
                    (cons (list :id (concat id "-card") :kind 'image :x (- cx (* card (/ 31 64.0))) :y y
                                :w card :h card :title ""
                                :image (tadidy-asset-file (if veil 'palace-veil 'palace-card) dark)
                                :data (list :of id))
                          (unless veil
                            (list (list :id (concat id "-mem") :kind 'image
                                        :x (- cx (/ (* k iw) 2.0)) :y (- (+ y (* card (/ 32.5 64))) (/ (* k ih) 2.0))
                                        :w (* k iw) :h (* k ih) :title "" :image file :data (list :of id))))))))

;;;;;; Order of the path

(defun tadidy--reorder-start ()
  "Start to give the new order of the path of the palace.
Each click on an object gives it the next number.  \\`RET' or
\\[tadidy-escape] writes the order: see `tadidy-reorder-end'."
  (unless (tadidy--building-p)
    (user-error "Changer l'ordre : en mode Construire seulement"))
  (setq tadidy--reorder (list t)
        tadidy--tile nil)
  (tadidy--palace-redraw)
  (message "Cliquez les objets dans l'ordre du chemin, puis RET"))

(defun tadidy--reorder-add (id)
  "Give the object of item ID the next number of the new order of the path."
  (let ((marker (plist-get (tadidy--item id) :marker)))
    (unless (member marker (cdr tadidy--reorder))
      (setq tadidy--reorder (append tadidy--reorder (list marker)))
      (tadidy--palace-redraw))))

(defun tadidy-reorder-end ()
  "Write the new order of the path of the palace in Org, in one undo step.
See `tadidy--palace-reorder'.  Without a click, write nothing."
  (interactive)
  (let ((markers (cdr tadidy--reorder)))
    (setq tadidy--reorder nil)
    (when markers
      (tadidy--change-at (car markers) (lambda () (tadidy--palace-reorder markers))
                         "Ordre du chemin changé" t))
    (tadidy--palace-redraw)))

(defvar-keymap tadidy--reorder-map
  :doc "Keys while the user gives the new order of the path.
The map is active while `tadidy--reorder' is non-nil."
  "RET" #'tadidy-reorder-end
  "<return>" #'tadidy-reorder-end)

(add-to-list 'minor-mode-map-alist (cons 'tadidy--reorder tadidy--reorder-map))

(defun tadidy--palace-reorder (markers)
  "Put the objects of each room of the palace in the order of MARKERS.
The current buffer is the Org buffer of the palace, and MARKERS are
headings of objects in it.  In each room, the objects of MARKERS come
first, in the order of MARKERS, then the other objects in their order.
An object stays in its room, with its subtree."
  (org-with-wide-buffer
   (goto-char (point-max))
   (while (re-search-backward "^\\* " nil t)
     (save-excursion
       (let* ((end (save-excursion (org-end-of-subtree t t) (point)))
              (starts (let (l)
                        (while (re-search-forward "^\\*\\* " end t)
                          (push (match-beginning 0) l))
                        (nreverse l))))
         (when starts
           (let* ((pieces (cl-mapcar (lambda (a b) (cons a (buffer-substring a b)))
                                     starts (append (cdr starts) (list end))))
                  (rank (lambda (p)
                          (or (cl-position (car p) markers :test (lambda (pos m) (= pos (marker-position m))))
                              (+ (length markers) (cl-position p pieces)))))
                  (text (mapconcat (lambda (p) (if (string-suffix-p "\n" (cdr p)) (cdr p) (concat (cdr p) "\n")))
                                   (sort (copy-sequence pieces) :key rank) "")))
             (unless (string-suffix-p "\n" (cdr (car (last pieces))))
               (setq text (substring text 0 -1)))
             (unless (equal text (buffer-substring (car starts) end))
               (delete-region (car starts) end)
               (goto-char (car starts))
               (insert text)))))))))

;;;;;; Memories

;; A memory is the first subheading of an object of the palace: its
;; title is what to keep in mind, with an image (TADIDY_IMAGE) and a
;; note (the first line of its body).  An object with a memory is a
;; landmark, a step of the path.  See `tadidy--palace-rooms'.

(defun tadidy--palace-object-p (item)
  "Return non-nil when ITEM is an object of the palace: an image put in a room.
An object of a world is not: it has no memory."
  (and (plist-get item :object) (tadidy--in-palace-p) (not (tadidy--in-world-p))))

(defun tadidy--object-title (item)
  "Return the title of the object ITEM of the palace for a popover or a panel.
A landmark (an object with a memory) has « N · TITLE »: N is its
number on the path.  Another object has its TITLE."
  (if (not (plist-get item :memory))
      (plist-get item :title)
    (let ((markers (mapcan (lambda (it) (and (tadidy--palace-object-p it) (plist-get it :memory)
                                             (list (plist-get it :marker))))
                           (plist-get tadidy--place-layout :items))))
      (format "%d · %s" (1+ (or (cl-position (plist-get item :marker) markers :test #'equal) 0))
              (plist-get item :title)))))

(defun tadidy--memory-text (memory)
  "Return the text of MEMORY for a popover: its title and its note."
  (if memory
      (string-join (delq nil (list (plist-get memory :title) (plist-get memory :note))) " · ")
    "Aucun souvenir · double clic pour en déposer un"))

(defun tadidy--memory-panel (id)
  "Show the panel « Souvenir » of the object of item ID.
The subtitle is the title of the object, with its number for a
landmark: see `tadidy--object-title'.  At the
left: « Ce que je retiens » (the title of the memory, necessary) and
Note.  At the right: Image, the tiles of the image of now, of the
images of `tadidy-image-library', \"Image personnelle…\" (with the
switch of the library) and \"Aucune\".  The buttons: « Retirer le
souvenir » (when it has one) deletes the memory with its subtree,
Annuler, and Enregistrer (\`RET') writes the memory in one undo step:
see `tadidy--put-memory'."
  (let* ((board (current-buffer))
         (item (tadidy--item id))
         (marker (plist-get item :marker))
         (memory (plist-get item :memory))
         (current (when-let* ((f (plist-get memory :image)))
                    (and (file-readable-p f) (string-match-p "\\.\\(svg\\|png\\|jpe?g\\|gif\\)\\'" (downcase f)) f)))
         (values `((title . ,(or (plist-get memory :title) ""))
                   (note . ,(or (plist-get memory :note) ""))
                   (image . ,(if current 'current 'none))
                   (keep . t))))
    (cl-labels
        ((value (key) (alist-get key values))
         (spec (&optional error)
           (let ((images (append
                          (and current (list (list :value 'current :label "Actuelle" :image current)))
                          (mapcar (lambda (f) (list :value (list 'image f) :label (file-name-base f) :image f))
                                  (seq-take (tadidy--library-images) (- tadidy--sheet-tiles 3)))
                          '((:value image :label "Image personnelle…") (:value none :label "Aucune")))))
             (list
              :title "Souvenir"
              :subtitle (tadidy--object-title item)
              :anchor id
              :columns '(340 570)
              :sections
              `((:label "Ce que je retiens"
                 :items ((:type field :key title :value ,(value 'title) :placeholder "Acheter du lait"
                          :submit t :error ,error)))
                (:label "Note"
                 :items ((:type field :key note :value ,(value 'note) :placeholder "Au rayon frais, à gauche"
                          :detail "Facultative : la ligne sous le souvenir" :submit t)))
                (:label "Image" :column 2
                 :items ((:type chips :key image
                          :value ,(if (member (value 'image) (mapcar (lambda (o) (plist-get o :value)) images))
                                      (value 'image)
                                    'none)
                          :options ,images)
                         ,@(and (eq (value 'image) 'image)
                                `((:type toggle :key keep :value ,(value 'keep)
                                   :label "Garder l'image dans ma bibliothèque"
                                   :detail ,(abbreviate-file-name tadidy-image-library)))))))
              :buttons `(,@(and memory '((:key remove :label "Retirer le souvenir")))
                         (:key back :label "Annuler" :hint "Échap")
                         (:key save :label "Enregistrer" :hint "RET" :primary t))
              :footer (concat "Dans Org : un sous-titre de l'objet, "
                              (tadidy--keys "\\<org-mode-map>\\[org-insert-subheading]"))
              :focus 'title)))
         (answer (action new)
           (dolist (v new)
             (setf (alist-get (car v) values) (cdr v)))
           (pcase action
             ('change (rary-panel-update (spec)))
             ('remove (when (buffer-live-p board)
                        (with-current-buffer board
                          (tadidy--change-at marker #'tadidy--memory-delete
                                             (concat "Souvenir retiré : " (plist-get memory :title))))))
             ('save
              (let ((title (string-trim (or (value 'title) ""))))
                (cond ((string-empty-p title) (rary-show-panel (spec "Écrivez ce que vous retenez") #'answer))
                      ((buffer-live-p board)
                       (with-current-buffer board
                         (tadidy--put-memory marker title (string-trim (or (value 'note) ""))
                                             (pcase (value 'image)
                                               ('current 'current)
                                               ('none nil)
                                               (v (tadidy--kind-resolve v (value 'keep))))
                                             (concat "Souvenir déposé : " title))))))))))
      (rary-show-panel (spec) #'answer))))

(defun tadidy--put-memory (marker title note kind label)
  "Give the object at MARKER its memory, in one undo step with the toast LABEL.
The memory is the first subheading of the object.  Without it, make
it at the end of the subtree of the object, with the title TITLE.
With it, TITLE nil keeps its title.  NOTE is the first line of its
body (see `tadidy--put-first-line'), nil for no change.  KIND is its
image for `tadidy--put-image', or `current' for no change."
  (tadidy--change-at marker
                     (lambda ()
                       (if (org-goto-first-child)
                           (when title
                             (org-edit-headline title))
                         (org-end-of-subtree t t)
                         (unless (bolp)
                           (insert "\n"))
                         (insert "*** " title "\n")
                         (forward-line -1))
                       (when note
                         (tadidy--put-first-line note))
                       (unless (eq kind 'current)
                         (tadidy--put-image kind)))
                     label))

(defun tadidy--memory-delete (&optional all)
  "Delete the memory of the object at point: its first subheading.
ALL non-nil deletes all the subheadings of the object.  Return
non-nil when the object had a memory."
  (save-excursion
    (org-back-to-heading t)
    (let ((end (save-excursion (org-end-of-subtree t t) (point))))
      (when (org-goto-first-child)
        (delete-region (point) (if all end (save-excursion (org-end-of-subtree t t) (point))))
        t))))

(defun tadidy--palace-objects (file)
  "Return the objects of the palace FILE in the order of the file.
See `tadidy--palace-rooms'."
  (mapcan (lambda (room) (plist-get room :objects))
          (tadidy--palace-rooms (or (tadidy--room-buffer file)
                                    (user-error "Le palais %s n'existe plus" (abbreviate-file-name file))))))

(defun tadidy--palace-fill (file titles &optional head)
  "Give the objects of the palace FILE the memories TITLES, a list of strings.
The first title goes to the first object, the next one to the second
object, and so on, in the order of the file, with or without a
memory.  A memory that exists goes away: the new memory has only its
title.  The objects after the last title keep their memory.  The
titles after the last object are not put: the toast says how many.
HEAD, a string, replaces the text of the toast.  All the changes are
one undo step.  Return the number of memories put."
  (let* ((titles (delete "" (mapcar (lambda (title) (string-trim (replace-regexp-in-string "[\n\r]+" " " title)))
                                    titles)))
         (marks (mapcar (lambda (o) (plist-get o :marker)) (tadidy--palace-objects file)))
         (n (min (length marks) (length titles))))
    (if (zerop n)
        (tadidy--toast (if marks "Rien à déposer : aucun élément" "Ce palais n'a pas d'objet"))
      (tadidy--change-at
       (car marks)
       (lambda ()
         ;; From the last object to the first: a change moves only the text after it.
         (cl-loop for i downfrom (1- n) to 0
                  do (goto-char (nth i marks))
                  (tadidy--memory-delete)
                  ;; The new memory is the first subheading.
                  (let ((end (save-excursion (org-end-of-subtree t t) (point))))
                    (unless (org-goto-first-child)
                      (goto-char end)
                      (unless (bolp)
                        (insert "\n"))))
                  (insert "*** " (nth i titles) "\n")))
       (or head
         (concat (format "Palais rempli : %d souvenir%s" n (if (> n 1) "s" ""))
                 (and (> (length titles) n)
                      (format " · %d éléments, %d objets : %d non placé%s" (length titles) n
                              (- (length titles) n) (if (> (- (length titles) n) 1) "s" "")))))
       t))
    n))

(defun tadidy--palace-clear (file)
  "Delete the memories of all the objects of the palace FILE, in one undo step.
The objects stay.  All their subheadings go: no other subheading
becomes a memory.  Return the number of memories deleted."
  (let* ((landmarks (tadidy--palace-objects file))
         (n (seq-count (lambda (o) (plist-get o :memory)) landmarks)))
    (if (zerop n)
        (tadidy--toast "Aucun souvenir à retirer")
      (tadidy--change-at (plist-get (car landmarks) :marker)
                         (lambda ()
                           (dolist (o (reverse landmarks))
                             (goto-char (plist-get o :marker))
                             (tadidy--memory-delete t)))
                         (format "Souvenirs retirés : %d" n)
                         t))
    n))

(defun tadidy--source-items ()
  "Return the elements of the Org heading at point, as a list of strings.
They are the titles of its direct subheadings, else the items of the
first plain list of its body (with bullets or numbers), at the first
level.  Links show their description."
  (save-excursion
    (org-back-to-heading t)
    (let ((end (save-excursion (outline-next-heading) (point)))
          (text (lambda (s) (string-trim (substring-no-properties (org-link-display-format s)))))
          items)
      (if (org-goto-first-child)
          (progn (push (funcall text (org-get-heading t t t t)) items)
                 (while (org-get-next-sibling)
                   (push (funcall text (org-get-heading t t t t)) items)))
        (org-end-of-meta-data t)
        (when (catch 'found
                (while (re-search-forward org-list-full-item-re end t)
                  (goto-char (match-beginning 0))
                  (when (org-at-item-p)
                    (throw 'found t))
                  (forward-line 1)))
          (let ((struct (org-list-struct)))
            (dolist (pos (org-list-get-all-items (point) struct (org-list-prevs-alist struct)))
              (goto-char pos)
              (looking-at org-list-full-item-re)
              (push (funcall text (buffer-substring (match-end 0) (line-end-position))) items)))))
      (delete "" (nreverse items)))))

(defun tadidy--fill-sources ()
  "Return the headings of the files of `tadidy--files' with elements, as plists.
A plist has :title, :path « Fichier › Parent › Titre » and :items, the
elements of `tadidy--source-items'."
  (let (found)
    (dolist (file (tadidy--files))
      (when (file-readable-p file)
        (with-current-buffer (find-file-noselect file)
          (org-with-wide-buffer
           (org-map-entries
            (lambda ()
              (when-let* ((items (tadidy--source-items)))
                (let ((title (substring-no-properties (org-link-display-format (org-get-heading t t t t)))))
                  (push (list :title title
                              :path (string-join (append (list (file-name-base file)) (org-get-outline-path) (list title))
                                                 " › ")
                              :items items)
                        found))))
            nil 'file)))))
    (nreverse found)))

(defun tadidy--fill-panel ()
  "Show the panel « Remplir depuis Org » of the current palace.
A field searches the headings of `tadidy--fill-sources' by their path
« Fichier › Parent › Titre »; the list shows 12 of them at most.
\`RET', Remplir or a click on a row gives the elements of the heading
to the objects of the palace: see `tadidy--palace-fill'."
  (let* ((board (current-buffer))
         (file (plist-get (car tadidy--places) :source))
         (all (tadidy--fill-sources))
         (query "")
         found)
    (cl-labels
        ((rows ()
           (setq found (take tadidy--search-rows
                             (seq-filter (lambda (e) (string-search (downcase query) (downcase (plist-get e :path))))
                                         all)))
           (or (seq-map-indexed (lambda (e i)
                                  (let ((n (length (plist-get e :items))))
                                    (list :value i :title (plist-get e :title)
                                          :detail (format "%s · %d élément%s"
                                                          (string-join (butlast (split-string (plist-get e :path) " › ")) " › ")
                                                          n (if (> n 1) "s" "")))))
                                found)
               '((:value none :title "Aucune entrée avec des sous-titres ou une liste" :disabled t))))
         (spec (&optional open)
           (let ((rows (rows)))
             (list :title "Remplir depuis Org"
                   :subtitle "Les sous-titres de l'entrée, sinon sa liste, vont aux objets, dans l'ordre"
                   :width 560
                   :sections
                   `((:items (,(append '(:type field :key query :label "Entrée source"
                                         :placeholder "Fichier, parent ou titre" :submit t :list hit)
                                       (and open '(:value "")))
                              (:type choice :key hit :radio nil :rows ,rows :value ,(plist-get (car rows) :value)))))
                   :buttons '((:key back :label "Annuler" :hint "Échap")
                              (:key fill :label "Remplir" :primary t :hint "RET")))))
         (fill (index)
           (when-let* ((e (and (integerp index) (nth index found)))
                       ((buffer-live-p board)))
             (with-current-buffer board
               (tadidy--palace-fill file (plist-get e :items)))))
         (answer (action values)
           (pcase action
             ('change
              (let ((q (or (alist-get 'query values) "")))
                (cond ((not (equal q query))
                       (setq query q)
                       (rary-panel-update (spec)))
                      ;; ponytail: the panel gives `change' for a click on a row
                      ;; and for the arrows; the mouse event tells them apart.
                      ((mouse-event-p last-input-event)
                       (rary-hide-panel)
                       (fill (alist-get 'hit values))))))
             ('fill (fill (alist-get 'hit values))))))
      (rary-show-panel (spec t) #'answer)
      (rary-panel-edit 'query))))

;;;;;; Review of the palace

;; The review goes along the path.  On each landmark with a memory,
;; the memory is hidden under a card turned over (`palace-veil').  The
;; user finds it, shows it, then says if he knew it.  The end of a full
;; review writes the next date of the review in the entry of the
;; palace on the agenda: the dates come further apart at each review
;; without a mistake.  The free walk (`tadidy-walk') writes nothing.

(defconst tadidy--revise-days '(1 3 7 14 30 60)
  "Days from a review of a palace to the next one, for each step from 0.
The step is the property TADIDY_STEP of the entry of the palace: see
`tadidy--revise-plan'.")

(defun tadidy--revise-steps (items)
  "Return the steps of a review of the palace: ((N MARKER TITLE) ...).
ITEMS are the items of the layout.  N is the number of a landmark (an
object with a memory) on the path, MARKER its heading and TITLE the
title of its memory.  An object without a memory is not a step."
  (cl-loop for landmark in (seq-filter (lambda (it) (and (plist-get it :object) (plist-get it :memory))) items)
           for n from 1
           collect (list n (plist-get landmark :marker) (plist-get (plist-get landmark :memory) :title))))

(defun tadidy--revise-plan (step again)
  "Return (STEP . DAYS): the step after a full review and the days to the next.
STEP is the step before the review, from 0 to 5; another value goes
in that range.  AGAIN nil (all « Je savais ») adds 1 to STEP, 5 at
most.  AGAIN non-nil (one « À revoir » at least) takes 1 from STEP,
0 at least.  DAYS is the value of `tadidy--revise-days' for the new
step."
  (let* ((top (1- (length tadidy--revise-days)))
         (step (min top (max 0 step)))
         (step (if again (max 0 (1- step)) (min top (1+ step)))))
    (cons step (nth step tadidy--revise-days))))

(defun tadidy--palace-entry (place)
  "Return the marker of the entry of the palace PLACE on the agenda, or nil.
The entry has the property TADIDY_ROOM for the file of PLACE.  First
the entry that the player came in by (:entry of the :back of PLACE,
see `tadidy--places'), else the first entry of the files of
`tadidy--files'."
  (let* ((file (plist-get place :source))
         (same (lambda (room marker) (file-equal-p (tadidy--room-file room marker) file))))
    (or (when-let* ((m (plist-get (plist-get place :back) :entry))
                    ((buffer-live-p (marker-buffer m)))
                    (room (org-entry-get m "TADIDY_ROOM"))
                    ((funcall same room m)))
          m)
        (seq-some (lambda (f)
                    (with-current-buffer (org-get-agenda-file-buffer f)
                      (org-with-wide-buffer
                       (goto-char (point-min))
                       (catch 'found
                         (while (re-search-forward "^[ \t]*:TADIDY_ROOM:[ \t]*\\(.*[^ \t\n]\\)" nil t)
                           (let ((room (match-string-no-properties 1)))
                             (unless (org-before-first-heading-p)
                               (let ((m (save-excursion (org-back-to-heading t) (point-marker))))
                                 (when (funcall same room m)
                                   (throw 'found m))))))
                         nil))))
                  (tadidy--files)))))

(defun tadidy--revise-write (place again)
  "Write the next review of the palace PLACE after a full review, in one undo step.
AGAIN non-nil means one « À revoir » at least.  The entry of the
palace (see `tadidy--palace-entry') gets its new step in TADIDY_STEP
\(0 by default) and its SCHEDULED date: today plus the days of the
step, at its time of before (see `tadidy--revise-plan').  Without an
entry, make it with `tadidy--create', as `tadidy--make-room' does: the
title of the palace, TADIDY_ROOM and TADIDY_STEP, on the date of the
next review.  The toast gives the date.  Return the date (MONTH DAY
YEAR)."
  (let* ((entry (tadidy--palace-entry place))
         (plan (tadidy--revise-plan (if entry (string-to-number (or (org-entry-get entry "TADIDY_STEP") "0")) 0)
                                    again))
         (date (calendar-gregorian-from-absolute (+ (org-today) (cdr plan))))
         (label (concat "Prochaine révision : " (tadidy--day-name date))))
    (if entry
        (tadidy--change-at entry
                           (lambda ()
                             (pcase-let ((`(,start . ,end)
                                          (tadidy--stamp-minutes (or (org-entry-get nil "SCHEDULED") ""))))
                               (tadidy--write-time 'scheduled start end date))
                             (org-entry-put nil "TADIDY_STEP" (number-to-string (car plan))))
                           label)
      (tadidy--create nil date
                      `(:label ,(concat label " · ")
                        :props (("TADIDY_ROOM" . ,(file-name-nondirectory (plist-get place :source)))
                                ("TADIDY_STEP" . ,(number-to-string (car plan)))))
                      (plist-get place :title)))
    date))

(defun tadidy--due-text (item)
  "Return the bubble text of ITEM, the door of a palace with a review due.
ITEM has :palace and :due: see `tadidy--entry-here'.  The text is
« Révision du palais · 9 souvenirs »."
  (let ((n (seq-count (lambda (o) (plist-get o :memory)) (tadidy--palace-objects (plist-get item :palace)))))
    (format "Révision du palais · %d souvenir%s" n (if (= n 1) "" "s"))))

(defun tadidy--day-name (date)
  "Return DATE (MONTH DAY YEAR) as French text in a sentence: \"lundi 14 décembre\".
See `tadidy--date-text'."
  (let ((text (tadidy--date-text date)))
    (concat (downcase (substring text 0 1)) (substring text 1))))

(defun tadidy-revise ()
  "Review the memory palace: find the memory of each landmark, then show it.
The camera goes from landmark to landmark (the objects with a
memory) in the order of the path.  On each one, a card turned
over hides the memory, and the bubble says « Que retenez-vous ici ? ».
\\<tadidy--revise-map>\\[tadidy-revise-show] or a click on the card shows the memory: see
`tadidy-revise-show'.  Then \\[tadidy-revise-knew] says « Je savais » and \\[tadidy-revise-again]
says « À revoir », and the review goes to the next landmark.
\\[tadidy-revise-stop] stops the review and writes nothing.  At the end, the panel
« Révision terminée » gives the count, the memories to review again
and the date of the next review, written in Org: see
`tadidy--revise-write'.  Without a memory, show a toast."
  (interactive)
  (unless (tadidy--in-palace-p)
    (user-error "Réviser : entrez d'abord dans un palais de mémoire"))
  (when (tadidy--in-world-p)
    (user-error "Un monde n'a pas de souvenirs à réviser"))
  (let ((steps (tadidy--revise-steps (plist-get tadidy--place-layout :items))))
    (if (not steps)
        (tadidy--toast "Aucun souvenir à réviser : déposez-en d'abord")
      (setq tadidy--build-mode nil
            tadidy--tile nil
            tadidy--reorder nil
            tadidy--revise (list :steps steps :i 0 :shown nil :again nil))
      (tadidy--revise-draw))))

(defun tadidy-walk ()
  "Walk freely through the memory palace: all the memories show.
There is no score, and nothing is written.  See `tadidy--palace-tour'.
In a world, play the world: see `tadidy-play'."
  (interactive)
  (unless (tadidy--in-palace-p)
    (user-error "Promenade libre : entrez d'abord dans un palais de mémoire"))
  (if (tadidy--in-world-p) (tadidy-play) (tadidy--palace-tour)))

(defun tadidy--revise-veiled-p (marker)
  "Return non-nil when the review hides the memory of the landmark at MARKER.
The memories of the steps after the current step are hidden, and the
memory of the current step until it shows."
  (when-let* ((r tadidy--revise)
              (k (cl-position marker (plist-get r :steps) :key #'cadr :test #'equal)))
    (or (> k (plist-get r :i))
        (and (= k (plist-get r :i)) (not (plist-get r :shown))))))

(defun tadidy--revise-draw ()
  "Draw the current step of the review of the palace.
Draw the palace with its cards (see `tadidy--palace-memories') and
move the camera to the landmark of the step.  A hidden memory has the
bubble « N · Landmark » « Que retenez-vous ici ? » on its card.  A
memory that shows has a small panel on its card (or on its landmark,
without an image): the memory, and the buttons « À revoir » and « Je
savais ».  When the landmark is gone, stop the review."
  (let* ((board (current-buffer))
         (r tadidy--revise)
         (id (progn (tadidy--palace-redraw)
                    (tadidy--marker-id (nth 1 (nth (plist-get r :i) (plist-get r :steps))))))
         (item (and id (tadidy--item id)))
         (anchor (if (rary-node (concat id "-card")) (concat id "-card") id)))
    (if (not item)
        (tadidy-revise-stop)
      (when-let* ((size (tadidy--window-size)))
        (pcase-let ((`(,_ ,vy ,zoom) (tadidy--cam-view)))
          (tadidy--glide (tadidy--place-bound (- (+ (plist-get item :x) (/ (plist-get item :w) 2.0))
                                                 (/ (car size) 2.0))
                                              (car size) (plist-get tadidy--place-layout :x0)
                                              (plist-get tadidy--place-layout :x1))
                         vy zoom 0.4)))
      (if (not (plist-get r :shown))
          (tadidy--show-popover anchor (tadidy--object-title item) "Que retenez-vous ici ?"
                                (tadidy--color :slate (tadidy--dark-p)) nil)
        (rary-hide-popover)
        (rary-show-panel
         (list :title (tadidy--object-title item)
               :subtitle (tadidy--memory-text (plist-get item :memory))
               :anchor anchor
               :width 360
               :sections nil
               :buttons '((:key again :label "À revoir" :hint "k")
                          (:key knew :label "Je savais" :hint "j" :primary t)))
         (lambda (action _values)
           (when (buffer-live-p board)
             (with-current-buffer board
               (pcase action
                 ('knew (tadidy-revise-knew))
                 ('again (tadidy-revise-again))
                 ('cancel (tadidy-revise-stop)))))))))))

(defun tadidy-revise-show ()
  "Show the hidden memory of the current step of the review of the palace."
  (interactive)
  (when-let* ((r tadidy--revise)
              ((not (plist-get r :shown))))
    (plist-put r :shown t)
    (tadidy--revise-draw)))

(defun tadidy-revise-next ()
  "Show the memory of the current step, or when it shows, say « Je savais »."
  (interactive)
  (if (plist-get tadidy--revise :shown) (tadidy-revise-knew) (tadidy-revise-show)))

(defun tadidy-revise-knew ()
  "Say « Je savais » for the memory that shows, and go to the next step."
  (interactive)
  (tadidy--revise-answer t))

(defun tadidy-revise-again ()
  "Say « À revoir » for the memory that shows, and go to the next step."
  (interactive)
  (tadidy--revise-answer nil))

(defun tadidy--revise-answer (knew)
  "Keep the answer KNEW for the memory that shows, then go to the next step.
KNEW nil puts the memory in the list « À revoir ».  After the last
step, end the review: see `tadidy--revise-finish'.  While the memory
is hidden, do nothing."
  (when-let* ((r tadidy--revise)
              ((plist-get r :shown)))
    (when (rary-panel)
      (rary-hide-panel))
    (let ((i (plist-get r :i)))
      (unless knew
        (plist-put r :again (cons (nth 2 (nth i (plist-get r :steps))) (plist-get r :again))))
      (if (nth (1+ i) (plist-get r :steps))
          (progn (plist-put r :i (1+ i))
                 (plist-put r :shown nil)
                 (tadidy--revise-draw))
        (tadidy--revise-finish)))))

(defun tadidy-revise-stop ()
  "Stop the review of the palace and write nothing.
The memories show again, and the camera goes back to the player."
  (interactive)
  (when tadidy--revise
    (setq tadidy--revise nil)
    (when (rary-panel)
      (rary-hide-panel))
    (rary-hide-popover)
    (tadidy--palace-redraw)
    (when-let* ((view (tadidy--camera-target (nth 2 (tadidy--cam-view)))))
      (apply #'tadidy--glide (append view '(0.4))))))

(defun tadidy--revise-finish ()
  "End a full review of the palace: write the next review, then show the end.
See `tadidy--revise-write'.  The panel « Révision terminée » gives the
count of « Je savais », the memories « À revoir » (5, then « et N
autres ») and the date of the next review.  « Recommencer » starts a
new review.  The panel hides the toast of the write: « Fermer » shows
it again, with its button Annuler.  When the creation of the entry
asks for a file first (see `tadidy--choose-target'), that panel shows
in place of the panel of the end."
  (let* ((board (current-buffer))
         (total (length (plist-get tadidy--revise :steps)))
         (again (reverse (plist-get tadidy--revise :again)))
         (place (car tadidy--places)))
    (tadidy-revise-stop)
    (let ((date (tadidy--revise-write place again)))
      (unless (rary-panel)
        (rary-show-panel
         (list :title "Révision terminée"
               :subtitle (format "%d sur %d retrouvés" (- total (length again)) total)
               :width 380
               :sections
               `(,@(and again
                        `((:label "À revoir"
                           :items (,@(mapcar (lambda (title) (list :type 'text :text title)) (seq-take again 5))
                                   ,@(and (nthcdr 5 again)
                                          `((:type text :face dim
                                             :text ,(format "et %d autre%s" (- (length again) 5)
                                                            (if (> (length again) 6) "s" "")))))))))
                 (:items ((:type text :face dim :text ,(concat "Prochaine révision : " (tadidy--day-name date))))))
               :buttons '((:key again :label "Recommencer")
                          (:key close :label "Fermer" :hint "RET" :primary t)))
         (lambda (action _values)
           (when (buffer-live-p board)
             (with-current-buffer board
               (if (eq action 'again)
                   (tadidy-revise)
                 (tadidy--toast (concat "Prochaine révision : " (tadidy--day-name date)) t))))))))))

(defun tadidy--revise-click (event)
  "Take the mouse press EVENT during the review of the palace, and return non-nil.
A press on the landmark of the step, on its card or on its bubble
shows its memory: see `tadidy-revise-show'.  The other presses do
nothing.  Out of the review, return nil."
  (when tadidy--revise
    ;; ponytail: rary has no public function for the canvas pixel of an event.
    (pcase-let* ((`(,px . ,py) (rary--event-xy event))
                 (hit (rary-hit px py))
                 (id (and (memq (car hit) '(node popover)) (tadidy--item-id (cadr hit)))))
      (when (and id (equal (plist-get (tadidy--item id) :marker)
                           (nth 1 (nth (plist-get tadidy--revise :i) (plist-get tadidy--revise :steps)))))
        (tadidy-revise-show)))
    t))

(defvar-keymap tadidy--revise-map
  :doc "Keys during the review of the palace, see `tadidy-revise'.
The map is active while `tadidy--revise' is non-nil, above the keys of
a panel: see `emulation-mode-map-alists'."
  "SPC" #'tadidy-revise-show
  "RET" #'tadidy-revise-next
  "<return>" #'tadidy-revise-next
  "j" #'tadidy-revise-knew
  "<right>" #'tadidy-revise-knew
  "k" #'tadidy-revise-again
  "<left>" #'tadidy-revise-again
  "<escape>" #'tadidy-revise-stop
  "<double-mouse-1>" #'ignore)

(defvar tadidy--revise-alist (list (cons 'tadidy--revise tadidy--revise-map))
  "The keys of the review of the palace for `emulation-mode-map-alists'.")

(add-to-list 'emulation-mode-map-alists 'tadidy--revise-alist)

(defun tadidy--revise-help-line ()
  "Return the help line of the HUD during the review of the palace."
  (let ((key (lambda (command) (tadidy--key command tadidy--revise-map))))
    (format "%s : montrer · j ou %s : je savais · k ou %s : à revoir · %s : arrêter"
            (funcall key 'tadidy-revise-show) (funcall key 'tadidy-revise-knew)
            (funcall key 'tadidy-revise-again) (funcall key 'tadidy-revise-stop))))

;;;;;; Palace of the day

(defcustom tadidy-day-palace nil
  "The Org file of the palace of the day, or nil.
The tile Ranger of the menu of a day puts the tasks of that day on the
objects of this palace: see `tadidy--tidy-day'.  With nil, the first
use shows the panel « Palais du jour », and the state keeps the choice
\(:day-palace in `tadidy--state-file').  This option wins over the state."
  :type '(choice (const :tag "Choisir au premier usage" nil) file))

(defun tadidy--day-palace (then)
  "Call THEN with the file of the palace of the day.
The file is `tadidy-day-palace' when it is set, else the choice that
the state keeps.  Else show the panel « Palais du jour »: a tile for
each palace of `tadidy-rooms-directory' and the button Choisir, which
keeps the choice in the state.  Without a palace, show a toast."
  (let ((board (current-buffer))
        (kept (plist-get (tadidy--state) :day-palace))
        (palaces (seq-filter (lambda (f) (eq 'palace (nth 1 (tadidy--room-info f)))) (tadidy--room-files))))
    (cond
     (tadidy-day-palace (funcall then (expand-file-name tadidy-day-palace)))
     ((and kept (file-readable-p kept)) (funcall then kept))
     ((not palaces) (tadidy--toast "Créez d'abord un palais : clic droit sur un jour, Palais"))
     (t
      (let ((door (tadidy-asset-file 'palace-door (tadidy--dark-p))))
        (rary-show-panel
         (list :title "Palais du jour"
               :subtitle "Les tâches du jour vont sur ses objets, dans l'ordre des heures."
               :width 480
               :sections `((:items ((:type chips :key palace :value ,(car palaces)
                                     :options ,(mapcar (lambda (f) (list :value f :label (car (tadidy--room-info f))
                                                                         :image door))
                                                       palaces)))))
               :buttons '((:key back :label "Annuler")
                          (:key choose :label "Choisir" :hint "RET" :primary t)))
         (lambda (action values)
           (when-let* (((eq action 'choose))
                       (file (alist-get 'palace values))
                       ((buffer-live-p board)))
             (with-current-buffer board
               (tadidy--state-put :day-palace file)
               (funcall then file))))))))))

(defun tadidy--day-titles (date file)
  "Return the titles of the memories of the day DATE, for the palace FILE.
The titles are the entries of DATE in the order of their time, the
entries without a time at the end: see `tadidy-day-entries' (its
cache has the entries that draw the day).  A done entry and the entry
of the palace FILE do not count.  A title is « 09:30 Appeler Rado », or
the title of the entry without a time."
  (mapcan (lambda (e)
            (unless (or (plist-get e :done)
                        (and (plist-get e :palace) (file-equal-p (plist-get e :palace) file)))
              (list (if-let* ((start (plist-get e :start)))
                        (concat (tadidy--hhmm start) " " (plist-get e :title))
                      (plist-get e :title)))))
          (tadidy-day-entries date)))

(defun tadidy--tidy-day (date)
  "Put the entries of the day DATE on the objects of the palace of the day.
See `tadidy--day-palace' and `tadidy--day-titles'.  The memories are
copies: the entries do not change.  All the memories are one undo
step: see `tadidy--palace-fill'.  The toast says « Journée rangée : 6
tâches sur 9 objets », or « Journée rangée : 9 tâches sur 12 · 3 sans
objet » when the objects are too few.  Then enter the palace and
start the free walk (see `tadidy-walk')."
  (tadidy--day-palace
   (lambda (file)
     (let* ((titles (tadidy--day-titles date file))
            (n (length titles))
            (m (length (tadidy--palace-objects file))))
       (if (not titles)
           (tadidy--toast "Aucune tâche à ranger ce jour-là")
         (when (> (tadidy--palace-fill file titles
                                       (if (<= n m)
                                           (format "Journée rangée : %d tâche%s sur %d objet%s"
                                                   n (if (> n 1) "s" "") m (if (> m 1) "s" ""))
                                         (format "Journée rangée : %d tâche%s sur %d · %d sans objet"
                                                 m (if (> m 1) "s" "") n (- n m))))
                  0)
           (tadidy--enter (list :kind 'room :source file) nil #'tadidy-walk)))))))

;;;;;; Project district

;; A file of the rooms with #+TADIDY_ROOM: district.  Each entry with a
;; TODO keyword, at any level, is a house on a street.  The houses are
;; in blocks, one block for each keyword of the file, in their order.

(defun tadidy--district-read (buf)
  "Return (WORDS DONE ENTRIES) of the project in the Org buffer BUF.
WORDS are the TODO keywords of the file in their order, DONE the done
keywords.  ENTRIES are the entries of `tadidy--entry-here' of the
headings with a TODO keyword, at any level, in the order of the file."
  (with-current-buffer buf
    (org-with-wide-buffer
     (goto-char (point-min))
     (let (entries)
       (while (re-search-forward org-outline-regexp-bol nil t)
         (when-let* ((todo (org-get-todo-state)))
           (push (tadidy--entry-here nil nil todo nil
                                     (cond ((org-entry-get nil "SCHEDULED") 'scheduled)
                                           ((org-entry-get nil "DEADLINE") 'deadline)
                                           (t 'sky)))
                 entries)))
       (list org-todo-keywords-1 org-done-keywords (nreverse entries))))))

(defun tadidy--house (word open done)
  "Return the house asset of the TODO keyword WORD.
OPEN are the open keywords of the file, DONE the done keywords.  A done
keyword has a finished house; a keyword of waiting a house that
sleeps; a keyword of work, or the second open keyword, a house in
work; else a house to build."
  (let ((up (upcase word)))
    (cond ((member word done) 'district-house-done)
          ((member up '("WAIT" "WAITING" "HOLD" "ATTENTE")) 'district-house-wait)
          ((or (member up '("DOING" "NEXT" "STARTED" "EN-COURS")) (equal word (nth 1 open)))
           'district-house-doing)
          (t 'district-house-todo))))

(defun tadidy--district-layout (place)
  "Return the layout of the district of PLACE, or nil when its file is gone.
The exit, then a block for each TODO keyword of the file, in their
order: a sign with the keyword, then a house for each entry with this
keyword.  A block without a house keeps the room of one house.  The
district is as wide as the view at least.  The layout also has
:blocks ((WORD X0 X1) ...), :words and :done, the done keywords."
  (when-let* ((buf (tadidy--room-buffer (plist-get place :source))))
    (pcase-let* ((`(,words ,done ,entries) (tadidy--district-read buf))
                 (open (seq-remove (lambda (w) (member w done)) words))
                 (`(,hw . ,hh) (tadidy--room-size 'district-house-todo))
                 (x 200)
                 (items (list (tadidy--exit-item 40)))
                 (blocks nil))
      (dolist (word words)
        (let ((houses (seq-filter (lambda (e) (equal word (plist-get e :todo))) entries))
              (x0 x))
          ;; The sign stands on a post: see `tadidy--district-decor'.
          (push (tadidy--room-item 'room-sign x -60 :title word
                                    :subtitle (format "%d entrée%s" (length houses) (if (cdr houses) "s" "")))
                items)
          (setq x (+ x 100))
          (dolist (e houses)
            (push (append e (list :asset (tadidy--house word open done) :x x :y (- hh) :w hw :h hh
                                  :subtitle word :place t))
                  items)
            (setq x (+ x hw 30)))
          (setq x (max x (+ x0 100 hw 30)))
          (push (list word x0 x) blocks)
          (setq x (+ x 60))))
      (list :items (nreverse items) :platforms nil :ladders nil :x0 0
            :x1 (max (+ x 140) (tadidy--place-view-width tadidy--ceiling))
            :ceiling tadidy--ceiling :bottom 320
            :blocks (nreverse blocks) :words words :done done))))

(defun tadidy--block-at (x)
  "Return the TODO keyword of the block of the district at X.
The space before a block goes with it.  Out of the blocks, the last one."
  (let ((blocks (plist-get tadidy--place-layout :blocks)))
    (car (or (seq-find (lambda (b) (< x (nth 2 b))) blocks) (car (last blocks))))))

(defun tadidy--district-drop (id)
  "Drop the house of item ID in the district.
It gets the state of the block under it: see `tadidy--set-state'.
In its own block, the house goes back."
  (let ((word (tadidy--block-at (tadidy--node-cx id))))
    (if (or (not word) (equal word (plist-get (tadidy--item id) :todo)))
        (tadidy--put-back id)
      (tadidy--set-state id word))))

(defun tadidy--set-state (id word)
  "Give the entry of item ID the TODO keyword WORD with `org-todo'.
One undo step.  A done keyword celebrates, as `tadidy--done'."
  (let* ((item (tadidy--item id))
         (node (rary-node id))
         (x (+ (rary-node-x node) (/ (rary-node-w node) 2.0)))
         (y (+ (rary-node-y node) (* 0.3 (rary-node-h node)))))
    (tadidy--change id (lambda () (org-todo word)) (format "%s : %s" word (plist-get item :title)))
    (when (member word (plist-get tadidy--place-layout :done))
      (tadidy--celebrate x y)
      (tadidy--hop)
      (tadidy--sound))
    (message "Dans Org : %s" (tadidy--org-hint "\\<org-mode-map>\\[org-todo]"))))

(defun tadidy--house-panel ()
  "Show the panel of a new TODO entry of the district, at the end of its file."
  (tadidy--title-panel "Nouvelle entrée" "Écrire le compte rendu"
                       "\\<org-mode-map>\\[org-insert-todo-heading]"
                       (lambda (title)
                         (tadidy--append-heading
                          (format "* %s %s" (or (car (plist-get tadidy--place-layout :words)) "TODO") title)
                          (concat "Entrée créée : " title)))))

(defun tadidy--district-decor (layout dark prefix)
  "Return the decor of the district of LAYOUT in the theme DARK.
See `tadidy--place-kinds'.  A street at the end of the day: the sky of
the evening (dark blue at night) with a low sun or the moon, two rows
of facades with a parallax and their windows (lit at night), the
sidewalk, the curb and the cobbles, a post under the sign of each
block, and street lamps with their light at night.  Leaves fly; birds
cross the sky.  The node IDs start with PREFIX."
  (let* ((c (lambda (key) (tadidy--place-color 'district key dark)))
         (night (tadidy--night-p (cdr (tadidy--now))))
         (x0 (plist-get layout :x0))
         (x1 (plist-get layout :x1))
         (a (- x0 1500))
         (b (+ x1 1500))
         (rand (tadidy--random 5153))
         (between (lambda (lo hi) (+ lo (* (- hi lo) (funcall rand)))))
         items nodes)
    (cl-flet ((add (kind coords fill &optional (parallax 1.0) (layer 'back))
                (push (list layer kind coords fill parallax 'over) items))
              (node (name asset x y &rest more)
                (when-let* ((n (apply #'tadidy--room-node (concat prefix "-" name) asset x y dark more)))
                  (push n nodes))))
      ;; The sun low in the sky, or the moon and stars.
      (if night
          (progn
            (add 'ellipse (list (+ x0 500) -560 26 26) (list (funcall c :sun) 0.9) 0.1)
            (dotimes (_ 40)
              (add 'ellipse (list (funcall between a b) (funcall between -900 -380) 1.5 1.5)
                   (list (funcall c :window) 0.7) 0.1)))
        (add 'ellipse (list (+ x0 500) -330 220 220)
             (list 'radial (+ x0 500) -330 220 (funcall c :sun) 0.5 (funcall c :sun) 0.0) 0.1)
        (add 'ellipse (list (+ x0 500) -330 46 46) (list (funcall c :sun) 1.0) 0.1))
      ;; Two rows of facades: far, then near, with their windows.
      (pcase-dolist (`(,key ,parallax ,lo ,hi) '((:far 0.4 220 420) (:near 0.7 140 300)))
        (let ((x (* parallax a)))
          (while (< x (* parallax b))
            (let ((w (funcall between 110 210))
                  (h (funcall between lo hi)))
              (add 'rect (list x (- h) (+ x w) 0 0) (list (funcall c key) 1.0) parallax)
              (cl-loop for wy from (+ (- h) 30) below -50 by 56
                       do (cl-loop for wx from (+ x 18) below (+ x w -30) by 44
                                   when (< (funcall rand) (if night 0.55 0.35))
                                   do (add 'rect (list wx wy (+ wx 18) (+ wy 26) 2)
                                           (list (funcall c :window) (if night 0.9 0.3)) parallax)))
              (setq x (+ x w (funcall between 0 30)))))))
      ;; The sidewalk, the curb and the cobbles.
      (add 'rect (list a 0 b 14 0) (list (funcall c :walk) 1.0))
      (add 'rect (list a 14 b 22 0) (list (funcall c :curb) 1.0))
      (cl-loop for y from 30 below 200 by 22
               for row from 0
               do (cl-loop for x from (+ a (* 18 (% row 2))) below b by 36
                           do (add 'rect (list x y (+ x 32) (+ y 18) 6) (list (funcall c :cobble) 0.8))))
      ;; Street lamps, with their light at night.
      (cl-loop for px from (* 420 (floor a 420)) to b by 420
               for n from 0
               do (node (format "lamp%d" n) 'district-street-lamp (- px 22) -150)
               (when night
                 (add 'ellipse (list px -128 170 170)
                      (list 'radial px -128 170 (funcall c :lamp) 0.4 (funcall c :lamp) 0.0))
                 (add 'ellipse (list px 6 150 18)
                      (list 'radial px 6 150 (funcall c :lamp) 0.4 (funcall c :lamp) 0.0))))
      ;; The post of the sign of each block.
      (dolist (it (plist-get layout :items))
        (when (eq 'room-sign (plist-get it :asset))
          (let ((px (+ (plist-get it :x) (/ (plist-get it :w) 2.0))))
            (add 'rect (list (- px 3) (- (+ (plist-get it :y) (plist-get it :h)) 4) (+ px 3) 0 1)
                 (list (funcall c :iron) 1.0)))))
      ;; The walls at the ends.
      (add 'rect (list a -1e6 (- x0 10) 1e6 0) (list (funcall c :near) 1.0) 1.0 'front)
      (add 'rect (list (+ x1 10) -1e6 b 1e6 0) (list (funcall c :near) 1.0) 1.0 'front))
    (list :backdrop (list (list a -1e6 b -900 (funcall c (if night :night :sky)) (funcall c (if night :night :sky)))
                          (list a -900 b 0 (funcall c (if night :night :sky)) (funcall c (if night :night2 :sky2)))
                          (list a 0 b 1e6 (funcall c :road) (funcall c :road)))
          :decor (nreverse items)
          :nodes (nreverse nodes)
          :life (list 'district-leaf -40.0 30.0 7.0 1.2 (list x0 -520 x1 -300) (funcall c :leaf)))))

;;;;; Mode

(define-derived-mode tadidy-mode rary-mode "Tadidy"
  "Major mode that shows the Org agenda as a platform game.
The days follow one another on a road without end: the evening of a
day goes on with the morning of the next day.  The date at the top
changes when the player passes midnight.  Only the day of the player
and its neighbors have nodes: the next day loads before the player
gets to it, and the far days go away.

Org is the only source of data: the files of `tadidy--files'.  Each
verb runs the Org command on the entry, then draws the days that
changed.  A change in an agenda buffer, a save or a revert draws the
days that changed after a short idle time.  A change of a file out of
Emacs reverts its buffer, or tells it in a toast when the buffer has
changes: see `tadidy--files-changed'.

Without a file to read, a welcome panel offers to choose a file or
to try the demo: see `tadidy--welcome'.  At the first start, a guided
tour shows in four toasts: see `tadidy-tour'.  \\[tadidy-escape] ends it.

Keys:
- \\`<right>' and \\`<left>' (or \\[tadidy-right] and \\[tadidy-left]) run while the key is
  down.  \\[tadidy-jump] jumps: hold it down for a high jump.  \\`<up>' climbs a
  ladder, or jumps without a ladder.  \\`<down>' goes down a ladder, or
  goes down through a platform or a cloud.  With the key tracking of
  rary (a pgtk Emacs), two keys work together and a short press of the
  jump key gives a low jump.  Else Emacs sees only the repeats of the
  last key: see `tadidy-key-repeat-delay'.
- \\[tadidy-next] and \\[tadidy-previous] move the player to the next and the previous entry.
  That entry stays the current item until a key moves the player.
- The entry near the player is the selected item.
- \\[rary-activate] opens the sheet of the entry of the selected item: a panel
  next to the sprite with its title, date and time, duration, place,
  priority, tags, drawing, size and mark.  Enregistrer writes all the
  changes in Org in one undo step.  See `tadidy--sheet'.
- \\[tadidy-open-entry] (or the button Org brut of the sheet) opens the entry in the
  editor of rary: a floating frame over the sprite.  In the editor,
  \\`C-c C-d' moves it to the right, to the bottom, then back to the
  floating frame.  The header line has the buttons Save, Cancel and
  Move.  A press out of the floating frame saves and closes it.
- \\[tadidy-done] marks the entry as done, as `org-todo'.  On a done entry, it
  opens the entry again (the button Rouvrir of the popover and the
  tile Rouvrir of the menu too): see `tadidy--reopen'.
- \\[tadidy-delete] deletes the entry with `org-cut-subtree'.  The text goes to
  the kill ring.  See `tadidy-confirm-delete' for a question first.
- Each verb shows a toast.  The toast of a verb that writes in Org has
  the button Annuler: it and \\[tadidy-undo] undo the last verb, see
  `tadidy-undo'.  \\[tadidy-redo] does the last undone verb again, see
  `tadidy-redo'.  The buttons Annuler and Rétablir are at the start of
  the toolbar.
- \\[tadidy-smaller] and \\[tadidy-larger] change the size of the item by 0.1 in the property
  TADIDY_SCALE.  \\[tadidy-mark] gives the next mark of TADIDY_MARK: star,
  important, heart, fire (urgent), none.
- \\[tadidy-capture] makes a TODO entry at the time of the player, with `org-capture'.
- \\[tadidy-create] shows the panel « Créer »: a task, a project, an article or a
  palace, see `tadidy-create'.
- \\[tadidy-next-day] and \\[tadidy-previous-day] take the player to the start of the next and the
  previous day.  \\[tadidy-today] goes to today, \\[tadidy-goto-date] reads a date in
  the date panel (see `tadidy--read-date'): quick dates, a calendar of
  the month and a field.  A far
  day starts the road again at that day.  \\[tadidy-refresh] reads the days again.
- \\[rary-toggle-appearance] and the sun and moon button of the bar of rary switch the light
  and the dark look.  The dark look is the night: its sky, its ground,
  the -dark images of the items, the HUD and the month view.  In the
  appearance `auto', the Emacs theme gives the look.  See
  `tadidy--appearance-changed'.
- \\`+' and \\`-' zoom in and out around the player, by steps of 1.15, from
  0.5 to 2.5 times the start zoom; \\`0' goes back to the start zoom.  The
  wheel (with or without Control) zooms around the pointer.  The camera
  keeps the zoom.  One more step out from the lowest zoom shows the week.
- \\[tadidy-week] shows the week: the camera goes back to show the 7 days from
  Monday to Sunday, each with its main images and a gauge.  See
  `tadidy-week-mode'.  \\[tadidy-week], \\`+', the wheel up or \\`RET' go back to
  the game on the selected day.
- \\[tadidy-month-open-from-road] shows the month of the day, see `tadidy-month'.
- \\[tadidy-agenda] shows the Org agenda of the day beside the game, \\[tadidy-outline] the
  headings of the agenda files, \\[tadidy-help] shows the panel of the keys with
  the keys of Org.
- \\[tadidy-ritual] shows the ritual of the moment: before `tadidy-evening-hour',
  the morning panel « Votre journée » (the load of the day, the late
  tasks and the tasks to plan), then a flight of the camera over the
  day (`tadidy-review'); after it, the open entries of the day one by
  one (tomorrow, other date, drop or keep), then the day is closed.
  The first \\[tadidy] of the day shows the morning panel, see
  `tadidy-morning-ritual'.
- \\[tadidy-sweep] moves all the late tasks to today or to tomorrow, in one undo
  step.
- \\[tadidy-search] searches the entries of all the agenda files by title or tag,
  in a panel: see `tadidy-search'.
- \\[tadidy-quests] shows the worlds, their progress and their next step:
  see `tadidy-quests'.
- \\[tadidy-names] shows or hides the titles of all the items.  On a pgtk Emacs,
  the titles also show while Alt is held down.
- While a panel shows, its keys work and the player does not move.
- The keys of the Org commands work too, as \`C-c C-t' for \[tadidy-done],
  except the keys that Tadidy takes: see `tadidy--org-commands' and
  `tadidy--org-keys-set'.

Toolbar: at the top right, a button for each command.  The tip of a
button gives its key and the Org command that it teaches.  The ring
\"6/11\" gives the done entries of the day; a click flies the camera over
the day.  The button of the review shows the ritual of the moment.

World:
- Each entry has an image: see `tadidy-asset-for'.  The property
  TADIDY_IMAGE (an SVG or PNG file) or TADIDY_ASSET (the name of an
  asset) of the entry wins over the rules.  A habit gets the
  image of its title (`tadidy-habit-assets'), an entry without TODO
  keyword and without time is a reminder panel.
- The property TADIDY_SCALE (0.5 to 3) gives the size of an item.  The
  property TADIDY_MARK (star, important, heart, fire) gives it a mark:
  an icon above it, a halo and a turning ring on the ground, a label
  in the color of the mark, and a size a little larger.  A mark also
  puts the entry first in the week and the month views.
- A done entry is a victory: a larger image with a gold glow and
  sparkles.  At \\[tadidy-done], confetti fall and the player hops; see
  `tadidy-sound'.  The open entries of a past day are faded.
- The item near the player reacts (a wave, a ring, a growl) and shows
  a bubble: its title and time, the time of the close, or the text of
  a reminder.
- Birds and butterflies come from time to time.  They move only while
  the game is visible, the frame has the focus, and a key came in the
  last 60 seconds.
- The items are animated (a fountain, a flag, a plant, smoke), on the
  clock of rary: at most 12 images per second at rest, none without
  the focus.  The item under the pointer grows a little and gets a
  gold glow.  The current item hops when the player arrives.
- An entry with an end (or an effort) has a thin band below the
  ground, from its start to its end: slate for an appointment, gold
  for a priority A or a heavy task, cream for the others, pale when
  done.  The bands of two open entries that overlap are red: the
  pointer on a red band tells the conflict in the echo area.
- After 19:30 and before 6:30 it is the night: a dark blue sky, stars,
  lit windows, and a moon for the time of now.
- When the last entry of a day (2 entries with a keyword at least) is
  done, the day is accomplished: fireworks and a banner, then a gold
  sky, a gold star below the date, and a crown in the week and the
  month views.  A day that the evening ritual closed, and that is not
  accomplished, has a moon below its date.
- Below the date, the weather of the load of the day: sun, cloud or
  storm, as in the month view (see `tadidy-month-free-hours').  The
  pointer on it gives the load in the echo area.
- The open tasks without a date are small clouds high in the sky, above
  the day at the center of the view: 8 at most, then a cloud \"+N\"
  that lists them all.  They are not platforms.
- `tadidy-reminder-minutes' before an entry with a time, a toast
  reminds it, with the button « Y aller », and its item reacts.

Rooms (see `tadidy--places'): a place is a view of Org under the road.
- Each day has a manhole on the ground, after the pen of the habits.
  \\[tadidy-down] on it goes down to the sewer: a vault of bricks, water,
  lamps and drops.  The sewer has a door for each Org file of
  `tadidy-rooms-directory', and the door « Nouvelle salle… » that
  makes one.  Its door opens the room.
- The right click on the ground gives the tiles Palais and Quartier
  (the panel « Créer » with that tile makes a room file, see
  `tadidy--create-panel') and Souterrain (the manhole of the day).
  The switch « Salle secrète » of a new room gives it a crack in the
  wall of the sewer.
  Créer also puts an entry on the day, at the time of the click, that
  opens the room.  Then it enters the new room at once.
- The right click on an entry gives the tile Salle: the panel « Salle
  de l'entrée » gives it a workshop (a first subtask), a new palace or
  district, or a room that exists (the property TADIDY_ROOM), and the
  switch « Passage secret » (TADIDY_SECRET).  See `tadidy--entry-room-panel'.
- An entry with subheadings or check boxes has a small sign under the
  pointer.  \\[tadidy-down] near it (or Entrer in its bubble or its menu)
  opens its workshop: a tower with a floor for each subheading, from
  the bottom up in the order of the file, and the check boxes on the
  workbench.  \\[tadidy-done] marks a floor as done or toggles a box, \\[rary-activate] opens
  its sheet, \\[tadidy-delete] deletes it, \\[tadidy-capture] makes a subtask.  Drag a floor
  above or below another floor to move its subtask.  The tower gets
  its roof when all is done.
- An entry with the property TADIDY_ROOM has a door beside it:
  \\[tadidy-up] near it opens its room.
- A memory palace (#+TADIDY_ROOM: palace) has a room for each heading
  of level 1, and an object for each heading of level 2.  An object is
  an image in the room: a drawing of Tadidy (TADIDY_ASSET) or an image
  of the user (TADIDY_IMAGE).  Drag an object to move it: its place
  goes in the properties TADIDY_X and TADIDY_Y.  The drawing gives the
  place: a bed, a sofa or a pedestal stands on the floor, a window on
  the wall at its height, a lantern hangs on a chain.  Another object
  (a vase, a lamp, an image of the user) stands on the floor or on a
  surface near it; near the ceiling, it hangs on a chain; else, it
  hangs on the wall on a nail.  The top of a bed, of a table or of a
  pedestal is a surface: an object just above it stands on it, and
  the player walks on it.  An object without TADIDY_X stands on the
  floor.  \\[tadidy-ritual] is the review, \\[tadidy-walk] the free walk, \\[tadidy-capture] makes an
  object at the place of the player, a double click on the background
  makes one at the point.  The panel of an object gives its title,
  its note (the first line of its body), its drawing (the drawings of
  the category of the tile bar, the images of the library, an image
  of the user) and its size; the tile Modifier of its menu shows it
  again.  An image file dropped from a file manager makes an object
  at the pointer.
  Each room has its decor, the property TADIDY_DECOR of its heading:
  a house (lin, sauge, brume, faience), vide with the color of
  TADIDY_COLOR, jardin, marble (marbre, jade, rose, ardoise),
  bibliotheque, grotte, or image with the file of TADIDY_BACKGROUND
  on the wall.  Without it, the room is a house, and the color of its
  wall changes from one room to the next.  The
  right button on the background (the tile Décor) or on the
  sign of a room shows the panel of its decor.  With the tile Vide,
  the panel shows the line « Couleur »: Auto or a swatch.  The sign gives the
  number of objects and of memories of the room.
  The tile Pièce of the menu of the background shows the room
  templates: Chambre, Salon, Cuisine, Salle de bain, Bureau, Jardin,
  Entrée, or an empty room.  The new room is a copy of the template,
  with its objects, at the end of the palace.  The tile Modèle saves
  the room of the player, without its memories, in
  `tadidy-room-templates-directory': it shows in the panel at once, and
  replaces a template of the package with the same name.  A new
  palace has the room Entrée of its template.
  The path goes through the landmarks: the objects with a memory, in
  the order of the file.  Each landmark has its number, and a red
  thread goes from each one to the next one.  An object without a
  memory has no number.  \\[tadidy-thread] (« Fil rouge ») shows or hides them.
  \\[tadidy-build] is the mode Construire: a click on a tile of the bar at the
  bottom, then a click in a room puts the object of the tile there,
  with no panel.  The first tile is the category: a click on it
  chooses another one (Chambre, Salon, Cuisine, Salle de bain, Bureau,
  Jardin, Entrée, Palais, Mes images).  The category Palais ends with
  « Colonne »: a column is an object as the others.  A room made from
  a template shows the category of its template first.  « Importer une image… »
  reads an image file, keeps a copy in the library and arms its tile:
  the next click puts it as an object.  « Fond de la pièce… » puts an
  image on the whole wall of the room of the player; on a room with
  an image, it can remove it.  In the mode, the grip on the right
  wall of each room changes its width (TADIDY_WIDTH) at the release;
  The tile Agrandir of the menu of the background adds the width
  of the view.  \\[tadidy-escape] disarms the tile, then ends the mode.
  The tile Ordre of the menu of the background gives the next
  number to each object of the clicks; \\`RET' writes the order.
  A memory is the first subheading of an object: what to keep in mind,
  with an image (TADIDY_IMAGE) on a card on the object and a note
  (the first line of its body).  The number of a landmark has a dot,
  and its popover gives the memory.  A double click on an object, or
  \\[rary-activate], shows the panel « Souvenir »; an image file dropped on an
  object is the image of its memory.  The menu of the background has
  Remplir (the subheadings or the list of an Org entry become the
  memories of the objects, in the order of the file) and Vider.
  \\[tadidy-ritual] (« Réviser ») goes along the path, from memory to memory: a
  card turned over hides each memory.  \\<tadidy--revise-map>\\[tadidy-revise-show] or a click on the
  card shows it, then \\[tadidy-revise-knew] (« Je savais ») or \\[tadidy-revise-again] (« À revoir ») goes on;
  \\[tadidy-revise-stop] stops and writes nothing.  The end of a full review writes the
  next review in the entry of the palace on the agenda (TADIDY_ROOM):
  in 1, 3, 7, 14, 30 or 60 days, further after each review without a
  mistake (TADIDY_STEP), nearer after a mistake.  Without such an
  entry, the review makes it.  \\<tadidy-mode-map>\\[tadidy-walk] (« Promenade libre ») shows
  all and writes nothing.  On the day, the entry of a palace is its
  door, with the badge of the clock when the review is due.
- Ranger (right click on a day, or the button « Ranger la journée
  dans le palais » of the morning ritual) puts the entries of the day on the
  objects of the palace of the day, in the order of their time:
  « 09:30 Appeler Rado ».  The done entries and the entry of the
  palace do not count, and the entries do not change.  Then the free
  walk starts in the palace.  The first use asks for the palace
  (panel « Palais du jour »), or set `tadidy-day-palace'.  In a
  palace, the tile « Du jour » of the right click menu changes it.
- A project district (#+TADIDY_ROOM: district) has a house for each
  entry with a TODO keyword, in a block for each keyword.  Drag a
  house to another block to change its state.
- \\[tadidy-escape], or \\[tadidy-up] on the exit, goes back to the place of before, at
  the same place.  The exit of a palace is a door; the exit of the
  other places is a ladder.  The title is a breadcrumb: a click on a
  title goes back to that place.  With `rary-run-transition', an iris
  closes on the door and opens on the new place.

Mouse:
- Click an item: the player goes to it.  Double click an item to open
  its sheet.
- Drag an item and release it to reschedule its entry: the x of the
  sprite gives the day and the time, at any height (the ground, a
  platform, the sky).  An entry without time gets one; the duration
  stays.  A press on a badge, a sparkle, a mark, the glow, the popover
  or the cloud of the item drags it too.  A habit dropped in the
  hours gets a time and goes on the road; a habit dropped in the pen
  loses its time.  \\`<escape>' during the drag, or a release of
  another entry in the pen, changes nothing.  The tile « Sans heure »
  of the menu removes the time.
- Double click the ground to show the creation panel at that time, the
  sky or a cloud for an entry without time: see `tadidy--add-panel'.
- Point at an item to see its popover: the full title, the time, the
  place, and the buttons done, reschedule, open (the sheet) and delete.
- The right button (and \\`<menu>') shows the menu panel of the item or of
  the day: see `tadidy-context-menu'.  The actions are tiles.  On the
  background, the tile Tâche shows the creation panel at the time of
  the point: the title, the kind (task, appointment, call, habit,
  image of the user...) and the time, then `org-capture' makes the
  entry.  On an item, the actions are open (the sheet), done,
  reschedule, remove the time,
  change the image (the sheet, on its drawings: TADIDY_ASSET or
  TADIDY_IMAGE), delete (`org-cut-subtree') and archive
  (`org-archive-subtree-default'); the chips \"Taille\" and \"Marquer\"
  set TADIDY_SCALE and TADIDY_MARK.  The images of
  `tadidy-image-library' are in the creation panel and in the sheet;
  `tadidy-images' shows the panel of the library.
  In the week view, the tile Tâche shows the creation panel without
  time.
- Point at an item or select it: a handle shows at its top right
  corner.  Drag it to change the size of the item; the release writes
  the property TADIDY_SCALE.
- Drag the right end of a duration band to change the end of its
  entry: the minutes round to 5, \\`<escape>' changes nothing.  See
  `tadidy--band-drag'.
- In the week view and in the month view, drag an image to another day:
  its entry gets that day and keeps its time.
- Drag a cloud of the sky to the road: its task gets a SCHEDULED on
  that day at that time; to the zone of the clouds of the day, a
  SCHEDULED without a time.  Drag an entry up into the sky: it loses
  its SCHEDULED and its DEADLINE.  An appointment (an active timestamp)
  stays.

The edit commands of rary do nothing here.

\\{tadidy-mode-map}"
  (setq-local rary-inhibit-undo t)
  (setq-local rary-theme-function #'tadidy--theme)
  (rary-refresh-theme)
  (tadidy--appearance-follow)
  (tadidy--org-keys-set tadidy--org-commands tadidy-mode-map)
  (setq tadidy--nodes (make-hash-table :test #'equal)
        tadidy--greeted (make-hash-table :test #'equal))
  ;; Without the global functions of rary-text: its node editor and its
  ;; menu items are for cards, not for the sprites.  The menu of the
  ;; game is a panel: see `tadidy-context-menu'.
  (setq-local rary-node-activate-functions (list #'tadidy--activate))
  (setq-local rary-context-menu-functions nil)
  ;; The bubble of an item has its buttons: no action bar of rary-actions.
  (defvar rary-action-bar)
  (setq-local rary-action-bar nil)
  (add-hook 'rary-selection-changed-hook #'tadidy--selection-changed nil t)
  (add-hook 'rary-hover-functions #'tadidy--hover nil t)
  (add-hook 'rary-popover-functions #'tadidy--popover-click nil t)
  (add-hook 'rary-panel--mode-hook #'tadidy--panel-mode nil t)
  (add-hook 'rary-toolbar-functions #'tadidy--toolbar-click nil t)
  (add-hook 'rary-drop-functions #'tadidy--drop nil t)
  (add-hook 'rary-change-functions #'tadidy--moved nil t)
  (add-hook 'rary-view-changed-hook #'tadidy--view-moved nil t)
  (add-hook 'rary-view-changed-hook #'tadidy--near-update nil t)
  (add-hook 'rary-pointer-move-functions #'tadidy--weather-hover nil t)
  (add-hook 'rary-pointer-move-functions #'tadidy--crumb-hover nil t)
  (add-hook 'rary-pointer-move-functions #'tadidy--tile-hover nil t)
  (add-hook 'window-size-change-functions #'tadidy--resized nil t)
  ;; A drop gives the time of the pointer: no snap to the other nodes.
  (setq-local rary-snap nil)
  (add-hook 'post-command-hook #'tadidy--raise-player nil t)
  (add-hook 'kill-buffer-hook #'tadidy--unwatch nil t)
  (add-hook 'kill-buffer-hook #'tadidy--stop-keys nil t)
  (tadidy--track t)
  (add-function :after after-focus-change-function #'tadidy--focus-changed)
  (add-hook 'post-command-hook #'tadidy--life-input nil t)
  (add-hook 'window-buffer-change-functions #'tadidy--life-shown nil t))

(defun tadidy--stop-keys ()
  "Stop the key tracking, the focus function, the ambient life, the
timers of the road and the delay of the garbage collection.  This is
in `kill-buffer-hook' of the game buffer."
  (tadidy--cancel-timers)
  (tadidy--hold-gc nil)
  (tadidy--track nil)
  (remove-function after-focus-change-function #'tadidy--focus-changed))

(defun tadidy--board ()
  "Show the game buffer in the selected window, in `tadidy-mode', and return it.
Signal an error without a graphic frame."
  (when (and tadidy--need-graphic (not (display-graphic-p)))
    (user-error "Tadidy demande un cadre graphique. Ici, utilisez l'agenda : %s"
                (substitute-command-keys "\\[org-agenda]")))
  (let ((buf (get-buffer-create tadidy--buffer)))
    (with-current-buffer buf
      (unless (derived-mode-p 'tadidy-mode)
        (tadidy-mode)))
    (pop-to-buffer-same-window buf)
    buf))

;;;###autoload
(defun tadidy (&optional date ritual)
  "Show the Org agenda of DATE as a platform game.
DATE is (MONTH DAY YEAR).  The default is today.  Return the buffer.
Without a file to read, show the welcome panel: see `tadidy--welcome'.
At the first start, show the guided tour: see `tadidy-tour'.  Else
RITUAL non-nil (the interactive call) shows the morning ritual at the
first call of the day, see `tadidy-morning-ritual'."
  (interactive (list nil t))
  (let ((buf (tadidy--board)))
    (with-current-buffer buf
      (tadidy-goto (or date (calendar-current-date)))
      (if (tadidy--files)
          (progn (tadidy--tour-maybe)
                 (when (and ritual (not tadidy--tour) (not (rary-panel)))
                   (tadidy--morning-auto)))
        (tadidy--welcome)))
    buf))

(defun tadidy--tour-maybe ()
  "Show the guided tour when it never ended, out of the batch mode.
See `tadidy-tour-done'."
  (when (and (not tadidy-tour-done) (not noninteractive) (not tadidy--tour))
    (tadidy-tour)))

(provide 'tadidy)
;;; tadidy.el ends here
