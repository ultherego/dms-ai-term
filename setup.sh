#!/usr/bin/env bash
# One-time setup for terminal colors from the DMS theme (optional: without it
# the plugin works with a built-in color scheme).
#
# QMLTermWidget reads color schemes only from <QML import path>/QMLTermWidget/,
# so this script creates such a directory (the plugin writes its scheme there)
# and adds it to QML_IMPORT_PATH of the DMS process:
#   - DMS started by systemd (dms.service): a drop-in for the unit;
#   - DMS started by the compositor (e.g. `dms run` in Hyprland exec-once or
#     niri spawn-at-startup): prints the line to add to the compositor config.
# Then restart DMS.
#
# Undo: ./setup.sh --undo
set -eu

state="${XDG_STATE_HOME:-$HOME/.local/state}/ai-term"
qml="$state/qml"
dropin="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/dms.service.d/ai-term.conf"

uses_systemd() {
    # Not "systemctl cat": it fails while a loaded drop-in is gone from disk.
    command -v systemctl >/dev/null 2>&1 &&
        { systemctl --user is-enabled --quiet dms.service 2>/dev/null ||
          systemctl --user is-active --quiet dms.service 2>/dev/null; }
}

if [ "${1:-}" = "--undo" ]; then
    if [ -f "$dropin" ]; then
        rm -f "$dropin"
        systemctl --user daemon-reload
        echo "Removed $dropin"
    fi
    rm -rf "$state"
    echo "Removed $state"
    echo "If you added QML_IMPORT_PATH to your compositor config, remove that line."
    echo "Then restart DMS (dms restart, or log out and in)."
    exit 0
fi

# The widget takes its key layouts from the same directory as the schemes:
# link the installed ones.
qt_qml=""
if command -v qtpaths6 >/dev/null 2>&1; then
    qt_qml="$(qtpaths6 --query QT_INSTALL_QML 2>/dev/null || true)"
fi
kb=""
for d in "$qt_qml" /usr/lib/qt6/qml /usr/lib64/qt6/qml /usr/lib/*/qt6/qml; do
    if [ -n "$d" ] && [ -d "$d/QMLTermWidget/kb-layouts" ]; then
        kb="$d/QMLTermWidget/kb-layouts"
        break
    fi
done
if [ -z "$kb" ]; then
    echo "QMLTermWidget (Qt 6) not found: install qmltermwidget first." >&2
    exit 1
fi

mkdir -p "$qml/QMLTermWidget/color-schemes"
ln -sfn "$kb" "$qml/QMLTermWidget/kb-layouts"
echo "Created $qml"

if uses_systemd; then
    mkdir -p "$(dirname "$dropin")"
    printf '[Service]\nEnvironment=QML_IMPORT_PATH=%s\n' "$qml" > "$dropin"
    systemctl --user daemon-reload
    echo "Added QML_IMPORT_PATH to dms.service ($dropin)."
    echo "Now run: dms restart"
else
    echo "DMS is not run by systemd here. Add QML_IMPORT_PATH to the config of"
    echo "the compositor that starts DMS, then log out and in:"
    echo "  niri:     environment { QML_IMPORT_PATH \"$qml\"; }"
    echo "  Hyprland: env = QML_IMPORT_PATH,$qml"
    echo "  Sway:     run DMS as: env QML_IMPORT_PATH=$qml dms run"
fi
