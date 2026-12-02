# Changelog

All notable changes to this project are in this file. The format is
based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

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
- The character does not move while a panel is open.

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
