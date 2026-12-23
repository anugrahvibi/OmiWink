#!/usr/bin/env python3
"""Optional local check: isolated PipeWire, no hardware, no live session changes."""
# Adapted from FreeRDP VU. See LICENSE-FreeRDP-VU.
import json, os, queue, struct, subprocess, sys, tempfile, threading, time
from pathlib import Path

binary = str(Path(__file__).resolve().parents[1]/'monitor.py')
with tempfile.TemporaryDirectory(prefix='omiwink-test-') as directory:
    root = Path(directory)
    env = {**os.environ, 'XDG_RUNTIME_DIR': directory, 'PIPEWIRE_RUNTIME_DIR': directory,
           'PULSE_RUNTIME_PATH': str(root/'pulse'), 'PULSE_SERVER': 'unix:'+str(root/'pulse/native'),
           'XDG_CONFIG_HOME': str(root/'config'), 'XDG_STATE_HOME': str(root/'state'), 'XDG_CACHE_HOME': str(root/'cache')}
    env.pop('PIPEWIRE_CONFIG_DIR', None); env.pop('PIPEWIRE_CONFIG_NAME', None)
    conf = root/'config/wireplumber/wireplumber.conf.d'; conf.mkdir(parents=True)
    (conf/'test.conf').write_text('wireplumber.profiles = { main = { monitor.alsa = disabled monitor.bluez = disabled monitor.bluez-midi = disabled monitor.v4l2 = disabled monitor.libcamera = disabled } }')
    procs = []; output = queue.Queue(); report = []
    log = open(root/'server.log', 'w')
    def start(args, **kwargs):
        p = subprocess.Popen(args, env=env, stderr=log, start_new_session=True, **kwargs); procs.append(p); return p
    def stop(p):
        if p.poll() is None:
            p.terminate()
            try: p.wait(timeout=3)
            except subprocess.TimeoutExpired: p.kill(); p.wait()
    def server():
        p = start(['pipewire', '-c', str(Path(__file__).with_name('isolated-pipewire.conf').resolve())], stdout=log)
        for _ in range(40):
            result = subprocess.run(['pactl', 'info'], env=env, capture_output=True, timeout=2)
            if result.returncode == 0: return p
            time.sleep(.1)
        raise RuntimeError('Isolated server did not become ready')
    import math
    wave = [math.sin(2*math.pi*j/48) for j in range(48)]
    def player(name, value, binary_name):
        state = [value]
        p = start(['pacat', '-p', '--device=vu-test', '--format=float32le', '--rate=48000', '--channels=2', '--latency-msec=40', '--client-name='+name, '--property=application.process.binary='+binary_name, '--property=application.process.id=31415'], stdin=subprocess.PIPE, stdout=log)
        def feed():
            try:
                while p.poll() is None:
                    # Opposite-phase stereo at 1 kHz.
                    p.stdin.write(b''.join(struct.pack('<ff', state[0]*v, -state[0]*v) for v in wave)*100); p.stdin.flush()
            except (BrokenPipeError, OSError): pass
            finally:
                try: p.stdin.close()
                except (BrokenPipeError, OSError): pass
        threading.Thread(target=feed, daemon=True).start()
        return p, state
    def expect(label, predicate, timeout=7):
        deadline = time.monotonic()+timeout
        while time.monotonic() < deadline:
            try: r = output.get(timeout=.3)
            except queue.Empty: continue
            if predicate(r):
                report.append({'check': label, 'result': r}); print(json.dumps(report[-1]), flush=True); return r
        raise AssertionError(label)
    try:
        srv = server()
        manager = start(['dbus-run-session', '--', 'wireplumber'], stdout=log)
        time.sleep(.8)
        background, _ = player('Browser', .9, 'firefox')
        first, level = player('Spotify', .04, 'omarchy-spotify-backend')
        time.sleep(.25)
        proc = start([sys.executable, '-B', binary, '31415'], stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        def read():
            for line in proc.stdout:
                output.put(json.loads(line))
        threading.Thread(target=read, daemon=True).start()
        expect('Spotify isolated against loud browser, opposite stereo', lambda e: .35 < e.get('energy',0) < .55)
        level[0] = 0.
        expect('Silence even with loud browser', lambda e: e.get('silent'))
        time.sleep(.4)
        assert output.empty()
        level[0] = .35
        expect('Energy follows music', lambda e: e.get('energy',0) > .8)
        proc.stdin.write(b'reset\n')
        proc.stdin.flush()
        expect('Track reset', lambda e: e.get('silent'))
        expect('Resumes', lambda e: e.get('energy',0) > .8)
        second, _ = player('Spotify', .08, 'omarchy-spotify-backend')
        expect('Ambiguous stream stops capture', lambda e: e.get('silent'))
        time.sleep(.4)
        assert output.empty()
        stop(first)
        expect('New stream detected', lambda e: .55 < e.get('energy',0) < .7)
        stop(second)
        # Removing a monitored input can also close parec, in which case
        # SpotifyDriver clears state on exit and retries while still playing.
        time.sleep(.6)
        if proc.poll() is None:
            expect('Stream loss', lambda e: e.get('silent'))
            proc.stdin.close()
            proc.wait(timeout=3)
        assert proc.returncode == 0
        print('PASS: isolated PipeWire')
    except Exception:
        log.flush()
        print((root/'server.log').read_text()[-1500:], file=sys.stderr)
        raise
    finally:
        for p in reversed(procs): stop(p)
        log.close()
