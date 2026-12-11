import QtQuick
import Caelestia.Config

// Wheel and touchpad scrolling for a vertical Flickable, in place of Qt's, which gave each wheel
// notch a fresh flick: turned the other way mid-way, it stopped dead and set off again.
//
// A notch moves where it's going (`target`) and it goes there on a critically damped spring that
// keeps its speed when retargeted, so notches add up and back and forth is smooth. A touchpad
// moves it with the fingers and lets it glide on when they're lifted.
//
// With overscroll on (appearance.overscroll), it doesn't slow to a stop at an end: it runs into
// it as fast as it was going, on past it a way (as far as the speed takes it) and springs back,
// and the fingers pull it past one on a rubber band. Off, it stops at the ends, a drag too.
//
// Declared in the Flickable it scrolls: StyledFlickable and StyledListView have one.
WheelHandler {
    id: root

    required property Flickable flickable
    // Pixels a notch
    property real wheelStep: 100
    // The spring: stiffness (mass 1), critically damped
    property real stiffness: 400
    // The softer one back from past an end, and how much of the speed it takes past it
    property real bounceStiffness: 180
    property real bounceKeep: 0.6
    property real maxBounceSpeed: 2500

    readonly property bool overscroll: GlobalConfig.appearance.overscroll

    readonly property real minY: flickable.originY - flickable.topMargin
    readonly property real maxY: Math.max(minY, flickable.originY + flickable.contentHeight + flickable.bottomMargin - flickable.height)
    readonly property bool scrollable: maxY - minY > 0.5

    // "" still, "spring" to target, "bounce" back to an end from past it, "glide" coasting on
    // after a touchpad swipe
    property string mode: ""
    property real target
    property real velocity
    // What it last put in contentY: something else moving it takes over
    property real lastSet: NaN

    property bool swiping
    property var samples: []

    function begin(): void {
        if (flickable.flicking || flickable.dragging)
            flickable.cancelFlick();
        if (mode === "" && !swiping)
            flickable.movementStarted();
    }

    function finish(): void {
        mode = "";
        velocity = 0;
        frames.stop();
        if (!swiping)
            flickable.movementEnded();
    }

    function put(y: real): void {
        lastSet = y;
        flickable.contentY = y;
    }

    function springTo(y: real): void {
        target = y;
        mode = "spring";
        lastSet = flickable.contentY;
        frames.start();
    }

    // Past an end: back to it on the softer spring, with some of the speed it got there with
    function bounceBack(bound: real): void {
        const v = velocity * bounceKeep;
        velocity = Math.max(-maxBounceSpeed, Math.min(maxBounceSpeed, v));
        target = bound;
        mode = "bounce";
        lastSet = flickable.contentY;
        frames.start();
    }

    function clamp(y: real): real {
        return Math.max(minY, Math.min(maxY, y));
    }

    // How fast a swipe was going when the fingers were lifted, in px/s of content: a line fitted
    // through its last 100 ms ([{ t, y }])
    function velocityOf(list: var): real {
        const now = list.length ? list[list.length - 1].t : 0;
        const recent = list.filter(s => now - s.t <= 100);
        if (recent.length < 2 || Date.now() - now > 40)
            return 0;
        const mt = recent.reduce((a, s) => a + s.t, 0) / recent.length;
        const my = recent.reduce((a, s) => a + s.y, 0) / recent.length;
        let num = 0, den = 0;
        for (const s of recent) {
            num += (s.t - mt) * (s.y - my);
            den += (s.t - mt) * (s.t - mt);
        }
        return den > 0 ? num / den * 1000 : 0;
    }

    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    enabled: flickable.interactive

    onWheel: event => {
        // Nothing to scroll this way: left to whatever is under it (or Qt, sideways)
        if (!root.scrollable || event.angleDelta.y === 0 && event.pixelDelta.y === 0) {
            event.accepted = false;
            return;
        }

        // A wheel (a mouse comes as a touchpad too, but without a scroll phase)
        if (event.phase === Qt.NoScrollPhase) {
            root.begin();
            const going = root.mode === "spring" || root.mode === "bounce";
            const from = going ? root.target : root.flickable.contentY;
            const to = from - event.angleDelta.y / 120 * root.wheelStep;
            // With overscroll, aimed up to a notch past an end, so it runs into it at speed
            // rather than slowing down to it; it turns back once it's there (see frames)
            const reach = root.overscroll ? root.wheelStep : 0;
            root.springTo(Math.max(root.minY - reach, Math.min(root.maxY + reach, to)));
            return;
        }

        // Qt's own glide after the fingers are lifted: the glide is ours
        if (event.phase === Qt.ScrollMomentum)
            return;

        // A touchpad: with the fingers
        if (!root.swiping) {
            root.begin();
            root.swiping = true;
            root.mode = "";
            root.velocity = 0;
            frames.stop();
            root.samples = [];
        }
        const dy = event.pixelDelta.y;
        if (dy !== 0) {
            const y = root.flickable.contentY;
            const past = (y < root.minY && dy > 0) || (y > root.maxY && dy < 0);
            const next = y - (past ? dy * 0.38 : dy);
            root.put(root.overscroll ? next : root.clamp(next));
            root.samples.push({
                t: Date.now(),
                y: root.flickable.contentY
            });
            if (root.samples.length > 32)
                root.samples.shift();
        }
        if (event.phase === Qt.ScrollEnd) {
            root.swiping = false;
            root.velocity = root.velocityOf(root.samples);
            const y = root.flickable.contentY;
            if (y < root.minY || y > root.maxY) {
                root.bounceBack(y < root.minY ? root.minY : root.maxY);
            } else if (Math.abs(root.velocity) > 50) {
                root.mode = "glide";
                root.lastSet = y;
                frames.start();
            } else {
                root.finish();
            }
        }
    }

    property FrameAnimation frames: FrameAnimation {
        onTriggered: {
            const f = root.flickable;
            // Moved by something else (a drag, positionViewAtIndex, its own animation): theirs now
            if (Math.abs(f.contentY - root.lastSet) > 0.5) {
                root.finish();
                return;
            }

            const dt = Math.min(frameTime, 1 / 30);
            let y = f.contentY;
            let v = root.velocity;

            if (root.mode === "glide") {
                v *= Math.exp(-2.5 * dt);
                y += v * dt;
                root.velocity = v;
                if (y < root.minY || y > root.maxY) {
                    // Over an end: back from there, as fast as it got there, or stopped at it
                    if (root.overscroll) {
                        root.put(y);
                        root.bounceBack(y < root.minY ? root.minY : root.maxY);
                    } else {
                        root.put(root.clamp(y));
                        root.finish();
                    }
                } else {
                    root.put(y);
                    if (Math.abs(v) < 10)
                        root.finish();
                }
                return;
            }

            const k = root.mode === "bounce" ? root.bounceStiffness : root.stiffness;
            const c = 2 * Math.sqrt(k);
            const steps = Math.max(1, Math.ceil(dt * 480));
            const h = dt / steps;
            for (let i = 0; i < steps; i++) {
                v += (-k * (y - root.target) - c * v) * h;
                y += v * h;
            }
            root.velocity = v;
            // Run into an end it was aimed past: it turns back from as far as the speed takes it
            if (root.mode === "spring" && (y < root.minY && root.target < root.minY || y > root.maxY && root.target > root.maxY)) {
                root.put(y);
                root.bounceBack(y < root.minY ? root.minY : root.maxY);
                return;
            }
            if (Math.abs(y - root.target) < 0.3 && Math.abs(v) < 5) {
                root.put(root.target);
                root.finish();
                return;
            }
            root.put(y);
        }
    }

    // A drag past an end too, or not (Qt's own, with its rebound)
    property Binding bounds: Binding {
        target: root.flickable
        property: "boundsBehavior"
        value: root.overscroll ? Flickable.DragAndOvershootBounds : Flickable.StopAtBounds
    }
}
