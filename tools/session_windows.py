"""Match official log times to observed journal session intervals. Times are local epoch ms."""
from bisect import bisect_right


def extend(spans, event):
    """Widen the observed first and last second of the event's session."""
    if event.time is None:
        return
    sid = event.seq if event.kind == "session.started@1" else event.session
    if sid:
        lo, hi = spans.get(sid, (event.time, event.time))
        spans[sid] = min(lo, event.time), max(hi, event.time)


class SessionWindows:
    def __init__(self, events=(), spans=None):
        spans = {} if spans is None else spans
        for event in events:
            extend(spans, event)
        # Whole-second journal times may overlap at a reload. Ambiguous seconds remain unassigned.
        boundaries = {}
        for sid, (lo, hi) in spans.items():
            for at, entering in ((lo * 1000, True), ((hi + 1) * 1000, False)):
                boundaries.setdefault(at, []).append((sid, entering))
        self.bounds = spans
        self.times = sorted(boundaries)
        self.sessions = []
        active = set()
        for at in self.times:
            for sid, entering in boundaries[at]:
                if entering:
                    active.add(sid)
                else:
                    active.discard(sid)
            self.sessions.append(next(iter(active)) if len(active) == 1 else None)

    def at(self, milliseconds):
        i = bisect_right(self.times, milliseconds) - 1
        return self.sessions[i] if i >= 0 else None
