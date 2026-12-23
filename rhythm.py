"""Streaming music features. No file, network, or device access."""
from collections import deque
import math
import numpy as np
from beat import BeatGrid
from fast import FastPulse
from kick import KickPattern

RATE = 16000
HOP = 320  # 20 ms of interleaved stereo
FRAME_BYTES = HOP * 8
WINDOW = np.hanning(2 * HOP).astype('f')
BOUNDS = [1, 6, 14, 40, 88, 170]


class Rhythm:
    def __init__(self):
        self.prev = np.zeros((HOP, 2), 'f')
        self.spectrum = np.zeros(HOP + 1)
        self.flux = deque(maxlen=50)
        self.grid = BeatGrid()
        self.kicks = KickPattern()
        self.typical = -90.
        self.fast = FastPulse()
        self.fast_strength = 0
        self.history = deque(maxlen=300)
        self.t = self.bpm = self.quiet = 0
        self.style = 'groove'
        self.pending = ''
        self.votes = 0
        self.strength = 0.
        self.levels = deque(maxlen=60)
        self.reference = -60.
        self.drive = self.rising = 0

    def expression(self):
        # The artist picks a style. Only a sustained, accented passage can
        # earn full force. Fall back quickly when the riff drops away.
        if len(self.levels) < 50 or not self.grid.period:
            self.rising = self.drive = 0
            return
        typical = float(np.percentile(self.levels, 70))
        accents = np.asarray(self.grid.history)[-60:]
        strong = np.count_nonzero(accents > .4)
        # Check the last two expected kicks against fresh evidence instead
        # of carrying the old grid across a breakdown.
        phase = (self.grid.tick-self.grid.origin) % self.grid.period
        ages = phase + self.grid.period*np.arange(3)
        support = [max(accents[::-1][max(0,round(age)-3):round(age)+4], default=0.)
                   for age in ages if 2 <= age < len(accents)-1]
        if (typical < max(-37., self.reference-8.) or not support
                or max(support) < .32 or self.grid.tick-self.grid.last_accent > 35):
            self.drive = self.rising = 0
            return
        sustained = (typical >= max(-31., self.reference-4.)
                     and strong >= (7 if self.drive == 2 else 9)
                     and max(support) > .65 and np.mean(accents) > .14)
        self.rising = min(4, self.rising+1) if sustained else max(0, self.rising-2)
        self.drive = 2 if self.rising >= 3 else 1

    def pulse(self, bass, accent, bands=(0., 0., 0., 0.), rise=0.):
        ahead = self.grid.step(bass, accent)
        self.bpm = round(3000/self.grid.period) if self.grid.period else 0
        if self.t % 6 == 0 or not self.bpm:
            self.expression()
        # Keep the original grid for other styles. The metal routine may
        # select the faster grid only while the passage is driving it.
        extra = self.fast.step(self.t, bands, self.grid.period)
        if self.t % 6 == 0:
            recent = np.asarray(self.levels)
            typical = float(np.percentile(recent, 70))
            self.typical = typical
            self.reference = max(typical, self.reference - .06)
            attacks = np.asarray(self.grid.history)[-60:]
            energetic = (self.fast.period and typical >= max(-31., self.reference-4.)
                         and np.mean(attacks) > .11 and np.count_nonzero(attacks>.32) >= 5
                         and self.t-self.grid.last_accent <= 22)
            self.fast_strength = min(5,self.fast_strength+1) if energetic else max(0,self.fast_strength-2)
        kick = self.kicks.step(self.grid, rise, self.typical)
        fast = (self.fast_strength >= 3 and self.fast.period > 0
                and (not self.bpm or 3000/self.fast.period >= self.bpm * .94))
        if ahead is not None or (fast and extra is not None) or (not self.quiet and self.t % 6 == 0):
            return {'kick': kick, 'hit': ahead is not None, 'ahead': ahead or 0.,
                    'fastBpm': round(3000/self.fast.period) if fast else 0,
                    'fastHit': bool(fast and extra is not None), 'fastAhead': extra or 0.,
                    'drive': self.drive, 'energy': round(self.strength, 3), 'bpm': self.bpm, 'style': self.style}

    def classify(self):
        # These are movement suggestions for untagged music, not a genre ID.
        h = np.asarray(self.history)
        bass, mid, treble, density, db = h.mean(axis=0)
        spread = h[:, 4].std()
        if self.bpm >= 100 and bass > .32:
            return 'edm'
        if mid > .40 and treble > .09 and density > .20 and spread < 6:
            return 'metal'
        if not self.bpm and treble < .10:
            return 'classical' if spread > 3 else 'ambient'
        if 0 < self.bpm < 112 and mid > .25:
            return 'jazz'
        return 'groove'

    def step(self, data):
        samples = np.frombuffer(data, '<f4').reshape(HOP, 2)
        level = float(np.mean(samples*samples))
        if not math.isfinite(level) or level < 1e-7:
            self.levels.append(-90.)
            self.quiet += 1
            # Preserve elapsed time across gaps in staccato music. Dropping
            # quiet frames would make a sparse kick pattern sound faster.
            if self.quiet >= 48:
                if self.quiet == 48:
                    self.__init__()
                    self.quiet = 48
                return None
            self.t += 1
            self.prev = np.zeros((HOP, 2), 'f')
            self.spectrum.fill(0)
            self.strength *= .96
            self.flux.append(0.)
            if self.quiet == 34:
                return {'silent': True}
            event = self.pulse(0., 0.)
            return event if self.quiet < 34 else None
        self.quiet = 0
        self.t += 1
        # Magnitudes before mixing so opposite-phase channels cannot cancel.
        frames = np.concatenate((self.prev, samples))
        self.prev = samples
        spec = np.abs(np.fft.rfft(frames.T * WINDOW)).mean(axis=0)
        bands = np.add.reduceat(spec, BOUNDS)
        bands /= max(1e-6, float(bands.sum()))
        diff = np.maximum(spec - self.spectrum, 0)
        novelty = float((diff[1:].sum() + 2*diff[1:7].sum()) / (spec[1:].sum() + .1))
        self.spectrum = spec
        baseline = sum(self.flux) / max(1, len(self.flux))
        self.flux.append(novelty)
        accent = max(0., novelty - max(.16, baseline * 1.38))
        db = 10*math.log10(level)
        self.levels.append(db)
        self.history.append((bands[0], bands[2]+bands[3], bands[4]+bands[5],
                             float((spec > spec.max()*.035).mean()), db))
        if self.t % 50 == 0:
            candidate = self.classify()
            self.votes = self.votes + 1 if self.pending == candidate else 1
            self.pending = candidate
            if self.votes >= 3:
                self.style = candidate
        # Smooth intensity but attack faster than release. Retain a quiet intro.
        target = max(0., min(1., (db+48)/36))
        self.strength += (.35 if target > self.strength else .055)*(target-self.strength)
        return self.pulse(float(np.linalg.norm(spec[1:6])), accent,
                          (diff[1:6].sum(), diff[6:45].sum(), diff[45:180].sum(), diff[180:].sum()),
                          float(diff[1:5].sum()))
