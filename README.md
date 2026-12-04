<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/logo/tadidy-logo-dark.svg">
    <img src="docs/logo/tadidy-logo-light.svg" alt="Tadidy, your Org agenda as a platform game" width="420">
  </picture>
</p>

<p align="center">
  <b>Walk through your Org agenda.</b><br>
  A 2D platform game in Emacs, where each move is a real Org command.
</p>

<p align="center">
  <a href="https://github.com/donovan-ratefison/tadidy/releases/latest"><img src="https://img.shields.io/github/v/release/donovan-ratefison/tadidy?color=3B3F5C" alt="Latest release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0--or--later-3B3F5C" alt="License: GPL-3.0-or-later"></a>
  <img src="https://img.shields.io/badge/Emacs-32%20with%20canvas-3B3F5C" alt="Emacs 32 with canvas">
  <a href="https://github.com/donovan-ratefison/rary"><img src="https://img.shields.io/badge/engine-rary-3B3F5C" alt="Engine: rary"></a>
</p>

<p align="center">English · <a href="README.fr.md">Français</a></p>

## See it

<p align="center">
  <a href="docs/tadidy.mp4"><img src="docs/tadidy.gif" alt="Tadidy: the habit fountain moves, the character runs, jumps on a platform and lands, a done entry sends confetti, a completed day sends fireworks, then the camera shows the week" width="720"></a>
</p>

<p align="center">
  <a href="https://donovan-ratefison.github.io/tadidy/">Website</a> · <a href="docs/tadidy.mp4">Watch the full film (60 s, MP4)</a>: the run and the jump, a done entry,<br>
  a rescheduled entry, the night, midnight, a completed day, the week and the month.
</p>

## What Tadidy is

Your agenda becomes a landscape. Each day is a stretch of an endless
road, from the morning to the night. Each entry stands at its time,
with an image that tells what it is: a phone for a call, a person for
a meeting, a chest for a task, a monster for a heavy task. You run
along the road and act on what you meet.

Tadidy has no database. It reads your Org files, and each action runs
a real Org command on them: `t` runs `org-todo`, a drag runs
`org-schedule`, `c` runs `org-capture`. The echo area names the Org
key each time, so the game teaches Org while you plan. Close the game,
and your agenda is the same plain text as before.

Tadidy is for Org users who want to see their days, and for people
who want a friendly way into Emacs and Org.

**Status: experimental.** Tadidy needs a development build of Emacs 32
with the canvas image type. The install script of
[rary](https://github.com/donovan-ratefison/rary), the engine that
draws the scene, builds one. The texts of the game are in French: this
README gives the French labels in quotes, with an English translation
in parentheses the first time.

## Contents

- [What you can do](#what-you-can-do)
- [See it without an install](#see-it-without-an-install)
- [Install](#install)
- [First start](#first-start)
- [Quick start](#quick-start)
- [Create](#create)
- [Keys and mouse](#keys-and-mouse)
- [Org keys in Tadidy](#org-keys-in-tadidy)
- [Endless road](#endless-road)
- [How to read the scene](#how-to-read-the-scene)
- [Read the day at a glance](#read-the-day-at-a-glance)
- [Movement and keyboard](#movement-and-keyboard)
- [Toolbar](#toolbar)
- [Rituals and the sky of tasks](#rituals-and-the-sky-of-tasks)
- [The Org clock](#the-org-clock)
- [Secret rooms](#secret-rooms)
- [Week view](#week-view)
- [Month view](#month-view)
- [Entry sheet](#entry-sheet)
- [Entry editor](#entry-editor)
- [Toasts and undo](#toasts-and-undo)
- [Date panel](#date-panel)
- [Add with a right click](#add-with-a-right-click)
- [Delete and archive](#delete-and-archive)
- [Size and marks](#size-and-marks)
- [Image of each entry](#image-of-each-entry)
- [Wins and completed days](#wins-and-completed-days)
- [Living world](#living-world)
- [Daylight](#daylight)
- [Live update](#live-update)
- [Your own images](#your-own-images)
- [Settings](#settings)
- [Performance](#performance)
- [How it works](#how-it-works)
- [Development](#development)
- [Known limits](#known-limits)
- [License](#license)

## What you can do

- **Walk through your days.** Each entry of the agenda is an object on
  an endless road, at its time. The evening of a day continues into
  the morning of the next day. The character runs, jumps and climbs
  ladders.
- **Act with the real Org commands.** `t` marks an entry as done
  (`org-todo`), a drag reschedules it (`org-schedule`), `c` adds an
  entry (`org-capture`). Each time, a toast confirms the action with
  an « Annuler » (Undo) button, and the message gives the Org key.
- **Create a task, a project or an article.** `n` opens the panel
  « Créer » (Create). See [Create](#create).
- **Add at the right place.** Right click on the ground, then the tile
  « Tâche » (Task): the time is the time of that point. A panel on the
  canvas asks the title, the type (call, meeting, habit...) or your own
  image, and the time.
- **Delete, enlarge, mark, undo.** `Suppr` deletes an entry
  (`org-cut-subtree`). The handle changes the size of an object. `*`
  gives it a mark to show it in the day. `C-/` undoes the last action
  in Org, `C-?` does it again.
- **See what is done.** A done entry becomes a golden win with
  sparkles. The last entry of a day sends fireworks: the day is
  complete.
- **See the large picture.** The week view and the month view show the
  important objects, the load of each day and the completed days.
- **Plan in the morning, close in the evening.** The tasks with no date
  float high in the sky: drag one to the road to plan it. `r` opens
  « Votre journée » (Your day) in the morning and goes through the
  open entries of the day in the evening. `M` moves all the late
  tasks at once.

| The road of the day | The night |
|---|---|
| ![The road on Monday: the habit pen, a platform with Zoé, the monster of a heavy task, the restaurant, the clinic, clouds and the toolbar](docs/route.png) | ![After 19:30, the sky becomes night blue, the stars come out, then the dawn of the next day comes at the right](docs/nuit.png) |
| **A win and its sparkles** | **The confetti of a done entry** |
| ![The done chest is larger, golden, with a pennant. The popover says « Fait à 06:38 » (Done at 06:38)](docs/victoire.png) | ![Stars and confetti burst from the chest that the character just marked as done](docs/confettis.png) |
| **The hover popover** | **The floating editor of rary** |
| ![The popover of the monster: « Migration base de données » (Database migration), 10:00-12:00, and the buttons Fait (Done), Replanifier (Reschedule) and Ouvrir (Open)](docs/survol.png) | ![The sheet of the entry « Déjeuner » (Lunch): title, time, duration, place, priority, tags, the drawings in colour, size and mark, with the buttons Fait (Done), Org brut (Raw Org), Annuler (Cancel) and Enregistrer (Save)](docs/editeur.png) |
| **The toolbar and its tooltip** | **The creation panel** |
| ![The tooltip of the Agenda button: « Agenda du jour (a) · Dans Org : M-x org-agenda a » (Agenda of the day (a), in Org: M-x org-agenda a)](docs/barre.png) | ![The creation panel « Nouvelle entrée » (New entry): a title field, the types, the habits, your images and the time](docs/menu.png) |
| **The week view** | **The month view** |
| ![The 7 days of the week with their objects, the weather of their load, a gauge and the crown of a completed day](docs/semaine.png) | ![The month of December as tiles: each day shows its important objects, its weather and its gauge](docs/mois.png) |
| **The dark theme** | **The completed day** |
| ![The road in the dark theme: the character on the platform with Zoé and its bubble](docs/sombre.png) | ![The banner « Journée accomplie » (Day complete), the fireworks and the golden star below the date](docs/journee.png) |

## See it without an install

[![The film of make showcase: a done entry and its confetti](docs/tadidy-poster.png)](docs/tadidy.mp4)

These commands do not change your Org files, except `make play`. They
need Emacs 32 with canvas and the rary repository (see
[Install](#install)). Give their paths to `make`:

```sh
make showcase EMACS=~/.local/opt/emacs-canvas/bin/emacs RARY=~/rary
```

To not type them again, write them in a file `config.mk` at the root
of the repository (git ignores it):

```make
EMACS = ~/.local/opt/emacs-canvas/bin/emacs
RARY = ~/rary
ORG_FILES = ~/notes/agenda.org ~/notes/tasks.org
```

With no setting, `EMACS` is `emacs`, `RARY` is `../rary` and
`ORG_FILES` (used by `make play`) is `~/org/agenda.org`.

- `make showcase`: opens a clean Emacs and plays a film of about
  4 minutes 20 on a sample agenda (`demo/demo.org`): animated objects,
  run and jump, reaction of an object, done entry, zoom, marks, size
  with the handle, delete, night, midnight, completed day, week view
  and month view. A pointer shows each click on its target, key caps
  show each key, and a subtitle in the game explains each step. Each
  step stays until you can read its subtitle. The foot of the subtitle
  shows the step, the number of steps and the keys of the film:
  `Space` pauses the film or plays it again, `→` goes to the next
  step at once (one step in pause), `←` goes back to the step before,
  and `Escape` or `q` stops the film. Another key or a click stops the
  film and lets you play.
- `make showcase THEME=modus-vivendi`: the same film in a dark theme.
- `make shots`: plays the film with no visible window (a private Xvfb
  server) and writes PNG screenshots to `out/`, in the light and the
  dark theme. It needs `Xvfb`, `import` (ImageMagick) and `xdotool`.
- `make showcase-hidden-room`: plays a film of about 3 minutes 15 on the
  secret rooms: the sewer, the memory palace, the project district,
  the workshop of an entry and the cave of a secret entry, with the
  same keys of the film. See [Secret rooms](#secret-rooms).
- `make shots-hidden-room`: plays this film with no visible window and
  writes a screenshot of each step to `out/salles/`, in the light and
  the dark theme.
- `make showcase-memory-palace`: plays a film of about 7 minutes
  on the memory palace, with the real commands and the same keys of
  the film: a new room from the template Chambre, its decor changed
  to Vide and back to Sauge with the undo, its furniture moved,
  deleted and changed, the catalogue, a column of the category Palais,
  an imported image, memories, fill from Org, walk, review, undo and
  redo, a room saved as a template, palace of the day. See
  [The memory palace](#the-memory-palace). `make shots-memory-palace`
  writes a screenshot of each step to `out/palais/`.
- `make showcase-world`: plays a film of about 3 minutes 30 on the
  demo world `rooms/article.org`, with the same keys of the film. The
  film adds the entry « Écrire l'article » at 16:00 to its copy of the
  demo. It starts with the panel « Créer » and the menu of the day in
  tiles. Then it shows the herald, the dim world and the Org chord of the
  time bar, the clock-in, the red thread, the mode Construire, « Le
  monde grandit », the section in the Org window, « Monde accompli »,
  the play in the five ways, « Le chrono tourne » and the quest board.
  See [Worlds](#worlds). `make shots-world` writes a screenshot of
  each numbered step to `out/monde/`, in the light and the dark theme.
- `make bench`: measures the smoothness with no visible window. See
  [Performance](#performance).
- `make play`: opens Tadidy on your Org files, with no film. The list
  comes from `ORG_FILES`. The keys `t` and `c`, the drag and the
  editor write to these files.

`make showcase`, `make showcase-hidden-room`,
`make showcase-memory-palace`, `make showcase-world`, `make shots`,
`make shots-hidden-room`, `make shots-memory-palace`,
`make shots-world` and `make play` first build the rary
module (`make build` in rary, with cargo). `make bench` uses the
module as it is. All of them compile the Lisp files of rary into
`out/elc` and the Lisp files of Tadidy in the repository, then delete
these compiled files at the end.

## Install

Tadidy needs three things:

- Emacs 32 built with the canvas image type;
- the package [rary](https://github.com/donovan-ratefison/rary) with
  the calendar item of panels (with its action `month`),
  `rary-appearance-changed-hook`, the progress of the film guide
  `rary-guide-progress` and the panel buttons with `:stay` (commit
  `aa887e8` or later), with its compiled
  module `rary-core`;
- files in `org-agenda-files`.

### 1. Emacs 32 with canvas and rary

The rary script builds the two, on Debian 12 or Ubuntu 22.04 and
later. It needs `git`, `sudo` and Rust 1.92 or later:

```sh
git clone https://github.com/donovan-ratefison/rary && cd rary && scripts/install.sh --deps
```

The script installs Emacs into `~/.local/opt/emacs-canvas`. It does
not touch the Emacs of your system. It builds the module
`rary-core.so`. The [rary README](https://github.com/donovan-ratefison/rary#install)
gives the details, the update and the removal.

### 2. Tadidy

Clone this repository, for example into `~/tadidy`. In the Emacs with
canvas:

```elisp
(add-to-list 'load-path "~/rary")
(add-to-list 'load-path "~/tadidy")
(require 'tadidy)
```

Compile the Lisp files of rary and Tadidy. Interpreted code makes
three times more garbage at each frame: the garbage collection then
makes the game stutter. Compile them again after each update:

```sh
~/.local/opt/emacs-canvas/bin/emacs -Q --batch -L ~/rary -L ~/tadidy \
  -f batch-byte-compile ~/rary/rary*.el ~/tadidy/tadidy*.el
```

### 3. Start

`M-x tadidy` opens the current day in the buffer `*tadidy*`. Tadidy
needs a graphic frame. In a terminal, use the Org agenda (`C-c a` when
the key is bound).

`M-x tadidy-world` opens an Org file as a world, with no agenda files.
See [Worlds](#worlds).

## First start

Tadidy reads the files of `org-agenda-files`. A file that does not
exist does not stop the read: Tadidy leaves it out, with no question
from Org, and a toast names it one time in the session
(« Fichier introuvable : NOM », File not found: NAME).

With no file to read, a welcome panel opens:

- « Choisir mes fichiers Org » (Choose my Org files) reads a file in
  the minibuffer and saves it in `org-agenda-files` with
  `customize-save-variable`.
- « Essayer avec la démo » (Try with the demo) opens a copy of
  `demo/demo.org` in a temporary directory. Your settings do not
  change, and the verbs write in the copy.

When a new entry would go to a file that Tadidy does not read (for
example `org-default-notes-file` out of the agenda files), a panel
gives the files that Tadidy reads. Your choice goes in
`tadidy-capture-target`, saved for the next sessions. No new entry
goes out of sight.

At the first start, a guided tour shows in four toasts: walk with the
arrows, open an entry (`RET`), mark it as done (`t`), drag an entry.
Each toast also gives the Org key of the same gesture: « t (Org :
C-c C-t) ». Each step ends when you do its gesture. `Échap` (Escape) or the button
« Passer » (Skip) of the toast ends the tour for good
(`tadidy-tour-done`). The button « Revoir la visite » (See the tour
again) of the key panel (`?`) shows it again. The film of
`make showcase` and the tests show no tour.

## Quick start

1. `M-x tadidy`. The road shows the day from 07:00 to 20:00.
2. Hold `→` to run, press `SPC` to jump. `TAB` takes the character to
   the next entry.
3. `RET` opens the sheet of the entry: title, time, place, drawing...
   `t` marks it as done.
4. Right click on the ground, then click the tile « Tâche » (Task).
   Type the title, choose a type, press `RET`.
5. `n` opens the panel « Créer » (Create): a task, a project, an
   article. See [Create](#create).
6. `+` and `-` zoom, `w` shows the week, `m` the month, `?` all the
   keys.

## Create

The panel « Créer » (Create) makes a task, a project, an article, a
talk, a memory palace or a project district. It also imports an Org
file as a world. A project is a quest: see [The quest
board](#the-quest-board).

<p align="center">
  <img src="docs/creer.png" alt="The panel « Créer » (Create): the tiles Tâche (Task), Projet (Project), Article, Présentation (Talk), Palais (Palace), Quartier (District) and Importer (Import), the fields of the tile, and the buttons Annuler (Cancel) and Créer (Create)" width="500">
</p>

1. Press `n`, or click the button « Créer » (+) of the toolbar.
2. Click a tile. The panel stays: it shows the fields of the tile. The
   name that you typed stays.
3. Type the name, then press `RET`.

| Tile | Fields | « Créer » makes |
|---|---|---|
| Tâche (Task) | Nom (Name) | A `TODO` entry at the time of the character |
| Projet (Project), Article, Présentation (Talk) | Nom, Modèle (Template), Sections (Étapes, Steps, for a project), Salle secrète (Secret room) | A world with a section for each title. The character enters the world |
| Palais (Palace), Quartier (District) | Nom, Salle secrète | A memory palace or a project district. The character enters it |
| Importer (Import) | Fichier (File) | The button is « Importer ». It opens the Org file as a world |

The sections of a new world:

- Type the titles in the field « Sections », with a comma between two
  titles: for example « Introduction, Méthode, Conclusion ». Each
  title is a heading of level 1. In a project, each title is a `TODO`
  heading.
- With an empty field, the world has no section. You add the sections
  in the game: see [Worlds](#worlds).
- A chip « Modèle » (Template) puts the titles of its template in the
  field. You can change them before « Créer ». « Libre » (Free, the
  default) clears the field when it has the titles of a template. The
  templates are in [Make a room](#make-a-room). Your templates come
  after them: see [Worlds](#worlds).
- The toast says « Clic sur un objet : écrire sa section » (Click an
  object: write its section). For a world with no section, it says
  « c : ajouter une section » (c: add a section).

The field « Fichier » (File) of the tile Importer proposes the Org
files that you know: the agenda files, the Org files of
`org-directory` (three levels of directories, 200 files at most) and
the Org files of `recentf`. An empty field gives the error « Choisissez
un fichier Org » (Choose an Org file). A file that is not there gives
« Fichier introuvable » (File not found).

On the road, a world, a palace or a district also gets an entry on
the day, at the time of the character. The entry of a world has its
herald: see [The herald](#the-herald). In the sewer, the room gets no
entry.

`c` stays the quick capture (`org-capture`). In a room, `n` does the
same as `c`.

## Keys and mouse

| Key | Action |
|---|---|
| `→` or `C-f`, `←` or `C-b` | Run while you hold the key. The run starts at full speed |
| `SPC` | Jump. A short press makes a small jump, a long press a high jump |
| `↑` or `C-p` | Climb the ladder. With no ladder: jump |
| `↓` or `C-n` | Go down the ladder, or drop through the platform or the cloud |
| `TAB`, `S-TAB` | Go to the next or the previous entry |
| `RET` | Open the sheet of the current entry. See [Entry sheet](#entry-sheet) |
| `e` | Open the current entry in the floating editor (Org brut, raw Org) |
| `t` | Mark the entry as done (`org-todo`). On a done entry: open it again. See [Wins and completed days](#wins-and-completed-days) |
| `c` | Add an entry at the time of the character (`org-capture`). On a cloud: with no time |
| `n` | The panel « Créer » (Create): a task, a project, an article, a talk or a palace. See [Create](#create). In a room: the same as `c` |
| `Suppr` or `DEL` | Delete the current entry (`org-cut-subtree`). See [Delete and archive](#delete-and-archive) |
| `C-/` or `C-_` | Undo the last action of Tadidy in Org. See [Toasts and undo](#toasts-and-undo) |
| `C-?` or `C-M-_` | Redo the last action that you undid |
| `<`, `>` | Smaller, larger object: the property `TADIDY_SCALE` changes by 0.1 |
| `*` | Next mark: star, important, heart, urgent, none (property `TADIDY_MARK`) |
| `+` or `=`, `-` | Zoom in, zoom out, centered on the character |
| `0` | Go back to the start zoom |
| `g` | Read the day from Org again |
| `f`, `b` | Go to the start of the next or the previous day |
| `.` | Go to today |
| `j` | Go to a date, in the date panel. See [Date panel](#date-panel) |
| `w` | Week view |
| `m` | Month view of the day of the character |
| `a` | Org agenda of the day, in a window next to the game |
| `p` | Outline of the agenda files, in a window next to the game |
| `r` | Ritual of the moment: « Votre journée » (Your day) in the morning, close the day in the evening. See [Rituals and the sky of tasks](#rituals-and-the-sky-of-tasks). In a memory palace: the review, see [Review the palace](#review-the-palace) |
| `P` | In a memory palace: the free walk. In a world: the play, see [Play a world](#play-a-world) |
| `i` | In a world: the preview of the object near the character, see [Preview an object](#preview-an-object) |
| `M` | « Grand ménage » (Big sweep): all the late tasks to today or to tomorrow, in one undo step |
| `Q` | The quest board: your worlds, their progress and their next step. See [The quest board](#the-quest-board) |
| `C-c C-x C-i` or `I` | Clock in on the current entry (`org-clock-in`). See [The Org clock](#the-org-clock) |
| `C-c C-x C-o` or `O` | Clock out (`org-clock-out`) |
| `C-c C-x C-j` or `J` | Go to the clock (`org-clock-goto`) |
| `/` | Search an entry in all the agenda files, by title or tag. See [Read the day at a glance](#read-the-day-at-a-glance) |
| `v` | Show or hide the titles of all the objects. On a `pgtk` Emacs, hold `Alt` to show them |
| `?` | Key panel on the canvas, with the Org key of each command. See [Org keys in Tadidy](#org-keys-in-tadidy) |
| `menu` or `S-F10` | Menu panel of the current entry, or of the day |
| `h` | Full help of the mode |
| `q` | Close the window |

The help line at the bottom of the screen gives the main keys:
« ←→ marcher · SPC sauter · TAB objet suivant · RET ouvrir · t fait ·
n créer · Q quêtes · clic droit : menu » (walk, jump, next object,
open, done, create, quests, right click: menu).

Zoom: `+` and `-` zoom in steps of x 1.15 around the character, from
0.5 to 2.5 times the start zoom. The wheel (with or without `Ctrl`)
does the same around the pointer. The zoom glides in 0.15 s. The
camera keeps the zoom that you chose when the character runs, passes
midnight or changes day. At the smallest zoom, one more `-` or one
more wheel notch opens the week view. In the week view, `+` or the
wheel up goes back to the game. `0` goes back to the start zoom.

The camera always puts the view on a whole pixel of the screen: the
text and the edges of the images stay sharp during the moves.

Mouse:

- Click on an entry: the character goes to it.
- Double click on an entry: the sheet of the entry opens.
- Drag an entry, then release it: the entry is rescheduled. During the
  drag, the target day and time show above the object, for example
  « mar. 1 décembre · 12:00 ». You can grab the
  object, its badge, its sparkles, its mark, its glow, its popover
  (out of the buttons) or the cloud of an entry with no time.
  - The center of the object gives the day and the time, rounded to 5
    minutes. The height does not count: a release on the ground, on a
    platform or in the sky gives the same time. The duration stays.
  - An entry with no time (on a cloud) gets the time of the release.
    To remove the time, use the tile « Sans heure » (No time) in the
    menu panel of the entry (right click).
  - Scheduled entry (`SCHEDULED`): `org-schedule` at the date of the
    day of the release and at the new time. Deadline only:
    `org-deadline`. Meeting (active timestamp): the timestamp takes the
    new time (and the new date on another day), as with `C-c .`.
  - A habit is dragged too. In the hours of a day, it gets a time:
    `org-schedule` keeps the date of its `SCHEDULED` (on its own day),
    the repeater (`.+1d`...) and `:STYLE: habit`. It then stands on the
    road at its time. Released in the habit pen, it loses its time and
    goes back to the pen (as « Sans heure »). The pen holds the
    habits with no time.
  - `Échap` (Escape) during the drag, or a release of another entry in
    the habit pen, changes nothing: the object goes back to its place.
  - A toast says « Replanifié à 15:30 » (Rescheduled to 15:30), with
    « Annuler » (Undo). On another day, it names the day. The message
    gives the Org shortcut, for example « Replanifié à 15:30. Dans
    Org : C-c C-s » (Rescheduled to 15:30. In Org: C-c C-s).
  - You cannot reschedule the character this way, nor a sexp entry or
    a habit with no `SCHEDULED`.
  - A done entry keeps its `CLOSED` line.
- Drag the right end of a duration band (below the ground): the end
  time of the entry changes. See
  [Read the day at a glance](#read-the-day-at-a-glance).
- Drag a cloud of the sky (a task with no date) to the road: the task
  gets a `SCHEDULED` on that day at that time. Released at the height
  of the clouds of the day: a `SCHEDULED` with no time. Drag an entry
  up into the sky: it loses its `SCHEDULED` and its `DEADLINE`. See
  [Rituals and the sky of tasks](#rituals-and-the-sky-of-tasks).
- Double click on the empty ground: the creation panel at this time
  (see [Add with a right click](#add-with-a-right-click)). On a cloud
  or in the sky: an entry with no time. The capture template is
  temporary: your `org-capture-templates` do not change.
- Pointer on an entry: a popover gives the full title, the time, the
  place or the person, and four buttons: Fait (Done, `org-todo`),
  Replanifier (Reschedule: you choose the date in the date panel, the
  time stays), Ouvrir (Open: the sheet) and Supprimer (Delete). The tooltip of
  each button gives its key and the Org key, for example « Supprimer
  (Suppr) · Dans Org : C-c C-x C-w (marche aussi ici) » (Delete
  (Suppr), in Org: C-c C-x C-w, works here too). See
  [Org keys in Tadidy](#org-keys-in-tadidy).
- Pointer on an entry, or selected entry: a round handle shows at the
  top right of the object. Drag it to change the size of the object.
  See [Size and marks](#size-and-marks).
- Click on a badge: the same as a click on its entry.
- Right click on an entry, a badge or the popover: the menu panel of
  the entry, next to it. The actions are tiles: Entrer (Enter, for an
  entry that opens a place), Ouvrir (Open: the sheet), Fait (Done, or
  Rouvrir, Reopen), Replanifier (Reschedule), Sans heure (No time, for
  an entry with a time), Image (the sheet, on its drawings), Salle
  (Room, see [Make a room](#make-a-room)), Archiver (Archive) and
  Supprimer (Delete). Below them, the chips Taille (Size) and Marquer
  (Mark). The foot of the panel gives the keys of the main actions. As
  in a menu, a click on a tile, a size or a mark runs it at once and
  closes the panel. With the keyboard, `←` and `→` select a tile and
  `RET` runs it.
  At other places, a centered panel with three sections: Créer
  (Create), Aller (Go) and Jour (Day). See [Add with a right
  click](#add-with-a-right-click).
- The keys of the game do not move the character while a panel
  shows. `Échap` (Escape) or a click out of the panel closes it.

## Org keys in Tadidy

The keys of Org work in Tadidy too. Use `t` or `C-c C-t`: the two
mark the entry as done. Thus you learn Org while you play.

Tadidy reads the keys of the Org commands when the game or the month
view starts: from `org-mode-map`, from `org-agenda-mode-map` (for the
commands `org-agenda-…`) and from `global-map`. Thus a key that you
give to an Org command in your configuration works too. Each key runs
the command of Tadidy of the table below.

| Org command | Org key (Org 9.8) | In Tadidy |
|---|---|---|
| `org-todo`, `org-agenda-todo` | `C-c C-t`, `t` | Mark as done, or open a done entry again |
| `org-schedule`, `org-agenda-schedule` | `C-c C-s` | Date panel « Replanifier » (Reschedule) |
| `org-deadline`, `org-agenda-deadline` | `C-c C-d` | Date panel « Échéance » (Deadline): `DEADLINE` |
| `org-archive-subtree-default`, `org-archive-subtree`, `org-agenda-archive` | `C-c C-x C-a`, `C-c $`, `C-c C-x C-s`, `$` | Archive |
| `org-cut-special`, `org-cut-subtree`, `org-agenda-kill` | `C-c C-x C-w`, `C-k` | Delete |
| `org-set-tags-command`, `org-agenda-set-tags` | `C-c C-q`, `:` | Sheet, focus on Étiquettes (Tags) |
| `org-priority`, `org-agenda-priority` | `C-c ,`, `,` | Sheet, focus on Priorité (Priority) |
| `org-set-property` | `C-c C-x p` | Sheet |
| `org-edit-special` | `C-c '` | Org brut (raw Org) |
| `org-open-at-point` | `C-c C-o` | Open the first link of the entry. With no link: a message |
| `org-ctrl-c-ctrl-c` | `C-c C-c` | Workshop: toggle the check box. Elsewhere: the sheet |
| `org-insert-heading`, `org-insert-heading-respect-content`, `org-capture` | `C-RET`, your key of `org-capture` | Creation panel |
| `org-move-subtree-up`, `org-metaup` | `M-↑` | Workshop: the floor goes up. Palace: the object goes before the previous object |
| `org-move-subtree-down`, `org-metadown` | `M-↓` | Workshop: the floor goes down. Palace: the object goes after the next object |
| `org-refile`, `org-agenda-refile` | `C-c C-w` | Palace: move the object to another room (menu panel). Elsewhere: a message |
| `org-agenda-later`, `org-agenda-earlier` | `f`, `b` | Next day, previous day (week view: week; month view: month) |
| `org-agenda-goto-today`, `org-agenda-goto-date` | `.`, `j` | Today, go to a date |
| `org-agenda-week-view`, `org-agenda-month-view` | `w` | Week view, month view |
| `org-agenda-redo`, `org-agenda-redo-all` | `r`, `g` | Read Org again. `r` is free in the month view only |
| `org-clock-in`, `org-agenda-clock-in` | `C-c C-x C-i`, `I` | Clock in. See [The Org clock](#the-org-clock) |
| `org-clock-out`, `org-agenda-clock-out` | `C-c C-x C-o`, `O` | Clock out |
| `org-clock-goto`, `org-agenda-clock-goto` | `C-c C-x C-j`, `J` | Go to the clock |

Rule of the conflicts: when Tadidy already uses a key for another
command, the Org key does not work in Tadidy. For example, `r` is the
ritual of the game, and `r` reads the agenda again in Org. A key of
rary that Tadidy refuses (an edit of the board, for example
`C-c C-o`) is not a conflict: the Org key takes it.

What Tadidy shows:

- The message of a verb gives the Org key, and tells when it works
  here too: « Fait. Dans Org : C-c C-t (marche aussi ici) » (Done. In
  Org: C-c C-t, works here too).
- An Org key gives a short message: « C-c C-t : comme dans Org »
  (C-c C-t: as in Org).
- The key panel (`?`) gives on each line the key of Tadidy and the Org
  key that works here too. An Org key in conflict is on a dim line
  « Org seulement » (Org only) below its group.
- The tooltips of the toolbar and of the bubble follow the same rule.
- While a panel shows, the Org keys do nothing, as the other keys.

## Endless road

The days follow each other on an endless road. The evening of a day
continues into the morning of the next day, with no door: you only
run. The date at the top is the date of the day at the center of the
view. It changes when the character passes midnight, and when you pan
the view: drag the background, or Shift + wheel.
The evening sky changes into the dawn of the next day, and the hills
connect.

- Tadidy loads only the day of the character and its two neighbors.
  When the character comes into the last third of its day, the next
  day loads, just after the current frame. A day that is more than two
  days from the character goes away. Thus the memory stays stable on a
  long walk.
- Tadidy does not read a loaded day from Org again while its file does
  not change.
- `f` and `b` take the character to the start of the neighbor day: the
  camera glides to it. `.` and `j` do the same for a loaded day. For a
  far day, the road starts again from this day.
- `TAB` also goes to the next entry of another loaded day.
- A verb (done, reschedule, drag, add) and the live update draw again
  only the days that changed.
- A drag of an entry onto another day moves it to that day, at the
  time of the release.

## How to read the scene

- The first view shows the day from 07:00 to 20:00 on the full width.
  The character runs and jumps freely, and the view follows it, from
  one day to the next.
- The ground, the top of the platforms and the top of the clouds hold
  the character. It goes through a platform or a cloud from below and
  from the sides. At the end of a platform, it falls.
- The current entry is the entry nearest to the character, on the same
  surface. It is selected, and the echo area gives its time and its
  title. `RET`, `t`, the popover and the menu act on it.
- With `TAB` or a click, the character goes to the entry by itself: it
  walks, jumps and goes down. It stops next to the entry. This entry
  stays the current entry, with its popover, also when a neighbor is
  nearer. A move key gives you the control again.
- The sun (the moon at night) and the vertical line show the current
  time. The decor of the past is gray. A past day is all gray.
- The habits with no time are in the pen at the left, each one with
  its image. A habit with a time stands on the road at its time. A
  habit done today is a win.
- A badge at the top right of an entry gives its state: clock (late: a
  task at a fixed time whose end is past), « A » (priority A), lantern
  (the Org clock runs on it, see [The Org clock](#the-org-clock)). A small
  green check mark at the bottom right shows a done entry.
- Each day of the week has slightly different colors.
- The edit commands of rary are off: Tadidy changes Org only with its
  verbs.

## Read the day at a glance

- **Duration bands.** An entry with a start and an end (or a start and
  an `Effort`) has a thin band on the ruler of the hours, just below
  the ground, from its start to its end. The color tells the kind:
  slate for a meeting, gold for a priority A or a heavy task, cream for
  the other entries. A done entry keeps its band, paler. The habits in
  the pen have no band.
- **Change the end.** Drag the right end of a band. A label gives the
  end and the duration, for example « fin 14:30 · 1 h 30 » (end 14:30,
  1 h 30). The minutes round to 5, as for a drop. The release writes
  the end in Org: `org-schedule` for a `SCHEDULED` entry
  (`<2026-10-08 Thu 10:00-14:30>`), `org-deadline` for a deadline, the
  range of the timestamp for a meeting. The start and the date stay.
  `Échap` (Escape) during the drag changes nothing.
- **Conflicts.** When the bands of two open entries of a day overlap,
  the two bands are red. The pointer on a red band gives « Conflit :
  TITRE A et TITRE B, de 10:30 à 11:30 » (Conflict: title A and title
  B, from 10:30 to 11:30) in the echo area.
- **Search.** `/` opens a panel with a search field and a list of 12
  entries at most: title, date and time. The search covers all the
  agenda files, not only the loaded days. It compares the title and the
  tags, without case. While you type, the objects found in the view
  keep their opacity and have the selection halo; the others fade. `↑`
  and `↓` choose a row. `RET` or a click on a row closes the panel,
  takes the character to the day and to the object, selects it and
  shows its popover. `Échap` closes the panel and gives the objects
  their opacity back. The character does not move while a panel is
  open.
- **Names.** While you hold `Alt` (on a `pgtk` Emacs, with the key
  tracking), all the objects show their title. The titles go at the
  release. `v` shows or hides the titles on all Emacs builds.

## Movement and keyboard

### Movement and animation

- On the ground, the run gets to full speed in 0.08 s and stops in
  0.06 s. A turn is two times faster than a start.
- In the air, the character keeps its speed. The arrows steer it with
  less force than on the ground. The fall is faster than the rise.
- A jump is still possible just after the edge of a platform. A press
  on `SPC` just before the landing makes a jump at the landing.
- At rest, the character breathes and blinks. During a run, its steps
  follow the distance: the feet do not slide. The jump, the top of the
  jump, the fall and the landing each have their image.
- The character stretches at the start of a jump and squashes at the
  landing, then gets its size back with a small bounce.
- A little dust comes from the feet at the start, at a turn and at the
  landing. A shadow on the ground becomes smaller and paler with the
  height.
- The view moves ahead of the character in the direction of the run.

### Key tracking

Emacs does not receive the release of a key. Thus Tadidy reads the
real state of the keys with the key tracking of rary
(`rary-key-tracking-start`). The key tracking needs a pure GTK Emacs
(`pgtk`). With the key tracking:

- two keys work together: run and jump, or change direction during a
  run;
- the jump height follows the duration of the press on `SPC`: about
  90 units for a short press, 250 for a long press;
- the key tracking stops when the window loses the focus and when you
  close the buffer `*tadidy*`. It starts again when the focus comes
  back.

With no key tracking (for example an Emacs built for X), Tadidy
thinks that a key is held while it repeats:

- after the first press, the key stays held during the repeat delay.
  Thus a short press makes a short run;
- the keyboard repeats only the last key. Thus during a jump, the
  direction of the run stays on until the landing, then for the
  repeat delay plus 0.05 s;
- the jump always has its maximum height.

Tadidy reads the repeat delay with `xset q` under X. Else it uses
`tadidy-key-repeat-delay`. Recommended setting: `xset r rate 220 40`,
or a short delay in the keyboard settings of the desktop.

## Toolbar

The toolbar at the top right has the commands. The pointer on a button
gives its key in Tadidy and the Org command that it teaches, for
example « Jour précédent (b) · Dans Org : b dans l'agenda » (Previous
day (b), in Org: b in the agenda). The keys come from the key map: a
key that you change shows.

| Button | Action |
|---|---|
| Curved arrows, at the start of the bar | Annuler (Undo, `C-/`) and Rétablir (Redo, `C-?`). The tooltip gives the step, for example « Annuler : Fait : Appeler Rado (C-/) » (Undo: Done: Appeler Rado). With no step, the button is gray. The two buttons stay on the road and in the places |
| Calendar | Go to a day (`j`): the date panel opens |
| `<`, target, `>` | Previous day (`b`), today (`.`), next day (`f`) |
| Week, map | Week view (`w`), month view (`m`) |
| Agenda | The real Org agenda of the day on the screen, in a window next to the game (`a`). In Org: `C-c a a` |
| Outline | The level 1 and level 2 headings of the agenda files, next to the game (`p`). `RET` or a click opens the heading. In Org: `S-TAB` |
| Plus, « Créer » (Create) | The panel « Créer » (`n`): see [Create](#create). The tooltip gives the Org key of `org-capture` |
| Eye | Ritual of the moment (`r`), see [Rituals and the sky of tasks](#rituals-and-the-sky-of-tasks) |
| Scroll, « Quêtes » (Quests) | The quest board (`Q`), see [The quest board](#the-quest-board) |
| Clock, at the left of the progress ring | The time chip, for example « 0:42 »: a clock icon and the time of the session. It shows only while a clock runs. Its tooltip is « Chrono : TITRE · C-c C-x C-j » (Clock: TITLE). A click goes to the clock. See [The Org clock](#the-org-clock) |
| Progress | A ring and « 6/11 »: the done entries of the day. It follows each verb. A click starts the review of the day |
| `?` | Key panel on the canvas, in two columns. The Org key is at the end of each line |

In the week view, the previous day and next day buttons change the
week, as their keys do.

### Review of the day

The progress ring (and « Commencer la journée », Start the day, of the
morning ritual) moves the camera over the day, from 06:00 to 23:00 in about 6 seconds. It stops 0.6 s on
each entry and shows its popover. A key stops the review, and the
camera goes back to the character.

## Rituals and the sky of tasks

### Sky of tasks

The open tasks with no date (no `SCHEDULED`, no `DEADLINE`, no active
timestamp) of all the agenda files float as small clouds high in the
sky, above the day at the center of the view. The sky follows the date
at the top. Each cloud carries the image of its task, a little
smaller, and breathes slowly. The order is the priority, then the
order of the files. With more than 8 tasks, a cloud « +N » opens the
panel « À planifier » (To plan): choose a task, then Aujourd'hui
(Today), Demain (Tomorrow) or Choisir une date… (Choose a date). The
clouds of the sky are not platforms.

- Pointer on a cloud: the popover gives the title and the buttons
  Planifier aujourd'hui (Plan today), Choisir une date (Choose a date)
  and Ouvrir (Open).
- Drag a cloud to the road: `SCHEDULED` on that day at that time.
  Release it at the height of the clouds of the day (the entries with
  no time): `SCHEDULED` with no time.
- Drag an object of the road, or a cloud of the day, up into the sky:
  `org-schedule` and `org-deadline` with `C-u` remove its `SCHEDULED`
  and its `DEADLINE`. An appointment with a plain timestamp, a habit,
  a sexp entry and an entry that is not an open task stay: a toast
  tells why.

Each change has a toast with « Annuler » (Undo).

### Morning ritual

`r` before `tadidy-evening-hour` (17 h) opens the panel « Votre
journée » (Your day). The first `M-x tadidy` of the day opens it too,
when `tadidy-morning-ritual` is t (the default). The date of the last
morning ritual is in `~/.emacs.d/tadidy/state.eld`.

- At the top, the load of the day: the sum of the durations (the end
  minus the start, else the `Effort`, else `tadidy-default-duration`)
  on the free hours (`tadidy-month-free-hours`), with the weather icon
  of the month view.
- « En retard » (Late): the open entries with a `SCHEDULED` or a
  `DEADLINE` before today, with no habit.
- « À planifier » (To plan): the first 5 tasks with no date.
- For the chosen row: Aujourd'hui (`a`), Demain (`d`), Autre date…
  (`o`, Other date) and Abandonner (`x`, Drop). A rescheduled entry
  keeps its time and its repeater.
- « Commencer la journée » (Start the day, `RET`) closes the panel and
  starts the review of the day.
- « Ranger la journée dans le palais » (`p`) puts the tasks of the day
  in a memory palace: see [Palace of the day](#palace-of-the-day).

### Evening ritual

`r` after `tadidy-evening-hour` shows the open entries of the day
(with no habit), one card at a time: the title, the time, « 2 sur 5 »
(2 of 5), and four buttons:

| Button | Key | Action |
|---|---|---|
| Demain (Tomorrow) | `d` | The entry goes to tomorrow, at the same time |
| Autre date… (Other date) | `o` | The date panel, then the entry goes to that date |
| Abandonner (Drop) | `x` | The entry gets the done keyword of a drop of its file: the first done keyword that is not DONE in `org-todo-keywords` (CANCELLED, CANCELED, ANNULÉ...). With no such keyword, the button is Archiver (Archive) and archives the entry |
| Garder (Keep) | `RET` | No change |

After the last card, the toast says « Journée close » (Day closed) and
the day is noted as closed in the state file. A closed day that is not
complete has a moon below its date. A complete day keeps its star.
`Échap` (Escape) stops the ritual.

### Big sweep

`M` (`M-x tadidy-sweep`) opens the panel « Grand ménage » (Big sweep):
the number of late entries, and the buttons « Tout à aujourd'hui »
(All to today) and « Tout à demain » (All to tomorrow). All the
changes are one undo step: one toast, and « Annuler » (or `C-/`) puts
them all back.

### Weather of the day

Below the date at the top, a small icon gives the weather of the load
of the day, with the images and the thresholds of the month view: sun (less than half
of the free hours), cloud, storm (more than the free hours). The
pointer on it gives the load in the echo area, for example « Charge :
6 h 30 sur 8 h libres » (Load: 6 h 30 of 8 free hours). Tadidy
calculates it when it builds the day, never at each frame.

### Reminder

While a window shows the game, a timer runs at each minute.
`tadidy-reminder-minutes` (10) before an entry with a time that is not
done, a toast says « Dans 10 min : TITRE » (In 10 min: TITLE) with the
button « Y aller » (Go there): the camera and the character go to the
object. The object plays its reaction, as when the character is near.
One reminder for each entry and each day. Nil stops the reminders.

## The Org clock

Tadidy uses the clock of Org to count your time on an entry. Tadidy
never starts the clock by itself. In a world or a workshop, the time
bar shows the Org keys to type, as key caps. The game invites you, and
you learn the Org keys.

Tadidy keeps no copy of the clock: the state is the state of Org. The
clock in the mode line of Emacs is the same clock. The commands use the
real Org functions: `org-clock-in`, `org-clock-out`,
`org-clock-cancel` and `org-clock-goto`.

### Clock in and clock out

| Org key | Agenda key | Command | Action |
|---|---|---|---|
| `C-c C-x C-i` | `I` | `tadidy-clock-in` | Clock in on the current entry or object |
| `C-c C-x C-o` | `O` | `tadidy-clock-out` | Clock out |
| `C-c C-x C-j` | `J` | `tadidy-clock-goto` | Go to the clock |

Tadidy reads your own keys of these Org commands. See
[Org keys in Tadidy](#org-keys-in-tadidy).

The target of a clock-in:

- On the road: the selected entry, else the entry near the character.
  With no entry, the toast says « Approchez une entrée pour pointer »
  (Go near an entry to clock in).
- In a world or a workshop: the object or the floor near the
  character. A check box gives the entry of its workshop. With no item
  near, the target in a world is the object nearest to the character:
  the time goes in the file of the world. In a workshop, it is the
  entry of the workshop, else the entry with `TADIDY_ROOM` that opened
  the place. With none, the toast says
  « Approchez un objet pour pointer » (Go near an object to clock in).

The toasts:

- Clock in: « Chrono lancé : TITRE » (Clock started: TITLE), with the
  button « Annuler » (Cancel, Org key `C-c C-x C-q`). The button runs
  `org-clock-cancel`: the CLOCK line goes away, and the toast says
  « Chrono annulé » (Clock cancelled).
- Clock out: « 42 min sur TITRE » or « 1 h 05 sur TITRE » (the time
  of the session on TITLE), with the button « Reprendre » (Resume). The
  button clocks in again on the same heading.
- With no running clock, a clock-out or a go to the clock gives the
  toast « Aucun chrono en cours » (No running clock).

To go to the clock, press `C-c C-x C-j` or `J`, or click the time chip
of the [Toolbar](#toolbar). Tadidy goes to the first of these targets:

1. the clocked object, in the current place;
2. the world of the clocked heading: Tadidy enters it and goes to the
   object;
3. the clocked entry, on the road;
4. else `org-clock-goto`, in a window at the right of the game.

On the road, the clocked entry has a small lantern badge at its top
right.

When you go out of a place while the clock runs on one of its
headings, the panel « Le chrono tourne » (The clock is running) opens.
The exit door, `Échap` and a click on the breadcrumb open it. It gives
« 42 min sur
TITRE », the key `C-c C-x C-o` and « Pointer la sortie, dans Org
aussi » (Clock out, in Org too). It has two buttons:

- « Pointer la sortie » (Clock out, `RET`): Tadidy clocks out, then
  goes out.
- « Laisser tourner » (Let it run): Tadidy goes out, and the clock
  runs.

`Échap` on the panel cancels the exit. `q` closes the window and asks
nothing.

### The time bar

The time bar shows in a world and in a workshop only. It is at the
top center, below the title (the breadcrumb). The title and the time
bar are below the toolbar: they never meet it.

The first line gives the hour, the session and the total, for example
« 10:42 · Séance 0:18 · Total 12 h 40 » (Session 0:18):

- The session is the time of the running clock when it runs on a
  heading of this place. Else it is 0:00.
- The total is the sum of the CLOCK lines of the world file, or of the
  subtree of the workshop entry, with the running session. Below 1 h,
  the total reads « 18 min ».

The second line gives key caps and a label:

| Clock | Key caps | Label |
|---|---|---|
| No clock | The keys of `org-clock-in` | « Pointer l'entrée » (Clock in) |
| The clock runs in this place | The keys of `org-clock-out` | « Pointer la sortie » (Clock out) |
| The clock runs in another place | The keys of `org-clock-in` | « Pointer ici » (Clock in here), and below it « Chrono : TITRE ailleurs » (Clock: TITLE elsewhere) |

The key caps show your keys: `C-c C-x C-i` by default. A click on the
key caps or on the label runs the command. In the light theme, the key
caps are light with dark text. In the dark theme, they are dark with
light text.

A sun arc is at the right of the first line. While the clock runs in
this place, the sun goes from the left to the right during the
`Effort` of the clocked heading (1 h with no `Effort`). After the
`Effort`, the sun becomes orange.

The bar changes every 30 seconds, only while the game has the focus.

With no clock in the place, the light is dim. A dark layer covers the
scene of the world or of the workshop, and no new dust comes. The
layer is lighter in the light theme and darker in the dark theme. The
clock-in brings the light back in 0.6 s. The clock-out makes the place
dim again.

### The herald

An entry whose property `TADIDY_ROOM` opens a world has a herald
beside it, in place of the door. A world is a file with
`#+TADIDY_ROOM: world`, or a file of the list `:worlds` (see
[Worlds](#worlds)). The herald is a person who holds a scroll.

- The ways in are the ways in of a door: `↑` near it, `RET`, and
  « Entrer » (Enter) in its bubble, its popover and its menu. See
  [Ways in and out](#ways-in-and-out).
- The herald raises its scroll when the character comes near.
- Its bubble gives « 5/7 complets · Total 1 h 50 · TITRE » (progress,
  total time of the clock, title of the world). The title comes last:
  a long title is cut, the numbers stay. See [The world
  grows](#the-world-grows).
- While the clock runs on a heading of that world, the herald has a
  lit lantern at its belt.

## Secret rooms

A room is a view of your Org files under the road: it is never a
separate base. Org stays the only source of data. Each verb in a room
runs the real Org command, with the same toast and the same undo as
on the road.

To see the rooms with no setup, run `make showcase-hidden-room`. The
film copies the demo agenda and the demo rooms (`demo/rooms/`: two
memory palaces, a project district, a secret attic and a world) to a
temporary directory. The character walks to each way in and uses the real
commands: the manhole, the sewer and its hidden crack, the palace (the
bubble of an object, a drag to a pedestal, the free walk `P`), the district
(a house dragged to `DONE`, the night and the day with `T`), the
workshop of « Repeindre le salon » (`t` on a subtask) and the cave of
the secret entry « Coffre aux souvenirs ». `Space` pauses the film,
`←` and `→` go from step to step, `Escape` stops it. The
film changes the copy only: your rooms directory, your state file and
`org-agenda-files` do not change. `make shots-hidden-room` writes a
screenshot of each step to `out/salles/`.

| | |
|---|---|
| ![The sewer: a corridor of brick arches, lamps, pipes and water, with a door for each room](docs/souterrain.png) | ![The workshop of an entry: a tower with a floor for each subtask, lit when the subtask is done, and a workbench with the check boxes](docs/atelier.png) |
| ![The memory palace: a Cuisine in the decor Faïence and a new Chambre in the decor Sauge, with their furniture, one room for each heading of level 1](docs/palais.png) | ![The project district at night: a house for each TODO entry, grouped by keyword along a street with lit lamps](docs/quartier.png) |
| ![The cave of a secret room: violet rock, turquoise crystals and fireflies](docs/grotte.png) | |

### Make a room

Three paths lead to a room. You do not write a property by hand:

- `n` › Projet, Article, Présentation, Palais or Quartier: the panel
  « Créer » makes a world, a palace or a district. See
  [Create](#create). On the road, the right click on a day gives the
  same tiles.
- In the sewer, the door « Nouvelle salle… » (New room), or `c`, opens
  the panel « Créer » on the tile Palais.
- Right click on an entry: the tile « Salle » (Room) opens the panel
  « Salle de l'entrée » (Room of the entry).

To go into the sewer, right click on the ground of the road (also in
the week view), then click the tile « Souterrain » (Sewer). The
character goes down the manhole of its day, with the same scene as
`↓` on the manhole.

In the panel « Créer », the switch « Salle secrète » (Secret room)
makes a hidden crack in the wall of the sewer. « Créer » (Create)
makes the file in `tadidy-rooms-directory` with `#+TITLE:`,
`#+TADIDY_ROOM: palace`, `district` or `world`, and
`#+TADIDY_SECRET: t` for a secret room. A world also has
`#+TADIDY_KIND: project`, `article` or `presentation`.

Each section of a new world has its drawing (`TADIDY_ASSET`) and
stands on the floor, 250 units from the one before, from the left to
the right. A title of a template keeps the drawing of its template.
The other titles take the drawings of the floor in turn: Socle,
Fauteuil, Lampadaire, Bibliothèque, Coffre, Arbre, Banc, Fontaine.

| Tile | Modèle | Headings |
|---|---|---|
| All | Libre (Free, default) | The titles of the field, or no heading |
| Projet (Project) | Trois étapes (Three steps) | TODO Définir le but, TODO Première étape, TODO Livrer (Define the goal, First step, Deliver) |
| Article | Classique (Classic) | Accroche, Problème, Idée, Preuve, Exemple, Appel à l'action |
| Présentation (Talk) | SCQA | Situation, Complication, Question, Réponse |
| Article, Présentation | Récit (Story) | Avant, Déclencheur, Épreuve, Changement, Après |

See [Worlds](#worlds). On the road, « Créer » also makes an entry on
the day: at the time of the right click, else at the time of the
character (no time in the sky or in the week view). In the sewer, the
room gets no entry. Its title is the name of the room, and its property
`TADIDY_ROOM` opens the room. « Annuler » (Undo) of the toast deletes
the entry; the file stays. Then the character goes into the new room
at once. The crack of a secret room that you make this way is already
found.

The panel « Salle de l'entrée » has a kind in tiles:

| Kind | What « Créer » writes |
|---|---|
| Atelier (Workshop) | The first `TODO` subheading, with `org-insert-subheading`. The field « Première sous-tâche » (First subtask) is necessary for an entry with no subheading and no check box. An entry that has them opens its workshop. |
| Palais de mémoire, Quartier de projet | The file of the room, with the name of the field « Nom » (Name; first the title of the entry), and the property `TADIDY_ROOM` with the file name only, for example `appeler-rado.org`. Tadidy finds it in `tadidy-rooms-directory`. When the file exists, an error under the field tells you to choose « Salle existante ». |
| Salle existante (Room that exists) | The property `TADIDY_ROOM` of the room that you choose in the list. This kind shows when `tadidy-rooms-directory` has files. |

The switch « Passage secret » (Secret way) writes `TADIDY_SECRET: t`,
or removes the property: a hidden hatch near the entry, which shows
when you go near it. For an entry with a room, « Retirer la salle »
(Remove the room) removes `TADIDY_ROOM`: the file stays.

The changes of the entry are one undo step, with the toast « Salle
ajoutée : Nom » (Room added: Name) or « Atelier ajouté : Titre »
(Workshop added: Title). Then the character goes into the room or the
workshop at once. A secret way that you make this way is already
found. The undo does not delete a room file that Tadidy made: delete
it yourself if you do not want it.

### Ways in and out

| Where | Key | Goes to |
|---|---|---|
| The manhole of each day, on the ground after the habit pen | `↓` | The sewer |
| An entry with subheadings or check boxes | `↓` near it | Its workshop |
| An entry with the property `TADIDY_ROOM` (a door beside it, or a herald for a world) | `↑` near it | Its room: a memory palace, a project district or a world |
| A door of the sewer | `↑` | Its room |
| The exit of a room | `↑` | Back to the place of before |
| Anywhere in a room | `Échap` (Escape) | Back to the place of before |

« Entrer » (Enter) is also in the bubble of the object near the
character, in its popover, and in its menu (right click). `RET` on a
door, on a herald or on the exit uses it. An entry with subheadings or
check boxes shows a small sign at its top left corner when the pointer
is on it. An entry that opens a world has a herald in place of the
door: see [The herald](#the-herald).

The way in is a short scene. The character runs to the center of the
manhole, the manhole opens, and the character goes down its ladder:
the rim and the ground in front of the hole hide it. An iris closes
on the manhole, the place changes while the screen is black, the iris
opens on the exit of the new place, and the character comes down the
ladder of the exit. The hatch of a secret way works in the same way.
In front of a door or of an entry, the character runs to it and fades
in the doorway. The way out does the same in reverse: near the exit,
the character goes up its ladder to the light. The exit of a palace is
a door with two leaves: the character comes to it and goes out through
it, and the iris closes on the door, with no ladder. On the road, it comes
up the ladder of the manhole, then the manhole closes. The character
and the camera get back their place on the road. During the scene,
the keys of the game do not move the character. This
needs a rary with `rary-run-transition`: with an older rary, the place
changes at once.

In a room, the title at the top is a breadcrumb, for example
« Jeudi 8 octobre › Migration DB › Bascule ». A click on a title goes
back to that place. When the title is wider than the window, the titles
of the middle become « … », then the last title is cut. The full
title shows in the echo area under the pointer.

### The sewer

A corridor at least 1.5 times as wide as the view: a vault of
blue-gray bricks with regular arches on pillars, a lamp on each
pillar, pipes low on the wall that pour on the quay and grates in the
quay in each arch, a quay of stone above running water, and drops that
fall from the vault. Nothing floats: each prop stands on the ground,
hangs on a wall with a visible support, or hangs from the ceiling. The doors stand at the
center of the arches. The sewer is dark in the two themes.

A room fills the canvas: the ground and the vault fill the height of
the window, and the camera follows the character without going out
of the room.

- Each Org file of `tadidy-rooms-directory` has a door, with a sign
  above it. Its name (`#+TITLE`, else the file name) shows under the
  pointer.
- The door of a world has the subtitle « Monde » (World). Each file of
  the list `:worlds` of the state file has a door too, after the doors
  of `tadidy-rooms-directory`. A file in the two places has one door
  only. A file that does not exist has no door. See [Worlds](#worlds).
- The menu of the door of a world of the list (right click) has the
  tile « Retirer » (Remove). The foot of the panel says « Retirer : le
  fichier reste à sa place » (Remove: the file stays at its place). It
  removes the path from the list `:worlds`, with the toast « Monde
  retiré : TITRE » (World removed: TITLE).
- The door « Nouvelle salle… » (New room), or `c`, opens the panel
  « Créer » on the tile Palais: see [Make a room](#make-a-room). Tadidy
  makes the directory when it does not exist.
- `n`, or right click on the background then « Créer » (Create): the
  panel « Créer ». See [Create](#create).
- Right click on the background, then « Importer » (Import): the
  panel « Créer » on the tile Importer. Choose the file in the field
  « Fichier » (File). Tadidy puts its path in the list `:worlds`, and
  the character enters the world.
- Right click on the background, then « Quêtes » (Quests): the quest
  board. See [The quest board](#the-quest-board).

### The workshop of an entry

A room of warm wood: planks, beams, a window with a ray of light and
dust in it.

- A tower stands at the center. Each direct subheading of the entry is
  a floor, from the bottom up in the order of the file. A done
  subtask has a lit floor. When all is done, the tower gets its roof.
  A ladder and a platform go to each floor: climb with `↑`.
- The check boxes `- [ ]` of the body of the entry are small objects
  on the top of the workbench, at the right, two on each workbench in
  a row: a new workbench comes for each two boxes. Jump on the
  workbench to get near them.
- Each floor and each check box is a full object: popover, bubble,
  `t`, `RET`, `Suppr` (Delete), undo.

| Key or gesture | On a floor | On a check box | Org command |
|---|---|---|---|
| `t` | Done, with confetti | Check or uncheck | `org-todo`, `org-toggle-checkbox` |
| `RET` | The sheet of the subtask | A small sheet: text, check, delete | |
| `Suppr` | Delete the subtree | Delete the item of the list | `org-cut-subtree` |
| `c` | New subtask at the end of the subheadings | | `org-insert-subheading` |
| Drag a floor above or below another one | Move the subtask | | `org-move-subtree-up`, `org-move-subtree-down` |
| `C-/` | Undo | Undo | |

A subheading with its own subheadings or check boxes opens its
workshop too: `↓` near its floor.

The time bar of the Org clock shows in a workshop too, and the
workshop stays dim until you clock in. See [The time bar](#the-time-bar).

### The memory palace

A room of kind `palace` (`#+TADIDY_ROOM: palace`, or a file of
`tadidy-rooms-directory` with no kind). Each room has its decor (see
[Decor of the rooms of the palace](#decor-of-the-rooms-of-the-palace)).
The default decor is a room of a house: a plain wall, a ceiling with a
thin molding, a skirting board and an oak floor, darker than the wall.
The color of the wall changes from one room to the next: linen, sage,
mist, then linen again. A soft shade falls below the ceiling, at the
foot of the walls and along the partitions, and each object has a
soft shadow: the furniture stands out from the wall. Golden dust
floats in the light.

- Each heading of level 1 is a room. The rooms stand side by side, in
  the order of the file, with a partition and a passage between two
  rooms. A room without objects shows, empty. A new palace (`n` › Palais)
  has its first room: the room « Entrée » of its template, with its
  objects (see [Room templates](#room-templates)). The sign on its
  wall, above the windows, gives its title under the pointer, and
  « Pièce · 7 objets · 2 souvenirs » (its objects and its memories).
- Each heading of level 2 is an object of its room. There is one kind
  of object only: an image that you put in the room. Its drawing is a
  drawing of Tadidy (`TADIDY_ASSET`) or an image of your own
  (`TADIDY_IMAGE`); else it follows the rules of the road (the tags,
  the words of the title). An image of your own has a gold frame
  behind it. The popover gives its title and its memory, with its
  number when it has a memory (see
  [Memories on the landmarks](#memories-on-the-landmarks)).
- The properties `TADIDY_X` and `TADIDY_Y` keep the place of an object:
  the x of its center from the left of its room, and the y of its
  bottom (0 is the floor, -80 the top of a pedestal). An object
  without them stands on the floor, at the next free place of its room
  (a place each 200 units). Tadidy writes them at the first move of
  the object only: to read the palace writes nothing.
- The drawing gives the place of the object. Each drawing of the
  catalogue has a place (see [The catalogue](#the-catalogue)):
  - `floor`: on the floor, always (a bed, a sofa, a pedestal, a
    tree). `TADIDY_Y` is 0, also after a drag;
  - `wall`: on the wall at the height of the drop, with no nail and
    no chain (a window, a wall cupboard, the pin);
  - `ceiling`: on a gold chain from the ceiling, at the height of the
    drop (the lantern);
  - `free`: an image of your own and the small objects (a vase, a
    lamp, a kettle). Tadidy gives it a hold when it draws the room,
    from `TADIDY_Y` only:
    - the bottom of the object is less than 40 units above the floor
      or a surface: it stands on it, and `TADIDY_Y` gets the height of
      this surface;
    - else, the top of the object is less than 160 units below the
      ceiling: it hangs from the ceiling on a gold chain;
    - else, it hangs on the wall as a picture: a nail and a wire in V.
- The top of some drawings is a surface: the bed (55 units), the
  bedside table, the chest of drawers, the low table, the bookcase,
  the fireplace, the kitchen units, the table, the desk, the pedestal
  (80 units) and others. The surface is as wide as the object. A
  `free` object that you drop just above it stands on it, and the
  character walks and jumps on it. A `floor` object never goes on a
  surface.
- An old file with the property `TADIDY_FURNITURE: t` stays good:
  Tadidy does not read this property, and the object is a normal
  object. The decors do not put pedestals or a lamp.
- The property `TADIDY_WIDTH` of the heading of a room gives its width,
  in world units. A room is at least wide enough for three places and
  for its object at the right end, plus 100 units: `TADIDY_WIDTH` makes
  it wider, never narrower. The next rooms, the camera, the red thread
  and the minimap follow.
- The object panel has two columns. At the left: Titre (title, it is
  necessary) and Note (it is optional: the first line of the body,
  below the title in the popover). At the right: Dessin (drawing),
  Taille (size, `TADIDY_SCALE`) and the button « Gérer mes images… »
  (manage my images). The drawings are the drawings of the category
  of the tile bar (see [The catalogue](#the-catalogue), in
  `TADIDY_ASSET`), the images of your library, « Image personnelle… » (an image of your own, with the
  switch « Garder l'image dans ma bibliothèque », keep the image in my
  library, in `TADIDY_IMAGE`) and « Par défaut » (default). Créer
  (create) writes all in one undo step.
- The menu of an object (right click) has the tile « Modifier »
  (Edit): the same panel, with the values of the object and the
  button Enregistrer (save). It also has the chips Taille, as the menu
  of an entry on the road.
- Drop an image file (SVG or PNG) from the file manager on a room: an
  object comes under the pointer. Its title is the name of the file,
  its image a copy in your library.

| Key or gesture | Action | Org command |
|---|---|---|
| Drag an object in its room | Move it: the place of its drawing gives its hold (floor, wall, ceiling, or a surface just below it) | `org-set-property` |
| Drag an object to another room | Move it, and move its subtree under the heading of that room. One undo step | `org-cut-subtree`, `org-paste-subtree` |
| `r`, or right click on the background and « Réviser » | The review: see [Review the palace](#review-the-palace) | `org-schedule` |
| `P`, or right click on the background and « Promenade » (Walk) | The free walk: the camera goes through the rooms, stops 1.5 seconds on each landmark (an object with a memory) in the order of the path and shows its popover, with its memory. All shows, and nothing is written. Any key stops it | |
| `c` | New object at the place of the character, in its room: the object panel | `org-insert-subheading` |
| Double click on the background, or right click on the background and « Objet » (Object) | New object at this point, with the same rule of the hold | `org-insert-subheading` |
| Right click on an object, « Modifier » (Edit) | The object panel: title, note, drawing and size | `org-edit-headline`, `org-set-property` |
| Drop an image file on a room | New object under the pointer, with this image | `org-insert-subheading` |
| Right click on the background, « Pièce » (Room) | The panel « Nouvelle pièce » (New room): a room template and a title. The new room is at the end of the file | `org-insert-heading` |
| Right click on the background, « Modèle » (Template) | Save the room under the pointer (else the room of the character) as a room template, without its memories | |
| `RET`, or double click on an object | The panel « Souvenir » of the object (see below) | `org-insert-subheading` |
| `t`, `Suppr`, `C-/` | Done, delete, undo, as on the road | `org-todo`, `org-cut-subtree` |

Jump on a bed, a table or a pedestal to get near its object.

### The catalogue

The drawings of the palace are in categories: Chambre (bedroom),
Salon (living room), Cuisine (kitchen), Salle de bain (bathroom),
Bureau (study), Jardin (garden), Entrée (hall) and Palais (the objects
of the palace: pedestal, floor lamp, bust, vase, plant, books, clock,
key, chest, globe, picture, candlestick, mirror, lantern, pin, crystal,
rock, column). Each drawing has its label, its place (`floor`, `wall`,
`ceiling` or `free`) and the height of its top when it is a surface.
The pointer on a tile gives its label and its place: « Lit : clic,
puis clic dans la pièce pour le poser · au sol ».

### Room templates

A room template is an Org file as a palace, with one room (a heading
of level 1) and its objects. Its header has `#+TITLE` (the label of
its tile) and `#+TADIDY_ICON` (the drawing of its tile). The room has
`TADIDY_DECOR`, `TADIDY_WIDTH` and `TADIDY_TEMPLATE` (the name of the
file without `.org`).

```org
#+TITLE: Chambre
#+TADIDY_ICON: home-lit
* Chambre
:PROPERTIES:
:TADIDY_DECOR: sauge
:TADIDY_WIDTH: 1100
:TADIDY_TEMPLATE: chambre
:END:
** Lit
:PROPERTIES:
:TADIDY_X: 640
:TADIDY_Y: 0
:TADIDY_ASSET: home-lit
:END:
```

- Tadidy has 8 templates in `templates/`: `chambre`, `salon`,
  `cuisine`, `salle-de-bain`, `bureau`, `jardin`, `entree` and `vide`
  (an empty room). Each one has 7 or 8 objects (furniture and small
  things), from the left to the right, and no memory.
- Your templates are in `tadidy-room-templates-directory`
  (`~/.emacs.d/tadidy/templates/` by default). A file of yours with the
  same name replaces the template of Tadidy.
- The tile « Pièce » of the menu shows a tile for each template, then the field
  Titre (title). The title is the title of the template, with « 2 »,
  « 3 »… when the palace has a room with this title. It follows the
  tile while you do not change it. « Créer » copies the room of the
  template at the end of the palace, with your title, in one undo
  step: toast « Pièce créée : Chambre ». Then the character goes to
  the new room. Move, delete or change its objects as other objects.
- The tile « Modèle » of the menu writes the room in
  `tadidy-room-templates-directory`, in a file with the title of the
  room in lower case, with dashes. The memories (the headings of level
  3 or more) do not go in the template. When the file exists, a panel
  asks first. Toast « Modèle enregistré : Salon ». The template shows
  in the panel « Nouvelle pièce » at once.

### Build the palace, numbers and red thread

The path goes through the landmarks: the objects with a memory. Their
order is the order of the file: the rooms in their order, then the
objects of each room in their order. The number of a landmark is its
rank among the landmarks of all the palace, from 1 to n. An object
without a memory has no number, no place on the red thread, and the
review and the walk skip it. A small red disc shows the number near
the top left corner of the object. The red thread is a dashed line,
with a head, from a landmark to the next one, through the rooms. It
shows on the photo of a room too.

The mode Construire puts objects with no panel. A bar of tiles shows
at the bottom of the screen: the tile of the category (its name is
above it, and a chevron in its corner tells that it opens a menu), the drawings of the category, « Importer une image… »
(import an image), then, after a space, « Fond de la pièce… »
(background of the room). The pointer on a tile gives its name in the
echo area.

- A click on the tile of the category opens the menu of the
  categories: the categories of the catalogue and « Mes images » (the
  images of your library). The choice stays for the session. In a room
  of a template, the bar starts with the category of the template;
  else with « Palais ».
- A pin (« Pastille ») is a flat disc with a ring, easy to see on a
  light or a dark photo (`TADIDY_ASSET: palace-pin`). It is a drawing
  of the wall: it stays where you put it, with no nail and no chain.
- A new object goes in its room, after the last object of the room
  that is at its left. Toast « Objet posé : Vase ».
- « Importer une image… » asks for an image file (SVG or PNG), keeps a
  copy in your library, adds its tile to the bar and arms the stamp
  with it. The next click in a room puts it as an object
  (`TADIDY_IMAGE`).
- « Fond de la pièce… » puts an image on all the wall of the room of
  the player: it asks for an image file (SVG, PNG, and JPEG when
  ImageMagick or GraphicsMagick is installed), keeps a copy in your
  library and gives the room the decor `image` (see below). On a room
  that has a background, it opens the panel « Fond de la pièce »:
  « Retirer le fond » (remove the background) gives back the decor of
  base, « Changer l'image… » (change the image) asks for a new image.
- In the mode Construire, each room has a grip on its right wall (a
  vertical bar with a double arrow). Drag it to change the width of the
  room; the release writes `TADIDY_WIDTH` in one undo step, with the
  toast « Pièce agrandie : Salon ». The room does not become narrower
  than its object at the right end plus 100 units; at this width,
  `TADIDY_WIDTH` goes away. The grip of the last room is on the wall at
  the end.
- « Fil rouge » (Red thread) shows or hides the thread and the numbers.
  Tadidy keeps its value (on by default). In the mode Construire, the
  numbers always show.

| Key or gesture | Action | Org command |
|---|---|---|
| `E`, or right click on the background then « Construire » (« Terminer », Finish, in the mode), or the button Construire of the bar at the top right | Mode Construire: on, off | |
| Click a tile | The tile is highlighted: the stamp is armed. A click on the same tile again disarms it | |
| Click the tile of the category | The menu of the categories: choose the drawings of the bar | |
| Click in a room, stamp armed | New object at this point, with no panel: its title and its drawing are those of the tile, its place the place of the drawing. The stamp stays armed. Toast « Objet posé : Vase », one undo step | `org-insert-heading`, `org-set-property` |
| Click « Importer une image… » | Read an image file, copy it to the library and arm its tile | |
| Click « Fond de la pièce… » | Put an image on all the wall of the room, or remove it | `org-set-property` |
| Drag the grip of a room | Change its width, written at the release (`TADIDY_WIDTH`) | `org-set-property` |
| Right click on the background, « Agrandir » (Make wider) | The room under the pointer (else the room of the character) gets the width of the screen more | `org-set-property` |
| Drag an object | Move it, as out of the mode | `org-set-property` |
| `Delete` on the selected object | Delete it with its subtree (its memory too), one undo step | `org-cut-subtree` |
| `Escape`, or right click | Disarm the stamp; `Escape` with no stamp ends the mode Construire (not the palace) | |
| Right click on the background, « Ordre » (Order, mode Construire) | Each click on an object (with or without a memory) gives it the next number, which shows at once. `RET` or `Escape` writes the order in one undo step: in each room, the clicked objects first, in the order of the clicks, then the other objects in their order. An object stays in its room | `org-move-subtree-up`, `org-move-subtree-down` |
| `F`, or right click on the background then « Fil rouge » (« Cacher le fil », Hide the thread, when it shows), or the button Fil rouge | Show or hide the red thread and the numbers | |

Out of the mode Construire, the double click and the tile « Objet »
keep the panel of an object. `M-↑` and `M-↓` change the order of an
object too.

### Memories on the landmarks

A memory is the first subheading (level 3) of an object: its title is
what you want to keep in mind. Its property `TADIDY_IMAGE` is its image
(optional), and the first line of its body is its note (optional). The
other subheadings of the object do not count. An object with a memory
is a landmark: a step of the path.

```org
** Canapé                        <- object, a landmark with its memory
*** Acheter du lait              <- memory
:PROPERTIES:
:TADIDY_IMAGE: ~/images/vache.png
:END:
Au rayon frais, à gauche.
```

- The image of a memory is on a small card with a red tack, on the top
  of its landmark: 60 % of the width of the landmark, 48 units at
  least.
- The number of a landmark has a full dot after the digits.
- The popover of a landmark gives « 3 · Canapé », then the memory and
  its note. An object without a memory gives its title and « Aucun
  souvenir · double clic pour en déposer un ».
- An object opens no workshop: its subheadings are its memory.

| Key or gesture | Action | Org command |
|---|---|---|
| Double click on an object, `RET` on it, or right click and « Souvenir » (Memory) | The panel « Souvenir »: « Ce que je retiens » (the title, necessary), « Note », and the tiles « Image » (the images of your library, « Image personnelle… », « Aucune »). « Enregistrer » (`RET`) writes the memory in one undo step. « Retirer le souvenir » deletes its subtree | `org-insert-subheading`, `org-set-property` |
| Drop an image file on an object | The image of its memory (a copy in your library). An object without a memory gets one, with the name of the file as title | `org-set-property` |
| Right click on the background, « Remplir » (Fill) | A panel with a search field: choose an Org entry of your agenda files (« Fichier › Parent › Titre »). Its direct subheadings, else the items of its first list, become the memories of the objects, in the order of the file, with or without a memory. A memory that exists is replaced. More elements than objects: the toast gives « 12 éléments, 9 objets : 3 non placés ». Less: the next objects keep their memory. One undo step | `org-insert-subheading` |
| Right click on the background, « Vider » (Clear) | Delete all the memories (all the subheadings of the objects). The objects stay. One undo step. The tile is gray when the palace has no memory | `org-cut-subtree` |

The simple click on an object moves the character to it, and a drag
moves the object: the panel « Souvenir » is on the double click.

### Review the palace

The review goes along the path again, with the memories hidden. The
camera goes from landmark to landmark in the order of the path: the
objects without a memory are not steps. On each landmark, a card turned
over (with a small « ? ») hides the memory and its image. The bubble
gives « 3 · Canapé » and « Que retenez-vous ici ? ». Find the memory,
then show it: the card shows its image, and a small panel on the card
gives the memory and two buttons, « À revoir » and « Je savais ».

At the end, the panel « Révision terminée » gives « 7 sur 9
retrouvés », the memories « À revoir » (5 at most, then « et 2
autres ») and the date of the next review. « Recommencer » starts a
new review. « Fermer » shows the toast « Prochaine révision : lundi 14
décembre » with its button Annuler.

Tadidy writes the next review in the entry of the palace on the
agenda: the entry with the property `TADIDY_ROOM` for the file of the
palace. It is the entry that the character came in by, else the first
of these entries in your agenda files. Without an entry, Tadidy makes
it as the panel « Créer » does on the road: the title of the palace and
`TADIDY_ROOM`, on the date of the next review.

- The property `TADIDY_STEP` is the step of the entry (0 by default).
  The intervals are 1, 3, 7, 14, 30 and 60 days, for the steps 0 to 5.
- All « Je savais »: step + 1 (5 at most). One « À revoir » at least:
  step - 1 (0 at least).
- `SCHEDULED` gets today + the interval of the new step, at the time of
  before when the entry had one. One undo step.
- A review that you stop (`Escape`) and the free walk write nothing.

```org
* My house
SCHEDULED: <2026-12-14 Mon>
:PROPERTIES:
:TADIDY_ROOM: maison.org
:TADIDY_STEP: 2
:END:
```

On the road, the entry of a palace is its door: a small front of a
palace in place of the chest, with no small door beside it. An entry
with `TADIDY_IMAGE`, `TADIDY_ASSET` or a tag that gives a drawing keeps
that drawing. When the `SCHEDULED` date is today or before, the door
has the badge of the clock, and its bubble says « Révision du palais ·
9 souvenirs ».

| Key or gesture | Action | Org command |
|---|---|---|
| `r`, or right click on the background and « Réviser » | Start the review. Without a memory: the toast « Aucun souvenir à réviser : déposez-en d'abord » | |
| `SPC`, or click on the card | Show the hidden memory | |
| `j` or `→`, or the button « Je savais » (`RET`) | I knew it: next landmark | |
| `k` or `←`, or the button « À revoir » | Review again: next landmark | |
| `Escape` | Stop the review, and write nothing | |
| End of the review | Write the step and the next date, in one undo step | `org-schedule`, `org-set-property` |

### Palace of the day

The palace of the day helps you keep the plan of the day in mind
without the agenda. The tasks of the day go on the objects of a
palace, in the order of their time. Then you walk through the palace.

- Right click on a day, then the tile « Ranger » (Put away). Or, in
  the morning ritual, the button « Ranger la journée dans le palais »
  (Put the day in the palace, `p`).
- At the first use, the panel « Palais du jour » (Palace of the day)
  shows a tile for each palace of the directory of the rooms. « Choisir »
  (Choose) keeps the choice in `~/.emacs.d/tadidy/state.eld`. The option
  `tadidy-day-palace` (the file of a palace), when it is set, wins. To
  change the choice, open the menu in a palace (right click) and click
  the tile « Du jour » (Of the day). The tile is gray when this palace
  is already the palace of the day, or when `tadidy-day-palace` is set.
  Without a palace, the toast says « Créez d'abord un palais : clic
  droit sur un jour, Palais » (Make a palace first). `n` ›
  Palais makes one too.
- The memories are the entries of the day in the order of their time,
  then the entries without a time: « 09:30 Appeler Rado », or the title
  only. The done entries and the entry of the palace do not count.
- The first object gets the first entry, and so on, as the tile
  « Remplir » (Fill). The memories are copies: the entries of the agenda do not
  change. One undo step.
- Then the character enters the palace and the free walk starts. The
  toast says « Journée rangée : 6 tâches sur 9 objets » (Day put away:
  6 tasks on 9 objects). With more entries than objects: « Journée
  rangée : 9 tâches sur 12 · 3 sans objet » (3 without an object).

### Decor of the rooms of the palace

The decor of a room is a property of the heading of level 1 of the
room. To read the palace writes nothing.

| Property | Value | Decor |
|---|---|---|
| `TADIDY_DECOR` | `lin`, `sauge`, `brume` | A room of a house with a plain wall of this color (linen, sage, mist), a skirting board and an oak floor |
| `TADIDY_DECOR` | `faience` | A room of a house with white tiles on the lower wall and a floor of gray tiles |
| `TADIDY_DECOR` | `vide` | A plain wall in the color of `TADIDY_COLOR` (white or dark gray by default) and a low floor. No ceiling and no shade |
| `TADIDY_DECOR` | `marbre`, `jade`, `rose`, `ardoise` | A hall of marble of this tint (cream, jade, powder pink, slate blue), with tall windows and chandeliers |
| `TADIDY_DECOR` | `bibliotheque` | Dark wood, shelves full of books, a floor of planks |
| `TADIDY_DECOR` | `jardin` | The sky of the day or of the night, far hills, trees, hedges, grass and flowers. The sign is on a post |
| `TADIDY_DECOR` | `grotte` | The rock and the stalactites of the cave |
| `TADIDY_DECOR` | `image` | The image of `TADIDY_BACKGROUND` on the wall, from the ceiling to the wainscot |
| `TADIDY_BACKGROUND` | An image file: PNG, JPEG or SVG | The image of the decor `image`. A relative path starts from the directory of the file of the room |
| `TADIDY_COLOR` | `#rrggbb` or a color name of Emacs | The color of the wall of the decor `vide`. A color that Emacs cannot read gives the default color |

- Without `TADIDY_DECOR`, or with an unknown value, the room has the
  house of its rank: `lin`, `sauge`, `brume`, then `lin` again. With
  `image`, an image that is missing or that cannot be read also gives
  this house, with no error.
- The image covers the wall and keeps its proportions: ImageMagick (or
  GraphicsMagick) crops it at its center. Tadidy keeps the crop in
  `tadidy/backgrounds/` of `user-emacs-directory`, and makes it again
  only when the image or the size of the wall changes.
- The partition between two rooms has the style of the room at its
  left. A house: a wall a little darker than its wall, with a door in
  a light frame. `vide`: a wall in its color with the thin outline of
  a door. The other decors: an arch in a wall of cream marble.
- No decor puts things on the floor in front of the wall: pedestals,
  lamps, columns, crystals and rocks are objects, that you put in the
  mode Construire (category « Palais »).
- An object on the floor or on a surface has a soft shadow below it.
  An object on the wall has a soft shadow behind it.
- The texts at the top and at the bottom of the screen have an
  outline: you can read them on a light decor and on a dark decor.

To change the decor with no writing in Org: right click on the
background of the palace, then the tile « Décor » (Decor: the room
under the pointer), or right click on the sign of a room, then the
tile « Décor ». The panel « Décor de la pièce » (Decor
of the room) shows a thumbnail for each decor, « Image personnelle… »
(Your own image), the images of your library and « Par défaut »
(Default). With the thumbnail « Vide », the line « Couleur » (Color)
shows: « Auto » (the default color) and seven swatches. A color of
your own in `TADIDY_COLOR` shows as one more swatch.

| Gesture | Action | Org command |
|---|---|---|
| A thumbnail, then « Appliquer » (Apply, `RET`) | Writes `TADIDY_DECOR` (and `TADIDY_BACKGROUND` for an image, `TADIDY_COLOR` for « Vide ») in one undo step, with the toast « Décor changé : ROOM ». Another decor removes `TADIDY_COLOR` | `org-set-property` |
| « Image personnelle… », then « Appliquer » | Asks for the file (SVG or PNG) after the panel. The switch « Garder l'image dans ma bibliothèque » (Keep the image in my library) keeps a copy | `org-set-property` |
| « Par défaut », then « Appliquer » | Removes the properties: the room gets the house of its rank again | `org-delete-property` |
| « Annuler » (Cancel, `Escape`) | Changes nothing | |

### The project district

A room of kind `district` (`#+TADIDY_ROOM: district`): a cobbled street
at the end of the day. Two rows of facades move slower than the street
(parallax). The sky of the evening has a low sun; at night, it is dark
blue with the moon and stars, the windows are lit and the street lamps
light the sidewalk. Leaves fly, and birds cross the sky.

- Each entry with a TODO keyword, at any level, with a date or not, is
  a house. A heading without a keyword is not in the district.
- The houses stand in blocks: one block for each keyword of the file
  (`#+TODO:`, else `org-todo-keywords`), in their order. A sign on a
  post at the start of each block gives the keyword under the pointer. A block
  without houses keeps its place.
- The drawing of a house gives its state: a house to build for an open
  keyword, a house in work for DOING, NEXT, STARTED, EN-COURS or the
  second open keyword, a house that sleeps for WAIT, WAITING, HOLD or
  ATTENTE, and a finished house for a done keyword.

| Key or gesture | Action | Org command |
|---|---|---|
| Drag a house to another block | Give it the keyword of that block, with the party of a done entry for a done keyword | `org-todo` |
| `t` | Done | `org-todo` |
| `RET` | The sheet of the entry | |
| `c` | New TODO entry at the end of the file | `org-insert-todo-heading` |
| `Suppr`, `C-/` | Delete, undo | `org-cut-subtree` |

### Worlds

A world is an Org file as one room: for example the plan of an
article, of a talk or of a story. Each heading is an object, and the
order of the file is the path of the character. A world is not the
[Living world](#living-world) of the road.

To open a world:

- In an Org buffer that visits a file, run `M-x tadidy-world`. Tadidy
  opens this file as a world.
- In another buffer, `M-x tadidy-world` asks for the file: « Monde
  (fichier Org) : » (World, Org file).
- `n` › Importer (Import), or in the sewer, right click on the
  background, then « Importer »: the field « Fichier » (File) of the
  panel « Créer ». See [Create](#create).
- To make a new world: `n` › Projet, Article or Présentation. See
  [Create](#create).

`M-x tadidy-world` needs no agenda files: `org-agenda-files` can be
empty. It shows the game, and the character enters the world at once.
The exit of the world goes back to the road. To open a world writes
nothing in the file.

A file is a world in two cases:

- the file has `#+TADIDY_ROOM: world`;
- its path is in the list `:worlds` of the state file
  (`tadidy/state.eld` in `user-emacs-directory`, the file of the list
  `:found`). `M-x tadidy-world` and the tile « Importer » put the path
  in this list.

The file stays at its place: Tadidy makes no copy.

- A world has one room. The sign on its wall gives its progress, for
  example « Monde · 5/7 complets » (World, 5/7 complete). See [The
  world grows](#the-world-grows).
- Each heading of the file, at any level, is an object. The order of
  the file is the path of the character.
- The section of an object is its body up to the next heading. Its
  subheadings are other objects.
- The popover of an object gives its title and the first line of its
  section, else « Section vide » (Empty section).
- A world has no memories and no review.
- The properties of the world (`TADIDY_DECOR`, `TADIDY_BACKGROUND`,
  `TADIDY_COLOR`, `TADIDY_WIDTH`) are in the property drawer of the
  file, before the first heading. When the file starts with a heading,
  Tadidy first adds an empty line at the top, in the same undo step.
- Each object keeps its properties in its own heading (`TADIDY_X`,
  `TADIDY_Y`, `TADIDY_ASSET`, `TADIDY_IMAGE`, `TADIDY_SCALE`), as in
  the palace. An object without `TADIDY_X` and `TADIDY_Y` stands on the
  floor at the next free place. Tadidy writes them at the first move of
  the object only: to read a world writes nothing.

```org
#+TITLE: Pourquoi Org est un moteur de jeu
#+TADIDY_ROOM: world
* Accroche                <- object, level 1
:PROPERTIES:
:TADIDY_X: 250
:TADIDY_Y: 0
:TADIDY_ASSET: home-boite-lettres
:END:
Un fichier texte peut-il devenir un niveau de jeu ?   <- section of Accroche
** Trop de listes         <- object, level 2
```

A world uses the tools of the memory palace: the mode Construire
(`E`), the catalogue and its bar of tiles, the object panel, the drag
of an object with its hold (floor, wall, ceiling, surface), the drop of
an image file, the exit door, the breadcrumb and the live update. See
[The memory palace](#the-memory-palace) and [Build the palace,
numbers and red thread](#build-the-palace-numbers-and-red-thread).
In a world, the numbers and the red thread (`F`) go through all the
objects, in the order of the file. The labels say « monde » (world) in
place of « pièce » (room): for example « Fond du monde… » and the toast
« Monde agrandi : TITRE ». In a world, the object panel has one more
row: the chips « Présentation » (Presentation). See [Play a
world](#play-a-world). The free walk is only in a memory palace.

| Key or gesture | Action | Org command |
|---|---|---|
| `TAB`, `S-TAB` | Go to the next or the previous object, in the order of the file | |
| `RET`, or double click on an object | Open its section in the editor of rary, in a window at the right of the game, with the focus. The editor shows only this subtree in Org, with the property drawers folded. The text has a proportional font, the tables and the code a fixed font. Write in Org: each change draws the world again. The buttons at the top close it: « Enregistrer » (Save, `C-c C-c`) saves the file, closes the editor and gives the focus back to the game; « Annuler » (Cancel, `C-c C-k`) closes it without a save. Each file has one editor: the next object replaces it | `org-narrow-to-subtree` |
| `e` | Open the object in the floating editor, as on the road | |
| `P`, or right click on the background then « Jouer » (Play) | The play: each object presents its section, in the order of the file. See [Play a world](#play-a-world). With no object: « Aucun objet dans ce monde » (No object in this world) | |
| `i`, or the button « Aperçu » (Preview) of the popover, or right click on an object then « Aperçu » | The preview: only this object presents its section. See [Preview an object](#preview-an-object) | |
| `c`, or right click on the background then « Section » | The panel « Nouvelle section » (New section): see below | `org-insert-heading` |
| Double click on the background | New object at this point: the object panel | `org-insert-heading` |
| Click in the world, stamp armed (mode Construire) | New object at this point, with no panel | `org-insert-heading` |
| `M-↑`, `M-↓` | Move the object and its subtree before or after the heading of the same level: the path changes. One undo step. With no such heading: the toast « Aucun objet de même niveau avant » (No object of the same level before) or « … après » (after) | `org-move-subtree-up`, `org-move-subtree-down` |
| Drag an object | Move it in the world | `org-set-property` |
| `t`, `Suppr`, `C-/`, `C-?` | Done (for a heading with a TODO keyword), delete, undo, redo | `org-todo`, `org-cut-subtree` |
| `r` | No review: the message « Un monde n'a pas de souvenirs à réviser » (A world has no memories to review) | |

The place of a new heading in the file follows the place of the
object from the left to the right. Each new object is one undo step.

- The new heading goes after the subtree of the object with the
  largest x at the left of the new object, at the level of that object.
- With no object at the left, it is a heading of level 1 before the
  first heading.

The right click on the background of a world gives tiles in three
sections, then « Sortir » (Exit):

- Présenter (Present): « Jouer » (Play) and « Publier » (Publish).
- Créer (Create): « Section » (the panel « Nouvelle section ») and
  « Modèle » (Template: save the sections of the world as a template).
- Construire (Build): « Construire », « Décor » (the decor panel of
  the palace), « Agrandir » (Make wider: one screen more, in
  `TADIDY_WIDTH`) and « Fil rouge ».

Add sections fast:

1. Press `c`. The panel « Nouvelle section » (New section) shows, with
   the field « Titre » (Title).
2. Type the title, then press `RET` (« Ajouter », Add). The section
   goes at the end of the file, 250 units at the right of the last
   object, with the next drawing of the floor. In a project, it is a
   `TODO` heading.
3. The panel stays, with an empty field: type the next title.
4. Press `Escape` (« Terminer », Done) to close the panel.

Each section is one undo step. The world gets wider with its
objects. To change the drawing or the note of a section, use the tile
« Modifier » (Edit) of its object: the object panel.

Save a template of yours:

1. Right click on the background, then « Modèle » (Template).
2. Type the name of the template (first the title of the world), then
   press `RET` (« Enregistrer », Save).

The template keeps the titles of the headings of level 1, with no
`TODO` keyword, in the list `:world-templates` of the state file. A
template with the same name is replaced. The toast says « Modèle
enregistré : NOM » (Template saved: NAME). The chips « Modèle » of
Projet, Article and Présentation show your templates after the
templates of Tadidy.

After the keys to walk, the help line at the bottom of the screen
gives « TAB S-TAB objet suivant, précédent · P jouer · c section ·
glisser : placer · RET ouvrir · Échap sortir ».

The demo has a world: `demo/rooms/article.org`, « Pourquoi Org est un
moteur de jeu » (Why Org is a game engine), with 7 headings. It shows
the five ways to present a section: see [Play a world](#play-a-world).
Two of its headings are TODO tasks that are not done. Thus the world
opens at « Monde · 5/7 complets », at stage 2.

In a world, the time bar gives the hour, the session and the total of
the Org clock, and the world stays dim until you clock in. See
[The time bar](#the-time-bar). On the road, an entry that opens a
world has a herald in place of the door: see [The herald](#the-herald).

### Play a world

The play of a world presents its sections one by one, as in a talk.
Each object presents its section on a card.

To start the play:

- In a world, press `P`.
- Run `M-x tadidy-play`.
- Right click on the background of the world, then « Jouer » (Play).

In a memory palace, `P` stays the free walk (the tile « Promenade »,
Walk).

The play goes through the objects in the order of the file. It starts
at the object near the character, else at the first object. For each
object:

1. The character walks to the object.
2. The object presents the title and the text of its section.
3. The play waits for you. Nothing goes on by itself.

| Key or gesture | Action |
|---|---|
| `→` | Next page, else the next object |
| `Espace` (Space) | While the text types: show all the text at once. Else as `→` |
| `←` | Previous page, else the last page of the previous object |
| `RET` | Open the section in the editor, as `RET` in a world, and stop the play |
| `Échap` or `q` | Stop the play |
| Click on an object | Go to this object |

These keys come before the keys of the game. The other keys do
nothing. `C-x`, `M-x`, `C-g` and `C-h` keep their command. A click on
the toolbar does nothing. The key caps of the time bar and the
breadcrumb still work.

During the play:

- The room is lit. The dark layer of the clock hides. It comes back
  at the end when no clock runs in the world.
- The numbers and the red thread hide. The time bar stays.
- A line at the bottom of the screen gives « 3 / 7 · TITRE · → suivant ·
  ← précédent · Espace page · Échap fin » (object 3 of 7, title, next,
  previous, page, end).

#### Preview an object

The preview presents one object only, as the play does: you see the
result of a section without playing the whole world.

- Near an object of a world, press `i`. With no object near the
  character, `i` takes the selected object.
- Or click the button « Aperçu » (Preview, an eye) of the popover of
  the object.
- Or right click on the object, then the tile « Aperçu ».

The character walks to the object, then the object presents its
section in its way. The keys of the play work. After the last page,
`→` stops the preview. Before the first page, `←` stops it too. There
is no card « Fin ». The line at the bottom starts with « Aperçu »
in place of « 3 / 7 ».

#### The five ways

The property `TADIDY_SHOW` of the heading gives the way to present
the section. With `bubble`, the card is a speech bubble.

| `TADIDY_SHOW` | Chip | What you see |
|---|---|---|
| `bubble` | « Bulle » (Bubble) | A speech bubble above the object, with a tail to it. The text types at 40 characters a second. The object plays its reaction |
| `open` | « Ouvrir » (Open) | The object grows by 8 % and glows. A card rises from it and fades in |
| `scroll` | « Parchemin » (Scroll) | A warm parchment card with two rolls. It unrolls down |
| `board` | « Tableau » (Board) | A white card with a thin frame. Each line is a bullet. The image is at the right |
| `full` | « Plein écran » (Full screen) | The camera goes to the object. Then a card covers 80 % of the canvas: large title, text and image. Use it for a talk on a projector |

With no property (« Auto »), the drawing of the object gives the way:

- persons, animals and the bust: `bubble`;
- containers: `open`. These are the mailbox (« Boîte aux lettres »),
  the chest, the wardrobe, the chest of drawers, the cupboard, the file
  cabinet, the bookcase and the books;
- all the other drawings and your own images: `board`.

When the way is not automatic, the popover of the object shows it after
its first line, for example « · Bulle ».

To choose the way, use the object panel of a world. It has a row of
chips « Présentation » (Presentation): « Auto », « Bulle », « Ouvrir »,
« Parchemin », « Tableau » and « Plein écran ». « Enregistrer » (Save)
or « Créer » (Create) writes `TADIDY_SHOW` in the same undo step as the
other properties. « Auto » removes the property. The object panel of a
memory palace has no such chips.

```org
** Les propriétés sont la carte
:PROPERTIES:
:TADIDY_SHOW: full
:END:
TADIDY_X et TADIDY_Y gardent la place de chaque objet.
[[./schema.svg]]
```

#### The card

The card stays between the time bar and the help line. Its size on
the screen is the same at each zoom. Its place follows these rules, in
this order:

1. Above its object, and above all the objects under the card.
2. Else beside the object, on a side with no object under the card.
   The right side comes first.
3. Else above, with fewer lines on each page.

These rules are not for `full`: its card covers 80 % of the canvas.

The card shows the body of the heading, up to the next heading:

- The planning line, the drawers, the `#+` lines and the `#` comments
  do not show.
- The lines of a paragraph make one line.
- A list item starts with « • ». A check box shows its Org box:
  « [ ] », « [-] » or « [X] ».
- A link shows its description. The emphasis markers do not show.
- An empty section shows « Section vide » (Empty section).

The first image link of the section shows as an image. The file is a
PNG, SVG, JPG, JPEG or GIF file, with a path relative to the Org file.
With `board` and `full`, the image is at the right. With the other
ways, it is below the text of the last page. A missing file shows no
image and no error.

A long section has pages: 6 lines with `bubble`, 8 with `open`,
`scroll` and `board`, 14 with `full`. The card shows « 2/3 » at its
bottom right.

#### The end and the publication

After the last object, the card « Fin » (End) gives the title of the
world. It has three buttons:

- « Rejouer » (Play again): play the world again from the first object.
- « Publier… » (Publish): export the world, see below.
- « Fermer » (Close, `RET` or `Échap`): stop the play.

The tile « Publier » (Publish) of the menu of the background of a
world does the same. It runs
`org-export-dispatch` on the buffer of the world file, in a window at
the right of the game. Choose HTML, Markdown or the exporter of your
blog.

The demo world `demo/rooms/article.org` shows the five ways:
« Accroche » (the mailbox, `open`), « Le problème » (`board`), « Trop
de listes » (`scroll`), « L'idée » (the bust, `bubble`) and « Les
propriétés sont la carte » (`full`, with the image
`demo/rooms/schema.svg`).

### The world grows

A world grows when you write. Each object is complete or a sketch. The
progress of the world gives its stage, and each stage furnishes the
room.

An object is complete in these cases:

- The object has a TODO keyword, and this keyword is a done keyword
  (`DONE`, for example).
- The object has no keyword, and its section has text. The drawers,
  the planning line and the `#` lines do not count.

An object that is not complete is a sketch:

- A sketch is transparent: its opacity is 0.45.
- When a sketch becomes complete while the world shows, it gets its
  colors in 0.4 s, with a small burst of sparkles. The change can come
  from the Org window, from `t` on a task, or from a save out of Emacs.
- When the world opens, nothing happens.
- The play does not change the look of the objects.

The progress of the world is the number of complete objects of all
the objects. The sign on the wall gives it, for example « Monde ·
5/7 complets » (World, 5/7 complete). With no object, the sign gives
« Monde · 0 objet » (World, 0 object). The plural follows the first
number: 0 and 1 are singular, for example « 1/7 complet ».

To count the words, put the keyword `#+TADIDY_WORDS:` with your goal
at the top of the file. The goal is a number more than 0:

```org
#+TITLE: Pourquoi Org est un moteur de jeu
#+TADIDY_ROOM: world
#+TADIDY_WORDS: 1500
```

With this keyword, the progress is the number of words of all the
sections divided by the goal, at most 100 %. The words of the titles
do not count. The sign gives « Monde · 820/1500 mots » (World,
820/1500 words).

The progress gives the stage of the world. The world is a home that
you furnish when you write:

| Stage | Progress | What comes in the room |
|---|---|---|
| 0 | Below 25 % | Nothing: the bare room |
| 1 | From 25 % | Plants at the foot of the wall, and rugs on the floor |
| 2 | From 50 % | Windows with light on the wall, and lit floor lamps |
| 3 | From 75 % | Pictures on the wall, and vases |
| 4 | 100 % | A garland of small lights under the ceiling, and golden dust |

Each stage keeps the things of the stages below it. These things are
decor:

- Tadidy calculates them. It never writes them in Org.
- The pointer and the click do nothing on them. They have no platform.
- They stay behind the objects and never cover an object.
- They have the same place at each drawing.
- They show also in the cave (a secret world) and with the decor
  « Vide » (Empty).

When the stage goes up while the world shows:

- A soft glow fills the room, and the toast says « Le monde grandit »
  (The world grows).
- At 100 %, the fireworks of a completed day go off, with the banner
  « ★ Monde accompli ★ » and the toast « Monde accompli » (World
  complete). See [Completed day](#completed-day).

Nothing happens when the world opens or when the stage goes down. The
dim light of the clock does not change: see [The time
bar](#the-time-bar).

### The quest board

The quest board lists your worlds, with their progress and their next
step.

To open the quest board:

- Press `Q`.
- Click the button « Quêtes » (Quests) of the toolbar: the scroll.
- Right click on the background of the road, then « Quêtes ».
- Right click on the background of the sewer, then « Quêtes ».

The panel « Quêtes » lists each world one time:

- the files of the list `:worlds` (see [Worlds](#worlds));
- the files of the kind « Monde » in `tadidy-rooms-directory`.

The worlds with a next step come first. In each group, the titles give
the order, from A to Z.

Each row gives:

- the title of the world;
- a badge with its progress: « 5/7 », or « 820/1500 » with a goal of
  words;
- a detail line: the time of the clock of the world, then the next
  step.

The time of the clock reads « 1 h 50 » or « 18 min ». At 0, the line
gives no time. The next step is the first object that is not complete,
in the order of the file. The line gives « Prochaine étape : TITRE ·
ven. 11 décembre » (Next step: TITLE, and its date). The date is the
date of its `SCHEDULED`, else of its `DEADLINE`. When all the objects
are complete, the line gives « Accompli » (Complete). A world with no
object gives « Aucun objet » (No object).

For example: « 1 h 50 · Prochaine étape : La preuve · ven. 11
décembre ».

| Key or gesture | Action |
|---|---|
| Click on a row, or `RET` | Close the panel, enter the world and go to its next step |
| `↑`, `↓` | Select a row |
| `n`, or the button « Nouvelle quête… » (New quest) | Open the panel « Créer » on the tile Projet (Project). See [Create](#create) |
| `Échap` | Close the panel |

With no world, the panel gives « Aucune quête » (No quest).

The quest board reads each world file. When the file is closed, Tadidy
opens it, reads it, and closes it again: no buffer stays open.

### Secret ways and the cave

- An entry with the property `TADIDY_SECRET: t` and with
  `TADIDY_ROOM` or subheadings has no door and no sign. Its way in is a
  hatch on its right, invisible from far away. On a cloud or a
  platform, the hatch is a glowing slit under the entry, on its
  support: the character sinks into the cloud behind its edge, and
  fades. When the character
  comes at less than 120 units, a short glow and a few sparkles reveal
  it, with the toast « Passage secret trouvé » (secret passage found).
  `↓` on the hatch enters.
- A room file with `#+TADIDY_SECRET: t` has a crack in the wall of the
  sewer in place of a door, revealed in the same way. `↑` in front of
  it enters.
- A found way stays visible: Tadidy keeps it in the list `:found` of
  its state file (`tadidy/state.eld` in `user-emacs-directory`).
- A secret room opens in the cave: violet and turquoise rock,
  stalactites, crystals on the ground that move with their halos, rocks, and
  fireflies in place of the drops. A workshop keeps its tower. A room
  file keeps the layout of its kind: the memory palace (with its
  objects on the ground) or the project district.

### Live update and limits

A change of the Org file (in its buffer, a save, or a change out of
Emacs) draws the room again, as on the road. When the source of the
room goes away (the entry is deleted or gets another title), Tadidy
goes back to the place below it, with a toast.

## Week view

`w` moves the camera back: the road shows the 7 days of the week of
the character, from Monday to Sunday. At the smallest zoom of the
game, `-` and the wheel down do the same.

- Each day shows six images at most on the ground, in two columns and
  three rows. Its name (« Lun 30 », Mon 30) is just above. The weather
  of its load is above the name (sun, cloud, storm, as in the month
  view). A gauge of the done entries is in the ground. The names of
  the week are on one line, just above the highest images. The images
  follow the rule of the month view: first the marked entries (with
  the icon of their mark at the top right), then the done entries
  (their win image, larger, on a gold glow), then the heavy tasks,
  then the next meetings.
- The decor is a simpler form of the game style: a sky gradient,
  clouds, a far chain of hills and a near one, one hill for each day,
  the wooden ground. Each day has its sky column, in its color. Today
  has its name on a gold pill and a halo. No hours, no labels, no
  dust: eight objects at most for each day, nine with the crown of a
  completed day. The images move, as in the game.

| Key | Action |
|---|---|
| `←`, `→` | Select a day. At the edge of the week, the neighbor week shows |
| `f`, `b` | Next week, previous week |
| `.` | Week of today |
| `j` | Week of a date |
| `RET`, `w`, `+`, `0`, wheel up | Go back to the game on the selected day |
| `m` | Month view of the selected day |

Mouse: a click selects a day, a double click opens it in the game. A
right click on a day gives the menu of the day (see [Add with a right
click](#add-with-a-right-click)). Its tile « Tâche » (Task) opens the
creation panel, with no time. `j` opens the date panel.
Drag an image to the column of another day: its entry gets this day and keeps its time (`org-schedule`, `org-deadline` or the timestamp), then the week draws again. `Échap` (Escape) during the drag changes nothing.

## Month view

`M-x tadidy-month` shows the current month as a map, in the buffer
`*tadidy mois*`. One tile for each day, from Monday to Sunday. `m` on
the road (`tadidy-month-open-from-road`) opens the month of the day of
the character, or of the day that you selected in the week view.

A tile shows:

- the number of the day;
- the icon of the mark of the day, next to the number, when an entry
  of the day has a mark (in this order: urgent, important, star,
  heart);
- three images at most: first the marked entries, then the done
  entries (their win image, for example `clinic-done`, else their
  image), then the heavy tasks (the monster), then the next meetings;
- a gauge at the bottom: the part of the done entries;
- the weather of the load, at the top right. The load is the sum of
  the minutes of the entries: the effort, else the duration, else
  30 minutes. Below half of `tadidy-month-free-hours` (8 hours by
  default): sun. Below these hours: cloud. More: storm;
- a crown on the top edge, for a completed day.

A gold ring is around today. A past day with entries that are not done
is pale. The days of the neighbor months are pale and empty. The
weekend has a dawn color.

| Key | Action |
|---|---|
| Arrows | Select a day. At the edge of the month, the neighbor month shows |
| `TAB`, `S-TAB` | Next or previous day with entries |
| `RET` | Open the selected day on the road |
| `w` | Week of the selected day, in the week view of the road. There, `m` comes back to the month |
| `n` or `f`, `p` or `b` | Next month, previous month |
| `.` | Current month |
| `j` | Go to the month of a date, in the date panel |
| `g` | Read the month again |
| `?` | Key panel of the month, with the Org keys |
| `C-/` | Undo the last action of Tadidy in Org (an entry added here) |
| `q` | Close the window |

Mouse: a click or a double click on a tile opens the day. The single
click waits for the double click delay, so that the second click does
not act on the road. The pointer on a tile opens a popover: the date,
« 4/7 faits · 2 rendez-vous · charge légère » (4/7 done, 2 meetings,
light load) and the button Ouvrir (Open). The toolbar at the top right
has the keys `p`, `n`, `.`, `j`, `w` and `?`. A right click on a tile
opens its menu panel: « Ouvrir le jour » (Open the day), « Ajouter ce
jour-là… » (Add on this day, the creation panel with no time), « Mois
courant » (Current month) and « Aller à un mois… » (Go to a month).
Drag an image of a tile to the tile of another day: its entry gets this day and keeps its time, then the month draws again. A release out of the grid or `Échap` (Escape) changes nothing.

Tadidy reads a month through the Org agenda, day by day (about 30 ms
for each day for a file of 400 headings). Tadidy keeps each day that
it read in memory while the file does not change. When the read takes
more than 0.15 s, the tiles show empty, then fill in batches.

## Entry sheet

`RET`, the double click on an entry, and « Ouvrir » (Open) of the
popover and of the menu panel open the sheet of the entry: a panel
next to the object, in two columns. The title of the panel is the
title of the entry.
In the week view and in the month view, `RET` still opens the day.

| Section | What it changes in Org |
|---|---|
| Titre (Title) | The text of the heading, with `org-edit-headline`. The keyword `TODO`, the priority and the tags stay. An empty title shows an error. |
| Quand (When) | The date and the time, as text. The field « Heure » (Time) takes `HH:MM` (or `9h30`). An empty field means no time. « Changer la date… » (Change the date) opens the [date panel](#date-panel), then the sheet comes back with your values. Tadidy uses the Org command of the kind of the entry: `org-schedule`, `org-deadline`, or the plain timestamp of a meeting. |
| Durée (Duration) | 15 min, 30 min, 1 h, 2 h or Aucune (None), and the duration of now when it is another value. The duration gives the end of the time range, for example `<2026-10-08 jeu. 14:30-15:00>`. With no time, the duration has no effect. |
| Lieu (Place) | The property `LOCATION`. An empty field removes it. |
| Priorité (Priority) | A, B, C or Aucune (None), with `org-priority`. |
| Étiquettes (Tags) | The tags, separated by spaces, with `org-set-tags`. `TAB` completes with the tags of your agenda files. A tag with a bad character shows an error. |
| Dessin (Drawing) | Tiles in color: the drawing of now, the drawings of the types of the creation panel, up to 13 images of your library, and « Par défaut » (Default). The button « Gérer mes images… » (Manage my images) opens the [image library](#image-library). At its close, the sheet comes back. |
| Taille (Size) | Petit, Normal, Grand, Très grand: the property `TADIDY_SCALE`. |
| Marque (Mark) | Étoile, Important, Cœur, Urgent or Aucune: the property `TADIDY_MARK`. |

The buttons:

- « Enregistrer » (Save, `RET`) writes all the changes in Org at
  once. There is one undo step and one toast: « Fiche enregistrée :
  Titre » (Sheet saved: Title), with « Annuler » (Undo). With no
  change, Tadidy writes nothing.
- « Fait » (Done), for an open entry, writes the changes and marks the
  entry as done, in the same undo step.
- « Org brut » (Raw Org) opens the entry in the floating editor. See
  [Entry editor](#entry-editor).
- « Annuler » (Cancel, `Échap`) closes the sheet. Nothing changes.

A bad value (an empty title, a bad time, a bad tag) shows an error
below its field, and Tadidy writes nothing. A sexp entry and a habit
with no `SCHEDULED` have no field « Heure » (Time) and no « Durée »
(Duration): the sheet tells why.

## Entry editor

`e` and the button « Org brut » (Raw Org) of the sheet open the Org
entry in the rary editor. It is an indirect buffer narrowed to the
subtree: you edit the real file.

- By default, the editor is a floating window above the object
  (`rary-text-edit-display`).
- `C-c C-d` moves it: to the right, then to the bottom, then floating
  again. The next editors open at the same place.
- The header has three buttons: « Enregistrer » (Save: saves and
  closes), « Annuler » (Cancel: closes, the Org buffer keeps your
  changes) and the place (« À droite », « En bas » or « Flottant », as
  `C-c C-d`).
  Drag the header to move the floating window.
- A click out of the floating window saves and closes it.
- When the editor closes, the game draws again.

## Toasts and undo

Each verb of Tadidy shows a toast at the bottom center of the canvas,
for example « Fait : Lire RFC » (Done: Lire RFC) or « Replanifié à
15:30 » (Rescheduled to 15:30). The toast stays 6 seconds, longer while
the pointer is on it. The help line of the bottom hides while a toast
shows. When the action gives an Org key, the message in the echo area
still gives it, for example « Fait. Dans Org : C-c C-t » (Done. In
Org: C-c C-t).

The toast of a verb that writes in Org has the button « Annuler »
(Undo). The button and `C-/` (or `C-_`, or `C-x u`) undo the last
verb: done, reschedule, drag, remove the time, size, mark, image,
sheet, delete, archive, add, and remove an image from the library.

- Before each verb, Tadidy keeps the text of the heading and its
  subtree. The undo puts this text back at its place, saves the file
  (when it had no changes before) and draws the day again.
- The undo of an added entry deletes the entry.
- The undo of an archive also removes the copy from the archive file.
  When that copy is not the last heading with this title in the archive
  file, nothing changes and a toast tells why. Only the default archive
  command, `org-archive-subtree`, has an undo.
- When the entry changed in Org after the verb, or its file is closed,
  nothing changes and a toast tells why.
- Tadidy keeps the last 50 actions. With no action, the toast says
  « Rien à annuler » (Nothing to undo).

`C-?` (or `C-M-_`, or the button Rétablir of the toolbar) does the last
undone action again. The toast says « Rétabli : Fait : Title » (Redone:
Done: Title), with « Annuler » (Undo).

- Each undo that works goes on the redo stack. A group (for example
  « 3 entrées replanifiées », 3 entries rescheduled) comes back as one
  step.
- A new verb empties the redo stack, as in an editor.
- When the entry changed after the undo, nothing changes and a toast
  says « Impossible de rétablir : l'entrée a changé depuis » (Cannot
  redo: the entry changed).
- An archive and the removal of an image from the library also change
  a file out of the entry: they have no redo. The toast tells why. Do
  the verb again.
- With no undone action, the toast says « Rien à rétablir » (Nothing
  to redo).

The undo of Tadidy is not the undo of Emacs: in an Org buffer, `C-/`
is the undo of Org, as usual.

## Date panel

`j`, the calendar button, the tile « Date… » and « Replanifier »
(Reschedule) open a panel on the canvas:

- four chips: Aujourd'hui (Today), Demain (Tomorrow), Lundi prochain
  (Next Monday) and Dans une semaine (In a week);
- a calendar of the month, in French, from Monday. Today has a ring.
  A dot marks each day with an open entry. A click selects a day, a
  double click chooses it at once. The arrows move the day,
  `<prior>` and `<next>` move it by a month, `<home>` goes to today;
- a text field « Autre date » (Other date) with the syntax of the
  prompt of `org-read-date`: `+2d`, `fri`, `2027-01-15`... It also
  takes the French day names (`lun`, `ven`, `vendredi`), `demain` and
  `aujourd'hui`. During the typing, the line below the field gives the
  date that Tadidy understands, or an error in red.

A chip, a day of the calendar and the field give the same date: the
calendar selects it, and the line below the field shows it.
`RET` chooses the date. With no choice, the date stays: the day of the
view, or the day of the entry. Replanifier (Reschedule) keeps the time
of the entry and uses the Org command of its kind (`org-schedule`,
`org-deadline`, or the timestamp of a meeting).

## Add with a right click

Right click on the ground, the sky, an empty cloud or a platform: the
menu panel of the day. Its title is the date. Its subtitle is the time
of that point (« 10:30 »), or « sans heure » (no time) in the sky, on
a cloud and in the habit pen.

<p align="center">
  <img src="docs/clic-droit.png" alt="The menu of a day: « Vendredi 4 décembre », « sans heure » (Friday 4 December, no time). The section Créer (Create) has the tiles Tâche (Task), Projet (Project), Article, Présentation (Presentation), Palais (Palace), Quartier (District) and Importer (Import). The section Aller (Go) has Quêtes (Quests), Aujourd'hui (Today), Date… and Souterrain (Sewer). The section Jour (Day) has Ranger (Put away) and Actualiser (Refresh). The foot gives « n Créer · Q Quêtes · . Aujourd'hui »" width="460">
</p>

- Créer (Create): « Tâche » (Task) opens the creation panel below, at
  the time of the point. The other tiles (Projet, Article, Présentation,
  Palais, Quartier, Importer) open the panel « Créer » on that tile.
  See [Create](#create).
- Aller (Go): « Quêtes » (Quests, see [The quest
  board](#the-quest-board)), « Aujourd'hui » (Today), « Date… » (the
  [date panel](#date-panel)) and « Souterrain » (Sewer, see [Make a
  room](#make-a-room)).
- Jour (Day): « Ranger » (Put away, see [Palace of the
  day](#palace-of-the-day)) and « Actualiser » (Refresh).

The foot of the panel gives the keys of the main actions. A click on a
tile runs it at once. With the keyboard, `←` and `→` select a tile and
`RET` runs it. A double click on the ground opens the creation panel
at once.

The creation panel has the form of the [sheet](#entry-sheet), in two
columns. At the left:

- the field « Titre » (Title). `RET` in the field adds the entry;
- « Quand » (When): the date and the time as text, the chips of the
  time (the time of the point, 30 minutes later, one hour later, or
  « Sans heure », No time) and the button « Changer la date… » (Change
  the date). It opens the [date panel](#date-panel), then the creation
  panel comes back with your values. In the week view and the month
  view, the entry has no time;
- « Durée » (Duration): 15 min, 30 min, 1 h, 2 h or Aucune (None, the
  default). The duration gives the end of the range, for example
  `<2026-10-08 jeu. 10:30-11:30>`;
- « Lieu » (Place, the property `LOCATION`), « Priorité » (Priority)
  and « Étiquettes » (Tags, with the completion of `TAB`), as in the
  sheet.

At the right, the drawing of the entry, in tiles with their image, in
three groups: « Type » (the types below), « Habitude » (Habit) and
« Mes images » (My images: the images of your library, by their file
name, and « Image personnelle… », Your own image). One choice for all
the groups. Then « Taille » (Size, `TADIDY_SCALE`), « Marque » (Mark,
`TADIDY_MARK`) and the button « Gérer mes images… » (Manage my
images): the [image library](#image-library), then the panel comes
back.

An empty title or a bad tag shows an error under its field, and
nothing is added.

`org-capture` adds the entry at once, with a temporary template:
`SCHEDULED` at the day and the time that you chose. The values that
are not the default values go in the same capture: the end of the
range, the priority, the tags, and the properties `LOCATION`,
`TADIDY_SCALE` and `TADIDY_MARK`. One undo removes all. A toast says
« Créée : Titre » (Added: Title), with « Annuler » (Undo). The message
gives the Org key: « Créée. Dans Org : C-c c » (Added. In Org: C-c c)
(or `M-x org-capture`). `c` still opens `org-capture` at the time of
the character, with its capture buffer.

| Type | What Tadidy writes in Org | Image |
|---|---|---|
| Tâche (Task) | `TODO` | chest, or the image of the title |
| Rendez-vous (Meeting) | tag `:meeting:` | person |
| Appel (Call) | `TODO`, tag `:appel:` | phone |
| Courrier (Mail) | `TODO`, tag `:mail:` | mailbox |
| Rappel (Reminder) | tag `:rappel:` | panel |
| Repas (Meal) | tag `:restaurant:` | restaurant |
| Médecin (Doctor) | tag `:medecin:` | clinic |
| Tâche lourde (Heavy task) | `TODO`, `:TADIDY_ASSET: monster` | monster |
| Habitude (Habit: Sport, Plantes, Lecture, Méditation, Eau, Journal, Sommeil, that is sport, plants, reading, meditation, water, journal, sleep) | `TODO`, repeater `.+1d`, `:STYLE: habit`, `:TADIDY_ASSET: habit-exercise` (or `habit-plants`...) | the image of the habit |
| Image personnelle… (Your own image) | `TODO`, `:TADIDY_IMAGE: ~/path/image.svg` | your image |

Example, Rendez-vous (Meeting) at 10:30:

```org
* Point avec Hery :meeting:
SCHEDULED: <2026-10-08 jeu. 10:30>
```

The same, with Durée 1 h, Lieu « Salle B », Priorité A, the tag
`travail`, Taille Grand (Large) and Marque Étoile (Star):

```org
* [#A] Point avec Hery :meeting:travail:
SCHEDULED: <2026-10-08 jeu. 10:30-11:30>
:PROPERTIES:
:LOCATION: Salle B
:TADIDY_SCALE: 1.4
:TADIDY_MARK: star
:END:
```

Image personnelle (Your own image): the switch « Garder l'image dans
ma bibliothèque » (Keep the image in my library) shows in the panel,
on by default (see [Image library](#image-library)). After `RET`,
choose an SVG or PNG file in the minibuffer. Then Tadidy writes the path of the
file (with `~`) in the property `:TADIDY_IMAGE:`. With no copy, keep
the file at its place. The image fits in 120 x 80 units and keeps its proportions.
When it is done, it grows as the other wins do.

On an entry, the tile « Image » in the menu panel opens the [sheet](#entry-sheet) of the entry, on its section
« Dessin » (Drawing). « Enregistrer » (Save) writes or replaces the
property with `org-entry-put` (in Org: `C-c C-x p`): `:TADIDY_ASSET:`
for a type, `:TADIDY_IMAGE:` for an image of your library (Tadidy
removes the other property). « Par défaut » (Default) removes the two.
Only the day of the entry draws again.

In the week view, the tile « Tâche » of the menu of a day opens the
same creation panel, with no time. In the month view, a right click on
a day gives « Ajouter ce jour-là… » (Add on this day): the same
creation panel, with no time.

### Image library

Keep your images in a library for quick access. The library is the
directory `tadidy-image-library` (by default
`~/.emacs.d/tadidy/images/`). Tadidy makes it when you keep the first
image.

- In the creation panel, « Image personnelle… » (Your own image) with
  the switch on copies the file into the library, and `:TADIDY_IMAGE:`
  gives the path of the copy. When the library has a file with the
  same name, the copy gets `-2`, `-3`... Tadidy does not copy a file
  of the library.
- The creation panel shows the images of the library by their name
  (with no extension), in alphabetical order, before « Image
  personnelle… ». The section « Dessin » (Drawing) of the sheet shows
  them as tiles in color. A choice uses the image at once.
- « Gérer mes images… » (Manage my images), in the sheet, or
  `M-x tadidy-images` opens the panel of the library:
  - the field « Chercher » (Search) filters the images by name, and
    `↑`, `↓` choose in the list;
  - each row shows a thumbnail of the image in color and the number of
    entries of your agenda files that use it, for example « 3 entrées
    l'utilisent » (3 entries use it);
  - « Ajouter… » (Add) reads an SVG or PNG file in the minibuffer and
    copies it into the library;
  - « Renommer » (Rename) gives the selected image the name of the
    field « Nom » (Name). An empty name or a name of the library shows
    an error. The entries that use the image get the new path in
    `:TADIDY_IMAGE:`;
  - « Retirer » (Remove) removes the selected image from the library.
    When entries use it, the panel asks first, with « Garder » (Keep)
    and « Retirer quand même » (Remove all the same). These entries
    then show their default image, and their property stays. The
    button « Annuler le retrait » (Undo the removal) puts the file
    back;
  - a line below the buttons gives the result of the last action: no
    toast covers the panel.
- Tadidy writes only in the library and in the property
  `:TADIDY_IMAGE:` of your Org files.

The two properties, by hand:

- `:TADIDY_IMAGE:`: an SVG or PNG file. When the file does not exist,
  the other rules apply.
- `:TADIDY_ASSET:`: the name of a known image (see
  [Your own images](#your-own-images)), for example `person`,
  `monster`, `habit-water`. Tadidy ignores a name with no file.

## Delete and archive

`Suppr` (or `DEL`) deletes the current entry: the selected entry, else
the entry near the character. The Supprimer (Delete) button of the
popover and « Supprimer » (Delete) of the menu panel do the same.
There is no question: the toast « Supprimé : Titre » (Deleted: Title)
has the button « Annuler » (Undo), see [Toasts and undo](#toasts-and-undo).

1. `org-cut-subtree` cuts the heading and its content, with its
   repeater. The text also goes to the Emacs kill ring: `C-y` in an
   Org buffer puts it back.
2. Tadidy saves the file when it had no changes before. Only the day
   of the entry draws again. The object becomes smaller and fades out
   in 0.25 s, in a little dust.
3. The message gives the key: « Supprimé (C-y dans Org pour le
   remettre). Dans Org : C-c C-x C-w (marche aussi ici) » (Deleted
   (C-y in Org to put it back). In Org: C-c C-x C-w, works here too).

To get a question first: `(setq tadidy-confirm-delete t)`. A panel then
asks « Supprimer « Titre » ? » (Delete "Title"?). For a habit or a
repeated entry, it tells that all the repetition goes.

« Archiver » (Archive, menu panel) moves the entry to the archive
file with `org-archive-subtree-default`, with no question, with the
same animation. The toast has « Annuler » (Undo). The message says
« Archivé. Dans Org : C-c C-x C-a (marche aussi ici) » (Archived. In
Org: C-c C-x C-a, works here too).

## Size and marks

The property `:TADIDY_SCALE:` gives the size of an object: a number
from 0.5 to 3, rounded to 0.05 (a point or a comma both work). With no
property, the size is 1. The object keeps its feet and its center. The
platform, the cloud, the place of the character and the other clouds
follow.

- The handle: point at an object or select it, and a round handle
  shows at the top right, with a double arrow ↙↗. Drag it to the top
  right to make the object larger, to the bottom left to make it
  smaller: the object changes size live and
  the size shows above it (« Taille 1,4 », Size 1.4). At the release,
  Tadidy writes the property with `org-entry-put` and the day draws
  again. `Échap` (Escape) during the drag changes nothing. The handle
  does not reschedule the entry.
- `<` and `>` remove or add 0.1 to the size of the current object. On
  an AZERTY keyboard, `<` and `>` are on the same key, with no
  `AltGr`. `[` and `]` need `AltGr`.
- The chips « Taille » (Size) of the menu panel: Petit (Small, 0.7),
  Normal (1, which removes the property), Grand (Large, 1.4) and Très
  grand (Very large, 2).
- The message gives the Org command: « Taille 1,4. Dans Org :
  propriété TADIDY_SCALE (C-c C-x p) » (Size 1.4. In Org: property
  TADIDY_SCALE (C-c C-x p)).

The property `:TADIDY_MARK:` gives a mark to an entry, to show it in
the day: `star` (Étoile, Star), `important` (Important), `heart`
(Cœur, Heart) or `fire` (Urgent). One mark only for each entry.

- `*` turns the mark of the current object: none, star, important,
  heart, urgent, none. The chips « Marquer » (Mark) of the menu panel
  give the same choices, and « Aucune » (None).
- A marked object has an animated icon above it, an animated halo and
  a turning ring in the color of the mark on the ground, its label in
  bold in the color of the mark, and a slightly larger size (x 1.1).
- In the week view, the icon of the mark is on the image. In the month
  view, the tile shows the icon of the mark of the day. A marked entry
  comes first when these two views choose their images.

```org
* TODO Déclaration d'impôts
DEADLINE: <2026-12-15 mar.>
:PROPERTIES:
:TADIDY_MARK: fire
:TADIDY_SCALE: 1.4
:END:
```

## Image of each entry

Each entry gets an image. The rules, in this order:

1. the property `:TADIDY_IMAGE:` (your image), then the property
   `:TADIDY_ASSET:` (the name of a known image), see
   [Add with a right click](#add-with-a-right-click);
2. a tag of `tadidy-tag-assets` (`:meeting:` gives the person,
   `:note:`, `:rappel:` and `:reminder:` the panel);
3. a habit gets the image of its title (`tadidy-habit-assets`):
   exercise, workout, run, walk, yoga, gym, sport (dumbbell); plant,
   garden (watering can); read, reading, book (book); meditate,
   meditation, breathe (cushions); water, drink, hydrate (glass);
   journal, journaling, write, gratitude (notebook); sleep, bedtime
   (bed). The French words work too. A habit with no known word stays
   a sprout;
4. a `tel:` link (phone) or a `mailto:` link (mailbox);
5. a word of the title (`tadidy-word-assets`): call, email, dentist,
   lunch, meeting...;
6. a reminder: an entry with no TODO keyword and no time is a panel;
7. a heavy task (an effort of 2 hours or more, or priority A) is a
   monster;
8. a meeting at a fixed time is a person. The other entries are tasks
   (a chest).

When the character passes in front of a panel, the panel reads
itself: a bubble gives its title and the first two lines of its text
(with no lists, tables or drawers).

## Wins and completed days

A done entry becomes a win: its image `NAME-done` (the sunflower for a
habit with no known word), 1.25 times larger, the feet at the same
place, with a gold glow on the ground and sparkles that twinkle
slowly. The small green check mark stays, less visible. The entries of
a past day that are not done are pale.

A done entry opens again: the button « Rouvrir » (Reopen, a return
arrow) of its popover, the line « Rouvrir » of its menu, or `t`. It
gets the first open keyword of its file (`TODO` by default), and the
line `CLOSED` goes away, as with `org-todo`. The toast says « Rouvert :
Title » (Reopened: Title), with « Annuler » (Undo). A check box of a
workshop keeps Cocher and Décocher (Check and Uncheck).

When the entry becomes done (`t`, the popover or the menu), confetti
and stars burst and fall back in one second, and the character makes
a small jump of joy. With `tadidy-sound`, a short sound plays (the
desktop sound "complete", else the Emacs bell). The sound is off by
default.

The first time that the character passes in front of a win, the win
sends a small burst of sparkles.

### Completed day

A day is complete when it has at least two entries with a keyword
(TODO, DONE...) and all of them are done. An event with no keyword
does not count. When the last entry becomes done:

- fireworks go off above the day: three bursts of stars, sparkles and
  confetti in 2 seconds;
- a banner « Journée accomplie » (Day complete) stays 4 seconds in
  the sky;
- after that, the sky of the day keeps a golden glow, and a golden
  star shows below the date;
- in the week view, the day has a crown and a golden frame. In the
  month view, its tile has a crown.

A day that is already complete when Tadidy opens keeps its glow, its
star and its crown, with no fireworks. A day that the evening ritual
closed, and that is not complete, has a moon below its date.

## Living world

- When the character comes near an object, the object reacts: the
  person waves, the phone rings and shakes, the mailbox opens, the
  monster growls and jumps, a habit swings a little. A small bubble
  gives the full title and the time. For a done object: « Fait »
  (Done), and the time it was closed when Org knows it (`CLOSED`, or
  `LAST_REPEAT` of a habit). The object gets its image back when the
  character goes away. There is no bubble when the mouse already
  points at an object.
- When the character stands still near an object, the keys of the
  object show below it, as key caps with their action: for example
  `↑` Entrer (Enter) for a door, `RET` Ouvrir (Open, Souvenir in a
  palace), `t` Fait (Done, or Rouvrir, Cocher) for an Org entry, `i`
  Aperçu (Preview) in a world. The keys come from the key map: a key
  that you change shows too. The help hides when the character walks
  or jumps, during the play of a world, the review of a palace and the
  mode Construire, and while a panel or a menu shows.
- The objects move: the fountain sprays, the plants swing, the candle
  flame flickers, the monster breathes and blinks, the pennant of the
  wins flies. Each object has its own offset: two fountains do not
  move together. The reaction of an object has its own animation (the
  phone that rings), then the object goes back to its usual
  animation. Your images (`:TADIDY_IMAGE:`) do not move.
- Smoke comes up from the roof of the restaurant and the clinic, and
  three small clouds breathe in the sky of each day.
- The current object makes a small jump of welcome when the character
  comes.
- Under the pointer, an object grows a little (6 %, the feet at the
  same place, in 0.12 s) and a golden glow comes on the ground.
- The progress ring of the toolbar glides from the old value to the
  new one in 0.4 s.
- From time to time, two or three birds fly across the sky. A
  butterfly flies near the habits.
- This life runs on one timer only, at 20 frames per second at most,
  and only when the game window is visible and the frame has the
  focus. During a run, it moves forward in the frame of the run. After
  60 seconds with no key, all of it stops (no more birds, no more
  breath of the character) until the next key.
- The animated images of the objects run on the rary clock: 12 frames
  per second at most at rest, nothing with no focus. Set
  `rary-ambient-fps` to 0 to stop them.

## Daylight

- After the sunset (19:30) and before the dawn (06:30), the road is at
  night: a night blue sky, a blue veil on the decor and the objects,
  and stars. The change takes one hour, as a gradient.
- An object at night gets its image of the dark theme, also in the
  light theme: the windows of the restaurant and the clinic light up.
- At night, the sun of the current time becomes a moon. Before 06:00,
  the current time is in the habit pen, at the start of the day.
- The sun and moon button of the bar of rary (and `T`) switches the
  light and the dark look. The dark look changes all the world: the
  sky and the ground of the night, the `-dark` images of the objects
  and of the decor, the HUD, the clouds of the sky, the bands and the
  names. The game and the month view always have the same look. In
  the appearance `auto` of rary, the Emacs theme gives the look: a
  dark theme (`load-theme`) puts the game at night too. A short
  crossfade of rary shows the change.

## Live update

Tadidy watches the buffers of the agenda files. After a change, a save
or a revert, it reads the loaded days again after 0.4 s with no
activity, and draws again the days that changed. It waits for the end
of a drag or of an automatic walk. The character and the selected
entry stay in place. The watch stops when you close the buffer
`*tadidy*`.

Tadidy also watches the files on the disk (`file-notify-add-watch`),
for a change out of Emacs: a sync tool, another editor. 0.5 s after
the last change of a file:

- a buffer of the file with no changes gets the file again
  (`revert-buffer`, with no question), and the days draw again;
- a buffer of the file with changes keeps them: a toast says « NOM
  modifié hors d'Emacs » (NAME changed out of Emacs);
- with no buffer, Tadidy reads the file again.

A save of Tadidy or of Emacs is not a change out of Emacs.

The month view follows the changes too, while a window shows it: it
reads the month again after the same idle time.

## Your own images

Your image replaces a default image when it has the same name
(`person.svg`, `phone.png`, `player.svg`...). Give its directory:

```elisp
(setq tadidy-asset-directories '("~/images/tadidy"))
```

The names:

- entries: `person`, `phone`, `mailbox`, `clinic`, `restaurant`,
  `monster`, `routine`, `task`, `panel` (reminder), `habit-exercise`,
  `habit-plants`, `habit-reading`, `habit-meditation`, `habit-water`,
  `habit-journal`, `habit-sleep`;
- wins: `NAME-done` for each entry, `routine-grown` for a habit with no
  known word;
- reactions: `person-wave`, `phone-ring`, `mailbox-open`,
  `monster-growl`;
- character (image of 80 x 120, feet at the bottom center):
  `player-idle-0` to `player-idle-3` (rest), `player-run-0` to
  `player-run-7` (run), `player-jump-up` (rise), `player-jump-apex`
  (top of the jump), `player-fall` (fall), `player-land` (landing),
  `player-walk1` and `player-walk2` (ladder). A missing image falls
  back to `player` (rest and landing) or to `player-walk1` and
  `player-walk2` (run and jump);
- effects: `dust`, `shadow`, `fx-sparkle` (sparkle), `fx-star`,
  `fx-confetti-0` to `fx-confetti-2` (confetti);
- life: `bird-0`, `bird-1` (bird), `butterfly-0`, `butterfly-1`
  (butterfly);
- toolbar: `tb-undo`, `tb-redo`, `tb-calendar`, `tb-prev`, `tb-today`, `tb-next`,
  `tb-week`, `tb-map`, `tb-agenda`, `tb-outline`, `tb-capture`,
  `tb-review`, `tb-help`, `tb-clock` (time chip);
- badges: `badge-done`, `badge-late`, `badge-priority`, `badge-clock`
  (lantern of the clocked entry);
- Org clock: `herald`, `herald-raise` (scroll up), `herald-lit`,
  `herald-lit-raise` (with the lit lantern), `keycap`, `keycap-wide`
  (key caps), `chrono-arc`, `chrono-sun`, `chrono-sun-late` (sun arc);
- play of a world: `play-roll` (roll of the parchment card);
- stage 4 of a world: `world-garland` (garland of small lights);
- buttons of the popover: `icon-done`, `icon-reopen`, `icon-reschedule`, `icon-open`,
  `icon-delete`;
- marks: `mark-star`, `mark-important`, `mark-heart`, `mark-fire`
  (icon), `mark-halo-star`... (halo on the ground), `mark-ring` (ring,
  in the color of the mark); handle: `handle`, `handle-hover`;
- month view: `month-tile` (tile, colored), `month-halo` (selection
  ring, colored), `weather-sun`, `weather-cloud`, `weather-storm`
  (weather).

SVG or PNG formats. For the dark theme, `NAME-dark.svg` replaces
`NAME.svg` when it exists. An animated image is a sequence of files
`NAME@0.svg`, `NAME@1.svg`... in the same directory. Your fixed image
`NAME.svg` hides the sequence of Tadidy.

## Settings

| Option | Default | Effect |
|---|---|---|
| `tadidy-view-start`, `tadidy-view-end` | 7, 20 | Hours of the first view |
| `tadidy-day-start`, `tadidy-day-end` | 6, 23 | First and last hour of the hours zone of a day |
| `tadidy-hour-width` | 120 | Width of one hour, in world units |
| `tadidy-level-height` | 160 | Height between two platform levels, in world units |
| `tadidy-float-height` | 210 | Height above the ground of the bottom of the entries with no time |
| `tadidy-routine-step` | 62 | Horizontal step between two habits of the pen, in world units |
| `tadidy-default-duration` | 30 | Duration in minutes of an entry with a time and no end |
| `tadidy-font` | `"Noto Sans 10"` | Font of the labels and the popover |
| `tadidy-sound` | nil | A short sound when an entry becomes done |
| `tadidy-confirm-delete` | nil | Ask in a panel before Tadidy deletes an entry. With nil, the toast has « Annuler » (Undo) |
| `tadidy-tour-done` | nil | t after the guided tour of the first start. Tadidy sets and saves it |
| `tadidy-tag-assets` | see the code | Tag to image |
| `tadidy-habit-assets` | see the code | Words of a habit to image |
| `tadidy-word-assets` | see the code | Words of a title to image |
| `tadidy-routine-zone` | 340 | Width of the habit pen, in world units |
| `tadidy-asset-directories` | none | Directories of your own images |
| `tadidy-image-library` | `~/.emacs.d/tadidy/images/` | Library of your images for the menus, see [Image library](#image-library) |
| `tadidy-capture-target` | nil | Target of the new entries, in the format of `org-capture-templates`. With nil: `org-default-notes-file` when it is an agenda file, else the first agenda file. When the file is not an agenda file, a panel asks for one and saves it here |
| `tadidy-month-free-hours` | 8 | Work hours of a day, for the weather of the load (month view and below the date) |
| `tadidy-morning-ritual` | t | The first `M-x tadidy` of the day opens the morning ritual |
| `tadidy-evening-hour` | 17 | From this hour, `r` opens the evening ritual in place of the morning ritual |
| `tadidy-reminder-minutes` | 10 | Minutes before an entry with a time when a toast reminds it. Nil: no reminder |
| `tadidy-day-palace` | nil | File of the palace of the day. Nil: the panel « Palais du jour » at the first use, see [Palace of the day](#palace-of-the-day) |
| `tadidy-rooms-directory` | `tadidy/` in `org-directory` | Directory of the Org files of the rooms: a door for each one in the sewer, see [Secret rooms](#secret-rooms) |
| `tadidy-room-templates-directory` | `~/.emacs.d/tadidy/templates/` | Directory of your room templates of the palace: a file replaces the template of Tadidy with the same name, see [Room templates](#room-templates) |
| `tadidy-key-hold` | 0.12 | With no key tracking: seconds that a key stays held after a repeat |
| `tadidy-key-repeat-delay` | 0.45 | With no key tracking: repeat delay of the keyboard in seconds, when `xset` does not answer |
| `rary-ambient-fps` | 12 | rary option: maximum frames per second of the animated objects at rest. 0 stops them |

## Performance

`make bench` plays the game on a private Xvfb server, in a frame of
1933 x 1080 pixels, at scale 1, then at scale 2 (HiDPI screen). The
character runs and jumps for 10 seconds, then goes across midnight in
14 seconds. The benchmark also measures the week view and the CPU of
Emacs at rest. The summary goes to `out/bench.txt`, the profile to
`out/bench-*-profile.txt`.

Numbers on a laptop (Intel Core i7-1165G7, 8 threads), with other
programs on:

| Measure | Scale 1 | Scale 2 (HiDPI) |
|---|---|---|
| Frames per second, run of 10 s | 57 | 15 |
| Time between frames, median and p95 | 16.9 and 20.6 ms | 52.9 and 188.5 ms |
| rary draw, median | 9.4 ms | 38.7 ms |
| Tadidy Lisp for each frame, median | 0.34 ms | 0.29 ms |
| Garbage collections during the run | 0 | 0 |
| Run across midnight: frames per second | 58 | 16 |
| Load of a day | 3.5 to 9.3 ms | 3.3 to 10 ms |
| Game to week, week to game | 53 and 6 ms | 59 and 13 ms |
| CPU at rest, with the focus | 33 % | 42 % |
| CPU at rest, with no focus | 0.4 % | 1.2 % |

At rest with the focus, the CPU comes from the clock of the animated
objects. Set `rary-ambient-fps` to 6 to make half the draws, or to 0
to stop them. With no focus, nothing moves. After 60 seconds with no
key, the life of the world stops too.

## How it works

```mermaid
flowchart LR
  org["Org files<br/>(org-agenda-files)"] -->|"read through the Org agenda"| tadidy["tadidy.el<br/>scene, world, verbs"]
  tadidy -->|"org-todo, org-schedule,<br/>org-capture, org-entry-put"| org
  tadidy -->|"nodes, decor, animations"| rary["rary.el<br/>scene, camera, clock"]
  rary --> core["rary-core<br/>Rust module (Cairo, Pango)"]
  core --> canvas["Canvas image<br/>of Emacs 32"]
```

- **Org** is the only source of truth. Tadidy reads each day with the
  functions of the Org agenda and keeps a cache for each file and
  each day. It writes only with the Org commands: `org-todo`,
  `org-schedule`, `org-deadline`, `org-capture`, `org-entry-put`,
  `org-cut-subtree`, `org-archive-subtree-default`, `org-clock-in`,
  `org-clock-out`, `org-clock-cancel`.
- **tadidy.el** puts the entries on the road (time, surface, image),
  builds the decor of each day, runs the physics of the character
  (`tadidy-motion.el`) and runs the verbs. The month view is in
  `tadidy-month.el`, the film in `tadidy-showcase.el`.
- **rary.el** keeps the scene: nodes, camera, animations, clock,
  popovers, menus, toolbar and floating editor (`rary-text.el`).
- **rary-core** is a Rust module. It draws the scene with Cairo and
  Pango into the canvas image of Emacs 32.
- The Tadidy images are SVG files in `assets/`, with a `-dark` variant
  for the dark theme and `NAME@n` sequences for the animations.

## Development

| Command | Effect |
|---|---|
| `make test` | ERT tests in batch |
| `make showcase` | The film, in a clean Emacs |
| `make shots` | The screenshots of the film in `out/`, light and dark theme |
| `make bench` | The smoothness benchmark, in `out/bench.txt` |
| `make demo-video` | The media of this README in `docs/` |

`make demo-video` plays the film on a private Xvfb server
(1600 x 1000) and records it with ffmpeg (`x11grab`, lossless) into
`out/record/`. The script `scripts/record.sh` makes `docs/tadidy.mp4`
(H.264, 30 frames per second), `docs/tadidy-poster.png`,
`docs/mois.png` and `docs/tadidy.gif` (800 pixels wide, optimized
palette) from it. The film records the end of each step: the cuts of
the GIF follow the steps, not fixed seconds. It needs `Xvfb` and
`ffmpeg` with libx264. The other images in `docs/` are copies of the
screenshots of `make shots`.

## Known limits

- The week view cuts a little of the edge of the Monday and Sunday
  columns on a screen less than 1700 pixels wide (minimum zoom of
  rary). The images stay complete. In a window less than 560 pixels
  high, the weather of a week with three rows of images goes out of
  the top of the view.
- The sky of tasks takes its height from the window when it shows: in
  a very low and wide window, it comes down near the platforms of
  level 3.
- The image of a room of the palace (`TADIDY_BACKGROUND`) covers the
  wall only with ImageMagick or GraphicsMagick: rary draws no bitmap
  image in an SVG file. Without this program, the image shows whole,
  at the bottom center of the wall. Each width of a room keeps its
  crop in `tadidy/backgrounds/`: Tadidy does not delete the old crops.
  « Image personnelle… » of the panel reads an SVG or a PNG file; write
  a JPEG photo in `TADIDY_BACKGROUND`.
- The key tracking needs a `pgtk` Emacs. With no key tracking, Tadidy
  guesses a held key from the keyboard repeat, and the jump always has
  its maximum height.
- On a HiDPI screen (scale 2), the game runs at about 15 frames per
  second, and the rest with the focus uses about 40 % of a core.
- When an animation frame takes more than 1/60 s (HiDPI screen, busy
  machine), the rary clock comes before the keys: `t` or `RET` wait
  for the end of the current animation. The recorded film shows this
  at the start of the fireworks.
- The first change to the week view reads the 7 days from Org: about
  50 ms. The next changes use the cache.
- The types of the creation panel are text: the drawings show only in
  the sheet. The sheet shows 13 images of the library at most:
  `M-x tadidy-images` shows all of them.
- In the field « Étiquettes » (Tags) of the sheet, `TAB` completes the
  full text with one known tag: it does not complete the second tag.
- A removed image waits in a temporary file for « Annuler » (Undo).
  The system deletes this file later.
- Tadidy copies your own image (`:TADIDY_IMAGE:`) only into the
  library, when you choose it. When a file out of the library moves, the
  entry gets its default image back. Your image has no animation.
- `M-x tadidy-images` reads all the headings of the agenda files once
  for each image, to count the entries of the image. It compares the paths: a link to the
  same file does not count.
- The fixed size of the texts on the screen (labels of 12 points,
  hours of 10 points at all zooms) needs a rary version that has it.
  With an older version, the texts follow the zoom. Also, the tooltips
  of the popover buttons need a recent rary version.
- rary colors all object labels in the same way: the label of a marked
  object is a separate text, with no outline.
- A scroll of the view by rary (`Shift` and the wheel) does not go
  through the Tadidy camera: the view aligns on the pixels only at the
  next move of the character.
- A drag in the week or the month view finds the entry in Org by its
  title, its time and its kind. Of two entries of a day with the same
  title and the same time, it moves the first one.
- The search panel is at the center of the canvas, on a scrim: the
  objects found show through the scrim.
- A property `TADIDY_ROOM` whose file does not exist opens the sewer,
  with a toast.
- The palace and the district read the hour when they draw: the night
  look comes at the next drawing of the room.
- In a secret palace (the decor of the cave), the objects have no
  platforms and no holds: they all stand on the floor.
- A workshop finds its entry by its place and its title: a new title
  of the entry, from Org, closes the workshop.
- The sewer reads its directory when it draws: a new file made out of
  Emacs shows at the next change of the sewer, or with `g`.
- A click on the breadcrumb takes the width of the title from an
  estimate of 8.5 pixels a character: a click near a « › » can take
  the next title.
- The water of the sewer does not move: only the drops and the dust
  are animated.
- The crack of a secret room shows the image of a door of the sewer
  until the image `sewer-crack` exists. The fireflies of the cave use
  the sparkle image until the image `firefly` exists.
- A secret room file is not watched on the disk: a change out of Emacs
  shows at the next change in Emacs, or with `g`.
- A world has one room only. Its decor panel, its catalogue and its
  object panel are those of the palace, and its decors are the decors
  of the rooms of the palace.
- In a secret world (the decor of the cave), all the objects stand on
  the floor, as in a secret palace.
- A file of the list `:worlds` out of `tadidy-rooms-directory` is not
  watched on the disk when no buffer visits it: a change out of Emacs
  shows at the next change in Emacs, or with `g`.
- The widths of the texts of the time bar are estimates, as for the
  breadcrumb.
- `org-clock-in` keeps the behavior of Org. For example, when Org
  finds an open clock, it asks what to do (the question of
  `org-resolve-clocks`).
- The sun arc of the time bar has one color for the two themes.
- The widths of the texts of a card are estimates (the
  size of a character): a line can be a little shorter or longer than
  the card.
- rary draws no text inside an SVG image: an image of a section with
  text shows without its text.
- With `bubble`, `open` and `scroll`, the image of the section shows on
  the last page only.
- An object that is not complete has only a lower opacity: it does
  not become gray.
- The garland of stage 4 passes behind the title of the place at the
  top of the screen.
- The rug lies on the floor in front of the objects.
- Only GNU/Linux was tested. The window tests run under Xvfb.

## License

GPL-3.0-or-later, as rary. See [LICENSE](LICENSE). The license covers
the code, the images in `assets/`, the demo agenda and the media in
`docs/`.
