<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/logo/tadidy-logo-dark.svg">
    <img src="docs/logo/tadidy-logo-light.svg" alt="Tadidy, votre agenda Org en jeu de plateforme" width="420">
  </picture>
</p>

<p align="center">
  <b>Parcourez votre agenda Org à pied.</b><br>
  Un jeu de plateforme 2D dans Emacs, où chaque geste est une vraie commande Org.
</p>

<p align="center">
  <a href="https://github.com/donovan-ratefison/tadidy/releases/latest"><img src="https://img.shields.io/github/v/release/donovan-ratefison/tadidy?color=3B3F5C" alt="Dernière version"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/licence-GPL--3.0--or--later-3B3F5C" alt="Licence : GPL-3.0-or-later"></a>
  <img src="https://img.shields.io/badge/Emacs-32%20avec%20canvas-3B3F5C" alt="Emacs 32 avec canvas">
  <a href="https://github.com/donovan-ratefison/rary"><img src="https://img.shields.io/badge/moteur-rary-3B3F5C" alt="Moteur : rary"></a>
</p>

<p align="center"><a href="README.md">English</a> · Français</p>

## Le voir

<p align="center">
  <a href="docs/tadidy.mp4"><img src="docs/tadidy.gif" alt="Tadidy : la fontaine des habitudes s'anime, le personnage court, saute sur une plateforme et retombe, une entrée faite lance des confettis, une journée accomplie lance un feu d'artifice, puis la caméra montre la semaine" width="720"></a>
</p>

<p align="center">
  <a href="https://donovan-ratefison.github.io/tadidy/">Site</a> · <a href="docs/tadidy.mp4">Voir le film complet (60 s, MP4)</a> : la course et le saut, une entrée faite,<br>
  une entrée replanifiée, la nuit, minuit, une journée accomplie, la semaine et le mois.
</p>

## Ce qu'est Tadidy

Votre agenda devient un paysage. Chaque jour est un tronçon d'une
route sans fin, du matin à la nuit. Chaque entrée se tient à son
heure, avec une image qui dit ce qu'elle est : un téléphone pour un
appel, une personne pour un rendez-vous, un coffre pour une tâche, un
monstre pour une tâche lourde. Vous courez sur la route et vous agissez
sur ce que vous croisez.

Tadidy n'a pas de base de données. Il lit vos fichiers Org, et chaque
action lance sur eux une vraie commande Org : `t` lance `org-todo`, un
glisser lance `org-schedule`, `c` lance `org-capture`. La zone d'écho
donne chaque fois la touche Org : le jeu enseigne Org pendant que vous
planifiez. Fermez le jeu : votre agenda est le même texte brut
qu'avant.

Tadidy s'adresse aux utilisateurs d'Org qui veulent voir leurs
journées, et à ceux qui cherchent une porte d'entrée agréable vers
Emacs et Org.

**État : expérimental.** Tadidy demande une version de développement
d'Emacs 32 avec le type d'image canvas. Le script d'installation de
[rary](https://github.com/donovan-ratefison/rary), le moteur qui
dessine la scène, en construit une.

## Sommaire

- [Ce que vous pouvez faire](#ce-que-vous-pouvez-faire)
- [Voir sans installer](#voir-sans-installer)
- [Installer](#installer)
- [Premier lancement](#premier-lancement)
- [Démarrage rapide](#démarrage-rapide)
- [Créer](#créer)
- [Touches et souris](#touches-et-souris)
- [Touches Org dans Tadidy](#touches-org-dans-tadidy)
- [Route sans fin](#route-sans-fin)
- [Lecture de la scène](#lecture-de-la-scène)
- [Lire le jour d'un coup d'œil](#lire-le-jour-dun-coup-dœil)
- [Mouvement et clavier](#mouvement-et-clavier)
- [Barre d'outils](#barre-doutils)
- [Rituels et ciel des tâches](#rituels-et-ciel-des-tâches)
- [Le chrono Org](#le-chrono-org)
- [Salles secrètes](#salles-secrètes)
- [Vue semaine](#vue-semaine)
- [Vue du mois](#vue-du-mois)
- [Fiche d'entrée](#fiche-dentrée)
- [Éditeur d'entrée](#éditeur-dentrée)
- [Toasts et annulation](#toasts-et-annulation)
- [Panneau de date](#panneau-de-date)
- [Ajouter avec le clic droit](#ajouter-avec-le-clic-droit)
- [Supprimer et archiver](#supprimer-et-archiver)
- [Taille et marques](#taille-et-marques)
- [Image de chaque entrée](#image-de-chaque-entrée)
- [Victoires et journée accomplie](#victoires-et-journée-accomplie)
- [Monde vivant](#monde-vivant)
- [Lumière de la journée](#lumière-de-la-journée)
- [Mise à jour en direct](#mise-à-jour-en-direct)
- [Images personnelles](#images-personnelles)
- [Réglages](#réglages)
- [Performance](#performance)
- [Comment ça marche](#comment-ça-marche)
- [Développement](#développement)
- [Limites connues](#limites-connues)
- [Licence](#licence)

## Ce que vous pouvez faire

- **Parcourir vos journées.** Chaque entrée de l'agenda est un objet
  sur une route sans fin, à son heure. Le soir d'un jour continue avec
  le matin du jour suivant. Le personnage court, saute et monte aux
  échelles.
- **Agir avec les vraies commandes Org.** `t` marque une entrée comme
  faite (`org-todo`), un glisser la replanifie (`org-schedule`), `c`
  crée une entrée (`org-capture`). Chaque fois, un toast confirme
  l'action avec un bouton « Annuler », et le message donne la touche
  Org.
- **Créer une tâche, un projet ou un article.** `n` ouvre le panneau
  « Créer ». Voir [Créer](#créer).
- **Ajouter au bon endroit.** Bouton droit sur le sol, puis la tuile
  « Tâche » : l'heure est celle du point. Un panneau sur le canevas demande le titre, le
  type (appel, rendez-vous, habitude...) ou votre propre image, et
  l'heure.
- **Supprimer, agrandir, marquer, annuler.** `Suppr` supprime une
  entrée (`org-cut-subtree`), la poignée change la taille d'un objet,
  `*` lui donne une marque pour le mettre en avant dans la journée.
  `C-/` annule la dernière action dans Org, `C-?` la rétablit.
- **Voir ce qui est fait.** Une entrée faite devient une victoire
  dorée avec des étincelles. La dernière entrée d'un jour lance un feu
  d'artifice : la journée est accomplie.
- **Prendre du recul.** La vue semaine et la vue du mois montrent les
  objets marquants, la charge de chaque jour et les journées
  accomplies.
- **Planifier le matin, clore le soir.** Les tâches sans date flottent
  haut dans le ciel : glissez-en une sur la route pour la planifier.
  `r` ouvre « Votre journée » le matin et passe en revue les entrées
  ouvertes du jour le soir. `M` déplace d'un coup toutes les tâches en
  retard.

| La route du jour | La nuit |
|---|---|
| ![La route du lundi : l'enclos des habitudes, une plateforme avec Zoé, le monstre d'une tâche lourde, le restaurant, le cabinet, des nuages et la barre d'outils](docs/route.png) | ![Après 19 h 30, le ciel devient bleu nuit, les étoiles sortent, puis l'aube du jour suivant arrive à droite](docs/nuit.png) |
| **Une victoire et ses étincelles** | **Les confettis d'une entrée faite** |
| ![Le coffre fait est plus grand, doré, avec un fanion. La bulle dit « Fait à 06:38 »](docs/victoire.png) | ![Des étoiles et des confettis jaillissent du coffre que le personnage vient de marquer comme fait](docs/confettis.png) |
| **La bulle de survol** | **L'éditeur flottant de rary** |
| ![La bulle du monstre : « Migration base de données », 10:00-12:00, et les boutons Fait, Replanifier et Ouvrir](docs/survol.png) | ![La fiche de l'entrée « Déjeuner » : titre, heure, durée, lieu, priorité, étiquettes, dessins en couleur, taille et marque, avec les boutons Fait, Org brut, Annuler et Enregistrer](docs/editeur.png) |
| **La barre d'outils et son infobulle** | **Le panneau de création** |
| ![L'infobulle du bouton Agenda : « Agenda du jour (a) · Dans Org : M-x org-agenda a »](docs/barre.png) | ![Le panneau de création « Nouvelle entrée » : un champ de titre, les types, les habitudes, vos images et l'heure](docs/menu.png) |
| **La vue semaine** | **La vue du mois** |
| ![Les 7 jours de la semaine avec leurs objets, la météo de leur charge, une jauge et la couronne d'une journée accomplie](docs/semaine.png) | ![Le mois de décembre en tuiles : chaque jour montre ses objets marquants, sa météo et sa jauge](docs/mois.png) |
| **Le thème sombre** | **La journée accomplie** |
| ![La route en thème sombre : le personnage sur la plateforme avec Zoé et sa bulle](docs/sombre.png) | ![La bannière « Journée accomplie », le feu d'artifice et l'étoile dorée sous la date](docs/journee.png) |

## Voir sans installer

[![Le film de make showcase : une entrée faite et ses confettis](docs/tadidy-poster.png)](docs/tadidy.mp4)

Ces commandes ne touchent pas à vos fichiers Org, sauf `make play`.
Elles demandent Emacs 32 avec canvas et le dépôt rary (voir
[Installer](#installer)). Donnez leurs chemins à `make` :

```sh
make showcase EMACS=~/.local/opt/emacs-canvas/bin/emacs RARY=~/rary
```

Pour ne pas les répéter, écrivez-les dans un fichier `config.mk` à la
racine du dépôt (git l'ignore) :

```make
EMACS = ~/.local/opt/emacs-canvas/bin/emacs
RARY = ~/rary
ORG_FILES = ~/org/agenda.org ~/org/taches.org
```

Sans réglage, `EMACS` vaut `emacs`, `RARY` vaut `../rary` et
`ORG_FILES` (utilisé par `make play`) vaut `~/org/agenda.org`.

- `make showcase` : ouvre un Emacs propre et joue un film d'environ
  4 minutes 20 sur un agenda fictif (`demo/demo.org`) : objets animés,
  course et saut, réaction d'un objet, entrée faite, zoom, marques,
  taille par la poignée, suppression, nuit, minuit, journée accomplie,
  vue semaine et vue du mois. Un pointeur montre chaque clic sur sa
  cible, des touches dessinées montrent chaque touche, et un sous-titre
  dans le jeu explique chaque étape. Chaque étape reste le temps de
  lire son sous-titre. Le pied du sous-titre donne l'étape, le nombre
  d'étapes et les touches du film : `Espace` met le film en pause ou le
  relance, `→` passe tout de suite à l'étape suivante (une seule étape
  en pause), `←` revient à l'étape précédente, `Échap` ou `q` arrête
  le film. Une autre touche ou un clic arrête le film et vous laisse
  jouer.
- `make showcase THEME=modus-vivendi` : le même film en thème sombre.
- `make shots` : joue le film sans fenêtre visible (serveur Xvfb privé)
  et écrit des captures PNG dans `out/`, en thème clair et sombre.
  Demande `Xvfb`, `import` (ImageMagick) et `xdotool`.
- `make showcase-hidden-room` : joue un film d'environ 3 minutes 15 sur
  les salles secrètes : le souterrain, le palais de mémoire, le
  quartier de projet, l'atelier d'une entrée et la grotte d'une entrée
  secrète, avec les mêmes touches du film. Voir
  [Salles secrètes](#salles-secrètes).
- `make shots-hidden-room` : joue ce film sans fenêtre visible et écrit
  une capture de chaque étape dans `out/salles/`, en thème clair et
  sombre.
- `make showcase-memory-palace` : joue un film d'environ 7 minutes
  sur le palais de mémoire, avec les vraies commandes et les mêmes
  touches du film : une pièce depuis le modèle Chambre, son décor
  passé à Vide puis revenu à Sauge par l'annulation, ses meubles
  déplacés, supprimés et modifiés, le catalogue, une colonne de la
  catégorie Palais, une image importée, souvenirs, remplir depuis
  Org, promenade, révision, annuler et rétablir, une pièce enregistrée
  comme modèle, palais du jour. Voir [Le palais de
  mémoire](#le-palais-de-mémoire). `make shots-memory-palace` écrit une
  capture de chaque étape dans `out/palais/`.
- `make showcase-world` : joue un film d'environ 3 minutes 30 sur le
  monde de démonstration `rooms/article.org`, avec les mêmes touches
  du film. Le film ajoute l'entrée « Écrire l'article » à 16 h à sa
  copie de la démo. Il commence par le panneau « Créer » et le menu du
  jour en tuiles. Puis il montre le héraut, le monde sombre et la touche
  Org de la barre du temps, le pointage d'entrée, le fil rouge, le
  mode Construire, « Le monde grandit », la section dans la fenêtre
  Org, « Monde accompli », le monde joué dans les cinq façons, « Le
  chrono tourne » et le tableau des quêtes. Voir [Les
  mondes](#les-mondes). `make shots-world` écrit une capture de chaque
  étape numérotée dans `out/monde/`, en thème clair et sombre.
- `make bench` : mesure la fluidité sans fenêtre visible. Voir
  [Performance](#performance).
- `make play` : ouvre Tadidy sur vos fichiers Org, sans film. La liste
  vient de `ORG_FILES`. Les touches `t` et `c`, le glisser et
  l'éditeur écrivent dans ces fichiers.

`make showcase`, `make showcase-hidden-room`,
`make showcase-memory-palace`, `make showcase-world`, `make shots`,
`make shots-hidden-room`, `make shots-memory-palace`,
`make shots-world` et `make play` construisent d'abord le
module de rary (`make build` dans rary, avec cargo). `make bench`
prend le module tel qu'il est. Toutes compilent les fichiers Lisp de
rary dans `out/elc` et ceux de Tadidy dans le dépôt, puis suppriment
ces fichiers compilés à la fin.

## Installer

Tadidy demande trois choses :

- Emacs 32 compilé avec le type d'image canvas ;
- le paquet [rary](https://github.com/donovan-ratefison/rary) avec
  l'item calendrier des panneaux (avec son action `month`),
  `rary-appearance-changed-hook`, l'avancée du guide des films
  `rary-guide-progress` et les boutons de panneau avec `:stay` (commit
  `6d44ec4` ou plus récent), avec son
  module `rary-core` compilé ;
- des fichiers dans `org-agenda-files`.

### 1. Emacs 32 avec canvas et rary

Le script de rary construit les deux, sur Debian 12 ou Ubuntu 22.04 et
plus récents. Il demande `git`, `sudo` et Rust 1.92 ou plus récent :

```sh
git clone https://github.com/donovan-ratefison/rary && cd rary && scripts/install.sh --deps
```

Le script installe Emacs dans `~/.local/opt/emacs-canvas`, sans
toucher à l'Emacs du système. Il construit le module `rary-core.so`.
Le [README de rary](https://github.com/donovan-ratefison/rary#install)
donne le détail, la mise à jour et la désinstallation.

### 2. Tadidy

Clonez ce dépôt, par exemple dans `~/tadidy`. Dans l'Emacs avec
canvas :

```elisp
(add-to-list 'load-path "~/rary")
(add-to-list 'load-path "~/tadidy")
(require 'tadidy)
```

Compilez les fichiers Lisp de rary et de Tadidy. Le code interprété
produit trois fois plus de déchets à chaque image : le ramassage des
miettes fait alors sauter le jeu. Compilez-les de nouveau après chaque
mise à jour :

```sh
~/.local/opt/emacs-canvas/bin/emacs -Q --batch -L ~/rary -L ~/tadidy \
  -f batch-byte-compile ~/rary/rary*.el ~/tadidy/tadidy*.el
```

### 3. Lancer

`M-x tadidy` ouvre le jour courant dans le tampon `*tadidy*`. Tadidy
demande un cadre graphique. Dans un terminal, utilisez l'agenda Org
(`C-c a` si la touche est liée).

`M-x tadidy-world` ouvre un fichier Org comme un monde, sans fichier
d'agenda. Voir [Les mondes](#les-mondes).

## Premier lancement

Tadidy lit les fichiers de `org-agenda-files`. Un fichier absent
n'arrête pas la lecture : Tadidy l'écarte, sans question d'Org, et un
toast le nomme une fois par session (« Fichier introuvable : NOM »).

Sans fichier à lire, un panneau d'accueil s'ouvre :

- « Choisir mes fichiers Org » lit un fichier dans le minibuffer et
  l'enregistre dans `org-agenda-files` avec `customize-save-variable`.
- « Essayer avec la démo » ouvre une copie de `demo/demo.org` dans un
  dossier temporaire. Vos réglages ne changent pas, et les verbes
  écrivent dans la copie.

Quand une nouvelle entrée irait dans un fichier que Tadidy ne lit pas
(par exemple `org-default-notes-file` hors des fichiers d'agenda), un
panneau propose les fichiers que Tadidy lit. Votre choix va dans
`tadidy-capture-target`, enregistré pour les sessions suivantes.
Aucune entrée créée ne disparaît sans avertissement.

Au premier lancement, une visite guidée passe en quatre toasts :
marcher avec les flèches, ouvrir une entrée (`RET`), la marquer comme
faite (`t`), glisser une entrée. Chaque toast donne aussi la touche
Org du même geste : « t (Org : C-c C-t) ». Chaque étape se termine quand vous
faites son geste. `Échap` ou le bouton « Passer » du toast termine la
visite pour toujours (`tadidy-tour-done`). Le bouton « Revoir la
visite » du panneau des touches (`?`) la relance. Le film de
`make showcase` et les tests ne montrent pas la visite.

## Démarrage rapide

1. `M-x tadidy`. La route montre la journée de 7 h à 20 h.
2. Tenez `→` pour courir, appuyez sur `SPC` pour sauter. `TAB` mène le
   personnage à l'entrée suivante.
3. `RET` ouvre la fiche de l'entrée : titre, heure, lieu, dessin...
   `t` la marque comme faite.
4. Bouton droit sur le sol, puis cliquez sur la tuile « Tâche ».
   Tapez le titre, choisissez un type, appuyez sur `RET`.
5. `n` ouvre le panneau « Créer » : une tâche, un projet, un article.
   Voir [Créer](#créer).
6. `+` et `-` zooment, `w` montre la semaine, `m` le mois, `?` toutes
   les touches.

## Créer

Le panneau « Créer » fait une tâche, un projet, un article, une
présentation, un palais de mémoire ou un quartier de projet. Il
importe aussi un fichier Org comme un monde. Un projet est une
quête : voir [Le tableau des quêtes](#le-tableau-des-quêtes).

<p align="center">
  <img src="docs/creer.png" alt="Le panneau « Créer » : les tuiles Tâche, Projet, Article, Présentation, Palais, Quartier et Importer, les champs de la tuile, et les boutons Annuler et Créer" width="500">
</p>

1. Appuyez sur `n`, ou cliquez sur le bouton « Créer » (+) de la barre
   d'outils.
2. Cliquez sur une tuile. Le panneau reste : il montre les champs de
   la tuile. Le nom déjà tapé reste.
3. Tapez le nom, puis appuyez sur `RET`.

| Tuile | Champs | « Créer » fait |
|---|---|---|
| Tâche | Nom | Une entrée `TODO` à l'heure du personnage |
| Projet, Article, Présentation | Nom, Modèle, Sections (Étapes pour un projet), Salle secrète | Un monde avec une section pour chaque titre. Le personnage entre dans le monde |
| Palais, Quartier | Nom, Salle secrète | Un palais de mémoire ou un quartier de projet. Le personnage y entre |
| Importer | Fichier | Le bouton est « Importer ». Il ouvre le fichier Org comme un monde |

Les sections d'un nouveau monde :

- Tapez les titres dans le champ « Sections », avec une virgule entre
  deux titres : par exemple « Introduction, Méthode, Conclusion ».
  Chaque titre est un titre de niveau 1. Dans un projet, chaque titre
  est un titre `TODO`.
- Avec un champ vide, le monde n'a aucune section. Vous ajoutez les
  sections dans le jeu : voir [Les mondes](#les-mondes).
- Une puce « Modèle » met les titres de son modèle dans le champ. Vous
  pouvez les changer avant « Créer ». « Libre » (par défaut) vide le
  champ quand il contient les titres d'un modèle. Les modèles sont
  dans [Créer une salle](#créer-une-salle). Vos modèles viennent
  après : voir [Les mondes](#les-mondes).
- Le toast dit « Clic sur un objet : écrire sa section ». Pour un
  monde sans section, il dit « c : ajouter une section ».

Le champ « Fichier » de la tuile Importer propose les fichiers Org
connus : les fichiers d'agenda, les fichiers Org de `org-directory`
(trois niveaux de dossiers, 200 fichiers au plus) et les fichiers Org
de `recentf`. Un champ vide donne l'erreur « Choisissez un fichier
Org ». Un fichier absent donne « Fichier introuvable ».

Sur la route, un monde, un palais ou un quartier reçoit aussi une
entrée sur le jour, à l'heure du personnage. L'entrée d'un monde a son
héraut : voir [Le héraut](#le-héraut). Dans le souterrain, la salle ne
reçoit pas d'entrée.

`c` reste la capture rapide (`org-capture`). Dans une salle, `n` fait
comme `c`.

## Touches et souris

| Touche | Action |
|---|---|
| `→` ou `C-f`, `←` ou `C-b` | Courir tant que la touche est enfoncée. La course part à pleine vitesse |
| `SPC` | Sauter. Un appui bref fait un petit saut, un appui long un grand saut |
| `↑` ou `C-p` | Monter à l'échelle. Sans échelle : sauter |
| `↓` ou `C-n` | Descendre l'échelle, ou traverser la plateforme ou le nuage vers le bas |
| `TAB`, `S-TAB` | Aller à l'entrée suivante ou précédente |
| `RET` | Ouvrir la fiche de l'entrée courante. Voir [Fiche d'entrée](#fiche-dentrée) |
| `e` | Ouvrir l'entrée courante dans l'éditeur flottant (Org brut) |
| `t` | Marquer l'entrée comme faite (`org-todo`). Sur une entrée faite : la rouvrir. Voir [Victoires et journée accomplie](#victoires-et-journée-accomplie) |
| `c` | Créer une entrée à l'heure du personnage (`org-capture`). Sur un nuage : sans heure |
| `n` | Le panneau « Créer » : une tâche, un projet, un article, une présentation ou un palais. Voir [Créer](#créer). Dans une salle : comme `c` |
| `Suppr` ou `DEL` | Supprimer l'entrée courante (`org-cut-subtree`). Voir [Supprimer et archiver](#supprimer-et-archiver) |
| `C-/` ou `C-_` | Annuler la dernière action de Tadidy dans Org. Voir [Toasts et annulation](#toasts-et-annulation) |
| `C-?` ou `C-M-_` | Rétablir la dernière action annulée |
| `<`, `>` | Objet plus petit, plus grand : la propriété `TADIDY_SCALE` change de 0,1 |
| `*` | Marque suivante : étoile, important, cœur, urgent, aucune (propriété `TADIDY_MARK`) |
| `+` ou `=`, `-` | Zoom avant, arrière, centré sur le personnage |
| `0` | Revenir au zoom de départ |
| `g` | Relire le jour dans Org |
| `f`, `b` | Aller au début du jour suivant ou précédent |
| `.` | Aller à aujourd'hui |
| `j` | Aller à une date, dans le panneau de date. Voir [Panneau de date](#panneau-de-date) |
| `w` | Vue semaine |
| `m` | Vue du mois du jour du personnage |
| `a` | Agenda Org du jour, dans une fenêtre à côté |
| `p` | Plan des fichiers d'agenda, dans une fenêtre à côté |
| `r` | Rituel du moment : « Votre journée » le matin, clore la journée le soir. Voir [Rituels et ciel des tâches](#rituels-et-ciel-des-tâches). Dans un palais de mémoire : la révision, voir [Réviser le palais](#réviser-le-palais) |
| `P` | Dans un palais de mémoire : la promenade libre. Dans un monde : jouer le monde, voir [Jouer un monde](#jouer-un-monde) |
| `i` | Dans un monde : l'aperçu de l'objet près du personnage, voir [Aperçu d'un objet](#aperçu-dun-objet) |
| `M` | « Grand ménage » : toutes les tâches en retard à aujourd'hui ou à demain, en une seule étape d'annulation |
| `Q` | Le tableau des quêtes : vos mondes, leur progression et leur prochaine étape. Voir [Le tableau des quêtes](#le-tableau-des-quêtes) |
| `C-c C-x C-i` ou `I` | Pointer l'entrée : sur l'entrée courante (`org-clock-in`). Voir [Le chrono Org](#le-chrono-org) |
| `C-c C-x C-o` ou `O` | Pointer la sortie (`org-clock-out`) |
| `C-c C-x C-j` ou `J` | Aller au chrono (`org-clock-goto`) |
| `/` | Chercher une entrée dans tous les fichiers d'agenda, par titre ou étiquette. Voir [Lire le jour d'un coup d'œil](#lire-le-jour-dun-coup-dœil) |
| `v` | Montrer ou cacher le titre de tous les objets. Sur un Emacs `pgtk`, tenir `Alt` les montre |
| `?` | Panneau des touches sur le canevas, avec la touche Org de chaque commande. Voir [Touches Org dans Tadidy](#touches-org-dans-tadidy) |
| `menu` ou `S-F10` | Panneau de menu de l'entrée courante, ou du jour |
| `h` | Aide complète du mode |
| `q` | Fermer la fenêtre |

La ligne d'aide en bas de l'écran donne les touches principales :
« ←→ marcher · SPC sauter · TAB objet suivant · RET ouvrir · t fait ·
n créer · Q quêtes · clic droit : menu ».

Zoom : `+` et `-` zooment par paliers de x 1,15 autour du personnage,
de 0,5 à 2,5 fois le zoom de départ. La molette (avec ou sans `Ctrl`)
fait de même autour du pointeur. Le zoom glisse en 0,15 s. La caméra
garde le zoom choisi quand le personnage court, passe minuit ou change
de jour. Au zoom le plus faible, un `-` ou un cran de molette de plus
ouvre la vue semaine ; dans la vue semaine, `+` ou la molette vers le
haut revient au jeu. `0` revient au zoom de départ.

La caméra pose toujours la vue sur un pixel entier de l'écran : le
texte et le bord des images restent nets pendant les déplacements.

Souris :

- Clic sur une entrée : le personnage va jusqu'à elle.
- Double clic sur une entrée : la fiche de l'entrée s'ouvre.
- Glisser une entrée puis la relâcher : l'entrée est replanifiée.
  Pendant le glisser, le jour et l'heure visés s'affichent au-dessus de
  l'objet, par exemple « mar. 1 décembre · 12:00 ».
  On peut saisir l'objet, son badge, ses étincelles, sa marque, sa
  lueur, sa bulle (hors des boutons) ou le nuage d'une entrée sans
  heure.
  - Le centre de l'objet donne le jour et l'heure, arrondie à
    5 minutes. La hauteur ne compte pas : relâcher au sol, sur une
    plateforme ou dans le ciel donne la même heure. La durée reste.
  - Une entrée sans heure (sur un nuage) prend l'heure du relâcher.
    Pour retirer l'heure : la tuile « Sans heure » dans le panneau de
    menu de l'entrée (bouton droit).
  - Entrée planifiée (`SCHEDULED`) : `org-schedule` à la date du jour
    du relâcher et à la nouvelle heure. Échéance seule :
    `org-deadline`. Rendez-vous (horodatage actif) : l'horodatage
    prend la nouvelle heure (et la nouvelle date sur un autre jour),
    comme avec `C-c .`.
  - Une habitude se glisse aussi. Dans les heures d'un jour, elle
    prend une heure : `org-schedule` garde la date de son `SCHEDULED`
    (sur son propre jour), la répétition (`.+1d`...) et
    `:STYLE: habit`. Elle se place alors sur la route, à son heure.
    Relâchée dans l'enclos des habitudes, elle perd son heure et
    revient dans l'enclos (comme « Sans heure »). L'enclos
    contient les habitudes sans heure.
  - `Échap` pendant le glisser, ou un relâcher d'une autre entrée dans
    l'enclos des habitudes, ne change rien : l'objet revient à sa
    place.
  - Un toast dit « Replanifié à 15:30 », avec « Annuler ». Sur un
    autre jour, il nomme le jour. Le message donne le raccourci Org,
    par exemple « Replanifié à 15:30. Dans Org : C-c C-s ».
  - Le personnage ne se replanifie pas ainsi, ni une entrée sexp, ni
    une habitude sans `SCHEDULED`.
  - Une entrée faite garde sa ligne `CLOSED`.
- Glisser le bout droit d'une bande de durée (sous le sol) : l'heure de
  fin de l'entrée change. Voir
  [Lire le jour d'un coup d'œil](#lire-le-jour-dun-coup-dœil).
- Glisser un nuage du ciel (une tâche sans date) sur la route : la
  tâche reçoit un `SCHEDULED` ce jour à cette heure. Lâché à la hauteur
  des nuages du jour : un `SCHEDULED` sans heure. Glisser une entrée
  vers le haut du ciel : elle perd son `SCHEDULED` et son `DEADLINE`.
  Voir [Rituels et ciel des tâches](#rituels-et-ciel-des-tâches).
- Double clic sur le sol vide : le panneau de création à cette heure
  (voir [Ajouter avec le clic droit](#ajouter-avec-le-clic-droit)).
  Sur un nuage ou dans le ciel : entrée sans heure. Le modèle de capture est temporaire : vos
  `org-capture-templates` ne changent pas.
- Pointeur sur une entrée : une bulle donne le titre complet, l'heure,
  le lieu ou la personne, et quatre boutons : Fait (`org-todo`),
  Replanifier (la date se choisit dans le panneau de date, l'heure
  reste), Ouvrir (la fiche) et Supprimer. L'infobulle de chaque bouton donne sa
  touche et la touche Org, par exemple « Supprimer (Suppr) · Dans
  Org : C-c C-x C-w (marche aussi ici) ». Voir
  [Touches Org dans Tadidy](#touches-org-dans-tadidy).
- Pointeur sur une entrée, ou entrée choisie : une poignée ronde
  apparaît en haut à droite de l'objet. La glisser change la taille de
  l'objet. Voir [Taille et marques](#taille-et-marques).
- Clic sur un badge : comme un clic sur son entrée.
- Bouton droit sur une entrée, un badge ou la bulle : le panneau de
  menu de l'entrée, à côté d'elle. Les actions sont des tuiles : Entrer
  (pour une entrée qui ouvre un lieu), Ouvrir (la fiche), Fait (ou
  Rouvrir), Replanifier, Sans heure (pour une entrée avec une heure),
  Image (la fiche, sur ses dessins), Salle (voir [Créer une
  salle](#créer-une-salle)), Archiver et Supprimer. Dessous, les puces
  Taille et Marquer. Le pied du panneau donne les touches des actions
  principales. Comme dans un menu, un clic sur une tuile, une taille ou
  une marque la lance tout de suite et ferme le panneau. Au clavier,
  `←` et `→` choisissent une tuile et `RET` la lance.
  Ailleurs, un panneau centré en trois sections : Créer, Aller et
  Jour. Voir [Ajouter avec le clic droit](#ajouter-avec-le-clic-droit).
- Les touches du jeu ne font pas bouger le personnage pendant qu'un
  panneau est ouvert. `Échap` ou un clic hors du panneau le ferme.

## Touches Org dans Tadidy

Les touches d'Org marchent aussi dans Tadidy. `t` et `C-c C-t`
marquent tous les deux l'entrée comme faite. Vous apprenez Org en
jouant.

Tadidy lit les touches des commandes Org au lancement du jeu ou de la
vue du mois : dans `org-mode-map`, dans `org-agenda-mode-map` (pour les
commandes `org-agenda-…`) et dans `global-map`. Une touche que vous
donnez à une commande Org dans votre configuration marche donc aussi.
Chaque touche lance la commande de Tadidy de la table.

| Commande Org | Touche Org (Org 9.8) | Dans Tadidy |
|---|---|---|
| `org-todo`, `org-agenda-todo` | `C-c C-t`, `t` | Marquer fait, ou rouvrir une entrée faite |
| `org-schedule`, `org-agenda-schedule` | `C-c C-s` | Panneau de date « Replanifier » |
| `org-deadline`, `org-agenda-deadline` | `C-c C-d` | Panneau de date « Échéance » : `DEADLINE` |
| `org-archive-subtree-default`, `org-archive-subtree`, `org-agenda-archive` | `C-c C-x C-a`, `C-c $`, `C-c C-x C-s`, `$` | Archiver |
| `org-cut-special`, `org-cut-subtree`, `org-agenda-kill` | `C-c C-x C-w`, `C-k` | Supprimer |
| `org-set-tags-command`, `org-agenda-set-tags` | `C-c C-q`, `:` | Fiche, sur Étiquettes |
| `org-priority`, `org-agenda-priority` | `C-c ,`, `,` | Fiche, sur Priorité |
| `org-set-property` | `C-c C-x p` | Fiche |
| `org-edit-special` | `C-c '` | Org brut |
| `org-open-at-point` | `C-c C-o` | Ouvrir le premier lien de l'entrée. Sans lien : un message |
| `org-ctrl-c-ctrl-c` | `C-c C-c` | Atelier : cocher ou décocher la case. Ailleurs : la fiche |
| `org-insert-heading`, `org-insert-heading-respect-content`, `org-capture` | `C-RET`, votre touche d'`org-capture` | Panneau de création |
| `org-move-subtree-up`, `org-metaup` | `M-↑` | Atelier : l'étage monte. Palais : l'objet passe avant l'objet précédent |
| `org-move-subtree-down`, `org-metadown` | `M-↓` | Atelier : l'étage descend. Palais : l'objet passe après l'objet suivant |
| `org-refile`, `org-agenda-refile` | `C-c C-w` | Palais : déplacer l'objet dans une autre pièce (panneau de choix). Ailleurs : un message |
| `org-agenda-later`, `org-agenda-earlier` | `f`, `b` | Jour suivant, précédent (vue semaine : semaine ; vue du mois : mois) |
| `org-agenda-goto-today`, `org-agenda-goto-date` | `.`, `j` | Aujourd'hui, aller à une date |
| `org-agenda-week-view`, `org-agenda-month-view` | `w` | Vue semaine, vue du mois |
| `org-agenda-redo`, `org-agenda-redo-all` | `r`, `g` | Relire Org. `r` est libre dans la vue du mois seulement |
| `org-clock-in`, `org-agenda-clock-in` | `C-c C-x C-i`, `I` | Pointer l'entrée. Voir [Le chrono Org](#le-chrono-org) |
| `org-clock-out`, `org-agenda-clock-out` | `C-c C-x C-o`, `O` | Pointer la sortie |
| `org-clock-goto`, `org-agenda-clock-goto` | `C-c C-x C-j`, `J` | Aller au chrono |

Règle des conflits : quand Tadidy utilise déjà une touche pour une
autre commande, la touche Org ne marche pas dans Tadidy. Par exemple,
`r` est le rituel du jeu, et `r` relit l'agenda dans Org. Une touche de
rary que Tadidy refuse (une modification du tableau, par exemple
`C-c C-o`) n'est pas un conflit : la touche Org la prend.

Ce que Tadidy montre :

- Le message d'un verbe donne la touche Org, et dit si elle marche
  aussi ici : « Fait. Dans Org : C-c C-t (marche aussi ici) ».
- Une touche Org donne un message court : « C-c C-t : comme dans
  Org ».
- Le panneau des touches (`?`) donne sur chaque ligne la touche de
  Tadidy et la touche Org qui marche aussi ici. Une touche Org en
  conflit est sur une ligne grisée « Org seulement » sous son groupe.
- Les infobulles de la barre d'outils et de la bulle suivent la même
  règle.
- Quand un panneau est ouvert, les touches Org sont sans effet, comme
  les autres touches.

## Route sans fin

Les jours se suivent sur une route sans fin. Le soir d'un jour continue
avec le matin du jour suivant, sans porte : il suffit de courir. La
date en haut est celle du jour au centre de la vue. Elle change quand
le personnage passe minuit, et quand on fait défiler la vue à la
souris (glisser le fond) ou avec Maj + molette. Le ciel du soir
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
- Glisser une entrée sur un autre jour la déplace sur ce jour, à
  l'heure du relâcher.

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
  saute et descend. Il s'arrête à côté de l'entrée. Cette entrée reste
  l'entrée courante, avec sa bulle, même si une voisine est plus
  proche. Une touche de déplacement reprend la main.
- Le soleil (la lune la nuit) et le trait vertical marquent l'heure
  actuelle. Le décor du passé est grisé. Un jour passé est
  tout gris.
- Les habitudes sans heure sont dans l'enclos à gauche, chacune avec
  son image. Une habitude avec une heure se place sur la route, à son
  heure. Une habitude faite aujourd'hui est une victoire.
- Un badge en haut à droite d'une entrée donne son état : horloge (en
  retard : tâche à heure fixe dont la fin est passée), « A » (priorité
  A), lanterne (le chrono Org tourne sur l'entrée, voir
  [Le chrono Org](#le-chrono-org)). Une petite coche verte en bas à
  droite marque une entrée faite.
- Chaque jour de la semaine a des teintes un peu différentes.
- Les commandes d'édition de rary sont désactivées : Tadidy modifie
  Org seulement par ses verbes.

## Lire le jour d'un coup d'œil

- **Bandes de durée.** Une entrée avec un début et une fin (ou un
  début et un `Effort`) a une bande fine sur la règle des heures, juste
  sous le sol, du début à la fin. La couleur donne le type : ardoise
  pour un rendez-vous, or pour une priorité A ou une tâche lourde,
  crème pour les autres entrées. Une entrée faite garde sa bande, plus
  pâle. Les habitudes de l'enclos n'ont pas de bande.
- **Changer la fin.** Glisser le bout droit d'une bande. Une étiquette
  donne la fin et la durée, par exemple « fin 14:30 · 1 h 30 ». Les
  minutes s'arrondissent à 5, comme au dépôt d'un objet. Le relâcher
  écrit la fin dans Org : `org-schedule` pour une entrée `SCHEDULED`
  (`<2026-10-08 jeu. 10:00-14:30>`), `org-deadline` pour une échéance,
  la plage de l'horodatage pour un rendez-vous. Le début et la date
  restent. `Échap` pendant le glisser ne change rien.
- **Conflits.** Quand les bandes de deux entrées non faites d'un jour
  se chevauchent, les deux bandes sont rouges. Le pointeur sur une
  bande rouge donne « Conflit : TITRE A et TITRE B, de 10:30 à 11:30 »
  dans la zone d'écho.
- **Recherche.** `/` ouvre un panneau avec un champ de recherche et une
  liste de 12 entrées au plus : titre, date et heure. La recherche
  couvre tous les fichiers d'agenda, pas seulement les jours chargés.
  Elle compare le titre et les étiquettes, sans casse. Pendant la
  saisie, les objets trouvés dans la vue gardent leur opacité et ont le
  halo de sélection ; les autres pâlissent. `↑` et `↓` choisissent une
  ligne. `RET` ou un clic sur une ligne ferme le panneau, emmène le
  personnage au jour et à l'objet, le sélectionne et montre sa bulle.
  `Échap` ferme le panneau et rend leur opacité aux objets. Le
  personnage ne bouge pas tant qu'un panneau est ouvert.
- **Noms.** Tant que la touche `Alt` est tenue (sur un Emacs `pgtk`,
  avec le suivi des touches), tous les objets montrent leur titre. Les
  titres disparaissent au relâcher. `v` montre ou cache les titres sur
  tous les Emacs.

## Mouvement et clavier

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

### Suivi des touches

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

## Barre d'outils

La barre en haut à droite reprend les commandes. Le pointeur sur un
bouton donne sa touche dans Tadidy et la commande Org qu'il enseigne,
par exemple « Jour précédent (b) · Dans Org : b dans l'agenda ». Les
touches viennent de la table des touches : une touche que vous
changez s'affiche.

| Bouton | Action |
|---|---|
| Flèches courbes, en tête de barre | Annuler (`C-/`) et Rétablir (`C-?`). L'infobulle nomme l'étape, par exemple « Annuler : Fait : Appeler Rado (C-/) ». Sans étape, le bouton est gris. Ces deux boutons restent sur la route et dans les lieux |
| Calendrier | Aller à un jour (`j`) : le panneau de date s'ouvre |
| `<`, cible, `>` | Jour précédent (`b`), aujourd'hui (`.`), jour suivant (`f`) |
| Semaine, carte | Vue semaine (`w`), vue du mois (`m`) |
| Agenda | Le vrai agenda Org du jour affiché, dans une fenêtre à côté (`a`). Dans Org : `C-c a a` |
| Plan | Les titres de niveau 1 et 2 des fichiers d'agenda, à côté (`p`). `RET` ou un clic ouvre le titre. Dans Org : `S-TAB` |
| Plus, « Créer » | Le panneau « Créer » (`n`) : voir [Créer](#créer). L'infobulle donne la touche Org de `org-capture` |
| Œil | Rituel du moment (`r`), voir [Rituels et ciel des tâches](#rituels-et-ciel-des-tâches) |
| Parchemin, « Quêtes » | Le tableau des quêtes (`Q`), voir [Le tableau des quêtes](#le-tableau-des-quêtes) |
| Chrono, à gauche de l'anneau de progression | La puce du chrono, par exemple « 0:42 » : une icône d'horloge et le temps de la séance. Elle s'affiche seulement quand un chrono tourne. Son infobulle est « Chrono : TITRE · C-c C-x C-j ». Un clic va au chrono. Voir [Le chrono Org](#le-chrono-org) |
| Progression | Un anneau et « 6/11 » : les entrées faites du jour. Il suit chaque verbe. Un clic lance la revue du jour |
| `?` | Panneau des touches sur le canevas, en deux colonnes. La touche Org est en fin de ligne |

Dans la vue semaine, les boutons jour précédent et suivant changent de
semaine, comme leurs touches.

### Revue du jour

L'anneau de progression (et « Commencer la journée » du rituel du
matin) fait survoler la journée par la caméra, de 6 h à 23 h en 6 secondes environ. Elle
s'arrête 0,6 s sur chaque entrée et montre sa bulle. Une touche
arrête la revue, et la caméra revient au personnage.

## Rituels et ciel des tâches

### Ciel des tâches

Les tâches ouvertes sans date (ni `SCHEDULED`, ni `DEADLINE`, ni
horodatage actif) de tous les fichiers d'agenda flottent en petits
nuages haut dans le ciel, au-dessus du jour au centre de la vue. Le
ciel suit la date affichée en haut. Chaque nuage porte l'image de sa
tâche, un peu plus petite, et respire doucement. L'ordre est la
priorité, puis l'ordre des fichiers. Au-delà de 8 tâches, un nuage
« +N » ouvre le panneau « À planifier » : choisissez une tâche, puis
Aujourd'hui, Demain ou Choisir une date…. Les nuages du ciel ne sont
pas des plateformes.

- Pointeur sur un nuage : la bulle donne le titre et les boutons
  Planifier aujourd'hui, Choisir une date et Ouvrir.
- Glisser un nuage sur la route : `SCHEDULED` ce jour à cette heure.
  Lâché à la hauteur des nuages du jour (les entrées sans heure) :
  `SCHEDULED` sans heure.
- Glisser un objet de la route, ou un nuage du jour, vers le haut du
  ciel : `org-schedule` et `org-deadline` avec `C-u` retirent son
  `SCHEDULED` et son `DEADLINE`. Un rendez-vous à horodatage simple,
  une habitude, une entrée sexp et une entrée qui n'est pas une tâche
  ouverte restent en place : un toast dit pourquoi.

Chaque changement a un toast avec « Annuler ».

### Rituel du matin

`r` avant `tadidy-evening-hour` (17 h) ouvre le panneau « Votre
journée ». Le premier `M-x tadidy` du jour l'ouvre aussi, quand
`tadidy-morning-ritual` vaut t (par défaut). La date du dernier rituel
du matin est dans `~/.emacs.d/tadidy/state.eld`.

- En tête, la charge du jour : la somme des durées (fin moins début,
  sinon l'`Effort`, sinon `tadidy-default-duration`) sur les heures
  libres (`tadidy-month-free-hours`), avec l'icône de météo de la vue
  du mois.
- « En retard » : les entrées ouvertes avec un `SCHEDULED` ou un
  `DEADLINE` avant aujourd'hui, sans les habitudes.
- « À planifier » : les 5 premières tâches sans date.
- Pour la ligne choisie : Aujourd'hui (`a`), Demain (`d`), Autre date…
  (`o`) et Abandonner (`x`). Une entrée replanifiée garde son heure et
  sa répétition.
- « Commencer la journée » (`RET`) ferme le panneau et lance la revue
  du jour.
- « Ranger la journée dans le palais » (`p`) pose les tâches du jour
  dans un palais de mémoire : voir [Palais du jour](#palais-du-jour).

### Rituel du soir

`r` après `tadidy-evening-hour` montre les entrées ouvertes du jour
(sans les habitudes), une carte à la fois : le titre, l'heure,
« 2 sur 5 », et quatre boutons :

| Bouton | Touche | Action |
|---|---|---|
| Demain | `d` | L'entrée passe à demain, à la même heure |
| Autre date… | `o` | Le panneau de date, puis l'entrée passe à cette date |
| Abandonner | `x` | L'entrée prend le mot-clé fini d'abandon de son fichier : le premier mot-clé fini autre que DONE dans `org-todo-keywords` (CANCELLED, CANCELED, ANNULÉ...). Sans ce mot-clé, le bouton s'appelle Archiver et archive l'entrée |
| Garder | `RET` | Rien ne change |

Après la dernière carte, le toast dit « Journée close » et le jour est
noté clos dans le fichier d'état. Un jour clos non accompli a une lune
sous sa date. Une journée accomplie garde son étoile. `Échap` arrête le
rituel.

### Grand ménage

`M` (`M-x tadidy-sweep`) ouvre le panneau « Grand ménage » : le nombre
d'entrées en retard, et les boutons « Tout à aujourd'hui » et « Tout à
demain ». Tous les changements forment une seule étape d'annulation :
un seul toast, et « Annuler » (ou `C-/`) les remet tous.

### Météo du jour

Sous la date en haut, une petite icône donne la météo de la charge du
jour, avec les images et les seuils de la vue du mois : soleil (moins de la moitié
des heures libres), nuage, orage (plus que les heures libres). Le
pointeur dessus donne la charge dans la zone d'écho, par exemple
« Charge : 6 h 30 sur 8 h libres ». Tadidy la calcule à la
construction du jour, jamais à chaque image.

### Rappel

Tant qu'une fenêtre montre le jeu, une minuterie tourne à chaque
minute. `tadidy-reminder-minutes` (10) avant une entrée à heure non
faite, un toast dit « Dans 10 min : TITRE » avec le bouton « Y aller » :
la caméra et le personnage vont à l'objet. L'objet joue sa réaction,
comme quand le personnage est proche. Un seul rappel par entrée et par
jour. Avec nil, aucun rappel.

## Le chrono Org

Tadidy utilise le chrono d'Org pour compter votre temps sur une
entrée. Tadidy ne lance jamais le chrono tout seul. Dans un monde ou
un atelier, la barre du temps montre les touches Org à taper, en
touches de clavier dessinées. Le jeu vous invite, et vous apprenez les
touches Org.

Tadidy ne garde aucune copie du chrono : l'état est celui d'Org. Le
chrono de la ligne de mode d'Emacs est le même chrono. Les commandes
utilisent les vraies fonctions d'Org : `org-clock-in`,
`org-clock-out`, `org-clock-cancel` et `org-clock-goto`.

### Pointer l'entrée et la sortie

| Touche Org | Touche de l'agenda | Commande | Action |
|---|---|---|---|
| `C-c C-x C-i` | `I` | `tadidy-clock-in` | Pointer l'entrée : sur l'entrée ou l'objet courant |
| `C-c C-x C-o` | `O` | `tadidy-clock-out` | Pointer la sortie |
| `C-c C-x C-j` | `J` | `tadidy-clock-goto` | Aller au chrono |

Tadidy lit vos propres touches de ces commandes Org. Voir
[Touches Org dans Tadidy](#touches-org-dans-tadidy).

La cible du pointage d'entrée :

- Sur la route : l'entrée sélectionnée, sinon l'entrée près du
  personnage. Sans entrée, le toast dit « Approchez une entrée pour
  pointer ».
- Dans un monde ou un atelier : l'objet ou l'étage près du personnage.
  Une case à cocher donne l'entrée de son atelier. Sans objet proche,
  la cible dans un monde est l'objet le plus proche du personnage : le
  temps va dans le fichier du monde. Dans un atelier, c'est l'entrée
  de l'atelier, sinon l'entrée avec `TADIDY_ROOM` qui a ouvert le lieu.
  Sans rien de cela, le toast dit
  « Approchez un objet pour pointer ».

Les toasts :

- Pointer l'entrée : « Chrono lancé : TITRE », avec le bouton
  « Annuler » (touche Org `C-c C-x C-q`). Le bouton lance
  `org-clock-cancel` : la ligne CLOCK disparaît, et le toast dit
  « Chrono annulé ».
- Pointer la sortie : « 42 min sur TITRE » ou « 1 h 05 sur TITRE » (le
  temps de la séance), avec le bouton « Reprendre ». Le bouton pointe
  de nouveau l'entrée sur le même titre.
- Sans chrono en cours, pointer la sortie ou aller au chrono donne le
  toast « Aucun chrono en cours ».

Pour aller au chrono, tapez `C-c C-x C-j` ou `J`, ou cliquez sur la
puce du chrono de la [Barre d'outils](#barre-doutils). Tadidy va à la
première de ces cibles :

1. l'objet pointé, dans le lieu courant ;
2. le monde du titre pointé : Tadidy y entre et va à l'objet ;
3. l'entrée pointée, sur la route ;
4. sinon `org-clock-goto`, dans une fenêtre à droite du jeu.

Sur la route, l'entrée pointée a un petit badge lanterne en haut à
droite.

Quand vous sortez d'un lieu pendant que le chrono tourne sur un de ses
titres, le panneau « Le chrono tourne » s'ouvre. La porte de sortie,
`Échap` et un clic sur le fil d'Ariane l'ouvrent. Il donne « 42 min
sur TITRE », la touche `C-c C-x C-o` et « Pointer la sortie, dans Org
aussi ». Il a deux boutons :

- « Pointer la sortie » (`RET`) : Tadidy pointe la sortie, puis sort.
- « Laisser tourner » : Tadidy sort, et le chrono tourne.

`Échap` sur le panneau annule la sortie. `q` ferme la fenêtre sans
rien demander.

### La barre du temps

La barre du temps s'affiche seulement dans un monde et dans un
atelier. Elle est en haut au centre, sous le titre (le fil d'Ariane). Le
titre et la barre du temps sont sous la barre d'outils : ils ne la
touchent jamais.

La première ligne donne l'heure, la séance et le total, par exemple
« 10:42 · Séance 0:18 · Total 12 h 40 » :

- La séance est le temps du chrono en cours quand il tourne sur un
  titre de ce lieu. Sinon, elle vaut 0:00.
- Le total est la somme des lignes CLOCK du fichier du monde, ou du
  sous-arbre de l'entrée de l'atelier, avec la séance en cours. Sous
  1 h, le total s'écrit « 18 min ».

La deuxième ligne donne des touches de clavier dessinées et un
libellé :

| Chrono | Touches | Libellé |
|---|---|---|
| Aucun chrono | Les touches d'`org-clock-in` | « Pointer l'entrée » |
| Le chrono tourne dans ce lieu | Les touches d'`org-clock-out` | « Pointer la sortie » |
| Le chrono tourne dans un autre lieu | Les touches d'`org-clock-in` | « Pointer ici », et dessous « Chrono : TITRE ailleurs » |

Les touches dessinées montrent vos touches : `C-c C-x C-i` par défaut.
Un clic sur les touches ou sur le libellé lance la commande. Dans le
thème clair, les touches sont claires avec un texte sombre. Dans le
thème sombre, elles sont sombres avec un texte clair.

Un arc de soleil est à droite de la première ligne. Quand le chrono
tourne dans ce lieu, le soleil va de gauche à droite pendant l'`Effort`
du titre pointé (1 h sans `Effort`). Après l'`Effort`, le soleil
devient orange.

La barre change toutes les 30 secondes, seulement quand le jeu a le
focus.

Sans chrono dans le lieu, la lumière est faible. Un voile sombre
couvre la scène du monde ou de l'atelier, et aucune nouvelle poussière
ne vient. Le voile est plus clair dans le thème clair et plus sombre
dans le thème sombre. Pointer l'entrée ramène la lumière en 0,6 s.
Pointer la sortie rend le lieu sombre de nouveau.

### Le héraut

Une entrée dont la propriété `TADIDY_ROOM` ouvre un monde a un héraut
à côté d'elle, à la place de la porte. Un monde est un fichier avec
`#+TADIDY_ROOM: world`, ou un fichier de la liste `:worlds` (voir
[Les mondes](#les-mondes)). Le héraut est un personnage qui tient un
parchemin.

- On entre comme par une porte : `↑` près de lui, `RET`, et
  « Entrer » dans sa bulle, son popover et son menu. Voir
  [Entrer et sortir](#entrer-et-sortir).
- Le héraut lève son parchemin quand le personnage s'approche.
- Sa bulle donne « 5/7 complets · Total 1 h 50 · TITRE » (progression,
  temps total du chrono, titre du monde). Le titre vient en dernier :
  un titre long est coupé, les nombres restent. Voir [Le monde
  grandit](#le-monde-grandit).
- Quand le chrono tourne sur un titre de ce monde, le héraut a une
  lanterne allumée à la ceinture.

## Salles secrètes

Une salle est une vue de vos fichiers Org sous la route : jamais une
base à part. Org reste la seule source de données. Chaque verbe d'une
salle lance la vraie commande Org, avec le même toast et la même
annulation que sur la route.

Pour voir les salles sans rien régler, lancez
`make showcase-hidden-room`. Le film copie l'agenda de démonstration et
les salles de démonstration (`demo/rooms/` : deux palais de mémoire,
un quartier de projet, un grenier secret et un monde) dans un dossier
temporaire.
Le personnage marche jusqu'à chaque entrée et utilise les vraies
commandes : la plaque, le souterrain et sa fissure cachée, le palais
(la bulle d'un objet, un glisser vers un socle, la promenade `P`), le
quartier (une maison glissée vers `DONE`, la nuit et le jour avec `T`),
l'atelier de « Repeindre le salon » (`t` sur une sous-tâche) et la
grotte de l'entrée secrète « Coffre aux souvenirs ». `Espace` met le
film en pause, `←` et `→` passent d'une étape à l'autre, `Échap`
l'arrête. Le film ne change que la copie : votre dossier des salles,
votre fichier d'état et `org-agenda-files` ne changent pas.
`make shots-hidden-room` écrit une capture de chaque étape dans
`out/salles/`.

| | |
|---|---|
| ![Le souterrain : un couloir d'arches de briques, des lampes, des canalisations et l'eau, avec une porte par salle](docs/souterrain.png) | ![L'atelier d'une entrée : une tour avec un étage par sous-tâche, allumé quand la sous-tâche est faite, et un établi avec les cases à cocher](docs/atelier.png) |
| ![Le palais de mémoire : une Cuisine en décor Faïence et une nouvelle Chambre en décor Sauge, avec leurs meubles, une pièce par titre de niveau 1](docs/palais.png) | ![Le quartier de projet la nuit : une maison par entrée TODO, groupées par mot-clé le long d'une rue aux réverbères allumés](docs/quartier.png) |
| ![La grotte d'une salle secrète : roche violette, cristaux turquoise et lucioles](docs/grotte.png) | |

### Créer une salle

Trois chemins mènent à une salle, sans écrire de propriété à la
main :

- `n` › Projet, Article, Présentation, Palais ou Quartier : le panneau
  « Créer » fait un monde, un palais ou un quartier. Voir
  [Créer](#créer). Sur la route, le bouton droit sur un jour donne les
  mêmes tuiles.
- Dans le souterrain, la porte « Nouvelle salle… », ou `c`, ouvre le
  panneau « Créer » sur la tuile Palais.
- Bouton droit sur une entrée : la tuile « Salle » ouvre le panneau
  « Salle de l'entrée ».

Pour aller dans le souterrain, bouton droit sur le sol de la route
(aussi dans la vue semaine), puis cliquez sur la tuile « Souterrain ».
Le personnage descend par la plaque de son jour, avec la même scène
que `↓` sur la plaque.

Dans le panneau « Créer », l'interrupteur « Salle secrète » fait une
fissure cachée dans le mur du souterrain. « Créer » fait le fichier
dans `tadidy-rooms-directory` avec `#+TITLE:`, `#+TADIDY_ROOM: palace`,
`district` ou `world`, et `#+TADIDY_SECRET: t` pour une salle secrète.
Un monde a aussi `#+TADIDY_KIND: project`, `article` ou
`presentation`.

Chaque section d'un nouveau monde a son dessin (`TADIDY_ASSET`) et se
pose sur le sol, à 250 unités de la précédente, de gauche à droite. Un
titre d'un modèle garde le dessin de son modèle. Les autres titres
prennent à tour de rôle les dessins du sol : Socle, Fauteuil,
Lampadaire, Bibliothèque, Coffre, Arbre, Banc, Fontaine.

| Tuile | Modèle | Titres |
|---|---|---|
| Toutes | Libre (par défaut) | Les titres du champ, ou aucun titre |
| Projet | Trois étapes | TODO Définir le but, TODO Première étape, TODO Livrer |
| Article | Classique | Accroche, Problème, Idée, Preuve, Exemple, Appel à l'action |
| Présentation | SCQA | Situation, Complication, Question, Réponse |
| Article, Présentation | Récit | Avant, Déclencheur, Épreuve, Changement, Après |

Voir [Les mondes](#les-mondes). Sur la route, « Créer » fait aussi une
entrée sur le jour : à l'heure du clic droit, sinon à l'heure du
personnage (sans heure dans le ciel ou dans la vue semaine). Dans le
souterrain, la salle ne reçoit pas d'entrée. Son titre est
le nom de la salle, et sa propriété `TADIDY_ROOM` ouvre la salle.
« Annuler » du toast retire l'entrée ; le fichier reste. Puis le
personnage entre tout de suite dans la nouvelle salle. La fissure d'une salle secrète
créée ainsi est déjà trouvée.

Le panneau « Salle de l'entrée » a une sorte en tuiles :

| Sorte | Ce que « Créer » écrit |
|---|---|
| Atelier | Le premier sous-titre `TODO`, avec `org-insert-subheading`. Le champ « Première sous-tâche » est obligatoire pour une entrée sans sous-titre ni case. Une entrée qui en a déjà ouvre son atelier. |
| Palais de mémoire, Quartier de projet | Le fichier de la salle, au nom du champ « Nom » (le titre de l'entrée au départ), et la propriété `TADIDY_ROOM` avec le nom du fichier seul, par exemple `appeler-rado.org`. Tadidy le cherche dans `tadidy-rooms-directory`. Si le fichier existe déjà, une erreur sous le champ dit de choisir « Salle existante ». |
| Salle existante | La propriété `TADIDY_ROOM` de la salle choisie dans la liste. Cette sorte apparaît quand `tadidy-rooms-directory` a des fichiers. |

L'interrupteur « Passage secret » écrit `TADIDY_SECRET: t`, ou retire la
propriété : une trappe cachée près de l'entrée, révélée quand vous
passez près d'elle. Pour une entrée avec une salle, « Retirer la
salle » retire `TADIDY_ROOM` : le fichier reste.

Les changements de l'entrée font une seule étape d'annulation, avec le
toast « Salle ajoutée : Nom » ou « Atelier ajouté : Titre ». Puis le
personnage entre tout de suite dans la salle ou l'atelier. Un passage
secret créé ainsi est déjà trouvé. L'annulation ne supprime pas un
fichier de salle créé : supprimez-le vous-même si vous n'en voulez
plus.

### Entrer et sortir

| Où | Touche | Mène à |
|---|---|---|
| La plaque d'égout de chaque jour, au sol après l'enclos des habitudes | `↓` | Le souterrain |
| Une entrée avec des sous-titres ou des cases à cocher | `↓` près d'elle | Son atelier |
| Une entrée avec la propriété `TADIDY_ROOM` (une porte à côté, ou un héraut pour un monde) | `↑` près d'elle | Sa salle : un palais de mémoire, un quartier de projet ou un monde |
| Une porte du souterrain | `↑` | Sa salle |
| La sortie d'une salle | `↑` | Le lieu d'avant |
| Partout dans une salle | `Échap` | Le lieu d'avant |

« Entrer » est aussi dans la bulle de l'objet près du personnage,
dans son popover et dans son menu (clic droit). `RET` sur une porte,
sur un héraut ou sur la sortie l'utilise. Une entrée avec des
sous-titres ou des cases à cocher montre un petit signe à son coin
haut gauche sous le pointeur. Une entrée qui ouvre un monde a un
héraut à la place de la porte : voir [Le héraut](#le-héraut).

Le passage est une petite scène. Le personnage court jusqu'au centre
de la plaque, la plaque s'ouvre, et le personnage descend son échelle :
le bord et le sol devant le trou le cachent. Un iris se ferme sur la
plaque, le lieu change pendant le noir, l'iris s'ouvre sur la sortie
du nouveau lieu, et le personnage descend l'échelle de la sortie. La
trappe d'un passage secret fait de même. Devant une porte ou une
entrée, le personnage court jusqu'à elle et s'efface dans
l'embrasure. La sortie fait le chemin inverse : près de la sortie, le
personnage monte son échelle vers la lumière. La sortie d'un palais
est une porte à deux battants : le personnage arrive devant elle, sort
par elle, et l'iris se ferme sur la porte, sans échelle. Sur la route, il
remonte l'échelle de la plaque, puis la plaque se referme. Le
personnage et la caméra retrouvent leur place sur la route. Pendant
la scène, les touches du jeu ne bougent pas le personnage. Il faut un rary avec
`rary-run-transition` : avec un rary plus ancien, le lieu change tout
de suite.

Dans une salle, le titre en haut est un fil d'Ariane, par exemple
« Jeudi 8 octobre › Migration DB › Bascule ». Un clic sur un titre
remonte jusqu'à ce lieu. Quand le titre est plus large que la fenêtre,
les titres du milieu deviennent « … », puis le dernier est coupé. Le
titre complet s'affiche dans la zone d'écho sous le pointeur.

### Le souterrain

Un couloir au moins 1,5 fois plus large que la vue : une voûte de
briques bleu-gris aux arches régulières sur des piliers, une lampe sur
chaque pilier, dans chaque arche des canalisations basses qui coulent
sur le quai et des grilles dans le quai, un quai de pierre au-dessus
de l'eau qui coule, et des gouttes qui tombent de la voûte. Rien ne
flotte : chaque accessoire est posé au sol, fixé au mur avec un
support visible ou suspendu au plafond. Les portes sont au centre des arches. Le
souterrain est sombre dans les deux thèmes.

Une salle remplit le canevas : le sol et la voûte remplissent la
hauteur de la fenêtre, et la caméra suit le personnage sans sortir de
la salle.

- Chaque fichier Org de `tadidy-rooms-directory` a une porte, avec une
  enseigne au-dessus. Son nom (`#+TITLE`, sinon le nom du fichier)
  s'affiche sous le pointeur.
- La porte d'un monde a le sous-titre « Monde ». Chaque fichier de la
  liste `:worlds` du fichier d'état a aussi une porte, après les portes
  de `tadidy-rooms-directory`. Un fichier présent aux deux endroits a
  une seule porte. Un fichier qui n'existe pas n'a pas de porte. Voir
  [Les mondes](#les-mondes).
- Le menu de la porte d'un monde de la liste (clic droit) a la tuile
  « Retirer ». Le pied du panneau dit « Retirer : le fichier reste à sa
  place ». Il retire le chemin de la liste `:worlds`, avec le toast
  « Monde retiré : TITRE ».
- La porte « Nouvelle salle… », ou `c`, ouvre le panneau « Créer »
  sur la tuile Palais : voir [Créer une salle](#créer-une-salle).
  Tadidy crée le dossier s'il n'existe pas.
- `n`, ou clic droit sur le fond puis « Créer » : le panneau
  « Créer ». Voir [Créer](#créer).
- Clic droit sur le fond, puis « Importer » : le panneau « Créer » sur
  la tuile Importer. Choisissez le fichier dans le champ « Fichier ».
  Tadidy met son chemin dans la liste `:worlds`, et le personnage
  entre dans le monde.
- Clic droit sur le fond, puis « Quêtes » : le tableau des quêtes.
  Voir [Le tableau des quêtes](#le-tableau-des-quêtes).

### L'atelier d'une entrée

Une pièce de bois chaud : des planches, des poutres, une fenêtre avec
un rayon de lumière et de la poussière dedans.

- Une tour se dresse au centre. Chaque sous-titre direct de l'entrée
  est un étage, de bas en haut dans l'ordre du fichier. Une sous-tâche
  faite a un étage éclairé. Quand tout est fait, la tour reçoit son
  toit. Une échelle et une plateforme mènent à chaque étage : montez
  avec `↑`.
- Les cases à cocher `- [ ]` du corps de l'entrée sont de petits
  objets posés sur le plateau de l'établi, à droite, deux par établi,
  rangées : un établi de plus vient pour chaque paire de cases. Sautez
  sur l'établi pour vous en approcher.
- Chaque étage et chaque case est un objet complet : popover, bulle,
  `t`, `RET`, `Suppr`, annulation.

| Touche ou geste | Sur un étage | Sur une case | Commande Org |
|---|---|---|---|
| `t` | Fait, avec des confettis | Cocher ou décocher | `org-todo`, `org-toggle-checkbox` |
| `RET` | La fiche de la sous-tâche | Une petite fiche : texte, cocher, supprimer | |
| `Suppr` | Supprimer le sous-arbre | Supprimer l'élément de la liste | `org-cut-subtree` |
| `c` | Nouvelle sous-tâche à la fin des sous-titres | | `org-insert-subheading` |
| Glisser un étage au-dessus ou au-dessous d'un autre | Déplacer la sous-tâche | | `org-move-subtree-up`, `org-move-subtree-down` |
| `C-/` | Annuler | Annuler | |

Un sous-titre qui a lui-même des sous-titres ou des cases ouvre aussi
son atelier : `↓` près de son étage.

La barre du temps du chrono Org s'affiche aussi dans un atelier, et
l'atelier reste sombre jusqu'au pointage d'entrée. Voir
[La barre du temps](#la-barre-du-temps).

### Le palais de mémoire

Une salle de sorte `palace` (`#+TADIDY_ROOM: palace`, ou un fichier de
`tadidy-rooms-directory` sans sorte). Chaque pièce a son décor (voir
[Décor des pièces du palais](#décor-des-pièces-du-palais)). Par
défaut, c'est une pièce de maison : un mur uni, un plafond avec une
moulure fine, une plinthe et un parquet de chêne, plus sombre que le
mur. La couleur du mur change d'une pièce à l'autre : lin, sauge,
brume, puis de nouveau lin. Une ombre douce tombe sous le plafond, au
pied des murs et le long des cloisons, et chaque objet a une ombre
douce : les meubles se détachent du mur. Une poussière dorée flotte
dans la lumière.

- Chaque titre de niveau 1 est une pièce. Les pièces sont côte à côte,
  dans l'ordre du fichier, avec une cloison et un passage entre deux
  pièces. Une pièce sans objet reste visible, vide. Un nouveau palais (`n` ›
  Palais) a déjà sa première pièce : la pièce « Entrée » de son
  modèle, avec ses objets (voir [Modèles de pièce](#modèles-de-pièce)).
  L'enseigne sur son mur, au-dessus des fenêtres, donne son titre sous
  le pointeur, et « Pièce · 7 objets · 2 souvenirs » (ses objets et ses
  souvenirs).
- Chaque titre de niveau 2 est un objet de sa pièce. Il n'y a qu'une
  sorte d'objet : une image posée dans la pièce. Son dessin est un
  dessin de Tadidy (`TADIDY_ASSET`) ou une image personnelle
  (`TADIDY_IMAGE`) ; sinon il suit les règles de la route (les
  étiquettes, les mots du titre). Une image personnelle a un cadre
  doré derrière elle. Le popover donne son titre et son souvenir, avec
  son numéro quand il a un souvenir (voir
  [Souvenirs sur les repères](#souvenirs-sur-les-repères)).
- Les propriétés `TADIDY_X` et `TADIDY_Y` gardent la place d'un objet :
  le x de son centre depuis la gauche de sa pièce, et le y de son bas
  (0 est le sol, -80 le haut d'un socle). Un objet sans elles se pose
  sur le sol, à la prochaine place libre de sa pièce (une place tous
  les 200 unités). Tadidy les écrit au premier déplacement de l'objet
  seulement : lire le palais n'écrit rien.
- Le dessin donne la place de l'objet. Chaque dessin du catalogue a sa
  place (voir [Le catalogue](#le-catalogue)) :
  - `floor` : au sol, toujours (un lit, un canapé, un socle, un arbre).
    `TADIDY_Y` vaut 0, même après un glisser ;
  - `wall` : au mur, à la hauteur du dépôt, sans clou ni chaîne (une
    fenêtre, un placard mural, la pastille) ;
  - `ceiling` : pendu au plafond par une chaîne dorée, à la hauteur du
    dépôt (la lanterne) ;
  - `free` : une image personnelle et les petits objets (un vase, une
    lampe, une bouilloire). Tadidy choisit son accroche quand il
    dessine la pièce, d'après `TADIDY_Y` seulement :
    - le bas de l'objet est à moins de 40 unités au-dessus du sol ou
      d'une surface : il se pose dessus, et `TADIDY_Y` reçoit la
      hauteur de cette surface ;
    - sinon, le haut de l'objet est à moins de 160 unités du plafond :
      il pend du plafond par une chaîne dorée ;
    - sinon, il est accroché au mur comme un tableau : un clou et un
      fil en V.
- Le dessus de certains dessins est une surface : le lit (55 unités),
  la table de chevet, la commode, la table basse, la bibliothèque, la
  cheminée, les meubles de cuisine, la table, le bureau, le socle (80
  unités) et d'autres. La surface a la largeur de l'objet. Un objet
  `free` lâché juste au-dessus se pose dessus, et le personnage y
  marche et y saute. Un objet `floor` ne monte jamais sur une surface.
- Un ancien fichier avec la propriété `TADIDY_FURNITURE: t` reste bon :
  Tadidy ne lit plus cette propriété, et l'objet est un objet normal.
  Les décors ne posent ni socle ni lampe.
- La propriété `TADIDY_WIDTH` du titre d'une pièce donne sa largeur,
  en unités du monde. La pièce est au moins assez large pour trois
  places et pour son objet le plus à droite, plus 100 unités :
  `TADIDY_WIDTH` l'élargit, jamais ne la rétrécit. Les pièces
  suivantes, la caméra, le fil rouge et la mini-carte suivent.
- Le panneau d'objet a deux colonnes. À gauche : Titre (obligatoire)
  et Note (facultative : la première ligne du corps, sous le titre dans
  le popover). À droite : Dessin, Taille (`TADIDY_SCALE`) et le bouton
  « Gérer mes images… ». Le Dessin propose les dessins de la catégorie
  de la barre de tuiles (voir [Le catalogue](#le-catalogue), dans
  `TADIDY_ASSET`), les images de votre bibliothèque, « Image personnelle… » (avec l'interrupteur « Garder
  l'image dans ma bibliothèque », dans `TADIDY_IMAGE`) et « Par
  défaut ». Créer écrit tout en une seule étape d'annulation.
- Le menu d'un objet (clic droit) a la tuile « Modifier » : le même
  panneau, avec les valeurs de l'objet et le bouton Enregistrer. Il a
  aussi les puces Taille, comme le menu d'une entrée sur la route.
- Déposez un fichier image (SVG ou PNG) depuis le gestionnaire de
  fichiers sur une pièce : un objet apparaît sous le pointeur. Son
  titre est le nom du fichier, son image une copie dans votre
  bibliothèque.

| Touche ou geste | Action | Commande Org |
|---|---|---|
| Glisser un objet dans sa pièce | Le déplacer : la place de son dessin donne son accroche (sol, mur, plafond, ou une surface juste au-dessous) | `org-set-property` |
| Glisser un objet dans une autre pièce | Le déplacer, et déplacer son sous-arbre sous le titre de cette pièce. Une seule étape d'annulation | `org-cut-subtree`, `org-paste-subtree` |
| `r`, ou clic droit sur le fond puis « Réviser » | La révision : voir [Réviser le palais](#réviser-le-palais) | `org-schedule` |
| `P`, ou clic droit sur le fond puis « Promenade » | La promenade libre : la caméra parcourt les pièces, s'arrête 1,5 s sur chaque repère (un objet avec souvenir) dans l'ordre du chemin et montre son popover, avec son souvenir. Tout est visible, rien n'est écrit. Une touche l'arrête | |
| `c` | Nouvel objet à la place du personnage, dans sa pièce : le panneau d'objet | `org-insert-subheading` |
| Double clic sur le fond, ou clic droit sur le fond puis « Objet » | Nouvel objet à ce point, avec la même règle d'accroche | `org-insert-subheading` |
| Clic droit sur un objet, « Modifier » | Le panneau d'objet : titre, note, dessin et taille | `org-edit-headline`, `org-set-property` |
| Déposer un fichier image sur une pièce | Nouvel objet sous le pointeur, avec cette image | `org-insert-subheading` |
| Clic droit sur le fond, « Pièce » | Le panneau « Nouvelle pièce » : un modèle de pièce et un titre. La pièce neuve va à la fin du fichier | `org-insert-heading` |
| Clic droit sur le fond, « Modèle » | Enregistrer la pièce sous le pointeur (sinon celle du personnage) comme modèle de pièce, sans ses souvenirs | |
| `RET`, ou double clic sur un objet | Le panneau « Souvenir » de l'objet (voir plus bas) | `org-insert-subheading` |
| `t`, `Suppr`, `C-/` | Fait, supprimer, annuler, comme sur la route | `org-todo`, `org-cut-subtree` |

Sautez sur un lit, une table ou un socle pour vous approcher de son
objet.

### Le catalogue

Les dessins du palais sont rangés par catégorie : Chambre, Salon,
Cuisine, Salle de bain, Bureau, Jardin, Entrée et Palais (les objets du
palais : socle, lampadaire, buste, vase, plante, livres, horloge, clé,
coffre, globe, tableau, bougeoir, miroir, lanterne, pastille, cristal,
rocher, colonne). Chaque dessin a son libellé, sa place (`floor`, `wall`,
`ceiling` ou `free`) et la hauteur de son dessus quand c'est une
surface. Le pointeur sur une tuile donne son libellé et sa place :
« Lit : clic, puis clic dans la pièce pour le poser · au sol ».

### Modèles de pièce

Un modèle de pièce est un fichier Org au format d'un palais, avec une
seule pièce (un titre de niveau 1) et ses objets. Son en-tête a
`#+TITLE` (le libellé de sa tuile) et `#+TADIDY_ICON` (le dessin de sa
tuile). La pièce a `TADIDY_DECOR`, `TADIDY_WIDTH` et `TADIDY_TEMPLATE`
(le nom du fichier sans `.org`).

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

- Tadidy livre 8 modèles dans `templates/` : `chambre`, `salon`,
  `cuisine`, `salle-de-bain`, `bureau`, `jardin`, `entree` et `vide`
  (une pièce vide). Chacun a 7 ou 8 objets (des meubles et des petits
  objets), de gauche à droite, et aucun souvenir.
- Vos modèles sont dans `tadidy-room-templates-directory`
  (`~/.emacs.d/tadidy/templates/` par défaut). Un fichier à vous de
  même nom remplace le modèle de Tadidy.
- La tuile « Pièce » du menu montre une tuile par modèle, puis le champ Titre.
  Le titre est celui du modèle, avec « 2 », « 3 »… quand le palais a
  déjà une pièce de ce titre. Il suit la tuile tant que vous ne le
  changez pas. « Créer » copie la pièce du modèle à la fin du palais,
  avec votre titre, en une étape d'annulation : toast « Pièce créée :
  Chambre ». Puis le personnage va à la nouvelle pièce. Ses objets se
  déplacent, se suppriment et se modifient comme les autres.
- La tuile « Modèle » du menu écrit la pièce dans
  `tadidy-room-templates-directory`, dans un fichier au titre de la
  pièce en minuscules avec des tirets. Les souvenirs (les titres de
  niveau 3 ou plus) ne vont pas dans le modèle. Si le fichier existe,
  un panneau demande d'abord. Toast « Modèle enregistré : Salon ». Le
  modèle apparaît aussitôt dans le panneau « Nouvelle pièce ».

### Construire le palais, numéros et fil rouge

Le chemin passe par les repères : les objets avec souvenir. Leur ordre
est l'ordre du fichier : les pièces dans l'ordre, puis les objets de
chaque pièce dans l'ordre. Le numéro d'un repère est son rang parmi
les repères de tout le palais, de 1 à n. Un objet sans souvenir n'a ni
numéro ni place sur le fil rouge, et la révision et la promenade le
sautent. Un petit rond rouge montre le numéro près du coin haut gauche
de l'objet. Le fil rouge est un trait pointillé, avec une pointe, d'un
repère au suivant, à travers les pièces. Il passe aussi sur la photo
d'une pièce.

Le mode Construire pose les objets sans panneau. Une barre de tuiles
apparaît en bas de l'écran : la tuile de la catégorie (son nom est
au-dessus, et un chevron dans son coin dit qu'elle ouvre un menu), les dessins de la catégorie, « Importer une image… »,
puis, après un espace, « Fond de la pièce… ». Le pointeur sur une
tuile donne son nom dans la zone d'écho.

- Un clic sur la tuile de la catégorie ouvre le menu des catégories :
  les catégories du catalogue et « Mes images » (les images de votre
  bibliothèque). Le choix reste pour la session. Dans une pièce faite
  d'un modèle, la barre commence par la catégorie du modèle ; sinon par
  « Palais ».
- Une pastille est un disque plat avec un anneau, lisible sur une photo
  claire ou sombre (`TADIDY_ASSET: palace-pin`). C'est un dessin du
  mur : elle reste où vous la posez, sans clou ni chaîne.
- Un objet posé va dans sa pièce, après le dernier objet de la pièce
  qui est à sa gauche. Toast « Objet posé : Vase ».
- « Importer une image… » demande un fichier image (SVG ou PNG), en
  garde une copie dans votre bibliothèque, ajoute sa tuile à la barre
  et arme le tampon avec elle. Le clic suivant dans une pièce la pose
  comme objet (`TADIDY_IMAGE`).
- « Fond de la pièce… » met une image sur tout le mur de la pièce du
  personnage : il demande un fichier image (SVG, PNG, et JPEG quand
  ImageMagick ou GraphicsMagick est installé), en garde une copie dans
  votre bibliothèque et donne à la pièce le décor `image` (voir
  ci-dessous). Sur une pièce qui a déjà un fond, il ouvre le panneau
  « Fond de la pièce » : « Retirer le fond » rend le décor de base,
  « Changer l'image… » demande une autre image.
- En mode Construire, chaque pièce a une poignée sur son mur de droite
  (une barre verticale avec une double flèche). La glisser change la
  largeur de la pièce ; le relâcher écrit `TADIDY_WIDTH` en une étape
  d'annulation, avec le toast « Pièce agrandie : Salon ». La pièce ne
  devient pas plus étroite que son objet le plus à droite plus 100
  unités ; à cette largeur, `TADIDY_WIDTH` disparaît. La poignée de la
  dernière pièce est sur le mur du fond.
- « Fil rouge » montre ou cache le fil et les numéros.
  Tadidy garde sa valeur (affiché par défaut). En mode Construire, les
  numéros sont toujours visibles.

| Touche ou geste | Action | Commande Org |
|---|---|---|
| `E`, ou clic droit sur le fond puis « Construire » (« Terminer » dans le mode), ou le bouton Construire de la barre en haut à droite | Mode Construire : marche, arrêt | |
| Clic sur une tuile | La tuile est en surbrillance : le tampon est armé. Un nouveau clic sur la même tuile le désarme | |
| Clic sur la tuile de la catégorie | Le menu des catégories : choisir les dessins de la barre | |
| Clic dans une pièce, tampon armé | Nouvel objet à ce point, sans panneau : son titre et son dessin sont ceux de la tuile, sa place celle du dessin. Le tampon reste armé. Toast « Objet posé : Vase », une étape d'annulation | `org-insert-heading`, `org-set-property` |
| Clic sur « Importer une image… » | Lire un fichier image, le copier dans la bibliothèque et armer sa tuile | |
| Clic sur « Fond de la pièce… » | Mettre une image sur tout le mur de la pièce, ou la retirer | `org-set-property` |
| Glisser la poignée d'une pièce | Changer sa largeur, écrite au relâcher (`TADIDY_WIDTH`) | `org-set-property` |
| Clic droit sur le fond, « Agrandir » | La pièce sous le pointeur (sinon celle du personnage) gagne une largeur d'écran | `org-set-property` |
| Glisser un objet | Le déplacer, comme hors du mode | `org-set-property` |
| `Suppr` sur l'objet sélectionné | Le supprimer avec son sous-arbre (son souvenir aussi), une étape d'annulation | `org-cut-subtree` |
| `Échap`, ou clic droit | Désarmer le tampon ; `Échap` sans tampon quitte le mode Construire (pas le palais) | |
| Clic droit sur le fond, « Ordre » (mode Construire) | Chaque clic sur un objet (avec ou sans souvenir) lui donne le numéro suivant, montré à mesure. `RET` ou `Échap` écrit l'ordre en une étape d'annulation : dans chaque pièce, les objets cliqués d'abord, dans l'ordre des clics, puis les autres dans leur ordre. Un objet ne change pas de pièce | `org-move-subtree-up`, `org-move-subtree-down` |
| `F`, ou clic droit sur le fond puis « Fil rouge » (« Cacher le fil » quand il est affiché), ou le bouton Fil rouge | Montrer ou cacher le fil rouge et les numéros | |

Hors du mode Construire, le double clic et la tuile « Objet » gardent le
panneau d'objet. `M-↑` et `M-↓` changent aussi l'ordre d'un objet.

### Souvenirs sur les repères

Un souvenir est le premier sous-titre (niveau 3) d'un objet : son
titre est ce que vous voulez retenir. Sa propriété `TADIDY_IMAGE` est
son image (facultative), la première ligne de son corps est sa note
(facultative). Les autres sous-titres de l'objet ne comptent pas. Un
objet avec souvenir est un repère : une étape du chemin.

```org
** Canapé                        <- objet, un repère avec son souvenir
*** Acheter du lait              <- souvenir
:PROPERTIES:
:TADIDY_IMAGE: ~/images/vache.png
:END:
Au rayon frais, à gauche.
```

- L'image d'un souvenir est sur une petite carte avec une punaise
  rouge, posée sur le haut de son repère : 60 % de la largeur du
  repère, 48 unités au moins.
- Le numéro d'un repère a un point plein après les chiffres.
- Le popover d'un repère donne « 3 · Canapé », puis le souvenir et sa
  note. Un objet sans souvenir donne son titre et « Aucun souvenir ·
  double clic pour en déposer un ».
- Un objet n'ouvre pas d'atelier : ses sous-titres sont son souvenir.

| Touche ou geste | Action | Commande Org |
|---|---|---|
| Double clic sur un objet, `RET` sur lui, ou clic droit puis « Souvenir » | Le panneau « Souvenir » : « Ce que je retiens » (le titre, obligatoire), « Note », et les tuiles « Image » (les images de votre bibliothèque, « Image personnelle… », « Aucune »). « Enregistrer » (`RET`) écrit le souvenir en une étape d'annulation. « Retirer le souvenir » supprime son sous-arbre | `org-insert-subheading`, `org-set-property` |
| Déposer un fichier image sur un objet | L'image de son souvenir (une copie dans votre bibliothèque). Un objet sans souvenir en reçoit un, avec le nom du fichier comme titre | `org-set-property` |
| Clic droit sur le fond, « Remplir » | Un panneau avec un champ de recherche : choisissez une entrée Org de vos fichiers d'agenda (« Fichier › Parent › Titre »). Ses sous-titres directs, sinon les éléments de sa première liste, deviennent les souvenirs des objets, dans l'ordre du fichier, avec ou sans souvenir. Un souvenir présent est remplacé. Plus d'éléments que d'objets : le toast donne « 12 éléments, 9 objets : 3 non placés ». Moins : les objets suivants gardent leur souvenir. Une étape d'annulation | `org-insert-subheading` |
| Clic droit sur le fond, « Vider » | Retirer tous les souvenirs (tous les sous-titres des objets). Les objets restent. Une étape d'annulation. La tuile est grise quand le palais n'a pas de souvenir | `org-cut-subtree` |

Le clic simple sur un objet y amène le personnage, et le glisser
déplace l'objet : le panneau « Souvenir » est sur le double clic.

### Réviser le palais

La révision refait le chemin, souvenir caché. La caméra va de repère en
repère dans l'ordre du chemin : un objet sans souvenir n'est pas une
étape. Sur
chaque repère, une carte retournée (un « ? » discret) cache le
souvenir, image comprise. La bulle donne « 3 · Canapé » et « Que
retenez-vous ici ? ». Cherchez le souvenir, puis montrez-le : la carte
montre son image, et un petit panneau sur la carte donne le souvenir et
deux boutons, « À revoir » et « Je savais ».

À la fin, le panneau « Révision terminée » donne « 7 sur 9 retrouvés »,
les souvenirs « À revoir » (5 au plus, puis « et 2 autres ») et la date
de la prochaine révision. « Recommencer » relance une révision.
« Fermer » montre le toast « Prochaine révision : lundi 14 décembre »
avec son bouton Annuler.

Tadidy écrit la prochaine révision dans l'entrée du palais sur
l'agenda : l'entrée dont la propriété `TADIDY_ROOM` désigne le fichier
du palais. C'est l'entrée par laquelle le personnage est entré, sinon
la première de ces entrées dans vos fichiers d'agenda. Sans entrée,
Tadidy la crée comme le panneau « Créer » sur la route : le titre du palais,
`TADIDY_ROOM`, à la date de la prochaine révision.

- La propriété `TADIDY_STEP` est le palier de l'entrée (0 par défaut).
  Les intervalles sont de 1, 3, 7, 14, 30 et 60 jours, pour les paliers
  0 à 5.
- Tout « Je savais » : palier + 1 (5 au plus). Au moins un « À
  revoir » : palier - 1 (0 au moins).
- `SCHEDULED` reçoit aujourd'hui + l'intervalle du nouveau palier, à
  l'heure d'avant si l'entrée en avait une. Une étape d'annulation.
- Une révision arrêtée (`Échap`) et la promenade libre n'écrivent rien.

```org
* Ma maison
SCHEDULED: <2026-12-14 lun.>
:PROPERTIES:
:TADIDY_ROOM: maison.org
:TADIDY_STEP: 2
:END:
```

Sur la route, l'entrée d'un palais est sa porte : une petite façade de
palais à la place du coffre, sans petite porte à côté. Une entrée avec
`TADIDY_IMAGE`, `TADIDY_ASSET` ou une étiquette qui donne un dessin
garde ce dessin. Quand la date `SCHEDULED` est aujourd'hui ou passée,
la porte a la pastille de l'horloge et sa bulle dit « Révision du
palais · 9 souvenirs ».

| Touche ou geste | Action | Commande Org |
|---|---|---|
| `r`, ou clic droit sur le fond puis « Réviser » | Commencer la révision. Sans souvenir : le toast « Aucun souvenir à réviser : déposez-en d'abord » | |
| `Espace`, ou clic sur la carte | Montrer le souvenir caché | |
| `j` ou `→`, ou le bouton « Je savais » (`RET`) | Je savais : repère suivant | |
| `k` ou `←`, ou le bouton « À revoir » | À revoir : repère suivant | |
| `Échap` | Arrêter la révision, sans rien écrire | |
| Fin de la révision | Écrire le palier et la prochaine date, une étape d'annulation | `org-schedule`, `org-set-property` |

### Palais du jour

Le palais du jour aide à retenir le plan de la journée sans regarder
l'agenda. Les tâches du jour se posent sur les objets d'un palais,
dans l'ordre des heures. Puis vous faites le tour du palais.

- Clic droit sur un jour, puis la tuile « Ranger ». Ou, dans le rituel
  du matin, le bouton « Ranger la journée dans le palais » (`p`).
- Au premier usage, le panneau « Palais du jour » montre une tuile pour
  chaque palais du dossier des salles. « Choisir » garde le choix dans
  `~/.emacs.d/tadidy/state.eld`. L'option `tadidy-day-palace` (le
  fichier d'un palais), si elle est réglée, l'emporte. Pour changer de
  choix : clic droit dans un palais, puis la tuile « Du jour ». La
  tuile est grise quand ce palais est déjà le palais du jour, ou quand
  `tadidy-day-palace` est réglée. Sans palais, le toast dit « Créez
  d'abord un palais : clic droit sur un jour, Palais ». `n` ›
  Palais en crée un aussi.
- Les souvenirs sont les entrées du jour dans l'ordre des heures, puis
  les entrées sans heure : « 09:30 Appeler Rado », ou le titre seul. Les
  entrées faites et l'entrée du palais ne comptent pas.
- Le premier objet reçoit la première entrée, et ainsi de suite, comme
  la tuile « Remplir ». Les souvenirs sont des copies : les entrées
  de l'agenda ne changent pas. Une seule étape d'annulation.
- Puis le personnage entre dans le palais et la promenade libre démarre.
  Le toast dit « Journée rangée : 6 tâches sur 9 objets ». Avec plus
  d'entrées que d'objets : « Journée rangée : 9 tâches sur 12 · 3 sans
  objet ».

### Décor des pièces du palais

Le décor d'une pièce est une propriété du titre de niveau 1 de la
pièce. Lire le palais n'écrit rien.

| Propriété | Valeur | Décor |
|---|---|---|
| `TADIDY_DECOR` | `lin`, `sauge`, `brume` | Une pièce de maison au mur uni de cette couleur, avec une plinthe et un parquet de chêne |
| `TADIDY_DECOR` | `faience` | Une pièce de maison avec des carreaux blancs en bas du mur et un sol de carreaux gris |
| `TADIDY_DECOR` | `vide` | Un mur uni de la couleur de `TADIDY_COLOR` (blanc ou gris sombre par défaut) et un sol bas. Pas de plafond, pas d'ombre |
| `TADIDY_DECOR` | `marbre`, `jade`, `rose`, `ardoise` | Une salle de marbre de cette teinte, avec de grandes fenêtres et des lustres |
| `TADIDY_DECOR` | `bibliotheque` | Des boiseries sombres, des étagères pleines de livres, un plancher |
| `TADIDY_DECOR` | `jardin` | Le ciel du jour ou de la nuit, des collines au loin, des arbres, des haies, de l'herbe et des fleurs. L'enseigne est sur un poteau |
| `TADIDY_DECOR` | `grotte` | La roche et les stalactites de la grotte |
| `TADIDY_DECOR` | `image` | L'image de `TADIDY_BACKGROUND` sur le mur, du plafond aux lambris |
| `TADIDY_BACKGROUND` | Un fichier image : PNG, JPEG ou SVG | L'image du décor `image`. Un chemin relatif part du dossier du fichier de la salle |
| `TADIDY_COLOR` | `#rrggbb` ou un nom de couleur d'Emacs | La couleur du mur du décor `vide`. Une couleur illisible donne la couleur par défaut |

- Sans `TADIDY_DECOR`, ou avec une valeur inconnue, la pièce a la
  maison de son rang : `lin`, `sauge`, `brume`, puis de nouveau `lin`.
  Avec `image`, une image absente ou illisible donne aussi cette
  maison, sans erreur.
- L'image couvre le mur et garde ses proportions : ImageMagick (ou
  GraphicsMagick) la recadre au centre. Tadidy garde le recadrage dans
  `tadidy/backgrounds/` de `user-emacs-directory` et ne le refait que
  si l'image ou la taille du mur change.
- La cloison entre deux pièces prend le style de la pièce de gauche.
  Une maison : un mur un peu plus sombre que son mur, avec une porte
  dans un chambranle clair. `vide` : un mur de sa couleur avec le
  contour fin d'une porte. Les autres décors : une arche dans un mur
  de marbre crème.
- Aucun décor ne pose d'objet au sol devant le mur : socles, lampes,
  colonnes, cristaux et rochers sont des objets, à poser en mode
  Construire (catégorie « Palais »).
- Un objet au sol ou sur une surface a une ombre douce sous lui. Un
  objet au mur a une ombre douce derrière lui.
- Les textes du haut et du bas de l'écran ont un contour : ils
  restent lisibles sur un décor clair comme sur un décor sombre.

Pour changer le décor sans écrire dans Org : clic droit sur le fond du
palais, puis la tuile « Décor » (la pièce sous le pointeur), ou clic
droit sur l'enseigne d'une pièce, puis la tuile « Décor ». Le panneau
« Décor de la pièce » montre une vignette pour chaque décor,
« Image personnelle… », les images de votre bibliothèque et « Par
défaut ». Avec la vignette « Vide », la ligne « Couleur » apparaît :
« Auto » (la couleur par défaut) et sept pastilles. Une couleur à vous
dans `TADIDY_COLOR` apparaît en plus comme pastille.

| Geste | Action | Commande Org |
|---|---|---|
| Une vignette, puis « Appliquer » (`RET`) | Écrit `TADIDY_DECOR` (et `TADIDY_BACKGROUND` pour une image, `TADIDY_COLOR` pour « Vide ») en une étape d'annulation, avec le toast « Décor changé : PIÈCE ». Un autre décor retire `TADIDY_COLOR` | `org-set-property` |
| « Image personnelle… », puis « Appliquer » | Demande le fichier (SVG ou PNG) après le panneau. L'interrupteur « Garder l'image dans ma bibliothèque » en garde une copie | `org-set-property` |
| « Par défaut », puis « Appliquer » | Retire les propriétés : la pièce reprend la maison de son rang | `org-delete-property` |
| « Annuler » (`Échap`) | Ne change rien | |

### Le quartier de projet

Une salle de sorte `district` (`#+TADIDY_ROOM: district`) : une rue
pavée en fin de journée. Deux rangées de façades bougent moins vite
que la rue (parallaxe). Le ciel du soir a un soleil bas ; la nuit, il
est bleu sombre avec la lune et des étoiles, les fenêtres sont
allumées et les réverbères éclairent le trottoir. Des feuilles volent
et des oiseaux traversent le ciel.

- Chaque entrée avec un mot TODO, à tout niveau, avec ou sans date,
  est une maison. Un titre sans mot TODO n'est pas dans le quartier.
- Les maisons sont groupées en pâtés : un pâté pour chaque mot du
  fichier (`#+TODO:`, sinon `org-todo-keywords`), dans leur ordre. Un
  panneau sur un poteau au début de chaque pâté donne le mot sous le pointeur. Un
  pâté sans maison garde sa place.
- Le dessin d'une maison donne son état : une maison à construire pour
  un état ouvert, une maison en travaux pour DOING, NEXT, STARTED,
  EN-COURS ou le deuxième état ouvert, une maison qui dort pour WAIT,
  WAITING, HOLD ou ATTENTE, et une maison finie pour un état fini.

| Touche ou geste | Action | Commande Org |
|---|---|---|
| Glisser une maison vers un autre pâté | Lui donner le mot de ce pâté, avec la fête d'une entrée faite pour un état fini | `org-todo` |
| `t` | Fait | `org-todo` |
| `RET` | La fiche de l'entrée | |
| `c` | Nouvelle entrée TODO à la fin du fichier | `org-insert-todo-heading` |
| `Suppr`, `C-/` | Supprimer, annuler | `org-cut-subtree` |

### Les mondes

Un monde est un fichier Org vu comme une seule salle : par exemple le
plan d'un article, d'un exposé ou d'un récit. Chaque titre est un
objet, et l'ordre du fichier est le chemin du personnage. Un monde
n'est pas le [Monde vivant](#monde-vivant) de la route.

Pour ouvrir un monde :

- Dans un tampon Org qui visite un fichier, lancez `M-x tadidy-world`.
  Tadidy ouvre ce fichier comme un monde.
- Dans un autre tampon, `M-x tadidy-world` demande le fichier :
  « Monde (fichier Org) : ».
- `n` › Importer, ou dans le souterrain, clic droit sur le fond, puis
  « Importer » : le champ « Fichier » du panneau « Créer ». Voir
  [Créer](#créer).
- Pour créer un monde : `n` › Projet, Article ou Présentation. Voir
  [Créer](#créer).

`M-x tadidy-world` n'a pas besoin de fichiers d'agenda :
`org-agenda-files` peut être vide. Il montre le jeu, et le personnage
entre tout de suite dans le monde. La sortie du monde ramène sur la
route. Ouvrir un monde n'écrit rien dans le fichier.

Un fichier est un monde dans deux cas :

- le fichier a `#+TADIDY_ROOM: world` ;
- son chemin est dans la liste `:worlds` du fichier d'état
  (`tadidy/state.eld` dans `user-emacs-directory`, le fichier de la
  liste `:found`). `M-x tadidy-world` et la tuile « Importer » mettent
  le chemin dans cette liste.

Le fichier reste à sa place : Tadidy n'en fait pas de copie.

- Un monde a une seule pièce. L'enseigne sur son mur donne sa
  progression, par exemple « Monde · 5/7 complets ». Voir [Le monde
  grandit](#le-monde-grandit).
- Chaque titre du fichier, à tout niveau, est un objet. L'ordre du
  fichier est le chemin du personnage.
- La section d'un objet est son corps jusqu'au titre suivant. Ses
  sous-titres sont d'autres objets.
- Le popover d'un objet donne son titre et la première ligne de sa
  section, sinon « Section vide ».
- Un monde n'a ni souvenirs ni révision.
- Les propriétés du monde (`TADIDY_DECOR`, `TADIDY_BACKGROUND`,
  `TADIDY_COLOR`, `TADIDY_WIDTH`) sont dans le tiroir de propriétés du
  fichier, avant le premier titre. Quand le fichier commence par un
  titre, Tadidy ajoute d'abord une ligne vide en haut, dans la même
  étape d'annulation.
- Chaque objet garde ses propriétés dans son propre titre (`TADIDY_X`,
  `TADIDY_Y`, `TADIDY_ASSET`, `TADIDY_IMAGE`, `TADIDY_SCALE`), comme
  dans le palais. Un objet sans `TADIDY_X` ni `TADIDY_Y` se pose sur le
  sol, à la prochaine place libre. Tadidy les écrit au premier
  déplacement de l'objet seulement : lire un monde n'écrit rien.

```org
#+TITLE: Pourquoi Org est un moteur de jeu
#+TADIDY_ROOM: world
* Accroche                <- objet, niveau 1
:PROPERTIES:
:TADIDY_X: 250
:TADIDY_Y: 0
:TADIDY_ASSET: home-boite-lettres
:END:
Un fichier texte peut-il devenir un niveau de jeu ?   <- section d'Accroche
** Trop de listes         <- objet, niveau 2
```

Un monde utilise les outils du palais de mémoire : le mode Construire
(`E`), le catalogue et sa barre de tuiles, le panneau d'objet, le
glisser d'un objet avec son accroche (sol, mur, plafond, surface), le
dépôt d'un fichier image, la porte de sortie, le fil d'Ariane et la
mise à jour en direct. Voir [Le palais de mémoire](#le-palais-de-mémoire)
et [Construire le palais, numéros et fil
rouge](#construire-le-palais-numéros-et-fil-rouge).
Dans un monde, les numéros et le fil rouge (`F`) passent par tous les
objets, dans l'ordre du fichier. Les libellés disent « monde » à la
place de « pièce » : par exemple « Fond du monde… » et le toast
« Monde agrandi : TITRE ». Dans un monde, le panneau d'objet a une
ligne de plus : les puces « Présentation ». Voir [Jouer un
monde](#jouer-un-monde). La promenade libre existe seulement dans un
palais de mémoire.

| Touche ou geste | Action | Commande Org |
|---|---|---|
| `TAB`, `S-TAB` | Aller à l'objet suivant ou précédent, dans l'ordre du fichier | |
| `RET`, ou double clic sur un objet | Ouvrir sa section dans l'éditeur de rary, dans une fenêtre à droite du jeu, avec le focus. L'éditeur montre seulement ce sous-arbre dans Org, avec les tiroirs de propriétés repliés. Le texte a une police proportionnelle, les tableaux et le code une police à chasse fixe. Écrivez dans Org : chaque modification redessine le monde. Les boutons en haut ferment l'éditeur : Enregistrer (`C-c C-c`) enregistre le fichier, ferme l'éditeur et rend le focus au jeu ; Annuler (`C-c C-k`) le ferme sans enregistrer. Chaque fichier a un seul éditeur : l'objet suivant le remplace | `org-narrow-to-subtree` |
| `e` | Ouvrir l'objet dans l'éditeur flottant, comme sur la route | |
| `P`, ou clic droit sur le fond puis « Jouer » | Jouer le monde : chaque objet présente sa section, dans l'ordre du fichier. Voir [Jouer un monde](#jouer-un-monde). Sans objet : « Aucun objet dans ce monde » | |
| `i`, ou le bouton « Aperçu » du popover, ou clic droit sur un objet puis « Aperçu » | L'aperçu : seul cet objet présente sa section. Voir [Aperçu d'un objet](#aperçu-dun-objet) | |
| `c`, ou clic droit sur le fond puis « Section » | Le panneau « Nouvelle section » : voir plus bas | `org-insert-heading` |
| Double clic sur le fond | Nouvel objet à ce point : le panneau d'objet | `org-insert-heading` |
| Clic dans le monde, tampon armé (mode Construire) | Nouvel objet à ce point, sans panneau | `org-insert-heading` |
| `M-↑`, `M-↓` | Déplacer l'objet et son sous-arbre avant ou après le titre de même niveau : le chemin change. Une seule étape d'annulation. Sans un tel titre : le toast « Aucun objet de même niveau avant » ou « … après » | `org-move-subtree-up`, `org-move-subtree-down` |
| Glisser un objet | Le déplacer dans le monde | `org-set-property` |
| `t`, `Suppr`, `C-/`, `C-?` | Fait (pour un titre avec un mot TODO), supprimer, annuler, refaire | `org-todo`, `org-cut-subtree` |
| `r` | Pas de révision : le message « Un monde n'a pas de souvenirs à réviser » | |

La place d'un nouveau titre dans le fichier suit la place de l'objet,
de gauche à droite. Chaque nouvel objet fait une seule étape
d'annulation.

- Le nouveau titre va après le sous-arbre de l'objet au plus grand x à
  gauche du nouvel objet, au niveau de cet objet.
- Sans objet à gauche, c'est un titre de niveau 1 avant le premier
  titre.

Le clic droit sur le fond d'un monde donne des tuiles en trois
sections, puis « Sortir » :

- Présenter : « Jouer » et « Publier ».
- Créer : « Section » (le panneau « Nouvelle section ») et « Modèle »
  (enregistrer les sections du monde comme modèle).
- Construire : « Construire », « Décor » (le panneau de décor du
  palais), « Agrandir » (un écran de plus, dans `TADIDY_WIDTH`) et
  « Fil rouge ».

Ajouter des sections vite :

1. Appuyez sur `c`. Le panneau « Nouvelle section » s'ouvre, avec le
   champ « Titre ».
2. Tapez le titre, puis appuyez sur `RET` (« Ajouter »). La section va
   à la fin du fichier, à 250 unités à droite du dernier objet, avec
   le dessin du sol suivant. Dans un projet, c'est un titre `TODO`.
3. Le panneau reste, avec un champ vide : tapez le titre suivant.
4. Appuyez sur `Échap` (« Terminer ») pour fermer le panneau.

Chaque section fait une seule étape d'annulation. Le monde s'élargit
avec ses objets. Pour changer le dessin ou la note d'une section,
utilisez la tuile « Modifier » de son objet : le panneau d'objet.

Enregistrer un modèle à vous :

1. Clic droit sur le fond, puis « Modèle ».
2. Tapez le nom du modèle (d'abord le titre du monde), puis appuyez
   sur `RET` (« Enregistrer »).

Le modèle garde les titres de niveau 1, sans mot-clé `TODO`, dans la
liste `:world-templates` du fichier d'état. Un modèle de même nom est
remplacé. Le toast dit « Modèle enregistré : NOM ». Les puces
« Modèle » de Projet, Article et Présentation montrent vos modèles
après les modèles de Tadidy.

Après les touches de marche, la ligne d'aide en bas de l'écran donne
« TAB S-TAB objet suivant, précédent · P jouer · c section ·
glisser : placer · RET ouvrir · Échap sortir ».

La démonstration a un monde : `demo/rooms/article.org`, « Pourquoi Org
est un moteur de jeu », avec 7 titres. Il montre les cinq façons de
présenter une section : voir [Jouer un monde](#jouer-un-monde). Deux
de ses titres sont des tâches TODO non faites. Le monde s'ouvre donc à
« Monde · 5/7 complets », au stade 2.

Dans un monde, la barre du temps donne l'heure, la séance et le total
du chrono Org, et le monde reste sombre jusqu'au pointage d'entrée.
Voir [La barre du temps](#la-barre-du-temps). Sur la route, une entrée
qui ouvre un monde a un héraut à la place de la porte : voir
[Le héraut](#le-héraut).

### Jouer un monde

Jouer un monde présente ses sections une à une, comme dans un exposé.
Chaque objet présente sa section sur une carte.

Pour jouer un monde :

- Dans un monde, appuyez sur `P`.
- Lancez `M-x tadidy-play`.
- Clic droit sur le fond du monde, puis « Jouer ».

Dans un palais de mémoire, `P` reste la promenade libre (la tuile
« Promenade »).

Quand vous jouez un monde, Tadidy parcourt les objets dans l'ordre du
fichier. Il commence à l'objet proche du personnage, sinon au premier
objet. Pour chaque
objet :

1. Le personnage marche jusqu'à l'objet.
2. L'objet présente le titre et le texte de sa section.
3. Tadidy vous attend. Rien n'avance seul.

| Touche ou geste | Action |
|---|---|
| `→` | Page suivante, sinon l'objet suivant |
| `Espace` | Pendant que le texte s'écrit : montrer tout le texte d'un coup. Sinon, comme `→` |
| `←` | Page précédente, sinon la dernière page de l'objet précédent |
| `RET` | Ouvrir la section dans l'éditeur, comme `RET` dans un monde, et arrêter de jouer |
| `Échap` ou `q` | Arrêter de jouer |
| Clic sur un objet | Aller à cet objet |

Ces touches passent avant les autres touches de Tadidy. Les autres touches ne
font rien. `C-x`, `M-x`, `C-g` et `C-h` gardent leur commande. Un clic
sur la barre d'outils ne fait rien. Les touches dessinées de la barre
du temps et le fil d'Ariane marchent toujours.

Pendant que vous jouez un monde :

- La pièce est éclairée. Le voile sombre du chrono se cache. Il
  revient à la fin quand aucun chrono ne tourne dans le monde.
- Les numéros et le fil rouge se cachent. La barre du temps reste.
- Une ligne en bas de l'écran donne « 3 / 7 · TITRE · → suivant ·
  ← précédent · Espace page · Échap fin ».

#### Aperçu d'un objet

L'aperçu présente un seul objet, comme quand vous jouez le monde :
vous voyez le résultat d'une section sans rejouer tout le monde.

- Près d'un objet d'un monde, appuyez sur `i`. Sans objet près du
  personnage, `i` prend l'objet sélectionné.
- Ou cliquez sur le bouton « Aperçu » (un œil) du popover de l'objet.
- Ou clic droit sur l'objet, puis la tuile « Aperçu ».

Le personnage marche jusqu'à l'objet, puis l'objet présente sa
section à sa façon. Les touches de la lecture marchent. Après la
dernière page, `→` arrête l'aperçu. Avant la première page, `←`
l'arrête aussi. La carte « Fin » ne s'affiche pas. La ligne du bas
commence par « Aperçu » à la place de « 3 / 7 ».

#### Les cinq façons

La propriété `TADIDY_SHOW` du titre donne la façon de présenter la
section. Avec `bubble`, la carte est une bulle de parole.

| `TADIDY_SHOW` | Puce | Ce que vous voyez |
|---|---|---|
| `bubble` | « Bulle » | Une bulle de parole au-dessus de l'objet, avec une pointe vers lui. Le texte s'écrit à 40 caractères par seconde. L'objet joue sa réaction |
| `open` | « Ouvrir » | L'objet grandit de 8 % et brille. Une carte monte de l'objet et apparaît en fondu |
| `scroll` | « Parchemin » | Une carte de parchemin chaud avec deux rouleaux. Elle se déroule vers le bas |
| `board` | « Tableau » | Une carte blanche au cadre fin. Chaque ligne est une puce de liste. L'image est à droite |
| `full` | « Plein écran » | La caméra va à l'objet. Puis une carte couvre 80 % du canvas : grand titre, texte et image. Pour un exposé sur un projecteur |

Sans propriété (« Auto »), le dessin de l'objet donne la façon :

- les personnes, les animaux et le buste : `bubble` ;
- les contenants : `open`. Ce sont la boîte aux lettres (« Boîte aux
  lettres »), le coffre, l'armoire, la commode, le placard, le
  classeur, la bibliothèque et les livres ;
- tous les autres dessins et vos images personnelles : `board`.

Quand la façon n'est pas automatique, le popover de l'objet la montre
après sa première ligne, par exemple « · Bulle ».

Pour choisir la façon, utilisez le panneau d'objet d'un monde. Il a
une ligne de puces « Présentation » : « Auto », « Bulle », « Ouvrir »,
« Parchemin », « Tableau » et « Plein écran ». « Enregistrer » ou
« Créer » écrit `TADIDY_SHOW` dans la même étape d'annulation que les
autres propriétés. « Auto » retire la propriété. Le panneau d'objet
d'un palais de mémoire n'a pas ces puces.

```org
** Les propriétés sont la carte
:PROPERTIES:
:TADIDY_SHOW: full
:END:
TADIDY_X et TADIDY_Y gardent la place de chaque objet.
[[./schema.svg]]
```

#### La carte

La carte reste entre la barre du temps et la ligne d'aide. Sa taille à
l'écran est la même à chaque zoom. Sa place suit ces règles, dans cet
ordre :

1. Au-dessus de son objet, et au-dessus de tous les objets sous la
   carte.
2. Sinon à côté de l'objet, d'un côté sans objet sous la carte. Le
   côté droit passe en premier.
3. Sinon au-dessus, avec moins de lignes par page.

Ces règles ne valent pas pour `full` : sa carte couvre 80 % du
canevas.

La carte montre le corps du titre, jusqu'au titre suivant :

- La ligne de planification, les tiroirs, les lignes `#+` et les
  commentaires `#` ne s'affichent pas.
- Les lignes d'un paragraphe font une seule ligne.
- Un élément de liste commence par « • ». Une case à cocher montre sa
  case Org : « [ ] », « [-] » ou « [X] ».
- Un lien montre sa description. Les marques d'emphase ne s'affichent
  pas.
- Une section vide montre « Section vide ».

Le premier lien d'image de la section s'affiche comme une image. Le
fichier est un fichier PNG, SVG, JPG, JPEG ou GIF, avec un chemin
relatif au fichier Org. Avec `board` et `full`, l'image est à droite.
Avec les autres façons, elle est sous le texte de la dernière page. Un
fichier absent ne montre ni image ni erreur.

Une longue section a des pages : 6 lignes avec `bubble`, 8 avec
`open`, `scroll` et `board`, 14 avec `full`. La carte montre « 2/3 »
en bas à droite.

#### La fin et la publication

Après le dernier objet, la carte « Fin » donne le titre du monde. Elle
a trois boutons :

- « Rejouer » : Tadidy rejoue le monde depuis le premier objet.
- « Publier… » : exporter le monde, voir plus bas.
- « Fermer » (`RET` ou `Échap`) : arrêter de jouer.

La tuile « Publier » du menu du fond d'un monde fait de même. Elle
lance `org-export-dispatch` sur le tampon du
fichier du monde, dans une fenêtre à droite du jeu. Choisissez HTML,
Markdown ou l'exporteur de votre blog.

Le monde de démonstration `demo/rooms/article.org` montre les cinq
façons : « Accroche » (la boîte aux lettres, `open`), « Le problème »
(`board`), « Trop de listes » (`scroll`), « L'idée » (le buste,
`bubble`) et « Les propriétés sont la carte » (`full`, avec l'image
`demo/rooms/schema.svg`).

### Le monde grandit

Un monde grandit quand vous écrivez. Chaque objet est complet ou est un
croquis. La progression du monde donne son stade, et chaque stade
meuble la pièce.

Un objet est complet dans ces cas :

- L'objet a un mot TODO, et ce mot est un mot-clé fini (`DONE`, par
  exemple).
- L'objet n'a pas de mot TODO, et sa section a du texte. Les tiroirs,
  la ligne de planification et les lignes `#` ne comptent pas.

Un objet qui n'est pas complet est un croquis :

- Un croquis est transparent : son opacité vaut 0,45.
- Quand un croquis devient complet pendant que le monde s'affiche, il
  prend ses couleurs en 0,4 s, avec une petite gerbe d'étincelles. Le
  changement peut venir de la fenêtre Org, de `t` sur une tâche, ou
  d'un enregistrement hors d'Emacs.
- À l'ouverture du monde, rien ne se passe.
- Jouer un monde ne change pas l'aspect des objets.

La progression du monde est le nombre d'objets complets sur le nombre
d'objets. L'enseigne sur le mur la donne, par exemple « Monde ·
5/7 complets ». Sans objet, l'enseigne donne « Monde · 0 objet ». Le
pluriel suit le premier nombre : 0 et 1 sont au singulier, par exemple
« 1/7 complet ».

Pour compter les mots, mettez le mot-clé `#+TADIDY_WORDS:` avec votre
objectif en haut du fichier. L'objectif est un nombre plus grand que
0 :

```org
#+TITLE: Pourquoi Org est un moteur de jeu
#+TADIDY_ROOM: world
#+TADIDY_WORDS: 1500
```

Avec ce mot-clé, la progression est le nombre de mots de toutes les
sections divisé par l'objectif, au plus 100 %. Les mots des titres ne
comptent pas. L'enseigne donne « Monde · 820/1500 mots ».

La progression donne le stade du monde. Le monde est une maison que
vous meublez en écrivant :

| Stade | Progression | Ce qui arrive dans la pièce |
|---|---|---|
| 0 | Sous 25 % | Rien : la pièce nue |
| 1 | Dès 25 % | Des plantes au pied du mur, et des tapis au sol |
| 2 | Dès 50 % | Des fenêtres éclairées au mur, et des lampadaires allumés |
| 3 | Dès 75 % | Des tableaux au mur, et des vases |
| 4 | 100 % | Une guirlande de petites lumières sous le plafond, et une poussière dorée |

Chaque stade garde les éléments des stades plus bas. Ces éléments sont
du décor :

- Tadidy les calcule. Il ne les écrit jamais dans Org.
- Le pointeur et le clic ne font rien sur eux. Ils n'ont pas de
  plateforme.
- Ils restent derrière les objets et ne couvrent jamais un objet.
- Ils ont la même place à chaque dessin.
- Ils s'affichent aussi dans la grotte (un monde secret) et avec le
  décor « Vide ».

Quand le stade monte pendant que le monde s'affiche :

- Une douce lueur remplit la pièce, et le toast dit « Le monde
  grandit ».
- À 100 %, le feu d'artifice d'une journée accomplie part, avec la
  bannière « ★ Monde accompli ★ » et le toast « Monde accompli ». Voir
  [Journée accomplie](#journée-accomplie).

Rien ne se passe à l'ouverture du monde ni quand le stade descend. La
lumière faible du chrono ne change pas : voir [La barre du
temps](#la-barre-du-temps).

### Le tableau des quêtes

Le tableau des quêtes liste vos mondes, avec leur progression et leur
prochaine étape.

Pour ouvrir le tableau des quêtes :

- Appuyez sur `Q`.
- Cliquez sur le bouton « Quêtes » de la barre d'outils : le parchemin.
- Clic droit sur le fond de la route, puis « Quêtes ».
- Clic droit sur le fond du souterrain, puis « Quêtes ».

Le panneau « Quêtes » liste chaque monde une seule fois :

- les fichiers de la liste `:worlds` (voir [Les mondes](#les-mondes)) ;
- les fichiers de la sorte « Monde » dans `tadidy-rooms-directory`.

Les mondes avec une prochaine étape viennent d'abord. Dans chaque
groupe, les titres donnent l'ordre, de A à Z.

Chaque ligne donne :

- le titre du monde ;
- un badge avec sa progression : « 5/7 », ou « 820/1500 » avec un
  objectif de mots ;
- une ligne de détail : le temps du chrono du monde, puis la prochaine
  étape.

Le temps du chrono s'écrit « 1 h 50 » ou « 18 min ». À 0, la ligne ne
donne pas de temps. La prochaine étape est le premier objet qui n'est
pas complet, dans l'ordre du fichier. La ligne donne « Prochaine
étape : TITRE · ven. 11 décembre ». La date est celle de son
`SCHEDULED`, sinon de son `DEADLINE`. Quand tous les objets sont
complets, la ligne donne « Accompli ». Un monde sans objet donne
« Aucun objet ».

Par exemple : « 1 h 50 · Prochaine étape : La preuve · ven. 11
décembre ».

| Touche ou geste | Action |
|---|---|
| Clic sur une ligne, ou `RET` | Fermer le panneau, entrer dans le monde et aller à sa prochaine étape |
| `↑`, `↓` | Choisir une ligne |
| `n`, ou le bouton « Nouvelle quête… » | Ouvrir le panneau « Créer » sur la tuile Projet. Voir [Créer](#créer) |
| `Échap` | Fermer le panneau |

Sans monde, le panneau donne « Aucune quête ».

Le tableau des quêtes lit chaque fichier de monde. Quand le fichier
est fermé, Tadidy l'ouvre, le lit, puis le ferme : aucun tampon ne
reste ouvert.

### Passages secrets et grotte

- Une entrée avec la propriété `TADIDY_SECRET: t` et avec
  `TADIDY_ROOM` ou des sous-titres n'a ni porte ni signe. Son entrée
  est une trappe à sa droite, invisible de loin. Sur un nuage ou une
  plateforme, la trappe est une fente lumineuse sous l'entrée, sur son
  support : le personnage s'enfonce dans le nuage derrière son bord,
  et s'efface. Quand le personnage
  passe à moins de 120 unités, une brève lueur et quelques étincelles
  la révèlent, avec le toast « Passage secret trouvé ». `↓` sur la
  trappe y entre.
- Un fichier de salle avec `#+TADIDY_SECRET: t` a, dans le souterrain,
  une fissure dans le mur à la place d'une porte, révélée de la même
  façon. `↑` devant elle y entre.
- Un passage trouvé reste visible : Tadidy le note dans la liste
  `:found` de son fichier d'état (`tadidy/state.eld` dans
  `user-emacs-directory`).
- Une salle secrète s'ouvre dans la grotte : roche violette et
  turquoise, stalactites, cristaux animés posés au sol avec leurs halos, rochers,
  et lucioles à la place des gouttes. Un atelier garde sa tour. Un
  fichier de salle garde la mise en page de sa sorte : le palais de
  mémoire (ses objets au sol) ou le quartier de projet.

### Mise à jour et limites

Une modification du fichier Org (dans son tampon, un enregistrement,
ou une modification hors d'Emacs) redessine la salle, comme sur la
route. Quand la source de la salle disparaît (l'entrée est supprimée
ou change de titre), Tadidy remonte au lieu d'avant, avec un toast.

## Vue semaine

`w` fait reculer la caméra : la route montre les 7 jours de la semaine
du personnage, du lundi au dimanche. Au zoom le plus faible du jeu,
`-` et la molette vers le bas font de même.

- Chaque jour montre six images au plus sur le sol, sur deux colonnes
  et trois rangées, son nom (« Lun 30 ») juste au-dessus, la météo de
  sa charge au-dessus du nom (soleil, nuage, orage, comme la vue du
  mois) et une jauge des entrées faites dans le sol. Les noms de la
  semaine sont sur une ligne, juste au-dessus des images les plus
  hautes. Les images suivent la règle de la vue du mois : les entrées
  marquées d'abord (avec l'icône de leur marque en haut à droite),
  puis les entrées faites (leur image de victoire, plus grande, sur une
  lueur or), puis les tâches lourdes, puis les rendez-vous à venir.
- Le décor reprend le style du jeu en plus simple : un ciel en
  dégradé, des nuages, une chaîne de collines lointaine et une proche,
  une colline par jour, le sol en bois. Chaque jour a sa colonne de
  ciel, dans sa teinte. Aujourd'hui a son nom sur une pastille or et
  un halo. Pas d'heures, pas d'étiquettes, pas de poussière : huit
  objets au plus par jour, neuf avec la couronne d'une journée
  accomplie. Les images sont animées, comme dans le jeu.

| Touche | Action |
|---|---|
| `←`, `→` | Choisir un jour. Au bord de la semaine, la semaine voisine s'affiche |
| `f`, `b` | Semaine suivante, semaine précédente |
| `.` | Semaine d'aujourd'hui |
| `j` | Semaine d'une date |
| `RET`, `w`, `+`, `0`, molette vers le haut | Revenir au jeu sur le jour choisi |
| `m` | Vue du mois du jour choisi |

Souris : un clic choisit un jour, un double clic l'ouvre dans le jeu.
Le bouton droit sur un jour donne le menu du jour (voir [Ajouter avec
le clic droit](#ajouter-avec-le-clic-droit)). Sa tuile « Tâche » ouvre
le panneau de création, sans heure. `j` ouvre le panneau de date.
Glisser une image dans la colonne d'un autre jour : son entrée prend ce jour et garde son heure (`org-schedule`, `org-deadline` ou l'horodatage), puis la semaine se redessine. `Échap` pendant le glisser ne change rien.

## Vue du mois

`M-x tadidy-month` montre le mois courant comme une carte, dans le
tampon `*tadidy mois*`. Une tuile par jour, du lundi au dimanche.
`m` dans la route (`tadidy-month-open-from-road`) ouvre le mois du jour
du personnage, ou du jour choisi dans la vue semaine.

Une tuile montre :

- le numéro du jour ;
- l'icône de la marque du jour, à côté du numéro, quand une entrée
  du jour a une marque (dans l'ordre : urgent, important, étoile,
  cœur) ;
- trois images au plus : d'abord les entrées marquées, puis les
  entrées faites (leur image de victoire, par exemple `clinic-done`,
  sinon leur image), puis les tâches lourdes (le monstre), puis les
  rendez-vous à venir ;
- une jauge en bas : la part des entrées faites ;
- la météo de la charge, en haut à droite. La charge est la somme des
  minutes des entrées : l'effort, sinon la durée, sinon 30 minutes.
  Sous la moitié de `tadidy-month-free-hours` (8 h par défaut) :
  soleil. Sous ces heures : nuage. Au-delà : orage ;
- une couronne sur le bord haut, pour une journée accomplie.

Un anneau or entoure aujourd'hui. Un jour passé avec des entrées non
faites est pâli. Les jours des mois voisins sont pâles et sans contenu.
Le week-end a une teinte d'aurore.

| Touche | Action |
|---|---|
| Flèches | Choisir un jour. Au bord du mois, le mois voisin s'affiche |
| `TAB`, `S-TAB` | Jour suivant ou précédent avec des entrées |
| `RET` | Ouvrir le jour choisi dans la route |
| `w` | Semaine du jour choisi, dans la vue semaine de la route. Là, `m` revient au mois |
| `n` ou `f`, `p` ou `b` | Mois suivant, mois précédent |
| `.` | Mois courant |
| `j` | Aller au mois d'une date, dans le panneau de date |
| `g` | Relire le mois |
| `?` | Panneau des touches du mois, avec les touches Org |
| `C-/` | Annuler la dernière action de Tadidy dans Org (une entrée créée ici) |
| `q` | Fermer la fenêtre |

Souris : un clic ou un double clic sur une tuile ouvre le jour. Le clic
simple attend le délai du double clic, pour que le second clic n'agisse
pas dans la route. Le pointeur sur une tuile ouvre une bulle : la date,
« 4/7 faits · 2 rendez-vous · charge légère » et le bouton Ouvrir. La
barre en haut à droite reprend les touches `p`, `n`, `.`, `j`, `w` et
`?`.
Le bouton droit sur une tuile ouvre son panneau de menu : « Ouvrir le
jour », « Ajouter ce jour-là… » (le panneau de création, sans heure),
« Mois courant » et « Aller à un mois… ».
Glisser une image d'une tuile sur la tuile d'un autre jour : son entrée prend ce jour et garde son heure, puis le mois se redessine. Un relâcher hors de la grille ou `Échap` ne change rien.

La lecture d'un mois passe par l'agenda Org, jour par jour (environ
30 ms par jour pour un fichier de 400 titres). Tadidy garde chaque jour
lu en mémoire tant que le fichier ne change pas. Quand la lecture
dépasse 0,15 s, les tuiles s'affichent vides, puis se remplissent par
lots.

## Fiche d'entrée

`RET`, le double clic sur une entrée, et « Ouvrir » de la bulle et du
panneau de menu ouvrent la fiche de l'entrée : un panneau à côté de
l'objet, sur deux colonnes. Le titre du panneau est le titre de l'entrée. Dans la vue
semaine et dans la vue du mois, `RET` ouvre toujours le jour.

| Section | Ce qu'elle change dans Org |
|---|---|
| Titre | Le texte du titre, avec `org-edit-headline`. Le mot-clé `TODO`, la priorité et les étiquettes restent. Un titre vide montre une erreur. |
| Quand | La date et l'heure, en texte. Le champ « Heure » prend `HH:MM` (ou `9h30`). Un champ vide veut dire sans heure. « Changer la date… » ouvre le [panneau de date](#panneau-de-date), puis la fiche revient avec vos valeurs. Tadidy utilise la commande Org du type de l'entrée : `org-schedule`, `org-deadline`, ou l'horodatage simple d'un rendez-vous. |
| Durée | 15 min, 30 min, 1 h, 2 h ou Aucune, et la durée actuelle si elle est autre. La durée donne la fin de la plage, par exemple `<2026-10-08 jeu. 14:30-15:00>`. Sans heure, la durée est sans effet. |
| Lieu | La propriété `LOCATION`. Un champ vide la retire. |
| Priorité | A, B, C ou Aucune, avec `org-priority`. |
| Étiquettes | Les étiquettes, séparées par des espaces, avec `org-set-tags`. `TAB` complète avec les étiquettes de vos fichiers d'agenda. Une étiquette avec un caractère interdit montre une erreur. |
| Dessin | Des tuiles en couleur : le dessin actuel, les dessins des types du panneau de création, jusqu'à 13 images de votre bibliothèque, et « Par défaut ». Le bouton « Gérer mes images… » ouvre la [bibliothèque d'images](#bibliothèque-dimages). À sa fermeture, la fiche revient. |
| Taille | Petit, Normal, Grand, Très grand : la propriété `TADIDY_SCALE`. |
| Marque | Étoile, Important, Cœur, Urgent ou Aucune : la propriété `TADIDY_MARK`. |

Les boutons :

- « Enregistrer » (`RET`) écrit tous les changements dans Org en une
  fois. Il y a une seule étape d'annulation et un seul toast :
  « Fiche enregistrée : Titre », avec « Annuler ». Sans changement,
  Tadidy n'écrit rien.
- « Fait », pour une entrée ouverte, écrit les changements et marque
  l'entrée comme faite, dans la même étape d'annulation.
- « Org brut » ouvre l'entrée dans l'éditeur flottant. Voir
  [Éditeur d'entrée](#éditeur-dentrée).
- « Annuler » (`Échap`) ferme la fiche. Rien ne change.

Une valeur fausse (titre vide, heure ou étiquette invalide) montre une
erreur sous son champ, et Tadidy n'écrit rien. Une entrée à expression
(sexp) et une habitude sans `SCHEDULED` n'ont ni champ « Heure » ni
« Durée » : la fiche dit pourquoi.

## Éditeur d'entrée

`e` et le bouton « Org brut » de la fiche ouvrent l'entrée Org dans
l'éditeur de rary. C'est un tampon indirect
restreint au sous-arbre : vous modifiez le vrai fichier.

- Par défaut, l'éditeur est une fenêtre flottante au-dessus de
  l'objet (`rary-text-edit-display`).
- `C-c C-d` le déplace : à droite, puis en bas, puis de nouveau
  flottant. Les éditeurs suivants s'ouvrent au même endroit.
- L'en-tête porte trois boutons : Enregistrer (enregistre et ferme),
  Annuler (ferme, le tampon Org garde vos changements) et la place
  (« À droite », « En bas » ou « Flottant », comme `C-c C-d`). On déplace la fenêtre flottante en tirant son en-tête.
- Un clic hors de la fenêtre flottante enregistre et la ferme.
- À la fermeture, le jeu se redessine.

## Toasts et annulation

Chaque verbe de Tadidy montre un toast en bas au centre du canevas,
par exemple « Fait : Lire RFC » ou « Replanifié à 15:30 ». Le toast
reste 6 secondes, plus longtemps quand le pointeur est dessus. La
ligne d'aide du bas se cache pendant qu'un toast est visible. Quand
l'action a une touche Org, le message de l'écho la donne toujours, par
exemple « Fait. Dans Org : C-c C-t ».

Le toast d'un verbe qui écrit dans Org a le bouton « Annuler ». Le
bouton et `C-/` (ou `C-_`, ou `C-x u`) annulent le dernier verbe :
fait, replanifier, glisser, retirer l'heure, taille, marque, image,
fiche, supprimer, archiver, créer, et retirer une image de la
bibliothèque.

- Avant chaque verbe, Tadidy garde le texte du titre et de son
  sous-arbre. L'annulation remet ce texte à sa place, sauve le fichier
  (s'il n'avait pas de modification) et redessine le jour.
- L'annulation d'une entrée créée supprime l'entrée.
- L'annulation d'un archivage retire aussi la copie du fichier
  d'archive. Si cette copie n'est plus le dernier titre de ce nom dans
  le fichier d'archive, rien ne change et un toast dit pourquoi. Seule
  la commande d'archivage par défaut, `org-archive-subtree`, s'annule.
- Si l'entrée a changé dans Org après le verbe, ou si son fichier est
  fermé, rien ne change et un toast dit pourquoi.
- Tadidy garde les 50 dernières actions. Sans action, le toast dit
  « Rien à annuler ».

`C-?` (ou `C-M-_`, ou le bouton Rétablir de la barre) rétablit la
dernière action annulée. Le toast dit « Rétabli : Fait : Titre », avec
« Annuler ».

- Chaque annulation réussie va sur la pile de rétablir. Un groupe
  (par exemple « 3 entrées replanifiées ») se rétablit d'un bloc.
- Un nouveau verbe vide cette pile, comme dans un éditeur.
- Si l'entrée a changé depuis l'annulation, rien ne change et un toast
  dit « Impossible de rétablir : l'entrée a changé depuis ».
- Un archivage et le retrait d'une image de la bibliothèque changent
  aussi un fichier hors de l'entrée : ils ne se rétablissent pas. Le
  toast dit « Impossible de rétablir « Archivé : Titre » : l'action
  change aussi un fichier hors de l'entrée ». Refaites le verbe.
- Sans action annulée, le toast dit « Rien à rétablir ».

L'annulation de Tadidy n'est pas celle d'Emacs : dans un tampon Org,
`C-/` reste l'annulation d'Org.

## Panneau de date

`j`, le bouton calendrier, la tuile « Date… » et « Replanifier »
ouvrent un panneau sur le canevas :

- quatre puces : Aujourd'hui, Demain, Lundi prochain et Dans une
  semaine ;
- un calendrier du mois, en français, à partir du lundi. Aujourd'hui
  a un anneau. Un point marque chaque jour avec une entrée ouverte. Un
  clic choisit un jour, un double clic le valide tout de suite. Les
  flèches déplacent le jour, `<prior>` et `<next>` d'un mois,
  `<home>` revient à aujourd'hui ;
- un champ « Autre date » avec la syntaxe de l'invite de
  `org-read-date` : `+2d`, `fri`, `2027-01-15`... Il accepte aussi les
  jours en français (`lun`, `ven`, `vendredi`), `demain` et
  `aujourd'hui`. Pendant la saisie, la ligne sous le champ donne la
  date comprise, ou une erreur en rouge.

Une puce, un jour du calendrier et le champ donnent la même date : le
calendrier la sélectionne, et la ligne sous le champ la montre.
`RET` choisit la date. Sans choix, la date reste : le jour de la vue,
ou le jour de l'entrée. Replanifier garde l'heure de l'entrée et passe
par la commande Org de son type (`org-schedule`, `org-deadline`, ou
l'horodatage d'un rendez-vous).

## Ajouter avec le clic droit

Bouton droit sur le sol, le ciel, un nuage vide ou une plateforme : le
panneau de menu du jour. Son titre est la date. Son sous-titre est
l'heure du point (« 10:30 »), ou « sans heure » dans le ciel, sur un
nuage et dans l'enclos des habitudes.

<p align="center">
  <img src="docs/clic-droit.png" alt="Le menu d'un jour : « Vendredi 4 décembre », « sans heure ». La section Créer a les tuiles Tâche, Projet, Article, Présentation, Palais, Quartier et Importer. La section Aller a Quêtes, Aujourd'hui, Date… et Souterrain. La section Jour a Ranger et Actualiser. Le pied donne « n Créer · Q Quêtes · . Aujourd'hui »" width="460">
</p>

- Créer : « Tâche » ouvre le panneau de création ci-dessous, à l'heure
  du point. Les autres tuiles (Projet, Article, Présentation, Palais,
  Quartier, Importer) ouvrent le panneau « Créer » sur cette tuile.
  Voir [Créer](#créer).
- Aller : « Quêtes » (voir [Le tableau des
  quêtes](#le-tableau-des-quêtes)), « Aujourd'hui », « Date… » (le
  [panneau de date](#panneau-de-date)) et « Souterrain » (voir [Créer
  une salle](#créer-une-salle)).
- Jour : « Ranger » (voir [Palais du jour](#palais-du-jour)) et
  « Actualiser ».

Le pied du panneau donne les touches des actions principales. Un clic
sur une tuile la lance tout de suite. Au clavier, `←` et `→`
choisissent une tuile et `RET` la lance. Un double clic sur le sol
ouvre tout de suite le panneau de création.

Le panneau de création a la forme de la [fiche](#fiche-dentrée), sur
deux colonnes. À gauche :

- le champ « Titre ». `RET` dans le champ crée l'entrée ;
- « Quand » : la date et l'heure en texte, les puces de l'heure (l'heure
  du point, 30 minutes plus tard, une heure plus tard, ou « Sans
  heure ») et le bouton « Changer la date… ». Il ouvre le [panneau de
  date](#panneau-de-date), puis le panneau de création revient avec vos
  valeurs. Dans la vue semaine et la vue du mois, l'entrée n'a pas
  d'heure ;
- « Durée » : 15 min, 30 min, 1 h, 2 h ou Aucune (par défaut). La durée
  donne la fin de la plage, par exemple `<2026-10-08 jeu. 10:30-11:30>` ;
- « Lieu » (la propriété `LOCATION`), « Priorité » et « Étiquettes »
  (avec la complétion de `TAB`), comme dans la fiche.

À droite, le dessin de l'entrée, en tuiles avec leur image, en trois
groupes : « Type » (les types ci-dessous), « Habitude » et « Mes
images » (les images de votre bibliothèque, par leur nom de fichier,
et « Image personnelle… »). Un seul choix pour tous les groupes. Puis
« Taille » (`TADIDY_SCALE`), « Marque » (`TADIDY_MARK`) et le bouton
« Gérer mes images… » : la [bibliothèque
d'images](#bibliothèque-dimages), puis le panneau revient.

Un titre vide ou une étiquette invalide montre une erreur sous son
champ, et rien n'est créé.

L'entrée est créée tout de suite par `org-capture`, avec un modèle
temporaire : `SCHEDULED` au jour et à l'heure choisis. Les valeurs
autres que celles par défaut vont dans la même capture : la fin de la
plage, la priorité, les étiquettes, et les propriétés `LOCATION`,
`TADIDY_SCALE` et `TADIDY_MARK`. Une seule annulation retire tout. Un toast dit
« Créée : Titre », avec « Annuler ». Le message donne la touche Org :
« Créée. Dans Org : C-c c » (ou `M-x org-capture`). `c` ouvre toujours
`org-capture` à l'heure du personnage, avec son tampon de capture.

| Type | Ce qui est écrit dans Org | Image |
|---|---|---|
| Tâche | `TODO` | coffre, ou l'image du titre |
| Rendez-vous | étiquette `:meeting:` | personne |
| Appel | `TODO`, étiquette `:appel:` | téléphone |
| Courrier | `TODO`, étiquette `:mail:` | boîte aux lettres |
| Rappel | étiquette `:rappel:` | panneau |
| Repas | étiquette `:restaurant:` | restaurant |
| Médecin | étiquette `:medecin:` | cabinet |
| Tâche lourde | `TODO`, `:TADIDY_ASSET: monster` | monstre |
| Habitude (Sport, Plantes, Lecture, Méditation, Eau, Journal, Sommeil) | `TODO`, répétition `.+1d`, `:STYLE: habit`, `:TADIDY_ASSET: habit-exercise` (ou `habit-plants`...) | l'image de l'habitude |
| Image personnelle… | `TODO`, `:TADIDY_IMAGE: ~/chemin/image.svg` | votre image |

Exemple, Rendez-vous à 10:30 :

```org
* Point avec Hery :meeting:
SCHEDULED: <2026-10-08 jeu. 10:30>
```

Le même, avec Durée 1 h, Lieu « Salle B », Priorité A, l'étiquette
`travail`, Taille Grand et Marque Étoile :

```org
* [#A] Point avec Hery :meeting:travail:
SCHEDULED: <2026-10-08 jeu. 10:30-11:30>
:PROPERTIES:
:LOCATION: Salle B
:TADIDY_SCALE: 1.4
:TADIDY_MARK: star
:END:
```

Image personnelle : l'interrupteur « Garder l'image dans ma
bibliothèque » apparaît dans le panneau, actif par défaut (voir
[Bibliothèque d'images](#bibliothèque-dimages)). Après `RET`,
choisissez un fichier SVG ou PNG dans le minibuffer. Puis Tadidy écrit le
chemin du fichier (avec `~`) dans la propriété `:TADIDY_IMAGE:`. Sans
copie, gardez le fichier à sa place.
L'image tient dans 120 x 80 unités et garde ses proportions. Faite,
elle grandit comme les autres victoires.

Sur une entrée, la tuile « Image » du panneau de menu ouvre la
[fiche](#fiche-dentrée) de l'entrée, sur sa section « Dessin ».
« Enregistrer » écrit ou remplace la propriété avec `org-entry-put`
(dans Org : `C-c C-x p`) : `:TADIDY_ASSET:` pour un type,
`:TADIDY_IMAGE:` pour une image de votre bibliothèque (l'autre
propriété est retirée). « Par défaut » retire les deux. Seul le jour
de l'entrée se redessine.

Dans la vue semaine, la tuile « Tâche » du menu d'un jour ouvre le même
panneau de création, sans heure. Dans la vue du mois, le bouton droit
sur un jour donne « Ajouter ce jour-là… » : le même panneau de
création, sans heure.

### Bibliothèque d'images

Gardez vos images dans une bibliothèque pour les retrouver vite. La
bibliothèque est le dossier `tadidy-image-library` (par défaut
`~/.emacs.d/tadidy/images/`). Tadidy le crée quand vous gardez la
première image.

- Dans le panneau de création, « Image personnelle… » avec
  l'interrupteur actif copie le fichier dans la bibliothèque, et
  `:TADIDY_IMAGE:` donne le chemin de la copie. Si la bibliothèque a
  déjà ce nom, la copie prend `-2`, `-3`... Tadidy ne copie pas un
  fichier de la bibliothèque.
- Le panneau de création montre les images de la bibliothèque par leur
  nom (sans extension), dans l'ordre alphabétique, avant « Image
  personnelle… ». La section « Dessin » de la fiche les montre en
  tuiles de couleur. Un choix utilise l'image tout de suite.
- « Gérer mes images… », dans la fiche, ou `M-x tadidy-images` ouvre
  le panneau de la bibliothèque :
  - le champ « Chercher » filtre les images par nom, et `↑`, `↓`
    choisissent dans la liste ;
  - chaque ligne montre une vignette de l'image en couleur et le nombre
    d'entrées de vos fichiers d'agenda qui l'utilisent, par exemple
    « 3 entrées l'utilisent » ;
  - « Ajouter… » lit un fichier SVG ou PNG dans le minibuffer et le
    copie dans la bibliothèque ;
  - « Renommer » donne à l'image choisie le nom du champ « Nom ». Un nom
    vide ou un nom de la bibliothèque montre une erreur. Les entrées qui
    utilisent l'image reçoivent le nouveau chemin dans `:TADIDY_IMAGE:` ;
  - « Retirer » retire l'image choisie de la bibliothèque. Si des
    entrées l'utilisent, le panneau demande d'abord, avec « Garder » et
    « Retirer quand même ». Ces entrées montrent alors leur image par
    défaut, et leur propriété reste. Le bouton « Annuler le retrait »
    remet le fichier ;
  - une ligne sous les boutons donne le résultat de la dernière action :
    aucun toast ne couvre le panneau.
- Tadidy n'écrit que dans la bibliothèque et dans la propriété
  `:TADIDY_IMAGE:` de vos fichiers Org.

Les deux propriétés, à la main :

- `:TADIDY_IMAGE:` : un fichier SVG ou PNG. Si le fichier n'existe
  pas, les autres règles s'appliquent.
- `:TADIDY_ASSET:` : le nom d'une image connue (voir [Images
  personnelles](#images-personnelles)), par exemple `person`,
  `monster`, `habit-water`. Un nom sans fichier est ignoré.

## Supprimer et archiver

`Suppr` (ou `DEL`) supprime l'entrée courante : l'entrée choisie, sinon
l'entrée près du personnage. Le bouton Supprimer de la bulle et
« Supprimer » du panneau de menu font de même. Il n'y a pas de
question : le toast « Supprimé : Titre » a le bouton « Annuler », voir
[Toasts et annulation](#toasts-et-annulation).

1. `org-cut-subtree` coupe le titre et son contenu, avec sa
   répétition. Le texte va aussi dans le presse-papiers d'Emacs : `C-y`
   dans un tampon Org le remet.
2. Le fichier est sauvé s'il n'avait pas de modification. Seul le jour
   de l'entrée se redessine. L'objet rétrécit et s'efface en 0,25 s,
   dans un peu de poussière.
3. Le message donne la touche : « Supprimé (C-y dans Org pour le
   remettre). Dans Org : C-c C-x C-w (marche aussi ici) ».

Pour avoir une question avant : `(setq tadidy-confirm-delete t)`. Un
panneau demande alors « Supprimer « Titre » ? ». Pour une habitude ou
une entrée répétée, il dit que toute la répétition part.

« Archiver » (panneau de menu) range l'entrée dans le fichier d'archive
avec `org-archive-subtree-default`, sans question, avec la même
animation. Le toast a « Annuler ». Le message dit « Archivé. Dans
Org : C-c C-x C-a (marche aussi ici) ».

## Taille et marques

La propriété `:TADIDY_SCALE:` donne la taille d'un objet : un nombre de
0,5 à 3, arrondi à 0,05 (le point ou la virgule marchent). Sans la
propriété, la taille vaut 1. L'objet garde ses pieds et son centre ; la
plateforme, le nuage, la place du personnage et les autres nuages
suivent.

- La poignée : pointez un objet ou choisissez-le, une poignée ronde
  apparaît en haut à droite, avec une double flèche ↙↗. Glissez-la
  vers le haut à droite pour agrandir, vers le bas à gauche pour
  réduire : l'objet change de taille en direct et la taille s'affiche au-dessus (« Taille 1,4 »). Au relâcher,
  Tadidy écrit la propriété avec `org-entry-put` et le jour se
  redessine. `Échap` pendant le glisser ne change rien. La poignée ne
  replanifie pas l'entrée.
- `<` et `>` retirent ou ajoutent 0,1 à la taille de l'objet courant.
  Sur un clavier AZERTY, `<` et `>` sont sur la même touche, sans
  `AltGr` ; `[` et `]` en demandent un.
- Les puces « Taille » du panneau de menu : Petit (0,7), Normal (1,
  qui retire la propriété), Grand (1,4) et Très grand (2).
- Le message donne la commande Org : « Taille 1,4. Dans Org :
  propriété TADIDY_SCALE (C-c C-x p) ».

La propriété `:TADIDY_MARK:` donne une marque à une entrée, pour la
mettre en avant dans la journée : `star` (Étoile), `important`
(Important), `heart` (Cœur) ou `fire` (Urgent). Une seule marque par
entrée.

- `*` fait tourner la marque de l'objet courant : aucune, étoile,
  important, cœur, urgent, aucune. Les puces « Marquer » du panneau de
  menu donnent les mêmes choix, et « Aucune ».
- Un objet marqué a une icône animée au-dessus de lui, un halo animé et
  un anneau tournant de la couleur de la marque au sol, son étiquette
  en gras dans la couleur de la marque, et une taille un peu plus
  grande (x 1,1).
- Dans la vue semaine, l'icône de la marque est sur l'image. Dans la
  vue du mois, la tuile montre l'icône de la marque du jour. Une entrée
  marquée passe devant dans le choix des images de ces deux vues.

```org
* TODO Déclaration d'impôts
DEADLINE: <2026-12-15 mar.>
:PROPERTIES:
:TADIDY_MARK: fire
:TADIDY_SCALE: 1.4
:END:
```

## Image de chaque entrée

Chaque entrée prend une image. Les règles, dans l'ordre :

1. la propriété `:TADIDY_IMAGE:` (votre image) puis la propriété
   `:TADIDY_ASSET:` (le nom d'une image connue), voir [Ajouter avec le
   clic droit](#ajouter-avec-le-clic-droit) ;
2. une étiquette de `tadidy-tag-assets` (`:meeting:` donne la
   personne, `:note:`, `:rappel:` et `:reminder:` le panneau) ;
3. une habitude prend l'image de son titre (`tadidy-habit-assets`) :
   sport, gym, courir, marche, yoga (haltère) ; arroser, plantes,
   jardin (arrosoir) ; lire, lecture, livre (livre) ; méditer,
   méditation, respiration (coussins) ; eau, boire, hydratation
   (verre) ; journal, écrire, gratitude (carnet) ; dormir, coucher,
   sommeil (lit). Les mots anglais marchent aussi. Une habitude sans
   mot connu reste une pousse ;
4. un lien `tel:` (téléphone) ou `mailto:` (boîte aux lettres) ;
5. un mot du titre (`tadidy-word-assets`) : appel, courriel, dentiste,
   déjeuner, réunion... ;
6. un rappel : une entrée sans mot-clé TODO et sans heure est un
   panneau ;
7. une tâche lourde (effort de 2 h ou plus, ou priorité A) est un
   monstre ;
8. un rendez-vous à heure fixe est une personne ; le reste est une
   tâche (un coffre).

Quand le personnage passe devant un panneau, le panneau se lit : une
bulle donne son titre et les deux premières lignes de son texte (sans
les listes, les tableaux ni les tiroirs).

## Victoires et journée accomplie

Une entrée faite devient une victoire : son image `NOM-done` (le
tournesol pour une habitude sans mot connu), 1,25 fois plus grande,
les pieds à la même place, avec une lueur or au sol et des étincelles
qui scintillent doucement. La petite coche verte reste, plus discrète.
Les entrées à faire d'un jour passé sont pâlies.

Une entrée faite se rouvre : le bouton « Rouvrir » de sa bulle (une
flèche de retour), la ligne « Rouvrir » de son menu, ou `t`. Elle
reprend le premier mot-clé non fait de son fichier (`TODO` par
défaut), et la ligne `CLOSED` part, comme avec `org-todo`. Le toast
dit « Rouvert : Titre », avec « Annuler ». Une case à cocher de
l'atelier garde Cocher et Décocher.

Au moment où l'entrée passe à faite (`t`, la bulle ou le menu), des
confettis et des étoiles jaillissent et retombent en une seconde, et
le personnage fait un petit saut de joie. Avec `tadidy-sound`, un son
court l'accompagne (le son « complete » du bureau, sinon la cloche
d'Emacs). Le son est coupé par défaut.

La première fois que le personnage passe devant une victoire, elle
lance une petite gerbe d'étincelles.

### Journée accomplie

Une journée est accomplie quand elle a au moins deux entrées avec un
mot-clé (TODO, DONE...) et que toutes sont faites. Un événement sans
mot-clé ne compte pas. Quand la dernière passe à faite :

- un feu d'artifice part au-dessus du jour : trois salves d'étoiles,
  d'étincelles et de confettis en 2 secondes ;
- une bannière « Journée accomplie » reste 4 secondes dans le ciel ;
- ensuite, le ciel du jour garde une lueur dorée et une étoile dorée
  s'affiche sous la date ;
- dans la vue semaine, le jour a une couronne et un cadre doré ; dans
  la vue du mois, sa tuile porte une couronne.

Une journée déjà accomplie à l'ouverture garde sa lueur, son étoile et
sa couronne, sans feu d'artifice. Un jour que le rituel du soir a clos,
et qui n'est pas accompli, a une lune sous sa date.

## Monde vivant

- Quand le personnage arrive près d'un objet, l'objet réagit : la
  personne salue, le téléphone sonne et tremble, la boîte aux lettres
  s'ouvre, le monstre grogne et sursaute, une habitude oscille un peu.
  Une petite bulle donne le titre complet et l'heure. Pour un objet
  fait : « Fait », et l'heure de fermeture quand Org la connaît
  (`CLOSED`, ou `LAST_REPEAT` d'une habitude). L'objet reprend son
  image quand le personnage s'éloigne. Pas de bulle quand la souris
  pointe déjà un objet.
- Quand le personnage s'arrête près d'un objet, les touches de
  l'objet s'affichent sous lui, en touches dessinées avec leur action :
  par exemple `↑` Entrer pour une porte, `RET` Ouvrir (Souvenir dans un
  palais), `t` Fait (ou Rouvrir, Cocher) pour une entrée Org, `i`
  Aperçu dans un monde. Les touches viennent de la table des touches :
  une touche que vous changez s'affiche aussi. L'aide se cache quand
  le personnage marche ou saute, quand vous jouez un monde, pendant la
  révision d'un palais et en mode Construire, et quand un panneau ou
  un menu s'affiche.
- Les objets sont animés : la fontaine jaillit, les plantes se
  balancent, la flamme de la bougie vacille, le monstre respire et
  cligne des yeux, le fanion des victoires flotte. Chaque objet a son
  propre décalage : deux fontaines ne bougent pas ensemble. La
  réaction d'un objet a sa propre animation (le téléphone qui sonne),
  puis l'objet reprend la sienne. Vos images (`:TADIDY_IMAGE:`)
  restent fixes.
- De la fumée monte du toit du restaurant et du cabinet, et trois
  petits nuages respirent dans le ciel de chaque jour.
- L'objet courant fait un petit bond d'accueil quand le personnage
  arrive.
- Sous le pointeur, un objet grandit un peu (6 %, les pieds au même
  endroit, en 0,12 s) et une lueur dorée s'allume au sol.
- L'anneau de progression de la barre glisse de l'ancienne valeur à
  la nouvelle en 0,4 s.
- De temps en temps, deux ou trois oiseaux traversent le ciel. Un
  papillon vient voleter près des habitudes.
- Cette vie tourne sur un seul minuteur, à 20 images par seconde au
  plus, et seulement quand la fenêtre du jeu est visible et que le
  cadre a le focus. Pendant une course, elle avance dans l'image de la
  course. Après 60 secondes sans touche, tout s'arrête (plus d'oiseau,
  plus de respiration du personnage) jusqu'à la prochaine touche.
- Les images animées des objets tournent sur l'horloge de rary : 12
  images par seconde au plus au repos, rien sans le focus. Mettez
  `rary-ambient-fps` à 0 pour les arrêter.

## Lumière de la journée

- Après le coucher du soleil (19 h 30) et avant l'aube (6 h 30), la
  route est la nuit : un ciel bleu nuit, un voile bleu sur le décor et
  les objets, et des étoiles. Le passage dure une heure, en dégradé.
- Un objet placé dans la nuit prend son image du thème sombre, même en
  thème clair : les fenêtres du restaurant et du cabinet s'allument.
- La nuit, le soleil de l'heure actuelle devient une lune. Avant 6 h,
  l'heure actuelle est dans l'enclos des habitudes, au début du jour.
- Le bouton soleil et lune de la barre de rary (et `T`) passe de
  l'apparence claire à l'apparence sombre. L'apparence sombre change
  tout le monde : le ciel et le sol de la nuit, les images `-dark` des
  objets et du décor, l'affichage fixe, les nuages du ciel, les bandes
  et les noms. Le jeu et la vue mois ont toujours la même apparence.
  Dans l'apparence `auto` de rary, le thème d'Emacs donne l'apparence :
  un thème sombre (`load-theme`) passe aussi le jeu en nuit. Un court
  fondu enchaîné de rary montre le changement.

## Mise à jour en direct

Tadidy surveille les tampons des fichiers d'agenda. Après une
modification, un enregistrement ou un rechargement, il relit les jours
chargés au bout de 0,4 s d'inactivité et redessine ceux qui ont
changé. Il attend la fin d'un glisser ou d'une marche automatique. Le
personnage et l'entrée sélectionnée restent en place. La surveillance
s'arrête quand le tampon `*tadidy*` est fermé.

Tadidy surveille aussi les fichiers sur le disque
(`file-notify-add-watch`), pour un changement hors d'Emacs : un outil
de synchronisation, un autre éditeur. 0,5 s après le dernier
changement d'un fichier :

- un tampon du fichier sans modification relit le fichier
  (`revert-buffer`, sans question), et les jours se redessinent ;
- un tampon du fichier avec des modifications les garde : un toast dit
  « NOM modifié hors d'Emacs » ;
- sans tampon, Tadidy relit le fichier.

Un enregistrement de Tadidy ou d'Emacs n'est pas un changement hors
d'Emacs.

La vue du mois suit aussi les changements, quand une fenêtre la
montre : elle relit le mois après le même délai d'inactivité.

## Images personnelles

Une image remplace une image par défaut quand elle a le même nom
(`person.svg`, `phone.png`, `player.svg`...). Indiquez son dossier :

```elisp
(setq tadidy-asset-directories '("~/images/tadidy"))
```

Les noms :

- entrées : `person`, `phone`, `mailbox`, `clinic`, `restaurant`,
  `monster`, `routine`, `task`, `panel` (rappel), `habit-exercise`,
  `habit-plants`, `habit-reading`, `habit-meditation`, `habit-water`,
  `habit-journal`, `habit-sleep` ;
- victoires : `NOM-done` pour chaque entrée, `routine-grown` pour une
  habitude sans mot connu ;
- réactions : `person-wave`, `phone-ring`, `mailbox-open`,
  `monster-growl` ;
- personnage (image de 80 x 120, pieds en bas et au centre) :
  `player-idle-0` à `player-idle-3` (repos), `player-run-0` à
  `player-run-7` (course), `player-jump-up` (montée),
  `player-jump-apex` (sommet), `player-fall` (chute), `player-land`
  (réception), `player-walk1` et `player-walk2` (échelle). Une image
  absente reprend `player` (repos et réception) ou `player-walk1` et
  `player-walk2` (course et saut) ;
- effets : `dust` (poussière), `shadow` (ombre), `fx-sparkle`
  (étincelle), `fx-star`, `fx-confetti-0` à `fx-confetti-2`
  (confettis) ;
- vie : `bird-0`, `bird-1` (oiseau), `butterfly-0`, `butterfly-1`
  (papillon) ;
- barre d'outils : `tb-undo`, `tb-redo`, `tb-calendar`, `tb-prev`, `tb-today`, `tb-next`,
  `tb-week`, `tb-map`, `tb-agenda`, `tb-outline`, `tb-capture`,
  `tb-review`, `tb-help`, `tb-clock` (puce du chrono) ;
- badges : `badge-done`, `badge-late`, `badge-priority`, `badge-clock`
  (lanterne de l'entrée pointée) ;
- chrono Org : `herald`, `herald-raise` (parchemin levé), `herald-lit`,
  `herald-lit-raise` (avec la lanterne allumée), `keycap`,
  `keycap-wide` (touches dessinées), `chrono-arc`, `chrono-sun`,
  `chrono-sun-late` (arc de soleil) ;
- jouer un monde : `play-roll` (rouleau de la carte de parchemin) ;
- stade 4 d'un monde : `world-garland` (guirlande de petites lumières) ;
- boutons de la bulle : `icon-done`, `icon-reopen`, `icon-reschedule`, `icon-open`,
  `icon-delete` ;
- marques : `mark-star`, `mark-important`, `mark-heart`, `mark-fire`
  (icône), `mark-halo-star`... (halo au sol), `mark-ring` (anneau,
  teinté de la couleur de la marque) ; poignée : `handle`,
  `handle-hover` ;
- vue du mois : `month-tile` (tuile, teintée), `month-halo` (anneau
  de sélection, teinté), `weather-sun`, `weather-cloud`,
  `weather-storm` (météo).

Formats SVG ou PNG. Pour le thème sombre, `NOM-dark.svg` remplace
`NOM.svg` quand il existe. Une image animée est une suite de fichiers
`NOM@0.svg`, `NOM@1.svg`... dans le même dossier. Votre image fixe
`NOM.svg` cache la suite fournie par Tadidy.

## Réglages

| Option | Défaut | Rôle |
|---|---|---|
| `tadidy-view-start`, `tadidy-view-end` | 7, 20 | Heures de la première vue |
| `tadidy-day-start`, `tadidy-day-end` | 6, 23 | Première et dernière heure de la zone des heures d'un jour |
| `tadidy-hour-width` | 120 | Largeur d'une heure, en unités du monde |
| `tadidy-level-height` | 160 | Hauteur entre deux niveaux de plateformes, en unités du monde |
| `tadidy-float-height` | 210 | Hauteur au-dessus du sol du bas des entrées sans heure |
| `tadidy-routine-step` | 62 | Pas horizontal entre deux habitudes de l'enclos, en unités du monde |
| `tadidy-default-duration` | 30 | Durée en minutes d'une entrée avec une heure et sans fin |
| `tadidy-font` | `"Noto Sans 10"` | Police des étiquettes et de la bulle |
| `tadidy-sound` | nil | Un son court quand une entrée passe à faite |
| `tadidy-confirm-delete` | nil | Demander dans un panneau avant de supprimer une entrée. Avec nil, le toast a « Annuler » |
| `tadidy-tour-done` | nil | t après la visite guidée du premier lancement. Tadidy le règle et l'enregistre |
| `tadidy-tag-assets` | voir le code | Étiquette vers image |
| `tadidy-habit-assets` | voir le code | Mots d'une habitude vers image |
| `tadidy-word-assets` | voir le code | Mots d'un titre vers image |
| `tadidy-routine-zone` | 340 | Largeur de l'enclos des habitudes, en unités du monde |
| `tadidy-asset-directories` | aucun | Dossiers des images personnelles |
| `tadidy-image-library` | `~/.emacs.d/tadidy/images/` | Bibliothèque de vos images pour les menus, voir [Bibliothèque d'images](#bibliothèque-dimages) |
| `tadidy-capture-target` | nil | Cible des entrées créées, au format de `org-capture-templates`. Avec nil : `org-default-notes-file` s'il est un fichier d'agenda, sinon le premier fichier d'agenda. Si le fichier n'est pas un fichier d'agenda, un panneau en demande un et l'enregistre ici |
| `tadidy-month-free-hours` | 8 | Heures de travail d'une journée, pour la météo de la charge (vue du mois et sous la date) |
| `tadidy-morning-ritual` | t | Le premier `M-x tadidy` du jour ouvre le rituel du matin |
| `tadidy-evening-hour` | 17 | À partir de cette heure, `r` ouvre le rituel du soir au lieu du rituel du matin |
| `tadidy-reminder-minutes` | 10 | Minutes avant une entrée à heure où un toast la rappelle. Nil : aucun rappel |
| `tadidy-day-palace` | nil | Fichier du palais du jour. Nil : le panneau « Palais du jour » au premier usage, voir [Palais du jour](#palais-du-jour) |
| `tadidy-rooms-directory` | `tadidy/` dans `org-directory` | Dossier des fichiers Org des salles : une porte pour chacun dans le souterrain, voir [Salles secrètes](#salles-secrètes) |
| `tadidy-room-templates-directory` | `~/.emacs.d/tadidy/templates/` | Dossier de vos modèles de pièce du palais : un fichier remplace le modèle de Tadidy de même nom, voir [Modèles de pièce](#modèles-de-pièce) |
| `tadidy-key-hold` | 0,12 | Sans le suivi des touches : secondes où une touche reste enfoncée après une répétition |
| `tadidy-key-repeat-delay` | 0,45 | Sans le suivi des touches : délai de répétition du clavier en secondes, quand `xset` ne répond pas |
| `rary-ambient-fps` | 12 | Option de rary : images par seconde au plus des objets animés au repos. 0 les arrête |

## Performance

`make bench` joue le jeu sur un serveur Xvfb privé, dans un cadre de
1933 x 1080 pixels, à l'échelle 1 puis à l'échelle 2 (écran HiDPI).
Le personnage court et saute pendant 10 secondes, puis traverse minuit
en 14 secondes. Le banc mesure aussi la vue semaine et le CPU d'Emacs
au repos. Le résumé va dans `out/bench.txt`, le profil dans
`out/bench-*-profile.txt`.

Chiffres sur un ordinateur portable (Intel Core i7-1165G7, 8 fils),
avec d'autres programmes actifs :

| Mesure | Échelle 1 | Échelle 2 (HiDPI) |
|---|---|---|
| Images par seconde, course de 10 s | 57 | 15 |
| Intervalle entre images, médiane et p95 | 16,9 et 20,6 ms | 52,9 et 188,5 ms |
| Rendu de rary, médiane | 9,4 ms | 38,7 ms |
| Lisp de Tadidy par image, médiane | 0,34 ms | 0,29 ms |
| Ramassage des miettes pendant la course | 0 | 0 |
| Course sur minuit : images par seconde | 58 | 16 |
| Chargement d'un jour | 3,5 à 9,3 ms | 3,3 à 10 ms |
| Jeu vers semaine, semaine vers jeu | 53 et 6 ms | 59 et 13 ms |
| CPU au repos, avec le focus | 33 % | 42 % |
| CPU au repos, sans le focus | 0,4 % | 1,2 % |

Au repos avec le focus, le CPU vient de l'horloge des objets animés.
Mettez `rary-ambient-fps` à 6 pour diviser les rendus par deux, ou à 0
pour les arrêter. Sans le focus, rien ne bouge. Après 60 secondes sans
touche, la vie du monde s'arrête aussi.

## Comment ça marche

```mermaid
flowchart LR
  org["Fichiers Org<br/>(org-agenda-files)"] -->|"lecture par l'agenda Org"| tadidy["tadidy.el<br/>scène, monde, verbes"]
  tadidy -->|"org-todo, org-schedule,<br/>org-capture, org-entry-put"| org
  tadidy -->|"nœuds, décor, animations"| rary["rary.el<br/>scène, caméra, horloge"]
  rary --> core["rary-core<br/>module Rust (Cairo, Pango)"]
  core --> canvas["Image canvas<br/>d'Emacs 32"]
```

- **Org** est la seule source de vérité. Tadidy lit chaque jour avec
  les fonctions de l'agenda Org et garde un cache par fichier et par
  jour. Il écrit seulement par les commandes Org : `org-todo`,
  `org-schedule`, `org-deadline`, `org-capture`, `org-entry-put`,
  `org-cut-subtree`, `org-archive-subtree-default`, `org-clock-in`,
  `org-clock-out`, `org-clock-cancel`.
- **tadidy.el** place les entrées sur la route (heure, surface,
  image), construit le décor de chaque jour, fait tourner la physique
  du personnage (`tadidy-motion.el`) et gère les verbes. La vue du
  mois est dans `tadidy-month.el`, le film dans `tadidy-showcase.el`.
- **rary.el** garde la scène : nœuds, caméra, animations, horloge,
  bulles, menus, barre d'outils et éditeur flottant (`rary-text.el`).
- **rary-core** est un module Rust. Il dessine la scène avec Cairo et
  Pango dans l'image canvas d'Emacs 32.
- Les images de Tadidy sont des fichiers SVG dans `assets/`, avec une
  variante `-dark` pour le thème sombre et des suites `NOM@n` pour les
  animations.

## Développement

| Commande | Rôle |
|---|---|
| `make test` | Tests ERT en batch |
| `make showcase` | Le film, dans un Emacs propre |
| `make shots` | Les captures du film dans `out/`, thème clair et sombre |
| `make bench` | Le banc de fluidité, dans `out/bench.txt` |
| `make demo-video` | Les médias de ce README dans `docs/` |

`make demo-video` joue le film sur un serveur Xvfb privé (1600 x 1000)
et l'enregistre avec ffmpeg (`x11grab`, sans perte) dans
`out/record/`. Le script `scripts/record.sh` en tire `docs/tadidy.mp4`
(H.264, 30 images par seconde), `docs/tadidy-poster.png`,
`docs/mois.png` et `docs/tadidy.gif` (800 pixels de large, palette
optimisée). Le film note la fin de chaque étape : les coupes du GIF
suivent les étapes, pas des secondes fixes. Demande `Xvfb` et
`ffmpeg` avec libx264. Les autres images de `docs/` sont des copies
des captures de `make shots`.

## Limites connues

- La vue semaine coupe un peu le bord des colonnes du lundi et du
  dimanche sur un écran de moins de 1 700 pixels de large (zoom
  minimal de rary). Les images restent entières. Dans une fenêtre de
  moins de 560 pixels de haut, la météo d'une semaine à trois rangées
  d'images sort du haut de la vue.
- Le ciel des tâches prend sa hauteur dans la fenêtre au moment où il
  s'affiche : dans une fenêtre très basse et large, il descend près des
  plateformes de niveau 3.
- L'image de fond d'une pièce du palais (`TADIDY_BACKGROUND`) couvre
  le mur seulement avec ImageMagick ou GraphicsMagick : rary ne dessine
  pas d'image bitmap dans un SVG. Sans ce programme, l'image se montre
  entière, en bas au centre du mur. Chaque largeur de pièce garde son
  recadrage dans `tadidy/backgrounds/` : Tadidy n'efface pas les
  anciens. « Image personnelle… » du panneau lit un SVG ou un PNG ;
  écrivez une photo JPEG dans `TADIDY_BACKGROUND`.
- Le suivi des touches demande un Emacs `pgtk`. Sans lui, une touche
  tenue est devinée par la répétition du clavier, et le saut a
  toujours sa hauteur maximale.
- Sur un écran HiDPI (échelle 2), le jeu tourne à environ 15 images
  par seconde et le repos avec le focus coûte environ 40 % d'un cœur.
- Quand une image d'animation dépasse 1/60 s (écran HiDPI, machine
  chargée), l'horloge de rary passe avant les touches : `t` ou `RET`
  attendent la fin de l'animation en cours. Le film enregistré montre
  ce cas au début du feu d'artifice.
- La première bascule vers la vue semaine lit les 7 jours dans Org :
  environ 50 ms. Les suivantes utilisent le cache.
- Les types du panneau de création sont en texte : les dessins ne se
  voient que dans la fiche. La fiche montre 13 images de la
  bibliothèque au plus : `M-x tadidy-images` les montre toutes.
- Dans le champ « Étiquettes » de la fiche, `TAB` complète tout le
  texte avec une étiquette connue : il ne complète pas la deuxième
  étiquette.
- Une image retirée attend « Annuler » dans un fichier temporaire. Le
  système efface ce fichier plus tard.
- Tadidy copie une image personnelle (`:TADIDY_IMAGE:`) seulement dans
  la bibliothèque, si vous le choisissez. Si un fichier hors de la
  bibliothèque bouge, l'entrée reprend son image par défaut. L'image
  reste fixe, sans animation.
- `M-x tadidy-images` lit tous les titres des fichiers d'agenda une
  fois par image, pour compter les entrées de l'image. Il compare les chemins : un lien
  vers le même fichier ne compte pas.
- La taille fixe des textes à l'écran (étiquettes de 12 points, heures
  de 10 points à tout zoom) demande une version de rary qui la
  propose. Avec une version plus ancienne, les textes suivent le zoom.
  De même, les infobulles des boutons de la bulle demandent une
  version récente de rary.
- rary colore toutes les étiquettes d'objet de la même façon :
  l'étiquette d'un objet marqué est un texte à part, sans contour.
- Un défilement de la vue par rary (`Maj` et la molette) ne passe pas
  par la caméra de Tadidy : la vue n'est alignée sur les pixels qu'au
  déplacement suivant du personnage.
- Un glisser dans la vue semaine ou mois retrouve l'entrée dans Org
  par son titre, son heure et son type. De deux entrées d'un jour avec
  le même titre et la même heure, il déplace la première.
- Le panneau de recherche est au centre du canvas, sur un voile : les
  objets trouvés se voient à travers le voile.
- Une propriété `TADIDY_ROOM` dont le fichier n'existe pas ouvre le
  souterrain, avec un toast.
- Le palais et le quartier lisent l'heure quand ils se dessinent :
  l'aspect de nuit vient au prochain dessin de la salle.
- Dans un palais secret (le décor de la grotte), les objets n'ont ni
  plateforme ni accroche : ils se posent tous sur le sol.
- Un atelier retrouve son entrée par sa place et son titre : un
  nouveau titre de l'entrée, depuis Org, ferme l'atelier.
- Le souterrain lit son dossier quand il se dessine : un fichier créé
  hors d'Emacs s'affiche à la prochaine modification du souterrain, ou
  avec `g`.
- Un clic sur le fil d'Ariane estime la largeur du titre à 8,5 pixels
  par caractère : un clic près d'un « › » peut prendre le titre
  suivant.
- L'eau du souterrain ne bouge pas : seules les gouttes et la
  poussière sont animées.
- La fissure d'une salle secrète montre l'image d'une porte du
  souterrain tant que l'image `sewer-crack` n'existe pas. Les lucioles
  de la grotte prennent l'image d'étincelle tant que l'image `firefly`
  n'existe pas.
- Un fichier de salle secrète n'est pas surveillé sur le disque : une
  modification hors d'Emacs s'affiche à la prochaine modification dans
  Emacs, ou avec `g`.
- Un monde a une seule pièce. Son panneau de décor, son catalogue et
  son panneau d'objet sont ceux du palais, et ses décors sont les
  décors des pièces du palais.
- Dans un monde secret (le décor de la grotte), tous les objets se
  posent sur le sol, comme dans un palais secret.
- Un fichier de la liste `:worlds` hors de `tadidy-rooms-directory`
  n'est pas surveillé sur le disque quand aucun tampon ne le visite :
  une modification hors d'Emacs s'affiche à la prochaine modification
  dans Emacs, ou avec `g`.
- Les largeurs des textes de la barre du temps sont des estimations,
  comme pour le fil d'Ariane.
- `org-clock-in` garde le comportement d'Org. Par exemple, quand Org
  trouve un chrono ouvert, il demande quoi faire (la question
  d'`org-resolve-clocks`).
- L'arc de soleil de la barre du temps a une seule couleur pour les
  deux thèmes.
- Les largeurs des textes d'une carte sont des estimations (la
  taille d'un caractère) : une ligne peut être un peu plus courte ou
  plus longue que la carte.
- rary ne dessine pas le texte dans une image SVG : une image de
  section avec du texte s'affiche sans son texte.
- Avec `bubble`, `open` et `scroll`, l'image de la section s'affiche
  seulement sur la dernière page.
- Un objet qui n'est pas complet a seulement une opacité plus faible :
  il ne devient pas gris.
- La guirlande du stade 4 passe derrière le titre du lieu en haut de
  l'écran.
- Le tapis est posé au sol devant les objets.
- Seul GNU/Linux a été testé. Les tests de fenêtre tournent sous Xvfb.

## Licence

GPL-3.0-or-later, comme rary. Voir [LICENSE](LICENSE). La licence
couvre le code, les images de `assets/`, l'agenda de démonstration et
les médias de `docs/`.
