# Changelog

All notable changes to this project are in this file. The format is
based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

Tadidy needs rary at commit `56bfd42` or later (panels and toasts).

### Fixed

- Reschedule (the popover button) uses the Org command of the entry
  kind. An appointment with a plain timestamp gets a new date in its
  timestamp. It does not get a `SCHEDULED` line and does not show two
  times.
- The film (`make showcase`) gives back `org-agenda-files` and
  `org-log-done` at its end and when you stop it.
- The editor of an entry draws the day again at its close, also after
  `M-x org-mode` in the editor.
- `make elc` compiles all the Lisp files of rary that Tadidy loads,
  `rary-panel.el` included.

### Panels on the canvas and undo

- Each verb shows a toast at the bottom of the canvas. The help line
  hides under it. The echo area still gives the Org key.
- `C-/` (and the button « Annuler » of the toast) undoes the last
  verb in Org: done, reschedule, drag, remove the time, size, mark,
  image, delete, archive and add. Tadidy keeps 50 steps. The undo
  refuses, with a toast, when the entry changed after the verb.
- Delete has no question by default (`tadidy-confirm-delete` is now
  nil): the toast has « Annuler ». With t, a panel asks.
- The date panel: quick dates and a field with the syntax of
  `org-read-date` (French day names too), with the date that Tadidy
  understands under the field. `j` in the game, the week view and the
  month view, and Reschedule (popover and menu) use it. Reschedule
  keeps the time.
- The creation panel: title, type and time. The double click on the
  ground, « Ajouter ici » and « Ajouter ce jour-là… » open it. The
  switch « Garder l'image dans ma bibliothèque » replaces the question
  for a new entry with your own image.
- The right click (and the menu key) shows a menu panel next to the
  entry, with the chips Taille and Marquer, or a centered panel for
  the day. The month view has its menu panel too. « Copier le titre »
  is gone.
- `?` shows the keys in a panel on the canvas, in two columns, with
  the Org keys. The month view has its own key panel. The side help
  buffer is gone.
- The keys of the game do not move the character while a panel shows.

### Lot 4

#### Added

- Duration bands: an entry with an end (or an `Effort`) has a thin
  band below the ground, from its start to its end. Drag the right end
  of a band to change the end in Org (`org-schedule`, `org-deadline` or
  the range of the timestamp), with the label « fin 14:30 · 1 h 30 ».
  `Escape` cancels.
- Conflicts: the bands of two open entries of a day that overlap are
  red. The pointer on a red band gives the two titles and the common
  time in the echo area.
- `/` searches the entries of all the agenda files by title or tag,
  in a rary panel. The objects found in the view stay bright, the
  others fade. `RET` or a click goes to the day and the object.
- Hold `Alt` (`pgtk` Emacs) to show the titles of all the objects.
  `v` shows or hides them on all Emacs builds.
- A drag of an image in the week view or in the month view moves its
  entry to another day, at the same time.

#### Changed

- The month view follows the changes of Org, as the road does.

### Rituals and the sky of tasks

- The sky of tasks: the open tasks with no date of all the agenda
  files float as small clouds high in the sky, above the day at the
  center of the view. 8 clouds at most, by priority, then a cloud
  « +N » that opens the panel « À planifier ». The popover has
  Planifier aujourd'hui, Choisir une date and Ouvrir.
- Drag a cloud of the sky to the road: `SCHEDULED` on that day at that
  time, or with no time at the height of the clouds of the day. Drag
  an entry up into the sky: its `SCHEDULED` and its `DEADLINE` go
  (`org-schedule` and `org-deadline` with `C-u`). An appointment with a
  plain timestamp stays, with a toast that tells why.
- `r` (and the Eye button) opens the ritual of the moment. Before
  `tadidy-evening-hour` (17), the morning panel « Votre journée »: the
  load of the day with its weather, the late tasks, the first 5 tasks
  with no date, the buttons Aujourd'hui, Demain, Autre date… and
  Abandonner, then « Commencer la journée » starts the review. The
  first `M-x tadidy` of the day opens it (`tadidy-morning-ritual`).
  After 17 h, the evening ritual: one card for each open entry of the
  day, with Demain, Autre date…, Abandonner (the done keyword of a drop
  of the file, else Archiver) and Garder. Then « Journée close », and a
  moon below the date of a closed day that is not complete. The state
  is in `~/.emacs.d/tadidy/state.eld`. The progress ring still starts
  the review.
- `M` (`tadidy-sweep`): the panel « Grand ménage » moves all the late
  tasks to today or to tomorrow, in one undo step and one toast.
- Below the date, the weather of the load of the day (sun, cloud,
  storm), with the thresholds of the month view. The pointer on it
  gives « Charge : 6 h 30 sur 8 h libres » in the echo area.
- `tadidy-reminder-minutes` (10) before an entry with a time, a toast
  « Dans 10 min : TITRE » with « Y aller », and the object reacts. One
  reminder for each entry and each day.
- The undo keeps a step of several entries (the sweep), and the undo of
  two entries side by side no longer refuses the second one.
- The load of a day takes the duration of an entry before its effort,
  in the month view too. `tadidy-month-free-hours` is now in
  `tadidy.el`.
- New assets: `moon.svg` and `moon-dark.svg`.

## [0.1.0] - 2026-11-30

The first version. Tadidy needs Emacs 32 with the canvas image type
and rary at commit `14524fa` or later (`rary-view-changed-hook`).

### Added

- `M-x tadidy`: the Org agenda as an endless road of days. Each entry
  is an object at its time. The character runs, jumps and climbs
  ladders, with physical held keys on a `pgtk` Emacs.
- Real Org commands: `t` marks an entry as done, a drag reschedules
  it, `c`, a double click or a right click adds an entry, `Suppr`
  deletes or archives it. The message gives the Org key each time.
- Habits, untimed tasks in the pen, deadlines, reminders and
  memorable images (`TADIDY_ASSET`, `TADIDY_IMAGE`, personal image
  library with `M-x tadidy-images`).
- Size and marks of an object (`TADIDY_SCALE`, `TADIDY_MARK`), with
  a resize handle, animated mark icons, halos and rings.
- Done entries become golden wins with sparkles. A completed day
  sends fireworks and keeps a gold star below its date.
- A living world: animated objects, night with lit windows, birds,
  butterflies, proximity reactions.
- Week view (semantic zoom, `w`) and month view (`m`), a toolbar with
  a progress ring, the review of the day (`r`) and the help.
- The date at the top is the day at the center of the view. It goes
  below the toolbar in a narrow window.
- `make showcase`, `make shots`, `make bench`, `make play` and
  `make demo-video` on the sample agenda `demo/demo.org`.
