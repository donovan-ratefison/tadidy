# Changelog

All notable changes to this project are in this file. The format is
based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

## [0.2.0] - 2026-12-04

The second version. The road gets rooms under it and Org files become
places: secret rooms, a memory palace and worlds. Highlights:

- Secret rooms: the sewer under each day, the workshop of the subtasks
  of an entry, the district of a project and secret ways.
- The memory palace: rooms of a house, a catalogue of drawings, room
  templates, the red thread, the review and the palace of the day.
- Worlds: an Org file as a room. Play its sections like a talk. The
  world grows with your words, and the quest board lists the next steps.
- The Org clock as a game: the herald and the time bar.
- The panel « Créer » (Create): a task, a project or an article.
- Panels on the canvas, toasts with undo and redo, the entry sheet,
  the calendar of the date panel.
- The morning and evening rituals, the sky of tasks, the big sweep,
  the weather of the day and the reminders.
- The Org keys work in Tadidy.
- Guided films with pause and steps: `make showcase-hidden-room`,
  `make showcase-memory-palace` and `make showcase-world`.
- The README is short. The full text is in `docs/manual.md` and
  `docs/manuel.md`.

Tadidy needs rary at commit `6d44ec4` or later (the guide `rary-guide`
of the films with its progress `rary-guide-progress`, the calendar item
of panels with its action `month`, `rary-appearance-changed-hook`, and
the panel buttons with `:stay`, the labels of the editor
`rary-text-edit-labels`, and the end of the editor of a heading).

### The editor of a section

#### Fixed

- The editor of a section: text typed on its last line joined the
  title of the next section. The next object went away, and its title
  became text of the section. The editor now stops before the line of
  the next section, as Org does (rary `6d44ec4`).

#### Changed

- `RET` on an object of a world opens its section in the editor of
  rary, in a side window at the right of the game. The buttons at the
  top close it: « Enregistrer » (Save, `C-c C-c`) saves the file, closes the editor and
  gives the focus back to the game; « Annuler » (Cancel, `C-c C-k`) closes it
  without a save. A user who does not know Emacs can go back to the
  game. Each change still draws the world again. The next object
  replaces the editor of the file. The buffer « FICHIER · section » is
  gone.
- The editors of the game (a section, an entry of the road) have the
  look of a card: a proportional font, a fixed font for the tables
  and the code, larger headings, more space between the lines and
  margins of 20 pixels.

### The preview of an object and the keys near an object

#### Added

- « Aperçu » (Preview) in a world: `i`, the button with an eye of the
  popover of an object, or the tile « Aperçu » of its menu. Only this
  object presents its section, as in the play. After its last page,
  `→` stops the preview, with no card « Fin ». The help line of a
  world gives `i aperçu`. See [Preview an
  object](docs/manual.md#preview-an-object).
- The keys near an object: when the character stands still near an
  object, its key caps and their actions show below it, for example
  « RET Ouvrir · t Fait · i Aperçu ». Entrer or Sortir for a door,
  Souvenir in a palace, Rouvrir or Cocher when they apply. The help
  hides when the character moves, during a play or a review, in the
  mode Construire and under a panel. The key caps are the caps of the
  time bar. See [Living world](docs/manual.md#living-world).

### The panel Créer, the quests and the menus of tiles

#### Added

- The panel « Créer » (Create): `n`, or the button « + » of the
  toolbar, now named « Créer ». Its tiles with a drawing are Tâche,
  Projet, Article, Présentation, Palais, Quartier and Importer. A
  click on a tile changes the fields in the same panel: it never opens
  another panel, and the name stays. Tâche makes a `TODO` entry.
  Projet, Article and Présentation make a world. Palais and Quartier
  make a memory palace or a project district. The rooms have the
  switch « Salle secrète ». On the road, the room also gets an entry
  on the day (its herald for a world). The character enters the new
  room. In a room, `n` does the same as `c`. `c` stays the quick
  capture. See [Create](docs/manual.md#create).
- Free sections for a world: the field « Sections » (« Étapes » for a
  project) takes titles with a comma between them. Each title is a
  heading of level 1, a `TODO` heading in a project. With no title,
  the world has no section, and the toast says « c : ajouter une
  section ». A free title takes a drawing of the floor in turn. The
  file of a world has `#+TADIDY_KIND:` with its kind.
- Templates are an option: the chips « Modèle » put the titles of a
  template in the field Sections, and you can change them. « Libre »
  is the default. Article has Classique and Récit, Présentation has
  SCQA and Récit, Projet has « Trois étapes » (« Définir le but »,
  « Première étape », « Livrer »).
- The tile Importer has the field « Fichier » with the Org files that
  you know (agenda files, `org-directory`, `recentf`), and the button
  « Importer ». An empty field or a file that is not there shows an
  error under the field. The menu of the sewer opens the same tile.
- In a world, `c` and the tile « Section » open the short panel
  « Nouvelle section ». « Ajouter » (`RET`) adds the section at the
  end of the file, at the right of the last object, and the panel
  stays for the next title. Each section is one undo step. The tile
  « Modifier » of an object keeps the full object panel.
- The menu of a world has the tile « Modèle »: it saves the titles of
  level 1 of the world as a template of yours, in the state file
  (`:world-templates`). The chips Modèle show your templates after the
  templates of Tadidy.
- The button « Quêtes » (a scroll) in the toolbar opens the quest
  board. The quest board always has the button « Nouvelle quête… »
  (`n`): it opens the panel « Créer » on the tile Projet. With no
  world, the board says « Aucune quête », in place of « Aucun monde »
  and the button « Nouvelle salle… ».

#### Changed

- The menu of a day gives all the kinds of the panel « Créer » as
  tiles: Tâche, Projet, Article, Présentation, Palais, Quartier and
  Importer. The tile « Plus… » (More) is gone: it opened the panel
  « Créer » as one more step.
- The panel « Nouvelle section » stays open after « Ajouter », with no
  fade: its button has `:stay` (rary `8e32e8c`), and its field empties
  for the next section.
- The title (the date, or the breadcrumb in a room) and the time bar
  are always on their own line below the toolbar. Before, an estimate
  of the widths put them on the line of the toolbar, and a long title
  went under its buttons and was cut.
- The menus of the right click are grids of tiles with a pictogram,
  in sections, with the keys of the main actions in the foot. A click
  on a tile runs it at once; `←`, `→` and `RET` do the same with the
  keyboard. The menu of a day: Créer (Tâche, Projet, Article,
  Présentation, Palais, Quartier, Importer), Aller (Quêtes,
  Aujourd'hui, Date…, Souterrain), Jour (Ranger, Actualiser). The menu of an entry: Entrer, Ouvrir, Fait or Rouvrir,
  Replanifier, Sans heure, Image, Salle, Archiver, Supprimer, then
  Taille and Marquer. The menu of a palace: Parcourir (Réviser,
  Promenade), Créer (Objet, Pièce, Modèle), Construire (Construire,
  Ordre, Décor, Agrandir, Fil rouge or Cacher le fil), Souvenirs
  (Remplir, Vider, Du jour), then Sortir. The menu of a world:
  Présenter (Jouer, Publier), Créer (Section, Modèle), Construire, then
  Sortir. The menu of the sewer: Créer, Importer, Quêtes, Sortir. The
  short labels replace « Ajouter ici », « Nouvelle salle… », « Ranger
  la journée dans le palais », « Retirer l'heure », « Changer
  l'image… », « Promenade libre », « Remplir depuis Org… » and the
  other long labels.
- The help line at the bottom of the road gives « … t fait · n créer ·
  Q quêtes · clic droit : menu », in place of « c créer · w semaine ».
  The help line of the sewer gives « n créer · Q quêtes », and the
  help line of a world « c section ».

#### Removed

- The panel « Nouvelle salle » and the tile « Autre… » of the panel
  « Créer ». The panel « Créer » does all their work: Palais, Quartier,
  the worlds with all the templates, Salle secrète, and the entry of
  the day. The door « Nouvelle salle… » of the sewer and `c` in the
  sewer open the panel « Créer » on the tile Palais. The world
  template « Vide » is now « Libre ».
- The minibuffer « Importer un Org : » of the tile Importer: the field
  « Fichier » replaces it.

### The film of the worlds

- `make showcase-world` plays a film of about 3 minutes 20 on the demo
  world, from the herald to the quest board: the dim world and the Org
  chord, the clock-in, « Le monde grandit », « Monde accompli », the
  play in the five ways and « Le chrono tourne ». `make shots-world`
  writes a screenshot of each numbered step to `out/monde/`, in the
  light and the dark theme. The film adds the entry « Écrire
  l'article » to its copy of the demo only.

### The world grows, and the quest board

- An object of a world is complete when its TODO keyword is a done
  keyword. An object with no keyword is complete when its section has
  text (the drawers, the planning line and the `#` lines do not
  count). An object that is not complete is a sketch, with an opacity
  of 0.45. When it becomes complete while the world shows (the Org
  window, `t`, a save out of Emacs), it gets its colors in 0.4 s with
  a small burst of sparkles. Nothing happens when the world opens. The
  play does not change the look of the objects.
- The progress of a world is the number of complete objects of all the
  objects. With `#+TADIDY_WORDS: N` (N more than 0), it is the words of
  all the sections divided by N, at most 100 %; the words of the
  titles do not count.
- The sign of a world gives the progress in place of « Monde ·
  N objets »: « Monde · 5/7 complets », « Monde · 820/1500 mots » with
  a goal of words, or « Monde · 0 objet ». The plural follows the
  first number. The bubble of the herald gives « 5/7 complets · Total
  1 h 50 · TITRE »: the title comes last, so a long title is cut and
  the numbers stay. The quest board gives « Aucun objet » for a world
  with no object. In a world, a clock-in with no item near clocks the
  object nearest to the character.
- Five stages, from the progress: 0 below 25 %, 1 from 25 % (plants and
  rugs), 2 from 50 % (windows with light and lit floor lamps), 3 from
  75 % (pictures and vases), 4 at 100 % (a garland of small lights
  under the ceiling and golden dust). Each stage keeps the things of
  the stages below. They are decor: Tadidy never writes them in Org;
  they take no pointer and no click, have no platform, stay behind the
  objects and keep their place at each drawing. They show also in the
  cave and with the decor « Vide ».
- A stage up while the world shows gives a soft glow and the toast
  « Le monde grandit ». At 100 %: the fireworks of a completed day, the
  banner « ★ Monde accompli ★ » and the toast « Monde accompli ».
  Nothing when the world opens or when the stage goes down. The dim
  light of the clock does not change.
- The quest board: `Q`, or « Quêtes… » in the menu of the background of
  the road and of the sewer. The panel « Quêtes » lists the worlds of
  `:worlds` and of `tadidy-rooms-directory`, each one time: first the
  worlds with a next step, then by title. A row gives the title, the
  progress badge (« 5/7 », « 820/1500 »), the clock time (« 1 h 50 »,
  « 18 min », nothing at 0) and « Prochaine étape : TITRE · ven.
  11 décembre » (the first object that is not complete, in the order
  of the file, with the date of its `SCHEDULED`, else of its
  `DEADLINE`), or « Accompli ». A click or `RET` enters the world at
  its next step; `Échap` closes. With no world: « Aucun monde » and the
  button « Nouvelle salle… ». A closed file is closed again after the
  read.
- The card of the play no longer covers the next object. It goes above
  its object and above all the objects under it, else beside the
  object on a side with no object under the card (the right first),
  else above with fewer lines on each page.
- New drawings: `world-garland` and `world-garland-dark`.
- The demo world `demo/rooms/article.org` has two TODO tasks: it opens
  at « Monde · 5/7 complets », at stage 2.

### Play a world: present its sections

- In a world, `P`, `M-x tadidy-play` or the menu line « Jouer » of the
  background (« Présenter les sections une à une ») plays the world.
  The character walks to each object in the order of the file, from
  the object near it, else from the first object. The object presents
  the title and the text of its section on a card, then the play waits:
  nothing goes on by itself. In a memory palace, `P` stays « Promenade
  libre ». The help line of a world gives « P jouer ».
- Keys of the play, before the keys of the game: `→` next page, else
  next object; `Espace` shows all the text while it types, else as
  `→`; `←` previous page, else the last page of the previous object;
  `RET` opens the section in the Org window and stops the play;
  `Échap` or `q` stops it. A click on an object goes to it. The other
  keys do nothing; `C-x`, `M-x`, `C-g` and `C-h` keep their command.
  A click on the toolbar does nothing; the key caps of the time bar
  and the breadcrumb still work.
- During the play, the room is lit (the dark layer of the clock comes
  back at the end when no clock runs in the world). The numbers and
  the red thread hide; the time bar stays. A line at the bottom gives
  « 3 / 7 · TITRE · → suivant · ← précédent · Espace page · Échap
  fin ».
- Five ways, in the property `TADIDY_SHOW`: `bubble` (« Bulle », a
  speech bubble, the text types at 40 characters a second, the object
  plays its reaction), `open` (« Ouvrir », the object grows by 8 % and
  glows, a card rises from it), `scroll` (« Parchemin », a parchment
  card that unrolls down), `board` (« Tableau », a white card, one
  bullet for each line, the image at the right) and `full` (« Plein
  écran », a card on 80 % of the canvas). With no property (« Auto »),
  the drawing gives the way: persons, animals and the bust give
  `bubble`; containers give `open`; all other drawings and your own
  images give `board`. The popover shows a way that is not automatic,
  for example « · Bulle ».
- The object panel of a world has the chips « Présentation »: « Auto »,
  « Bulle », « Ouvrir », « Parchemin », « Tableau », « Plein écran ».
  « Enregistrer » or « Créer » writes `TADIDY_SHOW` in the same undo
  step; « Auto » removes it.
- The card shows the body of the heading up to the next heading, with
  no planning line, drawers, `#+` lines or `#` comments. The lines of a
  paragraph make one line. A list item shows with « • », a check box
  with « [ ] », « [-] » or « [X] », a link with its description, and
  no emphasis markers. The first image link (png, svg, jpg, jpeg, gif)
  shows as an image; a missing file shows nothing. An empty section
  shows « Section vide ». Pages of 6 lines (`bubble`), 8 (`open`,
  `scroll`, `board`) or 14 (`full`), with « 2/3 » at the bottom right.
  The card stays between the time bar and the help line, and keeps its
  size at each zoom.
- After the last object, the card « Fin » gives the title of the world
  and the buttons « Rejouer », « Publier… » and « Fermer » (`RET`,
  `Échap`). « Publier… », also in the menu of the background of a world
  (« Exporter avec Org »), runs `org-export-dispatch` on the buffer of
  the world file, in a window at the right of the game.
- The key caps of the time bar are larger. They are light with dark
  text in the light theme, and dark with light text in the dark theme.
- New drawings: `play-roll`, and the dark variants `keycap-dark` and
  `keycap-wide-dark`.
- The demo world `demo/rooms/article.org` shows the five ways, with the
  image `demo/rooms/schema.svg`.

### The herald and the time bar: the Org clock as a game

- `tadidy-clock-in`, `tadidy-clock-out` and `tadidy-clock-goto` run on
  the Org keys of the user: `C-c C-x C-i`, `C-c C-x C-o`, `C-c C-x C-j`,
  and the agenda keys `I`, `O`, `J`. They use `org-clock-in`,
  `org-clock-out`, `org-clock-cancel` and `org-clock-goto`. Tadidy
  keeps no copy of the clock: the state is the state of Org. Tadidy
  never starts the clock by itself.
- The target of a clock-in: on the road, the selected entry, else the
  entry near the character (else « Approchez une entrée pour
  pointer »). In a world or a workshop, the object or the floor near
  the character (a check box gives the entry of its workshop), else
  the entry of the workshop, else the entry with `TADIDY_ROOM` that
  opened the place (else « Approchez un objet pour pointer »).
- Toasts: « Chrono lancé : TITRE » with « Annuler »
  (`org-clock-cancel`, then « Chrono annulé »); « 42 min sur TITRE »
  or « 1 h 05 sur TITRE » with « Reprendre » (clock in again on the
  same heading); « Aucun chrono en cours ».
- Go to the clock (`C-c C-x C-j`, `J`, or a click on the time chip):
  the object in the current place, else the world of the clocked
  heading (Tadidy enters it), else the entry on the road, else
  `org-clock-goto` in a window at the right.
- The time bar, in a world and in a workshop, at the top center below
  the breadcrumb (below the toolbar when they meet). Line 1:
  « 10:42 · Séance 0:18 · Total 12 h 40 »; the total is the sum of the
  CLOCK lines of the world file or of the subtree of the workshop
  entry, with the running session (« 18 min » below 1 h). Line 2: the
  key caps of the Org keys of the user and « Pointer l'entrée »,
  « Pointer la sortie », or « Pointer ici » with « Chrono : TITRE
  ailleurs ». A click on the caps or on the label runs the command. A
  sun arc goes along the `Effort` of the clocked heading (1 h with no
  `Effort`) and becomes orange after it. The bar changes every 30
  seconds while the game has the focus.
- With no clock in the place, a dark layer dims the world or the
  workshop and no new dust comes. The clock-in brings the light back
  in 0.6 s; the clock-out makes the place dim again.
- At the exit (the exit door, `Échap`, the breadcrumb) while the clock
  runs on a heading of the place, the panel « Le chrono tourne » gives
  the session, the key `C-c C-x C-o` and the buttons « Pointer la
  sortie » (`RET`) and « Laisser tourner ». `Échap` cancels the exit.
  `q` asks nothing.
- An entry whose `TADIDY_ROOM` opens a world has a herald in place of
  the door, with the same ways in. The herald raises its scroll when
  the character comes near. Its bubble gives the progress, the
  total time and the title of the world. While the clock runs in that world, it
  has a lit lantern at its belt.
- On the road, the clocked entry has a lantern badge. The toolbar has
  the time chip « 0:42 » at the left of the progress ring while a
  clock runs (tooltip « Chrono : TITRE · C-c C-x C-j »).
- New drawings: `herald`, `herald-raise`, `herald-lit`,
  `herald-lit-raise`, `badge-clock`, `tb-clock`, `keycap`,
  `keycap-wide`, `chrono-arc`, `chrono-sun`, `chrono-sun-late`.

### Worlds: an Org file as a room

- `M-x tadidy-world` opens an Org file as a world: one room where each
  heading, at any level, is an object. The order of the file is the
  path of the character. In an Org buffer, the command opens its file;
  else it asks for a file (« Monde (fichier Org) : »). It needs no
  agenda files and writes nothing in the file. The exit of the world
  goes back to the road.
- A file is a world with `#+TADIDY_ROOM: world`, or when its path is in
  the list `:worlds` of the state file (`tadidy/state.eld`). The file
  stays at its place: no copy.
- The popover of an object gives its title and the first line of its
  section (its body up to the next heading), else « Section vide ». The
  sign gives « Monde · N objets ». A world has no memories: `r` gives
  « Un monde n'a pas de souvenirs à réviser ».
- `TAB` and `S-TAB` go to the next and the previous object in the order
  of the file. `RET` or a double click opens the section of the object
  in an Org window at the right of the game (an indirect buffer narrowed
  to the subtree, « FICHIER · section », with the property drawers
  folded). Each change there draws the world again. The numbers and
  the red thread (`F`) go through all the objects, in the order of the
  file.
- `P` (« Jouer ») plays the world: see "Play a world: present its
  sections". `M-↑` and `M-↓` move an object with its subtree among the
  headings of its level (`org-move-subtree-up`, `org-move-subtree-down`),
  with the toast « Aucun objet de même niveau avant » or « … après » at
  the end. A new object (`c`, double click, « Nouvel objet… », the stamp
  of the mode Construire) is a new heading after the subtree of the
  object at its left, at the level of that object, in one undo step.
- A world uses the tools of the memory palace: the mode Construire,
  the catalogue, the object panel, the drag with its holds, a dropped
  image file, `t`, `Suppr`, `C-/`, `C-?`, the exit door and the live
  update. The properties of the world (`TADIDY_DECOR`,
  `TADIDY_BACKGROUND`, `TADIDY_COLOR`, `TADIDY_WIDTH`) are in the
  property drawer of the file, before the first heading. When the file
  starts with a heading, an empty line goes first, in the same undo
  step.
- The menu of the background of a world has « Jouer », « Publier… »,
  « Nouvel objet… », « Décor du monde… », « Agrandir le monde »,
  « Construire », « Fil rouge » and « Sortir ».
- The panel « Nouvelle salle » has a third kind, « Monde », with the
  chips « Modèle »: « Article » (default), « Présentation », « Récit »
  and « Vide ». « Créer » writes the headings of the template at level
  1, each with its drawing, on the floor, 250 units apart.
- The sewer has a door « Monde » for each file of `:worlds` that
  exists, after the doors of `tadidy-rooms-directory`, with no second
  door for a file in the two places. The menu of this door has
  « Retirer ce monde »: the path leaves `:worlds`, the file stays
  (toast « Monde retiré : TITRE »). The menu of the background of the
  sewer has « Importer un Org… ».
- The demo has a world: `demo/rooms/article.org`, « Pourquoi Org est
  un moteur de jeu », with 7 headings.

### The films: time to read, pause and steps

- Each step of a film stays until you can read its subtitle: 1.2
  seconds plus 15 characters per second from the moment the subtitle
  shows (`tadidy-showcase-reading-speed`), and at least the pause of
  the step. The films are longer: about 4 minutes 20 for `make showcase`,
  3 minutes 15 for `make showcase-hidden-room` and 7 minutes for `make
  showcase-memory-palace`.
- Keys of the film in the game: `Space` pauses the film or plays it
  again (in pause, the gesture ends, then the film waits on the
  subtitle), `→` goes to the next step at once (one step in pause),
  `←` goes back to the start of the step before, `Escape` or `q` stops
  the film. Another key or a click stops the film, a move of the mouse
  does not. The keys are above the keys of a panel and of the review.
- `←` plays the film again on a new copy of the demo, fast up to the
  step before (gestures, walks and transitions end at once, no
  message, no screenshot), with the subtitle « Retour à l'étape N… ».
  The old copy is deleted. Back to the last step of the film of the
  palace takes about 2.5 seconds on a private X server.
- The foot of the subtitle shows the step, the number of steps, the
  pause and the keys of the film, with a progress bar
  (`rary-guide-progress`). The first step of each film gives the keys.
- During a film, the keys that are down no longer move the player:
  `tadidy--intent` reads the key tracking of rary only when no film
  plays (`tadidy--film`).
- The film of the palace shows the panel « Décor de la pièce » of the
  new Chambre: the decors of a house by default, the tile Vide with
  the color Sable, « Appliquer », then `C-/` back to Sauge. In the mode
  Construire, it puts a column of the category Palais and deletes it.
  The screenshots of `make shots-memory-palace` have new numbers.

### The palace: rooms of a house, light and shadows

- Four new decors of a house: `lin`, `sauge`, `brume` and `faience`.
  A plain wall of a medium tone, a ceiling band with a thin molding, a
  skirting board and a floor darker than the wall (oak planks, or gray
  tiles with white tiles on the lower wall for `faience`). A room
  without `TADIDY_DECOR` has the house of its rank: `lin`, `sauge`,
  `brume`, in turn. The marble decors stay as options.
- The new decor `vide`: a plain wall in the color of the new property
  `TADIDY_COLOR` (`#rrggbb` or a color name of Emacs; white, or dark
  gray in the dark theme, by default) and a low platform as the floor.
  The panel « Décor de la pièce » shows the line « Couleur » with the
  tile « Vide »: « Auto » and seven swatches. « Appliquer » writes
  `TADIDY_DECOR` and `TADIDY_COLOR` in one undo step.
- Light and shadows in all the decors but `vide`: a shade below the
  ceiling, at the foot of the wall, on the floor near the wall and
  along each partition. Each object on the floor or on a surface has a
  soft shadow below it, each object on the wall a soft shadow behind
  it. The light marble is a little darker, with a floor of stronger
  checks.
- The partition between two rooms has the style of the room at its
  left: a door in a light frame for a house, the thin outline of a
  door for `vide`, the arch of marble for the other decors.
- The marble has no columns any more: « Colonne » is an object of the
  category Palais, that you put, move and remove as the others.
- The room templates use the decors of a house: chambre `sauge`,
  salon and entree `lin`, cuisine and salle-de-bain `faience`, bureau
  `brume`, vide `vide`. The demo palace Maison has an Entrée `lin` and
  a Cuisine `faience`.

### The palace: one kind of object, the catalogue and the room templates

- An object of the palace is an image in a room: a drawing of Tadidy
  (`TADIDY_ASSET`) or an image of the user (`TADIDY_IMAGE`). The
  furniture and the special case of the pin are gone. Tadidy does not
  read or write `TADIDY_FURNITURE` any more: an old object with it is
  a normal object.
- The drawing gives the place: `floor` (always on the floor), `wall`
  (at its height, with no hanger), `ceiling` (on a chain) or `free`
  (the rules of before). The catalogue `tadidy--palace-catalogue` has
  8 categories: Chambre, Salon, Cuisine, Salle de bain, Bureau,
  Jardin, Entrée and Palais, with 41 new drawings of the house.
- The top of a drawing can be a surface (a bed, a table, a desk, a
  pedestal…): a free object just above it stands on it, and the
  character walks on it.
- The path is the memories: an object with a memory is a landmark,
  with its number on the red thread and a step of the review and of
  the walk. An object without a memory has no number. « Remplir
  depuis Org… » gives the titles to all the objects in the order of
  the file. Double click or `RET` on any object opens the panel
  « Souvenir ». The sign of a room says « Pièce · 3 objets · 1
  souvenir ».
- The tile bar of the mode Construire shows one category. Its first
  tile gives the category and opens the menu of the categories (and
  « Mes images »). A room made from a template starts with the
  category of its template. The hover gives the place: « · au sol ».
- Room templates: 8 templates in `templates/` (chambre, salon,
  cuisine, salle-de-bain, bureau, jardin, entree, vide), and the
  templates of the user in the new option
  `tadidy-room-templates-directory`. « Nouvelle pièce… » shows a tile
  for each template and a title that follows the tile (« Chambre 2 »
  when the title exists). « Enregistrer comme modèle… » saves the room
  without its memories. A new palace has the room Entrée of its
  template.
- A drawing with a size in `tadidy--asset-size` keeps its size and its
  place when its file is missing.

### The films show each gesture

- The three films use the guide of rary (`rary-guide`): a pointer goes
  to the target of each click (a node, a panel button or field, a
  toolbar or popover button, a tile, a point of the world) and clicks
  there, key caps show the key of each command (`E`, `F`, `↑`, `C-/`,
  `Suppr`, `Espace`…), and a drag moves the pointer with the item. The
  text of each step is a subtitle at the bottom of the game, above the
  toast and the tile bar. The echo area keeps the messages of the
  game. A step ends when its gesture ends.
- The film of the palace (`make showcase-memory-palace`, about
  2 minutes 30) is new for the palace with one kind of object: a room
  from the template Chambre, a lamp dragged onto the chest of drawers,
  a rug deleted and put back with `C-/`, a window made bigger with
  « Modifier l'objet… », the grip of the Cuisine, the menu of the
  categories, a drawing and an imported image, a memory on the bed,
  the fill from Org, the review, Annuler and Rétablir, and the room
  saved as a template in a directory of the copy. Some numbered steps
  show the pointer on its target before the click.
- The demo palace `demo/rooms/maison.org` has the room Entrée of the
  template `entree` and a Cuisine with the drawings of the house.
  `demo/rooms/palais.org` has no `TADIDY_FURNITURE` any more.
- The tile of the category in the tile bar has a chevron in its top
  right corner (`assets/tile-category.svg`): it opens a menu.
- « Enregistrer comme modèle… » makes the directory of the file it
  writes. Before, it made the global directory of
  `tadidy-room-templates-directory`, not its local value.

### Org keys in Tadidy

- The guided tour gives the Org key of each gesture: « t (Org : C-c C-t) »,
  « RET ouvre l'entrée, comme dans l'agenda d'Org », « (Org : C-c C-s) » for the drag.
- The keys of Org work in the game and in the month view, with the
  keys of Tadidy: `t` and `C-c C-t` mark the entry as done. Tadidy
  reads the keys of the Org commands when the board starts, from
  `org-mode-map`, `org-agenda-mode-map` and `global-map`: a key that
  the user gives to an Org command works too. The table
  `tadidy--org-commands` (and `tadidy-month--org-commands`) gives the
  command of Tadidy of each Org command. See « Org keys in Tadidy » in
  the README.
- When Tadidy already uses a key for another command (for example `r`,
  the ritual), the Org key stays out. A key of rary that Tadidy refuses
  (for example `C-c C-o`) is free.
- New commands for the Org keys: `tadidy-reschedule` (`C-c C-s`),
  `tadidy-deadline` (`C-c C-d`, the date panel « Échéance »),
  `tadidy-sheet`, `tadidy-tags` and `tadidy-priority` (the sheet, with
  the focus on its item), `tadidy-open-link` (`C-c C-o`),
  `tadidy-ctrl-c-ctrl-c` (`C-c C-c`: the check box of a workshop, else
  the sheet), `tadidy-move-up` and `tadidy-move-down` (`M-↑`, `M-↓`:
  a floor of a workshop, an object of a palace) and `tadidy-refile`
  (`C-c C-w`: an object of a palace to another room).
- The message of a verb tells when its Org key works here too: « Fait.
  Dans Org : C-c C-t (marche aussi ici) ». An Org key gives « C-c C-t :
  comme dans Org ». The tooltips of the toolbar and of the bubble
  follow the same rule.
- The key panel (`?`) gives on each line the Org key that works here
  too, and the Org keys in conflict on a dim line « Org seulement ».
  New lines: reschedule, deadline, archive, open the link, move, move
  to another room, check box, read Org again. The panel fits a canvas
  of 1600 x 1000 with no scroll.

### The film of the secret rooms

- `make showcase-hidden-room` plays a film of about 75 seconds,
  `tadidy-showcase-rooms`: the character walks to the manhole, the
  sewer and its hidden crack, the memory palace (bubble, drag to a
  pedestal, the walk `r`), the project district (a house dragged to
  `DONE`, night and day with `T`), the workshop of an entry (`t` on a
  subtask) and the cave of a secret entry. It uses the real commands
  and the real transitions. A key stops it.
- `make shots-hidden-room` writes a screenshot of each step to
  `out/salles/`, in the light and the dark theme. A step of a film
  with a name that starts with two digits gives a screenshot of that
  name (`scripts/shots.sh`).
- The demo has three rooms in `demo/rooms/` (`palais.org`,
  `projet.org` and the secret `grenier.org`), and two entries of
  today: « Repeindre le salon » (subtasks and check boxes) and the
  secret « Coffre aux souvenirs ».
- The two films set `tadidy-rooms-directory` and the state file in the
  copy of the demo, as local values of the game buffer: they do not
  read or write your rooms and your state file. At its end, a film
  gives back the light or dark look of before.

### The calendar of the date panel

- The date panel (`j` in the game, in the week view and in the month
  view, « Replanifier » (Reschedule), « Changer la date… » (Change the
  date) of the sheet, « Autre date… » (Other date) of the rituals)
  shows a calendar of the month below the chips. It is in French and
  starts on Monday. Today has a ring, and a dot marks each day with an
  open entry. The read of these days uses the cache of the month view.
- A chip, a day of the calendar and the field « Autre date » give the
  same date: the calendar selects it and the line below the field
  shows it. A double click on a day chooses it at once. `RET` chooses
  the date that shows.
- The buttons `‹` and `›` of the calendar show another month with the
  dots of its open entries.

### Fixed: the light and dark look

- The sun and moon button of the bar of rary and `T` change the world
  of the game too, not only the bar, the panels and the toasts. The
  dark look gives the sky and the ground of the night, the `-dark`
  images of the objects and of the decor, the HUD, the clouds of the
  sky, the bands, the names and the bubble. The cause:
  `tadidy--dark-p` read the background of the frame, not the look of
  the board (`rary-dark-p`).
- On `rary-appearance-changed-hook`, the game and the month view draw
  again once, under the crossfade of rary. They always take the same
  appearance. In the appearance `auto`, a new Emacs theme
  (`load-theme`) changes the look of the game too.

### Fixed: rooms, a way in and out that looks real

- The character runs to the center of the manhole (0.15 to 0.25
  seconds), the manhole opens, and the character goes down its ladder.
  The front of the rim (`room-hole-front`) and the ground of the road
  in front of the hole hide the part under the ground: it does not
  fade on the grass. Then the iris closes on the manhole. In the new
  place, the character comes down the ladder of the exit.
- The way out: near the exit, the character goes up its ladder to the
  light. On the road, it comes up the ladder of the manhole that it
  used, then the manhole closes. The hatch of a secret way works in
  the same way. In front of a door or an entry, the character runs to
  it and fades in the doorway.
- The open manhole keeps the width of the closed one: it showed small.

### Fixed: rooms, nothing floats

- Each prop of a place stands on the ground, hangs on a wall with a
  visible support, or hangs from the ceiling. The pipes of the sewer
  come out of the wall low and pour on the quay; the grates lie in the
  quay. The check boxes of the workshop stand on the top of the
  workbench, two on each, with a new workbench for each two boxes.
  The crystals of the cave stand on the ground. The sign of a hall of
  the palace hangs above the windows, and the sign of a block of the
  district stands on a post. The hatch of a secret entry on a cloud or
  a platform is a glowing slit (`room-hatch-slit`) under the entry, on
  its support: the strip of grass hung in the air at the right of the
  cloud. The character sinks into the cloud behind its edge and fades,
  and comes back up in the same way. A test checks the bottom of each prop on the ground of each
  place, and the hatch on a cloud.

### Rooms

- A room is a view of Org under the road, never a separate base. The
  stack of places is in the game buffer: entering puts a place on it,
  leaving takes it off. A place gets its layout from a binding (a
  function of the place, of the same form as `tadidy-layout`): the
  motion, the popover, the bubble, the sheet, the verbs and the undo
  work as on the road.
- Each day has a manhole on the ground, after the habit pen. `↓` on it
  goes down to the sewer: a vault of blue-gray bricks, running water,
  lamps, pipes, grates and falling drops. The sewer has a door for
  each Org file of the new option `tadidy-rooms-directory`, and the
  door « Nouvelle salle… » (New room): a panel with a name and a kind
  (memory palace or project district) makes the file with `#+TITLE:`
  and `#+TADIDY_ROOM:`. Its door opens the room.
- An entry with subheadings or check boxes shows a small sign under the
  pointer. `↓` near it, or « Entrer » (Enter) in its bubble, its
  popover or its menu, opens its workshop: warm wood, a window with a
  ray of light and dust. A tower has a floor for each subheading, from
  the bottom up; a done subtask has a lit floor, and the tower gets its
  roof when all is done. The check boxes are small objects on the
  workbench. `t` marks a floor as done (with confetti) or toggles a
  box, `RET` opens its sheet, `Suppr` deletes it, `c` makes a subtask
  (`org-insert-subheading`), a drag of a floor moves its subtask
  (`org-move-subtree-up`, `org-move-subtree-down`). All have undo.
- An entry with the property `TADIDY_ROOM` has a door beside it. `↑`
  opens its room, of the kind of its file (`palace` by default). When
  the file does not exist, `↑` opens the sewer, with the toast « Salle
  bientôt disponible ».
- The memory palace (`#+TADIDY_ROOM: palace`): the headings of level 1
  are rooms side by side, with an arch between two rooms; the headings
  of level 2 are their objects, drawn with the rules of the road. An
  image of your own has a gold frame. An object stands at its place of
  the properties `TADIDY_X` and `TADIDY_Y`, else on the next free
  pedestal: Tadidy writes the place at the first move only. A drag
  moves an object in its room, or to another room with its subtree,
  in one undo step. `r` is the walk of memory: the camera stops 1.5
  seconds on each object in the order of the file and shows its
  popover. `c` makes an object at the place of the character; « Nouvelle
  pièce… » (New room) in the menu of the background makes a heading of
  level 1. Marble, columns, tall windows, chandeliers with a warm light
  at night, a carpet, a floor of soft checks, and golden dust.
- The project district (`#+TADIDY_ROOM: district`): each entry with a
  TODO keyword, at any level, is a house on a street. The houses stand
  in one block for each keyword of the file, with a sign. Four
  drawings give the state: to build, in work (DOING, NEXT, STARTED,
  EN-COURS or the second open keyword), waiting (WAIT, WAITING, HOLD,
  ATTENTE) and finished. A drag to another block changes the state
  with `org-todo`, with undo and the party of a done entry. `t` marks
  done, `RET` opens the sheet, `c` makes a TODO entry at the end of
  the file. A cobbled street at the end of the day, facades with a
  parallax, street lamps lit at night, flying leaves and birds.
- A room file of the palace or of the district is watched as the
  agenda files: a change draws the room again.
- `Échap` (Escape), or `↑` on the exit, goes back to the place of
  before, with the character and the camera at their exact place. In
  a room, the title is a breadcrumb; a click on a title goes back to
  that place.
- With `rary-run-transition` in rary, the way in is a short scene: the
  manhole opens (`room-manhole-open`), the character sinks into it, an iris closes on it and opens on
  the exit of the new place, and the character comes up. Without it,
  the place changes at once. The keys of the game do not move the
  character during the scene.
- A change of the Org file draws the room again. When its source goes
  away, Tadidy goes back to the place below, with a toast.
- A room fills the canvas: the ground and the vault fill the height of
  the window, the room is as wide as the view at least (the sewer 1.5
  times), and the camera stays in the room. The sewer is a corridor
  with regular arches, a lamp on each pillar, pipes and grates in each
  arch, a quay and water; the doors stand at the center of the arches.
- The manhole is twice as large. Its popover gives « Souterrain » and
  the button « Entrer ».
- When the breadcrumb would meet the toolbar, its middle titles become
  « … », then the last title is cut. The full title shows under the
  pointer.
- Secret ways: an entry with `TADIDY_SECRET: t` (and `TADIDY_ROOM` or
  subheadings) has a hidden hatch `room-hatch`; a room file with
  `#+TADIDY_SECRET: t` has a hidden crack in the wall of the sewer. At
  less than 120 units, a glow `cave-glow` and sparkles reveal it, with
  the toast « Passage secret trouvé ». A found way stays visible: the
  list `:found` of `tadidy/state.eld`.
- A secret room opens in the cave: violet and turquoise rock,
  stalactites, crystals `cave-crystal` that move, halos `cave-glow`,
  rocks `cave-rock`, fireflies. A room file keeps the layout of its
  kind: the memory palace (with its objects on the ground, no
  pedestals) or the project district.
- In a room, the texts of the HUD (the breadcrumb and the help line)
  follow the light of the room: light with a thin outline in a dark
  tone of the room, or dark with no outline in the light palace, as on
  the road. The breadcrumb gives the `#+TITLE:` of the file of a room
  (else its name without `.org`), and cuts its titles only when the
  centered title would meet the toolbar.
- The props of the ground (rocks, crystals, grates) keep 40 units away
  from the objects, the ladders, the platforms and the base of the
  tower. A workshop in the cave keeps its tower, its ladders, its
  platforms and its workbench.
- The help panel has the group « Salles secrètes ». It keeps 19 lines in
  each column: some rows of « Voir » are now one row for two keys, and
  the rows of the rooms are short.

### The entry sheet

- `RET`, the double click on an entry, and « Ouvrir » (Open) of the
  popover and of the menu panel open the sheet of the entry: a panel
  next to the object. It has the title, the date and the time (a field
  `HH:MM` and « Changer la date… »), the duration, the place
  (`LOCATION`), the priority, the tags (with completion), the drawing
  (tiles in color), the size and the mark.
- « Enregistrer » (Save) writes all the changes in Org at once, with
  `org-edit-headline`, `org-priority`, `org-set-tags`, `org-entry-put`
  and the time commands of Tadidy. There is one undo step and one
  toast « Fiche enregistrée : Titre ». With no change, Tadidy writes
  nothing. A bad value shows an error below its field.
- « Fait » (Done) in the sheet writes the changes and marks the entry
  as done, in the same undo step.
- `e` and the button « Org brut » (Raw Org) of the sheet open the
  floating editor of rary. The sheet replaces the editor as the
  default way to open an entry.
- « Changer l'image… » (Change the image) of the menu panel opens the
  sheet on its drawings, in place of an Emacs menu. « Image
  personnelle… » for an entry that exists is gone: add the image to
  the library first.
- `M-x tadidy-images` and « Gérer mes images… » (Manage my images) open
  a panel: a search field, the list of the images with a thumbnail and
  the number of entries that use them, and the buttons « Ajouter… »
  (Add), « Renommer » (Rename) and « Retirer » (Remove). The rename
  field shows its errors. A removal of a used image asks in the
  panel. A line of the panel gives the result of each action, and
  « Annuler le retrait » (Undo the removal) puts the file back (also
  `C-/` after the close). The panel asks no question in the
  minibuffer.
- In the week view and in the month view, `RET` still opens the day.
- The sheet has two columns and fits a canvas of 1600 x 950 with no
  scroll: 30 drawing tiles at most, « Gérer mes images… » last.
- A panel of Tadidy hides the popover of the item: it showed behind
  the panel.

### Fixed

- Reschedule (the popover button) uses the Org command of the entry
  kind. An appointment with a plain timestamp gets a new date in its
  timestamp. It does not get a `SCHEDULED` line and does not show two
  times.
- The film (`make showcase`) no longer leaves its values of
  `org-agenda-files` and `org-log-done` in the session.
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
  about your own image.
- The right click (and the menu key) shows a menu panel next to the
  entry, with the chips Taille and Marquer, or a centered panel for
  the day. The month view has its menu panel too. « Copier le titre »
  is gone.
- `?` shows the keys in a panel on the canvas, in two columns, with
  the Org keys. The month view has its own key panel. The side help
  buffer is gone.
- The keys of the game do not move the character while a panel shows.
- A menu panel acts at the click, as a menu: no OK button. With the
  keyboard, the arrows select and `RET` runs. The chips Taille and
  Marquer apply at the click too.
- The key panel fits a window of 1600 x 1000 with no scroll: one line
  for each action, with its Org key at the end.
- The creation panel groups the kinds: Type, Habitude and Mes images.
- A panel hides the toast that shows, and no toast covers a panel.

### First start

- All the reads go through one list of files (`tadidy--files`). A file
  that does not exist does not stop the read: no question from Org,
  and a toast « Fichier introuvable » one time in the session.
- With no file to read, `M-x tadidy` shows a welcome panel: choose your
  Org file (saved in `org-agenda-files`), or try a copy of the demo
  with no change to your settings.
- A new entry that would go to a file that Tadidy does not read: a
  panel asks for one of the files that Tadidy reads, and saves it in
  `tadidy-capture-target`.
- A guided tour of four toasts at the first start: walk, open, done,
  drag. `Échap` or « Passer » ends it for good (`tadidy-tour-done`),
  the key panel shows it again.
- Files changed out of Emacs: a buffer with no changes reverts, a
  buffer with changes keeps them and a toast tells it.
- The film no longer changes `org-agenda-files` or `org-log-done`: it
  reads the copy of the demo in the game buffer only.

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
  storm), with the images and the thresholds of the month view. The pointer on it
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

[Unreleased]: https://github.com/donovan-ratefison/tadidy/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/donovan-ratefison/tadidy/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/donovan-ratefison/tadidy/releases/tag/v0.1.0
