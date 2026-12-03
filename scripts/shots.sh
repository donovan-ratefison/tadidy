#!/bin/sh
# Play the film of Tadidy on a private Xvfb server and write screenshots.
# Usage: scripts/shots.sh OUT SUFFIX EMACS ARGS...
# EMACS ARGS is the command of "make showcase".  Emacs takes the
# screenshots itself at the end of the steps, then exits.  A step with
# a name that starts with two digits, as "04-palais", gives the
# screenshot of that name.  SHOTS_FILES is the list of the screenshots
# to check at the end, by default the screenshots of "make shots".
set -eu
out=$1 suffix=$2
shift 2

n=140
while [ -e /tmp/.X11-unix/X$n ] || [ -e /tmp/.X$n-lock ]; do
  n=$((n + 1))
  if [ $n -gt 160 ]; then
    echo "shots: no free display from :140 to :160" >&2
    exit 1
  fi
done

mkdir -p "$out"
out=$(realpath "$out")
Xvfb :$n -screen 0 1600x1000x24 -nolisten tcp >/dev/null 2>&1 &
xvfb=$!
trap 'kill $xvfb 2>/dev/null || true' EXIT
trap 'exit 130' INT TERM
i=0
until [ -e /tmp/.X11-unix/X$n ]; do
  kill -0 $xvfb 2>/dev/null || { echo "shots: Xvfb :$n does not start" >&2; exit 1; }
  i=$((i + 1))
  [ $i -lt 50 ] || { echo "shots: Xvfb :$n does not start" >&2; exit 1; }
  sleep 0.1
done

hook=$(cat <<'ELISP'
(progn
  (set-frame-parameter nil 'fullscreen nil)
  (set-frame-position nil 0 0)
  (set-frame-size nil 1600 1000 t)
  (add-hook 'tadidy-showcase-step-functions
            (lambda (name)
              ;; The menu panel of the right click on the ground, with
              ;; "Ajouter ici" at the time of the point.
              (when (equal name "ajout")
                (tadidy--menu nil (tadidy-showcase--free-x) -20)
                (sit-for 0.8)
                (call-process "import" nil nil nil "-display" (getenv "DISPLAY") "-window" "root"
                              (format "%s/17-ajout%s.png" (getenv "SHOTS_DIR") (getenv "SHOTS_SUFFIX")))
                (rary-hide-panel))
              (when-let* ((file (if (string-match-p "\\`[0-9][0-9]-" name)
                                    name
                                  (cdr (assoc name '(("ouverture" . "01-ouverture")
                                                   ("monstre-survol" . "02-monstre-survol")
                                                   ("plateforme" . "03-plateforme")
                                                   ("entree-ouverte" . "04-entree-ouverte")
                                                   ("demain" . "06-jour-suivant")
                                                   ("saut" . "07-saut")
                                                   ("chute" . "08-chute")
                                                   ("replanifie" . "09-replanifie")
                                                   ("editeur" . "10-editeur")
                                                   ("minuit" . "11-minuit")
                                                   ("semaine" . "12-semaine")
                                                   ("barre" . "13-barre")
                                                   ("fait" . "14-fait")
                                                   ("fait-victoire" . "05-fait")
                                                   ("proximite" . "15-proximite")
                                                   ("semaine-precedente" . "16-semaine")
                                                   ("anime" . "18-anime")
                                                   ("nuit" . "19-nuit")
                                                   ("zoom" . "21-zoom")
                                                   ("marques" . "22-marques")
                                                   ("taille" . "23-taille")
                                                   ("infobulle" . "24-infobulle")))))))
                (sit-for 0.3)
                (unless (eql 0 (call-process "import" nil nil nil "-display" (getenv "DISPLAY")
                                             "-window" "root"
                                             (format "%s/%s%s.png" (getenv "SHOTS_DIR") file
                                                     (getenv "SHOTS_SUFFIX"))))
                  (kill-emacs 2)))
              ;; The fireworks move: take the screenshot at once, in the
              ;; background.  A frame of more than 1/60 s makes the clock
              ;; of rary run its next frame at once, and `sit-for' waits
              ;; until the end of the fireworks.
              (when (equal name "journee-feu")
                (start-process "shot" nil "import" "-display" (getenv "DISPLAY") "-window" "root"
                               (format "%s/20-journee%s.png" (getenv "SHOTS_DIR") (getenv "SHOTS_SUFFIX"))))
              (when (equal name "fin")
                (kill-emacs 0)))))
ELISP
)

# Emacs is a pgtk build: without WAYLAND_DISPLAY and with GDK_BACKEND=x11,
# it opens on the private X server, not on the desktop.
env -u WAYLAND_DISPLAY GDK_BACKEND=x11 DISPLAY=:$n SHOTS_DIR="$out" SHOTS_SUFFIX="$suffix" \
  timeout 900 "$@" --eval "$hook" >/dev/null 2>&1 \
  || { echo "shots: the film did not end (status $?)" >&2; exit 1; }
for f in ${SHOTS_FILES-01-ouverture 02-monstre-survol 03-plateforme 04-entree-ouverte 05-fait 06-jour-suivant \
         07-saut 08-chute 09-replanifie 10-editeur 11-minuit 12-semaine 13-barre 14-fait \
         15-proximite 16-semaine 17-ajout 18-anime 19-nuit 20-journee 21-zoom 22-marques 23-taille 24-infobulle}; do
  [ -s "$out/$f$suffix.png" ] || { echo "shots: $out/$f$suffix.png is missing" >&2; exit 1; }
  echo "$out/$f$suffix.png"
done
