import sys
from pathlib import Path
import unittest
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from monitor import select_stream
from rhythm import Rhythm, RATE, HOP, FRAME_BYTES, np


def pulse(bpm, seconds=9, amplitude=.5, floor=0.):
    t = np.arange(RATE * seconds) / RATE
    phase = t % (60/bpm)
    v = amplitude * np.sin(2*np.pi*75*t) * np.exp(-phase*39) + floor*np.sin(2*np.pi*220*t)
    return np.stack((v,-v),axis=1).astype('<f4').reshape(-1, HOP, 2)


class Test(unittest.TestCase):
    def test_tempo(self):
        for bpm in (80, 96, 120, 128, 150, 175):
            with self.subTest(bpm=bpm):
                r = Rhythm()
                events = [ev for frame in pulse(bpm) if (ev := r.step(frame))]
                self.assertLessEqual(abs(r.bpm-bpm), 3, r.bpm)
                self.assertGreater(sum(e.get("hit",False) for e in events), bpm/10)
    def test_timing_with_offbeat_accents(self):
        for bpm in (96, 120, 127, 150, 175):
            with self.subTest(bpm=bpm):
                r = Rhythm()
                audio = pulse(bpm, 12)
                t = np.arange(RATE * 12)/RATE
                # Bright offbeats must not pull the head onto the hi-hat.
                hats = .13*np.sin(2*np.pi*3800*t)*np.exp(-((t+30/bpm)%(60/bpm))*60)
                audio += hats.reshape(-1,HOP,1)
                times = []
                for i, f in enumerate(audio):
                    event = r.step(f)
                    if i>200 and event and event['hit']:
                        times.append(i*20 + event['ahead'])
                period = 60000/bpm
                self.assertGreater(len(times), 8)
                self.assertLess(max(abs(np.diff(times)-period)), 28)
                self.assertLess(max(abs((v+period/2)%period-period/2) for v in times), 42)

    def test_fast_metal_subdivisions(self):
        t = np.arange(RATE*9)/RATE
        phase = (t+30/96) % (60/96)
        for name in ("snare", "hat", "steady", "quiet"):
            r = Rhythm()
            audio = pulse(96, 9, .4, .05)
            sound = (np.sin(2*np.pi*3700*t) if name == "hat"
                     else np.random.default_rng(57).normal(size=len(t)))
            if name != "steady":
                audio += (.25*sound*np.exp(-phase*32)).reshape(-1,HOP,1)
            if name == "quiet":
                audio *= .04
            times = []
            for i,frame in enumerate(audio):
                event = r.step(frame)
                if i > 150 and event and event["fastHit"]:
                    times.append(i*20 + event["fastAhead"])
            if name == "snare":
                self.assertGreaterEqual(len(times), 16)
                self.assertLess(max(abs(np.diff(times)-312.5)), 10)
                self.assertAlmostEqual(np.median(np.diff(times)), 312.5, delta=6)
            else:
                self.assertEqual(times, [], name)

    def test_edm_breakdown(self):
        for bpm in (120, 122, 128, 140):
            r = Rhythm()
            t = np.arange(26*RATE)/RATE
            # Continuous pad, kick with offbeat hats, breakdown, drop.
            phase = t % (60/bpm)
            half = (t+30/bpm) % (60/bpm)
            kick = .72*np.sin(2*np.pi*(60*phase-.5*np.exp(-50*phase)))*np.exp(-phase*17)
            hats = .10*np.random.default_rng(97).normal(size=len(t))*np.exp(-half*55)
            x = .07*np.sin(2*np.pi*221*t) + (hats+kick)*(((t>=4)&(t<12))|(t>=18))
            audio = np.stack((x,x),axis=1).astype('<f4').reshape(-1,HOP,2)
            for i, frame in enumerate(audio):
                e = r.step(frame)
                if e and (i<200 or 700<i<900):
                    self.assertFalse(e["kick"])
                if e and (450<i<600 or i>1150):
                    self.assertTrue(e["kick"])
                    self.assertLessEqual(abs(e["bpm"]-bpm),1)

    def test_sections(self):
        r = Rhythm()
        for amp, floor, expected in [(.01,.005,0),(.9,.18,1),(.009,.002,0), (0,.22,0)]:
            for frame in pulse(120,6,amp,floor): r.step(frame)
            self.assertEqual(r.drive, expected)
        # A sustained pattern of powerful accents must build before headbanging.
        r = Rhythm()
        r.grid.period = 25
        r.grid.origin = r.grid.tick-8
        r.grid.last_accent = r.grid.tick
        r.grid.history.extend([1.,.9,.1,.1,.1]*12)
        r.levels.extend([-24.]*60)
        r.expression()
        self.assertEqual(r.drive,1)
        for _ in range(3): r.expression()
        self.assertEqual(r.drive,2)
        r.levels.extend([-42.]*60)
        r.expression()
        self.assertEqual(r.drive,0)

    def test_dynamics(self):
        r = Rhythm()
        for sample in pulse(120, 2, .015, .005): r.step(sample)
        quiet = r.strength
        for sample in pulse(120, 2, .85, .16): r.step(sample)
        self.assertGreater(r.strength, quiet+.25)
        events = [r.step(bytes(FRAME_BYTES)) for _ in range(65)]
        self.assertEqual(events.count({'silent':True}),1)
        self.assertEqual(r.bpm,0)
        self.assertEqual(r.strength,0)
    def test_filters(self):
        good = dict(corked=False, properties={'application.process.binary':'omarchy-spotify-backend',
                                              'application.process.id':'123'})
        other = dict(corked=False, properties={'application.process.binary':'firefox',
                                               'application.process.id':'123'})
        self.assertIs(select_stream([good,other],123),good)
        self.assertIsNone(select_stream([good,good],123))
        self.assertIsNone(select_stream([good],124))
        self.assertIsNone(select_stream([other],123))
        self.assertIsNone(select_stream([dict(good,corked=True)],123))

if __name__ == '__main__': unittest.main()
