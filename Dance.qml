import QtQuick
import qs.Commons

// Timed strokes land on predicted beats. Only unmetered slow sways coast.
// Only pose transitions use the compositor clock. No per-frame JS callbacks.
Item {
  id: root
  visible: false
  required property var music
  property bool active: false
  property int count: 0
  property real tilt: 0
  property real lift: 0
  property real lean: 0
  property real stretch: 0
  property real lids: 0
  property real smile: 0
  property real glance: 0
  property int ease: 180
  property double last: 0
  readonly property int period: music.bpm > 0 ? Math.round(60000/music.bpm) : 610
  readonly property bool slow: music.style === "classical" || music.style === "ambient"
  function pose(angle, y, x, pulse, eyes, grin, gaze, ms) {
    ease = ms
    tilt = angle
    lift = y
    lean = x
    stretch = pulse
    lids = eyes
    smile = grin
    glance = gaze
  }
  function move(accent, aheadMs) {
    if (!active) return
    const now = Date.now()
    const style = music.style
    const delay = slow ? Math.max(760, period * 2) : period
    if (slow && now - last < delay * .78) return
    if (!accent && (!slow || music.bpm)) return
    last = now
    const d = (++count % 2 ? 1 : -1)
    const e = Math.min(1, .12 + music.energy * (accent ? 1.08 : .76))
    // The event arrives in advance. Compensate for the first animation frame.
    const strike = Math.max(30, Math.round((aheadMs || 0) - 8))
    release.stop()
    if (slow) {
      const classical = style === "classical"
      pose((classical ? 15 : 8)*d*e, -.85*e, 2.25*d*e, .24*e,
           classical ? .97 : .73, 0, -.3, Math.round(delay*.94))
    } else if (style === "jazz") {
      pose(13*d*e, .85*e, 1.75*d*e, -.3, .6, count%4 === 0 ? .92 : 0,
           .18, Math.round(period*.68))
    } else {
      if (style === "metal" && music.drive < 2)
        pose(3*d*e, .9*e, 0, -.28*e, .12, 0, .25, strike)
      else if (style === "metal")
        pose(d*27*e, 2.95*e, .6*d, -1.25*e, Math.min(1, e*1.35), 0, e, strike)
      else if (style === "edm")
        pose(4*d, 2.15*e, 0, -1.5*e, .22, count%4 === 0 ? 1 : 0, .4, strike)
      else
        pose(9*d*e, 1.3*e, 1.1*d*e, -.56*e, .28, 0, .38, strike)
      release.interval = strike + 12
      release.restart()
    }
    if (slow && !music.bpm) {
      coast.interval = Math.round(delay)
      coast.restart()
    }
  }
  onActiveChanged: {
    if (active) move(false, 0)
    else {
      coast.stop()
      release.stop()
      count = 0
      last = 0
      pose(0,0,0,0,0,0,0,180)
    }
  }
  Connections {
    target: root.music
    function onBeat(aheadMs) { root.move(true, aheadMs) }
    function onBpmChanged() {
      if (root.music.bpm) coast.stop()
      else if (root.active && root.slow) coast.restart()
    }
  }
  Timer { id: coast; onTriggered: root.move(false, 0) }
  Timer {
    id: release
    onTriggered: {
      const e = .15 + .85*root.music.energy
      const bounce = root.music.style === "edm"
      const heavy = root.music.style === "metal" && root.music.drive === 2
      root.pose(heavy ? -root.tilt*.46 : root.tilt*.4, -(bounce ? 2.95 : heavy ? 2.1 : .85)*e,
                root.lean*.6, (bounce ? 1.15 : .66)*e, heavy ? .46 : 0,
                bounce && root.count%4 === 0 ? 1 : 0, -.6*e, Math.round(Math.min(root.period*.41, Math.max(80, root.period-215))))
    }
  }
  component Ease: NumberAnimation {
    duration: Style.duration(root.ease)
    easing.type: Easing.InOutSine
  }
  Behavior on tilt { Ease {} }
  Behavior on lift { Ease {} }
  Behavior on lean { Ease {} }
  Behavior on stretch { Ease {} }
  Behavior on lids { Ease {} }
  Behavior on smile { Ease {} }
  Behavior on glance { Ease {} }
}
