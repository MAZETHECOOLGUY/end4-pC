pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.functions
import qs.services
import Quickshell
import Quickshell.Io
import QtQuick

/**
 * Multi-provider image, meme, and GIF search service for the left sidebar.
 * Supports Meme API, Openverse (no API key), plus Pexels and Giphy (free API keys via KeyringStorage).
 */
Singleton {
    id: root

    signal responseFinished()
    signal imageCopied(string imageId, bool ok, string mode)

    property var items: []
    property int runningRequests: 0
    property int currentPage: 1
    property string lastQuery: ""
    property string errorMessage: ""
    property bool hasLoadedOnce: false

    readonly property string defaultUserAgent: Config.options?.networking?.userAgent
        || "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/123.0.0.0 Safari/537.36"

    readonly property var providerOrder: ["memes", "openverse", "pexels", "giphy"]

    readonly property var providers: ({
        "memes": {
            id: "memes",
            name: Translation.tr("Memes"),
            icon: "sentiment_very_satisfied",
            url: "https://meme-api.com",
            requiresKey: false,
            supportsNsfw: true,
            placeholder: Translation.tr("Subreddit (e.g. catmemes) or Enter for hot memes"),
            presets: ["hot", "memes", "dankmemes", "me_irl", "ProgrammerHumor", "wholesomememes", "catmemes"],
            keyUrl: ""
        },
        "openverse": {
            id: "openverse",
            name: Translation.tr("Openverse"),
            icon: "public",
            url: "https://openverse.org",
            requiresKey: false,
            supportsNsfw: true,
            placeholder: Translation.tr("Search 800M+ open photos & illustrations..."),
            presets: ["aesthetic", "cats", "minimal", "cyberpunk", "nature", "architecture", "vintage"],
            keyUrl: ""
        },
        "pexels": {
            id: "pexels",
            name: Translation.tr("Pexels"),
            icon: "photo_camera",
            url: "https://www.pexels.com",
            requiresKey: true,
            supportsNsfw: false,
            placeholder: Translation.tr("Search Pexels photos (or Enter for curated)..."),
            presets: ["curated", "wallpaper", "minimal", "neon", "cats", "cars", "landscape"],
            keyUrl: "https://www.pexels.com/api/"
        },
        "giphy": {
            id: "giphy",
            name: Translation.tr("Giphy"),
            icon: "gif_box",
            url: "https://giphy.com",
            requiresKey: true,
            supportsNsfw: true,
            placeholder: Translation.tr("Search reaction GIFs (or Enter for trending)..."),
            presets: ["trending", "reaction", "cat", "bruh", "coding", "anime", "laugh"],
            keyUrl: "https://developers.giphy.com/dashboard/"
        }
    })

    readonly property string currentProvider: {
        const p = Persistent.states.explore.provider
        return providers[p] ? p : "memes"
    }
    readonly property var currentProviderInfo: providers[currentProvider]
    readonly property bool allowNsfw: Persistent.states.explore.allowNsfw

    readonly property string currentApiKey: getApiKey(currentProvider)
    readonly property bool needsApiKey: Boolean(currentProviderInfo?.requiresKey) && currentApiKey.length === 0

    property var activeXhr: null
    property int requestToken: 0

    function getApiKey(providerId) {
        if (!providerId) return ""
        const val = KeyringStorage.keyringData?.apiKeys?.[providerId]
        return (typeof val === "string") ? val.trim() : ""
    }

    function setApiKey(providerId, key) {
        const trimmed = (key ?? "").trim()
        KeyringStorage.setNestedField(["apiKeys", providerId], trimmed)
        root.errorMessage = ""
        if (trimmed.length > 0 && providerId === root.currentProvider) {
            root.search(root.lastQuery, 1, false)
        }
    }

    function setProvider(providerId) {
        if (!providers[providerId]) return
        if (Persistent.states.explore.provider === providerId && root.items.length > 0) return
        Persistent.states.explore.provider = providerId
        root.errorMessage = ""
        root.items = []
        root.currentPage = 1
        root.lastQuery = ""
        if (!providers[providerId].requiresKey || getApiKey(providerId).length > 0) {
            root.search("", 1, false)
        }
    }

    function clearItems() {
        if (root.activeXhr) {
            root.activeXhr.abort()
            root.activeXhr = null
        }
        root.items = []
        root.errorMessage = ""
        root.currentPage = 1
    }

    function loadMore() {
        if (root.runningRequests > 0) return
        root.search(root.lastQuery, root.currentPage + 1, true)
    }

    function refresh() {
        root.search(root.lastQuery, 1, false)
    }

    function ensureInitialLoad() {
        if (!KeyringStorage.loaded) KeyringStorage.fetchKeyringData()
        if (root.hasLoadedOnce || root.runningRequests > 0 || root.needsApiKey) return
        root.hasLoadedOnce = true
        root.search("", 1, false)
    }

    function isGifUrl(url) {
        return /\.gif(\?|$)/i.test(url || "")
    }

    function search(query, page = 1, append = false) {
        const providerId = root.currentProvider
        const info = root.providers[providerId]
        const trimmed = (query ?? "").trim()
        const limit = Math.max(10, Math.min(30, Config.options.sidebar.explore.limit || 20))
        const nsfw = root.allowNsfw

        root.lastQuery = trimmed
        root.currentPage = page
        root.errorMessage = ""
        root.hasLoadedOnce = true

        if (info.requiresKey && getApiKey(providerId).length === 0) {
            if (!append) root.items = []
            return
        }

        if (root.activeXhr) {
            root.activeXhr.abort()
            root.activeXhr = null
            root.runningRequests = Math.max(0, root.runningRequests - 1)
        }

        const apiKey = getApiKey(providerId)
        let url = ""
        let authHeader = ""

        if (providerId === "memes") {
            const sub = (trimmed.length === 0 || trimmed.toLowerCase() === "hot")
                ? ""
                : trimmed.replace(/^r\//i, "").replace(/[^a-zA-Z0-9_]/g, "")
            url = sub.length > 0
                ? `https://meme-api.com/gimme/${encodeURIComponent(sub)}/${limit}`
                : `https://meme-api.com/gimme/${limit}`
        } else if (providerId === "openverse") {
            const q = trimmed.length > 0 ? trimmed : "photography"
            url = `https://api.openverse.org/v1/images/?q=${encodeURIComponent(q)}&page=${page}&page_size=${limit}&mature=${nsfw ? "true" : "false"}`
        } else if (providerId === "pexels") {
            const isCurated = trimmed.length === 0 || trimmed.toLowerCase() === "curated"
            url = isCurated
                ? `https://api.pexels.com/v1/curated?per_page=${limit}&page=${page}`
                : `https://api.pexels.com/v1/search?query=${encodeURIComponent(trimmed)}&per_page=${limit}&page=${page}`
            authHeader = apiKey
        } else if (providerId === "giphy") {
            const isTrending = trimmed.length === 0 || trimmed.toLowerCase() === "trending"
            const offset = (page - 1) * limit
            const rating = nsfw ? "r" : "pg-13"
            url = isTrending
                ? `https://api.giphy.com/v1/gifs/trending?api_key=${encodeURIComponent(apiKey)}&limit=${limit}&offset=${offset}&rating=${rating}`
                : `https://api.giphy.com/v1/gifs/search?api_key=${encodeURIComponent(apiKey)}&q=${encodeURIComponent(trimmed)}&limit=${limit}&offset=${offset}&rating=${rating}`
        }

        if (!append) root.items = []

        const token = ++root.requestToken
        const xhr = new XMLHttpRequest()
        root.activeXhr = xhr
        root.runningRequests++

        xhr.open("GET", url)
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            if (token !== root.requestToken) return

            root.activeXhr = null
            root.runningRequests = Math.max(0, root.runningRequests - 1)

            if (xhr.status === 200) {
                try {
                    const data = JSON.parse(xhr.responseText)
                    const mapped = root.parseResponse(providerId, data, nsfw)
                    if (append) {
                        const seen = new Set(root.items.map(it => it.id))
                        const fresh = mapped.filter(it => !seen.has(it.id))
                        root.items = [...root.items, ...fresh]
                        if (fresh.length === 0 && root.items.length === 0) {
                            root.errorMessage = Translation.tr("No results found.")
                        }
                    } else {
                        root.items = mapped
                        if (mapped.length === 0) {
                            root.errorMessage = Translation.tr("No results found. Try another search.")
                        }
                    }
                } catch (e) {
                    console.log("[ImageSearch] Failed to parse response:", e)
                    root.errorMessage = Translation.tr("Could not parse response from %1.").arg(info.name)
                }
            } else if (xhr.status === 401 || xhr.status === 403) {
                root.errorMessage = info.requiresKey
                    ? Translation.tr("Invalid or unauthorized %1 API key. Update it with /key <API_KEY>.").arg(info.name)
                    : Translation.tr("Access denied by %1 (HTTP %2).").arg(info.name).arg(xhr.status)
            } else if (xhr.status === 429) {
                root.errorMessage = Translation.tr("Rate limit reached on %1. Try again shortly or switch providers.").arg(info.name)
            } else if (xhr.status !== 0) {
                root.errorMessage = Translation.tr("Request failed (HTTP %1). Check your query or subreddit name.").arg(xhr.status)
            }
            root.responseFinished()
        }

        try {
            xhr.setRequestHeader("User-Agent", root.defaultUserAgent)
            xhr.setRequestHeader("Accept", "application/json")
            if (authHeader.length > 0) {
                xhr.setRequestHeader("Authorization", authHeader)
            }
            xhr.send()
        } catch (err) {
            console.log("[ImageSearch] XHR error:", err)
            root.activeXhr = null
            root.runningRequests = Math.max(0, root.runningRequests - 1)
            root.errorMessage = Translation.tr("Network error while contacting %1.").arg(info.name)
        }
    }

    function parseResponse(providerId, data, allowNsfw) {
        if (providerId === "memes") {
            const list = Array.isArray(data?.memes) ? data.memes : (data?.url ? [data] : [])
            return list
                .filter(item => item && item.url && (!item.nsfw || allowNsfw))
                .map(item => {
                    const gif = root.isGifUrl(item.url)
                    const previews = Array.isArray(item.preview) ? item.preview : []
                    const thumb = gif
                        ? item.url
                        : (previews.length >= 2 ? previews[Math.min(previews.length - 1, 3)] : (previews[0] ?? item.url))
                    return {
                        id: item.postLink || item.url,
                        title: item.title || "Meme",
                        subtitle: item.subreddit ? `r/${item.subreddit}` : "Reddit",
                        width: 0,
                        height: 0,
                        aspectRatio: 0,
                        previewUrl: thumb,
                        fullUrl: item.url,
                        sourceUrl: item.postLink || item.url,
                        isGif: gif,
                        isNsfw: Boolean(item.nsfw),
                        provider: "memes"
                    }
                })
        }

        if (providerId === "openverse") {
            const list = Array.isArray(data?.results) ? data.results : []
            return list
                .filter(item => {
                    const directUrl = item?.url || ""
                    return directUrl.length > 0 && !/\.(svg|tiff?)(\?|$)/i.test(directUrl)
                })
                .map(item => {
                    const w = Number(item.width) || 0
                    const h = Number(item.height) || 0
                    const full = item.url
                    return {
                        id: String(item.id || full),
                        title: item.title || "Image",
                        subtitle: item.creator || item.source || "Openverse",
                        width: w,
                        height: h,
                        aspectRatio: (w > 0 && h > 0) ? (w / h) : 0,
                        previewUrl: item.thumbnail || full,
                        fullUrl: full,
                        sourceUrl: item.foreign_landing_url || full,
                        isGif: root.isGifUrl(full),
                        isNsfw: Boolean(item.mature),
                        manualPreview: true,
                        provider: "openverse"
                    }
                })
        }

        if (providerId === "pexels") {
            const list = Array.isArray(data?.photos) ? data.photos : []
            return list
                .filter(item => item && item.src)
                .map(item => {
                    const w = Number(item.width) || 0
                    const h = Number(item.height) || 0
                    return {
                        id: String(item.id),
                        title: item.alt || (item.photographer ? `Photo by ${item.photographer}` : "Pexels"),
                        subtitle: item.photographer || "Pexels",
                        width: w,
                        height: h,
                        aspectRatio: (w > 0 && h > 0) ? (w / h) : 0,
                        previewUrl: item.src.medium || item.src.large || item.src.original,
                        fullUrl: item.src.large2x || item.src.original || item.src.large,
                        sourceUrl: item.url || item.src.original,
                        isGif: false,
                        isNsfw: false,
                        provider: "pexels"
                    }
                })
        }

        if (providerId === "giphy") {
            const list = Array.isArray(data?.data) ? data.data : []
            return list
                .filter(item => item && item.images)
                .map(item => {
                    const fw = item.images.fixed_width || item.images.downsized || item.images.original || {}
                    const orig = item.images.original || fw
                    const w = parseInt(fw.width, 10) || parseInt(orig.width, 10) || 200
                    const h = parseInt(fw.height, 10) || parseInt(orig.height, 10) || 200
                    return {
                        id: String(item.id),
                        title: item.title || "GIF",
                        subtitle: item.username ? `@${item.username}` : "Giphy",
                        width: w,
                        height: h,
                        aspectRatio: (w > 0 && h > 0) ? (w / h) : 1,
                        previewUrl: fw.url || orig.url,
                        fullUrl: orig.url || fw.url,
                        sourceUrl: item.url || orig.url,
                        isGif: true,
                        isNsfw: item.rating === "r",
                        provider: "giphy"
                    }
                })
        }

        return []
    }

    function safeFileExtension(imageData) {
        if (imageData.isGif) return "gif"
        const cleanUrl = (imageData.fullUrl || "").split("?")[0]
        const match = cleanUrl.match(/\.([a-zA-Z0-9]{2,5})$/)
        return match ? match[1].toLowerCase() : "jpg"
    }

    function copyImage(imageData, mode = "auto") {
        if (!imageData || !imageData.fullUrl) return
        if (mode === "url") {
            const urlEsc = StringUtils.shellSingleQuoteEscape(imageData.fullUrl)
            Quickshell.execDetached(["bash", "-c", `printf '%s' '${urlEsc}' | wl-copy >/dev/null 2>&1`])
            root.imageCopied(imageData.id, true, "url")
            return
        }

        const ext = safeFileExtension(imageData)
        const cacheDir = StringUtils.shellSingleQuoteEscape(Directories.explorePreviews)
        const filePath = `${Directories.explorePreviews}/${Qt.md5(imageData.fullUrl)}.${ext}`
        const fileEsc = StringUtils.shellSingleQuoteEscape(filePath)
        const urlEsc = StringUtils.shellSingleQuoteEscape(imageData.fullUrl)
        const uaEsc = StringUtils.shellSingleQuoteEscape(root.defaultUserAgent)

        const copyAsGif = imageData.isGif && mode !== "png"
        const copyCmd = copyAsGif
            ? `wl-copy -t image/gif < '${fileEsc}' >/dev/null 2>&1`
            : `if file -b --mime-type '${fileEsc}' | grep -qi '^image/png$'; then wl-copy -t image/png < '${fileEsc}' >/dev/null 2>&1; else magick '${fileEsc}[0]' png:- | wl-copy -t image/png >/dev/null 2>&1; fi`

        copyProc.running = false
        copyProc.targetId = imageData.id
        copyProc.targetMode = copyAsGif ? "gif" : "png"
        const uaArg = imageData.provider === "openverse" ? "" : ` -H 'User-Agent: ${uaEsc}'`
        copyProc.command = [
            "bash", "-c",
            `mkdir -p '${cacheDir}' && ([ -s '${fileEsc}' ] || curl -fsSL${uaArg} '${urlEsc}' -o '${fileEsc}') && ${copyCmd}`
        ]
        copyProc.running = true
    }

    function downloadImage(imageData) {
        if (!imageData || !imageData.fullUrl) return
        const ext = safeFileExtension(imageData)
        const slug = (imageData.title || "image")
            .toLowerCase()
            .replace(/[^a-z0-9]+/g, "-")
            .replace(/^-+|-+$/g, "")
            .slice(0, 42) || "image"
        const fileName = `${slug}-${Qt.md5(imageData.fullUrl).slice(0, 6)}.${ext}`
        const dirEsc = StringUtils.shellSingleQuoteEscape(Directories.exploreDownloads)
        const destPath = `${Directories.exploreDownloads}/${fileName}`
        const destEsc = StringUtils.shellSingleQuoteEscape(destPath)
        const urlEsc = StringUtils.shellSingleQuoteEscape(imageData.fullUrl)
        const uaEsc = StringUtils.shellSingleQuoteEscape(root.defaultUserAgent)
        const notifTitle = StringUtils.shellSingleQuoteEscape(Translation.tr("Download complete"))

        const uaArg = imageData.provider === "openverse" ? "" : ` -H 'User-Agent: ${uaEsc}'`
        Quickshell.execDetached([
            "bash", "-c",
            `mkdir -p '${dirEsc}' && curl -fsSL${uaArg} '${urlEsc}' -o '${destEsc}' && notify-send '${notifTitle}' '${destEsc}' -a 'Shell'`
        ])
    }

    function setAsWallpaper(imageData) {
        if (!imageData || !imageData.fullUrl || imageData.isGif) return
        const ext = safeFileExtension(imageData)
        const fileName = `wallpaper-${Qt.md5(imageData.fullUrl).slice(0, 10)}.${ext}`
        const dirEsc = StringUtils.shellSingleQuoteEscape(Directories.exploreDownloads)
        const destPath = `${Directories.exploreDownloads}/${fileName}`
        const destEsc = StringUtils.shellSingleQuoteEscape(destPath)
        const urlEsc = StringUtils.shellSingleQuoteEscape(imageData.fullUrl)
        const uaEsc = StringUtils.shellSingleQuoteEscape(root.defaultUserAgent)
        const switchEsc = StringUtils.shellSingleQuoteEscape(Directories.wallpaperSwitchScriptPath)

        const uaArg = imageData.provider === "openverse" ? "" : ` -H 'User-Agent: ${uaEsc}'`
        Quickshell.execDetached([
            "bash", "-c",
            `mkdir -p '${dirEsc}' && ([ -s '${destEsc}' ] || curl -fsSL${uaArg} '${urlEsc}' -o '${destEsc}') && '${switchEsc}' --image '${destEsc}'`
        ])
    }

    Process {
        id: copyProc
        property string targetId: ""
        property string targetMode: "png"
        onExited: (exitCode) => {
            root.imageCopied(copyProc.targetId, exitCode === 0, copyProc.targetMode)
        }
    }

    Connections {
        target: KeyringStorage
        function onLoadedChanged() {
            if (KeyringStorage.loaded && root.hasLoadedOnce && root.items.length === 0 && !root.needsApiKey && root.runningRequests === 0) {
                root.search(root.lastQuery, 1, false)
            }
        }
    }

    Component.onCompleted: {
        if (!KeyringStorage.loaded) KeyringStorage.fetchKeyringData()
    }
}
