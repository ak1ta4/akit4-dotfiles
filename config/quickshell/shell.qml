//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "./components"

ShellRoot {
    id: root

    property bool clankerOpen: false
    property bool calendarOpen: false
    property bool powerOpen: false
    property bool shortcutsOpen: false
    property bool displayOpen: false
    property bool trayMenuOpen: false
    property var trayMenuHandle: null
    property string trayMenuTitle: ""
    property bool clipboardOpen: false

    readonly property var primaryScreen: SystemService.resolvePrimaryScreen(Quickshell.screens)

    // Auto-close popups only on workspace switch (never on mouse hover / follow_mouse activewindow)
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const n = event.name || "";
            if (n === "workspace") {
                if (root.clankerOpen || root.calendarOpen || root.powerOpen || root.shortcutsOpen || root.displayOpen || root.trayMenuOpen || root.clipboardOpen) {
                    root.closeAllPopups();
                }
            }
        }
    }

    function closeAllPopups() {
        clankerOpen = false;
        calendarOpen = false;
        powerOpen = false;
        shortcutsOpen = false;
        displayOpen = false;
        trayMenuOpen = false;
        clipboardOpen = false;
    }

    function toggleClipboard() {
        const next = !clipboardOpen;
        closeAllPopups();
        clipboardOpen = next;
    }

    function openTrayMenu(handle, title) {
        const same = trayMenuOpen && trayMenuHandle === handle;
        closeAllPopups();
        if (!same && handle) {
            trayMenuHandle = handle;
            trayMenuTitle = title || "";
            trayMenuOpen = true;
        }
    }

    function toggleClanker() {
        const next = !clankerOpen;
        closeAllPopups();
        clankerOpen = next;
        if (next) {
            SystemService.refreshAllClanker(false);
        }
    }

    function toggleCalendar() {
        const next = !calendarOpen;
        closeAllPopups();
        calendarOpen = next;
    }

    function togglePower() {
        const next = !powerOpen;
        closeAllPopups();
        powerOpen = next;
    }

    function toggleShortcuts() {
        const next = !shortcutsOpen;
        closeAllPopups();
        shortcutsOpen = next;
    }

    function toggleDisplay() {
        const next = !displayOpen;
        closeAllPopups();
        displayOpen = next;
        if (next) {
            SystemService.brightnessCommand("status");
        }
    }

    // IPC endpoints used by scripts/clanker-toggle.sh, scripts/theme-apply.sh & keybinds
    IpcHandler {
        target: "clanker"
        function toggle(): void {
            root.toggleClanker();
        }
        function close(): void {
            root.clankerOpen = false;
        }
    }

    IpcHandler {
        target: "shortcuts"
        function toggle(): void {
            root.toggleShortcuts();
        }
        function close(): void {
            root.shortcutsOpen = false;
        }
    }

    IpcHandler {
        target: "theme"
        function reload(): void {
            Theme.reload();
        }
    }

    IpcHandler {
        target: "alttab"
        function next(): void {
            alttabOverlay.step(1);
        }
        function prev(): void {
            alttabOverlay.step(-1);
        }
        function accept(): void {
            alttabOverlay.accept();
        }
        function cancel(): void {
            alttabOverlay.cancel();
        }
    }

    IpcHandler {
        target: "clipboard"
        function toggle(): void {
            root.toggleClipboard();
        }
        function close(): void {
            root.clipboardOpen = false;
        }
    }

    // 120 Hz click-through per-monitor brightness & warm-filter overlay
    ScreenDimmer {}

    // Flat OLED top bar — strictly on primary 4K monitor only (NO notch)
    Bar {
        targetScreen: root.primaryScreen
        clankerOpen: root.clankerOpen
        calendarOpen: root.calendarOpen
        powerOpen: root.powerOpen
        shortcutsOpen: root.shortcutsOpen
        displayOpen: root.displayOpen
        onClankerRequested: root.toggleClanker()
        onCalendarRequested: root.toggleCalendar()
        onPowerRequested: root.togglePower()
        onShortcutsRequested: root.toggleShortcuts()
        onDisplayRequested: root.toggleDisplay()
        onTrayMenuRequested: (handle, title) => root.openTrayMenu(handle, title)
    }

    // Animated Clanker IA dropdown
    ClankerPanel {
        targetScreen: root.primaryScreen
        shown: root.clankerOpen
        onCloseRequested: root.clankerOpen = false
    }

    // Compact animated calendar dropdown
    CalendarPopup {
        targetScreen: root.primaryScreen
        shown: root.calendarOpen
        onCloseRequested: root.calendarOpen = false
    }

    // Keybinds cheatsheet dropdown
    ShortcutsPopup {
        targetScreen: root.primaryScreen
        shown: root.shortcutsOpen
        onCloseRequested: root.shortcutsOpen = false
    }

    // Per-monitor brightness & contrast popup
    DisplayPopup {
        targetScreen: root.primaryScreen
        shown: root.displayOpen
        onCloseRequested: root.displayOpen = false
    }

    // Compact power menu dropdown
    PowerMenu {
        targetScreen: root.primaryScreen
        shown: root.powerOpen
        onCloseRequested: root.powerOpen = false
    }

    // OLED-themed SystemTray context menu dropdown
    TrayMenuPopup {
        targetScreen: root.primaryScreen
        shown: root.trayMenuOpen
        menuHandle: root.trayMenuHandle
        appTitle: root.trayMenuTitle
        onCloseRequested: root.trayMenuOpen = false
    }

    // Native 240 Hz GPU-accelerated Win+V clipboard history popup
    ClipboardPopup {
        targetScreen: root.primaryScreen
        shown: root.clipboardOpen
        onCloseRequested: root.clipboardOpen = false
    }

    // Native 120 Hz Windows-style Alt+Tab overlay
    AltTabOverlay {
        id: alttabOverlay
        targetScreen: root.primaryScreen
    }
}
