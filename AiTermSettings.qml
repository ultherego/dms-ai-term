import QtQuick
import Quickshell
import qs.Common
import qs.Widgets
import qs.Modules.Plugins
import qs.DCommon.Widgets
import "gap.js" as Gap

// Texts are English terms translated through translations/<locale>.json
// (DMS picks the system locale).
PluginSettings {
    id: root
    pluginId: "aiTerm"

    StyledText {
        width: parent.width
        text: I18n.trFor("aiTerm", "A drop-down terminal drawn by DMS, running Claude Code by default. Toggle: dms ipc call plugins toggle aiTerm (bind it to a key in your compositor). Drag the sides and the bottom edge to resize it (the top edge when the window is at the bottom).")
        wrapMode: Text.WordWrap
        color: Theme.surfaceVariantText
    }

    StringSetting {
        settingKey: "command"
        label: I18n.trFor("aiTerm", "Command")
        description: I18n.trFor("aiTerm", "Program started in the window, with arguments separated by spaces (no shell, no quotes). Empty: claude. ~/.local/bin is searched before PATH. Takes effect at the next start.")
        placeholder: "claude"
        defaultValue: ""
    }

    ToggleSetting {
        settingKey: "continueLast"
        label: I18n.trFor("aiTerm", "Continue the last conversation (claude -c)")
        description: I18n.trFor("aiTerm", "Only when the command is claude. Off: every start is a new conversation. Do not turn it on while the same conversation is open in another terminal.")
        defaultValue: false
    }

    SliderSetting {
        settingKey: "opacity"
        label: I18n.trFor("aiTerm", "Background opacity")
        defaultValue: 98
        minimum: 50
        maximum: 100
        unit: "%"
    }

    StringSetting {
        settingKey: "fontFamily"
        label: I18n.trFor("aiTerm", "Font")
        description: I18n.trFor("aiTerm", "Empty: the system monospace font (fontconfig monospace).")
        placeholder: "monospace"
        defaultValue: ""
    }

    SliderSetting {
        settingKey: "fontSize"
        label: I18n.trFor("aiTerm", "Font size")
        defaultValue: 12
        minimum: 8
        maximum: 24
        unit: "pt"
    }

    SelectionSetting {
        id: positionSetting
        settingKey: "position"
        label: I18n.trFor("aiTerm", "Position")
        description: I18n.trFor("aiTerm", "Screen edge the window slides in from. Resize it by dragging the edge away from the screen edge.")
        options: [
            { label: I18n.trFor("aiTerm", "Top"), value: "top" },
            { label: I18n.trFor("aiTerm", "Bottom"), value: "bottom" }
        ]
        defaultValue: "top"
    }

    ToggleSetting {
        id: gapAutoToggle
        settingKey: "gapAuto"
        label: I18n.trFor("aiTerm", "Distance from the bar and dock from DMS")
        description: I18n.trFor("aiTerm", "On: the same gap DMS gives plugin popouts (bar settings → popup gaps of the bar on that edge). Off: the distance set below.")
        defaultValue: true
    }

    SliderSetting {
        visible: !gapAutoToggle.value
        settingKey: "gap"
        label: I18n.trFor("aiTerm", "Distance from the bar and dock")
        // Until moved, the gap the window uses with the setting above on.
        defaultValue: Gap.barGap(SettingsData, positionSetting.value === "bottom", null)
        minimum: 0
        maximum: 64
        unit: "px"
    }

    ToggleSetting {
        id: borderToggle
        settingKey: "border"
        label: I18n.trFor("aiTerm", "Border")
        description: I18n.trFor("aiTerm", "In the DMS theme colors of window borders: the accent color while the window has the keyboard, the outline color otherwise.")
        defaultValue: false
    }

    SliderSetting {
        visible: borderToggle.value
        settingKey: "borderWidth"
        label: I18n.trFor("aiTerm", "Border width")
        defaultValue: 2
        minimum: 1
        maximum: 6
        unit: "px"
    }

    ToggleSetting {
        settingKey: "shadow"
        label: I18n.trFor("aiTerm", "Shadow")
        description: I18n.trFor("aiTerm", "The DMS shadow (Theme: elevation). Not drawn when shadows are off in DMS.")
        defaultValue: true
    }

    StyledText {
        readonly property string dir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/ai-term/qml"
        readonly property bool on: (Quickshell.env("QML_IMPORT_PATH") || "").split(":").indexOf(dir) >= 0
        width: parent.width
        text: on ? I18n.trFor("aiTerm", "Terminal colors: from the DMS theme.")
                 : I18n.trFor("aiTerm", "Terminal colors: a built-in scheme. For the DMS theme colors run setup.sh from the plugin folder once and restart DMS (see README).")
        wrapMode: Text.WordWrap
        color: Theme.surfaceVariantText
    }

    DButton {
        text: I18n.trFor("aiTerm", "Restore defaults")
        iconName: "restart_alt"
        variant: "tonal"
        tooltipText: I18n.trFor("aiTerm", "Window size 1920×770, background opacity 98%, the system monospace font, 12 pt, top of the screen, distance from DMS, no border (width 2 px), shadow on. The command and continuing the conversation are not changed.")
        onClicked: {
            root.saveValue("opacity", 98);
            root.saveValue("fontFamily", "");
            root.saveValue("fontSize", 12);
            root.saveValue("position", "top");
            root.saveValue("gapAuto", true);
            root.saveValue("border", false);
            root.saveValue("borderWidth", 2);
            root.saveValue("shadow", true);
            root.saveValue("resetSize", Date.now());
        }
    }
}
