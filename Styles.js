.pragma library
// Local hints. Whole artist names avoid matching "Air" in "Air Supply".
// Strong track clues beat artist defaults. Signal features cover the rest.
const artists = {
  metal: "metallica|iron maiden|black sabbath|slayer|pantera|megadeth|tool|rammstein|slipknot|disturbed|judas priest|system of a down|motörhead|korn|gojira|opeth|nightwish|dream theater|sepultura|anthrax|avenged sevenfold|parkway drive|bring me the horizon|dethklok|lamb of god|sabaton|mastodon|linkin park|deftones|dio|ozzy osbourne|trivium|five finger death punch",
  edm: "avicii|deadmau5|skrillex|calvin harris|david guetta|tiësto|martin garrix|the chemical brothers|the prodigy|armin van buuren|above & beyond|faithless|rufus du sol|rüfüs du sol|fatboy slim|pendulum|underworld|darude|justice|eric prydz|flume|swedish house mafia|fisher|paul van dyk|orbital|deadmau5 & kaskade|fred again..|kaskade|zedd",
  jazz: "miles davis|john coltrane|bill evans|bill evans trio|ella fitzgerald|louis armstrong|thelonious monk|dave brubeck|the dave brubeck quartet|chet baker|oscar peterson|duke ellington|stan getz|diana krall|norah jones|billie holiday|nina simone|herbie hancock|charlie parker|art blakey|frank sinatra|benny goodman|count basie|esperanza spalding|keith jarrett|pat metheny|melody gardot|gregory porter|john coltrane quartet",
  classical: "yo-yo ma|lang lang|max richter|ludovico einaudi|hans zimmer|john williams|hilary hahn|glenn gould|vikingur olafsson|víkingur ólafsson|andré rieu|jóhann jóhannsson|yiruma",
  ambient: "air|brian eno|boards of canada|tycho|bonobo|zero 7|sigur rós|moby|massive attack|portishead|enya|nils frahm|jean-michel jarre|vangelis|tangerine dream|the orb|brian eno & harold budd|thievery corporation|the xx",
  groove: "ac/dc|led zeppelin|queen|pink floyd|pearl jam|nirvana|foo fighters|the rolling stones|the beatles|dire straits|fleetwood mac|red hot chili peppers|stevie wonder|prince|james brown|chic|earth, wind & fire|the police|the doors|the cure|the who|inxs|cold chisel|midnight oil|eagles|david bowie"
}

function hint(artist, title, album) {
  const a = String(artist || "").toLowerCase()
  const track = String(title || "").toLowerCase()
  const text = track + " " + String(album || "").toLowerCase()
  if (/\b(edm|house mix|techno|dubstep|drum and bass|trance mix|club mix|rave mix)\b/.test(text)) return "edm"
  if (/\b(sonata|concerto|symphony no|opus|bwv|symphonie|étude|adagio|string quartet)\b/.test(track)
      || /\b(mozart|bach|brahms|beethoven|debussy|chopin|schubert|schumann|rachmaninov|rachmaninoff|tchaikovsky|mahler|vivaldi|philharmonic|symphony orchestra|orchester|handel|satie|dvořák|shostakovich|puccini|pavarotti|chamber orchestra)\b/.test(a)) return "classical"
  if (/\b(jazz|bebop|bossa nova|swing jazz)\b/.test(text) || /\bjazz\b/.test(a)) return "jazz"
  if (/\b(black metal|heavy metal|death metal|metalcore|thrash metal)\b/.test(text)) return "metal"
  if (/\b(ambient|chillout|acoustic version|unplugged)\b/.test(text)) return "ambient"
  if (a === "daft punk") return /random access memories/.test(text) ? "groove" : "edm"
  const names = [a].concat(a.split(/, |; | feat\. | & /))
  for (const style in artists) {
    const list = artists[style].split("|")
    for (const name of names) if (list.indexOf(name.trim()) >= 0) return style
  }
  return ""
}
