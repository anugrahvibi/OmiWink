"""Secondary metal pulse based on coincident attacks across frequency bands."""
from collections import deque
import numpy as np

P = np.arange(13.75,25.05,.1)  # 120..218 strokes/min
LAGS = P[:,None]*np.arange(1,7)


class FastPulse:
    def __init__(self):
        self.history = deque(maxlen=190)
        self.period = self.origin = 0.
        self.last = -1000
        self.sent = -1000
        self.candidate = 0.
        self.votes = 0

    def fit(self, tick, base):
        if len(self.history) < 90:
            return
        x = np.asarray(self.history)
        # Emphasise broadband attacks shared by kicks, snares and guitar,
        # suppress cymbal-only splashes and constant distortion.
        med = np.median(x, axis=0)
        peak = np.percentile(x, 92, axis=0)
        weights = np.clip((x-med)/(peak-med+.04),0,1.7)
        w = weights @ [.28,.31,.28,.13]
        w *= np.clip(3*(x[:,0]+x[:,1])/(x[:,2]+x[:,3]+.1), .03, 1.)
        if np.percentile(x[:,1:3].sum(axis=1),80) < .15:
            return
        if peak[0] < .1 or np.max(peak[1:]) < .25:
            return
        y = np.convolve(w,[.22,.56,.22],'same')
        y -= y.mean()
        r = np.correlate(y,y,'full')[len(y)-1:]
        if r[0] < 1e-6:
            return
        r /= r[0]
        corr = np.interp(LAGS, np.arange(len(r)),r,right=0.)
        scores = corr @ [1.,1.,.85,.75,.65,.55]
        # A matching half-speed kick is supporting evidence, never enough alone.
        if base:
            scores += .24*np.exp(-((P*2-base)/1.25)**2)
        if self.period:
            scores += .15*np.exp(-((P-self.period)/.65)**2)
        k = int(np.argmax(scores))
        p = P[k]
        phases = np.arange(0,p,.25)
        ages = phases[:,None] + p*np.arange(min(10,int(len(y)/p)))
        values = np.interp(ages,np.arange(len(y)),y[::-1],right=0.)
        j = int(values.sum(axis=1).argmax())
        peaks = values[j]
        good = peaks > max(.04, .23*y.std())
        # Require both odd and even hits. Repeated downbeats alone should
        # never make the character perform an imaginary extra stroke.
        if (scores[k] < .48 or good.mean() < .55 or not good[:3].any()
                or min(good[::2].mean(),good[1::2].mean()) < .36):
            return
        self.votes = self.votes + 1 if abs(self.candidate-p)<.85 else 1
        self.candidate = p
        if self.votes < 2:
            return
        origin = tick-phases[j]
        if self.period and abs(self.period-p) < .9:
            predicted = self.origin + round((origin-self.origin)/self.period)*self.period
            if abs(predicted-origin) < 3:
                origin = .5*origin + .5*predicted
                p = .5*self.period+.5*p
        self.origin,self.period,self.last = float(origin),float(p),tick

    def step(self,tick,flux,base):
        self.history.append(flux)
        if tick % 10 == 0:
            if tick-self.last>40:
                self.period = 0.
            self.fit(tick,base)
        if not self.period:
            return None
        remaining = (self.origin-tick)%self.period
        at = tick+remaining
        if remaining <= 7 and at-self.sent > .72*self.period:
            self.sent = at
            return remaining*20
        return None
