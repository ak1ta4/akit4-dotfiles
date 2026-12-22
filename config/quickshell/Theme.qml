pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: theme

    // Active theme metadata (sakura OLED defaults)
    property string name: "sakura"
    property string label: "Sakura OLED"
    property string kanji: "桜"

    // Pure OLED palette (animated cleanly in consumers with Behavior on color)
    property color bg: "#000000"
    property color surface: "#050507"
    property color surfaceAlt: "#0d0b10"
    property color surfaceHover: "#17121a"
    property color ink: "#f2eef0"
    property color inkMuted: "#9c8f96"
    property color inkDim: "#5c5258"
    property color accent: "#f03a65"
    property color accentSoft: "#ff9eb5"
    property color accentDim: "#4d1223"
    property color border: "#2a1620"
    property color borderActive: "#f03a65"
    property color borderInactive: "#1c171b"
    property color ok: "#4ade80"
    property color warn: "#fbbf24"
    property color danger: "#fb7185"

    // Typography tokens
    property string fontMono: "JetBrainsMono Nerd Font"
    property string fontSans: "Inter"
    property string fontCjk: "Noto Sans CJK JP"

    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string themeCachePath: homeDir + "/.cache/cachyos-dotfiles/theme.json"
    readonly property string applyScript: homeDir + "/.local/bin/theme-apply.sh"

    property Process _reader: Process {
        id: readerProc
        command: ["cat", theme.themeCachePath]
        running: false
        stdout: SplitParser {
            onRead: data => {
                if (!data || data.trim().length === 0) return;
                try {
                    const obj = JSON.parse(data);
                    if (obj.name) theme.name = obj.name;
                    if (obj.label) theme.label = obj.label;
                    if (obj.kanji) theme.kanji = obj.kanji;
                    if (obj.colors) {
                        const c = obj.colors;
                        if (c.bg) theme.bg = c.bg;
                        if (c.surface) theme.surface = c.surface;
                        if (c.surface_alt) theme.surfaceAlt = c.surface_alt;
                        if (c.surface_hover) theme.surfaceHover = c.surface_hover;
                        if (c.ink) theme.ink = c.ink;
                        if (c.ink_muted) theme.inkMuted = c.ink_muted;
                        if (c.ink_dim) theme.inkDim = c.ink_dim;
                        if (c.accent) theme.accent = c.accent;
                        if (c.accent_soft) theme.accentSoft = c.accent_soft;
                        if (c.accent_dim) theme.accentDim = c.accent_dim;
                        if (c.border) theme.border = c.border;
                        if (c.border_active) theme.borderActive = c.border_active;
                        if (c.border_inactive) theme.borderInactive = c.border_inactive;
                        if (c.ok) theme.ok = c.ok;
                        if (c.warn) theme.warn = c.warn;
                        if (c.danger) theme.danger = c.danger;
                    }
                } catch (e) {
                    // Keep existing defaults if cache JSON is missing or partial
                }
            }
        }
    }

    property Process _switcher: Process {
        id: switcherProc
        command: [theme.applyScript, "next"]
        running: false
        onExited: (code, status) => {
            theme.reload();
        }
    }

    function reload() {
        if (!readerProc.running) {
            readerProc.running = true;
        }
    }

    function cycleNext() {
        if (!switcherProc.running) {
            switcherProc.running = true;
        }
    }

    Component.onCompleted: {
        reload();
    }
}
