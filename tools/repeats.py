"""R4-171 step 32.4: lists that are word for word the same as an earlier one (row.same@1).

The game stores such a list as [row.same@1, time, session, actor, number of the full row]; OmniView/Journal/Store.lua
(Find, Get) writes and answers it. The archive keeps exactly what the game wrote; everything that reads rows by type goes
through here, so it sees a row of the original type with all its fields:

    full(rows)      iterates over rows with every repeat filled in
    Full(rows)      the same as a sequence (length, index, slices)
"""
from journal_archive import SEGMENT, require

SAME = "row.same@1"
# the same list as Store.REPEAT in OmniView/Journal/Store.lua (checked in tools/test_repeats.py)
REPEAT = frozenset("""client.settings@1 client.capabilities@1 diag.api@1 achievement.criteria@1 achievement.list@1
    statistic.list@1 progress.list@1 character.collection@1 character.bindings@2 character.actions@1 character.macros@1
    character.equipment@1 character.equipset@1 character.traits@1 character.spells@1 character.stats@1 item.tooltip@1
    item.sample@1 addon.integration@1 price.external@1 inspect.gear@1 inspect.talents@1 inspect.look@1 transmog.slots@1
    minimap.tracking@1 world.zone@1""".split())


def fill(row, target):
    require(target is not None and target[0] in REPEAT, "A repeated list points to no full list")
    return [target[0], *row[1:4], *target[4:]]


def full(rows):
    """Every row in order. The full lists are kept while reading: references only point backwards."""
    lists = {}
    for seq, row in enumerate(rows, 1):
        kind = row[0]
        if kind == SAME:
            row = fill(row, lists.get(row[4]))
        elif kind in REPEAT:
            lists[seq] = row
        yield row


class Full:
    """A sequence of rows with every repeat filled in; looks up the full list by its number."""
    def __init__(self, rows):
        self.rows, self.lists = rows, {}

    def __len__(self):
        return len(self.rows)

    def one(self, row):
        if row[0] != SAME:
            return row
        of = row[4]
        if of not in self.lists:
            if len(self.lists) >= 4000:
                self.lists.clear()
            self.lists[of] = self.rows[of - 1]
        return fill(row, self.lists[of])

    def __getitem__(self, key):
        if isinstance(key, slice):
            return [self.one(row) for row in self.rows[key]]
        return self.one(self.rows[key])

    def span(self, start, stop):
        for at in range(start, stop, SEGMENT):
            yield from self[at:min(stop, at + SEGMENT)]

    def __iter__(self):
        return self.span(0, len(self))


def types(catalog):
    """The catalog without the repeat type: what a reader of filled-in rows sees."""
    return {k: v for k, v in catalog.items() if k != SAME}
