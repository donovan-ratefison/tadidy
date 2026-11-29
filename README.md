# Tadidy

Tadidy montre l'agenda Org comme un jeu de plateforme 2D : une route
sans fin, où chaque soir continue avec le matin du jour suivant.
Org reste la seule source de données. Chaque geste lance la vraie
commande Org, et Tadidy affiche son raccourci.

## Voir sans installer

Prérequis : Emacs 32 avec le canevas et le dépôt rary à côté
(`RARY=/chemin/vers/rary` sinon). Rien n'est installé ni modifié.

- `make showcase` : ouvre un Emacs propre et joue un film de 60
  secondes sur un agenda fictif (`demo/demo.org`). La zone d'écho
  explique chaque étape et donne la touche. Une touche ou un clic
  arrête le film et vous laisse jouer.
- `make showcase THEME=modus-vivendi` : le même film en thème sombre.
- `make shots` : joue le film sans fenêtre visible (serveur Xvfb privé)
  et écrit des captures PNG dans `out/`, en thème clair et sombre.
  Demande `Xvfb` et `import` (ImageMagick).
- `make play` : ouvre Tadidy sur vos fichiers Org, sans film. La liste
  vient de `ORG_FILES`. Les touches `t` et `c`, le glisser et
  l'éditeur écrivent dans ces fichiers.
- `make bench` : mesure la fluidité sans fenêtre visible (serveur Xvfb
  privé). Le personnage court et saute pendant 10 secondes, en
  1920x1080 à l'échelle 1, puis à l'échelle 2 (écran HiDPI). Le résumé
  par image va dans `out/bench.txt`, le profil dans
  `out/bench-*-profile.txt`. Une passe « minuit » fait courir le
  personnage d'un jour au suivant : elle donne la durée de chaque
  chargement de jour et les images qui le suivent. Le banc mesure
  aussi les deux bascules de la vue semaine.

Ces commandes compilent les fichiers Lisp de rary dans `out/elc`, sans
rien écrire dans le dépôt rary.

## Prérequis

- Emacs 32 compilé avec le canevas (`canvas`).
- Le paquet [rary](https://github.com/donovan-ratefison/rary) avec son
  module `rary-core` compilé (`make build` dans rary, ou
  `M-x rary-build-module`).
- Des fichiers dans `org-agenda-files`.

## Installation

```elisp
(add-to-list 'load-path "/chemin/vers/rary")
(add-to-list 'load-path "/chemin/vers/tadidy")
(require 'tadidy)
```

Compilez les fichiers Lisp de rary et de Tadidy, par exemple avec
`M-x byte-recompile-directory`. Le code interprété produit trois fois
plus de déchets à chaque image : le ramassage des miettes fait alors
sauter le jeu. Compilez-les de nouveau après chaque mise à jour.

## Utilisation

`M-x tadidy` ouvre le jour courant dans le tampon `*tadidy*`.
Tadidy demande un cadre graphique. Dans un terminal, utilisez
l'agenda Org (`C-c a` si la touche est liée).

| Touche | Action |
|---|---|
| `→` ou `C-f`, `←` ou `C-b` | Courir tant que la touche est enfoncée. La course part à pleine vitesse |
| `SPC` | Sauter. Un appui bref fait un petit saut, un appui long un grand saut |
| `↑` ou `C-p` | Monter à l'échelle. Sans échelle : sauter |
| `↓` ou `C-n` | Descendre l'échelle, ou traverser la plateforme ou le nuage vers le bas |
| `TAB`, `S-TAB` | Aller à l'entrée suivante ou précédente |
| `RET` | Ouvrir l'entrée courante dans l'éditeur flottant |
| `t` | Marquer l'entrée comme faite (`org-todo`) |
| `c` | Créer une entrée à l'heure du personnage (`org-capture`). Sur un nuage : sans heure |
| `g` | Relire le jour dans Org |
| `f`, `b` | Aller au début du jour suivant ou précédent |
| `.` | Aller à aujourd'hui |
| `j` | Aller à une date |
| `w`, `-`, molette vers le bas | Vue semaine |
| `m` | Vue du mois du jour du personnage |
| `?` | Aide du mode |
| `q` | Fermer la fenêtre |

Le jeu a un seul zoom : `+`, `-` et la molette passent du jeu à la vue
semaine et retour.

### Clavier : suivi des touches

Emacs ne reçoit pas le relâchement d'une touche. Tadidy lit donc
l'état réel des touches avec le suivi des touches de rary
(`rary-key-tracking-start`). Ce suivi demande un Emacs GTK pur
(`pgtk`). Avec le suivi :

- deux touches marchent ensemble : courir et sauter, ou changer de
  sens en pleine course ;
- la hauteur du saut suit la durée de l'appui sur `SPC` : environ
  90 unités pour un appui bref, 250 pour un appui long ;
- le suivi s'arrête quand la fenêtre perd le focus et quand le tampon
  `*tadidy*` est fermé. Il reprend au retour du focus.

Sans le suivi (par exemple un Emacs compilé pour X), Tadidy
considère une touche enfoncée tant qu'elle se répète :

- après le premier appui, la touche reste enfoncée pendant le délai de
  répétition. Un appui bref fait donc une courte course ;
- le clavier ne répète que la dernière touche. Pendant un saut, la
  direction de la course reste donc active jusqu'à l'atterrissage, puis
  encore pendant le délai de répétition plus 0,05 s ;
- le saut a toujours sa hauteur maximale.

Tadidy lit le délai de répétition avec `xset q` sous X, sinon il prend
`tadidy-key-repeat-delay`. Réglage conseillé : `xset r rate 220 40`,
ou un délai court dans les réglages du clavier du bureau.

### Mouvement et animation

- Au sol, la course atteint sa pleine vitesse en 0,08 s et s'arrête en
  0,06 s. Un demi-tour est deux fois plus rapide qu'un départ.
- En l'air, le personnage garde son élan. Les flèches le dirigent avec
  moins de force qu'au sol. La chute est plus rapide que la montée.
- Un saut reste possible juste après le bord d'une plateforme, et un
  appui sur `SPC` juste avant l'atterrissage fait sauter dès
  l'atterrissage.
- Le personnage respire au repos et cligne des yeux. En course, ses
  pas suivent la distance parcourue : les pieds ne glissent pas. Le
  saut, le sommet, la chute et la réception ont chacun leur image.
- Le personnage s'étire au départ d'un saut et s'écrase à la
  réception, puis reprend sa taille avec un léger rebond.
- Un peu de poussière part des pieds au départ, au demi-tour et à la
  réception. Une ombre au sol rétrécit et pâlit avec la hauteur.
- La vue avance devant le personnage dans le sens de la course.

## Route sans fin

Les jours se suivent sur une route sans fin. Le soir d'un jour continue
avec le matin du jour suivant, sans porte : il suffit de courir. La
date en haut change quand le personnage passe minuit. Le ciel du soir
passe à l'aube du jour suivant, et les collines se raccordent.

- Tadidy ne charge que le jour du personnage et ses deux voisins.
  Quand le personnage entre dans le dernier tiers de son jour, le jour
  d'après se charge, juste après l'image en cours. Un jour à plus de
  deux jours du personnage disparaît. La mémoire reste donc stable sur
  une longue marche.
- Un jour déjà lu n'est pas relu dans Org tant que son fichier ne
  change pas.
- `f` et `b` amènent le personnage au début du jour voisin : la caméra
  glisse jusqu'à lui. `.` et `j` font de même pour un jour chargé.
  Pour un jour lointain, la route repart de ce jour.
- `TAB` passe aussi à l'entrée suivante d'un autre jour chargé.
- Un verbe (fait, replanifier, glisser, créer) et la mise à jour en
  direct ne redessinent que les jours qui ont changé.
- Glisser une entrée sur un autre jour ne change rien : elle se
  replanifie dans les heures de son jour.

## Vue semaine

`w` fait reculer la caméra : la route montre les 7 jours de la semaine
du personnage, du lundi au dimanche. `-` et la molette vers le bas font
de même.

- Chaque jour montre son nom (« Lun 30 »), six images au plus et une
  jauge des entrées faites. Les images suivent la règle de la vue du
  mois : les entrées faites d'abord (leur image de victoire), puis les
  tâches lourdes, puis les rendez-vous à venir.
- Le décor se simplifie : le ciel, le sol et une colline par jour. Pas
  d'heures, pas d'étiquettes, pas de poussière.

| Touche | Action |
|---|---|
| `←`, `→` | Choisir un jour. Au bord de la semaine, la semaine voisine s'affiche |
| `f`, `b` | Semaine suivante, semaine précédente |
| `.` | Semaine d'aujourd'hui |
| `j` | Semaine d'une date |
| `RET`, `w`, `+`, molette vers le haut | Revenir au jeu sur le jour choisi |
| `m` | Vue du mois du jour choisi |

Souris : un clic choisit un jour, un double clic l'ouvre dans le jeu.

Sur un écran de moins de 1 668 pixels de large, le zoom minimal de
rary coupe un peu du lundi matin et du dimanche soir.

## Lecture de la scène

- La première vue montre la journée de 7 h à 20 h sur toute la largeur.
  Le personnage court et saute librement, et la vue le suit, d'un jour
  à l'autre.
- Le sol, le dessus des plateformes et le dessus des nuages portent le
  personnage. Il traverse une plateforme ou un nuage par en dessous et
  par les côtés. Au bout d'une plateforme, il tombe.
- L'entrée courante est l'entrée la plus proche du personnage, sur la
  même surface. Elle est sélectionnée et la zone d'écho donne son heure
  et son titre. `RET`, `t`, la bulle et le menu agissent sur elle.
- Avec `TAB` ou un clic, le personnage va seul à l'entrée : il marche,
  saute et descend. Il s'arrête à côté de l'entrée. Une touche de
  déplacement reprend la main.
- Le soleil (la lune en thème sombre) et le trait vertical marquent
  l'heure actuelle. Le décor du passé est grisé. Un jour passé est
  tout gris.
- Les habitudes poussent dans l'enclos à gauche. Une habitude faite
  aujourd'hui a fleuri.
- Un badge en haut à droite d'une entrée donne son état : coche verte
  (fait), horloge (en retard : tâche à heure fixe dont la fin est
  passée), « A » (priorité A).
- Chaque jour de la semaine a des teintes un peu différentes.
- Les commandes d'édition de rary sont désactivées : Tadidy modifie
  Org seulement par ses verbes.

## Vue du mois

`M-x tadidy-month` montre le mois courant comme une carte, dans le
tampon `*tadidy mois*`. Une tuile par jour, du lundi au dimanche.
`m` dans la route (`tadidy-month-open-from-road`) ouvre le mois du jour
du personnage, ou du jour choisi dans la vue semaine.

Une tuile montre :

- le numéro du jour ;
- trois images au plus : d'abord les entrées faites (leur image de
  victoire, par exemple `clinic-done`, sinon leur image), puis les
  tâches lourdes (le monstre), puis les rendez-vous à venir ;
- une jauge en bas : la part des entrées faites ;
- la météo de la charge, en haut à droite. La charge est la somme des
  minutes des entrées : l'effort, sinon la durée, sinon 30 minutes.
  Sous la moitié de `tadidy-month-free-hours` (8 h par défaut) :
  soleil. Sous ces heures : nuage. Au-delà : orage.

Un anneau or entoure aujourd'hui. Un jour passé avec des entrées non
faites est pâli. Les jours des mois voisins sont pâles et sans contenu.
Le week-end a une teinte d'aurore.

| Touche | Action |
|---|---|
| Flèches | Choisir un jour. Au bord du mois, le mois voisin s'affiche |
| `TAB`, `S-TAB` | Jour suivant ou précédent avec des entrées |
| `RET` | Ouvrir le jour choisi dans la route |
| `n` ou `f`, `p` ou `b` | Mois suivant, mois précédent |
| `.` | Mois courant |
| `j` | Aller au mois d'une date |
| `g` | Relire le mois |
| `?` | Aide du mode |
| `q` | Fermer la fenêtre |

Souris : un clic ou un double clic sur une tuile ouvre le jour. Le clic
simple attend le délai du double clic, pour que le second clic n'agisse
pas dans la route. Le pointeur sur une tuile ouvre une bulle : la date,
« 4/7 faits · 2 rendez-vous · charge légère » et le bouton Ouvrir. La
barre en haut à droite reprend les touches `p`, `n`, `.`, `j` et `?`.

La lecture d'un mois passe par l'agenda Org, jour par jour (environ
30 ms par jour pour un fichier de 400 titres). Tadidy garde chaque jour
lu en mémoire tant que le fichier ne change pas. Quand la lecture
dépasse 0,15 s, les tuiles s'affichent vides, puis se remplissent par
lots.

## Éditeur d'entrée

`RET`, le double clic, le bouton Ouvrir de la bulle et le menu
ouvrent l'entrée Org dans l'éditeur de rary. C'est un tampon indirect
restreint au sous-arbre : vous modifiez le vrai fichier.

- Par défaut, l'éditeur est une fenêtre flottante au-dessus de
  l'objet (`rary-text-edit-display`).
- `C-c C-d` le déplace : à droite, puis en bas, puis de nouveau
  flottant. Les éditeurs suivants s'ouvrent au même endroit.
- L'en-tête porte trois boutons : Save (enregistre et ferme), Cancel
  (ferme, le tampon Org garde vos changements) et Move (comme
  `C-c C-d`). On déplace la fenêtre flottante en tirant son en-tête.
- Un clic hors de la fenêtre flottante enregistre et la ferme.
- À la fermeture, le jeu se redessine.

## Mise à jour en direct

Tadidy surveille les tampons des fichiers d'agenda. Après une
modification, un enregistrement ou un rechargement, il relit les jours
chargés au bout de 0,4 s d'inactivité et redessine ceux qui ont
changé. Il attend la fin d'un glisser ou
d'une marche automatique. Le personnage et l'entrée sélectionnée
restent en place. La surveillance s'arrête quand le tampon `*tadidy*`
est fermé.

## Souris

- Clic sur une entrée : le personnage va jusqu'à elle.
- Double clic sur une entrée : l'entrée s'ouvre dans l'éditeur
  flottant.
- Glisser une entrée puis la relâcher : l'entrée est replanifiée.
  Pendant le glisser, l'heure visée s'affiche au-dessus de l'objet.
  - Le centre de l'objet donne l'heure, arrondie à 5 minutes. La
    durée reste.
  - Entrée planifiée (`SCHEDULED`) : `org-schedule` à la date du jour
    affiché et à la nouvelle heure. Échéance seule : `org-deadline`.
    Rendez-vous (horodatage actif) : l'horodatage prend la nouvelle
    heure, comme avec `C-c .`.
  - Relâcher au-dessus des nuages retire l'heure. Relâcher au sol une
    entrée sans heure lui en donne une.
  - `Échap` pendant le glisser, ou un relâcher hors des heures de la
    journée, ne change rien : l'objet revient à sa place.
  - Le message donne le raccourci Org, par exemple « Replanifié à
    15:30. Dans Org : C-c C-s ».
  - Le personnage, les badges et les habitudes ne se replanifient
    pas ainsi.
- Double clic sur le sol vide : crée une entrée TODO à cette heure,
  avec `org-capture`. Sur un nuage ou dans le ciel : entrée sans
  heure. Le modèle de capture est temporaire : vos
  `org-capture-templates` ne changent pas.
- Pointeur sur une entrée : une bulle donne le titre complet, l'heure,
  le lieu ou la personne, et trois boutons : Fait (`org-todo`),
  Replanifier (`org-schedule`, la date se choisit dans le calendrier
  Org) et Ouvrir.
- Clic sur un badge : comme un clic sur son entrée.
- Bouton droit sur une entrée, un badge ou la bulle : menu de l'entrée
  (Ouvrir, Fait, Copier le titre). Ailleurs : menu du jour
  (Actualiser, Aujourd'hui, Aller à une date).

## Images personnelles

Une image remplace une image par défaut quand elle a le même nom
(`person.svg`, `phone.png`, `player.svg`...). Indiquez son dossier :

```elisp
(setq tadidy-asset-directories '("~/images/tadidy"))
```

Les noms :

- entrées : `person`, `phone`, `mailbox`, `clinic`, `restaurant`,
  `monster`, `routine`, `routine-grown` (habitude faite), `task` et
  `task-done` (tâche faite) ;
- personnage (image de 80 x 120, pieds en bas et au centre) :
  `player-idle-0` à `player-idle-3` (repos), `player-run-0` à
  `player-run-7` (course), `player-jump-up` (montée),
  `player-jump-apex` (sommet), `player-fall` (chute), `player-land`
  (réception), `player-walk1` et `player-walk2` (échelle). Une image
  absente reprend `player` (repos et réception) ou `player-walk1` et
  `player-walk2` (course et saut) ;
- effets : `dust` (poussière), `shadow` (ombre) ;
- badges : `badge-done`, `badge-late`, `badge-priority` ;
- boutons de la bulle : `icon-done`, `icon-reschedule`, `icon-open` ;
- vue du mois : `month-tile` (tuile, teintée), `month-halo` (anneau
  de sélection, teinté), `weather-sun`, `weather-cloud`,
  `weather-storm` (météo).

Formats SVG ou PNG. Pour le thème sombre, `NOM-dark.svg` remplace
`NOM.svg` quand il existe.

## Réglages

| Option | Défaut | Rôle |
|---|---|---|
| `tadidy-view-start`, `tadidy-view-end` | 7, 20 | Heures de la première vue |
| `tadidy-font` | `"Noto Sans 10"` | Police des étiquettes et de la bulle |
| `tadidy-asset-directories` | aucun | Dossiers des images personnelles |
| `tadidy-capture-target` | nil | Cible des entrées créées, au format de `org-capture-templates`. Avec nil : `org-default-notes-file` s'il est un fichier d'agenda, sinon le premier fichier d'agenda |
| `tadidy-key-hold` | 0,12 | Sans le suivi des touches : secondes où une touche reste enfoncée après une répétition |
| `tadidy-key-repeat-delay` | 0,45 | Sans le suivi des touches : délai de répétition du clavier en secondes, quand `xset` ne répond pas |
