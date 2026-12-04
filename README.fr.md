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
  <a href="https://donovan-ratefison.github.io/tadidy/">Site</a> · <a href="docs/tadidy.mp4">Voir le film (4 min, MP4)</a>
</p>

## Ce qu'est Tadidy

Votre agenda devient un paysage. Chaque jour est un tronçon d'une
route sans fin. Chaque entrée se tient à son heure, avec une image qui
dit ce qu'elle est : un téléphone pour un appel, un coffre pour une
tâche, un monstre pour une tâche lourde. Vous courez sur la route et
vous agissez sur ce que vous croisez.

Tadidy n'a pas de base de données. Il lit vos fichiers Org, et chaque
action lance sur eux une vraie commande Org. La zone d'écho donne
chaque fois la touche Org : le jeu enseigne Org pendant que vous
planifiez. Fermez le jeu : votre agenda est le même texte brut
qu'avant.

**État : expérimental.** Tadidy demande une version de développement
d'Emacs 32 avec le type d'image canvas. Le script d'installation de
[rary](https://github.com/donovan-ratefison/rary), le moteur qui
dessine la scène, en construit une. Les textes du jeu sont en français.

## Ce que vous pouvez faire

- **Parcourir vos journées.** Les jours se suivent sur une route sans
  fin. Voir [Route sans fin](docs/manuel.md#route-sans-fin).
- **Agir avec les vraies commandes Org.** `t` lance `org-todo`, un
  glisser lance `org-schedule`. Un toast confirme chaque action avec un
  bouton « Annuler ». Voir
  [Toasts et annulation](docs/manuel.md#toasts-et-annulation).
- **Créer une tâche, un projet ou un article.** `n` ouvre le panneau
  « Créer ». Voir [Créer](docs/manuel.md#créer).
- **Planifier le matin, clore le soir.** Les tâches sans date flottent
  dans le ciel. `r` ouvre le rituel du moment. Voir
  [Rituels et ciel des tâches](docs/manuel.md#rituels-et-ciel-des-tâches).
- **Compter votre temps avec le chrono Org.** Un héraut se tient à côté
  d'une entrée qui ouvre un monde. La barre du temps montre la séance
  et le total. Voir [Le chrono Org](docs/manuel.md#le-chrono-org).
- **Entrer dans des salles secrètes.** Le souterrain est sous la route,
  l'atelier d'une entrée montre ses sous-tâches, le quartier montre vos
  projets en maisons. Voir
  [Salles secrètes](docs/manuel.md#salles-secrètes).
- **Construire un palais de mémoire.** Posez des souvenirs sur les
  meubles des pièces, puis promenez-vous et révisez. Voir
  [Le palais de mémoire](docs/manuel.md#le-palais-de-mémoire).
- **Jouer un fichier Org comme un monde.** Chaque titre est un objet
  dans une seule pièce. Le tableau des quêtes liste vos mondes et leur
  prochaine étape. Voir [Les mondes](docs/manuel.md#les-mondes) et
  [Le tableau des quêtes](docs/manuel.md#le-tableau-des-quêtes).
- **Prendre du recul.** La vue semaine et la vue du mois montrent la
  charge de chaque jour. Voir [Vue semaine](docs/manuel.md#vue-semaine)
  et [Vue du mois](docs/manuel.md#vue-du-mois).

| La route du jour | Le palais de mémoire |
|---|---|
| ![La route du lundi : l'enclos des habitudes, une plateforme avec Zoé, le monstre d'une tâche lourde, le restaurant, le cabinet, des nuages et la barre d'outils](docs/route.png) | ![Une pièce du palais de mémoire créée depuis le modèle Chambre : une armoire, une commode, une lampe, un lit et une fenêtre. Le toast dit « Pièce créée : Chambre »](docs/palais.png) |
| **Un monde** | **Le héraut et le chrono** |
| ![Le monde « Pourquoi Org est un moteur de jeu » en jeu : la carte « Accroche » au-dessus de la boîte aux lettres, et la barre du temps avec les touches C-c C-x C-o « Pointer la sortie »](docs/monde.png) | ![Le héraut à côté de l'entrée « Écrire l'article ». Sa bulle dit « 5/7 complets » et le titre du monde](docs/heraut.png) |
| **La vue semaine** | **Le thème sombre** |
| ![Les 7 jours de la semaine avec leurs objets, la météo de leur charge, une jauge et la couronne d'une journée accomplie](docs/semaine.png) | ![La route en thème sombre : le personnage sur la plateforme avec Zoé et sa bulle](docs/sombre.png) |

## Installer

1. **Emacs 32 avec canvas et rary.** Le script de rary construit les
   deux sur Debian 12 ou Ubuntu 22.04 et plus récents. Il demande
   `git`, `sudo` et Rust 1.92 ou plus récent.

   ```sh
   git clone https://github.com/donovan-ratefison/rary && cd rary && scripts/install.sh --deps
   ```

2. **Tadidy.** Clonez ce dépôt, par exemple dans `~/tadidy`. Ajoutez
   ces lignes au fichier d'initialisation de l'Emacs avec canvas :

   ```elisp
   (add-to-list 'load-path "~/rary")
   (add-to-list 'load-path "~/tadidy")
   (require 'tadidy)
   ```

   Compilez les fichiers Lisp de rary et de Tadidy. Sans compilation,
   le jeu saute.

   ```sh
   ~/.local/opt/emacs-canvas/bin/emacs -Q --batch -L ~/rary -L ~/tadidy \
     -f batch-byte-compile ~/rary/rary*.el ~/tadidy/tadidy*.el
   ```

3. **Lancer.** `M-x tadidy` ouvre le jour courant. `M-x tadidy-world`
   ouvre un fichier Org comme un monde.

Le manuel donne le détail : voir [Installer](docs/manuel.md#installer)
et [Premier lancement](docs/manuel.md#premier-lancement).

## Démarrage rapide

| Touche | Action |
|---|---|
| `→`, `←`, `SPC` | Courir, sauter |
| `t` | Marquer l'entrée comme faite (`org-todo`) |
| Glisser une entrée | La replanifier (`org-schedule`) |
| `n` | Le panneau « Créer » |
| `c` | Ajouter une entrée à l'heure du personnage (`org-capture`) |
| `r` | Le rituel du moment |
| `?` | Le panneau des touches, avec la touche Org de chaque commande |
| `C-/` | Annuler la dernière action de Tadidy dans Org |

Toutes les touches sont dans
[Touches et souris](docs/manuel.md#touches-et-souris).

## Voir les films

Chaque film ouvre un Emacs propre sur une copie de la démo. Il ne
change pas vos fichiers Org.

- `make showcase` : la route, une entrée faite, la nuit, la semaine et
  le mois.
- `make showcase-hidden-room` : les salles secrètes.
- `make showcase-memory-palace` : le palais de mémoire.
- `make showcase-world` : un monde, le héraut, le chrono et le tableau
  des quêtes.

Dans un film, `Espace` le met en pause ou le relance. `←` et `→`
passent à l'étape précédente ou suivante. `Échap` ou `q` arrête le
film. Voir [Voir sans installer](docs/manuel.md#voir-sans-installer).

## Documentation

- [Manuel](docs/manuel.md) : toutes les fonctions, les touches et les
  réglages.
- [CHANGELOG](CHANGELOG.md) : les changements de chaque version (en
  anglais).
- [Site](https://donovan-ratefison.github.io/tadidy/).

## Développement

`make test` lance les tests ERT en batch. Écrivez les chemins de
`EMACS` et `RARY` dans un fichier `config.mk` à la racine du dépôt
(git l'ignore). Voir [Développement](docs/manuel.md#développement).

## Licence

GPL-3.0-or-later, comme rary. Voir [LICENSE](LICENSE).
