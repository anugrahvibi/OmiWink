import QtQuick
import Quickshell.Io
import Quickshell.Services.Mpris
import "Styles.js" as Styles

Item {
  id: root
  visible: false
  property bool enabledForScreen: false
  property string preference: "auto"
  property var players: enabledForScreen ? Mpris.players.values : []
  readonly property var player: {
    const matches = players.filter(p => p && p.isPlaying &&
      /^org\.mpris\.MediaPlayer2\.OmarchySpotify\.instance[0-9]+$/.test(p.dbusName))
    return matches.length === 1 ? matches[0] : null
  }
  readonly property string pid: player ? player.dbusName.split("instance").pop() : ""
  readonly property string track: player ? JSON.stringify([player.trackTitle, player.trackArtist,
    player.trackAlbum, String(player.metadata["mpris:trackid"] || "")]) : ""
  readonly property string hint: player ? Styles.hint(player.trackArtist, player.trackTitle, player.trackAlbum) : ""
  readonly property bool wanted: enabledForScreen && pid !== "" && preference !== "off"
  readonly property string script: decodeURIComponent(String(Qt.resolvedUrl("monitor.py")).replace(/^file:\/\//, ""))
  readonly property string style: preference === "auto" ? (hint || suggested) : preference
  property string suggested: "groove"
  property real energy: 0
  property int bpm: 0
  property int drive: 0
  property bool audible: false
  property string connectedPid: ""
  property bool fastPulse: false
  readonly property bool kickLocked: style === "edm" && drive > 0
  property double lastLanding: 0
  signal beat(real aheadMs)
  function acceptFrame(event) {
    suggested = event.style
    fastPulse = style === "metal" && event.fastBpm > 0
    // Publish each state once. An intermediate drive value would restart
    // the sway on every incoming frame when the intro has a weak pulse.
    const edm = style === "edm"
    drive = edm ? (event.kick ? 1 : 0) : (fastPulse ? 2 : (event.drive || 0))
    energy = event.energy
    bpm = edm && !drive ? 0 : (fastPulse ? event.fastBpm : event.bpm)
    audible = true
    stale.restart()
    if (style === "edm" && !drive) return
    if (!(fastPulse ? event.fastHit : event.hit)) return
    const lead = (fastPulse ? event.fastAhead : event.ahead) || 0
    const landing = Date.now() + lead
    // The two trackers can both predict the same kick during a handover.
    if (landing - lastLanding < 215) return
    lastLanding = landing
    beat(lead)
  }

  function clearState() {
    stale.stop()
    lastLanding = 0
    fastPulse = false
    audible = false
    energy = 0
    drive = 0
    bpm = 0
    suggested = "groove"
  }
  function reconcile() {
    if (!wanted || connectedPid !== pid) {
      clearState()
      retry.stop()
      if (reader.running) reader.running = false
      else if (wanted) launch.restart()
    } else if (!reader.running) launch.restart()
  }
  onWantedChanged: reconcile()
  onPidChanged: reconcile()
  onTrackChanged: {
    clearState()
    if (reader.running) reader.write("reset\n")
  }
  Component.onCompleted: reconcile()
  Timer {
    id: launch
    interval: 150
    onTriggered: {
      if (!root.wanted || reader.running) return
      root.connectedPid = root.pid
      reader.command = ["python3", "-B", root.script, root.pid]
      reader.running = true
    }
  }
  Timer { id: retry; interval: 3000; onTriggered: root.reconcile() }
  Timer { id: stale; interval: 650; onTriggered: root.clearState() }
  Process {
    id: reader
    stdinEnabled: true
    stdout: SplitParser {
      onRead: function(line) {
        if (!root.wanted || root.connectedPid !== root.pid) return
        try {
          const event = JSON.parse(line)
          if (event.silent) { root.clearState(); return }
          root.acceptFrame(event)
        } catch (error) { root.clearState() }
      }
    }
    onExited: function(code, status) {
      root.clearState()
      if (!root.wanted) return
      if (root.connectedPid !== root.pid) launch.restart()
      else retry.restart()
    }
  }
}
