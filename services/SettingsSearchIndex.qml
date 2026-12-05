pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common.functions

Singleton {
    id: root

    property var indexedPages: null
    property string indexedLang: ""
    readonly property int idleReleaseMs: 300000

    readonly property var labelledTypes: [
        "ConfigSwitch", "ConfigSpinBox", "ConfigTextArea", "ConfigSelectionArray",
        "ConfigComboBox", "ConfigSlider", "ConfigSelectionShapeArray", "ConfigRow",
        "ColorSelectionArray", "ContentSubsection"
    ]

    function parsePage(source, pageNameLower) {
        const typeOpen = /^\s*([A-Z][\w.]*)\s*\{/;
        const labelProp = /^\s*(title|text):\s*Translation\.tr\(\s*(?:"((?:[^"\\]|\\.)*)"|'((?:[^'\\]|\\.)*)')\s*\)/;
        const entries = [];
        const stack = [];
        let section = "";
        let sectionTr = "";
        let subsection = "";
        let subsectionTr = "";
        for (const line of source.split("\n")) {
            const prop = line.match(labelProp);
            const type = stack.length > 0 ? stack[stack.length - 1] : null;
            if (prop && type) {
                const rawLabel = (prop[2] ?? prop[3]).replace(/\\(["'])/g, "$1");
                const labelTr = Translation.tr(rawLabel);
                const labelLower = labelTr.toLowerCase();
                const rawLower = rawLabel.toLowerCase();
                if (type === "ContentSection" && prop[1] === "title") {
                    section = rawLabel;
                    sectionTr = labelTr;
                    subsection = "";
                    subsectionTr = "";
                    entries.push({
                        kind: "section",
                        rawSection: section,
                        section: sectionTr,
                        rawSubsection: "",
                        subsection: "",
                        rawLabel: rawLabel,
                        label: labelTr,
                        labelLower: labelLower,
                        rawLower: rawLower,
                        haystack: `${labelLower} ${rawLower} ${pageNameLower}`
                    });
                } else if (root.labelledTypes.includes(type)) {
                    const isSub = type === "ContentSubsection";
                    const entryRawSub = isSub ? "" : subsection;
                    const entrySubTr = isSub ? "" : subsectionTr;
                    entries.push({
                        kind: "option",
                        rawSection: section,
                        section: sectionTr,
                        rawSubsection: entryRawSub,
                        subsection: entrySubTr,
                        rawLabel: rawLabel,
                        label: labelTr,
                        labelLower: labelLower,
                        rawLower: rawLower,
                        haystack: `${labelLower} ${rawLower} ${sectionTr.toLowerCase()} ${pageNameLower}`
                    });
                    if (isSub) {
                        subsection = rawLabel;
                        subsectionTr = labelTr;
                    }
                }
            }
            const opens = (line.match(/\{/g) || []).length;
            const closes = (line.match(/\}/g) || []).length;
            for (let i = 0; i < closes; i++) stack.pop();
            const typeMatch = line.match(typeOpen);
            for (let i = 0; i < opens; i++) stack.push(i === 0 && typeMatch ? typeMatch[1] : null);
        }
        return entries;
    }

    function ensureIndexed() {
        releaseTimer.restart();
        const lang = Translation.languageCode;
        if (root.indexedPages !== null && root.indexedLang === lang) return;

        const built = [];
        pageReader.blockLoading = true;
        for (const page of SettingsPages.pages) {
            const pageNameLower = page.name.toLowerCase();
            pageReader.path = FileUtils.trimFileProtocol(Quickshell.shellPath(page.path));
            const src = pageReader.text();
            built.push({
                id: page.id,
                name: page.name,
                nameLower: pageNameLower,
                icon: page.icon,
                entries: src ? root.parsePage(src, pageNameLower) : []
            });
        }
        pageReader.path = "";
        root.indexedPages = built;
        root.indexedLang = lang;
    }

    Timer {
        id: releaseTimer
        interval: root.idleReleaseMs
        onTriggered: root.indexedPages = null
    }

    FileView {
        id: pageReader
        path: ""
        watchChanges: false
    }

    function search(query, limit) {
        const tokens = query.toLowerCase().trim().split(/\s+/).filter(t => t.length > 0);
        if (tokens.length === 0) return [];

        root.ensureIndexed();
        const results = [];
        for (const page of root.indexedPages) {
            const pageScore = root.scoreText(page.nameLower, tokens);
            if (pageScore > 0) {
                results.push({
                    pageId: page.id, pageName: page.name, icon: page.icon,
                    kind: "page", section: "", label: page.name, rawLabel: page.name, rawSection: "", rawSubsection: "", subsection: "",
                    score: pageScore + 50
                });
            }
            for (const entry of page.entries) {
                let allMatch = true;
                for (let i = 0; i < tokens.length; i++) {
                    if (!entry.haystack.includes(tokens[i])) {
                        allMatch = false;
                        break;
                    }
                }
                if (!allMatch) continue;
                const labelScore = Math.max(
                    root.scoreText(entry.labelLower, tokens),
                    root.scoreText(entry.rawLower, tokens)
                );
                results.push({
                    pageId: page.id, pageName: page.name, icon: page.icon,
                    kind: entry.kind, section: entry.section, label: entry.label,
                    rawLabel: entry.rawLabel, rawSection: entry.rawSection,
                    subsection: entry.subsection, rawSubsection: entry.rawSubsection,
                    score: labelScore + (entry.kind === "section" ? 10 : 0)
                });
            }
        }
        results.sort((a, b) => b.score - a.score);
        return results.slice(0, limit);
    }

    function scoreText(text, tokens) {
        let score = 0;
        for (const token of tokens) {
            const at = text.indexOf(token);
            if (at < 0) continue;
            if (text === token) score += 100;
            else if (at === 0) score += 60;
            else if (text[at - 1] === " ") score += 40;
            else score += 20;
        }
        return score;
    }
}
