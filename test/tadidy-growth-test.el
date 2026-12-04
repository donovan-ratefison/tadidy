;;; tadidy-growth-test.el --- Tests of the growth of a world and of the quest board  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of a world that grows while its sections fill: the rule
;; of a complete object, #+TADIDY_WORDS, the sign and the herald, the
;; sketch of an object that is not complete, the five stages and their
;; props, the celebrations of a stage up, the quest board, and the
;; place of the card of the play beside an object.  The tests do not
;; depend on the date and the hour.  Run with "make test", after
;; test/tadidy-test.el, test/tadidy-life-test.el,
;; test/tadidy-rooms-test.el, test/tadidy-rooms2-test.el,
;; test/tadidy-world-test.el and test/tadidy-clock-test.el: the tests
;; use their macros.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defconst tadidy-growth-test--world
  "#+TITLE: Atlas
#+TADIDY_ROOM: world
* TODO Tâche
* DONE Faite
* Texte
Un deux trois.
* Vide
"
  "A world of four objects: a task, a done task, a section with text, an empty section.")

(defconst tadidy-growth-test--house
  ":PROPERTIES:
:TADIDY_WIDTH: 3000
:END:
#+TITLE: Maison
#+TADIDY_ROOM: world
* Un
* Deux
* Trois
* Quatre
"
  "A wide world of four empty sections: stage 0.")

(defun tadidy-growth-test--title-id (title)
  "Return the node ID of the object TITLE of the world."
  (seq-find (lambda (id) (equal title (plist-get (tadidy--item id) :title))) (tadidy--world-ids)))

(defun tadidy-growth-test--sign ()
  "Return the subtitle of the sign of the world."
  (plist-get (seq-find (lambda (it) (eq 'room-sign (plist-get it :asset))) (plist-get tadidy--place-layout :items))
             :subtitle))

(defun tadidy-growth-test--props ()
  "Return the prop nodes of the world, sorted by ID."
  (sort (seq-filter (lambda (n) (plist-get (plist-get n :data) :prop)) (hash-table-values tadidy--nodes))
        :key (lambda (n) (plist-get n :id))))

(defun tadidy-growth-test--write (room title text)
  "Put TEXT as the section of the heading TITLE of the world ROOM, then draw again.
TEXT nil empties the section."
  (with-current-buffer (find-buffer-visiting room)
    (goto-char (point-min))
    (re-search-forward (concat "^\\*+ " (regexp-quote title) "\n"))
    (delete-region (point) (save-excursion (if (re-search-forward "^\\*" nil t) (match-beginning 0) (point-max))))
    (when text
      (insert text "\n")))
  (when (timerp tadidy--live-timer)
    (cancel-timer tadidy--live-timer))
  (setq tadidy--live-timer nil)
  (tadidy--build))

(defun tadidy-growth-test--overlap-p (a b)
  "Return non-nil when the items or nodes A and B overlap."
  (and (< (plist-get a :x) (+ (plist-get b :x) (plist-get b :w)))
       (< (plist-get b :x) (+ (plist-get a :x) (plist-get a :w)))
       (< (plist-get a :y) (+ (plist-get b :y) (plist-get b :h)))
       (< (plist-get b :y) (+ (plist-get a :y) (plist-get a :h)))))

;;;; Complete objects, the progress, the sign and the herald

(ert-deftest tadidy-growth-test-complete ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-growth-test--world
    (tadidy-world-test--enter room)
    ;; A task: done or not.  No keyword: a section with text or not.
    (should (equal '(nil t t nil)
                   (mapcar (lambda (title) (plist-get (tadidy--item (tadidy-growth-test--title-id title)) :complete))
                           '("Tâche" "Faite" "Texte" "Vide"))))
    (should (equal '(2 4 0.5 3 nil) (plist-get tadidy--place-layout :progress)))
    (should (= 2 (plist-get tadidy--place-layout :stage)))
    (should (equal "Monde · 2/4 complets" (tadidy-growth-test--sign)))
    ;; The sketch: an object that is not complete is transparent.
    (should (= tadidy--sketch (gethash (tadidy-growth-test--title-id "Tâche") rary--opacity)))
    (should (= tadidy--sketch (gethash (tadidy-growth-test--title-id "Vide") rary--opacity)))
    (should (= 1.0 (gethash (tadidy-growth-test--title-id "Faite") rary--opacity 1.0)))
    (should (= 1.0 (gethash (tadidy-growth-test--title-id "Texte") rary--opacity 1.0)))
    ;; The herald gives the progress.
    (should (string-match-p "\\`2/4 complets · Total .* · Atlas\\'" (tadidy--herald-text room)))
    ;; The read writes nothing.
    (should (equal tadidy-growth-test--world (tadidy-rooms2-test--text room)))))

(ert-deftest tadidy-growth-test-words ()
  (tadidy-rooms2-test--with-room "atlas.org" (concat "#+TADIDY_WORDS: 10\n" tadidy-growth-test--world)
    (tadidy-world-test--enter room)
    ;; The words of the sections, the titles out: 3 of 10.
    (should (equal "Monde · 3/10 mots" (tadidy-growth-test--sign)))
    (should (= 1 (plist-get tadidy--place-layout :stage)))
    (should (string-match-p "\\`3/10 mots · Total .* · Atlas\\'" (tadidy--herald-text room)))
    ;; More words than the goal: 100 %.
    (tadidy-growth-test--write room "Vide" "a b c d e f g h")
    (should (equal "Monde · 11/10 mots" (tadidy-growth-test--sign)))
    (should (= 4 (plist-get tadidy--place-layout :stage)))))

;;;; The stages, their props and their celebrations

(ert-deftest tadidy-growth-test-stages ()
  (tadidy-rooms2-test--with-room "maison.org" tadidy-growth-test--house
    (let (bursts fireworks)
      (cl-letf (((symbol-function 'tadidy--celebrate)
                 (lambda (_x _y &optional kind) (push kind bursts)))
                ((symbol-function 'tadidy--fireworks)
                 (lambda (_a _b text &optional _part) (push text fireworks))))
        (tadidy-world-test--enter room)
        ;; Stage 0: the bare room, all the objects are sketches, nothing at the open.
        (should (= 0 (plist-get tadidy--place-layout :stage)))
        (should-not (tadidy-growth-test--props))
        (should-not (tadidy-test--toast))
        (should-not bursts)
        (should (cl-every (lambda (id) (= tadidy--sketch (gethash id rary--opacity))) (tadidy--world-ids)))
        (let ((counts nil))
          (cl-loop for title in '("Un" "Deux" "Trois" "Quatre")
                   for stage from 1
                   do
                   (rary-hide-toast)
                   (setq bursts nil)
                   (tadidy-growth-test--write room title "Du texte.")
                   (should (= stage (plist-get tadidy--place-layout :stage)))
                   ;; The object that becomes complete: its colors and a small burst.
                   (should (equal '(small) bursts))
                   (should (= 1.0 (gethash (tadidy-growth-test--title-id title) rary--opacity 1.0)))
                   (let ((props (tadidy-growth-test--props)))
                     (push (length props) counts)
                     ;; Each stage keeps the props of the stages below.
                     (should (equal (number-sequence 1 stage)
                                    (sort (delete-dups (mapcar (lambda (n) (plist-get (plist-get n :data) :prop)) props)))))
                     ;; No prop over an object, the sign or the exit.
                     (dolist (n props)
                       (dolist (it (plist-get tadidy--place-layout :items))
                         (should-not (tadidy-growth-test--overlap-p n it)))))
                   ;; A stage up: a toast; at 100 %, the fireworks and the banner too.
                   (should (equal (if (< stage 4) "Le monde grandit" "Monde accompli") (tadidy-test--toast)))
                   (should (equal (and (= stage 4) '("Monde accompli")) fireworks)))
          (should (equal counts (sort (copy-sequence counts) :reverse t)))
          (should (apply #'< (reverse counts))))
        ;; The same file gives the same props.
        (let ((props (tadidy-growth-test--props)))
          (tadidy--place-build t)
          (should (equal props (tadidy-growth-test--props))))
        ;; A stage down: no celebration.
        (rary-hide-toast)
        (setq bursts nil)
        (tadidy-growth-test--write room "Quatre" nil)
        (should (= 3 (plist-get tadidy--place-layout :stage)))
        (should-not (tadidy-test--toast))
        (should-not bursts)
        (should (equal '("Monde accompli") fireworks))
        (should (= tadidy--sketch (gethash (tadidy-growth-test--title-id "Quatre") rary--opacity)))
        ;; The play keeps the stage and the look of the objects.
        (tadidy-play)
        (should (= 3 (plist-get tadidy--place-layout :stage)))
        (should (tadidy-growth-test--props))
        (should (= tadidy--sketch (gethash (tadidy-growth-test--title-id "Quatre") rary--opacity)))
        (tadidy-play-stop)))))

(ert-deftest tadidy-growth-test-done-task ()
  ;; t on a task: the toast of the stage up takes the place of the toast of the verb.
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-growth-test--world
    (tadidy-world-test--enter room)
    (should (= 2 (plist-get tadidy--place-layout :stage)))
    (tadidy--done (tadidy-growth-test--title-id "Tâche"))
    (should (= 3 (plist-get tadidy--place-layout :stage)))
    (should (equal "Le monde grandit" (tadidy-test--toast)))
    (should (= 1.0 (gethash (tadidy-growth-test--title-id "Tâche") rary--opacity 1.0)))))

;;;; The quest board

(defconst tadidy-growth-test--article
  "#+TITLE: Article
#+TADIDY_ROOM: world
* DONE Accroche
* Preuve
SCHEDULED: <2026-12-11 Fri>
:LOGBOOK:
CLOCK: [2026-10-01 Thu 09:00]--[2026-10-01 Thu 10:50] =>  1:50
:END:
* Fin
"
  "A world with a next step that has a date, and 1 h 50 of CLOCK lines.")

(defmacro tadidy-growth-test--with-quests (&rest body)
  "Run BODY in the game with three worlds and a palace.
The rooms directory has article.org and bilan.org (complete), and
the palace memoire.org.  conte.org is out of it, in the list :worlds,
with article.org again.  No buffer visits the files.  The variable
`article' is the file article.org."
  (declare (indent 0))
  `(tadidy-rooms-test--with-game
     (make-directory tadidy-rooms-directory t)
     (let ((article (expand-file-name "article.org" tadidy-rooms-directory))
           (conte (expand-file-name "conte.org" dir)))
       (write-region tadidy-growth-test--article nil article)
       (write-region "#+TITLE: Bilan\n#+TADIDY_ROOM: world\n* Un\nTexte.\n" nil
                     (expand-file-name "bilan.org" tadidy-rooms-directory))
       (write-region tadidy-rooms2-test--palace nil (expand-file-name "memoire.org" tadidy-rooms-directory))
       (write-region "#+TITLE: Conte\n* Début\n" nil conte)
       (tadidy--world-add conte)
       (tadidy--world-add article)
       (unwind-protect
           (progn ,@body)
         (dolist (f (list article conte))
           (when-let* ((buf (find-buffer-visiting f)))
             (with-current-buffer buf
               (set-buffer-modified-p nil))
             (kill-buffer buf)))))))

(ert-deftest tadidy-growth-test-quests ()
  (tadidy-growth-test--with-quests
    (let ((buffers (length (buffer-list))))
      (should-not (find-buffer-visiting article))
      (tadidy-quests)
      ;; The board reads the closed files and keeps no buffer.
      (should-not (find-buffer-visiting article))
      (should (= buffers (length (buffer-list)))))
    (should (equal "Quêtes" (plist-get (rary-panel) :title)))
    ;; The worlds with a next step first, then by title; each world once.
    (should (equal '("Article" "Conte" "Bilan") (tadidy-test--labels 'do)))
    (let ((row (tadidy-test--option 'do "Article")))
      (should (equal "1/3" (plist-get row :badge)))
      (should (equal "1 h 50 · Prochaine étape : Preuve · ven. 11 décembre" (plist-get row :detail))))
    (should (equal "Prochaine étape : Début" (plist-get (tadidy-test--option 'do "Conte") :detail)))
    (should (equal "Accompli" (plist-get (tadidy-test--option 'do "Bilan") :detail)))
    (should (equal "1/1" (plist-get (tadidy-test--option 'do "Bilan") :badge)))
    (rary-hide-panel)
    ;; A world with no object is not complete.
    (write-region "#+TITLE: Zéro\n#+TADIDY_ROOM: world\n" nil (expand-file-name "zero.org" tadidy-rooms-directory))
    (tadidy-quests)
    (should (equal "Aucun objet" (plist-get (tadidy-test--option 'do "Zéro") :detail)))
    ;; Choose a row: the world opens, the player goes to the next step.
    (tadidy-test--press 'run 'do article)
    (should-not (rary-panel))
    (should (tadidy--in-world-p))
    (should (equal article (plist-get (car tadidy--places) :source)))
    (should (equal "Preuve" (plist-get (tadidy--item tadidy--at) :title)))
    ;; The key and the menus.
    (should (eq 'tadidy-quests (key-binding (kbd "Q"))))
    (tadidy--to-road)
    (tadidy--menu nil 0 0)
    (should (tadidy-test--option 'do "Quêtes…"))
    (rary-hide-panel)
    (tadidy--enter (list :kind 'sewer))
    (tadidy--menu nil 0 0)
    (should (tadidy-test--option 'do "Quêtes…"))
    (tadidy-test--press 'run 'do 'quests)
    (should (equal "Quêtes" (plist-get (rary-panel) :title)))
    (rary-hide-panel)))

(ert-deftest tadidy-growth-test-no-quest ()
  (tadidy-rooms-test--with-game
    (tadidy-quests)
    (should (equal "Quêtes" (plist-get (rary-panel) :title)))
    (should (equal "Aucune quête" (plist-get (car (tadidy-test--items)) :text)))
    (should (equal '("Nouvelle quête…") (mapcar (lambda (b) (plist-get b :label)) (plist-get (rary-panel) :buttons))))
    (tadidy-test--press 'new)
    (should (equal "Créer" (plist-get (rary-panel) :title)))
    (should (eq 'project (plist-get (tadidy-test--item 'kind) :value)))
    (rary-hide-panel)))

;;;; The card of the play beside its object

(defconst tadidy-growth-test--play
  "#+TITLE: Scène
#+TADIDY_ROOM: world
* Haut
:PROPERTIES:
:TADIDY_X: 600
:TADIDY_Y: -330
:TADIDY_ASSET: palace-obj-tableau
:TADIDY_SHOW: board
:END:
Un.

Deux.

Trois.

Quatre.

Cinq.

Six.
* Droite
:PROPERTIES:
:TADIDY_X: 1050
:TADIDY_Y: -330
:TADIDY_ASSET: palace-obj-tableau
:END:
Texte.
"
  "A world with a board high on the wall, and a picture at its right.")

(defun tadidy-growth-test--card ()
  "Return the card of the play as a plist (:x :y :w :h)."
  (let ((n (rary-node "play-card")))
    (list :x (rary-node-x n) :y (rary-node-y n) :w (rary-node-w n) :h (rary-node-h n))))

(ert-deftest tadidy-growth-test-card-side ()
  (cl-letf (((symbol-function 'tadidy--camera-target) (lambda (&rest _) (list 0.0 -800.0 1.0))))
    ;; No room above: the card goes at the left, where no object is.
    (tadidy-rooms2-test--with-room "scene.org" tadidy-growth-test--play
      (tadidy-world-test--enter room)
      (tadidy-play)
      (let ((card (tadidy-growth-test--card))
            (haut (tadidy--item (tadidy-growth-test--title-id "Haut"))))
        (should (<= (+ (plist-get card :x) (plist-get card :w)) (plist-get haut :x)))
        (dolist (id (tadidy--world-ids))
          (should-not (tadidy-growth-test--overlap-p card (tadidy--item id))))
        (should (= 1 (length (plist-get tadidy--play :pages)))))
      (tadidy-play-stop))
    ;; An object at the left too: the card stays above, with fewer lines on a page.
    (tadidy-rooms2-test--with-room "scene.org"
        (concat tadidy-growth-test--play
                "* Gauche\n:PROPERTIES:\n:TADIDY_X: 250\n:TADIDY_Y: -330\n:TADIDY_ASSET: palace-obj-tableau\n:END:\n")
      (tadidy-world-test--enter room)
      (tadidy-play)
      (let ((card (tadidy-growth-test--card))
            (haut (tadidy--item (tadidy-growth-test--title-id "Haut"))))
        (should (<= (+ (plist-get card :y) (plist-get card :h)) (plist-get haut :y)))
        (dolist (id (tadidy--world-ids))
          (should-not (tadidy-growth-test--overlap-p card (tadidy--item id))))
        (should (< 1 (length (plist-get tadidy--play :pages))))
        (should (< (plist-get tadidy--play :rows) 6)))
      ;; The next page keeps the place.
      (tadidy-play-next)
      (should (equal "Haut" (tadidy-play-test--title)))
      (should (= 1 (plist-get tadidy--play :page)))
      (tadidy-play-stop))
    ;; At the right of the view, the card above a low object goes above
    ;; the tall bookcase at its left too: it does not cover it.
    (tadidy-rooms2-test--with-room "scene.org"
        "#+TITLE: Scène
#+TADIDY_ROOM: world
* Clé
:PROPERTIES:
:TADIDY_X: 1450
:TADIDY_Y: 0
:TADIDY_ASSET: palace-obj-cle
:END:
Ouvrez votre plan avec M-x tadidy-world.
* Preuve
:PROPERTIES:
:TADIDY_X: 1150
:TADIDY_Y: 0
:TADIDY_ASSET: home-bibliotheque
:END:
"
      (tadidy-world-test--enter room)
      (tadidy-play)
      (should (equal "Clé" (tadidy-play-test--title)))
      (let ((card (tadidy-growth-test--card))
            (books (tadidy--item (tadidy-growth-test--title-id "Preuve"))))
        (should (tadidy-growth-test--overlap-p (list :x (plist-get card :x) :y -1000 :w (plist-get card :w) :h 2000)
                                               books))
        (should-not (tadidy-growth-test--overlap-p card books)))
      (tadidy-play-stop))))

;;; tadidy-growth-test.el ends here
