"""R4-171 step 32.3: which topic a game event belongs to. The table is the add-on's own (Journal/EventTopics.lua), so
the Companion and the game never disagree."""
from functools import lru_cache
from pathlib import Path
import re
import sys

from journal_archive import array
from savedvariables import Reader

ROOT = Path(getattr(sys, "_MEIPASS", Path(__file__).resolve().parents[1]))
# topic -> journal type, as in the add-on (checked in test_event_topics)
TYPES = {"aura": "combat.auraevent@1", "vitals": "combat.vitals@1", "spell": "combat.spellevent@1",
         "meter": "meter.event@1", "chat": "notice.chatevent@1",
         **{t: f"event.{t}@1" for t in ("fight", "unit", "pet", "character", "movement", "item", "look", "trade", "quest",
                                        "progress", "map", "pvp", "group", "input", "addon", "client")}}
KINDS = set(TYPES.values())
# Both forms in one type: a row with data is a block (as event.block@1), any other row one event (as event.raw@1)
FIELDS = ["event:text", "args:texts?", "n:int?", "skipped:int?", "anchor:ref?", "start:int?", "epoch:int?", "count:int?",
          "dict:texts?", "data:text?", "reason:text?"]


@lru_cache(maxsize=1)
def table():
    text = (ROOT / "OmniView" / "Journal" / "EventTopics.lua").read_text(encoding="utf-8")
    body = text.split("ns.EventTopics=", 1)[1].split("\n}\n", 1)[0] + "\n}\n"
    found = Reader("EventTopics=" + body).roots()["EventTopics"]
    return found["types"], [(re.compile(p), topic) for p, topic in (array(r, 2) for r in array(found["rules"], 9999))]


@lru_cache(maxsize=None)
def topic(event):
    return next((found for pattern, found in table()[1] if pattern.search(event)), None)


def kind(event):
    """The journal type the event is written as, or None (event.raw / event.block)."""
    return TYPES.get(topic(event))
