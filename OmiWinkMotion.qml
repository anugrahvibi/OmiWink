import QtQuick
import qs.Commons

Item {
  id: root
  visible: false
  property bool active: false
  property bool allowIdle: true
  onAllowIdleChanged: {
    if (!active) return
    if (allowIdle) rest()
    else {
      idle.stop()
      beat.stop()
      frames = []
      pose({})
    }
  }
  property real gazeX: 0
  property real gazeY: 0
  property real tilt: 0
  property real shiftX: 0
  property real shiftY: 0
  property real expression: 0
  property real pulse: 0
  property real wink: 0
  property real blinkProgress: 0
  property real smile: 0
  property real lids: 0
  property real spark: 0
  property real bubbles: 0
  property var bag: []
  property int lastAction: -1
  property int greeting: 0
  property var frames: []
  property int step: 0

  // Each beat replaces all pose targets. Behaviors retarget from the live pose.
  function pose(p) {
    gazeX = p.x || 0
    gazeY = p.y || 0
    tilt = p.turn || 0
    shiftX = p.lean || 0
    shiftY = p.lift || 0
    expression = p.look || 0
    pulse = p.stretch || 0
    wink = p.wink || 0
    smile = p.smile || 0
    lids = p.lids || 0
    spark = p.spark || 0
    bubbles = p.bubbles || 0
  }

  function nextBeat() {
    if (!active) return
    if (step >= frames.length) {
      pose({})
      rest()
      return
    }
    const p = frames[step++]
    pose(p)
    beat.interval = p.ms
    beat.restart()
  }

  function play(sequence) {
    idle.stop()
    frames = sequence
    step = 0
    nextBeat()
  }

  function rest() {
    if (!allowIdle || !active) return
    idle.interval = 4300 + Math.floor(Math.random() * 5600)
    idle.restart()
  }

  function repertoire(d) {
    return [
      [{x:d, ms:175}, {x:d, turn:7*d, lean:d, look:0.6, ms:490}],
      [{x:-d, turn:-5*d, ms:410}, {x:d, y:-0.35, ms:160},
       {x:d, turn:9*d, look:1, stretch:0.7, ms:480}],
      [{turn:-8*d, look:0.6, ms:255}, {turn:-8*d, wink:d, ms:245}],
      [{y:0.6, lift:1, stretch:-1, look:-0.8, ms:250},
       {y:-0.75, lift:-1, stretch:1, look:1, ms:360}],
      [{x:d, y:-0.5, turn:13*d, lean:0.7*d, ms:430},
       {x:-0.55*d, turn:-9*d, look:0.7, ms:430}],
      [{y:0.65, look:-1, turn:5*d, ms:480},
       {y:0.45, lift:1, stretch:-1, look:-1, ms:370},
       {look:1, stretch:1, ms:320}],
      [{y:-0.9, ms:285}, {x:0.8*d, y:-0.7, turn:6*d, ms:450}],
      // Giggle, nod twice, puzzled head shake.
      [{smile:1,lift:-1,ms:205},{smile:1,lift:0.8,stretch:-0.6,ms:190},
       {smile:1,lift:-1,ms:210},{smile:1,ms:370}],
      [{y:0.8,lift:1,lids:0.5,ms:245},{y:-0.4,ms:230},
       {y:0.7,lift:0.8,lids:0.4,ms:245}],
      [{x:d,turn:8*d,ms:240},{x:-d,turn:-8*d,ms:235},
       {x:0.65*d,turn:5*d,ms:215},{look:0.7,ms:370}],
      // Follow an arc, spy something bright, settle into a micro-nap.
      [{x:-d,y:0.3,ms:290},{x:-0.7*d,y:-0.7,turn:-5*d,ms:210},
       {y:-1,ms:180},{x:0.7*d,y:-0.7,turn:5*d,ms:210},{x:d,y:0.3,ms:400}],
      [{x:0.75,y:-0.7,ms:260},{x:0.75,y:-0.7,look:1,spark:1,ms:530},
       {smile:1,turn:-5,ms:450}],
      [{lids:0.45,y:0.5,ms:410},{lids:1,turn:-9,lift:1,ms:340},
       {lids:1,turn:-9,lift:1,bubbles:1,ms:860},
       {lids:1,turn:-6,ms:260},{look:1,stretch:1,ms:350}],
      // Side step, little bow, peek with one eye.
      [{lean:-d,turn:-7*d,ms:250},{lean:d*1.6,lift:-1,turn:9*d,ms:320},
       {lean:d*1.4,smile:1,ms:440}],
      [{y:0.8,ms:185},{lids:1,lift:1.4,stretch:-1,ms:480},
       {smile:1,lift:-0.4,ms:365}],
      [{lids:1,ms:340},{wink:d,x:-0.6*d,turn:7*d,ms:570},
       {lids:1,ms:240},{look:0.8,ms:310}],
      // Sneeze, slowly inspect the floor, sway to a beat.
      [{y:-0.8,look:1,stretch:1,ms:390},{lids:1,lift:1.5,stretch:-1,ms:245},
       {lids:0.6,turn:4*d,ms:295},{look:0.7,ms:330}],
      [{x:d,y:0.7,turn:6*d,ms:440},{y:1,lift:1,ms:400},
       {x:-d,y:0.7,turn:-6*d,ms:440}],
      [{turn:-14*d,lean:-d,smile:1,ms:320},{turn:14*d,lean:d,smile:1,ms:320},
       {turn:-10*d,lean:-d,smile:1,ms:320},{turn:7*d,smile:1,ms:310}],
      // Suspicious squint, startled hop, shy retreat.
      [{lids:0.55,x:d,ms:510},{lids:0.55,x:-d,ms:460},{turn:-8*d,ms:380}],
      [{lids:0.7,stretch:-1,ms:270},{look:1,lift:-1.65,stretch:1,ms:250},
       {lift:0.8,stretch:-0.8,ms:220},{look:0.8,ms:360}],
      [{x:d,lean:d,ms:320},{x:-d,y:0.7,turn:11*d,lean:-d,ms:460},
       {turn:11*d,smile:1,ms:480}],
      // Send a sparkle, track a falling dot, stretch side to side.
      [{turn:-5,wink:1,ms:210},{turn:-5,wink:1,spark:1,ms:280},
       {smile:1,spark:0.65,ms:320}],
      [{x:0.8,y:-0.7,bubbles:1,ms:550},{x:0.9,y:-0.4,bubbles:0.5,ms:260},
       {x:0.9,y:0.7,turn:7,ms:320},{y:0.8,lids:0.4,ms:300}],
      [{lids:1,turn:-16*d,stretch:1,ms:490},{lids:1,stretch:1,ms:280},
       {lids:1,turn:16*d,stretch:1,ms:490},{smile:1,ms:380}]
    ]
  }

  function improvise() {
    const clips = repertoire(Math.random() < 0.5 ? -1 : 1)
    // Draw without replacement, including across the shuffle boundary.
    if (!bag.length) {
      for (let i = 0; i < clips.length; ++i) bag.push(i)
    }
    let pick = Math.floor(Math.random() * bag.length)
    if (bag[pick] === lastAction) pick = (pick + 1) % bag.length
    lastAction = bag.splice(pick, 1)[0]
    play(clips[lastAction])
  }

  function greet() {
    if (!active) return
    const greetings = [
      [{look:1,stretch:1,turn:-7,ms:420},{wink:1,turn:-7,ms:220}],
      [{lift:-1,look:1,ms:240},{smile:1,spark:1,ms:520}],
      [{turn:10,smile:1,ms:320},{turn:-9,smile:1,ms:330}],
      [{lids:1,lift:1,ms:240},{look:1,lift:-0.7,ms:240},{wink:-1,ms:270}]
    ]
    play(greetings[greeting])
    greeting = (greeting + 1) % greetings.length
  }

  function cursorMoved(dx, dy) {
    const r = Math.max(5, Math.sqrt(dx*dx + dy*dy))
    if (!active || (dx === 0 && dy === 0)) return
    idle.stop()
    beat.stop()
    pose({x:dx/r, y:dy/r, turn:4*dx/r, lean:0.6*dx/r})
    frames = []
    step = 0
    beat.interval = 650
    beat.restart()
  }

  onActiveChanged: {
    if (active) {
      rest()
      blinkClock.restart()
    } else {
      idle.stop()
      beat.stop()
      blinkClock.stop()
      blink.stop()
      blinkProgress = 0
      pose({})
    }
  }

  Timer { id: idle; onTriggered: root.improvise() }
  Timer { id: beat; onTriggered: root.nextBeat() }
  Timer {
    id: blinkClock
    interval: 2800
    onTriggered: {
      if (Math.abs(root.wink) < 0.1 && root.smile < 0.1 && root.lids < 0.1) {
        blink.loops = Math.random() < 0.16 ? 2 : 1
        blink.start()
      }
      interval = 2800 + Math.floor(Math.random() * 3400)
      restart()
    }
  }
  SequentialAnimation {
    id: blink
    NumberAnimation {
      target: root; property: "blinkProgress"; to: 1
      duration: Style.duration(78); easing.type: Easing.OutCubic
    }
    PauseAnimation { duration: Style.duration(38) }
    NumberAnimation {
      target: root; property: "blinkProgress"; to: 0
      duration: Style.duration(126); easing.type: Easing.OutCubic
    }
    PauseAnimation { duration: Style.duration(110) }
  }

  component Drift: NumberAnimation {
    duration: Style.duration(245)
    easing.type: Easing.OutCubic
  }
  Behavior on gazeX { Drift { duration: Style.duration(135) } }
  Behavior on gazeY { Drift { duration: Style.duration(135) } }
  Behavior on tilt { Drift {} }
  Behavior on shiftX { Drift {} }
  Behavior on shiftY { Drift {} }
  Behavior on pulse { Drift { duration: Style.duration(185) } }
  Behavior on expression { Drift { duration: Style.duration(180) } }
  Behavior on spark { Drift { duration: Style.duration(190) } }
  Behavior on bubbles { Drift { duration: Style.duration(295) } }
  Behavior on lids { Drift { duration: Style.duration(210) } }
  Behavior on smile { Drift { duration: Style.duration(175) } }
  Behavior on wink { Drift { duration: Style.duration(125) } }
}
