"""Topic of a state query, from the add-on's own table (OmniView/Journal/StateTopics.lua, R4-171 step 32.2)."""
from functools import lru_cache
from pathlib import Path
import re
import sys

from journal_archive import array
from savedvariables import Reader

ROOT = Path(getattr(sys, "_MEIPASS", Path(__file__).resolve().parents[1]))
PREFIX = "query."
TOPICS = ("spell", "aura", "item", "tooltip", "look", "trade", "quest", "progress", "character", "map", "pvp", "group",
          "unit", "performance", "client")
KINDS = {f"{PREFIX}{t}@1" for t in TOPICS}      # as in the add-on (checked in test_state_topics)
# Both forms in one type: a row with data is a block (as state.block@1), any other row one answer (as state.raw@1)
FIELDS = ["name:text?", "values:texts?", "n:int?", "reason:text?", "epoch:int?", "count:int?", "names:texts?",
          "dict:texts?", "data:text?"]


@lru_cache(maxsize=1)
def table():
    text = (ROOT / "OmniView" / "Journal" / "StateTopics.lua").read_text(encoding="utf-8")
    body = text.split("ns.StateTopics=", 1)[1].split("\n}\n", 1)[0] + "\n}\n"
    found = Reader("StateTopics=" + body).roots()["StateTopics"]

    def rules(key):
        return [(re.compile(p), topic) for p, topic in (array(r, 2) for r in array(found[key], 9999))]
    spaces = {s: topic for topic, names in found["spaces"].items() for s in names.split()}
    return rules("before"), spaces, rules("rules")


@lru_cache(maxsize=None)
def topic(name):
    """Topic of a query name without its argument, or None."""
    before, spaces, rules = table()
    for pattern, found in before:
        if pattern.search(name):
            return found
    space = re.match(r"(\w+)\.", name, re.ASCII)
    if space and space[1] in spaces:
        return spaces[space[1]]
    return next((found for pattern, found in rules if pattern.search(name)), None)


def kind(name):
    """The journal type its answers are written as, or None (state.raw / state.block; the damage meter has its own)."""
    found = topic(name)
    return f"{PREFIX}{found}@1" if found and found != "meter" else None
