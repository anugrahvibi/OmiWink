#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/cw.XXXXXX)
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/r" "$work/plugin"
chmod 700 "$work/r"
cp -r "$OMARCHY_PATH/shell/"{Ui,Commons} "$work/"
cp ./*.qml ./*.js ./*.py "$work/plugin/"
cp "tests/${1:-live}.qml" "$work/shell.qml"
export WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-wayland-1}"
[[ $WAYLAND_DISPLAY == /* ]] || export WAYLAND_DISPLAY="$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY"
export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}"
export PULSE_SERVER="${PULSE_SERVER:-unix:$XDG_RUNTIME_DIR/pulse/native}"
if [[ -d "$XDG_RUNTIME_DIR/hypr" ]]; then ln -s "$XDG_RUNTIME_DIR/hypr" "$work/r/hypr"; fi
export XDG_RUNTIME_DIR="$work/r" XDG_CACHE_HOME="$work/cache"
if [[ ${1:-} == widget ]]; then
  # Feed deterministic pointer events in the test instead of competing with live input.
  printf "import sys\nfor line in sys.stdin: pass\n" > "$work/plugin/omiwink_cursor_reader.py"
  timeout 18 qs -p "$work/shell.qml" --no-color > "$work/log" 2>&1 &
  runner=$!
  sleep 3
  qs -p "$work/shell.qml" ipc call anugrahvibi.omiwink status || { cat "$work/log"; wait "$runner"; exit 1; }
  wait "$runner"
  cat "$work/log"
  grep -q 'PASS widget' "$work/log"
else
  timeout 18 qs -p "$work/shell.qml" --no-color 2>&1 | tee "$work/log"
  grep -q 'PASS ' "$work/log"
fi
# QML exceptions inside a repeating timer do not stop later ticks.
if grep -Eq '(Error:|TypeError:|ReferenceError:|Failed to load configuration)' "$work/log"; then
  exit 1
fi
