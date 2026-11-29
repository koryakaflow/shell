pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia
import Caelestia.Config
import qs.services
import qs.utils

// Downloads videos and audio with yt-dlp, for the launcher's downloads mode ("dl"). Fetches what's
// behind a link (a video, or a playlist), offers ways to download it, and runs the downloads in
// the background, keeping track of them.
Singleton {
    id: root

    // Where downloads go
    property string downloadDir: `${Paths.home}/Downloads`
    // Browser to take cookies from, for sites that need a login (or to look like one), as yt-dlp's
    // --cookies-from-browser takes it ("browser:profile path"), a cookies.txt file, or empty for none
    property string cookies: `firefox:${Paths.home}/.config/zen/kbr9e24q.Default (release)`
    // A user agent, "impersonate:<target>" to have yt-dlp impersonate a browser, or empty for none
    property string userAgent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36"

    // The link being looked at, what's behind it once fetched (null until then), and what went wrong
    property string url
    property var info: null
    property bool loading
    property string error
    // Cookies can break a site that works without them (YouTube, which then wants tokens it can't
    // get), so a link that fails with them is tried without, and downloaded the same way
    property bool withoutCookies

    // Downloads going on, newest first. Finished ones go, the notification saying how it went.
    property var jobs: []

    // The playlist item expanded to show how it can be downloaded (its index, -1 for none), and
    // what's behind it (fetched if the playlist didn't have its formats)
    property int openEntry: -1
    property var entryInfo: null
    property bool entryLoading
    property string entryError
    // The playlist item for the list to select as the options change (-1 for the top)
    property int selectedEntry: -1
    // When the last item expanded, for its options to grow out only then
    property real expandedAt
    // The item collapsing, whose options stay (shrinking away) until they've gone
    property int collapsingEntry: -1
    property var collapsingRows: []

    // Rows are made once and kept, so expanding an item only adds its options and collapsing it only
    // takes them away: the list sees the rest as the same rows, rather than all of them new
    property var baseRows: []
    // An expanded item's options by its index, kept for expanding it again
    property var childRows: ({})
    // Under the expanded item while its formats load, or if they couldn't be
    property var statusRow: null
    readonly property var expandedRows: openEntry < 0 ? [] : childRows[openEntry] ?? (statusRow ? [statusRow] : [])

    readonly property var options: {
        let rows = baseRows;
        if (collapsingEntry >= 0)
            rows = insertAfter(rows, collapsingEntry, collapsingRows);
        if (openEntry >= 0)
            rows = insertAfter(rows, openEntry, expandedRows);
        return rows;
    }

    // Rows put under a playlist item's
    function insertAfter(rows: var, entry: int, extra: var): var {
        const at = rows.findIndex(r => r.kind === "entry" && r.index === entry);
        return at < 0 ? rows : [...rows.slice(0, at + 1), ...extra, ...rows.slice(at + 1)];
    }

    onInfoChanged: {
        childRows = {};
        baseRows = info ? buildOptions(info) : [];
    }

    function query(search: string): var {
        return options;
    }

    // Arguments every yt-dlp call gets
    function commonArgs(): var {
        const args = ["--no-warnings"];

        const cookies = withoutCookies ? "" : root.cookies.trim();
        if (cookies.endsWith(".txt"))
            args.push("--cookies", Paths.absolutePath(cookies));
        else if (cookies)
            args.push("--cookies-from-browser", cookies);

        const ua = userAgent.trim();
        if (ua.toLowerCase().startsWith("impersonate:"))
            args.push("--impersonate", ua.slice("impersonate:".length).trim());
        else if (ua)
            args.push("--user-agent", ua);

        return args;
    }

    // Looks at a link, after a moment so typing or pasting one in doesn't fetch every bit of it
    function setUrl(link: string): void {
        link = link.trim();
        if (link === url)
            return;

        url = link;
        info = null;
        error = "";
        closeEntry();
        collapseTimer.stop();
        collapsingEntry = -1;
        collapsingRows = [];
        selectedEntry = -1;
        withoutCookies = false;
        fetchProc.running = false;
        loading = /^https?:\/\/\S+$/.test(link);
        if (loading)
            fetchTimer.restart();
        else
            fetchTimer.stop();
    }

    function formatSize(bytes: real): string {
        if (!bytes)
            return "";
        if (bytes >= 1024 ** 3)
            return `${(bytes / 1024 ** 3).toFixed(1)} GB`;
        if (bytes >= 1024 ** 2)
            return `${(bytes / 1024 ** 2).toFixed(1)} MB`;
        return `${Math.round(bytes / 1024)} KB`;
    }

    function formatDuration(seconds: real): string {
        if (!seconds)
            return "";
        seconds = Math.round(seconds);
        const h = Math.floor(seconds / 3600);
        const m = Math.floor(seconds % 3600 / 60);
        const s = String(seconds % 60).padStart(2, "0");
        return h > 0 ? `${h}:${String(m).padStart(2, "0")}:${s}` : `${m}:${s}`;
    }

    function sizeOf(format: var): real {
        return format?.filesize || format?.filesize_approx || 0;
    }

    // A playlist item's own link, if it has one (not just the playlist's)
    function entryLink(entry: var, playlist: var): string {
        const link = entry.url || entry.webpage_url || "";
        return link && link !== playlist.webpage_url && link !== url ? link : "";
    }

    // The best of a video's (or playlist's) thumbnails, if it has any
    function thumbnailOf(item: var): string {
        return item?.thumbnail || item?.thumbnails?.[item.thumbnails.length - 1]?.url || "";
    }

    // The thumbnail to show for an option: its own (a playlist item's, and its formats'), else what's
    // behind the link's, else (for a playlist without one, like an Instagram highlight) its first
    // item's
    function previewOf(option: var): string {
        return option?.thumbnail || thumbnailOf(info) || thumbnailOf(info?.entries?.[0]);
    }

    // Expands a playlist item to show how it can be downloaded (collapsing the one that was), fetching
    // its formats if the playlist doesn't have them (YouTube's, listed flat)
    function openItem(index: int): void {
        const entry = info?.entries?.[index];
        if (!entry)
            return;

        if (index === openEntry)
            return;
        // The one expanded collapses (or one collapsing goes at once, if it's this one again)
        if (openEntry >= 0)
            collapse();
        if (index === collapsingEntry) {
            collapseTimer.stop();
            collapsingEntry = -1;
            collapsingRows = [];
        }

        selectedEntry = index;
        expandedAt = Date.now();
        openEntry = index;
        entryError = "";
        entryProc.running = false;

        statusRow = null;
        if (childRows[index])
            return;

        const link = entryLink(entry, info);
        if (entry.formats?.length > 0 || !link) {
            entryInfo = entry;
            entryLoading = false;
            keepEntryRows();
        } else {
            entryInfo = null;
            entryLoading = true;
            statusRow = {
                kind: "status",
                child: true,
                owner: index,
                icon: "cloud_sync",
                label: "Fetching formats…",
                thumbnail: thumbnailOf(entry)
            };
            fetchEntry();
        }
    }

    function fetchEntry(): void {
        entryError = "";
        entryLoading = true;
        entryProc.exec(["yt-dlp", ...commonArgs(), "-J", "--no-playlist", "--", entryLink(info.entries[openEntry], info)]);
    }

    // Makes the expanded item's options, once it's known what's behind it
    function keepEntryRows(): void {
        // They grow out as they come, even when that's a while after it expanded (fetched)
        expandedAt = Date.now();
        const rows = Object.assign({}, childRows);
        rows[openEntry] = entryOptions();
        childRows = rows;
    }

    // Collapses the expanded item, selecting it
    function closeItem(): void {
        if (openEntry < 0)
            return;
        selectedEntry = openEntry;
        collapse();
    }

    // Its options shrink away, then go
    function collapse(): void {
        collapsingEntry = openEntry;
        collapsingRows = expandedRows;
        collapseTimer.restart();
        closeEntry();
    }

    Timer {
        id: collapseTimer

        interval: Tokens.anim.durations.normal
        onTriggered: {
            root.collapsingEntry = -1;
            root.collapsingRows = [];
        }
    }

    function toggleItem(index: int): void {
        if (openEntry === index)
            closeItem();
        else
            openItem(index);
    }

    function closeEntry(): void {
        entryProc.running = false;
        openEntry = -1;
        entryInfo = null;
        entryLoading = false;
        entryError = "";
        statusRow = null;
    }

    // The expanded playlist item's options, to go under it
    function entryOptions(): var {
        const entry = info.entries[openEntry];
        const link = entryLink(entry, info);
        const thumbnail = thumbnailOf(entryInfo) || thumbnailOf(entry);

        // Items without a link of their own (i.e. Instagram stories, which link to the whole
        // highlight) are picked out of the playlist by their number
        const select = link ? ["--no-playlist"] : ["--yes-playlist", "--playlist-items", String(openEntry + 1)];
        return videoOptions(entryInfo ?? entry, select, link || info.webpage_url || url).map(o => Object.assign(o, {
                thumbnail,
                child: true,
                owner: openEntry
            }));
    }

    // The ways to download what's behind the link: what it is at the top (which downloads it at its
    // best), then presets, then every format
    function buildOptions(info: var): var {
        const header = {
            kind: "info",
            icon: info._type === "playlist" ? "playlist_play" : "smart_display",
            label: info.title || url,
            thumbnail: thumbnailOf(info) || thumbnailOf(info.entries?.[0]),
            detail: [info.uploader ?? info.channel ?? "", info._type === "playlist" ? `${info.entries?.length ?? 0} items` : formatDuration(info.duration)].filter(Boolean).join(" • "),
            target: info.webpage_url || url
        };

        if (info._type === "playlist") {
            const entries = info.entries ?? [];
            return [
                Object.assign(header, {
                    args: ["--yes-playlist", "-f", "bv*+ba/b", "--merge-output-format", "mp4"]
                }),
                {
                    kind: "playlist",
                    icon: "playlist_play",
                    label: `Download all (${entries.length} items)`,
                    detail: "Best quality, MP4",
                    args: ["--yes-playlist", "-f", "bv*+ba/b", "--merge-output-format", "mp4"],
                    target: info.webpage_url || url
                },
                {
                    kind: "playlist",
                    icon: "library_music",
                    label: `Download all as audio (${entries.length} items)`,
                    detail: "MP3",
                    args: ["--yes-playlist", "-f", "ba/b", "-x", "--audio-format", "mp3"],
                    target: info.webpage_url || url
                },
                ...entries.map((e, i) => {
                    const link = entryLink(e, info);
                    return {
                        kind: "entry",
                        index: i,
                        icon: "movie",
                        label: e.title || `Item ${i + 1}`,
                        title: e.title,
                        thumbnail: thumbnailOf(e),
                        detail: [`#${i + 1}`, formatDuration(e.duration), e.uploader ?? e.channel ?? ""].filter(Boolean).join(" • "),
                        // For downloading it at its best without opening it. Items without a link of
                        // their own (i.e. Instagram stories, which link to the whole highlight) are
                        // picked out of the playlist by their number.
                        args: (link ? ["--no-playlist"] : ["--yes-playlist", "--playlist-items", String(i + 1)]).concat(["-f", "bv*+ba/b", "--merge-output-format", "mp4"]),
                        target: link || info.webpage_url || url
                    };
                })
            ];
        }

        return [Object.assign(header, {
                args: ["--no-playlist", "-f", "bv*+ba/b", "--merge-output-format", "mp4"]
            }), ...videoOptions(info, ["--no-playlist"], info.webpage_url || url)];
    }

    // The ways to download a video: presets (best, each resolution, audio), then every format.
    // `select` picks it out of what `target` links to.
    function videoOptions(video: var, select: var, target: string): var {
        const formats = video.formats ?? [];
        const videos = formats.filter(f => f.vcodec && f.vcodec !== "none" && f.ext !== "mhtml");
        const audios = formats.filter(f => (!f.vcodec || f.vcodec === "none") && f.acodec && f.acodec !== "none");
        const bestAudio = audios.reduce((best, f) => (f.abr ?? 0) > (best?.abr ?? 0) ? f : best, null);
        const title = video.title;
        const out = [];

        const best = videos.reduce((best, f) => (f.height ?? 0) * 1000 + (f.fps ?? 0) > (best?.height ?? 0) * 1000 + (best?.fps ?? 0) ? f : best, null);
        out.push({
            kind: "video",
            icon: "high_quality",
            label: "Best quality",
            title,
            detail: [best?.height ? `${best.height}p${best.fps > 30 ? Math.round(best.fps) : ""}` : "", "MP4", formatSize(sizeOf(best) + sizeOf(bestAudio))].filter(Boolean).join(" • "),
            args: [...select, "-f", "bv*+ba/b", "--merge-output-format", "mp4"],
            target
        });

        // One per resolution, at its best frame rate
        const heights = [...new Set(videos.map(f => f.height).filter(h => h))].sort((a, b) => b - a);
        for (const height of heights) {
            const atHeight = videos.filter(f => f.height === height);
            const top = atHeight.reduce((best, f) => (f.fps ?? 0) > (best?.fps ?? 0) ? f : best, null);
            const fps = top?.fps > 30 ? Math.round(top.fps) : "";
            out.push({
                kind: "video",
                icon: "movie",
                label: `${height}p${fps}`,
                title,
                detail: ["MP4", formatSize(sizeOf(top) + sizeOf(bestAudio))].filter(Boolean).join(" • "),
                args: [...select, "-f", `bv*[height=${height}]+ba/b[height=${height}]/bv*[height<=${height}]+ba/b`, "--merge-output-format", "mp4"],
                target
            });
        }

        out.push({
            kind: "audio",
            icon: "music_note",
            label: "Audio only",
            title,
            detail: ["MP3", bestAudio?.abr ? `${Math.round(bestAudio.abr)} kbps` : "", formatSize(sizeOf(bestAudio))].filter(Boolean).join(" • "),
            args: [...select, "-f", "ba/b", "-x", "--audio-format", "mp3"],
            target
        });

        // Newest (usually best) last in yt-dlp's list, so reversed
        for (const f of [...formats].reverse()) {
            if (f.ext === "mhtml")
                continue;
            const isVideo = f.vcodec && f.vcodec !== "none";
            const hasAudio = f.acodec && f.acodec !== "none";
            const res = isVideo ? (f.height ? `${f.height}p${f.fps ? Math.round(f.fps) : ""}` : (f.resolution || "Video")) : "Audio";
            const rate = f.tbr ? (f.tbr > 1000 ? `${(f.tbr / 1000).toFixed(1)} Mbps` : `${Math.round(f.tbr)} kbps`) : "";
            out.push({
                kind: isVideo ? "video" : "audio",
                icon: isVideo ? (hasAudio ? "video_file" : "videocam") : "audio_file",
                label: `${res} • ${f.ext}`,
                title,
                detail: [f.format_note, [f.vcodec, f.acodec].filter(c => c && c !== "none").join(" + "), rate, formatSize(sizeOf(f)), f.format_id].filter(Boolean).join(" • "),
                // A video without sound gets the best audio along with it
                args: [...select, "-f", isVideo && !hasAudio ? `${f.format_id}+ba/${f.format_id}` : f.format_id].concat(isVideo && !hasAudio ? ["--merge-output-format", "mp4"] : []),
                target
            });
        }
        return out;
    }

    // Runs an option: starts its download, or expands or collapses a playlist item. Whether a download
    // started (and so the launcher can close).
    function activate(option: var): bool {
        if (!option || option.kind === "status")
            return false;
        if (option.kind === "entry") {
            toggleItem(option.index);
            return false;
        }

        start(option);
        return true;
    }

    // Alt+Enter: a playlist item at its best without opening it, else just the sound of what's
    // there
    function quick(option: var): bool {
        if (option?.kind === "entry") {
            start(option);
            return true;
        }
        const audio = options.find(o => o.kind === "audio" || (o.kind === "playlist" && o.icon === "library_music"));
        if (!audio)
            return false;
        start(audio);
        return true;
    }

    function start(option: var): void {
        const job = jobComp.createObject(root, {
            title: option.title || info?.title || option.label,
            label: option.label,
            command: ["yt-dlp", ...commonArgs(), ...option.args, "--newline", "--progress", "--progress-template", "download:PROGRESS %(progress._percent_str)s|%(progress._speed_str)s|%(progress._eta_str)s", "--print", "after_move:FILE %(filepath)s", "-P", Paths.absolutePath(downloadDir), "-o", "%(title).150B [%(id)s].%(ext)s", "--", option.target]
        });
        jobs = [job, ...jobs];
        job.running = true;
        Toaster.toast("Download started", job.title, "download");
    }

    function cancel(job: var): void {
        if (!job?.running)
            return;
        job.cancelled = true;
        job.signal(15);
    }

    Timer {
        id: fetchTimer

        interval: 400
        onTriggered: root.fetch()
    }

    function fetch(): void {
        error = "";
        loading = true;
        fetchProc.exec(["yt-dlp", ...commonArgs(), "-J", "--flat-playlist", "--no-playlist", "--", url]);
    }

    Process {
        id: entryProc

        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.trim())
                    return;
                try {
                    root.entryInfo = JSON.parse(text);
                } catch (e) {
                    root.entryError = "Couldn't read what yt-dlp found";
                }
                // If it's already exited, which would have been waiting for this
                if (!root.entryLoading && root.entryInfo && root.openEntry >= 0 && !root.childRows[root.openEntry])
                    root.keepEntryRows();
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const err = text.split("\n").filter(l => l.startsWith("ERROR:")).pop();
                if (err)
                    root.entryError = err.replace(/^ERROR:\s*(\[[^\]]*\]\s*)?/, "");
            }
        }
        onExited: code => {
            // Like the link itself, tried without the cookies if it fails with them (the playlist
            // may have worked with them, a YouTube channel's does, but its videos don't)
            if (code !== 0 && !root.withoutCookies && root.cookies.trim() && root.openEntry >= 0) {
                root.withoutCookies = true;
                root.fetchEntry();
                return;
            }

            root.entryLoading = false;
            if (code !== 0 && !root.entryError)
                root.entryError = `yt-dlp failed (exit code ${code})`;

            if (root.openEntry < 0)
                return;
            if (root.entryError)
                root.statusRow = {
                    kind: "status",
                    child: true,
                    owner: root.openEntry,
                    icon: "error",
                    label: "Couldn't get the formats",
                    detail: root.entryError,
                    thumbnail: root.statusRow?.thumbnail ?? ""
                };
            else if (root.entryInfo)
                root.keepEntryRows();
        }
    }

    Process {
        id: fetchProc

        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.trim())
                    return;
                try {
                    root.info = JSON.parse(text);
                } catch (e) {
                    root.error = "Couldn't read what yt-dlp found";
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const err = text.split("\n").filter(l => l.startsWith("ERROR:")).pop();
                if (err)
                    root.error = err.replace(/^ERROR:\s*(\[[^\]]*\]\s*)?/, "");
            }
        }
        onExited: code => {
            if (code !== 0 && !root.withoutCookies && root.cookies.trim()) {
                root.withoutCookies = true;
                root.fetch();
                return;
            }

            root.loading = false;
            if (code !== 0 && !root.error)
                root.error = `yt-dlp failed (exit code ${code})`;
        }
    }

    Component {
        id: jobComp

        Process {
            id: job

            property string title
            property string label
            property real progress
            property string speed
            property string eta
            property string file
            property string error
            property bool cancelled

            stdout: SplitParser {
                onRead: line => {
                    if (line.startsWith("PROGRESS ")) {
                        const [percent, speed, eta] = line.slice(9).split("|").map(s => s.trim());
                        job.progress = (parseFloat(percent) || 0) / 100;
                        job.speed = speed === "Unknown B/s" || speed === "NA" ? "" : speed;
                        job.eta = eta === "Unknown" || eta === "NA" ? "" : eta;
                    } else if (line.startsWith("FILE ")) {
                        job.file = line.slice(5).trim();
                    }
                }
            }
            stderr: SplitParser {
                onRead: line => {
                    if (line.startsWith("ERROR:"))
                        job.error = line.replace(/^ERROR:\s*(\[[^\]]*\]\s*)?/, "");
                }
            }
            onExited: code => {
                if (code === 0) {
                    root.notifyProc.createObject(root, {
                        title: job.title,
                        file: job.file
                    });
                } else if (job.cancelled) {
                    Toaster.toast("Download cancelled", job.title, "cancel");
                } else {
                    Toaster.toast("Download failed", job.error || job.title, "error");
                }

                root.jobs = root.jobs.filter(j => j !== job);
                job.destroy();
            }
        }
    }

    // A notification for a finished download, with what to do with it
    property Component notifyProc: Component {
        Process {
            id: notify

            required property string title
            required property string file

            running: true
            command: ["notify-send", "-a", "Downloads", "-i", "folder-download", "-A", "open=Open", "-A", "folder=Show in folder", "Download finished", file ? file.split("/").pop() : title]
            stdout: StdioCollector {
                onStreamFinished: {
                    const action = text.trim();
                    const file = notify.file;
                    if (action === "open" && file)
                        Quickshell.execDetached(["xdg-open", file]);
                    else if (action === "folder")
                        Quickshell.execDetached(file ? ["dbus-send", "--session", "--dest=org.freedesktop.FileManager1", "--type=method_call", "/org/freedesktop/FileManager1", "org.freedesktop.FileManager1.ShowItems", `array:string:file://${file}`, "string:"] : ["xdg-open", Paths.absolutePath(root.downloadDir)]);
                }
            }
            onExited: destroy()
        }
    }
}
