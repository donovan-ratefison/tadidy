# Tadidy

Tadidy montre l'agenda Org d'un jour comme un jeu de plateforme 2D.
Org reste la seule source de données. Chaque geste lance la vraie
commande Org, et Tadidy affiche son raccourci.

## Voir sans installer

Prérequis : Emacs 32 avec le canevas et le dépôt rary à côté
(`RARY=/chemin/vers/rary` sinon). Rien n'est installé ni modifié.

- `make showcase` : ouvre un Emacs propre et joue un film de 50
  secondes sur un agenda fictif (`demo/demo.org`). La zone d'écho
  explique chaque étape et donne la touche. Une touche ou un clic
  arrête le film et vous laisse jouer.
- `make showcase THEME=modus-vivendi` : le même film en thème sombre.
- `make shots` : joue le film sans fenêtre visible (serveur Xvfb privé)
  et écrit des captures PNG dans `out/`, en thème clair et sombre.
  Demande `Xvfb` et `import` (ImageMagick).
- `make play` : ouvre Tadidy sur vos fichiers Org, sans film. La liste
  vient de `ORG_FILES`. La touche `t` écrit dans ces fichiers.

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

## Utilisation

`M-x tadidy` ouvre le jour courant dans le tampon `*tadidy*`.
Tadidy demande un cadre graphique. Dans un terminal, utilisez
l'agenda Org (`C-c a` si la touche est liée).

| Touche | Action |
|---|---|
| `→` ou `C-f`, `←` ou `C-b` | Courir tant que la touche est enfoncée. Un appui bref fait un petit pas |
| `SPC` | Sauter |
| `↑` ou `C-p` | Monter à l'échelle. Sans échelle : sauter |
| `↓` ou `C-n` | Descendre l'échelle, ou traverser la plateforme ou le nuage vers le bas |
| `TAB`, `S-TAB` | Aller à l'entrée suivante ou précédente |
| `RET` | Ouvrir l'entrée courante à droite |
| `t` | Marquer l'entrée comme faite (`org-todo`) |
| `g` | Relire le jour dans Org |
| `f`, `b` | Jour suivant, jour précédent |
| `.` | Aujourd'hui |
| `j` | Aller à une date |
| `?` | Aide du mode |
| `q` | Fermer la fenêtre |

La molette (zoom), `+`, `-` et `m` (mini-carte) restent ceux de rary.

### Clavier : délai de répétition

Emacs ne reçoit pas le relâchement d'une touche. Tadidy considère une
touche enfoncée tant qu'elle se répète. Avant la première répétition,
le personnage marche lentement : un appui bref fait un petit pas. Avec
un délai de répétition long, la course démarre tard. Tadidy lit ce
délai avec `xset q` sous X, sinon il prend `tadidy-key-repeat-delay`.
Réglage conseillé : `xset r rate 220 40`, ou un délai court dans les
réglages du clavier du bureau.

## Lecture de la scène

- La première vue montre la journée de 7 h à 20 h sur toute la largeur.
  Le personnage court et saute librement, et la vue le suit.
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
- Chaque jour de la semaine a des teintes un peu différentes. Les commandes d'édition de rary sont désactivées : Tadidy modifie
Org seulement par ses verbes.

## Souris

- Clic sur une entrée : le personnage va jusqu'à elle, et l'entrée
  s'affiche à droite.
- Double clic sur une entrée : l'entrée s'ouvre et prend le focus.
- Pointeur sur une entrée : une bulle donne le titre complet, l'heure,
  le lieu ou la personne, et trois boutons : Fait (`org-todo`),
  Replanifier (`org-schedule`, la date se choisit dans le calendrier
  Org) et Ouvrir.
- Clic sur un badge : comme un clic sur son entrée.
- Bouton droit sur une entrée, un badge ou la bulle : menu de l'entrée
  (Ouvrir, Fait, Copier le titre). Ailleurs : menu du jour
  (Actualiser, Aujourd'hui, Aller à une date).
- Glisser une entrée ne change rien : elle revient à sa place.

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
- personnage : `player` (au repos), `player-walk1` et `player-walk2`
  (marche) ;
- badges : `badge-done`, `badge-late`, `badge-priority` ;
- boutons de la bulle : `icon-done`, `icon-reschedule`, `icon-open`.

Formats SVG ou PNG. Pour le thème sombre, `NOM-dark.svg` remplace
`NOM.svg` quand il existe.

## Réglages

| Option | Défaut | Rôle |
|---|---|---|
| `tadidy-view-start`, `tadidy-view-end` | 7, 20 | Heures de la première vue |
| `tadidy-font` | `"Noto Sans 10"` | Police des étiquettes et de la bulle |
| `tadidy-asset-directories` | aucun | Dossiers des images personnelles |
| `tadidy-key-hold` | 0,12 | Secondes où une touche reste enfoncée après une répétition |
| `tadidy-key-repeat-delay` | 0,45 | Délai de répétition du clavier en secondes, quand `xset` ne répond pas |
