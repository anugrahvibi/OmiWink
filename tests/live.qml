import QtQuick
import Quickshell
import "plugin"

ShellRoot {
  id: test
  property int beats: 0
  property int samples: 0
  SpotifyDriver {
    id: music
    enabledForScreen: true
    onBeat: test.beats++
    onEnergyChanged: if (energy > 0) test.samples++
  }
  Timer {
    interval: 1000
    running: true
    repeat: true
    property int ticks: 0
    onTriggered: {
      console.log("OmiWink", music.pid, music.style, music.fastPulse, music.drive, music.audible, music.bpm, music.energy, test.beats, test.samples)
      if (++ticks >= 15) {
        if (test.samples > 0) console.log("PASS live")
        Qt.quit()
      }
    }
  }
}
