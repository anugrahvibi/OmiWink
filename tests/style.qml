import QtQuick
import Quickshell
import "plugin"
import "plugin/Styles.js" as Styles
ShellRoot {
  id: shell
  QtObject {
    id: mock
    property string style: "groove"
    property real energy: 0.9
    property int bpm: 120
    property int drive: 2
    signal beat(real aheadMs)
  }
  Dance { id: dance; music: mock }
  SpotifyDriver { id: driver; players: [] }
  property var cases: [
    ["Metallica", "Enter Sandman","metal"], ["Avicii","Levels","edm"],
    ["Miles Davis","So What","jazz"], ["Johann Sebastian Bach","Prelude","classical"],
    ["Air","Alone in Kyoto","ambient"], ["Daft Punk","Something","edm"],
    ["Air Supply","Title",""], ["Various","Symphony No. 5","classical"],
    ["Nina Simone","Song (Club Mix)","edm"], ["AC/DC","Thunderstruck","groove"]]
  Timer {
    id: test
    interval: 240
    running: true
    repeat: true
    property int idx: -1
    onTriggered: {
      if (idx >= 0) {
        console.log("MOVE",mock.style, dance.tilt, dance.lift, dance.lean, dance.lids)
        if (!dance.count || !isFinite(dance.tilt) || Math.abs(dance.tilt)<.05) throw Error("pose")
      } else {
        for (const row of shell.cases) {
          if (Styles.hint(row[0],row[1],"") !== row[2]) throw Error("style "+row[0])
        }
        const track = {isPlaying:true,dbusName:"org.mpris.MediaPlayer2.OmarchySpotify.instance4321",
                       trackArtist:"Metallica",trackTitle:"Test",metadata:{}}
        driver.players = [track]
        if (driver.pid !== "4321" || driver.style !== "metal") throw Error("MPRIS")
        const evt = {drive:1, bpm:97, fastBpm:194, fastHit:true, fastAhead:95, energy:.8, style:"groove"}
        driver.acceptFrame(evt)
        if (!driver.fastPulse || driver.drive !== 2 || driver.bpm !== 194) throw Error("fast metal")
        driver.preference = "edm"
        driver.acceptFrame(evt)
        if (driver.fastPulse || driver.drive || driver.bpm) throw Error("false intro pulse")
        driver.acceptFrame(Object.assign({},evt,{kick:true,bpm:122}))
        if (driver.drive !== 1 || driver.bpm !== 122) throw Error("EDM lost kick")
        driver.preference = "auto"
        driver.acceptFrame(Object.assign({},evt,{drive:0,fastBpm:0,fastHit:false}))
        if (driver.drive || driver.fastPulse) throw Error("breakdown")
        driver.players = [track,track]
        if (driver.pid) throw Error("ambiguous")
        driver.players = [Object.assign({},track,{isPlaying:false})]
        if (driver.pid) throw Error("pause")
        driver.players = [Object.assign({},track,{dbusName:"org.mpris.MediaPlayer2.firefox.instance4321"})]
        if (driver.pid) throw Error("firefox")
      }
      dance.active = false
      if (dance.count !== 0) throw Error("did not stop")
      if (++idx === 6) { console.log("PASS style, MPRIS, animation"); Qt.quit(); return }
      mock.style = ["metal","edm","jazz","classical","ambient","groove"][idx]
      dance.active = true
      dance.last = 0
      mock.beat(155)
    }
  }
}
