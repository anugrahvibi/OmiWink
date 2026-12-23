#!/usr/bin/env python3
"""Read only the playback stream of the selected local Omarchy Spotify process."""
import os
os.environ['OPENBLAS_NUM_THREADS'] = '1'
import json
import selectors
import signal
import subprocess as sp
import sys
import time
from rhythm import Rhythm, FRAME_BYTES


def rows(kind):
    return json.loads(sp.check_output(['pactl', '-f', 'json', 'list', kind],
                                     timeout=2, stderr=sp.DEVNULL))


def select_stream(inputs, pid):
    matches = [i for i in inputs if not i.get('corked', True)
               and i['properties'].get('application.process.binary') == 'omarchy-spotify-backend'
               and i['properties'].get('application.process.id') == str(pid)]
    return matches[0] if len(matches) == 1 else None


def find_stream(pid):
    item = select_stream(rows('sink-inputs'), pid)
    if item:
        for sink in rows('sinks'):
            if item['sink'] == sink['index'] and sink.get('monitor_source', '').endswith('.monitor'):
                return item['index'], sink['monitor_source']
    return None


def emit(event):
    print(json.dumps(event, separators=(',', ':')), flush=True)


def stop(proc):
    if proc is not None:
        if proc.poll() is None:
            proc.terminate()
            try:
                proc.wait(timeout=.6)
            except sp.TimeoutExpired:
                proc.kill()
                proc.wait()
        proc.stdout.close()


def monitor(pid):
    watcher = recorder = None
    target = None
    verify = None
    check = 0
    tag = 'OmiWink-' + str(os.getpid())
    sel = selectors.DefaultSelector()
    try:
        sel.register(sys.stdin, selectors.EVENT_READ, 'control')
        watcher = sp.Popen(['pactl', 'subscribe'], stdout=sp.PIPE, env={**os.environ, 'LC_ALL':'C'})
        sel.register(watcher.stdout, selectors.EVENT_READ, 'watch')
        while True:
            now = time.monotonic()
            if now >= check:
                new = find_stream(pid)
                check = now + (15 if new else 2)
                if target != new:
                    if recorder:
                        sel.unregister(recorder.stdout)
                        stop(recorder)
                        recorder = None
                    target, verify = new, None
                    emit({'silent': True})
                    if target:
                        index, device = target
                        recorder = sp.Popen(['parec', '--raw', '--monitor-stream='+str(index),
                            '--device='+device, '--format=float32le', '--channels=2', '--rate=16000',
                            '--latency-msec=40', '--client-name='+tag], stdout=sp.PIPE)
                        sel.register(recorder.stdout, selectors.EVENT_READ, 'music')
                        verify = time.monotonic() + .18
                        rhythm, buf = Rhythm(), b''
            if verify and time.monotonic() >= verify:
                # Reject a server that ignored the per-stream selector. Never
                # process samples from a mixed output, default source or mic.
                props = [r['properties'] for r in rows('source-outputs')
                         if r['properties'].get('application.name') == tag]
                if (len(props) != 1 or props[0].get('target.object') != str(target[0])
                        or props[0].get('stream.capture.sink') != 'true'
                        or find_stream(pid) != target):
                    return 2
                verify = None
            timeout = max(0., min(check, verify or check) - time.monotonic())
            for key, _ in sel.select(timeout):
                data = os.read(key.fd, 16384)
                if not data:
                    return 0
                if key.data == 'control':
                    rhythm, buf = Rhythm(), b''
                    emit({'silent': True})
                    check = 0
                elif key.data == 'watch':
                    if b'sink-input' in data or b' on sink ' in data:
                        check = min(check, time.monotonic() + .08)
                elif not verify:
                    buf += data
                    while len(buf) >= FRAME_BYTES:
                        event = rhythm.step(buf[:FRAME_BYTES])
                        buf = buf[FRAME_BYTES:]
                        if event:
                            if event.get('hit') or event.get('fastHit'):
                                # Correct for queued PCM and the FFT window centre.
                                queued_ms = 20 * len(buf) / FRAME_BYTES
                                for field in ('ahead', 'fastAhead'):
                                    event[field] = max(0., event[field] - queued_ms - 20)
                            emit(event)
    finally:
        sel.close()
        stop(recorder)
        stop(watcher)


def finish(*_):
    raise SystemExit(0)


if __name__ == '__main__':
    signal.signal(signal.SIGTERM, finish)
    try:
        sys.exit(monitor(int(sys.argv[1])))
    except (BrokenPipeError, KeyboardInterrupt):
        pass
    except (OSError, sp.SubprocessError, ValueError, KeyError) as exc:
        print('OmiWink audio unavailable:', exc, file=sys.stderr)
        sys.exit(1)
