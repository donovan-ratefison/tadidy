;;; bench.el --- Frame time bench of the motion loop of Tadidy  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; "make bench" runs scripts/bench.sh, which loads this file in a
;; graphic Emacs on a private X server and calls `tadidy-bench'.  The
;; bench opens Tadidy on the demo agenda and holds keys for 10 seconds
;; with `tadidy--intent-function', as the film does: the player runs to
;; the right and to the left and jumps.  It measures each frame of the
;; clock of rary:
;;
;; - the interval from the start of the last frame (the jitter),
;; - the time of the frame function `rary--tick', and in it the time of
;;   `rary-core-render' and of `canvas-refresh' (the rest is Lisp),
;; - the garbage collections and the allocations.
;;
;; Then it plays the same 10 seconds with the profiler, and draws 60
;; frames in a loop with `redisplay' to get the cost of the redisplay.
;; The pass "minuit" puts the player 1800 units before midnight and
;; holds the right arrow for 14 seconds: the road loads two days and
;; deletes one on the way.  It gives the time of each load and the
;; frame interval around it.  Last, it opens and closes the week view
;; and gives the time of the two changes of the level of detail.
;; Last, it leaves the game at rest for 10 seconds with the focus, and
;; 10 seconds with the focus on another frame: the CPU of Emacs and the
;; frames of the clock of rary.
;; Each run starts a flock of birds and a butterfly: the ambient life
;; moves in the frames of the motion loop.
;; It appends a summary to the file of BENCH_OUT and writes the top of
;; the profile to BENCH_OUT with the suffix "-BENCH_LABEL-profile".

;;; Code:

(require 'tadidy-showcase)
(require 'profiler)

(defconst tadidy-bench--seconds 10.0 "Time in seconds of each run.")

(defvar tadidy-bench--frames nil
  "Records of the frames, the last first: see `tadidy-bench--tick'.")
(defvar tadidy-bench--render 0.0 "Time in ms of `rary-core-render' in the current frame.")
(defvar tadidy-bench--refresh 0.0 "Time in ms of `canvas-refresh' in the current frame.")
(defvar tadidy-bench--renders 0 "Count of the calls of `rary-core-render' in the run.")
(defvar tadidy-bench--start nil "Clock of the motion loop at the start of the run.")
(defvar tadidy-bench--shown 0 "Count of the redisplays of the game window in the run.")
(defvar tadidy-bench--memory nil "Value of `memory-use-counts' at the start of the run.")
(defvar tadidy-bench--gc nil "(GCS-DONE . GC-ELAPSED) at the start of the run.")
(defvar tadidy-bench--length 10.0 "Time in seconds of the current run.")
(defvar tadidy-bench--syncs nil
  "Records of the loads of the run, the last first: [START MS DAYS NODES DECOR].")
(defvar tadidy-bench--week nil "Times in ms of the changes to the week view and back.")

(defun tadidy-bench--time-sync (fn &rest args)
  "Call FN with ARGS and record a change of the loaded days.
This is an advice on `tadidy--sync-window'."
  (let* ((start (float-time))
         (before (with-current-buffer tadidy--buffer (tadidy--loaded))))
    (prog1 (apply fn args)
      (with-current-buffer tadidy--buffer
        (unless (equal before (tadidy--loaded))
          (push (vector start (tadidy-bench--ms start) (tadidy--loaded) (length (rary-nodes))
                        (length rary--decor))
                tadidy-bench--syncs))))))

(defun tadidy-bench--midnight-intent ()
  "Return the keys of the pass \"minuit\": the right arrow for the run."
  (when (< (- tadidy--clock tadidy-bench--start) tadidy-bench--length)
    '(right)))

(defun tadidy-bench--syncs-summary ()
  "Return the loads of the last run and the frames around each, as text.
For each load: the interval from the last frame before it to the next
frame, then the intervals of the two next frames, and the render time
of these three frames."
  (let ((frames (vconcat (reverse tadidy-bench--frames))))
    (mapconcat
     (lambda (r)
       (let ((i (seq-position frames (seq-find (lambda (f) (> (aref f 0) (aref r 0))) frames))))
         (format "chargement : %.2f ms, jours %S, %d nœuds, %d éléments de décor ; intervalles après : %s ; rendus : %s\n"
                 (aref r 1) (aref r 2) (aref r 3) (aref r 4)
                 (if (and i (> i 0))
                     (mapconcat (lambda (j) (if (< j (length frames))
                                                (format "%.1f" (* 1000 (- (aref (aref frames j) 0)
                                                                          (aref (aref frames (1- j)) 0))))
                                              "-"))
                                (list i (1+ i) (+ i 2)) " ")
                   "hors mouvement")
                 (if i
                     (mapconcat (lambda (j) (if (< j (length frames)) (format "%.1f" (aref (aref frames j) 2)) "-"))
                                (list (max 0 (1- i)) i (1+ i)) " ")
                   "-"))))
     (reverse tadidy-bench--syncs) "")))

(defun tadidy-bench--week-run (then)
  "Open the week view, close it after 1.5 seconds, record the times.
Then call THEN with the text of the times."
  (with-current-buffer tadidy--buffer
    (let ((start (float-time)))
      (tadidy-week)
      (push (tadidy-bench--ms start) tadidy-bench--week))
    (let ((nodes (length (rary-nodes))) (decor (length rary--decor)))
      (run-with-timer
       1.5 nil
       (lambda ()
         (with-current-buffer tadidy--buffer
           (let ((start (float-time))
                 (fn (lambda (f &rest args)
                       (let ((s (float-time)))
                         (prog1 (apply f args) (push (tadidy-bench--ms s) tadidy-bench--week))))))
             (advice-add 'tadidy--week-end :around fn)
             (tadidy-week-open-day)
             (push (tadidy-bench--ms start) tadidy-bench--week)
             (run-with-timer
              1.5 nil
              (lambda ()
                (advice-remove 'tadidy--week-end fn)
                (funcall then (format "semaine : %d nœuds, %d éléments de décor ; bascule jeu -> semaine %.2f ms, début du zoom retour %.2f ms, bascule semaine -> jeu %.2f ms\n"
                                      nodes decor (nth 2 tadidy-bench--week) (nth 1 tadidy-bench--week)
                                      (nth 0 tadidy-bench--week))))))))))))

;; The rest: the ambient clock of rary draws the animated images at
;; 12 frames per second while the frame has the focus, and nothing
;; without the focus.

(defvar tadidy-bench--ticks 0 "Count of the frames of the clock of rary in the rest pass.")
(defvar tadidy-bench--draws 0 "Count of the calls of `rary-core-render' in the rest pass.")

(defun tadidy-bench--count-tick (&rest _)
  "Count a frame of the clock of rary.  This is an advice."
  (cl-incf tadidy-bench--ticks))

(defun tadidy-bench--count-draw (&rest _)
  "Count a draw of rary.  This is an advice."
  (cl-incf tadidy-bench--draws))

(defun tadidy-bench--cpu ()
  "Return the CPU time of Emacs in seconds, user and system."
  (let ((a (process-attributes (emacs-pid))))
    (+ (float-time (alist-get 'utime a)) (float-time (alist-get 'stime a)))))

(defun tadidy-bench--rest-pass (label then)
  "Leave the game at rest for 10 seconds, then call THEN with a line of text.
The line gives LABEL, the focus state of the game frame, the CPU of
Emacs and the frames of the clock of rary."
  (setq tadidy-bench--ticks 0
        tadidy-bench--draws 0)
  (with-current-buffer tadidy--buffer
    (setq tadidy--last-input (float-time))
    (tadidy--life-wake))
  (advice-add 'rary--tick :before #'tadidy-bench--count-tick)
  (advice-add 'rary-core-render :before #'tadidy-bench--count-draw)
  (let ((cpu (tadidy-bench--cpu))
        (start (float-time))
        (focus (frame-focus-state (window-frame (get-buffer-window tadidy--buffer t)))))
    (run-with-timer
     10 nil
     (lambda ()
       (advice-remove 'rary--tick #'tadidy-bench--count-tick)
       (advice-remove 'rary-core-render #'tadidy-bench--count-draw)
       (let ((dt (- (float-time) start)))
         (funcall then (format "%s (focus %S) : CPU %.1f %%, %d images de l'horloge de rary (%.1f/s), %d rendus\n"
                               label focus (* 100 (/ (- (tadidy-bench--cpu) cpu) dt))
                               tadidy-bench--ticks (/ tadidy-bench--ticks dt) tadidy-bench--draws)))))))

(defun tadidy-bench--rest (then)
  "Measure 10 seconds at rest with the focus, then 10 seconds without it.
Another frame takes the focus in the second pass.  Call THEN with the
text of the two passes."
  (tadidy-bench--rest-pass
   "repos 10 s avec le focus"
   (lambda (with)
     (let ((other (make-frame '((visibility . t)))))
       (select-frame-set-input-focus other)
       (tadidy-bench--rest-pass
        "repos 10 s sans le focus"
        (lambda (without)
          (delete-frame other)
          (funcall then (concat with without))))))))

(defvar tadidy-bench--totals nil
  "(BYTES GCS GC-MS) of the run: all the allocations and the collections.")

(defun tadidy-bench--redisplayed (window)
  "Count a redisplay of WINDOW when it shows the game.
This is in `pre-redisplay-functions'."
  (when (eq (window-buffer window) (get-buffer tadidy--buffer))
    (cl-incf tadidy-bench--shown)))

(defun tadidy-bench--ms (since)
  "Return the time in ms from SINCE (a `float-time') to now."
  (* 1000 (- (float-time) since)))

(defun tadidy-bench--bytes (counts)
  "Return an estimate in bytes of the objects of COUNTS.
COUNTS is a value of `memory-use-counts' on a 64-bit system."
  (pcase-let ((`(,conses ,floats ,cells ,symbols ,chars ,intervals ,strings) counts))
    (+ (* 16 conses) (* 16 floats) (* 8 cells) (* 48 symbols) chars (* 56 intervals)
       (* 32 strings))))

(defun tadidy-bench--tick (fn buffer)
  "Call FN with BUFFER and record the frame.  This is an advice on `rary--tick'.
A record is a vector [START TICK RENDER REFRESH GCS GC-MS CONSES BYTES]."
  (let ((start (float-time))
        (gcs gcs-done)
        (gc gc-elapsed)
        (mem (memory-use-counts)))
    (setq tadidy-bench--render 0.0
          tadidy-bench--refresh 0.0)
    (funcall fn buffer)
    (let ((tick (tadidy-bench--ms start))
          (after (memory-use-counts)))
      (push (vector start tick tadidy-bench--render tadidy-bench--refresh
                    (- gcs-done gcs) (* 1000 (- gc-elapsed gc))
                    (- (car after) (car mem))
                    (- (tadidy-bench--bytes after) (tadidy-bench--bytes mem)))
            tadidy-bench--frames))))

(defun tadidy-bench--time-render (fn &rest args)
  "Call FN with ARGS and add its time to `tadidy-bench--render'."
  (let ((start (float-time)))
    (prog1 (apply fn args)
      (cl-incf tadidy-bench--renders)
      (cl-incf tadidy-bench--render (tadidy-bench--ms start)))))

(defun tadidy-bench--time-refresh (fn &rest args)
  "Call FN with ARGS and add its time to `tadidy-bench--refresh'."
  (let ((start (float-time)))
    (prog1 (apply fn args)
      (cl-incf tadidy-bench--refresh (tadidy-bench--ms start)))))

(defun tadidy-bench--intent ()
  "Return the keys of the bench at the clock of the motion loop.
A cycle of 4 seconds: run right for 2 seconds with a jump, then run
left for 2 seconds with a jump.  After `tadidy-bench--seconds', nil."
  (let ((time (- tadidy--clock tadidy-bench--start)))
    (when (< time tadidy-bench--length)
      (let ((u (mod time 4.0)))
        (if (< u 2.0)
            (if (< 0.6 u 1.0) '(right jump) '(right))
          (if (< 2.6 u 3.1) '(left jump) '(left)))))))

(defun tadidy-bench--run (profile then &optional intent seconds)
  "Hold the keys of INTENT for SECONDS, then call THEN.
INTENT defaults to `tadidy-bench--intent', SECONDS to
`tadidy-bench--seconds'.  PROFILE non-nil runs the profiler during
the run."
  (with-current-buffer tadidy--buffer
    (setq tadidy-bench--frames nil
          tadidy-bench--syncs nil
          tadidy-bench--length (or seconds tadidy-bench--seconds)
          tadidy-bench--renders 0
          tadidy-bench--shown 0)
    (if profile
        (progn (profiler-reset) (profiler-start 'cpu+mem))
      (add-hook 'pre-redisplay-functions #'tadidy-bench--redisplayed)
      (setq tadidy-bench--memory (memory-use-counts)
            tadidy-bench--gc (cons gcs-done gc-elapsed))
      (advice-add 'rary--tick :around #'tadidy-bench--tick)
      (advice-add 'rary-core-render :around #'tadidy-bench--time-render)
      (advice-add 'canvas-refresh :around #'tadidy-bench--time-refresh)
      (advice-add 'tadidy--sync-window :around #'tadidy-bench--time-sync))
    ;; The ambient life at its most: birds, a butterfly and the sparkles.
    (setq tadidy--intent-function (or intent #'tadidy-bench--intent)
          tadidy--last-input (float-time)
          tadidy--next-birds tadidy--life-time
          tadidy--next-fly tadidy--life-time)
    (tadidy--motion-start)
    (setq tadidy-bench--start tadidy--clock)
    (run-with-timer (+ tadidy-bench--length 0.5) nil
                    (lambda ()
                      (if profile
                          (profiler-stop)
                        (setq tadidy-bench--totals
                              (list (- (tadidy-bench--bytes (memory-use-counts))
                                       (tadidy-bench--bytes tadidy-bench--memory))
                                    (- gcs-done (car tadidy-bench--gc))
                                    (* 1000 (- gc-elapsed (cdr tadidy-bench--gc)))))
                        (remove-hook 'pre-redisplay-functions #'tadidy-bench--redisplayed)
                        (advice-remove 'rary--tick #'tadidy-bench--tick)
                        (advice-remove 'rary-core-render #'tadidy-bench--time-render)
                        (advice-remove 'canvas-refresh #'tadidy-bench--time-refresh)
                        (advice-remove 'tadidy--sync-window #'tadidy-bench--time-sync))
                      (with-current-buffer tadidy--buffer
                        (setq tadidy--intent-function nil))
                      (funcall then)))))

(defun tadidy-bench--stats (values)
  "Return (MEDIAN P95 MAX) of the list of numbers VALUES."
  (let* ((v (vconcat (sort (copy-sequence values) #'<)))
         (n (length v)))
    (if (= n 0)
        (list 0 0 0)
      (list (aref v (/ n 2)) (aref v (min (1- n) (floor (* 0.95 n)))) (aref v (1- n))))))

(defun tadidy-bench--line (name values)
  "Return a summary line of the list VALUES in ms for NAME."
  (apply #'format "%-28s %7.2f %7.2f %7.2f\n" name (tadidy-bench--stats values)))

(defun tadidy-bench--summary ()
  "Return the summary of the frames of the last run as text."
  (let* ((frames (reverse tadidy-bench--frames))
         (col (lambda (i) (mapcar (lambda (f) (aref f i)) frames)))
         (intervals (cl-mapcar (lambda (a b) (* 1000 (- (aref b 0) (aref a 0))))
                               frames (cdr frames)))
         (rest (cl-mapcar (lambda (a b) (- (* 1000 (- (aref b 0) (aref a 0))) (aref a 1)))
                          frames (cdr frames)))
         (lisp (mapcar (lambda (f) (- (aref f 1) (aref f 2) (aref f 3))) frames))
         (gc-frames (cl-remove-if-not (lambda (f) (> (aref f 4) 0)) frames))
         (span (- (aref (car (last frames)) 0) (aref (car frames) 0))))
    (concat
     (format "images %d en %.2f s : %.1f images/s ; rendus %d (%d hors boucle) ; redisplays de la fenêtre %d\n"
             (length frames) span (/ (1- (length frames)) span) tadidy-bench--renders
             (- tadidy-bench--renders (length frames)) tadidy-bench--shown)
     (format "%-28s %7s %7s %7s\n" "en ms" "médiane" "p95" "max")
     (tadidy-bench--line "intervalle entre images" intervals)
     (tadidy-bench--line "image rary--tick" (funcall col 1))
     (tadidy-bench--line "  Lisp (hors rendu)" lisp)
     (tadidy-bench--line "  rary-core-render" (funcall col 2))
     (tadidy-bench--line "  canvas-refresh" (funcall col 3))
     (tadidy-bench--line "hors image (redisplay, attente)" rest)
     (format "intervalles > 16,7 ms : %d sur %d ; > 33,4 ms : %d ; image la plus longue : %d/%d\n"
             (cl-count-if (lambda (i) (> i 16.7)) intervals) (length intervals)
             (cl-count-if (lambda (i) (> i 33.4)) intervals)
             (1+ (cl-position (apply #'max (funcall col 1)) (funcall col 1))) (length frames))
     (format "répartition des intervalles :%s\n"
             (cl-loop for (lo hi) on '(0 17.5 20 25 34 1e9)
                      while hi
                      concat (format " %s-%s : %d" lo (if (> hi 1e8) "" hi)
                                     (cl-count-if (lambda (i) (and (> i lo) (<= i hi))) intervals))))
     (format "GC : %d en %d images, %.1f ms au total, %.1f ms au plus dans une image ; images : %s\n"
             (apply #'+ (funcall col 4)) (length gc-frames) (apply #'+ (funcall col 5))
             (apply #'max 0 (funcall col 5))
             (mapconcat (lambda (f) (format "%d/%d" (1+ (cl-position f frames)) (length frames)))
                        gc-frames " "))
     (format "allocations par image : %d conses (médiane), %.1f ko (médiane), %.1f Mo au total\n"
             (car (tadidy-bench--stats (funcall col 6)))
             (/ (car (tadidy-bench--stats (funcall col 7))) 1024.0)
             (/ (apply #'+ (funcall col 7)) 1048576.0))
     (apply #'format "tout Emacs pendant le test : %.1f Mo alloués, %d GC, %.1f ms de GC\n"
            (/ (car tadidy-bench--totals) 1048576.0) (cdr tadidy-bench--totals)))))

(defun tadidy-bench--redisplay ()
  "Draw 60 frames in a loop and return the mean times in ms as text.
Each frame: `rary-core-render', `canvas-refresh' and `redisplay'."
  (with-current-buffer tadidy--buffer
    (let ((sum (list 0.0 0.0 0.0)))
      (dotimes (_ 60)
        (let* ((t0 (float-time))
               (_ (rary-core-render rary--board rary--canvas (rary--width) (rary--height)
                                    rary--view-x rary--view-y (* rary--zoom rary--scale)))
               (t1 (float-time))
               (_ (canvas-refresh rary--canvas))
               (t2 (float-time))
               (_ (redisplay t))
               (t3 (float-time)))
          (setq sum (cl-mapcar #'+ sum (list (- t1 t0) (- t2 t1) (- t3 t2))))))
      (apply #'format "boucle de 60 rendus : render %.2f ms, canvas-refresh %.2f ms, redisplay %.2f ms\n"
             (mapcar (lambda (s) (/ (* 1000 s) 60)) sum)))))

(defun tadidy-bench--name (f)
  "Return a short name of the profiled function F."
  (cond ((symbolp f) (symbol-name f))
        ((byte-code-function-p f) "<octets anonymes>")
        ((interpreted-function-p f) "<lambda interprétée>")
        (t (truncate-string-to-width (format "%S" f) 40))))

(defun tadidy-bench--top (log n)
  "Return the N first functions of the profiler LOG by self and total count."
  (let ((self (make-hash-table :test #'equal))
        (total (make-hash-table :test #'equal))
        (sum 0))
    (maphash (lambda (bt count)
               (cl-incf sum count)
               (let ((names (delete-dups (mapcar #'tadidy-bench--name (delq nil (append bt nil))))))
                 ;; The stop of the profiler is not in the run.
                 (when (and names (not (member "profiler-stop" names)))
                   (cl-incf (gethash (tadidy-bench--name (aref bt 0)) self 0) count))
                 (unless (member "profiler-stop" names)
                   (dolist (name names)
                     (cl-incf (gethash name total 0) count)))))
             log)
    (cl-flet ((top (table)
                (let (rows)
                  (maphash (lambda (k v) (push (cons k v) rows)) table)
                  (mapconcat (lambda (r) (format "  %5.1f %%  %s\n" (/ (* 100.0 (cdr r)) (max 1 sum))
                                                 (car r)))
                             (take n (sort rows :key #'cdr :reverse t)) ""))))
      (concat (format " propre :\n%s total (avec les appelées) :\n%s" (top self) (top total))))))

(defun tadidy-bench--write (text)
  "Append TEXT to the file of BENCH_OUT."
  (write-region text nil (getenv "BENCH_OUT") t 'silent))

(defun tadidy-bench ()
  "Run the bench and exit Emacs.  See the commentary of this file."
  (let ((label (or (getenv "BENCH_LABEL") "bench"))
        (size (mapcar #'string-to-number (split-string (or (getenv "BENCH_SIZE") "1920x1080") "x"))))
    (set-frame-parameter nil 'fullscreen nil)
    (set-frame-position nil 0 0)
    (set-frame-size nil (car size) (cadr size) t)
    (setq org-agenda-files (list (tadidy--demo-copy))
          tadidy-tour-done t)
    (delete-other-windows)
    (tadidy)
    (cl-labels
        ((fail (err) (tadidy-bench--write (format "%s : erreur %S\n" label err)) (kill-emacs 1))
         (guard (fn) (lambda () (condition-case err (funcall fn) (error (fail err))))))
      (run-with-timer
       3 nil
       (guard
        (lambda ()
          (let ((head (with-current-buffer tadidy--buffer
                        (format "== %s : cadre %dx%d, échelle %.1f, canevas %dx%d, rary %s\n"
                                label (frame-pixel-width) (frame-pixel-height)
                                (frame-scale-factor) (rary--width) (rary--height)
                                (if (byte-code-function-p (symbol-function 'rary-move-node))
                                    "compilé" "interprété")))))
            (garbage-collect)
            (tadidy-bench--run
             nil
             (guard
              (lambda ()
                (let ((summary (tadidy-bench--summary)))
                  (run-with-timer
                   1 nil
                   (guard
                    (lambda ()
                      (tadidy-bench--run
                       t
                       (guard
                        (lambda ()
                          (with-temp-file (format "%s-%s-profile.txt"
                                                  (file-name-sans-extension (getenv "BENCH_OUT"))
                                                  label)
                            (insert (format "Profil CPU (%s)\n" label)
                                    (tadidy-bench--top profiler-cpu-log 25)
                                    (format "\nProfil mémoire (%s)\n" label)
                                    (tadidy-bench--top profiler-memory-log 25)))
                          (let ((redisplay (tadidy-bench--redisplay)))
                            ;; The pass "minuit": 1800 units before midnight, at rest.
                            (with-current-buffer tadidy--buffer
                              (setq tadidy--body (tadidy-motion-state-make
                                                  :x (- (* (1+ tadidy--day) (tadidy--day-width)) 1800.0))
                                    tadidy--look 0.0)
                              (tadidy--follow)
                              (tadidy--sync-window)
                              (tadidy--place-player)
                              (tadidy--camera))
                            (run-with-timer
                             1 nil
                             (guard
                              (lambda ()
                                (garbage-collect)
                                (tadidy-bench--run
                                 nil
                                 (guard
                                  (lambda ()
                                    (let ((midnight (concat "-- minuit : course de 14 s à droite, de 1800 unités avant minuit\n"
                                                            (tadidy-bench--summary)
                                                            (tadidy-bench--syncs-summary))))
                                      (tadidy-bench--week-run
                                       (lambda (week)
                                         (tadidy-bench--rest
                                          (lambda (rest)
                                            (tadidy-bench--write
                                             (concat head summary redisplay midnight week rest "\n"))
                                            (kill-emacs 0))))))))
                                 #'tadidy-bench--midnight-intent 14.0))))))))))))))))))))))

(provide 'bench)
;;; bench.el ends here
