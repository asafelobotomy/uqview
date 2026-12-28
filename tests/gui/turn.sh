#!/bin/sh
# Turning a picture and saving it: R then Ctrl+S writes a turned copy beside the picture, and
# with "markup_save overwrite" writes over the picture.
# Needs: xorg-server-xvfb, xdotool, imagemagick.
#
#   sh tests/gui/turn.sh PATH_TO_UQVIEW
set -eu
bin=${1:?usage: turn.sh PATH_TO_UQVIEW}
work=$(mktemp -d)
trap 'kill $(jobs -p) 2>/dev/null || true; rm -rf "$work"' EXIT

export HOME="$work/home" XDG_CONFIG_HOME="$work/home/.config" XDG_RUNTIME_DIR="$work/rt"
export UQVIEW_CONFIG="$work/uqview.toml"
export DISPLAY=:93 QT_QPA_PLATFORM=xcb QT_FORCE_STDERR_LOGGING=1 QT_QUICK_BACKEND=software LC_ALL=C.UTF-8
mkdir -p "$HOME" "$XDG_RUNTIME_DIR" "$work/pics"
chmod 700 "$XDG_RUNTIME_DIR"
magick -size 640x400 gradient:'#3e8ef7'-'#e5484d' "$work/pics/a.png"

fail() { echo "FAIL: $*"; echo "--- uqview's output"; cat "$work/log"* 2>/dev/null; exit 1; }
size() { magick identify -format '%wx%h' "$1"; }
wait_for() { # seconds, description, command...
    t=$1; what=$2; shift 2
    i=0
    until "$@" >/dev/null 2>&1; do
        i=$((i + 1)); [ $i -lt $((t * 4)) ] || fail "$what"; sleep 0.25
    done
}
is_size() { [ "$(size "$1")" = "$2" ]; }

Xvfb :93 -noreset -screen 0 1280x800x24 >/dev/null 2>&1 &
sleep 1

# 1. A turned copy; the picture itself stays as it was.
"$bin" "$work/pics/a.png" >"$work/log1" 2>&1 &
pid=$!
wait_for 15 "the window opens" xdotool search --name "a.png"
sleep 1
xdotool mousemove 600 400 click 1
xdotool key r
sleep 0.5
xdotool key ctrl+s
wait_for 5 "a turned copy is written" is_size "$work/pics/a-marked.png" 400x640
is_size "$work/pics/a.png" 640x400 || fail "the picture itself was changed: $(size "$work/pics/a.png")"
echo "ok: R and Ctrl+S wrote a turned copy"
kill $pid
wait $pid 2>/dev/null || true
rm "$work/pics/a-marked.png"

# 2. Set to write over the picture: the file is turned and shown as it is now, and the turn
#    is counted from nought again, so a second quarter turn brings back its first shape.
"$bin" config set markup_save overwrite >/dev/null
"$bin" "$work/pics/a.png" >"$work/log2" 2>&1 &
pid=$!
wait_for 15 "the window opens again" xdotool search --name "a.png"
sleep 1
xdotool mousemove 600 400 click 1
xdotool key shift+r
sleep 0.5
xdotool key ctrl+s
wait_for 5 "the picture is written turned" is_size "$work/pics/a.png" 400x640
sleep 1.5
# The view shows the file as it is now, upright and 400 wide: left of it is plain background
# (a grey), where the 640 wide picture it showed before had colour.
left=$(import -window root -crop 1x1+330+400 -colorspace HSL -format '%[fx:int(100*g)]' info:)
[ "$left" -lt 15 ] || fail "after the save the view still has the old shape (colour at the side: $left)"
xdotool key r
sleep 0.5
xdotool key ctrl+s
wait_for 5 "the second turn starts from the saved picture" is_size "$work/pics/a.png" 640x400
[ ! -e "$work/pics/a-marked.png" ] || fail "a copy was written although the setting says to write over"
kill $pid
echo "ok: with overwrite, the picture itself was turned, twice"

if grep -E "ReferenceError|TypeError|Unable to assign|is not a type|is not installed|Cannot assign" "$work"/log*; then
    fail "QML errors in the log"
fi
echo "turn test passed"
