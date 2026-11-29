# Tadidy

Tadidy montre l'agenda Org d'un jour comme un jeu de plateforme 2D.
Org reste la seule source de données. Chaque geste lance la vraie
commande Org, et Tadidy affiche son raccourci.

## Voir sans installer

Prérequis : Emacs 32 avec le canevas et le dépôt rary à côté
(`RARY=/chemin/vers/rary` sinon). Rien n'est installé ni modifié.

- `make showcase` : ouvre un Emacs propre et joue un film de 40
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
| `→` ou `C-f`, `←` ou `C-b` | Marcher jusqu'à l'entrée suivante ou précédente |
| `RET` | Ouvrir l'entrée à droite et y aller |
| `t` | Marquer l'entrée comme faite (`org-todo`) |
| `g` | Relire le jour dans Org |
| `f`, `b` | Jour suivant, jour précédent |
| `.` | Aujourd'hui |
| `j` | Aller à une date |
| `?` | Aide du mode |
| `q` | Fermer la fenêtre |

`TAB`, la molette (zoom), `+`, `-` et `m` (mini-carte) restent ceux de
rary. Les commandes d'édition de rary sont désactivées : Tadidy modifie
Org seulement par ses verbes.

## Souris

- Clic sur une entrée : le joueur marche jusqu'à elle, et l'entrée
  s'affiche à droite.
- Double clic sur une entrée : l'entrée s'ouvre et prend le focus.
- Pointeur sur une entrée : le titre complet s'affiche.
- Bouton droit : menu de l'entrée (Ouvrir, Fait, Copier le titre) ou du
  jour (Actualiser, Aujourd'hui, Aller à une date).
- Glisser une entrée ne change rien : elle revient à sa place.

## Images personnelles

Une image remplace une image par défaut quand elle a le même nom
(`person.svg`, `phone.png`, `player.svg`...). Indiquez son dossier :

```elisp
(setq tadidy-asset-directories '("~/images/tadidy"))
```

Les noms : `person`, `phone`, `mailbox`, `clinic`, `restaurant`,
`monster`, `routine`, `task` et `player`. Formats SVG ou PNG.
