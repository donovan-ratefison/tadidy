;;; tadidy-edit-test.el --- Tests of delete, archive, zoom, size, marks and tips  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the delete and the archive of an entry, of the zoom of
;; the game, of the property TADIDY_SCALE and its handle, of the
;; property TADIDY_MARK, of the tips of the popover and of the view on
;; whole device pixels.  Run with "make test", after the other test
;; files: the tests use their macros on the fixture.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)
(require 'tadidy-month)

(defmacro tadidy-edit-test--window (&rest body)
  "Run BODY with a game window of 1600 x 900 pixels."
  (declare (indent 0))
  `(cl-letf (((symbol-function 'window-body-width) (lambda (&rest _) 1600))
             ((symbol-function 'window-body-height) (lambda (&rest _) 900)))
     ,@body))

(defun tadidy-edit-test--messages ()
  "Return the text of the messages buffer."
  (with-current-buffer (messages-buffer) (buffer-string)))

(defun tadidy-edit-test--select (title)
  "Select the item with TITLE and return its node ID."
  (let ((id (tadidy-test--node-of title))
        (tadidy--quiet t))
    (rary-select (list id))
    id))

(defun tadidy-edit-test--aligned-p (view scale)
  "Return non-nil when VIEW (X Y ZOOM) is on whole device pixels at SCALE."
  (pcase-let ((`(,x ,y ,z) view))
    (cl-flet ((whole (v) (< (abs (- (* v z scale) (round (* v z scale)))) 1e-6)))
      (and (whole x) (whole y)))))

;;;; Reschedule

(ert-deftest tadidy-edit-test-reschedule-stamp ()
  ;; An appointment with a plain active timestamp gets a new date in its
  ;; timestamp, and no SCHEDULED: it shows once.
  (tadidy-test--with-game
    (let ((inhibit-message t))
      (cl-letf (((symbol-function 'org-read-date)
                 (lambda (&rest _) (encode-time (list 0 0 0 12 10 2026)))))
        (tadidy--reschedule (tadidy-test--node-of "Déjeuner")))
      (let ((text (tadidy-test--read file)))
        (should (string-match-p "\\* Déjeuner\n<2026-10-12 [^ >]+ 13:00>\n" text))
        (should-not (string-match-p "\\* Déjeuner\nSCHEDULED" text)))
      (should-not (tadidy-test--node-of "Déjeuner")))))

;;;; Delete and archive

(ert-deftest tadidy-edit-test-delete ()
  (tadidy-test--with-game
    (let* ((inhibit-message t)
           (id (tadidy-test--node-of "Lire RFC"))
           (prompt nil)
           (rebuilt nil)
           (rebuild (symbol-function 'tadidy--rebuild-day)))
      ;; No: nothing changes.
      (cl-letf (((symbol-function 'y-or-n-p) (lambda (p) (setq prompt p) nil)))
        (tadidy--delete id))
      (should (equal "Supprimer « Lire RFC » de vos fichiers Org ? " prompt))
      (should (string-search "* TODO Lire RFC" (tadidy-test--read file)))
      (should (equal id (tadidy-test--node-of "Lire RFC")))
      ;; Yes: org-cut-subtree, the text in the kill ring, the file saved,
      ;; only the day of the entry draws again.
      (cl-letf (((symbol-function 'y-or-n-p) #'always)
                ((symbol-function 'tadidy--rebuild-day)
                 (lambda (k entries) (push k rebuilt) (funcall rebuild k entries))))
        (tadidy--delete id))
      (should-not (string-search "Lire RFC" (tadidy-test--read file)))
      (should (string-prefix-p "* TODO Lire RFC" (car kill-ring)))
      (should-not (tadidy-test--node-of "Lire RFC"))
      (should (equal '(0) rebuilt))
      (tadidy-test--check-ids)
      (should (string-search "Supprimé (C-y dans Org pour le remettre). Dans Org : C-c C-x C-w"
                             (tadidy-edit-test--messages)))
      ;; The copy of the node goes at once without animation.
      (should-not (seq-some (lambda (n) (string-prefix-p "gone-" (rary-node-id n))) (rary-nodes)))
      ;; Without the question.
      (let ((tadidy-confirm-delete nil))
        (cl-letf (((symbol-function 'y-or-n-p) (lambda (&rest _) (error "No question"))))
          (tadidy--delete (tadidy-test--node-of "Envoyer devis client"))))
      (should-not (string-search "Envoyer devis client" (tadidy-test--read file)))
      ;; A habit: the question tells that the repeat goes too.
      (cl-letf (((symbol-function 'y-or-n-p) (lambda (p) (setq prompt p) nil)))
        (tadidy--delete (tadidy-test--node-of "Sport")))
      (should (equal "Supprimer l'habitude « Sport » et toute sa répétition de vos fichiers Org ? "
                     prompt))
      (should (string-search "* TODO Sport" (tadidy-test--read file))))))

(ert-deftest tadidy-edit-test-delete-repeat ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (prompt nil))
      (with-current-buffer (find-buffer-visiting file)
        (goto-char (point-max))
        (insert "\n* Cours de yoga\n<2026-10-08 Thu 18:00 +1w>\n")
        (save-buffer))
      (tadidy--build)
      (cl-letf (((symbol-function 'y-or-n-p) (lambda (p) (setq prompt p) nil)))
        (tadidy--delete (tadidy-test--node-of "Cours de yoga")))
      (should (equal "Supprimer « Cours de yoga » et toute sa répétition de vos fichiers Org ? "
                     prompt)))))

(ert-deftest tadidy-edit-test-vanish ()
  (tadidy-test--with-game
    (let ((id (tadidy-test--node-of "Lire RFC")))
      (tadidy-test--with-clock
        (let ((w (rary-node-w (rary-node id))))
          (tadidy--vanish id)
          (let ((gone (seq-find (lambda (n) (string-prefix-p "gone-" (rary-node-id n))) (rary-nodes))))
            (should gone)
            (should tadidy--dust)
            (tadidy-life-test--run-anims 0.1)
            (should (< (rary-node-w (rary-node (rary-node-id gone))) w))
            (tadidy-life-test--run-anims 0.3)
            (should-not (rary-node (rary-node-id gone)))))))))

(ert-deftest tadidy-edit-test-delete-keys ()
  (tadidy-test--with-game
    (let ((inhibit-message t))
      (tadidy--go (tadidy-test--node-of "Lire RFC"))
      (cl-letf (((symbol-function 'y-or-n-p) #'always))
        (execute-kbd-macro (kbd "<deletechar>")))
      (should-not (string-search "Lire RFC" (tadidy-test--read file)))
      (tadidy--go (tadidy-test--node-of "Envoyer devis client"))
      (cl-letf (((symbol-function 'y-or-n-p) #'always))
        (execute-kbd-macro (kbd "DEL")))
      (should-not (string-search "Envoyer devis client" (tadidy-test--read file)))
      ;; The popover button and the menu.
      (cl-letf (((symbol-function 'y-or-n-p) #'always))
        (run-hook-with-args 'rary-popover-functions (tadidy-test--node-of "Déjeuner") 'delete))
      (should-not (string-search "Déjeuner" (tadidy-test--read file)))
      (let ((menu (rary-context-menu (list 'node (tadidy-test--node-of "Rapport") 'body) 0 0)))
        (cl-letf (((symbol-function 'y-or-n-p) #'always))
          (tadidy-add-test--choose menu 'delete)))
      (should-not (string-search "Rapport" (tadidy-test--read file)))
      ;; The week view has no delete.
      (tadidy-week)
      (should (eq 'tadidy-week-ignore (key-binding (kbd "<delete>")))))))

(ert-deftest tadidy-edit-test-archive ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (archive (concat file "_archive")))
      (unwind-protect
          (progn
            (tadidy-add-test--choose
             (rary-context-menu (list 'node (tadidy-test--node-of "Lire RFC") 'body) 0 0) 'archive)
            (should-not (string-search "Lire RFC" (tadidy-test--read file)))
            (should-not (tadidy-test--node-of "Lire RFC"))
            (should (string-search "* TODO Lire RFC"
                                   (with-current-buffer (find-file-noselect archive) (buffer-string))))
            (should (string-search "Archivé. Dans Org : C-c C-x C-a" (tadidy-edit-test--messages))))
        (when-let* ((buf (find-buffer-visiting archive)))
          (with-current-buffer buf (set-buffer-modified-p nil))
          (kill-buffer buf))))))

;;;; Zoom

(ert-deftest tadidy-edit-test-zoom ()
  (tadidy-test--with-game
    (tadidy-edit-test--window
      (let* ((inhibit-message t)
             (base (tadidy--game-zoom))
             (zoom (lambda () (nth 2 (rary-view))))
             (near (lambda (a b) (< (abs (- a b)) 1e-9))))
        (tadidy--start-view 0)
        (should (funcall near base (funcall zoom)))
        ;; + and =: one step of 1.15, the view goes to the player.
        (execute-kbd-macro "+")
        (should (funcall near (* base 1.15) (funcall zoom)))
        (should (equal (apply #'tadidy--align (tadidy--camera-target (funcall zoom))) (rary-view)))
        (execute-kbd-macro "=")
        (should (funcall near (* base 1.15 1.15) (funcall zoom)))
        ;; The highest zoom.
        (dotimes (_ 10) (execute-kbd-macro "+"))
        (should (= 2.5 tadidy--zoom-factor))
        (should (funcall near (* base 2.5) (funcall zoom)))
        ;; 0: the start zoom.
        (execute-kbd-macro "0")
        (should (= 1.0 tadidy--zoom-factor))
        (should (funcall near base (funcall zoom)))
        ;; The lowest zoom, then one more step: the week view.
        (dotimes (_ 5) (execute-kbd-macro "-"))
        (should (= 0.5 tadidy--zoom-factor))
        (should (funcall near (* base 0.5) (funcall zoom)))
        (should-not tadidy--week)
        (execute-kbd-macro "-")
        (should (eq 'open tadidy--week))
        ;; + in the week view: back to the game, at the zoom of the user.
        (execute-kbd-macro "+")
        (should-not tadidy--week)
        (should (funcall near (* base 0.5) (funcall zoom)))
        ;; The camera keeps the zoom when the player moves, and on the next day.
        (tadidy-test--walk-to 2500)
        (tadidy--camera)
        (should (funcall near (* base 0.5) (funcall zoom)))
        (tadidy-next-day)
        (should (funcall near (* base 0.5) (funcall zoom)))
        (execute-kbd-macro "0")
        ;; The wheel zooms around the pointer, with or without Control.
        (should (eq 'tadidy-wheel (key-binding (kbd "C-<wheel-up>"))))
        (should (eq 'tadidy-wheel (key-binding (kbd "<wheel-down>"))))
        (cl-letf (((symbol-function 'rary--event-xy) (lambda (_) '(400 . 300))))
          (let ((before (rary-pixel-to-world 400 300)))
            (tadidy-wheel (list 'wheel-up nil))
            (should (funcall near (* base 1.15) (funcall zoom)))
            (let ((after (rary-pixel-to-world 400 300)))
              (should (< (abs (- (car after) (car before))) 2))
              (should (< (abs (- (cdr after) (cdr before))) 2)))
            (tadidy-wheel (list 'C-wheel-down nil))
            (should (funcall near base (funcall zoom)))
            ;; The last step out of the wheel shows the week, the wheel up comes back.
            (setq tadidy--zoom-factor 0.5)
            (tadidy-wheel (list 'wheel-down nil))
            (should (eq 'open tadidy--week))
            (tadidy-wheel (list 'wheel-down nil))
            (should (eq 'open tadidy--week))
            (tadidy-wheel (list 'wheel-up nil))
            (should-not tadidy--week)))))))

;;;; View on whole pixels

(ert-deftest tadidy-edit-test-pixel-view ()
  (tadidy-test--with-game
    (tadidy-edit-test--window
      (cl-letf (((symbol-function 'frame-scale-factor) (lambda (&rest _) 1.5)))
        (tadidy--set-view 123.456 -789.123 0.7)
        (should (tadidy-edit-test--aligned-p (rary-view) 1.5))
        (should (equal '(123.456 -789.123 0.7) tadidy--cam))
        (should (equal tadidy--cam (tadidy--cam-view)))
        ;; The camera follows the player: each view that rary gets is on
        ;; whole pixels, the camera keeps its exact values.
        (tadidy--start-view 0)
        (let ((exact nil))
          (dotimes (i 40)
            (tadidy-test--walk-to (+ 300 (* 7.3 i)))
            (tadidy--camera (/ 1.0 60))
            (should (tadidy-edit-test--aligned-p (rary-view) 1.5))
            (unless (equal (rary-view) tadidy--cam)
              (setq exact t)))
          (should exact))
        ;; A pan of rary: the camera starts again from the view of rary.
        (rary-set-view 10.3 -500.7 0.7)
        (should (equal (rary-view) (tadidy--cam-view)))
        ;; A glide: each frame is on whole pixels.
        (tadidy-test--with-clock
          (tadidy--glide 77.77 -333.33 0.9 0.15)
          (should tadidy--gliding)
          (dotimes (_ 12)
            (tadidy-life-test--run-anims (/ 1.0 60))
            (should (tadidy-edit-test--aligned-p (rary-view) 1.5)))
          (should-not tadidy--gliding)
          (should (equal '(77.77 -333.33 0.9) tadidy--cam)))))))

(ert-deftest tadidy-edit-test-screen-text ()
  ;; The rary of today: labels and captions keep their size on the screen.
  (tadidy-test--with-game
    (let ((inhibit-message t))
      (should tadidy--screen-text)
      (should (eq t (plist-get rary--image-label-style :screen)))
      (should (= 12 (plist-get rary--image-label-style :size)))
      (should (equal '(:screen t) rary--caption-style))
      (should (string-search "size=\"10pt\"" (rary-node-text (rary-node "d0:h9"))))
      ;; The labels of the week view follow the zoom.
      (tadidy-week)
      (should (equal '(:screen nil) rary--caption-style))
      (tadidy-week)
      (should (equal '(:screen t) rary--caption-style))))
  ;; An older rary: no caption style, and an error for the key :screen.
  ;; The labels and the hours follow the zoom.
  (let ((style (symbol-function 'rary-set-image-label-style)))
    (cl-letf (((symbol-function 'rary-set-caption-style) nil)
              ((symbol-function 'rary-set-image-label-style)
               (lambda (&rest plist)
                 (when (plist-member plist :screen)
                   (error "Bad image label style :screen"))
                 (apply style plist))))
      (tadidy-test--with-game
        (should-not tadidy--screen-text)
        (should (= 13 (plist-get rary--image-label-style :size)))
        (should-not (plist-member rary--image-label-style :screen))
        (should (string-search "size=\"8pt\"" (rary-node-text (rary-node "d0:h9"))))))))

;;;; Size

(ert-deftest tadidy-edit-test-scale-read ()
  (should (= 1.4 (tadidy--parse-scale "1,4")))
  (should (= 1.4 (tadidy--parse-scale " 1.4 ")))
  (should (= 1.45 (tadidy--parse-scale "1.43")))
  (should (= 3.0 (tadidy--parse-scale "9")))
  (should (= 0.5 (tadidy--parse-scale "0.1")))
  (dolist (text '(nil "" "abc" "1" "1.0" "-2"))
    (should-not (tadidy--parse-scale text)))
  ;; The layout: the size factor, the feet and the center stay.
  (let* ((entries (tadidy-test--entries))
         (set (lambda (title scale)
                (setq entries (mapcar (lambda (e) (if (equal title (plist-get e :title))
                                                      (append (list :scale scale) e)
                                                    e))
                                      entries))))
         (base (plist-get (tadidy-layout entries) :items)))
    (funcall set "Déjeuner" 2.0)
    (funcall set "MEETING with Zoé" 2.0)
    (funcall set "Lire RFC" 3.0)
    (funcall set "Envoyer devis client" 3.0)
    (setq entries (append entries (list (list :title "Lecture" :habit t :scale 3.0))))
    (pcase-let* ((layout (tadidy-layout entries))
                 (items (plist-get layout :items))
                 (lunch0 (tadidy-test--find "Déjeuner" base))
                 (lunch (tadidy-test--find "Déjeuner" items))
                 (zoe (tadidy-test--find "MEETING with Zoé" items))
                 (`(,_ ,_ ,pw) (car (plist-get layout :platforms))))
      (should (= (* 2 (plist-get lunch0 :w)) (plist-get lunch :w)))
      (should (= 0 (+ (plist-get lunch :y) (plist-get lunch :h))))
      (should (< (abs (- (+ (plist-get lunch :x) (/ (plist-get lunch :w) 2.0))
                         (+ (plist-get lunch0 :x) (/ (plist-get lunch0 :w) 2.0))))
                 1))
      ;; The platform has room for the player beside the large entry.
      (should (>= pw (+ (plist-get zoe :w) (* 2 tadidy--room))))
      ;; Two large routines do not overlap.
      (let ((a (tadidy-test--find "Sport" items))
            (b (tadidy-test--find "Lecture" items)))
        (should (<= (+ (plist-get a :x) (plist-get a :w)) (plist-get b :x))))
      ;; Two large clouds: out of the timed entries and of each other.
      (let ((floats (seq-filter (lambda (it) (plist-get it :floating)) items)))
        (should (= 2 (length floats)))
        (pcase-let ((`(,f ,g) floats))
          (should (or (<= (+ (plist-get f :x) (plist-get f :w) tadidy--room) (- (plist-get g :x) tadidy--room))
                      (<= (+ (plist-get g :x) (plist-get g :w) tadidy--room) (- (plist-get f :x) tadidy--room))))))))
  ;; The property is read with the other properties.
  (tadidy-test--with-game
    (with-current-buffer (find-buffer-visiting file)
      (goto-char (point-min))
      (search-forward "* TODO Lire RFC")
      (org-entry-put nil "TADIDY_SCALE" "1,4")
      (save-buffer))
    (tadidy--build)
    (let ((it (tadidy--item (tadidy-test--node-of "Lire RFC"))))
      (should (= 1.4 (plist-get it :scale)))
      (should (= (round (* 1.4 40)) (plist-get it :w))))))

(ert-deftest tadidy-edit-test-scale-verbs ()
  (tadidy-test--with-game
    (let ((inhibit-message t)
          (scale (lambda () (plist-get (tadidy--item (tadidy-test--node-of "Déjeuner")) :scale))))
      (tadidy-edit-test--select "Déjeuner")
      (execute-kbd-macro ">")
      (should (string-search ":TADIDY_SCALE: 1.1" (tadidy-test--read file)))
      (should (= 1.1 (funcall scale)))
      ;; The selection stays: the keys go on.
      (execute-kbd-macro "<")
      (execute-kbd-macro "<")
      (should (= 0.9 (funcall scale)))
      (should (string-search "Taille 0,9. Dans Org : propriété TADIDY_SCALE (C-c C-x p)"
                             (tadidy-edit-test--messages)))
      ;; The menu.
      (let* ((menu (lambda () (rary-context-menu (list 'node (tadidy-test--node-of "Déjeuner") 'body) 0 0)))
             (size (tadidy-add-test--sub (funcall menu) 'size)))
        (should (equal '("Petit (0,7)" "Normal (1)" "Grand (1,4)" "Très grand (2)" "--" "Réinitialiser")
                       (tadidy-add-test--names size)))
        (tadidy-add-test--choose (funcall menu) 'size (intern "Grand (1,4)"))
        (should (= 1.4 (funcall scale)))
        (should (equal '(:radio . t)
                       (plist-get (nthcdr 3 (alist-get (intern "Grand (1,4)") (cdr (tadidy-add-test--sub (funcall menu) 'size))))
                                  :button)))
        (tadidy-add-test--choose (funcall menu) 'size 'reset)
        (should-not (funcall scale))
        (should-not (string-search "TADIDY_SCALE" (tadidy-test--read file)))
        (should-not (plist-get (nthcdr 3 (alist-get 'reset (cdr (tadidy-add-test--sub (funcall menu) 'size))))
                               :enable)))
      ;; The bounds.
      (tadidy--set-scale (tadidy-test--node-of "Déjeuner") 2.95)
      (execute-kbd-macro ">")
      (should (= 3.0 (funcall scale)))
      (tadidy--set-scale (tadidy-test--node-of "Déjeuner") 0.55)
      (execute-kbd-macro "<")
      (should (= 0.5 (funcall scale))))))

(ert-deftest tadidy-edit-test-handle ()
  (tadidy-test--with-game
    (let* ((inhibit-message t)
           (id (tadidy-edit-test--select "Déjeuner"))
           (n (gethash id tadidy--nodes))
           (w (plist-get n :w))
           (h (plist-get n :h))
           (before (tadidy-test--read file))
           (mouse (list 'mouse-1 nil)))
      ;; The handle at the top right corner of the selected item.
      (should (rary-node "handle"))
      (should (equal id tadidy--handle))
      (should (equal (tadidy--handle-box (tadidy--item id))
                     (cons (rary-node-x (rary-node "handle")) (rary-node-y (rary-node "handle")))))
      ;; The pointer on the handle: its hover image, the item stays.
      (tadidy--hover (list 'node "handle" 'body) 0 0)
      (should (string-suffix-p "handle-hover.svg" (rary-node-image (rary-node "handle"))))
      (should (equal id tadidy--hovered))
      (tadidy--hover (list 'node id 'body) 0 0)
      (should (string-suffix-p "handle.svg" (rary-node-image (rary-node "handle"))))
      ;; A drag of the handle: a preview, Org does not change.
      (setq tadidy--dragging t)
      (rary-select (list "handle"))
      (should (equal (list id 1.0 1.0) tadidy--resizing))
      (should (equal '("handle") (rary-selected-nodes)))
      (let ((hx (rary-node-x (rary-node "handle")))
            (hy (rary-node-y (rary-node "handle"))))
        (rary-move-node "handle" (+ hx (* 0.5 (/ w 2.0))) (- hy (* 0.5 h))))
      (should (= 1.5 (nth 2 tadidy--resizing)))
      (should (< (abs (- (rary-node-w (rary-node id)) (* 1.5 w))) 1e-6))
      (should (< (abs (- (+ (rary-node-y (rary-node id)) (rary-node-h (rary-node id))) 0)) 1e-6))
      (should (string-search "Taille 1,5" (rary-node-text (rary-node "drag"))))
      (should (equal before (tadidy-test--read file)))
      ;; The drop writes the size, and not a new time.
      (let ((last-input-event mouse))
        (run-hook-with-args 'rary-drop-functions (list "handle")))
      (setq tadidy--dragging nil)
      (let ((text (tadidy-test--read file)))
        (should (string-search ":TADIDY_SCALE: 1.5" text))
        (should (string-search "<2026-10-08 Thu 13:00>" text)))
      (should-not tadidy--resizing)
      (should-not (rary-node "drag"))
      (let ((new (tadidy-test--node-of "Déjeuner")))
        (should (equal (list new) (rary-selected-nodes)))
        (should (= (round (* 1.5 (car (tadidy--size 'restaurant nil)))) (plist-get (tadidy--item new) :w)))
        (should (equal new tadidy--handle))
        ;; A key during the drag: no change.
        (setq tadidy--dragging t)
        (rary-select (list "handle"))
        (rary-move-node "handle" 0 -300)
        (run-hook-with-args 'rary-drop-functions (list "handle"))
        (setq tadidy--dragging nil)
        (should (= 1.5 (plist-get (tadidy--item new) :scale)))
        (should (= (plist-get (tadidy--item new) :w) (rary-node-w (rary-node new))))
        ;; The handle goes to the item under the pointer.
        (let ((rado (tadidy-test--node-of "Appeler Rado")))
          (tadidy--hover (list 'node rado 'body) 0 0)
          (should (equal rado tadidy--handle)))
        ;; No handle in the week view.
        (tadidy--hover nil 0 0)
        (tadidy-week)
        (should-not (rary-node "handle"))))))

(ert-deftest tadidy-edit-test-handle-arrow ()
  ;; The handle is at the top right corner of the item: its arrow goes
  ;; from the bottom left to the top right.  In SVG, y goes down.
  (let ((read (lambda (asset) (with-temp-buffer
                                (insert-file-contents (tadidy-asset-file asset))
                                (buffer-string)))))
    (dolist (asset '(handle handle-hover))
      (let ((text (funcall read asset)))
        (should (string-match "rotate(\\(-?[0-9.]+\\))" text))
        ;; The head at +x (and its mirror at -x) after the rotation.
        (let ((a (degrees-to-radians (string-to-number (match-string 1 text)))))
          (should (> (cos a) 0.5))
          (should (< (sin a) -0.5)))))
    (let ((text (funcall read 'icon-resize)))
      (should (string-match "d=\"M\\(-?[0-9.]+\\) \\(-?[0-9.]+\\)L\\(-?[0-9.]+\\) \\(-?[0-9.]+\\)" text))
      (let ((v (mapcar (lambda (i) (string-to-number (match-string i text))) '(1 2 3 4))))
        (should (< (* (- (nth 2 v) (nth 0 v)) (- (nth 3 v) (nth 1 v))) 0)))))
  ;; The drag goes the way of the arrow: to the top right, larger; to the
  ;; bottom left, smaller.
  (tadidy-test--with-game
    (let* ((id (tadidy-edit-test--select "Déjeuner"))
           (n (gethash id tadidy--nodes))
           (w (plist-get n :w))
           (h (plist-get n :h)))
      (setq tadidy--dragging t)
      (rary-select (list "handle"))
      (let ((hx (rary-node-x (rary-node "handle")))
            (hy (rary-node-y (rary-node "handle"))))
        (rary-move-node "handle" (+ hx (* 0.25 (/ w 2.0))) (- hy (* 0.25 h)))
        (should (= 1.25 (nth 2 tadidy--resizing)))
        (rary-move-node "handle" (- hx (* 0.25 (/ w 2.0))) (+ hy (* 0.25 h)))
        (should (= 0.75 (nth 2 tadidy--resizing))))
      (tadidy--resize-end t)
      (setq tadidy--dragging nil))))

;;;; Marks

(ert-deftest tadidy-edit-test-marks ()
  (tadidy-test--with-game
    (let* ((inhibit-message t)
           (rado (lambda () (tadidy-test--node-of "Appeler Rado")))
           (mark (lambda () (plist-get (tadidy--item (funcall rado)) :mark)))
           (w (plist-get (tadidy--item (funcall rado)) :w)))
      (should-not (funcall mark))
      (tadidy-edit-test--select "Appeler Rado")
      ;; *: the next mark, in the property TADIDY_MARK.
      (execute-kbd-macro "*")
      (should (eq 'star (funcall mark)))
      (should (string-search ":TADIDY_MARK: star" (tadidy-test--read file)))
      (should (string-search "Marque Étoile. Dans Org : propriété TADIDY_MARK (C-c C-x p)"
                             (tadidy-edit-test--messages)))
      (let* ((id (funcall rado))
             (order (mapcar #'rary-node-id (rary-nodes)))
             (pos (lambda (suffix) (seq-position order (concat id suffix)))))
        ;; A little larger.
        (should (= (round (* 1.1 w)) (plist-get (tadidy--item id) :w)))
        ;; The icon above the item, the halo and the ring below it, animated.
        (should (< (funcall pos "-halo") (funcall pos "") (funcall pos "-mark")))
        (should (< (funcall pos "-ring") (funcall pos "")))
        (should (string-suffix-p "mark-star.svg" (rary-node-image (rary-node (concat id "-mark")))))
        (should (rary-node-frames (rary-node (concat id "-mark"))))
        (should (rary-node-frames (rary-node (concat id "-halo"))))
        (should (= #xf3b847 (rary-node-tint (rary-node (concat id "-ring")))))
        (should (< (rary-node-y (rary-node (concat id "-mark"))) (rary-node-y (rary-node id))))
        ;; The label in the color of the mark, in bold.
        (should (equal "" (rary-node-title (rary-node id))))
        (let ((text (rary-node-text (rary-node (concat id "-mark-label")))))
          (should (string-search "Rado" text))
          (should (string-search "weight=\"bold\"" text))
          (should (string-search "#f3b847" text)))
        ;; A node of the mark gives its item.
        (should (equal id (tadidy--item-id (concat id "-halo")))))
      (execute-kbd-macro "*")
      (should (eq 'important (funcall mark)))
      (execute-kbd-macro "*")
      (should (eq 'heart (funcall mark)))
      (execute-kbd-macro "*")
      (should (eq 'fire (funcall mark)))
      (execute-kbd-macro "*")
      (should-not (funcall mark))
      (should-not (string-search "TADIDY_MARK" (tadidy-test--read file)))
      (let ((id (funcall rado)))
        (dolist (suffix '("-mark" "-halo" "-ring" "-mark-label"))
          (should-not (rary-node (concat id suffix))))
        (should (equal "Rado" (rary-node-title (rary-node id))))
        (tadidy-test--check-ids))
      ;; The menu.
      (let ((menu (lambda () (rary-context-menu (list 'node (funcall rado) 'body) 0 0))))
        (should (equal '("Étoile" "Important" "Cœur" "Urgent" "Aucune")
                       (tadidy-add-test--names (tadidy-add-test--sub (funcall menu) 'mark))))
        (tadidy-add-test--choose (funcall menu) 'mark 'Cœur)
        (should (eq 'heart (funcall mark)))
        (tadidy-add-test--choose (funcall menu) 'mark 'Aucune)
        (should-not (funcall mark))))))

(ert-deftest tadidy-edit-test-mark-fallback ()
  ;; Without the images of the marks: the icon of fx-star, a light on the ground.
  (let ((file (symbol-function 'tadidy-asset-file)))
    (cl-letf (((symbol-function 'tadidy-asset-file)
               (lambda (asset &optional dark)
                 (unless (string-prefix-p "mark-" (format "%s" asset))
                   (funcall file asset dark)))))
      (pcase-let ((`(,below . ,above) (tadidy--mark-nodes "e0" 'fire '(0 -45 40 45) nil)))
        (should-not below)
        (should (equal '("e0-mark") (mapcar (lambda (n) (plist-get n :id)) above)))
        (should (string-suffix-p "fx-star.svg" (plist-get (car above) :image))))
      (let* ((entries (mapcar (lambda (e) (if (equal "Lire RFC" (plist-get e :title))
                                              (append '(:mark fire) e)
                                            e))
                              (tadidy-test--entries)))
             (decor (plist-get (tadidy-scene (tadidy-layout entries) tadidy-test--date) :decor)))
        (should (seq-some (lambda (it) (equal #xf08c3c (nth 4 (nth 3 it)))) decor))))))

(ert-deftest tadidy-edit-test-mark-priority ()
  (tadidy-test--with-game
    (let ((inhibit-message t))
      (tadidy--set-mark (tadidy-test--node-of "Lire RFC") 'star)
      ;; The month view: the marked entry first, the mark of the day.
      (let* ((entries (tadidy-day-entries tadidy-test--date))
             (summary (tadidy-month-summary entries)))
        (should (eq 'task (car (plist-get summary :images))))
        (should (eq 'task-done (cadr (plist-get summary :images))))
        (should (eq 'star (plist-get summary :mark)))
        (let ((tadidy-month--first (calendar-absolute-from-gregorian tadidy-test--date)))
          (should (seq-some (lambda (n) (string-suffix-p "-mark" (plist-get n :id)))
                            (tadidy-month--day-nodes tadidy-month--first summary nil)))))
      ;; The week view: the marked entry first, with the icon of its mark.
      (tadidy-week)
      (should (string-suffix-p "assets/task.svg" (rary-node-image (rary-node "d0:w0"))))
      (should (string-suffix-p "assets/task-done.svg" (rary-node-image (rary-node "d0:w1"))))
      (should (string-suffix-p "mark-star.svg" (rary-node-image (rary-node "d0:m0"))))
      (should-not (rary-node "d0:m1")))))

;;;; Tips of the popover

(ert-deftest tadidy-edit-test-popover-tips ()
  (tadidy-test--with-game
    (let ((lire (tadidy-test--node-of "Lire RFC"))
          (calls nil)
          (show (symbol-function 'rary-show-popover)))
      ;; The rary of today: the buttons (KEY ICON TIP), with the keys of
      ;; the game and of Org.
      (let ((tadidy--popover-tips 'unknown))
        (cl-letf (((symbol-function 'rary-show-popover)
                   (lambda (&rest args) (push args calls) (apply show args))))
          (tadidy--popover lire))
        (should (= 1 (length calls)))
        (should (eq t tadidy--popover-tips))
        (should (equal lire (rary-popover)))
        (should (equal '((done "Fait (t) · Dans Org : C-c C-t")
                         (reschedule "Replanifier · Dans Org : C-c C-s")
                         (open "Ouvrir (RET)")
                         (delete "Supprimer (Suppr) · Dans Org : C-c C-x C-w"))
                       (mapcar (lambda (b) (list (nth 0 b) (nth 2 b))) (nth 4 (car calls)))))
        (dolist (b (nth 4 (car calls)))
          (should (file-exists-p (nth 1 b))))
        ;; A key of the user shows in the tip.
        (let ((tadidy-mode-map (copy-keymap tadidy-mode-map)))
          (keymap-set tadidy-mode-map "<f6>" #'tadidy-done)
          (keymap-set tadidy-mode-map "t" nil)
          (cl-letf (((symbol-function 'rary-show-popover) (lambda (&rest args) (push args calls) t)))
            (tadidy--popover lire))
          (should (equal "Fait (<f6>) · Dans Org : C-c C-t" (nth 2 (car (nth 4 (car calls))))))))
      ;; An older rary signals an error for a button with a tip: the
      ;; buttons (KEY . ICON).
      (let ((tadidy--popover-tips 'unknown))
        (setq calls nil)
        (rary-hide-popover)
        (cl-letf (((symbol-function 'rary-show-popover)
                   (lambda (&rest args)
                     (push args calls)
                     (unless (cl-every (lambda (b) (stringp (cdr b))) (nth 4 args))
                       (error "Bad popover"))
                     (apply show args))))
          (tadidy--popover lire))
        (should-not tadidy--popover-tips)
        (should (equal lire (rary-popover)))
        (should (= 2 (length calls)))
        (should (equal '(done reschedule open delete) (mapcar #'car (nth 4 (car calls)))))
        (should (cl-every (lambda (b) (stringp (cdr b))) (nth 4 (car calls))))))))

(provide 'tadidy-edit-test)
;;; tadidy-edit-test.el ends here
