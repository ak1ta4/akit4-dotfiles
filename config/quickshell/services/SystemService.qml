pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

QtObject {
    id: svc

    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string binDir: homeDir + "/.local/bin"
    readonly property string primaryMonitorFile: homeDir + "/.cache/cachyos-dotfiles/primary-monitor"

    // Primary monitor connector detected by scripts/monitor-detect.sh
    property string primaryMonitorName: ""

    // Active window title
    property string activeWindowTitle: ""

    // GPU telemetry (scripts/clanker-gpu.sh)
    property bool gpuAvailable: false
    property string gpuName: "GPU N/A"
    property int gpuVramUsedMb: 0
    property int gpuVramTotalMb: 0
    property int gpuVramPct: 0
    property int gpuUtilPct: 0
    property int gpuTempC: 0
    property int gpuPowerW: 0
    property string gpuReason: "Checking..."

    // Tintero local AI (scripts/clanker-tintero.sh)
    property bool tinteroInstalled: false
    property bool tinteroActive: false
    property string tinteroState: "uninstalled"
    property string tinteroService: "tintero.service"
    property string tinteroModel: "Not configured"
    property bool tinteroModelExists: false
    property string tinteroPort: "8085"

    // AI Quota (scripts/clanker-quota.sh)
    property bool quotaConfigured: false
    property bool quotaOk: false
    property string quotaProvider: "AI Quota"
    property string quotaSummary: "Not configured"
    property int quotaPct: 0
    property int quota5hPct: -1
    property int quotaWeeklyPct: -1

    // Homelab snapshot (scripts/clanker-homelab.sh)
    property bool homelabConfigured: false
    property bool homelabOnline: false
    property string homelabStatus: "Not configured"
    property string homelabSummary: "Set HOMELAB_SSH_TARGET in local.conf"
    property string homelabUpdated: ""

    // Audio (scripts/clanker-audio.sh)
    property bool audioAvailable: false
    property int audioVolume: 0
    property bool audioMuted: false
    property string audioSink: "Audio"

    // Secondary monitors brightness (scripts/clanker-brightness.sh)
    property int secBrightness: 45

    // Network (scripts/clanker-net.sh)
    property bool netOnline: false
    property string netKind: "none"
    property string netLabel: "Offline"

    // Resolve the primary 4K monitor screen cleanly
    function resolvePrimaryScreen(screens) {
        if (!screens || screens.length === 0) return null;
        if (primaryMonitorName.length > 0) {
            for (let i = 0; i < screens.length; i++) {
                if (screens[i].name === primaryMonitorName) return screens[i];
            }
        }
        // Fallback: prefer scaled 4K display (scale 1.5 -> devicePixelRatio > 1.2)
        for (let i = 0; i < screens.length; i++) {
            if (screens[i].devicePixelRatio && screens[i].devicePixelRatio > 1.2) {
                return screens[i];
            }
        }
        return screens[0];
    }

    function applyAudioJson(data) {
        if (!data || data.trim().length === 0) return;
        try {
            const obj = JSON.parse(data);
            svc.audioAvailable = !!obj.available;
            svc.audioVolume = Number(obj.volume || 0);
            svc.audioMuted = !!obj.muted;
            svc.audioSink = String(obj.sink || "Audio");
        } catch (e) {}
    }

    function applyTinteroJson(data) {
        if (!data || data.trim().length === 0) return;
        try {
            const obj = JSON.parse(data);
            svc.tinteroInstalled = !!obj.installed;
            svc.tinteroActive = !!obj.active;
            svc.tinteroState = String(obj.state || "inactive");
            svc.tinteroService = String(obj.service || "tintero.service");
            svc.tinteroModel = String(obj.model || "Not configured");
            svc.tinteroModelExists = !!obj.model_exists;
            svc.tinteroPort = String(obj.port || "8085");
        } catch (e) {}
    }

    function applyBrightnessJson(data) {
        if (!data || data.trim().length === 0) return;
        try {
            const obj = JSON.parse(data);
            if (obj.pct !== undefined && obj.pct !== null) {
                svc.secBrightness = Number(obj.pct);
            }
        } catch (e) {}
    }

    // --- Processes ---

    property Process _primaryProc: Process {
        command: ["cat", svc.primaryMonitorFile]
        running: false
        stdout: SplitParser {
            onRead: data => {
                const name = (data || "").trim();
                if (name.length > 0) svc.primaryMonitorName = name;
            }
        }
    }

    property Process _activeWinProc: Process {
        command: ["hyprctl", "activewindow", "-j"]
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => {
                if (!data || data.trim().length === 0) return;
                try {
                    const obj = JSON.parse(data);
                    const t = (obj.title || "").trim();
                    const c = (obj.class || "").trim();
                    svc.activeWindowTitle = t.length > 0 ? t : c;
                } catch (e) {
                    svc.activeWindowTitle = "";
                }
            }
        }
    }

    property Process _gpuProc: Process {
        command: [svc.binDir + "/clanker-gpu.sh"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                if (!data || data.trim().length === 0) return;
                try {
                    const obj = JSON.parse(data);
                    svc.gpuAvailable = !!obj.available;
                    svc.gpuName = String(obj.name || "GPU N/A");
                    svc.gpuVramUsedMb = Number(obj.vram_used_mb || 0);
                    svc.gpuVramTotalMb = Number(obj.vram_total_mb || 0);
                    svc.gpuVramPct = Number(obj.vram_pct || 0);
                    svc.gpuUtilPct = Number(obj.util_pct || 0);
                    svc.gpuTempC = Number(obj.temp_c || 0);
                    svc.gpuPowerW = Number(obj.power_w || 0);
                    svc.gpuReason = String(obj.reason || "");
                } catch (e) {}
            }
        }
    }

    property Process _tinteroProc: Process {
        command: [svc.binDir + "/clanker-tintero.sh", "status"]
        running: false
        stdout: SplitParser {
            onRead: data => svc.applyTinteroJson(data)
        }
    }

    property Process _tinteroActionProc: Process {
        command: [svc.binDir + "/clanker-tintero.sh", "toggle"]
        running: false
        stdout: SplitParser {
            onRead: data => svc.applyTinteroJson(data)
        }
    }

    property Process _quotaProc: Process {
        command: [svc.binDir + "/clanker-quota.sh"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                if (!data || data.trim().length === 0) return;
                try {
                    const obj = JSON.parse(data);
                    svc.quotaConfigured = !!obj.configured;
                    svc.quotaOk = !!obj.ok;
                    svc.quotaProvider = String(obj.provider || "AI Quota");
                    svc.quotaSummary = String(obj.summary || "Not configured");
                    svc.quotaPct = Number(obj.pct || 0);
                    svc.quota5hPct = (obj.pct_5h !== undefined && obj.pct_5h !== null) ? Number(obj.pct_5h) : -1;
                    svc.quotaWeeklyPct = (obj.pct_weekly !== undefined && obj.pct_weekly !== null) ? Number(obj.pct_weekly) : -1;
                } catch (e) {}
            }
        }
    }

    property Process _homelabProc: Process {
        command: [svc.binDir + "/clanker-homelab.sh"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                if (!data || data.trim().length === 0) return;
                try {
                    const obj = JSON.parse(data);
                    svc.homelabConfigured = !!obj.configured;
                    svc.homelabOnline = !!obj.online;
                    svc.homelabStatus = String(obj.status || "Not configured");
                    svc.homelabSummary = String(obj.summary || "");
                    svc.homelabUpdated = String(obj.updated || "");
                } catch (e) {}
            }
        }
    }

    property Process _audioProc: Process {
        command: [svc.binDir + "/clanker-audio.sh", "status"]
        running: false
        stdout: SplitParser {
            onRead: data => svc.applyAudioJson(data)
        }
    }

    property Process _audioActionProc: Process {
        command: [svc.binDir + "/clanker-audio.sh", "status"]
        running: false
        stdout: SplitParser {
            onRead: data => svc.applyAudioJson(data)
        }
    }

    property Process _brightProc: Process {
        command: [svc.binDir + "/clanker-brightness.sh", "status"]
        running: false
        stdout: SplitParser {
            onRead: data => svc.applyBrightnessJson(data)
        }
    }

    property Process _brightActionProc: Process {
        command: [svc.binDir + "/clanker-brightness.sh", "status"]
        running: false
        stdout: SplitParser {
            onRead: data => svc.applyBrightnessJson(data)
        }
    }

    property Process _netProc: Process {
        command: [svc.binDir + "/clanker-net.sh"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                if (!data || data.trim().length === 0) return;
                try {
                    const obj = JSON.parse(data);
                    svc.netOnline = !!obj.online;
                    svc.netKind = String(obj.kind || "none");
                    svc.netLabel = String(obj.label || "Offline");
                } catch (e) {}
            }
        }
    }

    property Process _powerProc: Process {
        command: ["true"]
        running: false
    }

    // --- Public actions ---

    function refreshActiveWindow() {
        if (!_activeWinProc.running) _activeWinProc.running = true;
    }

    function refreshGpu() {
        if (!_gpuProc.running) _gpuProc.running = true;
    }

    function refreshTintero() {
        if (!_tinteroProc.running) _tinteroProc.running = true;
    }

    function toggleTintero() {
        if (!_tinteroActionProc.running) _tinteroActionProc.running = true;
    }

    function refreshHomelab(force) {
        if (!_homelabProc.running) {
            _homelabProc.command = force
                ? [svc.binDir + "/clanker-homelab.sh", "--force"]
                : [svc.binDir + "/clanker-homelab.sh"];
            _homelabProc.running = true;
        }
    }

    function refreshQuota(force) {
        if (!_quotaProc.running) {
            _quotaProc.command = force
                ? [svc.binDir + "/clanker-quota.sh", "--force"]
                : [svc.binDir + "/clanker-quota.sh"];
            _quotaProc.running = true;
        }
    }

    function refreshAllClanker(force) {
        refreshGpu();
        refreshTintero();
        refreshQuota(!!force);
        refreshHomelab(!!force);
    }

    function audioCommand(verb) {
        _audioActionProc.running = false;
        _audioActionProc.command = [svc.binDir + "/clanker-audio.sh", verb];
        _audioActionProc.running = true;
    }

    function brightnessCommand(verb) {
        _brightActionProc.running = false;
        _brightActionProc.command = [svc.binDir + "/clanker-brightness.sh", verb];
        _brightActionProc.running = true;
    }

    function runPowerAction(cmdList) {
        _powerProc.running = false;
        _powerProc.command = cmdList;
        _powerProc.running = true;
    }

    // --- Reactive Hyprland listener + polling timers ---

    property Connections _hyprEvents: Connections {
        target: Hyprland
        function onRawEvent(event) {
            const n = event.name || "";
            if (n === "activewindow" || n === "activewindowv2" || n === "workspace" || n === "focusedmon" || n === "closewindow") {
                svc.refreshActiveWindow();
            }
            if (n === "monitoradded" || n === "monitorremoved") {
                if (!_primaryProc.running) _primaryProc.running = true;
            }
        }
    }

    property Timer _fastTimer: Timer {
        interval: 2500
        running: true
        repeat: true
        onTriggered: {
            svc.refreshGpu();
            if (!_audioProc.running) _audioProc.running = true;
            svc.refreshActiveWindow();
        }
    }

    property Timer _mediumTimer: Timer {
        interval: 8000
        running: true
        repeat: true
        onTriggered: {
            svc.refreshTintero();
            svc.refreshQuota(false);
            if (!_netProc.running) _netProc.running = true;
        }
    }

    property Timer _slowTimer: Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: {
            svc.refreshHomelab(false);
            svc.refreshQuota(false);
        }
    }

    Component.onCompleted: {
        _primaryProc.running = true;
        refreshActiveWindow();
        refreshGpu();
        refreshTintero();
        refreshQuota(false);
        refreshHomelab(false);
        _audioProc.running = true;
        _brightProc.running = true;
        _netProc.running = true;
    }
}
