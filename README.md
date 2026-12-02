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
- [Quick start](#quick-start)
- [Keys and mouse](#keys-and-mouse)
- [Endless road](#endless-road)
- [How to read the scene](#how-to-read-the-scene)
- [Read the day at a glance](#read-the-day-at-a-glance)
- [Movement and keyboard](#movement-and-keyboard)
- [Toolbar](#toolbar)
- [Week view](#week-view)
- [Month view](#month-view)
- [Entry editor](#entry-editor)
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
  entry (`org-capture`). Each time, the message gives the Org key.
- **Add at the right place.** Right click on the ground: « Ajouter
  ici » (Add here) at the time of that point, with a type (call,
  meeting, habit...) or your own image.
- **Delete, enlarge, mark.** `Suppr` deletes an entry after a question
  (`org-cut-subtree`). The handle changes the size of an object. `*`
  gives it a mark to show it in the day.
- **See what is done.** A done entry becomes a golden win with
  sparkles. The last entry of a day sends fireworks: the day is
  complete.
- **See the large picture.** The week view and the month view show the
  important objects, the load of each day and the completed days.

| The road of the day | The night |
|---|---|
| ![The road on Monday: the habit pen, a platform with Zoé, the monster of a heavy task, the restaurant, the clinic, clouds and the toolbar](docs/route.png) | ![After 19:30, the sky becomes night blue, the stars come out, then the dawn of the next day comes at the right](docs/nuit.png) |
| **A win and its sparkles** | **The confetti of a done entry** |
| ![The done chest is larger, golden, with a pennant. The popover says « Fait à 06:38 » (Done at 06:38)](docs/victoire.png) | ![Stars and confetti burst from the chest that the character just marked as done](docs/confettis.png) |
| **The hover popover** | **The floating editor of rary** |
| ![The popover of the monster: « Migration base de données » (Database migration), 10:00-12:00, and the buttons Fait (Done), Replanifier (Reschedule) and Ouvrir (Open)](docs/survol.png) | ![The Org entry « Déjeuner » (Lunch) open in a floating window, with Save, Cancel and To right](docs/editeur.png) |
| **The toolbar and its tooltip** | **The right click menu** |
| ![The tooltip of the Agenda button: « Agenda du jour (a) · Dans Org : M-x org-agenda a » (Agenda of the day (a), in Org: M-x org-agenda a)](docs/barre.png) | ![The menu « Ajouter ici (18:40) » (Add here) open on the types: Tâche (Task), Rendez-vous (Meeting), Appel (Call), Courrier (Mail), Rappel (Reminder), Repas (Meal), Médecin (Doctor), Tâche lourde (Heavy task), Habitude (Habit), Image personnelle (Your own image)](docs/menu.png) |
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
  65 seconds on a sample agenda (`demo/demo.org`): animated objects,
  run and jump, reaction of an object, done entry, zoom, marks, size
  with the handle, delete, night, midnight, completed day, week view
  and month view. The echo area explains each step and gives the key.
  A key or a click stops the film and lets you play.
- `make showcase THEME=modus-vivendi`: the same film in a dark theme.
- `make shots`: plays the film with no visible window (a private Xvfb
  server) and writes PNG screenshots to `out/`, in the light and the
  dark theme. It needs `Xvfb`, `import` (ImageMagick) and `xdotool`.
- `make bench`: measures the smoothness with no visible window. See
  [Performance](#performance).
- `make play`: opens Tadidy on your Org files, with no film. The list
  comes from `ORG_FILES`. The keys `t` and `c`, the drag and the
  editor write to these files.

`make showcase`, `make shots` and `make play` first build the rary
module (`make build` in rary, with cargo). `make bench` uses the
module as it is. All of them compile the Lisp files of rary into
`out/elc` and the Lisp files of Tadidy in the repository, then delete
these compiled files at the end.

## Install

Tadidy needs three things:

- Emacs 32 built with the canvas image type;
- the package [rary](https://github.com/donovan-ratefison/rary) with
  its compiled module `rary-core`;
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

## Quick start

1. `M-x tadidy`. The road shows the day from 07:00 to 20:00.
2. Hold `→` to run, press `SPC` to jump. `TAB` takes the character to
   the next entry.
3. `RET` opens the entry in the floating editor. `t` marks it as done.
4. Right click on the ground: « Ajouter ici » (Add here), a type, a
   title.
5. `+` and `-` zoom, `w` shows the week, `m` the month, `?` all the
   keys.

## Keys and mouse

| Key | Action |
|---|---|
| `→` or `C-f`, `←` or `C-b` | Run while you hold the key. The run starts at full speed |
| `SPC` | Jump. A short press makes a small jump, a long press a high jump |
| `↑` or `C-p` | Climb the ladder. With no ladder: jump |
| `↓` or `C-n` | Go down the ladder, or drop through the platform or the cloud |
| `TAB`, `S-TAB` | Go to the next or the previous entry |
| `RET` | Open the current entry in the floating editor |
| `t` | Mark the entry as done (`org-todo`) |
| `c` | Add an entry at the time of the character (`org-capture`). On a cloud: with no time |
| `Suppr` or `DEL` | Delete the current entry, after a question (`org-cut-subtree`). See [Delete and archive](#delete-and-archive) |
| `<`, `>` | Smaller, larger object: the property `TADIDY_SCALE` changes by 0.1 |
| `*` | Next mark: star, important, heart, urgent, none (property `TADIDY_MARK`) |
| `+` or `=`, `-` | Zoom in, zoom out, centered on the character |
| `0` | Go back to the start zoom |
| `g` | Read the day from Org again |
| `f`, `b` | Go to the start of the next or the previous day |
| `.` | Go to today |
| `j` | Go to a date |
| `w` | Week view |
| `m` | Month view of the day of the character |
| `a` | Org agenda of the day, in a window next to the game |
| `p` | Outline of the agenda files, in a window next to the game |
| `r` | Review of the day |
| `/` | Search an entry in all the agenda files, by title or tag. See [Read the day at a glance](#read-the-day-at-a-glance) |
| `v` | Show or hide the titles of all the objects. On a `pgtk` Emacs, hold `Alt` to show them |
| `?` | Key panel, with the Org key of each command |
| `h` | Full help of the mode |
| `q` | Close the window |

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
- Double click on an entry: the entry opens in the floating editor.
- Drag an entry, then release it: the entry is rescheduled. During the
  drag, the target day and time show above the object, for example
  « mar. 1 décembre · 12:00 ». You can grab the
  object, its badge, its sparkles, its mark, its glow, its popover
  (out of the buttons) or the cloud of an entry with no time.
  - The center of the object gives the day and the time, rounded to 5
    minutes. The height does not count: a release on the ground, on a
    platform or in the sky gives the same time. The duration stays.
  - An entry with no time (on a cloud) gets the time of the release.
    To remove the time, use « Retirer l'heure » (Remove the time) in
    the menu of the entry (right click).
  - Scheduled entry (`SCHEDULED`): `org-schedule` at the date of the
    day of the release and at the new time. Deadline only:
    `org-deadline`. Meeting (active timestamp): the timestamp takes the
    new time (and the new date on another day), as with `C-c .`.
  - A habit is dragged too. In the hours of a day, it gets a time:
    `org-schedule` keeps the date of its `SCHEDULED` (on its own day),
    the repeater (`.+1d`...) and `:STYLE: habit`. It then stands on the
    road at its time. Released in the habit pen, it loses its time and
    goes back to the pen (as « Retirer l'heure »). The pen holds the
    habits with no time.
  - `Échap` (Escape) during the drag, or a release of another entry in
    the habit pen, changes nothing: the object goes back to its place.
  - The message gives the Org shortcut, for example « Replanifié à
    15:30. Dans Org : C-c C-s » (Rescheduled to 15:30. In Org:
    C-c C-s).
  - You cannot reschedule the character this way, nor a sexp entry or
    a habit with no `SCHEDULED`.
  - A done entry keeps its `CLOSED` line.
- Drag the right end of a duration band (below the ground): the end
  time of the entry changes. See
  [Read the day at a glance](#read-the-day-at-a-glance).
- Double click on the empty ground: adds a TODO entry at this time,
  with `org-capture`. On a cloud or in the sky: an entry with no time.
  The capture template is temporary: your `org-capture-templates` do
  not change.
- Pointer on an entry: a popover gives the full title, the time, the
  place or the person, and four buttons: Fait (Done, `org-todo`),
  Replanifier (Reschedule, `org-schedule`, you choose the date in the
  Org calendar), Ouvrir (Open) and Supprimer (Delete). The tooltip of
  each button gives its key and the Org key, for example « Supprimer
  (Suppr) · Dans Org : C-c C-x C-w » (Delete (Suppr), in Org:
  C-c C-x C-w).
- Pointer on an entry, or selected entry: a round handle shows at the
  top right of the object. Drag it to change the size of the object.
  See [Size and marks](#size-and-marks).
- Click on a badge: the same as a click on its entry.
- Right click on an entry, a badge or the popover: menu of the entry
  (Ouvrir (Open), Fait (Done), Retirer l'heure (Remove the time, for
  an entry with a time), Changer l'image (Change the image),
  Taille (Size), Marquer (Mark), Supprimer… (Delete), Archiver
  (Archive), Copier le titre (Copy the title)). At other places:
  Ajouter ici (Add here), then the menu of the day (Actualiser
  (Refresh), Aujourd'hui (Today), Aller à une date (Go to a date)).
  See [Add with a right click](#add-with-a-right-click).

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
  task at a fixed time whose end is past), « A » (priority A). A small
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
| Calendar | Go to a day (`j`): the calendar of `org-read-date` opens |
| `<`, target, `>` | Previous day (`b`), today (`.`), next day (`f`) |
| Week, map | Week view (`w`), month view (`m`) |
| Agenda | The real Org agenda of the day on the screen, in a window next to the game (`a`). In Org: `C-c a a` |
| Outline | The level 1 and level 2 headings of the agenda files, next to the game (`p`). `RET` or a click opens the heading. In Org: `S-TAB` |
| Plus | New entry (`c`, `org-capture`) |
| Eye | Review of the day (`r`) |
| Progress | A ring and « 6/11 »: the done entries of the day. It follows each verb. A click starts the review of the day |
| `?` | Key panel |

In the week view, the previous day and next day buttons change the
week, as their keys do.

### Review of the day

`r` (or the Eye button, or the progress ring) moves the camera over
the day, from 06:00 to 23:00 in about 6 seconds. It stops 0.6 s on
each entry and shows its popover. A key stops the review, and the
camera goes back to the character.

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
right click on a day gives « Ajouter ce jour-là… » (Add on this
day). Drag an image to the column of another day: its entry gets this
day and keeps its time (`org-schedule`, `org-deadline` or the
timestamp), then the week draws again. `Échap` (Escape) during the
drag changes nothing.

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
| `j` | Go to the month of a date |
| `g` | Read the month again |
| `?` | Help of the mode |
| `q` | Close the window |

Mouse: a click or a double click on a tile opens the day. The single
click waits for the double click delay, so that the second click does
not act on the road. The pointer on a tile opens a popover: the date,
« 4/7 faits · 2 rendez-vous · charge légère » (4/7 done, 2 meetings,
light load) and the button Ouvrir (Open). The toolbar at the top right
has the keys `p`, `n`, `.`, `j`, `w` and `?`. A right click on a tile gives
« Ajouter ce jour-là… » (Add on this day). Drag an image of a tile to
the tile of another day: its entry gets this day and keeps its time,
then the month draws again. A release out of the grid or `Échap`
(Escape) changes nothing.

Tadidy reads a month through the Org agenda, day by day (about 30 ms
for each day for a file of 400 headings). Tadidy keeps each day that
it read in memory while the file does not change. When the read takes
more than 0.15 s, the tiles show empty, then fill in batches.

## Entry editor

`RET`, the double click, the Ouvrir (Open) button of the popover and
the menu open the Org entry in the rary editor. It is an indirect
buffer narrowed to the subtree: you edit the real file.

- By default, the editor is a floating window above the object
  (`rary-text-edit-display`).
- `C-c C-d` moves it: to the right, then to the bottom, then floating
  again. The next editors open at the same place.
- The header has three buttons: Save (saves and closes), Cancel
  (closes, the Org buffer keeps your changes) and Move (as `C-c C-d`).
  Drag the header to move the floating window.
- A click out of the floating window saves and closes it.
- When the editor closes, the game draws again.

## Add with a right click

Right click on the ground, the sky, an empty cloud or a platform: the
menu starts with « Ajouter ici (10:30) » (Add here), at the time of
that point, or « Ajouter ici (sans heure) » (Add here, with no time)
in the sky, on a cloud and in the habit pen. Choose a type, then type
the title in the minibuffer. `org-capture` adds the entry, with a
temporary template: `SCHEDULED` at the day and the time of the point.
The message gives the Org key: « Créée. Dans Org : C-c c » (Added. In
Org: C-c c) (or `M-x org-capture`).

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

Image personnelle (Your own image): choose an SVG or PNG file, then
the title. Tadidy asks if you keep the image in your library (see
[Image library](#image-library)). Then Tadidy writes the path of the
file (with `~`) in the property `:TADIDY_IMAGE:`. With no copy, keep
the file at its place. The image fits in 120 x 80 units and keeps its proportions.
When it is done, it grows as the other wins do.

On an entry, « Changer l'image… » (Change the image) gives the same
types. The choice writes or replaces the property with
`org-entry-put` (in Org: `C-c C-x p`): `:TADIDY_ASSET:` for a type,
`:TADIDY_IMAGE:` for your own image (Tadidy removes the other
property). « Image par défaut » (Default image) removes the two. Only
the day of the entry draws again.

In the week view and in the month view, a right click on a day gives
« Ajouter ce jour-là… » (Add on this day): the same menu, with no
time.

### Image library

Keep your images in a library for quick access. The library is the
directory `tadidy-image-library` (by default
`~/.emacs.d/tadidy/images/`). Tadidy makes it when you keep the first
image.

- After « Image personnelle… » (Your own image), Tadidy asks « Garder
  cette image dans votre bibliothèque ? » (Keep this image in your
  library?). Yes: Tadidy copies the file into the library, and
  `:TADIDY_IMAGE:` gives the path of the copy. When the library has a
  file with the same name, the copy gets `-2`, `-3`... Tadidy does not
  ask for a file of the library.
- The menus « Ajouter ici » (Add here) and « Changer l'image… »
  (Change the image) show the images of the library by their name
  (with no extension), in alphabetical order, before « Image
  personnelle… ». A click uses the image at once.
- « Gérer mes images… » (Manage my images), in the same menus, or
  `M-x tadidy-images`: choose an image, then « Renommer » (Rename) or
  « Retirer de la bibliothèque » (Remove from the library).
  - Rename: the entries that use the image get the new path in
    `:TADIDY_IMAGE:`.
  - Remove: the question gives the number of entries of your agenda
    files that use the image. After the removal, these entries show
    their default image. Their property stays.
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
popover and « Supprimer… » (Delete) of the right click do the same.

1. Tadidy asks « Supprimer « Titre » de vos fichiers Org ? » (Delete
   "Title" from your Org files?). For a habit or a repeated entry, the
   question tells that all the repetition goes: `org-cut-subtree` cuts
   the full heading, with its repeater.
2. `org-cut-subtree` cuts the heading and its content. The text goes
   to the Emacs kill ring: `C-y` in an Org buffer puts it back, and
   `undo` in the Org buffer too.
3. Tadidy saves the file when it had no changes before. Only the day
   of the entry draws again. The object becomes smaller and fades out
   in 0.25 s, in a little dust.
4. The message gives the key: « Supprimé (C-y dans Org pour le
   remettre). Dans Org : C-c C-x C-w » (Deleted (C-y in Org to put it
   back). In Org: C-c C-x C-w).

To delete with no question: `(setq tadidy-confirm-delete nil)`.

« Archiver » (Archive, right click) moves the entry to the archive
file with `org-archive-subtree-default`, with no question, with the
same animation. The message says « Archivé. Dans Org : C-c C-x C-a »
(Archived. In Org: C-c C-x C-a).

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
- The « Taille » (Size) menu of the right click: Petit (Small, 0.7),
  Normal (1), Grand (Large, 1.4), Très grand (Very large, 2), and
  « Réinitialiser » (Reset), which removes the property.
- The message gives the Org command: « Taille 1,4. Dans Org :
  propriété TADIDY_SCALE (C-c C-x p) » (Size 1.4. In Org: property
  TADIDY_SCALE (C-c C-x p)).

The property `:TADIDY_MARK:` gives a mark to an entry, to show it in
the day: `star` (Étoile, Star), `important` (Important), `heart`
(Cœur, Heart) or `fire` (Urgent). One mark only for each entry.

- `*` turns the mark of the current object: none, star, important,
  heart, urgent, none. The « Marquer » (Mark) menu of the right click
  gives the same choices, and « Aucune » (None).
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
star and its crown, with no fireworks.

## Living world

- When the character comes near an object, the object reacts: the
  person waves, the phone rings and shakes, the mailbox opens, the
  monster growls and jumps, a habit swings a little. A small bubble
  gives the full title and the time. For a done object: « Fait »
  (Done), and the time it was closed when Org knows it (`CLOSED`, or
  `LAST_REPEAT` of a habit). The object gets its image back when the
  character goes away. There is no bubble when the mouse already
  points at an object.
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

## Live update

Tadidy watches the buffers of the agenda files. After a change, a save
or a revert, it reads the loaded days again after 0.4 s with no
activity, and draws again the days that changed. It waits for the end
of a drag or of an automatic walk. The character and the selected
entry stay in place. The watch stops when you close the buffer
`*tadidy*`.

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
- toolbar: `tb-calendar`, `tb-prev`, `tb-today`, `tb-next`,
  `tb-week`, `tb-map`, `tb-agenda`, `tb-outline`, `tb-capture`,
  `tb-review`, `tb-help`;
- badges: `badge-done`, `badge-late`, `badge-priority`;
- buttons of the popover: `icon-done`, `icon-reschedule`, `icon-open`,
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
| `tadidy-font` | `"Noto Sans 10"` | Font of the labels and the popover |
| `tadidy-sound` | nil | A short sound when an entry becomes done |
| `tadidy-confirm-delete` | t | Ask a question before Tadidy deletes an entry |
| `tadidy-tag-assets` | see the code | Tag to image |
| `tadidy-habit-assets` | see the code | Words of a habit to image |
| `tadidy-word-assets` | see the code | Words of a title to image |
| `tadidy-routine-zone` | 340 | Width of the habit pen, in world units |
| `tadidy-asset-directories` | none | Directories of your own images |
| `tadidy-image-library` | `~/.emacs.d/tadidy/images/` | Library of your images for the menus, see [Image library](#image-library) |
| `tadidy-capture-target` | nil | Target of the new entries, in the format of `org-capture-templates`. With nil: `org-default-notes-file` when it is an agenda file, else the first agenda file |
| `tadidy-month-free-hours` | 8 | Work hours of a day, for the weather of the load |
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
  `org-cut-subtree`, `org-archive-subtree-default`.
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
- The Emacs menus show no images: the types of the right click are
  text.
- Tadidy copies your own image (`:TADIDY_IMAGE:`) only into the
  library, when you say yes. When a file out of the library moves, the
  entry gets its default image back. Your image has no animation.
- `M-x tadidy-images` reads all the headings of the agenda files to
  count the entries of an image. It compares the paths: a link to the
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
- Only GNU/Linux was tested. The window tests run under Xvfb.

## License

GPL-3.0-or-later, as rary. See [LICENSE](LICENSE). The license covers
the code, the images in `assets/`, the demo agenda and the media in
`docs/`.
