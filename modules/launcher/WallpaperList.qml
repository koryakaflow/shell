pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config
import qs.components.controls
import qs.services
import qs.modules.launcher.items

// The wallpapers in a loop, the one in the middle previewed. The row is moved by its own position
// only (`strip.pos`, in places: 2.5 is halfway between two, and past the last it goes on from the
// first), the way glass-shell's carousel moved: a flick goes a number of wallpapers by its speed,
// easing out; the wheel and the keys step one at a time on a spring. A PathView's own flicking and
// snapping pulled it about as well.
Item {
    id: root

    required property SearchBar search
    required property var screenState
    required property var panels
    required property var content

    readonly property int itemWidth: Tokens.sizes.launcher.wallpaperWidth * 0.8 + Tokens.padding.medium * 2

    readonly property int numItems: {
        const screen = (QsWindow.window as QsWindow)?.screen;
        if (!screen)
            return 0;

        // Screen width - 4x outer rounding - 2x max side thickness (cause centered)
        const barMargins = Math.max(Config.border.thickness, panels.bar.implicitWidth);
        let outerMargins = 0;
        if (panels.popouts.hasCurrent && panels.popouts.currentCenter + panels.popouts.nonAnimHeight / 2 > screen.height - content.implicitHeight - Config.border.thickness * 2)
            outerMargins = panels.popouts.nonAnimWidth;
        if ((screenState.utilities || screenState.sidebar) && panels.utilities.implicitWidth > outerMargins)
            outerMargins = panels.utilities.implicitWidth;
        const maxWidth = screen.width - Config.border.rounding * 4 - (barMargins + outerMargins) * 2;

        if (maxWidth <= 0)
            return 0;

        const maxItemsOnScreen = Math.floor(maxWidth / itemWidth);
        const visible = Math.min(maxItemsOnScreen, Config.launcher.maxWallpapers, wallpapers.length);

        if (visible === 2)
            return 1;
        if (visible > 1 && visible % 2 === 0)
            return visible - 1;
        return visible;
    }

    readonly property string query: search.text.split(" ").slice(1).join(" ")
    readonly property var wallpapers: Wallpapers.query(query)

    // What the launcher uses of a list
    readonly property int count: wallpapers.length
    readonly property int currentIndex: strip.index
    property Item currentItem

    function incrementCurrentIndex(): void {
        strip.step(1);
    }

    function decrementCurrentIndex(): void {
        strip.step(-1);
    }

    function wrap(k: int): int {
        return count > 0 ? ((k % count) + count) % count : -1;
    }

    // The slot showing place k, if one does
    function slotAt(k: int): Loader {
        for (let i = 0; i < slots.count; i++) {
            const slot = slots.itemAt(i) as Loader;
            if (slot?.place === k)
                return slot;
        }
        return null;
    }

    function updateCurrentItem(): void {
        currentItem = slotAt(Math.round(strip.pos))?.item ?? null;
    }

    onWallpapersChanged: {
        strip.jumpTo(query ? 0 : Math.max(0, wallpapers.findIndex(w => w.path === Wallpapers.actualCurrent)));
        Qt.callLater(updateCurrentItem);
    }
    onCurrentIndexChanged: updateCurrentItem()
    readonly property int currentPlace: Math.round(strip.pos)
    onCurrentPlaceChanged: updateCurrentItem()
    onCurrentItemChanged: {
        if (currentItem)
            Wallpapers.preview((currentItem as WallpaperItem).modelData.path);
    }

    Component.onCompleted: strip.jumpTo(Math.max(0, wallpapers.findIndex(w => w.path === Wallpapers.actualCurrent)))
    Component.onDestruction: Wallpapers.stopPreview()

    implicitWidth: Math.min(numItems, count) * itemWidth
    clip: true

    QtObject {
        id: strip

        readonly property real pitch: root.itemWidth
        readonly property int count: root.count

        property real pos: 0
        // The wallpaper in the middle (the one previewed)
        readonly property int index: root.wrap(Math.round(pos))

        // "" still, "fling" easing out to a place, "spring" to `to`
        property string mode: ""
        readonly property bool moving: mode !== ""
        // Thrown (a flick): a press catches it. Going to a place (a click, the wheel, a key) it
        // isn't: another click goes on from there
        property bool flung: false
        // Wallpapers a second
        property real velocity: 0
        property real to: 0

        // The fling: from, by, over (s), with the easing 1 - (1 - t)^n
        property real from: 0
        property real distance: 0
        property real duration: 1
        property real n: 3
        property real time: 0

        // The place a click at x picks. Going to one, by where it's going, so clicks in a row
        // beside the middle go one more each time
        function placeAt(x: real): int {
            const base = mode === "spring" && !flung ? to : pos;
            return Math.round(base + (x - root.width / 2) / pitch);
        }

        function dragBy(dx: real): void {
            pos -= dx / pitch;
        }

        function stop(): void {
            flung = false;
            mode = "";
            velocity = 0;
            frames.stop();
        }

        function jumpTo(i: int): void {
            stop();
            pos = i;
        }

        // To place i on the spring, from wherever it is and as fast as it's going
        function springTo(i: int): void {
            if (count === 0)
                return;
            to = i;
            flung = false;
            mode = "spring";
            frames.restart();
        }

        // One on (the wheel, a key): from the one it's going to, if it's going to one
        function step(d: int): void {
            springTo((mode === "spring" ? Math.round(to) : Math.round(pos)) + d);
        }

        // Let go after a drag, the pointer going `v` px/s: a flick, or the nearest one
        function release(v: real): void {
            const speed = Math.abs(v);
            if (speed <= 450) {
                springTo(Math.round(pos));
                return;
            }
            const vRel = (speed - 450) / pitch;
            const items = Math.max(2, Math.min(80, 2.4 + vRel * 0.45 + Math.pow(vRel * 0.12, 1.6)));
            flingTo(Math.round(pos - Math.sign(v) * items), v);
        }

        function flingTo(target: int, pointerV: real): void {
            if (count === 0)
                return;
            from = pos;
            distance = target - pos;
            // A little slower than the pointer: fewer wallpapers go by a second
            const v = Math.max(1400, Math.abs(pointerV) * 0.75) / pitch;
            n = Math.max(3, Math.min(4, 2.9 + Math.abs(target - Math.round(pos)) * 0.03));
            duration = Math.max(0.3, Math.min(2.9, n * Math.abs(distance) / v));
            time = 0;
            velocity = distance * n / duration;
            flung = true;
            mode = "fling";
            frames.restart();
        }

        property FrameAnimation frames: FrameAnimation {
            onTriggered: {
                const dt = Math.min(frameTime, 1 / 30);
                if (strip.mode === "fling") {
                    strip.time += dt;
                    const t = Math.min(1, strip.time / strip.duration);
                    const x = strip.from + strip.distance * (1 - Math.pow(1 - t, strip.n));
                    strip.velocity = strip.distance * strip.n * Math.pow(1 - t, strip.n - 1) / strip.duration;
                    strip.pos = x;
                    if (t >= 1)
                        strip.stop();
                    return;
                }
                // The spring: stiffness 500, critically damped, in small steps
                const k = 500;
                const c = 2 * Math.sqrt(k);
                const steps = Math.max(1, Math.ceil(dt * 480));
                const h = dt / steps;
                let x = strip.pos;
                let v = strip.velocity;
                for (let i = 0; i < steps; i++) {
                    v += (-k * (x - strip.to) - c * v) * h;
                    x += v * h;
                }
                if (Math.abs(x - strip.to) * strip.pitch < 0.5 && Math.abs(v) * strip.pitch < 5) {
                    strip.pos = strip.to;
                    strip.stop();
                    return;
                }
                strip.velocity = v;
                strip.pos = x;
            }
        }
    }

    // A few more places than are shown, each slot taking the place (and its wallpaper) that comes
    // into the row as another leaves it on the other side, where it's faded out
    Item {
        x: root.width / 2 - strip.pos * strip.pitch - root.itemWidth / 2
        height: parent.height

        Repeater {
            id: slots

            model: root.count > 0 ? root.numItems + 2 : 0

            Loader {
                id: slot

                required property int index
                readonly property int first: Math.round(strip.pos) - Math.floor(slots.count / 2)
                // The place in the window this slot has: the one that's `index` modulo the slots
                readonly property int place: first + (((index - first) % slots.count) + slots.count) % slots.count
                readonly property var wallpaper: root.wallpapers[root.wrap(place)] ?? null
                // From the middle, in places
                readonly property real away: Math.abs(place - strip.pos)
                readonly property real half: (root.numItems - 1) / 2

                x: place * strip.pitch + (strip.pitch - width) / 2
                anchors.verticalCenter: parent.verticalCenter
                z: 1 - Math.min(1, away)
                active: wallpaper !== null

                onLoaded: {
                    if (place === root.currentPlace)
                        root.updateCurrentItem();
                }
                onPlaceChanged: {
                    if (place === root.currentPlace)
                        Qt.callLater(root.updateCurrentItem);
                }

                sourceComponent: WallpaperItem {
                    modelData: slot.wallpaper
                    screenState: root.screenState
                    isCurrent: slot.place === root.currentPlace
                    hovered: mouse.hoveredPlace === slot.place
                    away: slot.away
                    // Out over the last half of the way past the outermost place
                    edge: Math.max(0, Math.min(1, (slot.half + 0.5 - slot.away) * 2))
                }
            }
        }
    }

    // How fast a drag was going when let go, in px/s: a line fitted through its last 100 ms
    // ([{ t, x }]); none if it stood still for 40 ms before
    function velocityOf(samples: var): real {
        const now = samples.length ? samples[samples.length - 1].t : 0;
        const recent = samples.filter(s => now - s.t <= 100);
        if (recent.length < 2 || Date.now() - now > 40)
            return 0;
        const mt = recent.reduce((a, s) => a + s.t, 0) / recent.length;
        const mx = recent.reduce((a, s) => a + s.x, 0) / recent.length;
        let num = 0, den = 0;
        for (const s of recent) {
            num += (s.t - mt) * (s.x - mx);
            den += (s.t - mt) * (s.t - mt);
        }
        return den > 0 ? num / den * 1000 : 0;
    }

    // A drag moves the row with the pointer; let go, it flicks or settles. A press catches a
    // thrown row. A click picks the one under the pointer; on the one in the middle, it's set
    MouseArea {
        id: mouse

        property real lastX
        property real total
        property bool dragging
        property bool caught
        property var samples: []
        property Item pressedItem
        readonly property real hoveredPlace: containsMouse && !dragging && !strip.flung ? strip.placeAt(mouseX) : NaN

        function itemAt(k: int): Item {
            return root.slotAt(k)?.item ?? null;
        }

        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor

        onPressed: event => {
            caught = strip.flung;
            if (caught)
                strip.stop();
            lastX = event.x;
            total = 0;
            dragging = false;
            samples = [
                {
                    t: Date.now(),
                    x: event.x
                }
            ];
            const item = caught ? null : itemAt(strip.placeAt(event.x));
            if (item) {
                const p = mapToItem(item, event.x, event.y);
                (item as WallpaperItem).press(p.x, p.y);
            }
            pressedItem = item;
        }
        onPositionChanged: event => {
            if (!pressed)
                return;
            const dx = event.x - lastX;
            lastX = event.x;
            total += dx;
            samples.push({
                t: Date.now(),
                x: event.x
            });
            if (samples.length > 32)
                samples.shift();
            if (!dragging && Math.abs(total) > 6) {
                dragging = true;
                strip.stop();
                (pressedItem as WallpaperItem)?.release();
                pressedItem = null;
            }
            if (dragging)
                strip.dragBy(dx);
        }
        onReleased: event => {
            (pressedItem as WallpaperItem)?.release();
            pressedItem = null;
            if (dragging) {
                strip.release(root.velocityOf(samples));
            } else if (caught) {
                strip.springTo(Math.round(strip.pos));
            } else {
                const k = strip.placeAt(event.x);
                if (k === Math.round(strip.pos) && !strip.moving) {
                    const path = root.wallpapers[root.wrap(k)].path;
                    if (Colours.scheme === "dynamic" && path !== Wallpapers.actualCurrent)
                        Wallpapers.previewColourLock = true;
                    Wallpapers.setWallpaper(path);
                    root.screenState.launcher = false;
                } else {
                    strip.springTo(k);
                }
            }
            dragging = false;
        }
        onCanceled: {
            (pressedItem as WallpaperItem)?.release();
            pressedItem = null;
            if (dragging)
                strip.springTo(Math.round(strip.pos));
            dragging = false;
        }
    }

    // The wheel: a notch a wallpaper. A touchpad (told apart by the scroll phase: a mouse comes
    // as one too) is a drag: the row goes with the fingers, and flicks or settles when they're lifted
    WheelHandler {
        property bool swiping
        property real swept
        property var samples: []

        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad

        onWheel: event => {
            if (event.phase === Qt.NoScrollPhase) {
                const d = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                if (d !== 0)
                    strip.step(d > 0 ? -1 : 1);
                return;
            }
            // Qt's own glide after the fingers are lifted: the flick is ours
            if (event.phase === Qt.ScrollMomentum)
                return;
            const dx = event.pixelDelta.x !== 0 ? event.pixelDelta.x : event.pixelDelta.y;
            if (!swiping) {
                swiping = true;
                strip.stop();
                swept = 0;
                samples = [
                    {
                        t: Date.now(),
                        x: 0
                    }
                ];
            }
            if (dx !== 0) {
                swept += dx;
                samples.push({
                    t: Date.now(),
                    x: swept
                });
                if (samples.length > 32)
                    samples.shift();
                strip.dragBy(dx);
            }
            if (event.phase === Qt.ScrollEnd) {
                swiping = false;
                strip.release(root.velocityOf(samples));
            }
        }
    }
}
