import QtQuick
import Quickshell
import "plugin"

ShellRoot {
  id: test
  SpotifyDriver { id: music; players: []; preference: "edm" }
  EdmSway { id: sway; active: music.audible && !music.drive; energy: music.energy }
  Dance { id: bounce; active: music.audible && music.drive > 0; music: test.driver }
  readonly property var driver: music
  Timer {
    interval: 100
    running: true
    repeat: true
    property int tick: 0
    onTriggered: {
      tick++
      const kick = tick >= 37 && tick < 48
      if (tick < 61) music.acceptFrame({style:"edm",energy:.55,bpm:kick ? 122 : 158,
        drive:1, kick:kick, hit:tick%5===2, ahead:130})
      if (tick === 16 && !(sway.tilt > 8 && bounce.count === 0)) throw Error("first sway")
      if (tick === 33 && !(sway.tilt < -8 && bounce.count === 0)) throw Error("second sway")
      if (tick === 46 && !(Math.abs(sway.lean)<.05 && bounce.count >= 2)) throw Error("kick")
      if (tick === 60 && !(sway.active && bounce.count === 0)) throw Error("breakdown")
      if (tick === 71) {
        if (sway.active || bounce.active || Math.abs(sway.lean) > .05) throw Error("silence")
        console.log("PASS sway, bounce, breakdown, silence")
        Qt.quit()
      }
    }
  }
}
