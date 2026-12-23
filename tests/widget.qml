import QtQuick
import Quickshell
import "plugin"

ShellRoot {
  id: test
  PanelWindow {
    // Transparent, no input or exclusive zone. Exercise the actual widget.
    screen: Quickshell.screens[0]
    color: "transparent"
    implicitWidth: 40
    implicitHeight: 40
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    OmiWinkBarWidget {
      id: widget
      anchors.centerIn: parent
      opacity: 0
      onDancingChanged: console.log("Dancing", dancing)
    }
  }
  Timer {
    running: true
    repeat: true
    interval: 950
    id: check
    property int tick: 0
    property int passes: 0
    property int gazeChecks: 0
    onTriggered: {
      console.log("Widget", widget.hostScreenName, widget.dancing, widget.musicDriver.style, widget.musicDriver.bpm)
      if (tick === 0) {
        if (widget.selected === "off" && !widget.musicDriver.wanted && !widget.listening) passes++
        widget.settings = {danceStyle: "jazz"}
      }
      if (tick === 1 && widget.dancing) {
        widget.handleCursorLine('{"x":100,"y":100}')
        widget.handleCursorLine('{"x":150,"y":100}')
        gaze.restart()
      }
      if (tick === 2 && widget.dancing && gazeChecks === 2) passes++
      if (tick === 3) widget.overrideStyle = "off"
      if (tick === 4) {
        if (!widget.dancing && !widget.musicDriver.wanted) passes++
        widget.overrideStyle = "metal"
      }
      if (tick === 5) {
        if (widget.listening && widget.musicDriver.style === "metal") passes++
        widget.underFullscreen = true
      }
      if (tick === 6) widget.underFullscreen = false
      if (++tick === 10) {
        if (passes === 4 && widget.listening) console.log("PASS widget")
        Qt.quit()
      }
    }
  }
  Timer {
    id: gaze
    interval: 190
    onTriggered: {
      console.log("Eye test", widget.dancing, widget.following, widget.eyeX, widget.eyeY)
      if (!widget.dancing || !widget.following) return
      if (check.gazeChecks === 0 && widget.eyeX > .8) {
        check.gazeChecks++
        widget.handleCursorLine('{"x":150,"y":40}')
        gaze.restart()
      } else if (check.gazeChecks === 1 && widget.eyeY < -.8) check.gazeChecks++
    }
  }
}
