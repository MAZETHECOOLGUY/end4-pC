pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Emojis.
 */
Singleton {
    id: root
    property string emojiScriptPath: `${Directories.config}/hypr/hyprland/scripts/fuzzel-emoji.sh`
    property string lineBeforeData: "### DATA ###"
    property bool sloppySearch: Config.options?.search.sloppy ?? false
    property real scoreThreshold: 0.2
    property list<var> list: []
    property var _preparedEntries: null
    readonly property int idleReleaseMs: 120000

    function ensureLoaded() {
        releaseTimer.restart();
        if (root.list.length > 0) return;
        emojiFileView.blockLoading = true;
        emojiFileView.path = FileUtils.trimFileProtocol(root.emojiScriptPath);
        const fileContent = emojiFileView.text();
        emojiFileView.path = "";
        if (fileContent && fileContent.length > 0) {
            root.updateEmojis(fileContent);
        }
    }

    function getPreparedEntries() {
        root.ensureLoaded();
        if (!root._preparedEntries) {
            root._preparedEntries = root.list.map(a => ({
                name: Fuzzy.prepare(`${a}`),
                entry: a
            }));
        }
        return root._preparedEntries;
    }

    Timer {
        id: releaseTimer
        interval: root.idleReleaseMs
        onTriggered: {
            root.list = [];
            root._preparedEntries = null;
        }
    }

    function fuzzyQuery(search: string, limit): var {
        root.ensureLoaded();
        const maxResults = (limit && limit > 0) ? limit : 50;
        if (!search || search.trim() === "") {
            return root.list.slice(0, maxResults);
        }
        if (root.sloppySearch) {
            const q = search.toLowerCase();
            const results = root.list.slice(0, 100).map(str => ({
                entry: str,
                score: Levendist.computeTextMatchScore(str.toLowerCase(), q)
            })).filter(item => item.score > root.scoreThreshold)
                .sort((a, b) => b.score - a.score);
            return results.slice(0, maxResults).map(item => item.entry);
        }

        return Fuzzy.go(search, root.getPreparedEntries(), {
            limit: maxResults,
            key: "name"
        }).map(r => r.obj.entry);
    }

    function load() {
        root.ensureLoaded();
    }

    function updateEmojis(fileContent) {
        const lines = fileContent.split("\n");
        const dataIndex = lines.indexOf(root.lineBeforeData);
        if (dataIndex === -1) {
            console.warn("No data section found in emoji script file.");
            return;
        }
        const emojis = lines.slice(dataIndex + 1).filter(line => line.trim() !== "");
        root.list = emojis.map(line => line.trim());
        root._preparedEntries = null;
    }

    FileView {
        id: emojiFileView
        path: ""
        watchChanges: false
    }
}
