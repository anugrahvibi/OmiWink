"""Find a repeating pulse and schedule the next downstroke on the audio clock."""
from collections import deque
import numpy as np

# Frame units are 20 ms. Fractional periods avoid drift on non-integer BPM.
PERIODS = np.arange(15.5, 46.1, .1)
LAGS = PERIODS[:, None] * np.arange(1, 6)
WEIGHTS = np.array([1., .85, .7, .55, .45])


class BeatGrid:
    def __init__(self):
        self.history = deque(maxlen=350)
        self.tick = 0
        self.period = 0.
        self.origin = 0.
        self.last_fit = -1000
        self.sent = -1000
        self.bass_avg = 0.
        self.last_bass = 0.
        self.last_accent = -1000

    def fit(self):
        x = np.array(self.history)
        if len(x) < 68 or x.max() < .08:
            return
        # Emphasise periodic attacks, with tolerance for neighbouring bins.
        y = np.convolve(x, [.23, .54, .23], mode='same')
        y -= y.mean()
        r = np.correlate(y, y, 'full')[len(y)-1:]
        if r[0] < 1e-6:
            return
        r /= r[0]
        corr = np.interp(LAGS, np.arange(len(r)), r, right=0.)
        scores = corr @ WEIGHTS
        scores[LAGS[:,0] * 2.7 > len(x)] = 0
        if self.period:
            scores *= 1 + .18*np.exp(-((PERIODS-self.period)/1.6)**2)
        best = int(np.argmax(scores))
        if scores[best] < .49 or corr[best,0] < .10:
            return
        period = PERIODS[best]
        # Find the phase with the strongest repeated support. Subdivisions
        # (e.g. hi-hats) must not reset the clock after it has locked.
        phases = np.arange(0, period, .25)
        cycles = np.arange(min(16, int(len(x)/period)))
        ages = phases[:,None] + period*cycles
        values = np.interp(ages, np.arange(len(y)), y[::-1], right=0.)
        support = values.sum(axis=1)
        if self.period and abs(self.period-period)<1.8:
            delta = (self.tick-self.origin-phases+period/2)%period-period/2
            support *= 1 + .30*np.exp(-(delta/2)**2)
        j = int(np.argmax(support))
        if np.count_nonzero(values[j] > .12*y.max()) < max(3, len(cycles)*.45):
            return
        anchor = self.tick-phases[j]
        if self.period and abs(self.period-period) < 1.8:
            predicted = self.origin + round((anchor-self.origin)/self.period)*self.period
            if abs(predicted-anchor) < 3:
                anchor = .6*predicted + .4*anchor
                period = .6*self.period + .4*period
        self.origin, self.period, self.last_fit = float(anchor), float(period), self.tick

    def step(self, bass, accent):
        self.tick += 1
        # Low-band attacks carry more weight than bright offbeat transients.
        rise = max(0., bass-self.last_bass)
        kick = min(2., rise / (.08+self.bass_avg))
        self.bass_avg += .05*(bass-self.bass_avg)
        self.last_bass = bass
        value = kick + .55*min(1., accent)
        self.history.append(value)
        if value > .18:
            self.last_accent = self.tick
        if self.tick % 10 == 0:
            self.fit()
        if self.tick-self.last_fit > 50 or self.tick-self.last_accent > 42:
            self.period = 0.
        if self.period:
            # Schedule exactly once per pulse, about 180 ms early. The QML
            # downstroke ends at the predicted kick instead of starting then.
            remaining = (self.origin-self.tick) % self.period
            at = self.tick + remaining
            if remaining <= 10 and at-self.sent > .68*self.period:
                self.sent = at
                return float(remaining*20)
        elif value > .48 and self.tick-self.sent >= 15:
            # While acquiring phase, respond directly to strong onsets only.
            self.sent = self.tick
            return 0.
        return None
