//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "./components"

ShellRoot {
    id: root

    property bool hubOpen: false
    property string hubTab: "resumen"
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
                if (root.hubOpen || root.powerOpen || root.shortcutsOpen || root.displayOpen || root.trayMenuOpen || root.clipboardOpen) {
                    root.closeAllPopups();
                }
            }
        }
    }

    function closeAllPopups() {
        hubOpen = false;
        powerOpen = false;
        shortcutsOpen = false;
        displayOpen = false;
        trayMenuOpen = false;
        clipboardOpen = false;
    }

    function toggleHub(tab) {
        const targetTab = tab || "resumen";
        const closing = hubOpen && hubTab === targetTab;
        closeAllPopups();
        if (!closing) {
            hubTab = targetTab;
            hubOpen = true;
        }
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
        target: "mado"
        function toggle(): void {
            root.toggleHub("resumen");
        }
        function openTab(tab: string): void {
            root.toggleHub(tab);
        }
        function close(): void {
            root.hubOpen = false;
        }
    }

    IpcHandler {
        target: "clanker"
        function toggle(): void {
            root.toggleHub("ialocal");
        }
        function close(): void {
            root.hubOpen = false;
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

    // Flat OLED top bar — strictly on primary 4K monitor only (Mado-inspired 3-island bar)
    Bar {
        targetScreen: root.primaryScreen
        hubOpen: root.hubOpen
        hubTab: root.hubTab
        powerOpen: root.powerOpen
        shortcutsOpen: root.shortcutsOpen
        displayOpen: root.displayOpen
        onHubRequested: tab => root.toggleHub(tab)
        onPowerRequested: root.togglePower()
        onShortcutsRequested: root.toggleShortcuts()
        onDisplayRequested: root.toggleDisplay()
        onTrayMenuRequested: (handle, title) => root.openTrayMenu(handle, title)
    }

    // Unified 7-Tab Mado OLED Control Center (Resumen, IA, IA Local, Sistema, Audio, Red, Mado)
    MadoHub {
        targetScreen: root.primaryScreen
        shown: root.hubOpen
        activeTab: root.hubTab
        onActiveTabChanged: root.hubTab = activeTab
        onCloseRequested: root.hubOpen = false
        onDisplayRequested: root.toggleDisplay()
        onShortcutsRequested: root.toggleShortcuts()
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

    // Mado-style power menu dropdown
    PowerMenu {
        targetScreen: root.primaryScreen
        shown: root.powerOpen
        onCloseRequested: root.powerOpen = false
        onSettingsRequested: root.toggleHub("mado")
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
