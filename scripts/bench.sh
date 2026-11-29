#!/bin/sh
# Run the frame time bench of Tadidy (scripts/bench.el) on a private Xvfb server.
# Usage: scripts/bench.sh OUT LABEL WxH SCALE EMACS ARGS...
# OUT gets the summary, WxH is the frame size in logical pixels and
# SCALE the scale factor of GTK (2 simulates a HiDPI screen).
set -eu
out=$1 label=$2 size=$3 scale=$4
shift 4

n=180
while [ -e /tmp/.X11-unix/X$n ] || [ -e /tmp/.X$n-lock ]; do
  n=$((n + 1))
  if [ $n -gt 199 ]; then
    echo "bench: no free display from :180 to :199" >&2
    exit 1
  fi
done

w=$((${size%x*} * scale)) h=$((${size#*x} * scale))
mkdir -p "$(dirname "$out")"
out=$(realpath "$out")
Xvfb :$n -screen 0 ${w}x${h}x24 -nolisten tcp >/dev/null 2>&1 &
xvfb=$!
trap 'kill $xvfb 2>/dev/null || true' EXIT
trap 'exit 130' INT TERM
i=0
until [ -e /tmp/.X11-unix/X$n ]; do
  kill -0 $xvfb 2>/dev/null || { echo "bench: Xvfb :$n does not start" >&2; exit 1; }
  i=$((i + 1))
  [ $i -lt 50 ] || { echo "bench: Xvfb :$n does not start" >&2; exit 1; }
  sleep 0.1
done

# Emacs is a pgtk build: without WAYLAND_DISPLAY and with GDK_BACKEND=x11,
# it opens on the private X server, not on the desktop.
env -u WAYLAND_DISPLAY GDK_BACKEND=x11 GDK_SCALE=$scale DISPLAY=:$n \
  BENCH_OUT="$out" BENCH_LABEL="$label" BENCH_SIZE="$size" \
  timeout 120 "$@" -l scripts/bench --eval "(run-with-timer 1 nil 'tadidy-bench)" \
  >/dev/null 2>&1 || { echo "bench: $label did not end (status $?)" >&2; exit 1; }
