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
