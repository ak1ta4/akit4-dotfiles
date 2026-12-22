import QtQuick
import Quickshell
import Quickshell.Io
import "./components"

ShellRoot {
    id: root

    property bool clankerOpen: false
    property bool calendarOpen: false
    property bool powerOpen: false

    readonly property var primaryScreen: SystemService.resolvePrimaryScreen(Quickshell.screens)

    function closeAllPopups() {
        clankerOpen = false;
        calendarOpen = false;
        powerOpen = false;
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

    // IPC endpoints used by scripts/clanker-toggle.sh & scripts/theme-apply.sh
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
        target: "theme"
        function reload(): void {
            Theme.reload();
        }
    }

    // Flat OLED top bar — strictly on primary 4K monitor only (NO notch)
    Bar {
        targetScreen: root.primaryScreen
        clankerOpen: root.clankerOpen
        calendarOpen: root.calendarOpen
        powerOpen: root.powerOpen
        onClankerRequested: root.toggleClanker()
        onCalendarRequested: root.toggleCalendar()
        onPowerRequested: root.togglePower()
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

    // Compact power menu dropdown
    PowerMenu {
        targetScreen: root.primaryScreen
        shown: root.powerOpen
        onCloseRequested: root.powerOpen = false
    }
}
