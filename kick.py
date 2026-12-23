"""Require repeated low-frequency impacts before leaving the EDM sway."""
from collections import deque


class KickPattern:
    def __init__(self):
        self.rises = deque(maxlen=180)
        self.locked = False
        self.period = 0.
        self.last_match = -1000

    def step(self, grid, rise, db):
        self.rises.append(rise)
        if grid.tick % 5:
            return self.locked
        p = grid.period
        if p and db > -40:
            phase = (grid.tick-grid.origin) % p
            # Test complete windows around four expected kicks. Strong bass
            # notes away from the grid should not turn the sway into a bounce.
            if phase < 2:
                phase += p
            history = list(reversed(self.rises))
            strength = max(2., 235*10**(db/20))
            impacts = []
            for i in range(4):
                age = round(phase + i*p)
                if age+2 < len(history):
                    impacts.append(max(history[age-2:age+3]) >= strength)
            if (sum(impacts) >= 3 and any(impacts[:2])) or (
                    self.locked and abs(self.period-p) < 1.5 and
                    sum(impacts) >= 2 and impacts[0]):
                self.period = p
                self.last_match = grid.tick
                self.locked = True
        if grid.tick-self.last_match > 28 or (p and abs(self.period-p) > 2):
            self.locked = False
        return self.locked
