pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.functions
import Quickshell
import Quickshell.Io
import QtQuick

/**
 * Local-first developer & quick utilities service for the Toolbox sidebar tab.
 * Wraps `qalc` for math/units/currency/base conversions and `toolbox_util.py`
 * for cryptographically secure generators, Base64/URL encoding, and hashing.
 */
Singleton {
    id: root

    signal copied(string label)

    // Calculator state
    property string liveExpression: ""
    property string liveResult: ""
    property string liveError: ""
    property bool calcBusy: false
    property var history: [] // [{ expr, result }]

    readonly property string utilScriptPath: `${FileUtils.trimFileProtocol(Directories.scriptPath)}/toolbox/toolbox_util.py`

    function normalizeExpression(raw) {
        let s = (raw ?? "").trim()
        if (s.length === 0) return ""
        // Convert shorthand temperature units (e.g. "25 C to F" / "77f to c" / "25 degC to degF") into qalc celsius / fahrenheit
        s = s.replace(/(-?\d+(?:\.\d+)?)\s*(?:°|deg)?\s*([cCfF])\s+(to|in)\s+(?:°|deg)?\s*([cCfF])\b/g, (m, num, u1, kw, u2) => {
            const a = u1.toLowerCase() === "c" ? "celsius" : "fahrenheit"
            const b = u2.toLowerCase() === "c" ? "celsius" : "fahrenheit"
            return `${num} ${a} ${kw} ${b}`
        })
        return s
    }

    function evaluate(expr, commit = false) {
        const trimmed = (expr ?? "").trim()
        root.liveExpression = trimmed
        if (trimmed.length === 0) {
            calcProc.running = false
            root.liveResult = ""
            root.liveError = ""
            root.calcBusy = false
            return
        }

        const normalized = root.normalizeExpression(trimmed)
        calcProc.running = false
        calcProc.pendingExpr = trimmed
        calcProc.pendingCommit = commit
        calcProc.command = ["qalc", "-t", "--", normalized]
        root.calcBusy = true
        calcProc.running = true
    }

    function clearHistory() {
        root.history = []
    }

    function copyText(text, label = "") {
        const str = String(text ?? "")
        if (str.length === 0) return
        const esc = StringUtils.shellSingleQuoteEscape(str)
        Quickshell.execDetached(["bash", "-c", `printf '%s' '${esc}' | wl-copy >/dev/null 2>&1`])
        root.copied(label || Translation.tr("Copied"))
    }

    function pasteClipboard(callback) {
        if (!callback) return
        const proc = pasteProcComponent.createObject(root, { callback: callback })
        proc.running = true
    }

    function runUtility(args, stdinText, callback) {
        const proc = utilProcComponent.createObject(root, {
            command: ["python3", root.utilScriptPath, ...args],
            pendingStdin: stdinText ?? "",
            callback: callback
        })
        proc.running = true
    }

    Process {
        id: calcProc
        property string pendingExpr: ""
        property bool pendingCommit: false

        stdout: StdioCollector {
            id: calcStdout
            onStreamFinished: {
                const rawOut = calcStdout.text.trim()
                root.calcBusy = false
                if (rawOut.length === 0) {
                    root.liveResult = ""
                    root.liveError = Translation.tr("Could not evaluate expression")
                    return
                }
                // Take the last non-empty line in case qalc prints a multi-line note
                const lines = rawOut.split("\n").map(l => l.trim()).filter(l => l.length > 0)
                const answer = lines.length > 0 ? lines[lines.length - 1] : rawOut
                root.liveResult = answer
                root.liveError = ""

                if (calcProc.pendingCommit && answer.length > 0) {
                    const entry = { expr: calcProc.pendingExpr, result: answer }
                    const filtered = root.history.filter(item => !(item.expr === entry.expr && item.result === entry.result))
                    root.history = [entry, ...filtered].slice(0, 30)
                }
            }
        }

        onExited: (exitCode) => {
            if (exitCode !== 0 && root.calcBusy) {
                root.calcBusy = false
                root.liveResult = ""
                root.liveError = Translation.tr("Invalid expression")
            }
        }
    }

    Component {
        id: utilProcComponent
        Process {
            id: proc
            property string pendingStdin: ""
            property var callback: null
            stdinEnabled: true

            onRunningChanged: {
                if (proc.running) {
                    if (proc.pendingStdin.length > 0) {
                        proc.write(proc.pendingStdin)
                    }
                    proc.stdinEnabled = false
                }
            }

            stdout: StdioCollector {
                id: collector
                onStreamFinished: {
                    if (proc.callback) {
                        try {
                            proc.callback(JSON.parse(collector.text.trim()))
                        } catch (e) {
                            proc.callback({ error: String(e) })
                        }
                    }
                }
            }

            onExited: Qt.callLater(() => proc.destroy())
        }
    }

    Component {
        id: pasteProcComponent
        Process {
            id: pproc
            property var callback: null
            command: ["wl-paste", "--no-newline"]

            stdout: StdioCollector {
                id: pcollector
                onStreamFinished: {
                    if (pproc.callback) pproc.callback(pcollector.text)
                }
            }

            onExited: Qt.callLater(() => pproc.destroy())
        }
    }
}
