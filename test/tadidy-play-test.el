;;; tadidy-play-test.el --- Tests of the play of a world  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests of the play of a world: the content of a section, the
;; pages, the ways to present (from the drawing and from TADIDY_SHOW),
;; the keys and the clicks of the play, the dim layer, the card « Fin »,
;; « Publier… » and the chips « Présentation » of the object panel.
;; Run with "make test", after test/tadidy-test.el,
;; test/tadidy-life-test.el, test/tadidy-rooms-test.el,
;; test/tadidy-rooms2-test.el, test/tadidy-world-test.el and
;; test/tadidy-clock-test.el: the tests use their macros.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'tadidy)

(defconst tadidy-play-test--world
  "#+TITLE: Atlas
#+TADIDY_ROOM: world
* Un
:PROPERTIES:
:TADIDY_X: 300
:TADIDY_Y: 0
:TADIDY_ASSET: person
:END:
Première ligne.
* Deux
:PROPERTIES:
:TADIDY_X: 600
:TADIDY_Y: 0
:TADIDY_ASSET: palace-obj-coffre
:TADIDY_SHOW: scroll
:END:
* Trois
:PROPERTIES:
:TADIDY_X: 900
:TADIDY_Y: 0
:TADIDY_ASSET: palace-obj-coffre
:TADIDY_SHOW: open
:END:
- élément 1
- élément 2
- élément 3
- élément 4
- élément 5
- élément 6
- élément 7
- élément 8
- élément 9
- élément 10
* Quatre
:PROPERTIES:
:TADIDY_X: 1200
:TADIDY_Y: 0
:TADIDY_ASSET: cave-rock
:END:
Texte de quatre.
"
  "The world of the tests: a person, a chest with a parchment, a chest
with two pages, a rock.")

(defconst tadidy-play-test--section
  "* Titre *gras* avec [[https://example.org][lien]]
SCHEDULED: <2026-10-08 Thu>
:PROPERTIES:
:TADIDY_X: 10
:END:
#+CAPTION: légende
Un paragraphe *gras*, /italique/, =code=, ~verbe~, _souligné_ et +barré+
sur deux lignes avec [[https://orgmode.org][Org]].
:LOGBOOK:
CLOCK: [2026-10-02 Fri 14:00]--[2026-10-02 Fri 14:20] =>  0:20
:END:
# Un commentaire.

- point un
  suite du point
+ point deux
1. premier
2) second
- [ ] à faire
- [X] fait
Voir [[file:img.png]] ici.
* Relatif
[[./sous/b.svg]]
Texte.
* Absent
[[file:absent.png]]
* Vide
:PROPERTIES:
:TADIDY_X: 10
:END:
* Fin
"
  "The headings of the tests of the content of a section.")

(defmacro tadidy-play-test--with-file (&rest body)
  "Run BODY with the buffer `buf' of an Org file of `tadidy-play-test--section'.
The directory of the file has img.png and sous/b.svg.  The function
`marker' returns the marker of a heading by its title."
  (declare (indent 0))
  `(let* ((dir (make-temp-file "tadidy-play-" t))
          (file (expand-file-name "plan.org" dir)))
     (make-directory (expand-file-name "sous" dir))
     (write-region "png" nil (expand-file-name "img.png" dir))
     (write-region "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 20 10\"/>" nil
                   (expand-file-name "sous/b.svg" dir))
     (write-region tadidy-play-test--section nil file)
     (let ((buf (find-file-noselect file)))
       (unwind-protect
           (cl-flet ((marker (title)
                       (with-current-buffer buf
                         (org-with-wide-buffer
                          (goto-char (point-min))
                          (re-search-forward (concat "^\\* " (regexp-quote title)))
                          (point-marker)))))
             ,@body)
         (kill-buffer buf)
         (delete-directory dir t)))))

(defun tadidy-play-test--card ()
  "Return the markup of the card of the play, or nil."
  (and (rary-node "play-card") (rary-node-text (rary-node "play-card"))))

(defun tadidy-play-test--title ()
  "Return the title of the current object of the play."
  (plist-get (tadidy--item (nth (plist-get tadidy--play :i) (tadidy--world-ids))) :title))

;;;; The content of a section

(ert-deftest tadidy-play-test-section ()
  (tadidy-play-test--with-file
    (pcase-let ((`(,title ,lines ,image) (tadidy--play-section (marker "Titre"))))
      ;; Links as their description, no emphasis markers.
      (should (equal "Titre gras avec lien" title))
      ;; No planning line, drawer, #+ line or comment; a paragraph is one line.
      (should (equal '("Un paragraphe gras, italique, code, verbe, souligné et barré sur deux lignes avec Org."
                       ""
                       "• point un suite du point" "• point deux" "• premier" "• second"
                       "[ ] à faire" "[X] fait" "Voir ici.")
                     lines))
      ;; The first image link is the image, and not text.
      (should (equal (expand-file-name "img.png" dir) image)))
    ;; A path relative to the Org file.
    (should (equal (list "Relatif" '("Texte.") (expand-file-name "sous/b.svg" dir))
                   (tadidy--play-section (marker "Relatif"))))
    ;; A missing file: no image, no error, and no text.
    (should (equal '("Absent" nil nil) (tadidy--play-section (marker "Absent"))))
    (should (equal '("Vide" nil nil) (tadidy--play-section (marker "Vide"))))))

(ert-deftest tadidy-play-test-pages ()
  ;; The lines wrap at the spaces; a list item hangs after its bullet.
  (should (equal '("un deux" "trois") (tadidy--play-wrap "un deux trois" 8)))
  (should (equal '("• un deux" "  trois") (tadidy--play-wrap "• un deux trois" 9)))
  (should (equal '("") (tadidy--play-wrap "" 10)))
  ;; Pages of N lines; a page does not start with an empty line.
  (should (equal '(("a" "b") ("c")) (tadidy--play-pages '("a" "b" "" "c") 10 2)))
  (should (equal '(nil) (tadidy--play-pages nil 10 6))))

(ert-deftest tadidy-play-test-way ()
  (should (eq 'full (tadidy--play-show-value " Full ")))
  (should-not (tadidy--play-show-value "danse"))
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-play-test--world
    (tadidy-world-test--enter room)
    ;; The drawing gives the way; TADIDY_SHOW wins.
    (should (equal '(bubble scroll open board)
                   (mapcar (lambda (title) (tadidy--play-way (tadidy--item (tadidy-rooms-test--item title))))
                           '("Un" "Deux" "Trois" "Quatre"))))
    ;; The popover gives a way that is not automatic.
    (should (equal "Section vide · Parchemin"
                   (plist-get (tadidy--item (tadidy-rooms-test--item "Deux")) :subtitle)))
    (should (equal "Première ligne." (plist-get (tadidy--item (tadidy-rooms-test--item "Un")) :subtitle)))))

;;;; The play

(ert-deftest tadidy-play-test-keys ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-play-test--world
    (tadidy-world-test--enter room)
    (should (= 1.0 tadidy--dim))
    ;; P in a world: the play, from the first object.
    (tadidy-walk)
    (should tadidy--play)
    (should-not tadidy--review)
    (should (equal "Un" (tadidy-play-test--title)))
    (should (tadidy-test--player-on (tadidy-rooms-test--item "Un")))
    ;; A bubble with the section; the room is lit.
    (should (string-search "Première ligne." (tadidy-play-test--card)))
    (should (eq 'bubble-left (plist-get (rary-node-style (rary-node "play-card")) :silhouette)))
    (should (= 0.0 tadidy--dim))
    (should-not (tadidy-clock-test--dim-p))
    (should (equal "1 / 4 · Un · → suivant · ← précédent · Espace page · Échap fin"
                   (tadidy--place-help-line)))
    ;; The keys of the play are above the keys of the game; the other keys do nothing.
    (should (eq 'tadidy-play-next (key-binding (kbd "<right>"))))
    (should (eq 'tadidy-play-space (key-binding (kbd "SPC"))))
    (should (eq 'tadidy-play-stop (key-binding (kbd "<escape>"))))
    (should (eq 'ignore (key-binding (kbd "t") t)))
    (should (eq 'tadidy-mouse-down (key-binding [down-mouse-1])))
    ;; → : the next object, a parchment with « Section vide ».
    (tadidy-play-next)
    (should (equal "Deux" (tadidy-play-test--title)))
    (should (string-search "Section vide" (tadidy-play-test--card)))
    (should (rary-node "play-roll-top"))
    (should (equal "2 / 4 · Deux · → suivant · ← précédent · Espace page · Échap fin"
                   (tadidy--place-help-line)))
    ;; Space: the next object, a card that opens, with two pages.
    (tadidy-play-space)
    (should (equal "Trois" (tadidy-play-test--title)))
    (should-not (rary-node "play-roll-top"))
    (should (= 2 (length (plist-get tadidy--play :pages))))
    (should (string-search "élément 1" (tadidy-play-test--card)))
    (should (string-search "1/2" (rary-node-text (rary-node "play-page"))))
    ;; Space: the next page.  ← : the page before, then the object before.
    (tadidy-play-space)
    (should (equal "Trois" (tadidy-play-test--title)))
    (should (string-search "élément 10" (tadidy-play-test--card)))
    (should (string-search "2/2" (rary-node-text (rary-node "play-page"))))
    (tadidy-play-previous)
    (should (= 0 (plist-get tadidy--play :page)))
    (tadidy-play-next)
    (should (= 1 (plist-get tadidy--play :page)))
    (tadidy-play-previous)
    (tadidy-play-previous)
    (should (equal "Deux" (tadidy-play-test--title)))
    ;; ← on the first object, first page: nothing changes.
    (tadidy-play-previous)
    (tadidy-play-previous)
    (should (equal "Un" (tadidy-play-test--title)))
    (let ((inhibit-message t))
      (tadidy-play-previous))
    (should (equal "Un" (tadidy-play-test--title)))
    ;; A click on another object: the play goes to it, on its first page.
    (let ((id (tadidy-rooms-test--item "Trois")))
      (cl-letf (((symbol-function 'rary--event-xy) (lambda (_) '(10 . 10)))
                ((symbol-function 'rary-hit) (lambda (&rest _) (list 'node id 'body))))
        (tadidy-mouse-down nil)))
    (should (equal "Trois" (tadidy-play-test--title)))
    (should (= 0 (plist-get tadidy--play :page)))
    ;; Échap: the play stops, the card goes, the room is dim again.
    (tadidy-play-stop)
    (should-not tadidy--play)
    (should-not (rary-node "play-card"))
    (should (= 1.0 tadidy--dim))
    (should (tadidy-clock-test--dim-p))
    (should (string-search "jouer" (tadidy--place-help-line)))
    (should (eq 'tadidy-right (key-binding (kbd "<right>"))))))

(ert-deftest tadidy-play-test-start-near ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-play-test--world
    (tadidy-world-test--enter room)
    ;; Near an object: the play starts there.
    (tadidy-rooms-test--stand (tadidy-rooms-test--item "Quatre"))
    (tadidy-play)
    (should (equal "Quatre" (tadidy-play-test--title)))
    ;; A board: the lines are bullets.
    (should (string-search "• Texte de quatre." (tadidy-play-test--card)))
    ;; RET opens the section in Org and stops the play.
    (let ((game (current-buffer))
          opened)
      (cl-letf (((symbol-function 'tadidy--world-open) (lambda (id) (setq opened id))))
        (tadidy-play-open))
      (should (equal (tadidy-rooms-test--item "Quatre") opened))
      (should-not (buffer-local-value 'tadidy--play game)))))

(ert-deftest tadidy-play-test-end ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-play-test--world
    (tadidy-world-test--enter room)
    (let ((game (current-buffer)))
      (tadidy-rooms-test--stand (tadidy-rooms-test--item "Quatre"))
      (tadidy-play)
      ;; After the last object: the card « Fin ».
      (tadidy-play-next)
      (should-not tadidy--play)
      (should (equal "Fin" (plist-get (rary-panel) :title)))
      (should (equal "Atlas" (plist-get (rary-panel) :subtitle)))
      (should (equal '("Rejouer" "Publier…" "Fermer")
                     (mapcar (lambda (b) (plist-get b :label)) (plist-get (rary-panel) :buttons))))
      ;; Rejouer: the play starts again at the first object.
      (tadidy-test--press 'again)
      (should tadidy--play)
      (should (equal "Un" (tadidy-play-test--title)))
      (tadidy-play-stop)
      ;; Publier… runs the export of Org in the buffer of the world.
      (let (exported)
        (cl-letf (((symbol-function 'org-export-dispatch) (lambda (&rest _) (setq exported (current-buffer)))))
          (tadidy--play-end)
          (tadidy-test--press 'publish)
          (should (eq (find-buffer-visiting room) exported))
          (set-buffer game)
          ;; The menu of the background has it too.
          (tadidy--menu nil 0 0)
          (should (equal "Exporter avec Org" (plist-get (tadidy-test--option 'do "Publier…") :detail)))
          (setq exported nil)
          (tadidy-test--press 'run 'do 'publish)
          (should (eq (find-buffer-visiting room) exported))))
      (set-buffer game)
      (let ((ignore-window-parameters t))
        (delete-other-windows)))))

(ert-deftest tadidy-play-test-palace ()
  ;; In a palace, P is the free walk, and the menu has Promenade libre.
  (tadidy-rooms2-test--with-room "memoire.org" tadidy-rooms2-test--palace
    (tadidy-rooms2-test--enter room 'palace)
    (tadidy--palace-fill room '("Un" "Deux" "Trois"))
    (let (walked)
      (cl-letf (((symbol-function 'tadidy--palace-tour) (lambda () (setq walked t))))
        (tadidy-walk))
      (should walked))
    (should-not tadidy--play)
    (should-error (tadidy-play) :type 'user-error)
    (tadidy--menu nil 0 0)
    (should (tadidy-test--option 'do "Promenade libre"))
    (should-not (tadidy-test--option 'do "Jouer"))
    (should-not (tadidy-test--option 'do "Publier…"))
    (rary-hide-panel)
    ;; The object panel has no row Présentation.
    (tadidy--object-panel nil nil (tadidy-rooms-test--item "Lettre"))
    (should-not (tadidy-test--item 'show))
    (rary-hide-panel)))

(ert-deftest tadidy-play-test-menu ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-play-test--world
    (tadidy-world-test--enter room)
    (tadidy--menu nil 0 0)
    (should-not (tadidy-test--option 'do "Promenade libre"))
    (let ((play (tadidy-test--option 'do "Jouer")))
      (should (equal "Présenter les sections une à une" (plist-get play :detail)))
      (should (equal "P" (plist-get play :badge))))
    (tadidy-test--press 'run 'do 'walk)
    (should tadidy--play)
    (tadidy-play-stop)))

(ert-deftest tadidy-play-test-typewriter ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-play-test--world
    (tadidy-world-test--enter room)
    (tadidy-test--with-clock
      (tadidy-play)
      (dotimes (_ 100)
        (unless (plist-get tadidy--play :shown)
          (tadidy-life-test--run-anims 0.1)))
      (should (plist-get tadidy--play :shown))
      ;; The bubble types its text: Space shows all at once.
      (should (< (plist-get tadidy--play :u) 1.0))
      (should-not (string-search "Première ligne." (tadidy-play-test--card)))
      (tadidy-play-space)
      (should (= 1.0 (plist-get tadidy--play :u)))
      (should (string-search "Première ligne." (tadidy-play-test--card)))
      (should (equal "Un" (tadidy-play-test--title)))
      (tadidy-play-stop)
      (setq rary--anims nil))))

;;;; The object panel

(ert-deftest tadidy-play-test-panel ()
  (tadidy-rooms2-test--with-room "atlas.org" tadidy-play-test--world
    (tadidy-world-test--enter room)
    (tadidy--object-panel nil nil (tadidy-rooms-test--item "Quatre"))
    (should (equal '("Auto" "Bulle" "Ouvrir" "Parchemin" "Tableau" "Plein écran")
                   (tadidy-test--labels 'show)))
    (should (eq 'auto (plist-get (tadidy-test--item 'show) :value)))
    ;; Enregistrer writes TADIDY_SHOW with the other changes, in one undo step.
    (tadidy-test--press 'save 'title "Quatre bis" 'show 'full)
    (should (string-search "* Quatre bis\n:PROPERTIES:\n:TADIDY_X: 1200\n:TADIDY_Y: 0\n:TADIDY_ASSET: cave-rock\n:TADIDY_SHOW: full\n:END:"
                           (tadidy-rooms2-test--text room)))
    (should (eq 'full (tadidy--play-way (tadidy--item (tadidy-rooms-test--item "Quatre bis")))))
    (tadidy-undo)
    (should (equal tadidy-play-test--world (tadidy-rooms2-test--text room)))
    ;; Auto removes it.
    (tadidy--object-panel nil nil (tadidy-rooms-test--item "Deux"))
    (should (eq 'scroll (plist-get (tadidy-test--item 'show) :value)))
    (tadidy-test--press 'save 'show 'auto)
    (should-not (string-search "TADIDY_SHOW: scroll" (tadidy-rooms2-test--text room)))
    (tadidy-undo)
    (should (equal tadidy-play-test--world (tadidy-rooms2-test--text room)))
    ;; Créer writes it too.
    (tadidy--object-panel 1500 0)
    (tadidy-test--press 'create 'title "Cinq" 'show 'bubble)
    (should (string-search "* Cinq\n:PROPERTIES:\n:TADIDY_X: " (tadidy-rooms2-test--text room)))
    (should (string-search ":TADIDY_SHOW: bubble\n:END:" (tadidy-rooms2-test--text room)))
    (tadidy-undo)
    (should (equal tadidy-play-test--world (tadidy-rooms2-test--text room)))))

(provide 'tadidy-play-test)
;;; tadidy-play-test.el ends here
