pragma Singleton
pragma ComponentBehavior: Bound

import qs
import qs.modules.common
import qs.modules.common.functions
import Quickshell
import Quickshell.Io
import QtQuick

/**
 * Local LAN/hotspot two-way file, photo, video, and link Drop service.
 * Owns the long-lived `drop_server.py` process so multi-GB transfers continue
 * even when the left sidebar is closed.
 */
Singleton {
    id: root

    signal itemReceived(var item)
    signal copied(string label)

    property bool running: serverProc.running
    property string serverUrl: ""
    property string lanIp: ""
    property int activePort: Config.options.sidebar.drop.port || 8765
    property string qrPath: ""
    property int qrRevision: 0
    property string errorMessage: ""

    property var activeTransfer: null // { id, name, received, total, speedBps }
    property var receivedItems: []
    property var sharedItems: []

    readonly property int configuredPort: Config.options.sidebar.drop.port || 8765
    readonly property string serverScriptPath: `${FileUtils.trimFileProtocol(Directories.scriptPath)}/drop/drop_server.py`

    function formatBytes(bytes) {
        const b = Number(bytes) || 0
        if (b < 1024) return `${b} B`
        if (b < 1024 * 1024) return `${(b / 1024).toFixed(1)} KB`
        if (b < 1024 * 1024 * 1024) return `${(b / (1024 * 1024)).toFixed(1)} MB`
        return `${(b / (1024 * 1024 * 1024)).toFixed(2)} GB`
    }

    function start() {
        if (serverProc.running) return
        root.errorMessage = ""
        root.activeTransfer = null
        serverProc.command = [
            "python3", "-u", root.serverScriptPath,
            "--port", String(root.configuredPort),
            "--dir", Directories.dropDownloads
        ]
        serverProc.running = true
    }

    function stop() {
        if (!serverProc.running) return
        serverProc.running = false
        root.serverUrl = ""
        root.lanIp = ""
        root.qrPath = ""
        root.activeTransfer = null
        root.sharedItems = []
    }

    function toggle() {
        if (root.running) root.stop()
        else root.start()
    }

    function sendCommand(obj) {
        if (!serverProc.running) return
        serverProc.write(JSON.stringify(obj) + "\n")
    }

    function refreshIp() {
        root.sendCommand({ cmd: "refresh_ip" })
    }

    function sharePaths(paths) {
        if (!paths || paths.length === 0) return
        const cleaned = paths
            .map(p => FileUtils.trimFileProtocol(String(p || "")).trim())
            .filter(p => p.length > 0)
        if (cleaned.length === 0) return
        if (!root.running) root.start()
        if (root.serverUrl.length > 0) {
            root.sendCommand({ cmd: "share_files", paths: cleaned })
        } else {
            pendingSharePaths = [...pendingSharePaths, ...cleaned]
        }
    }

    property var pendingSharePaths: []

    function sendText(text) {
        const trimmed = (text ?? "").trim()
        if (trimmed.length === 0) return
        if (!root.running) return
        root.sendCommand({ cmd: "send_text", text: trimmed })
    }

    function unshare(id) {
        root.sendCommand({ cmd: "unshare", id: id })
    }

    function clearShared() {
        root.sendCommand({ cmd: "clear_shared" })
    }

    function deleteReceived(id) {
        root.receivedItems = root.receivedItems.filter(it => it.id !== id)
        root.sendCommand({ cmd: "delete_received", id: id })
    }

    function clearReceivedList() {
        root.receivedItems = []
    }

    function pickFiles() {
        if (filePickerProc.running) return
        filePickerProc.running = true
    }

    function shareClipboard() {
        if (!root.running || clipboardShareProc.running) return
        clipboardShareProc.running = true
    }

    function copyText(text, label = "") {
        const str = String(text ?? "")
        if (str.length === 0) return
        const esc = StringUtils.shellSingleQuoteEscape(str)
        Quickshell.execDetached(["bash", "-c", `printf '%s' '${esc}' | wl-copy >/dev/null 2>&1`])
        root.copied(label || Translation.tr("Copied"))
    }

    function copyImageFile(path) {
        if (!path) return
        const esc = StringUtils.shellSingleQuoteEscape(path)
        Quickshell.execDetached([
            "bash", "-c",
            `if file -b --mime-type '${esc}' | grep -qi '^image/png$'; then wl-copy -t image/png < '${esc}' >/dev/null 2>&1; else magick '${esc}[0]' png:- | wl-copy -t image/png >/dev/null 2>&1; fi`
        ])
        root.copied(Translation.tr("Image copied"))
    }

    function openFile(path) {
        if (!path) return
        Quickshell.execDetached(["xdg-open", path])
    }

    function revealInFolder(path) {
        if (!path) return
        Quickshell.execDetached(["dolphin", "--select", path])
    }

    function openDropFolder() {
        const dirEsc = StringUtils.shellSingleQuoteEscape(Directories.dropDownloads)
        Quickshell.execDetached(["bash", "-c", `mkdir -p '${dirEsc}' && dolphin '${dirEsc}'`])
    }

    function generateQr(url) {
        if (!url) return
        root.qrRevision++
        const cacheDir = StringUtils.shellSingleQuoteEscape(Directories.dropCache)
        const outPath = `${Directories.dropCache}/qr-${root.qrRevision}.png`
        const outEsc = StringUtils.shellSingleQuoteEscape(outPath)
        const urlEsc = StringUtils.shellSingleQuoteEscape(url)
        qrProc.running = false
        qrProc.targetPath = outPath
        qrProc.command = [
            "bash", "-c",
            `mkdir -p '${cacheDir}' && rm -f '${cacheDir}'/qr-*.png && qrencode -t PNG -s 8 -m 2 -o '${outEsc}' '${urlEsc}'`
        ]
        qrProc.running = true
    }

    function handleServerEvent(line) {
        const trimmed = (line ?? "").trim()
        if (trimmed.length === 0) return
        let msg
        try {
            msg = JSON.parse(trimmed)
        } catch (e) {
            console.log("[DropService] Non-JSON server output:", trimmed)
            return
        }

        const ev = msg.event
        if (ev === "ready") {
            root.lanIp = msg.ip || ""
            root.activePort = msg.port || root.configuredPort
            root.serverUrl = msg.url || ""
            root.errorMessage = ""
            root.generateQr(root.serverUrl)
            if (root.pendingSharePaths.length > 0) {
                const queued = root.pendingSharePaths
                root.pendingSharePaths = []
                root.sendCommand({ cmd: "share_files", paths: queued })
            }
        } else if (ev === "upload_progress") {
            root.activeTransfer = {
                id: msg.id,
                name: msg.name,
                received: msg.received || 0,
                total: msg.total || 0,
                speedBps: msg.speedBps || 0
            }
        } else if (ev === "upload_error") {
            root.activeTransfer = null
            root.errorMessage = Translation.tr("Upload interrupted: %1").arg(msg.name || "")
        } else if (ev === "received") {
            root.activeTransfer = null
            const item = msg.item
            if (item) {
                root.receivedItems = [item, ...root.receivedItems]
                root.itemReceived(item)
                if (!GlobalStates.sidebarLeftOpen) {
                    const title = Translation.tr("Drop received")
                    const body = item.kind === "file"
                        ? `${item.name} (${root.formatBytes(item.size)})`
                        : item.text
                    Quickshell.execDetached(["notify-send", title, body, "-a", "Shell"])
                }
            }
        } else if (ev === "shared_updated") {
            root.sharedItems = msg.items || []
        } else if (ev === "error") {
            root.errorMessage = msg.message || Translation.tr("Server error")
        }
    }

    Process {
        id: serverProc
        stdinEnabled: true
        stdout: SplitParser {
            onRead: data => root.handleServerEvent(data)
        }
        onExited: (exitCode) => {
            if (exitCode !== 0 && root.errorMessage.length === 0) {
                root.errorMessage = Translation.tr("Drop server stopped unexpectedly (code %1)").arg(exitCode)
            }
            root.activeTransfer = null
        }
    }

    Process {
        id: qrProc
        property string targetPath: ""
        onExited: (exitCode) => {
            if (exitCode === 0) {
                root.qrPath = "file://" + qrProc.targetPath
            }
        }
    }

    Process {
        id: filePickerProc
        command: ["kdialog", "--getopenfilename", FileUtils.trimFileProtocol(Directories.home), "--multiple", "--separate-output"]
        stdout: StdioCollector {
            id: pickerCollector
            onStreamFinished: {
                const lines = pickerCollector.text.split("\n").map(l => l.trim()).filter(l => l.length > 0)
                if (lines.length > 0) {
                    root.sharePaths(lines)
                }
            }
        }
    }

    Process {
        id: clipboardShareProc
        command: [
            "bash", "-c",
            `mkdir -p '${StringUtils.shellSingleQuoteEscape(Directories.dropCache)}'; ` +
            `types=$(wl-paste --list-types 2>/dev/null || true); ` +
            `ts=$(date +%s); ` +
            `if echo "$types" | grep -q '^image/png$'; then ` +
            `  out='${StringUtils.shellSingleQuoteEscape(Directories.dropCache)}/clipboard-'"$ts"'.png'; ` +
            `  wl-paste -t image/png > "$out" && printf 'FILE:%s' "$out"; ` +
            `elif echo "$types" | grep -qE '^image/(jpeg|webp)$'; then ` +
            `  out='${StringUtils.shellSingleQuoteEscape(Directories.dropCache)}/clipboard-'"$ts"'.png'; ` +
            `  wl-paste -t "$(echo "$types" | grep -m1 -E '^image/(jpeg|webp)$')" | magick - png:"$out" && printf 'FILE:%s' "$out"; ` +
            `else ` +
            `  txt=$(wl-paste --no-newline 2>/dev/null || true); ` +
            `  [ -n "$txt" ] && printf 'TEXT:%s' "$txt"; ` +
            `fi`
        ]
        stdout: StdioCollector {
            id: clipCollector
            onStreamFinished: {
                const out = clipCollector.text
                if (out.startsWith("FILE:")) {
                    root.sharePaths([out.slice(5).trim()])
                    root.copied(Translation.tr("Clipboard image shared"))
                } else if (out.startsWith("TEXT:")) {
                    const txt = out.slice(5)
                    if (txt.trim().length > 0) {
                        root.sendText(txt)
                        root.copied(Translation.tr("Clipboard text shared"))
                    }
                } else {
                    root.copied(Translation.tr("Clipboard is empty"))
                }
            }
        }
    }
}
