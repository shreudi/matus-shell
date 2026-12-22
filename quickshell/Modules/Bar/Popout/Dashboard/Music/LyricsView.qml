pragma ComponentBehavior: Bound

import "LyricsLayout.js" as LyricsModel
import QtQuick
import qs.Core
import qs.Services
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual

// Synced lyrics transcript with spring follow scroll and GLSL karaoke sweep
Item {
    id: root

    property real leadFontSize: Math.max(Theming.fontSizeLarger, Math.min(Theming.fontSizeHuge, Math.round(20 * Theming.fontMultiplier)))
    property string textAlignment: "center"
    property bool invertColors: false
    property bool desktopPalette: false
    property bool edgeFadeEnabled: true
    property bool showEmptyStates: true
    property bool interactive: true
    property bool animationsEnabled: true
    property real now: 0
    property int pushedItem: -1
    property bool animateFollow: false
    property int springCentre: -1
    property var heightCache: ({})
    property int centreItem: -1
    property real centreTime: -Infinity

    readonly property bool synced: MatusLyricsService.synced
    readonly property bool following: MatusLyricsService.following
    readonly property bool hasContent: MatusLyricsService.lines.length > 0
    readonly property real lineHeight: Math.ceil(leadFontSize * 1.25) + Theming.spacingSm
    readonly property real endPadding: synced ? Math.max(0, transcript.height / 2 - lineHeight / 2) : Theming.spacingSm
    readonly property var items: synced ? LyricsModel.buildItems(MatusLyricsService.lines, LyricsModel.metrics.breakGap) : LyricsModel.plainItems(MatusLyricsService.plainLines)
    readonly property int trackedCentre: synced ? LyricsModel.centreItem(items, MatusLyricsService.sampleTime, MatusLyricsService.followIndex) : -1
    readonly property bool needsClock: {
        const item = items[centreItem]
        if (!item)
            return false
        if (item.kind === "break")
            return true
        return root.synced
    }

    readonly property var _palette: Theming.rolePalette(root.invertColors)
    readonly property color _textOnSurface: _palette.surfaceOn
    readonly property color _primaryColor: _palette.primary
    readonly property color _inverseColor: _palette.inverseSurface
    readonly property color _activeWordColor: root.desktopPalette ? _inverseColor : _primaryColor
    readonly property color _unsungWordColor: root.desktopPalette ? _primaryColor : Theming.withAlpha(_textOnSurface, 0.45)
    readonly property color _inactiveLineColor: root.desktopPalette ? _primaryColor : _textOnSurface
    readonly property color _shadowColor: _palette.shadow
    readonly property string _normalizedAlignment: {
        const a = (textAlignment || "").toLowerCase()
        if (a === "left")
            return "left"
        if (a === "right")
            return "right"
        return "center"
    }

    function browse() {
        MatusLyricsService.following = false
        scrollSpring.snapTo(transcript.contentY)
        settleRows()
    }

    function resume() {
        MatusLyricsService.following = true
        requestFollow(true)
    }

    function requestFollow(animate) {
        animateFollow = animate && (followTimer.running ? animateFollow : true)
        followTimer.restart()
    }

    function settleRows() {
        for (const row of transcript.contentItem.children) {
            if (row.settle)
                row.settle()
        }
    }

    // The view snaps to the new centre and every row is pushed back by the same distance, so the
    // rows can catch up one after another: the new line leads and the others follow outwards.
    function followCurrent() {
        const animate = animateFollow && animationsEnabled && pushedItem >= 0
        animateFollow = false
        if (!hasContent || !synced || !following || transcript.count === 0)
            return
        const centre = Math.max(0, centreItem)
        const jump = Math.abs(centre - pushedItem) > 1
        pushedItem = centre
        if (scrollSpring.running)
            return
        transcript.cancelFlick()
        transcript.forceLayout()
        // Decide far-vs-near by index distance before measuring: centreOffset loops
        // anchor->centre through cachedHeight, which re-probes every uncached row.
        // A far seek must take positionViewAtIndex without that O(distance) pass.
        // The cache stays warm across follows (invalidated only on width/items/
        // line-height change below), so near offsets only measure the few rows
        // between the anchor and the centre.
        const anchor = findAnchor()
        const anchorIndex = anchor ? anchor.index : pushedItem
        const visibleRows = Math.max(1, Math.ceil(transcript.height / Math.max(1, lineHeight)))
        // An animated far seek keeps its spring when every row in between is
        // already cached (measuring them costs no probes); otherwise it snaps.
        const far = Math.abs(centre - anchorIndex) > visibleRows && !(animate && cacheCovers(anchorIndex, centre))
        if (far) {
            settleRows()
            transcript.positionViewAtIndex(centre, ListView.Center)
            scrollSpring.snapTo(transcript.contentY)
            springCentre = centre
            return
        }
        const target = Math.round(centreOffset(centre, anchor))
        const delta = target - transcript.contentY
        if (delta === 0)
            return
        if (!animate && Math.abs(delta) > transcript.height) {
            settleRows()
            transcript.positionViewAtIndex(centre, ListView.Center)
            return
        }
        if (animate && Math.abs(delta) > transcript.height) {
            // Reached only when measuring was cheap (near, or every row cached),
            // so the spring keeps its long-scroll motion to the known target.
            settleRows()
            scrollSpring.snapTo(transcript.contentY)
            springCentre = centre
            scrollSpring.retarget(target)
            return
        }
        transcript.contentY = target
        if (!animate) {
            settleRows()
            return
        }
        transcript.forceLayout()
        for (const row of transcript.contentItem.children) {
            if (!row.push || row.index < 0)
                continue
            const lag = Math.abs(centre - row.index)
            row.push(delta, jump ? 0 : Math.min(lag, LyricsModel.metrics.trackMaxPush) * row.moveDuration * LyricsModel.metrics.trackPushShare)
        }
    }

    // The same sum a row makes of its height, so a line without a row is placed exactly.
    function itemHeight(index) {
        const item = items[index]
        if (!item)
            return 0
        const layouts = item.kind === "line" ? LyricsModel.partLayouts(item.group.parts, transcript.width, boldMetrics, backgroundMetrics, Theming.spacingXs) : []
        return LyricsModel.rowHeight(item, layouts, Theming.iconSize, Theming.spacingSm, Theming.spacingXs)
    }

    // The row in the middle of the view, which is always laid out for real.
    function findAnchor() {
        let anchor = transcript.itemAtIndex(transcript.indexAt(transcript.width / 2, transcript.contentY + transcript.height / 2))
        if (!anchor)
            anchor = transcript.itemAtIndex(Math.max(0, centreItem))
        return anchor
    }

    // Counted from the anchor row: cached heights between anchor and centre.
    function centreOffset(centre, anchor) {
        if (!anchor)
            anchor = findAnchor()
        if (!anchor)
            return transcript.contentY
        let y = anchor.y
        if (centre > anchor.index) {
            for (let i = anchor.index; i < centre; i++)
                y += cachedHeight(i) + transcript.spacing
        } else {
            for (let i = centre; i < anchor.index; i++)
                y -= cachedHeight(i) + transcript.spacing
        }
        return y + cachedHeight(centre) / 2 - transcript.height / 2
    }

    function cacheCovers(from, to) {
        for (let i = Math.min(from, to); i <= Math.max(from, to); i++) {
            if (!(i in heightCache))
                return false
        }
        return true
    }

    function cachedHeight(index) {
        if (!(index in heightCache))
            heightCache[index] = itemHeight(index)
        return heightCache[index]
    }

    function scrollBy(amount) {
        browse()
        transcript.cancelFlick()
        transcript.contentY = Math.max(transcript.originY, Math.min(transcript.maximumContentY, transcript.contentY + amount))
    }

    Accessible.role: Accessible.Pane
    Accessible.name: "Media player lyrics"

    // A position correction or a floored resume can set the clock back a second just after the view
    // moved on, which would scroll back to the previous row and forward again a moment later.
    onTrackedCentreChanged: {
        const backstep = synced && trackedCentre >= 0 && trackedCentre === centreItem - 1
        if (backstep && MatusLyricsService.sampleTime < centreTime && centreTime - MatusLyricsService.sampleTime < LyricsModel.metrics.followBackstepSlack)
            return
        centreTime = MatusLyricsService.sampleTime
        centreItem = trackedCentre
    }
    onCentreItemChanged: requestFollow(true)
    Component.onCompleted: {
        centreItem = trackedCentre
        now = MatusLyricsService.shownTime()
    }
    onVisibleChanged: {
        if (visible)
            now = MatusLyricsService.shownTime()
    }
    onItemsChanged: {
        heightCache = {}
        springCentre = -1
        pushedItem = -1
        centreTime = -Infinity
        centreItem = trackedCentre
        requestFollow(false)
    }
    onWidthChanged: {
        heightCache = {}
        springCentre = -1
        requestFollow(false)
    }
    onLineHeightChanged: {
        heightCache = {}
        springCentre = -1
        requestFollow(false)
    }
    onHeightChanged: {
        springCentre = -1
        requestFollow(false)
    }

    Keys.onPressed: event => {
        switch (event.key) {
        case Qt.Key_Up:
            scrollBy(-Theming.fontSizeHuge * 2)
            break
        case Qt.Key_Down:
            scrollBy(Theming.fontSizeHuge * 2)
            break
        case Qt.Key_PageUp:
            scrollBy(-transcript.height)
            break
        case Qt.Key_PageDown:
            scrollBy(transcript.height)
            break
        case Qt.Key_Home:
            browse()
            transcript.cancelFlick()
            transcript.positionViewAtBeginning()
            break
        case Qt.Key_End:
            browse()
            transcript.cancelFlick()
            transcript.positionViewAtEnd()
            break
        default:
            return
        }
        event.accepted = true
    }

    Connections {
        function onSampleTimeChanged() {
            if (!clock.running)
                root.now = MatusLyricsService.sampleTime
        }

        function onTrackKeyChanged() {
            MatusLyricsService.following = true
            transcript.cancelFlick()
            transcript.positionViewAtBeginning()
            root.requestFollow(false)
        }

        target: MatusLyricsService
    }

    // A spring keeps its speed when the active line changes on the way, so the scroll bends towards
    // the new line instead of starting over.
    SpringMotion {
        id: scrollSpring

        stiffness: LyricsModel.metrics.scrollStiffness
        damping: LyricsModel.metrics.scrollDamping
        positionEpsilon: LyricsModel.metrics.scrollSettleDistance
        velocityEpsilon: LyricsModel.metrics.scrollSettleSpeed
        onValueChanged: {
            if (!running)
                return
            transcript.contentY = Math.round(value)
            // The target only depends on the centre (plus width/items/height, which
            // reset springCentre), so re-measuring per frame just re-probes rows.
            const centre = Math.max(0, root.centreItem)
            if (centre === root.springCentre)
                return
            root.springCentre = centre
            retarget(root.centreOffset(centre))
        }
    }

    Timer {
        id: followTimer

        interval: 0
        onTriggered: root.followCurrent()
    }

    FrameAnimation {
        id: clock

        running: root.visible && root.synced && MatusLyricsService.playing && root.needsClock
        onTriggered: root.now = MatusLyricsService.shownTime()
        onRunningChanged: root.now = MatusLyricsService.shownTime()
    }

    // Probes for measuring rows with the EXACT font and variable axes that draw them.
    LyricsLineMeasure {
        id: boldMetrics

        size: root.leadFontSize
        weight: MatusText.Weight.Bold
    }

    LyricsLineMeasure {
        id: backgroundMetrics

        size: Math.round(root.leadFontSize * 0.72)
        weight: MatusText.Weight.Medium
        italic: true
    }

    ListView {
        id: transcript

        anchors.fill: parent
        clip: true
        interactive: root.interactive
        reuseItems: true
        cacheBuffer: Math.max(0, Math.round(height / 2))
        spacing: Theming.spacingSm
        model: root.items
        boundsBehavior: Flickable.StopAtBounds
        layer.enabled: root.edgeFadeEnabled && root.visible && root.synced && root.hasContent && width > 0 && height > 0 && transcript.contentHeight > transcript.height
        layer.effect: MatusFadeEffect {
            view: transcript
            fadeAmount: 0.16
        }
        onCountChanged: root.requestFollow(false)
        onDragStarted: root.browse()
        onFlickStarted: root.browse()
        header: Item {
            width: transcript.width
            height: root.endPadding
        }
        footer: Item {
            width: transcript.width
            height: Math.max(root.endPadding, credit.implicitHeight + Theming.spacingMd * 2)

            MatusText {
                id: credit

                anchors.top: parent.top
                anchors.topMargin: Theming.spacingMd
                x: {
                    if (root._normalizedAlignment === "left")
                        return 0
                    if (root._normalizedAlignment === "right")
                        return Math.max(0, parent.width - width)
                    return Math.round((parent.width - width) / 2)
                }
                width: Math.min(implicitWidth, parent.width)
                text: MatusLyricsService.attributionName
                color: Theming.withAlpha(root._textOnSurface, Theming.opacityHint)
                size: Theming.fontSizeSmall
                elide: Text.ElideRight
            }

            MouseArea {
                anchors.fill: credit
                anchors.margins: -Theming.spacingXs
                cursorShape: Qt.PointingHandCursor
                visible: MatusLyricsService.attributionUrl !== ""
                onClicked: Qt.openUrlExternally(MatusLyricsService.attributionUrl)
            }
        }

        delegate: LyricsLine {
            id: line

            required property var modelData

            readonly property bool live: Math.abs(index - root.centreItem) <= 1

            width: transcript.width
            item: modelData
            controller: MatusLyricsService
            clock: {
                if (!root.synced)
                    return -1
                if (line.live)
                    return root.now
                return line.index < root.centreItem ? Infinity : -1
            }
            promoted: root.synced && index === root.centreItem
            centreItem: root.centreItem
            synced: root.synced
            following: root.following
            playing: MatusLyricsService.playing
            sweep: true
            animationsEnabled: root.animationsEnabled
            desktopPalette: root.desktopPalette
            leadFontSize: root.leadFontSize
            leadMetrics: boldMetrics
            backgroundMetrics: backgroundMetrics
            breakSize: Theming.iconSize
            textAlignment: root._normalizedAlignment
            activeWordColor: root._activeWordColor
            unsungWordColor: root._unsungWordColor
            inactiveLineColor: root._inactiveLineColor
            textOnSurface: root._textOnSurface
            shadowBaseColor: root._shadowColor
            onActivated: {
                root.resume()
                if (line.item.kind === "break")
                    MatusLyricsService.seekToTime(line.item.t)
                else
                    MatusLyricsService.seekToLine(line.item.line)
            }
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            blocking: false
            onWheel: root.browse()
        }

        MatusTrackpadWheel {
            flickable: transcript
        }
    }

    // Unsynced lyrics header hint
    MatusText {
        anchors.top: parent.top
        anchors.topMargin: Theming.spacingMd
        x: {
            if (root._normalizedAlignment === "left")
                return 0
            if (root._normalizedAlignment === "right")
                return Math.max(0, parent.width - width)
            return Math.round((parent.width - width) / 2)
        }
        text: "Lyrics have no timestamps"
        color: Theming.withAlpha(root._textOnSurface, Theming.opacitySecondary)
        size: Theming.fontSizeSmall
        visible: root.hasContent && !root.synced
    }

    // Loading indicator while the daemon races providers — restored exactly as before
    Column {
        anchors.centerIn: parent
        spacing: Theming.spacingMd
        visible: MatusLyricsService.loading && !root.hasContent
        bottomPadding: Theming.spacingLg

        MaterialLoadingIndicator {
            anchors.horizontalCenter: parent.horizontalCenter
            implicitSize: 120
            loading: MatusLyricsService.loading
        }

        MatusText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Loading Lyrics..."
            color: Theming.withAlpha(root._textOnSurface, Theming.opacityHint)
            size: Theming.fontSizeLarge
        }
    }

    MatusText {
        anchors.centerIn: parent
        text: "Nothing playing"
        color: Theming.withAlpha(root._textOnSurface, Theming.opacityHint)
        size: Theming.fontSizeLarge
        horizontalAlignment: Text.AlignHCenter
        visible: root.showEmptyStates && !MatusLyricsService.hasPlayer
    }

    MatusText {
        anchors.centerIn: parent
        text: "No lyrics found :("
        color: Theming.withAlpha(root._textOnSurface, Theming.opacityHint)
        size: Theming.fontSizeLarge
        horizontalAlignment: Text.AlignHCenter
        visible: root.showEmptyStates && MatusLyricsService.hasPlayer && MatusLyricsService.state === "none"
    }

    MatusText {
        anchors.centerIn: parent
        text: "Instrumental track"
        color: Theming.withAlpha(root._textOnSurface, Theming.opacityHint)
        size: Theming.fontSizeLarge
        horizontalAlignment: Text.AlignHCenter
        visible: root.showEmptyStates && MatusLyricsService.state === "instrumental"
    }

    // Shown after the user scrolls away from the playing line — restored exactly as before
    MatusButton {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theming.spacingMd
        visible: root.synced && root.hasContent && !root.following
        iconName: "keyboard_arrow_right"
        text: "Follow playback"
        textAlignment: Qt.AlignHCenter
        onClicked: root.resume()
    }

    // Spring driving long scroll jumps (semi-implicit Euler with adaptive substeps)
    component SpringMotion: QtObject {
        id: spring

        property bool enabled: true
        property real stiffness: 100
        property real damping: 16
        property real mass: 1
        property real positionEpsilon: 0.01
        property real velocityEpsilon: 0.01
        property real maximumFrameTime: 1 / 30
        property real integrationStep: 1 / 240

        property real value: 0
        property real target: 0
        property real velocity: 0
        property bool engaged: false

        readonly property bool running: engaged
        property FrameAnimation driver: FrameAnimation {
            running: spring.enabled && spring.engaged
            onTriggered: spring.advance(frameTime)
        }

        function isSettled() {
            return Math.abs(target - value) <= positionEpsilon && Math.abs(velocity) <= velocityEpsilon
        }

        function snapTo(v) {
            target = v
            value = v
            velocity = 0
            engaged = false
        }

        function retarget(v) {
            if (!enabled) {
                snapTo(v)
                return
            }
            if (target === v && !engaged)
                return
            target = v
            if (!isSettled())
                engaged = true
        }

        function advance(rawFrameTime) {
            if (!enabled || !engaged)
                return
            const frameTime = Math.min(Math.max(rawFrameTime, 0), maximumFrameTime)
            if (frameTime <= 0)
                return
            const inverseMass = 1 / Math.max(0.001, mass)
            const stableStep = 1 / Math.max(1, damping * inverseMass, Math.sqrt(stiffness * inverseMass))
            const steps = Math.max(1, Math.ceil(frameTime / Math.min(integrationStep, stableStep)))
            const step = frameTime / steps
            let nextValue = value
            let nextVelocity = velocity

            for (let i = 0; i < steps; i++) {
                nextVelocity += (stiffness * (target - nextValue) - damping * nextVelocity) * inverseMass * step
                nextValue += nextVelocity * step
            }

            if (Math.abs(target - nextValue) <= positionEpsilon && Math.abs(nextVelocity) <= velocityEpsilon) {
                velocity = 0
                value = target
                engaged = false
                return
            }

            velocity = nextVelocity
            value = nextValue
        }
    }
}
