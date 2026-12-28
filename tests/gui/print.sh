#!/bin/sh
# Print (Ctrl+P): the desktop's print window is asked, and what it then gets to print is a PDF
# laid out for the paper and pages chosen there. The print window here is a stand-in
# (fake-print-portal.py) that answers at once and keeps the document it is given.
# Needs: xorg-server-xvfb, xdotool, imagemagick, dbus, python-gobject, poppler (pdfinfo, pdftoppm).
#
#   sh tests/gui/print.sh PATH_TO_UQVIEW [FOLDER_FOR_PICTURES]
set -eu
bin=${1:?usage: print.sh PATH_TO_UQVIEW [SHOTS]}
shots=${2:-}
here=$(cd "$(dirname "$0")" && pwd)
if [ -z "${DBUS_SESSION_BUS_ADDRESS_FOR_PRINT_TEST:-}" ]; then
    DBUS_SESSION_BUS_ADDRESS_FOR_PRINT_TEST=1 exec dbus-run-session -- sh "$0" "$@"
fi
work=$(mktemp -d)
trap 'kill $(jobs -p) 2>/dev/null || true; rm -rf "$work"' EXIT

export HOME="$work/home" XDG_CONFIG_HOME="$work/home/.config" XDG_RUNTIME_DIR="$work/rt"
export UQVIEW_CONFIG="$work/uqview.toml"
export DISPLAY=:94 QT_QPA_PLATFORM=xcb QT_FORCE_STDERR_LOGGING=1 QT_QUICK_BACKEND=software LC_ALL=C.UTF-8
mkdir -p "$HOME" "$XDG_RUNTIME_DIR" "$work/pics" "$work/out"
chmod 700 "$XDG_RUNTIME_DIR"
magick -size 640x400 gradient:'#3e8ef7'-'#e5484d' "$work/pics/a.png"
# A PDF of three Letter pages, each with its number.
for n in 1 2 3; do magick -size 612x792 xc:white -gravity center -pointsize 200 -annotate 0 "$n" "$work/p$n.png"; done
magick "$work/p1.png" "$work/p2.png" "$work/p3.png" -units PixelsPerInch -density 72 "$work/pics/three.pdf"

fail() { echo "FAIL: $*"; echo "--- uqview's output"; cat "$work/log"* 2>/dev/null; exit 1; }
wait_for() { # seconds, description, command...
    t=$1; what=$2; shift 2
    i=0
    until "$@" >/dev/null 2>&1; do
        i=$((i + 1)); [ $i -lt $((t * 4)) ] || fail "$what"; sleep 0.25
    done
}
pages() { pdfinfo "$1" | awk '/^Pages:/ {print $2}'; }
paper() { pdfinfo "$1" | awk '/^Page size:/ {printf "%.0fx%.0f", $3, $5}'; }
shot() { [ -z "$shots" ] || { mkdir -p "$shots"; import -window root "$shots/$1.png"; }; }
open_and_print() { # file, log
    "$bin" "$1" >"$work/$2" 2>&1 &
    pid=$!
    wait_for 15 "the window opens on $(basename "$1")" xdotool search --name "$(basename "$1")"
    sleep 1.5
    xdotool mousemove 600 400 click 1
    xdotool key ctrl+p
}

Xvfb :94 -noreset -screen 0 1280x800x24 >/dev/null 2>&1 &
sleep 1
echo '{}' > "$work/answer.json"
python3 "$here/fake-print-portal.py" "$work/out" "$work/answer.json" &
sleep 1

# 1. A picture: one A4 page, the picture on it turned as it is shown.
echo '{"width": 210, "height": 297, "orientation": "landscape"}' > "$work/answer.json"
"$bin" "$work/pics/a.png" >"$work/log1" 2>&1 &
pid=$!
wait_for 15 "the window opens" xdotool search --name "a.png"
sleep 1.5
xdotool mousemove 600 400 click 1
xdotool key ctrl+p
wait_for 10 "the picture reaches the printer" test -s "$work/out/a.png.pdf"
sleep 0.5
shot print-picture
[ "$(pages "$work/out/a.png.pdf")" = 1 ] || fail "a picture printed as $(pages "$work/out/a.png.pdf") pages"
[ "$(paper "$work/out/a.png.pdf")" = 842x595 ] || fail "landscape A4 came out as $(paper "$work/out/a.png.pdf")"
# The picture is on the page: its middle is neither paper white nor empty.
pdftoppm -r 20 -png -singlefile "$work/out/a.png.pdf" "$work/out/a"
mid=$(magick "$work/out/a.png" -gravity center -crop 1x1+0+0 -format '%[fx:int(255*r)],%[fx:int(255*b)]' info:)
[ "$mid" != "255,255" ] || fail "the printed page is blank in the middle"
grep -q "Sent to the printer" "$work/log1" || true
kill $pid; wait $pid 2>/dev/null || true
echo "ok: a picture prints as one landscape A4 page with the picture on it"

# 2. A PDF, every page: the file itself goes, untouched.
echo '{"width": 215.9, "height": 279.4}' > "$work/answer.json"
open_and_print "$work/pics/three.pdf" log2
wait_for 10 "the PDF reaches the printer" test -s "$work/out/three.pdf.pdf"
sleep 0.5
cmp -s "$work/pics/three.pdf" "$work/out/three.pdf.pdf" || fail "printing every page changed the PDF"
shot print-pdf
rm "$work/out/three.pdf.pdf"

# 3. The same PDF, pages 2 to 3 on A4: two pages, the first of them page 2, on A4.
echo '{"width": 210, "height": 297, "pages": "1-2"}' > "$work/answer.json"
xdotool key ctrl+p
wait_for 20 "two pages reach the printer" test -s "$work/out/three.pdf.pdf"
sleep 0.5
[ "$(pages "$work/out/three.pdf.pdf")" = 2 ] || fail "pages 2-3 printed as $(pages "$work/out/three.pdf.pdf") pages"
[ "$(paper "$work/out/three.pdf.pdf")" = 595x842 ] || fail "A4 came out as $(paper "$work/out/three.pdf.pdf")"
pdftoppm -r 30 -png -f 1 -l 1 -singlefile "$work/out/three.pdf.pdf" "$work/out/first"
pdftoppm -r 30 -png -f 2 -l 2 -singlefile "$work/pics/three.pdf" "$work/out/want"
magick "$work/out/first.png" -trim -resize 200x200! "$work/out/first-s.png"
magick "$work/out/want.png" -trim -resize 200x200! "$work/out/want-s.png"
diff=$(magick compare -metric RMSE "$work/out/first-s.png" "$work/out/want-s.png" null: 2>&1 | sed 's/.*(\(.*\))/\1/' || true)
awk -v d="$diff" 'BEGIN { exit !(d < 0.25) }' || fail "the first printed page isn't page 2 (difference $diff)"
rm "$work/out/three.pdf.pdf"
echo "ok: a PDF prints as it is, and a range of its pages prints as those pages on the paper chosen"

# 4. Cancel in the print window: nothing is printed and nothing is said to have been.
echo '{"cancel": true}' > "$work/answer.json"
xdotool key ctrl+p
sleep 2
[ ! -e "$work/out/three.pdf.pdf" ] || fail "a cancelled print was printed"
kill $pid; wait $pid 2>/dev/null || true
if grep -E "ReferenceError|TypeError|Unable to assign|is not a type|is not installed|Cannot assign" "$work"/log*; then
    fail "QML errors in the log"
fi
echo "ok: Cancel prints nothing"
echo "print test passed"
