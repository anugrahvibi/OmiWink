import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Ui
import qs.Commons

BarWidget {
  id: root
  moduleName: "anugrahvibi.omiwink"

  readonly property string cursorReaderPath: decodeURIComponent(
    String(Qt.resolvedUrl("omiwink_cursor_reader.py")).replace(/^file:\/\//, ""))
  readonly property var hostWindow: root.QsWindow.window
  readonly property string hostScreenName: hostWindow && hostWindow.screen
    ? String(hostWindow.screen.name || "") : ""
  readonly property var primaryScreen: Quickshell.screens.length > 0
    ? Quickshell.screens[0] : null
  readonly property bool cursorReaderOwner: primaryScreen !== null
    && root.hostScreenName === String(root.primaryScreen.name || "")
  readonly property bool faceVisible: root.cursorReaderOwner
    && root.monitorIsPowered(root.hostScreenName)

  property real cursorX: 0
  property real cursorY: 0
  property bool cursorInitialized: false
  property var monitorPowerStates: ({})
  property bool cursorReaderErrorLogged: false

  implicitWidth: faceButton.implicitWidth
  implicitHeight: faceButton.implicitHeight

  function monitorIsPowered(name) {
    var key = String(name || "")
    if (root.monitorPowerStates[key] !== undefined)
      return root.monitorPowerStates[key] === true
    return true
  }

  function anyMonitorIsPowered() {
    var screens = Quickshell.screens
    if (screens.length === 0) return false
    for (var i = 0; i < screens.length; i++) {
      if (root.monitorIsPowered(screens[i].name)) return true
    }
    return false
  }

  function refreshMonitorPowerStates() {
    if (!root.cursorReaderOwner) return

    try {
      Hyprland.refreshMonitors()
      Qt.callLater(function() {
        var states = ({})
        var monitors = Hyprland.monitors.values
        for (var i = 0; i < monitors.length; i++) {
          var monitor = monitors[i]
          var data = monitor.lastIpcObject
          var dpms = data ? data.dpmsStatus : undefined
          var isOn = dpms === undefined || dpms === true || dpms === 1
            || dpms === "1" || dpms === "true"
          states[String(monitor.name || "")] = isOn
        }
        var screens = Quickshell.screens
        for (var j = 0; j < screens.length; j++) {
          var name = String(screens[j].name || "")
          if (states[name] === undefined) states[name] = true
        }
        root.monitorPowerStates = states
      })
    } catch (error) {
      console.warn("omiwink: unable to refresh display power state")
    }
  }

  function markDisplaysAwake() {
    var states = ({})
    var screens = Quickshell.screens
    for (var i = 0; i < screens.length; i++)
      states[String(screens[i].name || "")] = true
    root.monitorPowerStates = states
  }

  function handleIdleState(isIdle) {
    if (!root.cursorReaderOwner) return
    if (isIdle) {
      if (cursorReader.running) cursorReader.write("pause\n")
      root.refreshMonitorPowerStates()
    } else {
      root.markDisplaysAwake()
      if (cursorReader.running) cursorReader.write("resume\n")
    }
  }

  function handleCursorLine(line) {
    try {
      var position = JSON.parse(String(line))
      var nextX = Number(position.x)
      var nextY = Number(position.y)
      if (!isFinite(nextX) || !isFinite(nextY)) return

      var hadPosition = root.cursorInitialized
      var deltaX = hadPosition ? nextX - root.cursorX : 0
      var deltaY = hadPosition ? nextY - root.cursorY : 0
      root.cursorX = nextX
      root.cursorY = nextY
      root.cursorInitialized = true

      if (hadPosition && !pointer.hovered && (deltaX || deltaY)) {
        mascotMotion.cursorMoved(deltaX, deltaY)
        tracking.restart()
      }
    } catch (error) {
      if (!root.cursorReaderErrorLogged) {
        root.cursorReaderErrorLogged = true
        console.warn("omiwink: cursor reader data rejected: " + String(error))
      }
    }
  }

  readonly property var styles: ["auto", "metal", "edm", "classical", "jazz", "ambient", "groove", "off"]
  property string overrideStyle: ""
  readonly property string configured: String(setting("danceStyle", "off"))
  readonly property bool optedIn: configured !== "off" && styles.includes(configured)
  readonly property string selected: optedIn ? (overrideStyle || configured) : "off"
  onConfiguredChanged: overrideStyle = ""
  readonly property bool animated: faceVisible && !Style.reduceMotion && !underFullscreen
  readonly property bool listening: animated && music.audible && !pointer.hovered
  readonly property bool swaying: listening && music.style === "edm" && !music.drive
  readonly property bool dancing: listening && (swaying || music.drive > 0 ||
    ["ambient", "classical", "jazz"].includes(music.style))

  // Keep upstream gaze control independent of the musical head motion.
  readonly property bool following: tracking.running
  readonly property real eyeX: barFace.gazeX
  readonly property real eyeY: barFace.gazeY
  Timer { id: tracking; interval: 650 }

  SpotifyDriver {
    id: music
    enabledForScreen: root.optedIn && root.animated
    preference: root.styles.includes(root.selected) ? root.selected : "auto"
    onTrackChanged: root.overrideStyle = ""
  }
  readonly property var musicDriver: music
  Dance { id: dance; music: root.musicDriver; active: root.dancing && !root.swaying }
  EdmSway { id: sway; active: root.swaying; energy: music.energy }

  IpcHandler {
    target: "anugrahvibi.omiwink"
    enabled: root.cursorReaderOwner
    function status(): string {
      return JSON.stringify({screen: root.hostScreenName, playing: music.player !== null,
        audible: music.audible, dancing: root.dancing, mode: root.selected,
        style: music.style, bpm: music.bpm, kickLocked: music.kickLocked, fastPulse: music.fastPulse, intensity: music.energy,
        following: root.following, strokes: dance.count, swayDegrees: Math.round(sway.tilt * 10) / 10,
        movement: !root.dancing ? "rest" : root.swaying ? "sway" : music.style === "metal"
          ? (music.drive === 2 ? "headbang" : "nod") : music.style})
    }
  }

  WidgetButton {
    id: faceButton
    anchors.fill: root
    bar: root.bar
    text: ""
    horizontalMargin: 0
    fixedWidth: Style.bar.iconSlot
    fixedHeight: root.barSize
    hasVisualContent: true
    labelVisible: false
    interactive: root.optedIn && root.faceVisible
    pressable: root.optedIn
    tooltipText: !root.optedIn ? "" : "OmiWink · " + root.selected + (music.audible
      ? " · " + (root.swaying ? "sway" : music.style) + (music.bpm ? " · ~" + music.bpm + " BPM" : "")
      : (music.wanted ? " · listening" : ""))
    onPressed: function(button) {
      if (button === Qt.LeftButton)
        root.overrideStyle = root.styles[(root.styles.indexOf(root.selected)+1) % root.styles.length]
      else if (button === Qt.RightButton) root.overrideStyle = ""
      if (bar && bar.showTooltip) bar.showTooltip(faceButton, tooltipText)
    }
  }

  Item {
    id: faceContainer
    anchors.fill: parent

    visible: root.faceVisible

    HoverHandler {
      id: pointer
      onHoveredChanged: if (hovered) Qt.callLater(function() { mascotMotion.greet() })
    }

    OmiWinkFace {
      id: barFace
      anchors.centerIn: faceContainer
      anchors.alignWhenCentered: false
      anchors.horizontalCenterOffset: mascotMotion.shiftX + dance.lean + sway.lean
      anchors.verticalCenterOffset: mascotMotion.shiftY + dance.lift
      rotation: mascotMotion.tilt + dance.tilt + sway.tilt
      faceSize: 18
      gazeX: mascotMotion.gazeX
      gazeY: root.following ? mascotMotion.gazeY : mascotMotion.gazeY + dance.glance
      blinkProgress: mascotMotion.blinkProgress
      wink: mascotMotion.wink
      expression: mascotMotion.expression
      pulse: mascotMotion.pulse + dance.stretch
      smile: root.following ? mascotMotion.smile : Math.max(mascotMotion.smile, dance.smile)
      lids: root.following ? mascotMotion.lids : Math.max(mascotMotion.lids, dance.lids, sway.lids)
      faceColor: root.bar ? root.bar.barForeground : "#e6e6e8"
      eyeColor: root.bar ? root.bar.background : "#1f2029"
    }

    // Keep accents stationary relative to the slot as the head turns.
    Item {
      anchors.centerIn: faceContainer
      width: 24
      height: 24
      Item {
        readonly property real amount: mascotMotion.spark
        visible: amount > 0
        opacity: amount
        x: 19
        y: 1 - amount
        width: 5
        height: 5
        rotation: (1 - amount) * 45
        scale: 0.55 + amount * 0.45
        Repeater {
          model: 2
          Rectangle {
            required property int index
            anchors.centerIn: parent
            width: 1.35
            height: 5
            radius: 0.7
            rotation: index * 90
            color: barFace.faceColor
            antialiasing: true
          }
        }
      }
      Repeater {
        model: 2
        Rectangle {
          required property int index
          readonly property real progress: Math.max(0, Math.min(1,
            mascotMotion.bubbles * 1.6 - index * 0.6))
          visible: progress > 0
          opacity: progress
          width: index ? 3.2 : 2
          height: width
          radius: width / 2
          x: 18 + index * 3
          y: 5 - index * 2.8 - progress * 2
          color: barFace.faceColor
          antialiasing: true
        }
      }
    }
  }

  OmiWinkMotion {
    id: mascotMotion
    active: root.animated
    allowIdle: !root.listening
  }

  IdleMonitor {
    id: displayIdle
    enabled: root.cursorReaderOwner
    timeout: 0.25
    respectInhibitors: false
    onIsIdleChanged: root.handleIdleState(isIdle)
  }

  Timer {
    id: monitorPowerPoll
    interval: 1000
    repeat: true
    running: root.cursorReaderOwner && displayIdle.isIdle && root.anyMonitorIsPowered()
    onTriggered: root.refreshMonitorPowerStates()
  }

  Process {
    id: cursorReader
    command: ["python3", root.cursorReaderPath]
    running: root.animated && root.cursorReaderPath !== ""
    stdinEnabled: true
    stdout: SplitParser {
      onRead: function(line) { root.handleCursorLine(line) }
    }
    stderr: SplitParser {
      onRead: function(line) { console.warn("omiwink cursor reader: " + line) }
    }
    onStarted: write(displayIdle.isIdle ? "pause\n" : "resume\n")
  }

  Component.onCompleted: {
    root.refreshMonitorPowerStates()
    if (displayIdle.isIdle) root.handleIdleState(true)
  }
}
