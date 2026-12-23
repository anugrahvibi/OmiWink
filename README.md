![OmiWink — A tiny face that follows your cursor in the Omarchy bar](preview.png)

OmiWink lives in your Omarchy bar. Move your mouse and its eyes follow the direction of travel. Pause for a few seconds and you might catch it giggling, stretching or taking a nap.

## Install

You'll need Omarchy’s Quattro shell, Hyprland and Python 3.

```sh
omarchy plugin add https://github.com/anugrahvibi/OmiWink.git --enable
```

## Meet OmiWink

![Five illustrated expressions showing a sideways glance, a wink, a giggle, a nap and a sway](images/expressions.png)

OmiWink shuffles through **25 idle animations** before repeating one. Move the pointer mid-dance and the eyes ease back into tracking. Blinks and occasional double blinks run on their own rhythm.

### Say hello

![A pointer approaches the face from the right. OmiWink looks over, tilts its head and winks.](images/hover.png)

Hover over the face to get a greeting. Move away and come back to cycle through **four greetings**, including a sparkling smile and a little head tilt. No click needed.

### Match your bar

![Illustrated Omarchy bars showing OmiWink in midnight, cream and evergreen color schemes](images/bar.png)

The face uses your bar’s foreground color and the eyes use its background. OmiWink also respects Omarchy’s reduced motion setting.

*The illustrations show the plugin’s expressions at a larger scale. The actual face is 18 logical pixels wide on your primary display.*

## How it works

A small Python process reads cursor coordinates from Hyprland’s local IPC socket and passes them to the QML widget. It samples up to 60 times per second during movement, drops to 8 between movements and pauses when Omarchy reports the session is idle.

OmiWink stores no cursor history and sends no data over the network. Like other Omarchy plugins, it runs with your user permissions outside a sandbox. It requires no elevated privileges or extra system services.

## Optional music reactions

Music reactions default to **off**. Choose **auto** under **Dance style** in
the bar widget settings to enable them. The eyes still follow the cursor.
Strong metal passages trigger headbanging, EDM sways until a steady kick
arrives, and jazz and classical tracks get gentler motion. Tempo and genre
are estimates. Left-click to cycle styles for the current track and
right-click to return to your setting.

This option requires local Omarchy Spotify (`omarchy-spotify-backend`),
Python 3 with NumPy, and PipeWire with PulseAudio compatibility, `pactl`
and `parec`. The widget matches the MPRIS player to one playback stream
and analyses it in memory. If it cannot identify that stream it stays idle.
It never falls back to a microphone or the desktop mix. There is no Spotify
Web API or SDK, audio storage, network upload or playback control.

## Remove

```sh
omarchy plugin disable anugrahvibi.omiwink
omarchy plugin remove anugrahvibi.omiwink
```

## Validate locally

Run these commands from the repository root on Omarchy.

```sh
omarchy plugin validate .
qmllint -I "$OMARCHY_PATH/shell" *.qml
python3 -B tests/test_rhythm.py
python3 -B tests/isolation.py
bash tests/smoke.sh style
bash tests/smoke.sh sway
# The next two checks require music playing locally in Omarchy Spotify.
bash tests/smoke.sh live
bash tests/smoke.sh widget
```

## License

[MIT](LICENSE)
