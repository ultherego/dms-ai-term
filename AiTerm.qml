// AI Term: a drop-down terminal drawn by DMS, running Claude Code by default
// (any program can be set). Works on every compositor DMS supports: the window
// is a layer-shell surface and the focused screen comes from CompositorService.
// Daemon: one layer window at the top or bottom center of the screen, shown and hidden
// by `dms ipc call plugins toggle aiTerm` (bound to a key in the compositor).
// The program keeps running while the window is hidden; after it exits, the
// next toggle starts it again.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QMLTermWidget
import qs.Common
import qs.Services
import qs.Modules.Plugins
import qs.DCommon.Widgets

PluginComponent {
    id: root

    // Settings (pluginData lacks keys that were never saved).
    readonly property real bgOpacity: (pluginData.opacity ?? 98) / 100
    // Empty = the system monospace font: the fontconfig "monospace" alias, which
    // Qt resolves the same way terminals and GTK/Qt apps do.
    readonly property string fontFamily: pluginData.fontFamily || "monospace"
    readonly property int fontSize: pluginData.fontSize ?? defaultFontSize
    readonly property int defaultFontSize: 12
    readonly property int minFontSize: 8
    readonly property int maxFontSize: 24

    // Zoom keys change the font-size setting, so the settings slider follows.
    function setFontSize(size) {
        const v = Math.max(minFontSize, Math.min(maxFontSize, size));
        if (v !== fontSize) PluginService.savePluginData(pluginId, "fontSize", v);
    }
    // Program and arguments, split on whitespace into argv (no shell).
    readonly property var commandArgv: {
        const a = String(pluginData.command || "").trim().split(/\s+/).filter(x => x.length > 0);
        return a.length > 0 ? a : ["claude"];
    }
    readonly property string programName: commandArgv[0].split("/").pop()
    readonly property bool isClaude: programName === "claude"
    // Claude Code only. Off by default: two `claude -c` processes on the same
    // conversation (e.g. here and in another terminal) would write to one file.
    readonly property bool continueLast: isClaude && (pluginData.continueLast ?? false)
        && commandArgv.indexOf("-c") < 0 && commandArgv.indexOf("--continue") < 0

    // Screen edge: "top" (under the bar) or "bottom" (above the dock).
    readonly property bool atBottom: pluginData.position === "bottom"
    // Distance from the bar or dock: by default the one DMS gives plugin popouts.
    readonly property bool gapAuto: pluginData.gapAuto ?? true
    readonly property int gapCustom: pluginData.gap ?? dmsGap
    // Border in the window-border colors DMS gives the compositor
    // (active = primary, inactive = outline); follows the keyboard focus.
    readonly property bool borderOn: pluginData.border ?? false
    readonly property int borderWidth: pluginData.borderWidth ?? 2
    // Shadow: when on, its look and the global switch come from DMS
    // (Theme → elevation, popout shadows).
    readonly property bool shadowOn: pluginData.shadow ?? true

    // Terminal colors from the DMS theme: the 16-color terminal palette DMS
    // generates (Theme.dank16, the same one it writes for kitty, ghostty, foot…)
    // and the theme background and text, written as a Konsole scheme.
    // QMLTermWidget reads schemes only from <QML import path>/QMLTermWidget/color-schemes,
    // so the DMS process needs our directory in QML_IMPORT_PATH (setup.sh).
    // Without it a built-in scheme is used (the background still comes from DMS).
    readonly property string home: Quickshell.env("HOME")
    readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || (home + "/.local/state")
    readonly property string qmlDir: stateHome + "/ai-term/qml"
    readonly property string schemeDir: qmlDir + "/QMLTermWidget/color-schemes"
    readonly property bool customSchemes: (Quickshell.env("QML_IMPORT_PATH") || "").split(":").indexOf(qmlDir) >= 0
    readonly property string fallbackScheme: Theme.isLightMode ? "BlackOnWhite" : "WhiteOnBlack"
    property string customName: ""
    property color customBg: "#000000"
    readonly property string schemeName: customName || fallbackScheme
    // Background color of the scheme in use, removed from cells by the shader.
    readonly property color schemeBg: customName ? customBg : (Theme.isLightMode ? "#ffffff" : "#000000")
    property string pendingName: ""
    property color pendingBg: "#000000"

    FileView {
        id: schemeOut
        blockWrites: false
        atomicWrites: true
        onSaved: {
            root.customName = root.pendingName;
            root.customBg = root.pendingBg;
            cleanup.running = true;
        }
    }
    // Old schemes (the name depends on the content: the widget caches schemes by name).
    Process {
        id: cleanup
        command: ["find", root.schemeDir, "-name", "Dms-*.colorscheme",
                  "!", "-name", root.schemeName + ".colorscheme", "-delete"]
    }

    function hex(c) {
        const q = Qt.tint(c, "transparent");  // string or color -> color
        const h = v => ("0" + Math.round(v * 255).toString(16)).slice(-2);
        return h(q.r) + h(q.g) + h(q.b);
    }

    // Scheme text, rebuilt whenever the DMS theme changes; "" = no palette.
    readonly property string schemeText: {
        const pal = Theme.dank16?.["default"];
        if (!customSchemes || !pal || !pal.color0) return "";
        const bg = hex(Theme.background);
        const fg = hex(Theme.surfaceText);
        const rgb = h => parseInt(h.slice(0, 2), 16) + "," + parseInt(h.slice(2, 4), 16) + "," + parseInt(h.slice(4, 6), 16);
        let out = "";
        const sec = (n, h, bold) => { out += "[" + n + "]\nBold=" + bold + "\nColor=" + rgb(h) + "\nTransparency=false\n\n"; };
        sec("Background", bg, false);
        sec("BackgroundIntense", bg, true);
        sec("Foreground", fg, false);
        sec("ForegroundIntense", fg, true);
        for (let i = 0; i < 8; i++) {
            const n = pal["color" + i] ? hex(pal["color" + i]) : fg;
            sec("Color" + i, n, false);
            sec("Color" + i + "Intense", pal["color" + (i + 8)] ? hex(pal["color" + (i + 8)]) : n, true);
        }
        out += "[General]\nDescription=DMS\nOpacity=1\n";
        return out;
    }
    onSchemeTextChanged: Qt.callLater(writeScheme)

    function writeScheme() {
        if (!schemeText) {
            customName = "";
            return;
        }
        const name = "Dms-" + Qt.md5(schemeText).slice(0, 8);
        if (name === customName) return;
        pendingName = name;
        pendingBg = Theme.background;
        schemeOut.path = schemeDir + "/" + name + ".colorscheme";
        schemeOut.setText(schemeText);
    }

    // Window size (logical px), kept in the plugin state.
    readonly property int defaultWidth: 1920
    readonly property int defaultHeight: 770
    property int termWidth: defaultWidth
    property int termHeight: defaultHeight
    readonly property int minWidth: 640
    readonly property int minHeight: 300
    // Highest window that fits the screen next to the gap and the shadow room.
    readonly property int maxHeight: Math.max(minHeight, (panel.screen?.height ?? 1440) - 40 - shadowRoom - edgeGap)
    readonly property int shownHeight: Math.min(termHeight, maxHeight)

    property bool shown: false
    property bool running: false
    // The window stays mapped while the hide animation runs.
    property bool mapped: false
    // 0 = hidden past the screen edge, 1 = fully shown.
    property real reveal: 0
    Behavior on reveal {
        NumberAnimation { duration: Theme.mediumDuration; easing.type: Theme.emphasizedEasing }
    }
    onRevealChanged: if (reveal === 0 && !shown) mapped = false

    // Title set by the program (Claude Code: task name, a spinner while it works).
    property string termTitle: ""
    readonly property bool termFocused: termLoader.item?.activeFocus ?? false
    readonly property int titleHeight: Theme.iconSizeSmall + Theme.spacingM
    // Room on the side away from the screen edge, for the shadow.
    readonly property int shadowRoom: Theme.spacingXL + Theme.spacingS
    // Grab areas for resizing: along the edges and at the corners.
    readonly property int resizeEdge: Theme.spacingS
    readonly property int resizeCorner: Theme.spacingM
    // The popout gap DMS uses (DPopoutHost._popupGapValue): from the settings of
    // the bar on this screen edge, else of the primary bar (popup gaps: auto =
    // the bar spacing, at least 4; or the manual value). The bar and a dock that
    // is not auto-hidden reserve their space, so the compositor already keeps the
    // window clear of them and only this gap is added.
    readonly property int dmsGap: {
        const pos = atBottom ? SettingsData.Position.Bottom : SettingsData.Position.Top;
        const scr = panel.screen;
        const bars = SettingsData.getBarKindConfigs();
        const bar = bars.find(b => b.enabled && (b.visible ?? true) && b.position === pos
                                   && scr && SettingsData.barConfigCoversScreen(b, scr))
                    ?? SettingsData.getPrimaryBarConfig();
        if (!bar) return 4;
        return Math.round((bar.popupGapsAuto ?? true) ? Math.max(4, bar.spacing ?? 4) : (bar.popupGapsManual ?? 4));
    }
    readonly property int edgeGap: gapAuto ? dmsGap : gapCustom
    // The terminal is created only once the window is visible and laid out:
    // created at zero width it later drew only the first column.
    property bool termReady: false

    Component.onCompleted: {
        Qt.callLater(writeScheme);
        termWidth = pluginService?.loadPluginState(pluginId, "width", defaultWidth) ?? defaultWidth;
        termHeight = pluginService?.loadPluginState(pluginId, "height", defaultHeight) ?? defaultHeight;
    }
    onPluginServiceChanged: if (pluginService) {
        termWidth = pluginService.loadPluginState(pluginId, "width", termWidth);
        termHeight = pluginService.loadPluginState(pluginId, "height", termHeight);
    }

    // "Restore defaults" in the settings saves a resetSize timestamp. A stamp
    // newer than the last handled one (state lastReset) restores the size;
    // the comparison prevents a reset on every DMS start.
    readonly property real resetStamp: pluginData.resetSize ?? 0
    onResetStampChanged: {
        if (!pluginService || resetStamp <= pluginService.loadPluginState(pluginId, "lastReset", 0)) return;
        pluginService.savePluginState(pluginId, "lastReset", resetStamp);
        termWidth = defaultWidth;
        termHeight = defaultHeight;
        saveSize();
    }

    function saveSize() {
        pluginService?.savePluginState(pluginId, "width", termWidth);
        pluginService?.savePluginState(pluginId, "height", termHeight);
    }

    // Edge dragging: global positions, because the window grows under the pointer.
    property point dragStart
    property int dragW: 0
    property int dragH: 0
    function resizeStart(area, m) {
        dragStart = area.mapToGlobal(m.x, m.y);
        dragW = Math.min(termWidth, panel.width - 2 * edgeGap);
        dragH = shownHeight;
    }
    // dirY: 1 = the bottom edge (window at the top), -1 = the top edge (window at the bottom).
    function resizeMove(area, m, dirX, dirY) {
        if (!area.pressed) return;
        const p = area.mapToGlobal(m.x, m.y);
        if (dirX !== 0)
            termWidth = Math.max(minWidth, Math.min(panel.width - 2 * edgeGap, dragW + 2 * dirX * (p.x - dragStart.x)));
        if (dirY !== 0)
            termHeight = Math.max(minHeight, Math.min(maxHeight, dragH + dirY * (p.y - dragStart.y)));
    }

    function screenByName(name) {
        for (let i = 0; i < Quickshell.screens.length; i++)
            if (Quickshell.screens[i].name === name) return Quickshell.screens[i];
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
    }

    // Called by `dms ipc call plugins toggle aiTerm`.
    // Visible on the focused monitor -> hide; hidden or on another one -> show here.
    function toggle() {
        const target = screenByName(CompositorService.getFocusedScreenName());
        if (shown && panel.screen === target) {
            shown = false;
            reveal = 0;
            return;
        }
        panel.screen = target;
        mapped = true;
        shown = true;
        running = true;
        reveal = 1;
        Qt.callLater(() => termLoader.item?.forceActiveFocus());
    }

    PanelWindow {
        id: panel

        visible: root.mapped
        color: "transparent"
        anchors.top: !root.atBottom
        anchors.bottom: root.atBottom
        anchors.left: true
        anchors.right: true
        implicitHeight: root.edgeGap + root.shownHeight + root.shadowRoom
        // Clicks outside the terminal go to the windows underneath.
        mask: Region { item: frame }

        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "dms:ai-term"
        WlrLayershell.exclusiveZone: 0
        // On demand: the terminal gets the keyboard when shown or clicked, and
        // gives it back when another window is clicked.
        WlrLayershell.keyboardFocus: root.shown ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        onVisibleChanged: if (visible) {
            readyTimer.restart();
            repaintTimer.restart();
        }
        Timer {
            id: readyTimer
            interval: 50
            onTriggered: root.termReady = true
        }
        // After showing again (a new surface) repaint everything and take focus.
        Timer {
            id: repaintTimer
            interval: 120
            onTriggered: {
                const t = termLoader.item;
                if (!t) return;
                t.update();
                t.forceActiveFocus();
            }
        }

        Item {
            id: frame
            // A hidden window has width 0: the terminal would shrink to one column
            // and Claude would reflow into it. The size must not follow it.
            width: panel.width > root.minWidth ? Math.min(root.termWidth, panel.width - 2 * root.edgeGap) : root.termWidth
            height: root.shownHeight
            // Always centered horizontally, whatever the width.
            x: Math.round((panel.width - width) / 2)
            // The gap is on the screen-edge side, the shadow room on the other.
            y: root.atBottom ? root.shadowRoom : root.edgeGap

            // Everything visible slides in from the screen edge; the frame (input
            // region and resize handles) stays in place.
            Item {
                id: card
                width: parent.width
                height: parent.height
                y: (root.atBottom ? 1 : -1) * (1 - root.reveal) * (height + root.shadowRoom + root.edgeGap)
                opacity: root.reveal

                readonly property color base: Theme.background

                // Background, optional shadow and optional border in one shader.
                ElevationShadow {
                    anchors.fill: parent
                    level: Theme.elevationLevel3
                    targetRadius: Theme.cornerRadius
                    targetColor: Qt.rgba(card.base.r, card.base.g, card.base.b, root.bgOpacity)
                    shadowEnabled: root.shadowOn && Theme.elevationEnabled && SettingsData.popoutElevationEnabled
                    borderWidth: root.borderOn ? root.borderWidth : 0
                    borderColor: root.termFocused ? Theme.primary : Theme.outline
                    Behavior on borderColor {
                        ColorAnimation { duration: Theme.shortDuration }
                    }
                }

                // Focus also shows in the title-bar icon color (border or not).

                // Title bar: icon and the title set by Claude Code.
                Row {
                    anchors { left: parent.left; right: parent.right; top: parent.top }
                    anchors.leftMargin: Theme.spacingM
                    anchors.rightMargin: Theme.spacingM
                    height: root.titleHeight
                    spacing: Theme.spacingS

                    DIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "terminal"
                        size: Theme.iconSizeSmall
                        color: root.termFocused ? Theme.primary : Theme.surfaceVariantText
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - Theme.iconSizeSmall - parent.spacing
                        text: root.termTitle || (root.isClaude ? "Claude Code" : root.programName)
                        elide: Text.ElideRight
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                    }
                }

                // Separator under the title bar.
                Rectangle {
                    anchors { left: parent.left; right: parent.right; top: parent.top }
                    anchors.leftMargin: Theme.spacingXXS
                    anchors.rightMargin: Theme.spacingXXS
                    anchors.topMargin: root.titleHeight
                    height: 1
                    color: Theme.outlineVariant
                }

                Loader {
                    id: termLoader
                    anchors.fill: parent
                    anchors.margins: Theme.spacingM
                    anchors.topMargin: root.titleHeight + Theme.spacingXS
                    active: root.running && root.termReady
                    sourceComponent: termComponent
                }
            }

            // Resizing: the sides change the width symmetrically (the center stays
            // at the screen center), the edge away from the screen edge the height,
            // its corners both.
            MouseArea { cursorShape: Qt.SizeHorCursor; width: root.resizeEdge
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom
                          topMargin: root.atBottom ? root.resizeCorner : 0; bottomMargin: root.atBottom ? 0 : root.resizeCorner }
                onPressed: (m) => root.resizeStart(this, m)
                onPositionChanged: (m) => root.resizeMove(this, m, -1, 0)
                onReleased: root.saveSize() }
            MouseArea { cursorShape: Qt.SizeHorCursor; width: root.resizeEdge
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom
                          topMargin: root.atBottom ? root.resizeCorner : 0; bottomMargin: root.atBottom ? 0 : root.resizeCorner }
                onPressed: (m) => root.resizeStart(this, m)
                onPositionChanged: (m) => root.resizeMove(this, m, 1, 0)
                onReleased: root.saveSize() }
            MouseArea { cursorShape: Qt.SizeVerCursor; height: root.resizeEdge
                x: root.resizeCorner; width: parent.width - 2 * root.resizeCorner
                y: root.atBottom ? 0 : parent.height - height
                onPressed: (m) => root.resizeStart(this, m)
                onPositionChanged: (m) => root.resizeMove(this, m, 0, root.atBottom ? -1 : 1)
                onReleased: root.saveSize() }
            MouseArea { cursorShape: root.atBottom ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor; width: root.resizeCorner; height: root.resizeCorner
                x: 0; y: root.atBottom ? 0 : parent.height - height
                onPressed: (m) => root.resizeStart(this, m)
                onPositionChanged: (m) => root.resizeMove(this, m, -1, root.atBottom ? -1 : 1)
                onReleased: root.saveSize() }
            MouseArea { cursorShape: root.atBottom ? Qt.SizeBDiagCursor : Qt.SizeFDiagCursor; width: root.resizeCorner; height: root.resizeCorner
                x: parent.width - width; y: root.atBottom ? 0 : parent.height - height
                onPressed: (m) => root.resizeStart(this, m)
                onPositionChanged: (m) => root.resizeMove(this, m, 1, root.atBottom ? -1 : 1)
                onReleased: root.saveSize() }
        }
    }

    Component {
        id: termComponent

        QMLTermWidget {
            id: term
            font.family: root.fontFamily
            font.pointSize: root.fontSize
            // The shader removes the cells' background (the scheme's background
            // color); the rectangle underneath gives color and opacity.
            colorScheme: root.schemeName
            blinkingCursor: false
            // setColorScheme sets fillColor to the scheme's opaque background.
            fillColor: "transparent"
            onColorSchemeChanged: {
                fillColor = "transparent";
                Qt.callLater(term.update);
            }

            layer.enabled: true
            layer.effect: ShaderEffect {
                property color keyColor: root.schemeBg
                property real tolerance: 0.01
                fragmentShader: Qt.resolvedUrl("shaders/colorkey.frag.qsb")
            }

            // Title set by the program (Claude Code: task name, spinner while working).
            // ignoreUnknownSignals: older widget builds have no title property.
            Connections {
                target: sess
                ignoreUnknownSignals: true
                function onTitleChanged() { root.termTitle = sess.title ?? ""; }
            }

            session: QMLTermSession {
                id: sess
                initialWorkingDirectory: root.home
                // env runs the program with ~/.local/bin (where the Claude Code
                // installer puts `claude`) in front of the PATH of the DMS process,
                // which may lack it. No multiplexer inside by default: zellij/tmux
                // capture shortcuts, and the widget has no kitty keyboard protocol.
                shellProgram: "/usr/bin/env"
                shellProgramArgs: ["PATH=" + root.home + "/.local/bin:" + (Quickshell.env("PATH") || "/usr/local/bin:/usr/bin:/bin"),
                                   "TERM=xterm-256color", "COLORTERM=truecolor"]
                                  .concat(root.commandArgv)
                                  .concat(root.continueLast ? ["-c"] : [])
                onFinished: {
                    root.shown = false;
                    root.reveal = 0;
                    root.running = false;
                    root.termReady = false;
                    root.termTitle = "";
                }
            }

            Keys.onPressed: (e) => {
                const shift = e.modifiers & Qt.ShiftModifier;
                const ctrl = e.modifiers & Qt.ControlModifier;
                if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && shift && !ctrl) {
                    // The keytab sends "\EOM" (keypad Enter) and the widget has no
                    // kitty keyboard protocol, so Shift+Enter cannot be told apart.
                    // Claude Code takes ESC+CR as a newline; other TUIs (Codex,
                    // OpenCode…) take Ctrl+J (LF); in a shell LF runs the line like Enter.
                    sess.sendText(root.isClaude ? "\x1b\r" : "\n");
                    e.accepted = true;
                } else if (ctrl && shift && e.key === Qt.Key_V) {
                    term.pasteClipboard();
                    e.accepted = true;
                } else if (ctrl && shift && e.key === Qt.Key_C) {
                    term.copyClipboard();
                    e.accepted = true;
                } else if (ctrl && (e.key === Qt.Key_Equal || e.key === Qt.Key_Plus)) {
                    root.setFontSize(root.fontSize + 1);
                    e.accepted = true;
                } else if (ctrl && !shift && e.key === Qt.Key_Minus) {
                    // Ctrl+Shift+- (Ctrl+_, undo in Claude Code) still reaches the terminal.
                    root.setFontSize(root.fontSize - 1);
                    e.accepted = true;
                } else if (ctrl && !shift && e.key === Qt.Key_0) {
                    root.setFontSize(root.defaultFontSize);
                    e.accepted = true;
                }
            }

            // After a resize the widget repaints only parts: repaint everything.
            onWidthChanged: Qt.callLater(term.update)
            onHeightChanged: Qt.callLater(term.update)

            // Start after layout, so the pty gets the real size.
            Timer {
                running: true
                interval: 100
                onTriggered: {
                    sess.startShellProgram();
                    term.forceActiveFocus();
                    term.update();
                }
            }
        }
    }
}
