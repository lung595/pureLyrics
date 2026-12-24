import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Services.Mpris
import qs.Common
import qs.Services
import qs.Modules.Plugins
import qs.Widgets
import qs.DCommon.Widgets
import "lyrics"

// Renders a copy of DMS's lyrics view (lyrics/, from DMS 2.1.2) on the desktop. Lyrics come from the
// shared LyricsService, so the dash and this widget never fetch the same song twice.
DesktopPluginComponent {
    id: root

    // "dms" (and "DMS font", saved by older versions) means the DMS font.
    readonly property string fontFamily: {
        const f = pluginData.fontFamily ?? "";
        return f === "dms" || f === "DMS font" ? "" : f;
    }
    readonly property int activeWeight: pluginData.activeWeight ?? 800
    readonly property int restWeight: pluginData.restWeight ?? 500
    readonly property bool smoothSweep: (pluginData.smoothSweep ?? false) && !Theme.reduceMotion
    readonly property bool oneLine: pluginData.oneLine ?? false
    readonly property string romanize: pluginData.romanize ?? "replace"
    // Low power drops the effects that redraw every frame while words are sung.
    readonly property bool lowPower: (pluginData.lowPower ?? true) || Theme.reduceMotion === true
    readonly property bool shadow: !lowPower && (pluginData.shadow ?? true)
    readonly property bool glow: !lowPower && (pluginData.glow ?? false)
    readonly property bool showHeader: pluginData.showHeader ?? true
    readonly property real backgroundOpacity: (pluginData.backgroundOpacity ?? 0) / 100
    readonly property real borderOpacity: (pluginData.borderOpacity ?? 0) / 100
    readonly property bool showPlayer: pluginData.showPlayer ?? true
    readonly property real playerOpacity: (pluginData.playerOpacity ?? 100) / 100
    readonly property bool clickToSeek: pluginData.clickToSeek ?? true
    readonly property bool followNewPlayer: pluginData.followNewPlayer ?? false
    readonly property bool playerOnHover: pluginData.playerOnHover ?? true
    // A hover column can still keep its room beside the lyrics, so it never covers them.
    readonly property bool hoverRoom: pluginData.hoverRoom ?? false
    // center, left, right, follow (the text's side) in a row; columnLeft, columnRight stacked.
    readonly property string playerPosition: pluginData.playerPosition ?? "center"
    // Where the column's cover overhangs its narrow buttons: "inner" toward the lyrics, "outer" toward the widget's edge.
    readonly property string coverSide: pluginData.coverSide ?? "inner"
    readonly property real depthBlur: lowPower ? 0 : (pluginData.depthBlur ?? 40) / 100
    readonly property bool floatWords: !lowPower && (pluginData.floatWords ?? true)
    readonly property real textScale: (pluginData.textScale ?? 140) / 100
    readonly property real lineSpacing: pluginData.lineSpacing ?? 0
    readonly property real playerGap: pluginData.playerGap ?? 32
    // Other lines size, relative to the middle line; layout keeps full-size rows, so capped at 100%.
    readonly property real restScale: (pluginData.restScale ?? 80) / 100
    readonly property string textAlign: pluginData.textAlign ?? "auto"
    readonly property bool duetSides: pluginData.duetSides ?? true
    readonly property string singerName: pluginData.singerName ?? "change"
    readonly property real pyramid: (pluginData.pyramid ?? 15) / 100
    readonly property real distanceFade: (pluginData.distanceFade ?? 0) / 100
    readonly property bool showAttribution: pluginData.showAttribution ?? true
    // "feat." guests named in the title, e.g. "Song (ft. A & B)".
    readonly property string titleGuest: /[(\[](?:feat\.?|ft\.?|with)\s+([^)\]]+)[)\]]/i.exec(player?.trackTitle ?? "")?.[1]?.trim() ?? ""
    // Credited artists in order: the player's artist list, then the title's guests, without repeats.
    // Unnamed voices of the lyrics are matched to it by number (v2 → second credit), less the names the lyrics give.
    // Guests split only on "," and " & ", so "Simon and Garfunkel" stays one name.
    // shortcut: a single artist string like "A, B" stays one credit, since "Tyler, The Creator" holds a comma,
    // but such a name in the title's guest list splits in two; upgrade if a player gives guests as a list.
    readonly property var credits: {
        const listed = player?.metadata?.["xesam:artist"];
        const artists = typeof listed === "object" && listed?.length > 0 ? Array.from(listed) : [player?.trackArtist ?? ""];
        const guests = titleGuest.split(/\s*,\s*|\s+&\s+/);
        const names = [];
        for (const name of artists.concat(guests).map(entry => String(entry).trim())) {
            if (name && !names.some(known => known.toLowerCase() === name.toLowerCase()))
                names.push(name);
        }
        return names;
    }
    // Track artist plus a "feat." guest from the title when the artist field leaves it out.
    readonly property string artistLabel: {
        const artist = (player?.trackArtist ?? "").trim();
        const guest = titleGuest;
        if (!guest || artist.toLowerCase().includes(guest.toLowerCase()))
            return artist;
        return artist ? artist + " ft. " + guest : guest;
    }
    // "follow": aligned toward the screen edge the widget sits on (its window is placed at the widget).
    readonly property string resolvedAlign: {
        if (textAlign !== "follow")
            return textAlign;
        const window = QsWindow.window;
        const screenWidth = window?.screen?.width ?? 0;
        if (screenWidth <= 0)
            return "center";
        const centre = ((window.margins?.left ?? 0) + width / 2) / screenWidth;
        return centre < 0.4 ? "left" : centre > 0.6 ? "right" : "center";
    }

    implicitWidth: 600
    implicitHeight: 260
    minWidth: 200
    // One sung line between the viewport's spacingM margins: its smallest size, fontSizeXLarge at the default 140 %, is about fontSizeDisplay tall.
    minHeight: Theme.fontSizeDisplay + Theme.spacingM * 2

    readonly property var player: MprisController.activePlayer

    // Off by default: DMS keeps the current player while it plays. With followNewPlayer on, the player
    // that starts last takes the lyrics.
    // YouTube thumbnail previews in Firefox play too, so they are left out.
    // setActivePlayer moves DMS's global active player (bar, dash too) and writes lastPlayerIdentity;
    // the pin is never touched, and while the pinned player plays DMS picks it, so nothing is followed.
    readonly property bool pinnedPlaying: MprisController.pinnedIdentity !== ""
        && MprisController.availablePlayers.some(p => p.isPlaying && (p.identity || "").toLowerCase().includes(MprisController.pinnedIdentity.toLowerCase()))
    // Set one event loop after startup, so players already playing then do not grab the lyrics at random.
    property bool ready: false
    // availablePlayers is rebuilt on every join/leave and the Instantiator recreates all delegates;
    // only a player missing from this list (refreshed after the rebuild) is new and may take the lyrics.
    property var knownPlayers: []
    Connections {
        target: MprisController
        function onAvailablePlayersChanged() { Qt.callLater(() => root.knownPlayers = MprisController.availablePlayers.slice()); }
    }
    // The player a follow took over from, handed back if the new one turns out to be a hover preview.
    property var previousPlayer: null
    Instantiator {
        model: MprisController.availablePlayers
        delegate: QtObject {
            required property MprisPlayer modelData
            // Re-evaluated when xesam:url arrives late, so a preview is caught after it started playing.
            readonly property bool preview: MprisController.isFirefoxYoutubeHoverPreview(modelData)
            readonly property bool candidate: modelData.isPlaying && modelData.canControl && !preview
            function take() {
                if (root.followNewPlayer && candidate && !root.pinnedPlaying && modelData !== MprisController.activePlayer) {
                    root.previousPlayer = MprisController.activePlayer;
                    MprisController.setActivePlayer(modelData);
                }
            }
            onCandidateChanged: {
                take();
                const prev = root.previousPlayer;
                if (root.followNewPlayer && preview && modelData === MprisController.activePlayer && !root.pinnedPlaying
                        && prev && prev !== modelData && prev.isPlaying && MprisController.availablePlayers.indexOf(prev) >= 0)
                    MprisController.setActivePlayer(prev);
            }
            Component.onCompleted: if (root.ready && root.knownPlayers.indexOf(modelData) < 0) take()
        }
    }
    // Hidden when nothing plays; the overlay then drops its LyricsService subscription too.
    opacity: !!player && player.playbackState !== MprisPlaybackState.Stopped ? 1 : 0
    visible: opacity > 0
    Behavior on opacity {
        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
    }

    // The overlay reads smoothLyrics from its player and writes lyricsFocusTarget back onto it.
    // Without the smooth sweep the fill moves per word on the controller's cue timer instead of every frame.
    QtObject {
        id: prefs
        property bool smoothLyrics: root.smoothSweep
        property var lyricsFocusTarget: null
    }

    // DMS only corrects drift past 1 s, and anchors on one Position read. Players such as Feishin
    // publish Position in steps (Firefox in whole seconds), so one read can be up to 1 s behind. A read is never ahead, so
    // the freshest of the last few reads (the highest position minus wall time) is the real position.
    Timer {
        id: syncProbe
        property var offsets: []
        // Fast until the window is full, then slow: the audio clock barely drifts after that.
        interval: offsets.length < 6 ? 310 : 1700
        repeat: true
        running: !!overlay && overlay.visible && overlay.synced && overlay.playing && overlay.controller.busName !== "" && DMSService.isConnected
        onRunningChanged: offsets = []
        onTriggered: {
            const c = overlay.controller;
            const token = c.serial;
            const name = c.busName;
            const rate = c.rate;
            DMSService.dbusGetProperty("session", name, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player", "Position", response => {
                if (token !== c.serial || name !== c.busName || rate !== c.rate || !c.playing || response.error)
                    return;
                const wall = Date.now();
                const offset = Number(response.result?.value) / 1e6 - wall * rate / 1000;
                if (!Number.isFinite(offset))
                    return;
                // A seek or a stall moves the offset past one whole-second step; start over from this read.
                const kept = offsets.length && Math.abs(offset - Math.max(...offsets)) > 1.5 ? [] : offsets.slice(-11);
                kept.push(offset);
                offsets = kept;
                if (kept.length < 4)
                    return;
                const observed = Math.max(...kept) + wall * rate / 1000;
                const drift = Math.abs(observed - c.currentTime());
                if (drift < 0.08 || drift >= 1)
                    return;
                c.anchorPosition = observed;
                c.anchorWall = wall;
                c.resync();
            });
        }
    }
    Connections {
        target: overlay.controller
        function onSerialChanged() { syncProbe.offsets = []; }
        function onJumpingChanged() { if (overlay.controller.jumping) syncProbe.offsets = []; }
    }

    // Behind windows nobody sees the lyrics, so they stop: no frame, no clock, no subscription.
    // niri tells no x for a tiled window. The focused column is always fully in view, so what it covers
    // wherever it stands is known: between (screen - column) and column. Floating windows give their place.
    // shortcut: a narrower column in front of the widget counts as not covering; upgrade when niri reports tile positions.
    readonly property bool covered: {
        const window = QsWindow.window;
        const screen = window?.screen;
        if (!CompositorService.isNiri || !screen || NiriService.inOverview)
            return false;
        const left = window.margins?.left ?? 0, top = window.margins?.top ?? 0;
        const hides = (x0, y0, x1, y1) => {
            const w = Math.min(x1, left + root.width) - Math.max(x0, left);
            const h = Math.min(y1, top + root.height) - Math.max(y0, top);
            return w > 0 && h > 0 && w * h >= 0.95 * root.width * root.height;
        };
        const workspace = NiriService.allWorkspaces.find(ws => ws.output === screen.name && ws.is_active);
        const windows = NiriService.windows.filter(w => workspace && w.workspace_id === workspace.id && w.layout?.tile_size);
        for (const w of windows) {
            const pos = w.layout.tile_pos_in_workspace_view;
            const [width, height] = w.layout.tile_size;
            if (w.is_floating && pos && hides(pos[0], pos[1], pos[0] + width, pos[1] + height))
                return true;
        }
        const column = windows.find(w => !w.is_floating && w.id === workspace.active_window_id)?.layout.pos_in_scrolling_layout?.[0];
        if (column === undefined)
            return false;
        const tiles = windows.filter(w => !w.is_floating && w.layout.pos_in_scrolling_layout?.[0] === column).map(w => w.layout.tile_size);
        const wide = Math.min(...tiles.map(size => size[0]));
        const high = tiles.reduce((sum, size) => sum + size[1], 0);
        return hides(screen.width - wide, screen.height - high, wide, high);
    }

    LyricsOverlay {
        id: overlay
        anchors.fill: parent
        visible: !root.covered
        player: prefs
        radius: Theme.cornerRadius * 2
        backgroundColor: Theme.withAlpha(Theme.surfaceContainerHighest, root.backgroundOpacity)
        fontFamily: root.fontFamily
        activeWeight: root.activeWeight
        restWeight: root.restWeight
        shadow: root.shadow
        glow: root.glow
        oneLine: root.oneLine
        romanize: root.romanize
        clickToSeek: root.clickToSeek
        textScale: root.textScale
        lineSpacing: root.lineSpacing
        restScale: root.restScale
        depthBlur: root.depthBlur
        floatWords: root.floatWords
        textAlign: root.resolvedAlign
        leftRoom: root.playerSide === "left" ? root.playerRoom : 0
        rightRoom: root.playerSide === "right" ? root.playerRoom : 0
        roomTop: (columnCover.visible ? columnCover.y : transport.y) - Theme.spacingS
        roomBottom: transport.y + transport.height + Theme.spacingS
        duetSides: root.duetSides
        singerName: root.singerName
        pointerOver: hover.hovered
        pyramid: root.pyramid
        distanceFade: root.distanceFade
        artistLabel: root.artistLabel
        credits: root.credits
        showAttribution: root.showAttribution
    }

    // With playerOnHover the buttons show while the pointer is over the widget and leave 1 s after it.
    HoverHandler {
        id: hover
        onHoveredChanged: if (!hovered) hideTimer.restart()
    }
    Timer {
        id: hideTimer
        interval: 1000
    }
    readonly property bool playerShown: !playerOnHover || hover.hovered || hideTimer.running
    // A column needs the height of its buttons (1, 1.5, 1, then 0.75 for the swap) and, while the header shows,
    // of the header and the cover above them, as transport.minY counts; a widget too short for it keeps a row on the same side.
    // Its buttons are narrow so the column stays thin beside the lyrics.
    // Measured from prevButton, headerText, the art, sourceButton.wanted and overlay.compact, none of which depends on playerColumn, to avoid a binding loop.
    // The header counts whenever it can show, not only while it does, so the layout does not flip row/column on each song.
    readonly property bool playerColumn: (playerPosition === "columnLeft" || playerPosition === "columnRight")
        && height >= prevButton.height * (3.5 + (sourceButton.wanted ? 0.75 : 0)) + transport.spacing * (sourceButton.wanted ? 3 : 2)
            + (root.showHeader && !overlay.compact ? header.y + headerText.height + Theme.spacingS + (art.status === Image.Ready ? columnCover.height + transport.spacing : 0) : Theme.spacingS)
            + Theme.spacingS
    readonly property string playerSide: {
        switch (playerPosition) {
        case "left":
        case "columnLeft":
            return "left";
        case "right":
        case "columnRight":
            return "right";
        case "follow":
            return resolvedAlign === "left" || resolvedAlign === "right" ? resolvedAlign : "center";
        }
        return "center";
    }
    // An always shown column pushes the lyrics aside; on hover it floats over them unless hoverRoom keeps
    // its room reserved while hidden too, so the text never jumps either way.
    // Measured from the column's widget-side edge to whichever reaches further in, buttons or the cover above them.
    readonly property real playerRoom: {
        if (!playerColumn || !transport.visible || playerOnHover && !hoverRoom)
            return 0;
        const left = transport.x, right = transport.x + transport.width;
        if (!columnCover.visible)
            return transport.width + playerGap;
        return (playerSide === "left" ? Math.max(right, columnCover.x + columnCover.width) - left : right - Math.min(left, columnCover.x)) + playerGap;
    }

    // Previous, play/pause, next in a row under the sung line, or in a column beside it.
    Grid {
        id: transport
        readonly property real edge: Math.max(Theme.spacingM, overlay.shapeInset)
        readonly property real minY: (header.visible ? header.y + header.height + Theme.spacingS : Theme.spacingS) + (columnCover.visible ? columnCover.height + spacing : 0)
        // Grid skips invisible children, so a hidden swap button leaves no gap.
        columns: root.playerColumn ? 1 : 4
        spacing: Theme.spacingS
        x: root.playerSide === "left" ? edge : root.playerSide === "right" ? root.width - width - edge : (root.width - width) / 2
        // Row: under the sung line (a fifth of the space below lower), over the next ones while shown.
        // Column: the play button centred on the sung line. Both kept inside the widget.
        y: root.playerColumn
            ? Math.min(root.height - height - Theme.spacingS, Math.max(minY, overlay.focusCentre - (prevButton.height + spacing + playButton.height / 2)))
            : Math.max(0, Math.min(overlay.focusBottom + Theme.spacingM + Math.max(0, root.height - overlay.focusBottom - height) * 0.2, root.height - height - Theme.spacingS))
        Behavior on x {
            NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
        }
        Behavior on y {
            NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
        }
        // A row sits under the sung line, in the widget's lower half: its gap, its buttons and the bottom margin need that half.
        visible: root.showPlayer && root.playerOpacity > 0 && root.height >= (Theme.spacingM + Theme.buttonHeightS + Theme.spacingS) * 2
        opacity: root.playerShown ? root.playerOpacity : 0
        enabled: opacity > 0.05
        // Slides in from the widget's edge in a column, from below in a row.
        transform: Translate {
            x: root.playerShown || !root.playerColumn ? 0 : root.playerSide === "left" ? -Theme.spacingS : Theme.spacingS
            y: root.playerShown || root.playerColumn ? 0 : Theme.spacingS
            Behavior on x {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
            Behavior on y {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
        }
        Behavior on opacity {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }
        // A button's height (vertical) or width, stretched by factor along the buttons' axis:
        // taller in a column, wider in a row.
        function span(button, factor, vertical) {
            const base = vertical ? button.buttonSize : button.iconSize + button.horizontalInset * 2;
            return Math.round(base * (root.playerColumn === vertical ? factor : 1));
        }

        DIconButton {
            size: "s"
            widthMode: root.playerColumn ? "narrow" : "wide"
            variant: "tonal"
            id: prevButton
            height: transport.span(prevButton, 1, true)
            width: transport.span(prevButton, 1, false)
            iconName: "skip_previous"
            iconFilled: false
            enabled: !!root.player?.canGoPrevious || !!root.player?.canSeek
            Accessible.name: I18n.tr("Previous")
            onClicked: MprisController.previousOrRewind()
        }

        DIconButton {
            id: playButton
            readonly property bool playing: root.player?.playbackState === MprisPlaybackState.Playing
            size: "s"
            widthMode: root.playerColumn ? "narrow" : "wide"
            variant: "filled"
            // 1.5× as long as the others along the buttons' axis: taller in a column, wider in a row.
            height: transport.span(playButton, 1.5, true)
            width: transport.span(playButton, 1.5, false)
            round: false
            checkable: true
            checked: playing
            iconName: playing ? "pause" : "play_arrow"
            enabled: !!root.player?.canTogglePlaying
            Accessible.name: playing ? I18n.tr("Pause") : I18n.tr("Play")
            onClicked: root.player.togglePlaying()
        }

        DIconButton {
            size: "s"
            widthMode: root.playerColumn ? "narrow" : "wide"
            variant: "tonal"
            id: nextButton
            height: transport.span(nextButton, 1, true)
            width: transport.span(nextButton, 1, false)
            iconName: "skip_next"
            iconFilled: false
            enabled: !!root.player?.canGoNext
            Accessible.name: I18n.tr("Next")
            onClicked: MprisController.next()
        }

        // Shown only with several players (Spotify, a browser tab...): a click hands lyrics to the next one.
        // setActivePlayer moves DMS's global active player (bar, dash too) and writes lastPlayerIdentity;
        // the pin is never touched. A playing pinned player wins in DMS, so the button hides then.
        DIconButton {
            id: sourceButton
            // Paused players are offered only when none plays: DMS reverts a swap to a paused one.
            readonly property var players: {
                const live = MprisController.availablePlayers.filter(p => p.playbackState !== MprisPlaybackState.Stopped && p.canControl && !MprisController.isFirefoxYoutubeHoverPreview(p));
                const playing = live.filter(p => p.isPlaying);
                return playing.length > 0 ? playing : live;
            }
            readonly property var nextPlayer: players.length > 0 ? players[(players.indexOf(root.player) + 1) % players.length] : null
            size: "s"
            widthMode: root.playerColumn ? "narrow" : "wide"
            variant: "tonal"
            // 0.75× along the buttons' axis, so the column steps 1, 1.5, 1, 0.75 around the play button.
            height: transport.span(sourceButton, 0.75, true)
            width: transport.span(sourceButton, 0.75, false)
            // Read by playerColumn: unlike visible, it ignores root or transport being hidden.
            readonly property bool wanted: players.length > 1 && !root.pinnedPlaying
            visible: wanted
            // tertiaryContainer shares the tonal buttons' tone, so it is darkened to stand apart in both themes.
            containerColor: Qt.darker(Theme.tertiaryContainer, 1.35)
            contentColor: Theme.onTertiaryContainer
            iconName: "swap_horiz"
            iconFilled: false
            Accessible.name: I18n.tr("Switch source") + (nextPlayer?.identity ? ": " + nextPlayer.identity : "")
            onClicked: if (nextPlayer) MprisController.setActivePlayer(nextPlayer)
        }
    }

    // See-through buttons blur what is behind them, with DMS's window blur. The region follows the
    // buttons once they settle; it is set while they show and dropped as soon as they start to hide.
    readonly property bool playerBlur: BlurService.enabled && transport.visible && playerShown && playerOpacity < 1
    Region {
        id: playerBlurRegion
        item: prevButton
        radius: prevButton.radius
        Region {
            item: playButton
            radius: playButton.radius
        }
        Region {
            item: nextButton
            radius: nextButton.radius
        }
        Region {
            item: sourceButton.visible ? sourceButton : null
            radius: sourceButton.radius
        }
    }
    function applyPlayerBlur() {
        const window = QsWindow.window;
        if (!window?.BackgroundEffect)
            return;
        window.BackgroundEffect.blurRegion = null;
        window.BackgroundEffect.blurRegion = playerBlur ? playerBlurRegion : null;
    }
    onPlayerBlurChanged: applyPlayerBlur()
    Timer {
        id: blurSettle
        interval: 320
        onTriggered: root.applyPlayerBlur()
    }
    Connections {
        target: transport
        function onXChanged() { if (root.playerBlur) blurSettle.restart(); }
        function onYChanged() { if (root.playerBlur) blurSettle.restart(); }
        function onColumnsChanged() { if (root.playerBlur) blurSettle.restart(); }
    }
    // The swap button showing or hiding changes the region's children without moving transport.
    Connections {
        target: sourceButton
        function onVisibleChanged() { if (root.playerBlur) blurSettle.restart(); }
    }
    Component.onCompleted: {
        applyPlayerBlur();
        Qt.callLater(() => {
            knownPlayers = MprisController.availablePlayers.slice();
            ready = true;
        });
    }
    Component.onDestruction: {
        const window = QsWindow.window;
        if (window?.BackgroundEffect)
            window.BackgroundEffect.blurRegion = null;
    }

    Rectangle {
        anchors.fill: parent
        radius: overlay.radius
        color: "transparent"
        border.width: Theme.outlineWidth
        border.color: Theme.withAlpha(Theme.outline, root.borderOpacity)
        visible: root.borderOpacity > 0
    }

    // Cover, title and artist until the first line is sung, then it fades away.
    // Hidden while the lyrics view is compact; the view drops its own Unsynced heading then too.
    Row {
        id: header
        // Same edge as the lyrics: the overlay's content inset plus its viewport margin.
        readonly property real edge: Math.max(Theme.spacingM, overlay.shapeInset)
        anchors.top: parent.top
        anchors.topMargin: Theme.spacingM
        x: root.resolvedAlign === "left" ? edge : root.resolvedAlign === "right" ? parent.width - width - edge : (parent.width - width) / 2
        layoutDirection: root.resolvedAlign === "right" ? Qt.RightToLeft : Qt.LeftToRight
        readonly property int textAlign: root.resolvedAlign === "right" ? Text.AlignRight : Text.AlignLeft
        width: Math.min(implicitWidth, parent.width - edge * 2)
        spacing: Theme.spacingM
        opacity: root.showHeader && !overlay.compact && !overlay.unsynced && overlay.controller.activeIndex < 0 && !!root.player ? 1 : 0
        visible: opacity > 0
        layer.enabled: root.shadow
        layer.effect: MultiEffect {
            autoPaddingEnabled: true
            shadowEnabled: true
            shadowColor: Theme.shadowStrong
            shadowBlur: 0.6
            shadowVerticalOffset: Theme.spacingXXS
        }
        Behavior on opacity {
            NumberAnimation { duration: 600; easing.type: Easing.OutCubic }
        }

        ClippingRectangle {
            width: Theme.iconSizeLarge + Theme.spacingL
            height: width
            radius: Theme.cornerRadius
            color: Theme.surfaceContainerHighest
            visible: art.status === Image.Ready && !columnCover.shown

            Image {
                id: art
                anchors.fill: parent
                source: TrackArtService.resolvedArtUrl
                sourceSize: Qt.size(Theme.iconSizeLarge * 3, Theme.iconSizeLarge * 3)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }

        Column {
            id: headerText
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(Math.max(title.implicitWidth, artist.implicitWidth), header.parent.width - Theme.iconSizeLarge - Theme.spacingL - Theme.spacingM * 3)

            StyledText {
                id: title
                width: parent.width
                text: root.player?.trackTitle ?? ""
                horizontalAlignment: header.textAlign
                font.family: root.fontFamily || Theme.fontFamily
                font.pixelSize: Theme.fontSizeLarge
                font.weight: Theme.fontWeightBold
                color: Theme.surfaceText
                elide: Text.ElideRight
            }

            StyledText {
                id: artist
                width: parent.width
                text: root.player?.trackArtist ?? ""
                horizontalAlignment: header.textAlign
                font.family: root.fontFamily || Theme.fontFamily
                font.pixelSize: Theme.fontSizeMedium
                color: Theme.surfaceVariantText
                elide: Text.ElideRight
            }
        }
    }

    // In a column the header's cover sits on top of the buttons instead, spaced like them. It is wider
    // than the narrow buttons, so one edge lines up with theirs and it overhangs toward coverSide, kept in the widget.
    ClippingRectangle {
        id: columnCover
        readonly property bool shown: root.playerColumn && transport.visible && art.status === Image.Ready
        readonly property bool alignLeft: (root.playerSide === "left") === (root.coverSide === "inner")
        x: Math.max(0, Math.min(root.width - width, alignLeft ? transport.x : transport.x + transport.width - width))
        y: transport.y - height - transport.spacing
        width: Theme.iconSizeLarge + Theme.spacingL
        height: width
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHighest
        opacity: header.opacity
        visible: shown && header.visible

        Image {
            anchors.fill: parent
            source: art.source
            sourceSize: art.sourceSize
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }
}
