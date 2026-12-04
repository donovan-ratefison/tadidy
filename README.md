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
  <a href="https://donovan-ratefison.github.io/tadidy/">Website</a> · <a href="docs/tadidy.mp4">Watch the film (4 min, MP4)</a>
</p>

## What Tadidy is

Your agenda becomes a landscape. Each day is a stretch of an endless
road. Each entry stands at its time, with an image that tells what it
is: a phone for a call, a chest for a task, a monster for a heavy
task. You run along the road and act on what you meet.

Tadidy has no database. It reads your Org files, and each action runs
a real Org command on them. The echo area gives the Org key each time,
so the game teaches Org while you plan. Close the game, and your
agenda is the same plain text as before.

**Status: experimental.** Tadidy needs a development build of Emacs 32
with the canvas image type. The install script of
[rary](https://github.com/donovan-ratefison/rary), the engine that
draws the scene, builds one. The texts of the game are in French.

## What you can do

- **Walk through your days.** The days follow each other on an endless
  road. See [Endless road](docs/manual.md#endless-road).
- **Act with real Org commands.** `t` runs `org-todo`, a drag runs
  `org-schedule`. A toast confirms each action with an « Annuler »
  (Undo) button. See [Toasts and undo](docs/manual.md#toasts-and-undo).
- **Create a task, a project or an article.** `n` opens the panel
  « Créer » (Create). See [Create](docs/manual.md#create).
- **Plan in the morning, close in the evening.** The tasks with no date
  float in the sky. `r` opens the ritual of the moment. See
  [Rituals and the sky of tasks](docs/manual.md#rituals-and-the-sky-of-tasks).
- **Count your time with the Org clock.** A herald stands beside an
  entry that opens a world. The time bar shows the session and the
  total. See [The Org clock](docs/manual.md#the-org-clock).
- **Go into secret rooms.** The sewer is under the road, the workshop
  of an entry shows its subtasks, the district shows your projects as
  houses. See [Secret rooms](docs/manual.md#secret-rooms).
- **Build a memory palace.** Put memories on the furniture of the
  rooms, then walk and review. See
  [The memory palace](docs/manual.md#the-memory-palace).
- **Play an Org file as a world.** Each heading is an object in one
  room. The quest board lists your worlds and their next step. See
  [Worlds](docs/manual.md#worlds) and
  [The quest board](docs/manual.md#the-quest-board).
- **See the large picture.** The week view and the month view show the
  load of each day. See [Week view](docs/manual.md#week-view) and
  [Month view](docs/manual.md#month-view).

| The road of the day | The memory palace |
|---|---|
| ![The road on Monday: the habit pen, a platform with Zoé, the monster of a heavy task, the restaurant, the clinic, clouds and the toolbar](docs/route.png) | ![A room of the memory palace made from the template Chambre (Bedroom): a wardrobe, a chest of drawers, a lamp, a bed and a window. The toast says « Pièce créée : Chambre » (Room created: Bedroom)](docs/palais.png) |
| **A world** | **The herald and the clock** |
| ![The world « Pourquoi Org est un moteur de jeu » (Why Org is a game engine) in play: the card « Accroche » (Hook) above the mailbox, and the time bar with the keys C-c C-x C-o « Pointer la sortie » (Clock out)](docs/monde.png) | ![The herald beside the entry « Écrire l'article » (Write the article). Its bubble says « 5/7 complets » (5/7 complete) and the title of the world](docs/heraut.png) |
| **The week view** | **The dark theme** |
| ![The 7 days of the week with their objects, the weather of their load, a gauge and the crown of a completed day](docs/semaine.png) | ![The road in the dark theme: the character on the platform with Zoé and its bubble](docs/sombre.png) |

## Install

1. **Emacs 32 with canvas and rary.** The rary script builds the two
   on Debian 12 or Ubuntu 22.04 and later. It needs `git`, `sudo` and
   Rust 1.92 or later.

   ```sh
   git clone https://github.com/donovan-ratefison/rary && cd rary && scripts/install.sh --deps
   ```

2. **Tadidy.** Clone this repository, for example into `~/tadidy`. Add
   these lines to the init file of the Emacs with canvas:

   ```elisp
   (add-to-list 'load-path "~/rary")
   (add-to-list 'load-path "~/tadidy")
   (require 'tadidy)
   ```

   Compile the Lisp files of rary and Tadidy. Without compilation, the
   game stutters.

   ```sh
   ~/.local/opt/emacs-canvas/bin/emacs -Q --batch -L ~/rary -L ~/tadidy \
     -f batch-byte-compile ~/rary/rary*.el ~/tadidy/tadidy*.el
   ```

3. **Start.** `M-x tadidy` opens the current day. `M-x tadidy-world`
   opens an Org file as a world.

The manual gives the details: see [Install](docs/manual.md#install)
and [First start](docs/manual.md#first-start).

## Quick start

| Key | Action |
|---|---|
| `→`, `←`, `SPC` | Run, jump |
| `t` | Mark the entry as done (`org-todo`) |
| Drag an entry | Reschedule it (`org-schedule`) |
| `n` | The panel « Créer » (Create) |
| `c` | Add an entry at the time of the character (`org-capture`) |
| `r` | The ritual of the moment |
| `?` | The key panel, with the Org key of each command |
| `C-/` | Undo the last action of Tadidy in Org |

All the keys are in [Keys and mouse](docs/manual.md#keys-and-mouse).

## See the films

Each film opens a clean Emacs on a copy of the demo. It does not
change your Org files.

- `make showcase`: the road, a done entry, the night, the week and the
  month.
- `make showcase-hidden-room`: the secret rooms.
- `make showcase-memory-palace`: the memory palace.
- `make showcase-world`: a world, the herald, the clock and the quest
  board.

In a film, `Space` pauses it or plays it again. `←` and `→` go to the
step before or after. `Escape` or `q` stops the film. See
[See it without an install](docs/manual.md#see-it-without-an-install).

## Documentation

- [Manual](docs/manual.md): all the features, keys and settings.
- [CHANGELOG](CHANGELOG.md): the changes of each version.
- [Website](https://donovan-ratefison.github.io/tadidy/).

## Development

`make test` runs the ERT tests in batch. Write the paths of `EMACS`
and `RARY` in a file `config.mk` at the root of the repository (git
ignores it). See [Development](docs/manual.md#development).

## License

GPL-3.0-or-later, as rary. See [LICENSE](LICENSE).
