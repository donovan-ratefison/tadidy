#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Record the film of Tadidy on a private Xvfb server with ffmpeg.
# Usage: scripts/record.sh DOCS WORK EMACS ARGS...
# EMACS ARGS is the command of "make showcase".  WORK keeps the raw
# capture (lossless, some hundred MB).  The script writes in DOCS:
# - tadidy.mp4: the whole film, H.264, 30 frames per second;
# - tadidy-poster.png: a still of the film for the video link;
# - tadidy.gif: the best moments, 800 pixels wide;
# - mois.png: a still of the month view.
# Emacs writes the end time of each step of the film in WORK/steps.txt.
# The cuts of the GIF use these times, so they follow the film.
set -eu
docs=$1 work=$2
shift 2
size=1600x1000

n=240
while [ -e /tmp/.X11-unix/X$n ] || [ -e /tmp/.X$n-lock ]; do
  n=$((n + 1))
  if [ $n -gt 259 ]; then
    echo "record: no free display from :240 to :259" >&2
    exit 1
  fi
done

mkdir -p "$docs" "$work"
work=$(realpath "$work")
rm -f "$work/raw.mkv" "$work/steps.txt" "$work/ffmpeg.log"
Xvfb :$n -screen 0 ${size}x24 -nolisten tcp >/dev/null 2>&1 &
xvfb=$!
grab=
trap 'kill $grab $xvfb 2>/dev/null || true' EXIT
trap 'exit 130' INT TERM
i=0
until [ -e /tmp/.X11-unix/X$n ]; do
  kill -0 $xvfb 2>/dev/null || { echo "record: Xvfb :$n does not start" >&2; exit 1; }
  i=$((i + 1))
  [ $i -lt 50 ] || { echo "record: Xvfb :$n does not start" >&2; exit 1; }
  sleep 0.1
done

# Lossless RGB capture: the stills come from it without loss.
ffmpeg -nostdin -f x11grab -draw_mouse 0 -video_size $size -framerate 30 -i :$n \
  -c:v libx264rgb -preset ultrafast -qp 0 "$work/raw.mkv" 2>"$work/ffmpeg.log" &
grab=$!
sleep 1

hook=$(cat <<'ELISP'
(progn
  (set-frame-parameter nil 'fullscreen nil)
  (set-frame-position nil 0 0)
  (set-frame-size nil 1600 1000 t)
  (add-hook 'tadidy-showcase-step-functions
            (lambda (name)
              (write-region (format "%s %.3f\n" name (float-time)) nil
                            (getenv "RECORD_STEPS") t 'silent)
              ;; The last text stays on the screen for 4 seconds.
              (when (equal name "fin")
                (run-with-timer 4 nil #'kill-emacs 0)))))
ELISP
)

# Emacs is a pgtk build: without WAYLAND_DISPLAY and with GDK_BACKEND=x11,
# it opens on the private X server, not on the desktop.
env -u WAYLAND_DISPLAY GDK_BACKEND=x11 DISPLAY=:$n RECORD_STEPS="$work/steps.txt" \
  timeout 300 "$@" --eval "$hook" >/dev/null 2>&1 \
  || { echo "record: the film did not end (status $?)" >&2; exit 1; }
# ffmpeg ends the file on SIGTERM.
kill $grab
wait $grab || true
grab=

# x11grab gives wall clock times: "start" is the time of the first frame.
start=$(sed -n 's/.*start: \([0-9.]*\).*/\1/p' "$work/ffmpeg.log" | head -n 1)
[ -n "$start" ] || { echo "record: no start time in $work/ffmpeg.log" >&2; exit 1; }

# at STEP [OFFSET]: the time in the capture of the end of STEP, plus OFFSET seconds.
at() {
  awk -v s="$1" -v o="${2:-0}" -v t0="$start" \
    '$1 == s { printf "%.2f", $2 - t0 + o; found = 1; exit } END { exit !found }' "$work/steps.txt" \
    || { echo "record: no step $1 in $work/steps.txt" >&2; exit 1; }
}

# minus A B: A minus B.
minus() { awk -v a="$1" -v b="$2" 'BEGIN { printf "%.2f", a - b }'; }

begin=$(at ouverture)
end=$(at fin 3.5)
ffmpeg -nostdin -y -loglevel error -ss "$begin" -i "$work/raw.mkv" -t "$(minus "$end" "$begin")" \
  -vf format=yuv420p -c:v libx264 -preset slow -crf 23 -tune animation -r 30 \
  -movflags +faststart -an "$docs/tadidy.mp4"
ffmpeg -nostdin -y -loglevel error -ss "$(at fait 0.65)" -i "$work/raw.mkv" -frames:v 1 \
  "$docs/tadidy-poster.png"
ffmpeg -nostdin -y -loglevel error -ss "$(at mois 1.5)" -i "$work/raw.mkv" -frames:v 1 \
  "$docs/mois.png"

# The GIF: the parts of the film from the end of a step to the end of
# another one, plus offsets.  The echo area is cut off.
inputs= chain= k=0
while read -r a oa b ob; do
  s=$(at "$a" "$oa")
  inputs="$inputs -ss $s -t $(minus "$(at "$b" "$ob")" "$s") -i $work/raw.mkv"
  chain="$chain[$k:v]"
  k=$((k + 1))
done <<'CUTS'
ouverture 1.5 anime 1.2
barre 1.5 sol 0.4
proximite 1.5 fait 1.4
sac 0 journee-feu 2.0
journee-feu 2.5 semaine 1.2
CUTS
# shellcheck disable=SC2086
ffmpeg -nostdin -y -loglevel error $inputs -filter_complex \
  "${chain}concat=n=$k:v=1:a=0,crop=1600:950:0:0,fps=12,scale=800:-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" \
  "$docs/tadidy.gif"

for f in tadidy.mp4 tadidy-poster.png mois.png tadidy.gif; do
  [ -s "$docs/$f" ] || { echo "record: $docs/$f is missing" >&2; exit 1; }
  echo "$docs/$f"
done
