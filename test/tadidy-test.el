;;; tadidy-test.el --- Tests for tadidy  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests on test/fixture.org only.  Run with "make test".

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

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
  (should (equal '(("Jeudi 8 octobre" 0.5 18 "center" 22 nil))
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
            (should-not (tadidy-asset-file 'unknown))))
      (delete-directory dir t))))

(provide 'tadidy-test)
;;; tadidy-test.el ends here
