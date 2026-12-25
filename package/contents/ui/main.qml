import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property var cfg: Plasmoid.configuration
    readonly property bool isVertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool warnRestart: cfg.warnRestart
    readonly property bool includeAur: cfg.includeAur
    readonly property bool inTray: (Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentDrawsPlasmoidHeading) !== 0
    // Accents too close to the background are mixed with the text colour, so the dot stays visible
    readonly property color accent: {
        const a = Kirigami.Theme.highlightColor, b = Kirigami.Theme.backgroundColor, t = Kirigami.Theme.textColor;
        const light = c => 0.299 * c.r + 0.587 * c.g + 0.114 * c.b;
        if (Math.abs(light(a) - light(b)) >= 0.15)
            return a;
        return Qt.rgba(a.r * 0.6 + t.r * 0.4, a.g * 0.6 + t.g * 0.4, a.b * 0.6 + t.b * 0.4, 1);
    }

    property var repoList: []
    property var aurList: []
    readonly property var updates: repoList.concat(aurList)
    property real downloadSize: 0
    property bool repoBusy: false
    property bool aurBusy: false
    readonly property bool busy: repoBusy || aurBusy
    property bool checked: false
    property string repoError: ""
    property string aurError: ""
    readonly property string checkError: [repoError, aurError].filter(e => e !== "").join(" ")
    readonly property bool failed: checkError !== ""
    property string launchError: ""
    property real lastCheck: 0
    property real lastAttempt: 0
    property real now: Date.now()
    property string dbStamp: ""
    property bool recheckAfter: false
    property string aurHelper: "paru"
    signal nudge()

    readonly property int total: updates.length
    readonly property int aurCount: updates.filter(u => u.aur).length
    readonly property int repoCount: total - aurCount
    readonly property var systemUpdates: updates.filter(u => !u.aur && isSystem(u.name))
    readonly property var appUpdates: updates.filter(u => !u.aur && !isSystem(u.name))
    readonly property var aurUpdates: updates.filter(u => u.aur)
    property bool openSystem: true
    property bool openApps: false
    property bool openAur: true

    // Update job: "" (none), auth (password dialog), running, done, failed
    property string phase: ""
    property string logText: ""
    property string jobStep: ""
    property real progress: 0
    property int pacnew: 0
    property bool jobKernel: false
    readonly property bool updating: phase === "auth" || phase === "running"
    readonly property string jobTitle: phase === "done" ? i18n("Update finished")
                                     : phase === "failed" ? i18n("Update did not finish")
                                     : i18n("Updating")
    readonly property string jobDetails: phase === "done" ? i18n("Everything was installed")
                                       : phase === "failed" ? i18n("The reason is in the log below")
                                       : phase === "auth" ? i18n("Enter your password to start")
                                       : jobStep
    readonly property string errorText: launchError || checkError
    readonly property string headline: total > 0 ? i18np("1 update", "%1 updates", total)
                                     : failed ? i18n("Check failed")
                                     : checked ? i18n("Up to date")
                                     : i18n("Checking for updates")
    readonly property string details: {
        const parts = [];
        if (total > 0) {
            parts.push(aurCount > 0 ? i18n("%1 repo, %2 AUR", total - aurCount, aurCount) : i18n("%1 repo", total));
            if (downloadSize > 0)
                parts.push(sizeText(downloadSize));
        }
        if (lastCheck > 0)
            parts.push(ageText(now - lastCheck));
        return parts.join(" · ");
    }

    Plasmoid.icon: "system-software-update"
    // "Active" keeps the icon in the tray with its default "Shown when relevant" setting.
    // With hiding on, "passive" moves it behind the tray arrow.
    Plasmoid.status: total > 0 || phase !== "" || !cfg.hideWhenUpToDate ? PlasmaCore.Types.ActiveStatus
                   : !expanded && !inTray ? PlasmaCore.Types.HiddenStatus
                   : PlasmaCore.Types.PassiveStatus
    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Check for Updates")
            icon.name: "view-refresh"
            onTriggered: root.refresh()
        }
    ]

    toolTipMainText: phase !== "" ? jobTitle : headline
    toolTipSubText: phase !== "" ? jobDetails : details
    compactRepresentation: CompactRepresentation { widget: root }
    fullRepresentation: FullRepresentation { widget: root }

    onExpandedChanged: {
        now = Date.now();
        if (!expanded) {
            launchError = "";
            // Seen the result: go back to the normal icon
            if (phase === "done")
                closeJob();
        }
    }
    onIncludeAurChanged: refresh()

    function isKernel(name) {
        return /^linux(-(cachyos|lts|zen|hardened|rt)(-.*)?)?$/.test(name) && !/-(headers|docs)$/.test(name);
    }
    function isSystem(name) {
        return isKernel(name)
            || /^(linux-|lib32-mesa|mesa|vulkan-|lib32-vulkan-|nvidia|lib32-nvidia|amd-ucode|intel-ucode|systemd|lib32-systemd|glibc|lib32-glibc|pacman|plasma-|kwin|kscreen|powerdevil|sddm|cachyos-|limine|grub|refind|mkinitcpio|dracut|pipewire|wireplumber|networkmanager|bluez|xorg-|wayland|polkit|sudo|openssl|btrfs-progs|qt6-base|qt6-declarative)/.test(name);
    }
    function sizeText(bytes) {
        const mb = bytes / 1048576;
        return mb >= 1024 ? i18n("%1 GB", (mb / 1024).toFixed(1)) : i18n("%1 MB", Math.max(1, Math.round(mb)));
    }
    function ageText(ms) {
        const min = Math.floor(ms / 60000);
        if (min < 1)
            return i18n("checked just now");
        return min < 60 ? i18n("checked %1 min ago", min) : i18n("checked %1 h ago", Math.floor(min / 60));
    }
    function script(name) {
        const path = decodeURIComponent(Qt.resolvedUrl("../scripts/" + name).toString().replace(/^file:\/\//, ""));
        return "'" + path.replace(/'/g, "'\\''") + "'";
    }

    function check(mode) {
        shell.run(mode, "timeout 240 fish --no-config " + script("check.fish") + " " + mode);
    }
    function refresh() {
        if (updating)
            return;
        if (busy) {
            recheckAfter = true;
            return;
        }
        lastAttempt = Date.now();
        repoBusy = true;
        aurBusy = includeAur;
        if (!includeAur) {
            aurList = [];
            aurError = "";
        }
        // Read before the check, so a change made during it is noticed later
        shell.run("stampnow", "stat -c %Y /var/lib/pacman/local # now");
        check("quick");
        check("repo");
        if (includeAur)
            check("aur");
    }

    function applyCheck(mode, out) {
        const list = [];
        let error = "", size = 0, done = false;
        for (const line of out.split("\n")) {
            const p = line.split("\t");
            if (p[0] === "REPO" || p[0] === "AUR")
                list.push({ name: p[1], from: p[2], to: p[3], aur: p[0] === "AUR", kernel: p[0] !== "AUR" && isKernel(p[1]) });
            else if (p[0] === "SIZE")
                size = Number(p[1]);
            else if (p[0] === "HELPER")
                aurHelper = p[1];
            else if (p[0] === "ERR")
                error = p[1];
            else if (p[0] === "DONE")
                done = true;
        }
        if (mode === "quick") {
            // Only a first look; a finished full check is always newer
            if (done && (repoBusy || !checked)) {
                repoList = list;
                downloadSize = size;
            }
            return;
        }
        if (!done)
            error = i18n("The check did not finish. Is fish installed?");
        now = Date.now();
        // After a failed check keep the older list rather than claiming "up to date"
        if (mode === "repo") {
            repoError = error;
            if (error === "") {
                repoList = list;
                downloadSize = size;
                checked = true;
                lastCheck = now;
            }
            repoBusy = false;
        } else {
            aurError = error;
            if (error === "" && includeAur)
                aurList = list;
            aurBusy = false;
        }
        if (busy)
            return;
        if (!failed)
            announce();
        if (recheckAfter) {
            recheckAfter = false;
            refresh();
        }
    }

    function announce() {
        const keys = updates.map(u => u.name + " " + u.to);
        const seen = cfg.notifiedKeys ? cfg.notifiedKeys.split("\n") : [];
        const fresh = keys.some(k => seen.indexOf(k) < 0);
        if (fresh)
            nudge();
        if (cfg.notify && fresh)
            shell.run("notify", "notify-send -a UpdateGlance -i system-software-update UpdateGlance '" + total + (total === 1 ? " update" : " updates") + " waiting'");
        Plasmoid.configuration.notifiedKeys = keys.join("\n");
    }

    // The update runs as its own system service, so closing the popup, restarting Plasma or
    // logging out cannot cut pacman off. Sleep and shutdown are held back while it works.
    function startUpdate() {
        if (updating)
            return;
        launchError = "";
        logText = "";
        jobStep = i18n("Starting");
        progress = 0;
        pacnew = 0;
        jobKernel = updates.some(u => u.kernel);
        phase = "auth";
        shell.run("start", "pkexec /usr/bin/systemd-run --quiet --collect --service-type=exec --unit=updateglance-update"
            + " --description='UpdateGlance system update'"
            + " --setenv=LC_ALL=C.UTF-8"
            + " --property=StandardOutput=truncate:/run/updateglance.log --property=StandardError=inherit"
            + " /usr/bin/fish --no-config -c '"
            + "systemd-inhibit --what=sleep:shutdown --who=UpdateGlance --why=\"Installing updates\""
            + " stdbuf -oL pacman -Syu --noconfirm --color never; and echo @@OK; or echo @@FAILED' 2>&1");
    }
    function pollJob(job) {
        shell.run(job, "systemctl is-active updateglance-update.service; cat /run/updateglance.log 2>/dev/null");
    }
    function applyLog(out) {
        const lines = out.split("\n");
        const active = /^(active|activating|deactivating)$/.test(lines.shift());
        let count = 0, got = 0, put = 0, hooks = false, last = "", fresh = 0, result = "";
        const shown = [];
        for (const line of lines) {
            if (line === "@@OK" || line === "@@FAILED") {
                result = line;
                continue;
            }
            shown.push(line);
            let m = line.match(/^Packages? \((\d+)\)/);
            if (m)
                count = Number(m[1]);
            else if (/ downloading\.\.\.$/.test(line) && count > 0)
                got++;
            else if ((m = line.match(/^(?:upgrading|installing|reinstalling|downgrading|removing) (.+?)\.\.\.$/))) {
                put++;
                last = m[1];
            } else if (/Running post-transaction hooks/.test(line))
                hooks = true;
            if (/\.pacnew$/.test(line))
                fresh++;
        }
        logText = shown.slice(-400).join("\n").trim();
        pacnew = fresh;
        if (hooks) {
            jobStep = i18n("Finishing up");
            progress = 0.95;
        } else if (put > 0) {
            jobStep = i18n("Installing %1 of %2: %3", put, Math.max(count, put), last);
            progress = 0.45 + 0.5 * put / Math.max(count, put);
        } else if (got > 0) {
            jobStep = i18n("Downloading %1 of %2", Math.min(got, count), count);
            progress = 0.45 * Math.min(1, got / count);
        } else {
            jobStep = i18n("Preparing");
        }
        if (result !== "" || !active)
            finishJob(result === "@@OK");
    }
    function finishJob(ok) {
        phase = ok ? "done" : "failed";
        progress = 1;
        if (!expanded)
            shell.run("notify", "notify-send -a UpdateGlance -i system-software-update UpdateGlance '" + (ok ? "Update finished" : "Update did not finish") + "'");
        refresh();
    }
    function closeJob() {
        phase = "";
        logText = "";
    }

    P5Support.DataSource {
        id: shell
        engine: "executable"
        connectedSources: []
        property var jobs: ({})

        function run(job, command) {
            jobs[command] = job;
            connectSource(command);
        }
        onNewData: (source, data) => {
            const job = jobs[source];
            delete jobs[source];
            disconnectSource(source);
            const out = data["stdout"] || "";
            if (job === "start") {
                const code = data["exit code"];
                if (code === 0) {
                    root.phase = "running";
                } else {
                    root.closeJob();
                    root.launchError = code === 126 ? i18n("Update cancelled.")
                                                    : i18n("Could not start the update. %1", out.trim().slice(-200));
                }
            } else if (job === "log") {
                if (root.phase === "running")
                    root.applyLog(out);
            } else if (job === "resume") {
                // Plasma was restarted while an update was running
                if (/^activ/.test(out) && root.phase === "") {
                    root.phase = "running";
                    root.applyLog(out);
                }
            } else if (job === "quick" || job === "repo" || job === "aur") {
                root.applyCheck(job, out);
            } else if (job === "stampnow") {
                root.dbStamp = out.trim();
            } else if (job === "stamp") {
                const stamp = out.trim();
                // Packages changed (by this widget or anything else) and pacman is done
                if (stamp !== "" && root.dbStamp !== "" && stamp !== root.dbStamp && !root.busy)
                    root.refresh();
            }
        }
    }

    Timer {
        interval: 1000
        running: root.phase === "running"
        repeat: true
        onTriggered: root.pollJob("log")
    }
    Component.onCompleted: {
        pollJob("resume");
        check("quick");
    }

    // Wall-clock based, so it also catches up after sleep
    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: {
            root.now = Date.now();
            if (root.busy || root.updating)
                return;
            const wait = !root.checked ? 25000 : root.failed ? 5 * 60000 : root.cfg.intervalHours * 3600000;
            if (root.now - root.lastAttempt >= wait)
                root.refresh();
            else
                shell.run("stamp", "test -e /var/lib/pacman/db.lck || stat -c %Y /var/lib/pacman/local");
        }
    }

    // Give the network a moment after login
    Timer {
        interval: 2000
        running: true
        onTriggered: root.refresh()
    }
}
