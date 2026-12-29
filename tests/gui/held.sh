#!/bin/sh
# A picture whose file can't be opened yet (a virus scanner checks new downloads first, a network
# drive is asleep): the window comes up and keeps answering, the picture shows once the file is
# let go, and closing the window ends uqview even while the file is still held.
# Needs: xorg-server-xvfb, xdotool, imagemagick, a C compiler.
#
#   sh tests/gui/held.sh PATH_TO_UQVIEW
set -eu
bin=${1:?usage: held.sh PATH_TO_UQVIEW}
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -f "$work/hold"; kill $(jobs -p) 2>/dev/null || true; rm -rf "$work"' EXIT

export HOME="$work/home" XDG_CONFIG_HOME="$work/home/.config" XDG_RUNTIME_DIR="$work/rt"
export UQVIEW_CONFIG="$work/uqview.toml" HOLD="$work/hold"
export DISPLAY=:95 QT_QPA_PLATFORM=xcb QT_FORCE_STDERR_LOGGING=1 QT_QUICK_BACKEND=software LC_ALL=C.UTF-8
mkdir -p "$HOME" "$XDG_RUNTIME_DIR" "$work/one" "$work/two"
chmod 700 "$XDG_RUNTIME_DIR"
magick -size 640x400 xc:'#46a758' "$work/one/held.jpg"
magick -size 640x400 xc:'#e5484d' "$work/two/free.png"
cc -shared -fPIC -o "$work/slow.so" "$here/slow-open.c" -ldl

fail() { echo "FAIL: $*"; echo "--- uqview's output"; cat "$work/log"* 2>/dev/null; exit 1; }
wait_for() { # seconds, description, command...
    t=$1; what=$2; shift 2
    i=0
    until "$@" >/dev/null 2>&1; do
        i=$((i + 1)); [ $i -lt $((t * 4)) ] || fail "$what"; sleep 0.25
    done
}
# Whether the middle of the view is mostly green (or red).
more() { [ "$(import -window root -crop 1x1+600+300 -format "%[fx:($1-$2)>0.2]" info:)" = 1 ]; }
green() { more g r; }
red() { more r g; }
gone() { ! kill -0 "$pid" 2>/dev/null; }
view() { LD_PRELOAD="$work/slow.so" "$bin" "$1" >>"$work/log" 2>&1 & pid=$!; }
# F1 opens the shortcuts list, which only a window that still answers does.
answers() {
    before=$(import -window root -format '%#' info:)
    xdotool key F1
    sleep 1
    [ "$before" != "$(import -window root -format '%#' info:)" ] || return 1
    xdotool key Escape
    sleep 0.5
}

Xvfb :95 -noreset -screen 0 1280x800x24 >/dev/null 2>&1 &
sleep 1

# 1. Held from the start: the window opens, answers, and shows the picture when it may.
touch "$HOLD"
view "$work/one/held.jpg"
wait_for 15 "the window opens while the picture is held" xdotool search --name "held.jpg"
sleep 3
xdotool mousemove 600 400 click 1
answers || fail "the window doesn't answer while the picture is held"
rm "$HOLD"
wait_for 10 "the picture shows once it is let go" green
echo "ok: a held picture leaves the window working and shows when let go"
xdotool key q
wait_for 5 "uqview ends" gone

# 2. Held in a new tab of a window that is open: that window keeps answering.
view "$work/two/free.png"
wait_for 15 "the window opens" red
touch "$HOLD"
"$bin" "$work/one/held.jpg" >>"$work/log" 2>&1
wait_for 5 "the held picture gets its tab" xdotool search --name "held.jpg"
sleep 1
answers || fail "an open window stops answering when it is given a held picture"
echo "ok: a held picture in a new tab leaves the window working"

# 3. Closed while still held: uqview ends, and the next picture gets a window of its own.
xdotool key q
wait_for 6 "uqview ends although the picture is held" gone
view "$work/two/free.png"
wait_for 15 "the next picture opens" red
echo "ok: closing ends uqview while the picture is held"

if grep -E "ReferenceError|TypeError|Unable to assign|is not a type|is not installed|Cannot assign" "$work"/log*; then
    fail "QML errors in the log"
fi
echo "held test passed"
