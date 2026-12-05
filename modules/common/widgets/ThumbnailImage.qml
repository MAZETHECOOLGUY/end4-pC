import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

/**
 * Thumbnail image. It currently generates to the right place at the right size, but does not handle metadata/maintenance on modification.
 * See Freedesktop's spec: https://specifications.freedesktop.org/thumbnail-spec/thumbnail-spec-latest.html
 */
StyledImage {
    id: root

    property bool generateThumbnail: true
    required property string sourcePath
    property string thumbnailSizeName: Images.thumbnailSizeNameForDimensions(sourceSize.width, sourceSize.height)
    property string thumbnailPath: {
        if (sourcePath.length == 0) return;
        const resolvedUrlWithoutFileProtocol = FileUtils.trimFileProtocol(`${Qt.resolvedUrl(sourcePath)}`);
        const encodedUrlWithoutFileProtocol = resolvedUrlWithoutFileProtocol.split("/").map(part => encodeURIComponent(part)).join("/");
        const md5Hash = Qt.md5(`file://${encodedUrlWithoutFileProtocol}`);
        return `${Directories.genericCache}/thumbnails/${thumbnailSizeName}/${md5Hash}.png`;
    }
    source: thumbnailPath

    asynchronous: true
    smooth: true
    mipmap: false

    opacity: status === Image.Ready ? 1 : 0
    Behavior on opacity {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }

    function ensureThumbnail() {
        if (!root.generateThumbnail || root.sourcePath.length === 0 || root.sourceSize.width <= 0) return;
        thumbnailGeneration.running = false;
        thumbnailGeneration.running = true;
    }

    onSourceSizeChanged: ensureThumbnail()
    onSourcePathChanged: ensureThumbnail()
    Component.onCompleted: ensureThumbnail()
    Process {
        id: thumbnailGeneration
        command: {
            const maxSize = Images.thumbnailSizes[root.thumbnailSizeName];
            const thumbPath = FileUtils.trimFileProtocol(root.thumbnailPath);
            // Paths are passed as positional args ($1..$3), never interpolated into the
            // script, so quotes in file names can neither break nor inject into it.
            // Exit codes: 0 = already cached, 1 = generated, 2 = failed.
            return ["bash", "-c", `
                thumb="$1"; src="$2"; max="$3"
                [ -f "$thumb" ] && exit 0
                mkdir -p "$(dirname "$thumb")"
                tmp="$thumb.$$.tmp.png"
                trap 'kill "$pid" 2>/dev/null; rm -f "$tmp"' EXIT
                case "\${src,,}" in
                    *.mp4|*.webm|*.mkv|*.avi|*.mov)
                        ffmpeg -nostdin -hide_banner -loglevel error -y -ss 1 -i "$src" -vframes 1 \
                            -vf "scale='min($max,iw)':'min($max,ih)':force_original_aspect_ratio=decrease" "$tmp" & pid=$!
                        wait "$pid" && [ -s "$tmp" ] && mv "$tmp" "$thumb" && exit 1
                        ffmpeg -nostdin -hide_banner -loglevel error -y -i "$src" -vframes 1 \
                            -vf "scale='min($max,iw)':'min($max,ih)':force_original_aspect_ratio=decrease" "$tmp" & pid=$!
                        wait "$pid" && [ -s "$tmp" ] && mv "$tmp" "$thumb" && exit 1
                        exit 2
                        ;;
                    *)
                        magick "$src" -resize "$max"x"$max" "$tmp" & pid=$!
                        wait "$pid" && mv "$tmp" "$thumb" && exit 1
                        exit 2
                        ;;
                esac
            `, "_", thumbPath, root.sourcePath, `${maxSize}`]
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 1) {
                root.source = "";
                root.source = root.thumbnailPath;
            }
        }
    }
}
