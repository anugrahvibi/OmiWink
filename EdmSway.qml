import QtQuick
import qs.Commons

// A gentle pendulum, independent of guesses about the tempo of a beatless intro.
Item {
  id: root
  visible: false
  property bool active: false
  property real energy: 0
  property real phase: 0
  property real amount: active ? 1 : 0
  readonly property real tilt: phase * amount * (8 + 4 * energy)
  readonly property real lean: phase * amount * (1.65 + .65 * energy)
  readonly property real lids: amount * .42
  Behavior on amount { NumberAnimation { duration: Style.duration(215); easing.type: Easing.InOutSine } }
  SequentialAnimation {
    running: root.active
    loops: Animation.Infinite
    NumberAnimation { target: root; property: "phase"; to: 1; duration: 1650; easing.type: Easing.InOutSine }
    NumberAnimation { target: root; property: "phase"; to: -1; duration: 1650; easing.type: Easing.InOutSine }
  }
}
