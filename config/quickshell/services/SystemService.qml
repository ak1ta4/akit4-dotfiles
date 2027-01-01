pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

QtObject {
    id: svc

    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string binDir: homeDir + "/.local/bin"
    readonly property string primaryMonitorFile: homeDir + "/.cache/akit4-dotfiles/primary-monitor"

    // Primary monitor connector detected by scripts/monitor-detect.sh
    property string primaryMonitorName: ""

    // Active window title & class (for real app icon in Bar)
    property string activeWindowTitle: ""
    property string activeWindowClass: ""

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
    property string tinteroProfile: "q4"
    property bool tinteroModelExists: false
    property string tinteroPort: "8085"
    property string tinteroGenTps: "0.0"
    property string tinteroPromptTps: "0.0"
    property int tinteroMtpPct: 0
    property bool tinteroBusy: false
    property var tinteroGenHist: []
    property var tinteroPrefillHist: []

    // AI Quota (scripts/clanker-quota.sh — Antigravity agy)
    property bool quotaConfigured: false
    property bool quotaOk: false
    property string quotaProvider: "AI Quota"
    property string quotaSummary: "Not configured"
    property int quotaPct: 0
    property int quota5hPct: -1
    property int quotaWeeklyPct: -1

    // OpenCode Go Quota (scripts/clanker-opencode.sh)
    property bool opencodeConfigured: false
    property bool opencodeOk: false
    property string opencodeSummary: "Añade OPENCODE_GO_API_KEY en local.conf"
    property int opencode5hPct: -1
    property int opencode7dPct: -1
    property int opencode30dPct: -1

    // Codex (ChatGPT Plan) Quota (scripts/clanker-codex.sh)
    property bool codexConfigured: false
    property bool codexOk: false
    property bool codexCached: false
    property string codexPlan: ""
    property string codexSummary: "Ejecuta 'codex login' para activar"
    property int codex5hPct: -1
    property int codex7dPct: -1
    property string codex5hReset: ""
    property string codex7dReset: ""
    property var codexWindows: []

    // Mado-style Reminders & Media (Center Island Hub)
    property var reminders: []
    property int pendingReminders: 0
    property bool mediaAvailable: false
    property string mediaTitle: ""
    property string mediaArtist: ""
    property string mediaArt: ""
    property string mediaPlayer: ""
    property bool mediaPlaying: false

    // Mado Weather (Open-Meteo cached)
    property bool weatherOk: false
    property string weatherCity: "Madrid"
    property int weatherTemp: 0
    property int weatherFeels: 0
    property int weatherHumidity: 0
    property int weatherMin: 0
    property int weatherMax: 0
    property string weatherDesc: ""
    property string weatherIcon: "󰖐"

    // Mado System Telemetry (CPU, RAM, Disks, Uptime, Batteries)
    property string cpuModel: "CPU"
    property int cpuPct: 0
    property int cpuThreads: 1
    property real ramUsedGb: 0.0
    property real ramTotalGb: 0.0
    property int ramPct: 0
    property string uptimeStr: "0 min"
    property var disks: []
    property var batteries: []

    // Mado Audio Mixer (PipeWire sinks & per-app sink-inputs)
    property string audioMasterDesc: "Audio"
    property var audioSinks: []
    property var audioApps: []

    // Mado Network Extended
    property string netIface: ""
    property string netTitle: "Ethernet"
    property string netIp: ""
    property string netSpeed: ""
    property string netRx: "0.0 KB/s"
    property string netTx: "0.0 KB/s"
    property bool tailscaleUp: false
    property string tailscaleIp: ""

    // Mado Game Mode & Tray Pins
    property bool gameModeEnabled: false
    property var trayPins: ["spotify", "discord", "steam"]

    function trayKeyFor(item) {
        if (!item) return "";
        const raw = (item.id || item.title || item.tooltipTitle || "").toLowerCase();
        if (raw.indexOf("orca") !== -1) return "orca";
        if (raw.indexOf("spotify") !== -1) return "spotify";
        if (raw.indexOf("discord") !== -1) return "discord";
        if (raw.indexOf("steam") !== -1) return "steam";
        return raw.replace(/[^a-z0-9_-]/g, "");
    }

    function isTrayPinned(item) {
        const k = trayKeyFor(item);
        if (!k) return false;
        return trayPins.indexOf(k) !== -1;
    }

    // Audio (scripts/clanker-audio.sh)
    property bool audioAvailable: false
    property int audioVolume: 0
    property bool audioMuted: false
    property string audioSink: "Audio"

    // Per-monitor brightness & warm-filter (hardware DDC/CI via ddcutil when available; software fallback otherwise)
    property bool hardwareBrightness: false
    property string lastChangedRole: "all"
    property string leftMonitorName: "DP-2"
    property string rightMonitorName: "DP-3"
    property int leftBrightness: 45
    property int leftWarmth: 0
    property int primaryBrightness: 100
    property int primaryWarmth: 0
    property int rightBrightness: 45
    property int rightWarmth: 0
    readonly property int secBrightness: Math.round((leftBrightness + rightBrightness) / 2)

    function brightnessForScreen(screenName) {
        if (screenName === leftMonitorName) return leftBrightness;
        if (screenName === rightMonitorName) return rightBrightness;
        if (screenName === primaryMonitorName || screenName === "DP-1") return primaryBrightness;
        return 100;
    }

    function warmthForScreen(screenName) {
        if (screenName === leftMonitorName) return leftWarmth;
        if (screenName === rightMonitorName) return rightWarmth;
        if (screenName === primaryMonitorName || screenName === "DP-1") return primaryWarmth;
        return 0;
    }

    function roleBrightness(role) {
        if (role === "left") return leftBrightness;
        if (role === "right") return rightBrightness;
        return primaryBrightness;
    }

    function roleWarmth(role) {
        if (role === "left") return leftWarmth;
        if (role === "right") return rightWarmth;
        return primaryWarmth;
    }

    function roleMonitorName(role) {
        if (role === "left") return leftMonitorName;
        if (role === "right") return rightMonitorName;
        return primaryMonitorName.length > 0 ? primaryMonitorName : "DP-1";
    }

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
            svc.tinteroProfile = String(obj.profile || "q4");
            svc.tinteroModelExists = !!obj.model_exists;
            svc.tinteroPort = String(obj.port || "8085");
            svc.tinteroGenTps = String(obj.gen_tps || "0.0");
            svc.tinteroPromptTps = String(obj.prompt_tps || "0.0");
            svc.tinteroMtpPct = Number(obj.mtp_pct || 0);
            svc.tinteroBusy = !!obj.busy;
            if (Array.isArray(obj.gen_hist)) svc.tinteroGenHist = obj.gen_hist;
            if (Array.isArray(obj.prefill_hist)) svc.tinteroPrefillHist = obj.prefill_hist;
        } catch (e) {}
    }

    function applyRemindersJson(data) {
        if (!data || data.trim().length === 0) return;
        try {
            const arr = JSON.parse(data);
            if (Array.isArray(arr)) {
                svc.reminders = arr;
                let pending = 0;
                for (let i = 0; i < arr.length; i++) {
                    if (!arr[i].done) pending++;
                }
                svc.pendingReminders = pending;
            }
        } catch (e) {}
    }

    function applyBrightnessJson(data) {
        if (!data || data.trim().length === 0) return;
        try {
            const obj = JSON.parse(data);
            if (obj.hardware !== undefined) {
                svc.hardwareBrightness = !!obj.hardware;
            }
            if (Array.isArray(obj.monitors)) {
                for (let i = 0; i < obj.monitors.length; i++) {
                    const m = obj.monitors[i];
                    if (m.role === "left") {
                        if (m.name) svc.leftMonitorName = String(m.name);
                        svc.leftBrightness = Number(m.brightness ?? 45);
                        svc.leftWarmth = Number(m.warmth ?? 0);
                    } else if (m.role === "primary") {
                        if (m.name) svc.primaryMonitorName = String(m.name);
                        svc.primaryBrightness = Number(m.brightness ?? 100);
                        svc.primaryWarmth = Number(m.warmth ?? 0);
                    } else if (m.role === "right") {
                        if (m.name) svc.rightMonitorName = String(m.name);
                        svc.rightBrightness = Number(m.brightness ?? 45);
                        svc.rightWarmth = Number(m.warmth ?? 0);
                    }
                }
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
                    svc.activeWindowClass = c;
                } catch (e) {
                    svc.activeWindowTitle = "";
                    svc.activeWindowClass = "";
                }
            }
        }
    }

    // Screen recording (wf-recorder) state
    property bool isRecording: false
    property string recElapsed: "0:00"

    property Process _recProc: Process {
        command: [svc.binDir + "/screen-record.sh", "status"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                if (!data || data.trim().length === 0) return;
                try {
                    const obj = JSON.parse(data);
                    const rec = !!obj.recording;
                    svc.isRecording = rec;
                    if (rec && obj.started > 0) {
                        const sec = Math.max(0, Math.floor(Date.now() / 1000) - Number(obj.started));
                        const m = Math.floor(sec / 60);
                        const s = sec % 60;
                        svc.recElapsed = m + ":" + (s < 10 ? "0" + s : s);
                    } else {
                        svc.recElapsed = "0:00";
                    }
                } catch (e) {}
            }
        }
    }

    property Timer _recTimer: Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            if (!svc._recProc.running) svc._recProc.running = true;
        }
    }

    function stopRecording() {
        Quickshell.execDetached([svc.binDir + "/screen-record.sh", "stop"]);
        svc.isRecording = false;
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

    property Process _opencodeProc: Process {
        command: [svc.binDir + "/clanker-opencode.sh"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                if (!data || data.trim().length === 0) return;
                try {
                    const obj = JSON.parse(data);
                    svc.opencodeConfigured = !!obj.configured;
                    svc.opencodeOk = !!obj.ok;
                    svc.opencodeSummary = String(obj.summary || "");
                    svc.opencode5hPct = (obj.pct_5h !== undefined && obj.pct_5h !== null) ? Number(obj.pct_5h) : -1;
                    svc.opencode7dPct = (obj.pct_7d !== undefined && obj.pct_7d !== null) ? Number(obj.pct_7d) : -1;
                    svc.opencode30dPct = (obj.pct_30d !== undefined && obj.pct_30d !== null) ? Number(obj.pct_30d) : -1;
                } catch (e) {}
            }
        }
    }

    property Process _codexProc: Process {
        command: [svc.binDir + "/clanker-codex.sh"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                if (!data || data.trim().length === 0) return;
                try {
                    const obj = JSON.parse(data);
                    svc.codexConfigured = !!obj.configured;
                    svc.codexOk = !!obj.ok;
                    svc.codexCached = !!obj.cached;
                    svc.codexPlan = String(obj.plan || "");
                    svc.codexSummary = String(obj.summary || "");
                    svc.codex5hPct = (obj.pct_5h !== undefined && obj.pct_5h !== null) ? Number(obj.pct_5h) : -1;
                    svc.codex7dPct = (obj.pct_7d !== undefined && obj.pct_7d !== null) ? Number(obj.pct_7d) : -1;
                    svc.codex5hReset = String(obj.reset_5h || "");
                    svc.codex7dReset = String(obj.reset_7d || "");
                    svc.codexWindows = Array.isArray(obj.windows) ? obj.windows : [];
                } catch (e) {}
            }
        }
    }

    property Process _remindersProc: Process {
        command: [svc.binDir + "/clanker-reminders.sh", "list"]
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => svc.applyRemindersJson(data)
        }
    }

    property Process _remindersActionProc: Process {
        command: [svc.binDir + "/clanker-reminders.sh", "list"]
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => svc.applyRemindersJson(data)
        }
    }

    property Process _mediaProc: Process {
        command: [svc.binDir + "/mado-media.sh", "status"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                if (!data || data.trim().length === 0) return;
                try {
                    const obj = JSON.parse(data);
                    svc.mediaAvailable = !!obj.available;
                    svc.mediaPlaying = !!obj.playing;
                    svc.mediaTitle = String(obj.title || "");
                    svc.mediaArtist = String(obj.artist || "");
                    svc.mediaArt = String(obj.art || "");
                    svc.mediaPlayer = String(obj.player || "");
                } catch (e) {}
            }
        }
    }

    property Process _weatherProc: Process {
        command: [svc.binDir + "/mado-weather.sh"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                if (!data || data.trim().length === 0) return;
                try {
                    const obj = JSON.parse(data);
                    svc.weatherOk = !!obj.ok;
                    svc.weatherCity = String(obj.city || "Madrid");
                    svc.weatherTemp = Number(obj.temp || 0);
                    svc.weatherFeels = Number(obj.feels || 0);
                    svc.weatherHumidity = Number(obj.humidity || 0);
                    svc.weatherMin = Number(obj.min || 0);
                    svc.weatherMax = Number(obj.max || 0);
                    svc.weatherDesc = String(obj.desc || "");
                    svc.weatherIcon = String(obj.icon || "󰖐");
                } catch (e) {}
            }
        }
    }

    property Process _sysProc: Process {
        command: [svc.binDir + "/mado-system.sh"]
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => {
                if (!data || data.trim().length === 0) return;
                try {
                    const obj = JSON.parse(data);
                    svc.cpuModel = String(obj.cpu_model || "CPU");
                    svc.cpuPct = Number(obj.cpu_pct || 0);
                    svc.cpuThreads = Number(obj.cpu_threads || 1);
                    svc.ramUsedGb = Number(obj.ram_used_gb || 0);
                    svc.ramTotalGb = Number(obj.ram_total_gb || 0);
                    svc.ramPct = Number(obj.ram_pct || 0);
                    svc.uptimeStr = String(obj.uptime || "0 min");
                    if (Array.isArray(obj.disks)) svc.disks = obj.disks;
                    if (Array.isArray(obj.batteries)) svc.batteries = obj.batteries;
                } catch (e) {}
            }
        }
    }

    function applyAudioMixerJson(data) {
        if (!data || data.trim().length === 0) return;
        try {
            const obj = JSON.parse(data);
            svc.audioMasterDesc = String(obj.master_desc || svc.audioSink || "Audio");
            if (obj.master_vol !== undefined) svc.audioVolume = Number(obj.master_vol);
            if (obj.master_muted !== undefined) svc.audioMuted = !!obj.master_muted;
            if (Array.isArray(obj.sinks)) svc.audioSinks = obj.sinks;
            if (Array.isArray(obj.apps)) svc.audioApps = obj.apps;
        } catch (e) {}
    }

    property Process _mixerProc: Process {
        command: [svc.binDir + "/mado-audio-mixer.sh", "status"]
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => svc.applyAudioMixerJson(data)
        }
    }

    property Process _mixerActionProc: Process {
        command: [svc.binDir + "/mado-audio-mixer.sh", "status"]
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => svc.applyAudioMixerJson(data)
        }
    }

    property Process _madoNetProc: Process {
        command: [svc.binDir + "/mado-net.sh", "status"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                if (!data || data.trim().length === 0) return;
                try {
                    const obj = JSON.parse(data);
                    svc.netOnline = !!obj.online;
                    svc.netKind = String(obj.kind || "none");
                    svc.netIface = String(obj.iface || "");
                    svc.netTitle = String(obj.title || "Desconectado");
                    svc.netLabel = svc.netKind === "ethernet" ? "ETH" : svc.netTitle;
                    svc.netIp = String(obj.ip || "");
                    svc.netSpeed = String(obj.speed || "");
                    svc.netRx = String(obj.rx || "0.0 KB/s");
                    svc.netTx = String(obj.tx || "0.0 KB/s");
                    svc.tailscaleUp = !!obj.tailscale_up;
                    svc.tailscaleIp = String(obj.tailscale_ip || "");
                } catch (e) {}
            }
        }
    }

    property Process _gameModeProc: Process {
        command: [svc.binDir + "/mado-gamemode.sh", "status"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                if (!data || data.trim().length === 0) return;
                try {
                    const obj = JSON.parse(data);
                    svc.gameModeEnabled = !!obj.enabled;
                } catch (e) {}
            }
        }
    }

    property Process _trayPinsProc: Process {
        command: [svc.binDir + "/mado-tray-pins.sh", "get"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                if (!data || data.trim().length === 0) return;
                try {
                    const arr = JSON.parse(data);
                    if (Array.isArray(arr)) svc.trayPins = arr;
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
        _tinteroActionProc.running = false;
        _tinteroActionProc.command = [svc.binDir + "/clanker-tintero.sh", "toggle"];
        _tinteroActionProc.running = true;
    }

    function setTinteroModel(profile) {
        _tinteroActionProc.running = false;
        _tinteroActionProc.command = [svc.binDir + "/clanker-tintero.sh", "model", String(profile)];
        _tinteroActionProc.running = true;
    }

    function refreshOpencode(force) {
        if (!_opencodeProc.running) {
            _opencodeProc.command = force
                ? [svc.binDir + "/clanker-opencode.sh", "--force"]
                : [svc.binDir + "/clanker-opencode.sh"];
            _opencodeProc.running = true;
        }
    }

    function refreshCodex(force) {
        if (!_codexProc.running) {
            _codexProc.command = force
                ? [svc.binDir + "/clanker-codex.sh", "--force"]
                : [svc.binDir + "/clanker-codex.sh"];
            _codexProc.running = true;
        }
    }

    function refreshReminders() {
        if (!_remindersProc.running) _remindersProc.running = true;
    }

    function reminderAction(verb, arg) {
        _remindersActionProc.running = false;
        _remindersActionProc.command = arg !== undefined && arg !== ""
            ? [svc.binDir + "/clanker-reminders.sh", verb, String(arg)]
            : [svc.binDir + "/clanker-reminders.sh", verb];
        _remindersActionProc.running = true;
    }

    function mediaCommand(verb) {
        _mediaProc.running = false;
        _mediaProc.command = [svc.binDir + "/mado-media.sh", String(verb)];
        _mediaProc.running = true;
    }

    function refreshSystem() {
        if (!_sysProc.running) _sysProc.running = true;
    }

    function refreshWeather(force) {
        if (!_weatherProc.running) {
            _weatherProc.command = force
                ? [svc.binDir + "/mado-weather.sh", "--force"]
                : [svc.binDir + "/mado-weather.sh"];
            _weatherProc.running = true;
        }
    }

    function refreshAudioMixer() {
        if (!_mixerProc.running) _mixerProc.running = true;
    }

    function setAudioSink(sinkName) {
        _mixerActionProc.running = false;
        _mixerActionProc.command = [svc.binDir + "/mado-audio-mixer.sh", "set-sink", String(sinkName)];
        _mixerActionProc.running = true;
    }

    function setAudioMaster(vol) {
        const v = Math.max(0, Math.min(100, Math.round(vol)));
        svc.audioVolume = v;
        _mixerActionProc.running = false;
        _mixerActionProc.command = [svc.binDir + "/mado-audio-mixer.sh", "set-master", String(v)];
        _mixerActionProc.running = true;
    }

    function setAppVolume(appId, vol) {
        const v = Math.max(0, Math.min(150, Math.round(vol)));
        _mixerActionProc.running = false;
        _mixerActionProc.command = [svc.binDir + "/mado-audio-mixer.sh", "set-app", String(appId), String(v)];
        _mixerActionProc.running = true;
    }

    function muteApp(appId) {
        _mixerActionProc.running = false;
        _mixerActionProc.command = [svc.binDir + "/mado-audio-mixer.sh", "mute-app", String(appId)];
        _mixerActionProc.running = true;
    }

    function refreshMadoNet() {
        if (!_madoNetProc.running) {
            _madoNetProc.command = [svc.binDir + "/mado-net.sh", "status"];
            _madoNetProc.running = true;
        }
    }

    function toggleTailscale() {
        _madoNetProc.running = false;
        _madoNetProc.command = [svc.binDir + "/mado-net.sh", "tailscale-toggle"];
        _madoNetProc.running = true;
    }

    function toggleGameMode() {
        _gameModeProc.running = false;
        _gameModeProc.command = [svc.binDir + "/mado-gamemode.sh", "toggle"];
        _gameModeProc.running = true;
    }

    function toggleTrayPin(item) {
        const k = trayKeyFor(item);
        if (!k) return;
        _trayPinsProc.running = false;
        _trayPinsProc.command = [svc.binDir + "/mado-tray-pins.sh", "toggle", k];
        _trayPinsProc.running = true;
    }

    function refreshMadoHub(tab) {
        if (tab === "resumen") {
            refreshReminders();
            refreshWeather(false);
            if (!_mediaProc.running) {
                _mediaProc.command = [svc.binDir + "/mado-media.sh", "status"];
                _mediaProc.running = true;
            }
        } else if (tab === "ia") {
            refreshQuota(false);
            refreshOpencode(false);
        } else if (tab === "ialocal") {
            refreshGpu();
            refreshTintero();
        } else if (tab === "sistema") {
            refreshSystem();
            refreshGpu();
        } else if (tab === "audio") {
            refreshAudioMixer();
        } else if (tab === "red") {
            refreshMadoNet();
        } else if (tab === "mado") {
            _gameModeProc.running = false;
            _gameModeProc.command = [svc.binDir + "/mado-gamemode.sh", "status"];
            _gameModeProc.running = true;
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
        refreshOpencode(!!force);
        refreshCodex(!!force);
    }

    function audioCommand(verb) {
        _audioActionProc.running = false;
        _audioActionProc.command = [svc.binDir + "/clanker-audio.sh", verb];
        _audioActionProc.running = true;
    }

    property Timer _displaySaveTimer: Timer {
        interval: 250
        running: false
        repeat: false
        onTriggered: {
            const payload = {
                left:    { brightness: svc.leftBrightness,    warmth: svc.leftWarmth },
                primary: { brightness: svc.primaryBrightness, warmth: svc.primaryWarmth },
                right:   { brightness: svc.rightBrightness,   warmth: svc.rightWarmth }
            };
            _brightActionProc.running = false;
            _brightActionProc.command = [svc.binDir + "/clanker-brightness.sh", "save", JSON.stringify(payload), svc.lastChangedRole];
            _brightActionProc.running = true;
            svc.lastChangedRole = "all";
        }
    }

    function brightnessCommand(verb) {
        if (verb === "up" || verb === "down") {
            const delta = verb === "up" ? 5 : -5;
            svc.leftBrightness = Math.max(15, Math.min(100, svc.leftBrightness + delta));
            svc.rightBrightness = Math.max(15, Math.min(100, svc.rightBrightness + delta));
            svc.lastChangedRole = "all";
            _displaySaveTimer.restart();
            return;
        }
        if (verb === "status") {
            if (!_brightProc.running) _brightProc.running = true;
        }
    }

    function setDisplayLive(role, brightness, warmth) {
        const b = Math.max(15, Math.min(100, Math.round(brightness)));
        const w = Math.max(0, Math.min(100, Math.round(warmth)));
        if (role === "left") {
            svc.leftBrightness = b;
            svc.leftWarmth = w;
        } else if (role === "right") {
            svc.rightBrightness = b;
            svc.rightWarmth = w;
        } else {
            svc.primaryBrightness = b;
            svc.primaryWarmth = w;
        }
        svc.lastChangedRole = String(role);
        _displaySaveTimer.restart();
    }

    function resetDisplaysLive() {
        svc.leftBrightness = 100;
        svc.leftWarmth = 0;
        svc.primaryBrightness = 100;
        svc.primaryWarmth = 0;
        svc.rightBrightness = 100;
        svc.rightWarmth = 0;
        svc.lastChangedRole = "all";
        _displaySaveTimer.restart();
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
            svc.refreshTintero();
            if (!_audioProc.running) _audioProc.running = true;
            if (!_mediaProc.running) {
                _mediaProc.command = [svc.binDir + "/mado-media.sh", "status"];
                _mediaProc.running = true;
            }
            svc.refreshActiveWindow();
        }
    }

    property Timer _mediumTimer: Timer {
        interval: 6000
        running: true
        repeat: true
        onTriggered: {
            svc.refreshTintero();
            svc.refreshQuota(false);
            svc.refreshSystem();
            svc.refreshMadoNet();
        }
    }

    property Timer _slowTimer: Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: {
            svc.refreshOpencode(false);
            svc.refreshQuota(false);
            svc.refreshCodex(false);
            svc.refreshWeather(false);
            svc.refreshReminders();
        }
    }

    Component.onCompleted: {
        _primaryProc.running = true;
        refreshActiveWindow();
        refreshGpu();
        refreshTintero();
        refreshQuota(false);
        refreshOpencode(false);
        refreshCodex(false);
        refreshReminders();
        refreshSystem();
        refreshWeather(false);
        refreshMadoNet();
        _audioProc.running = true;
        _brightProc.running = true;
        _mediaProc.running = true;
        _gameModeProc.running = true;
        _trayPinsProc.running = true;
    }
}
