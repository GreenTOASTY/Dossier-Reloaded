"""Own ability damage from completed official logs, in a separate private data add-on. Rows per minute, own
character, ability and own pet (1) or not (0), from combatlog_ingame.Summary."""
from pathlib import Path

from journal_archive import require
from journal_history import lua_bytes, publish
from private_lock import exclusive

FOLDER = "OmniView_CombatDamage"
DATA = "Damage.lua"
TOC = FOLDER + ".toc"
HEADER = b"-- Private OmniView ability damage. Data only, never publish.\n"
MANIFEST = (b"## Interface: 16001\n## Title: OmniView - Ability Damage\n"
            b"## Dependencies: OmniView\n## LoadOnDemand: 1\nDamage.lua\n")
MAX_ROWS = 150_000


def chunks(total):
    ordered = sorted(key for key in total.abilities if key[1])
    limited = len(ordered) > MAX_ROWS
    if limited:
        # Drop the entire boundary minute so a displayed minute is never only partly retained.
        excluded = ordered[-MAX_ROWS-1][0]
        ordered = [key for key in ordered[-MAX_ROWS:] if key[0] > excluded]
    yield HEADER + b"OmniViewCombatDamage={version=1,limited=" + (b"true" if limited else b"false") + b",spells={\n"
    for ident in sorted({key[2] for key in ordered} & total.spells.keys()):
        yield b"[%d]=" % ident + lua_bytes(total.spells[ident][1].encode("utf-8")) + b",\n"
    yield b"},rows={\n"
    for key in ordered:
        minute, guid, ident, pet = key
        yield b"{%d," % minute + lua_bytes(guid.encode("utf-8")) + b",%d,%d,%d,%d,%d},\n" % (
            ident, *total.abilities[key], pet)
    yield b"}}\n"


def write(addons, total):
    addons = Path(addons).resolve()
    require(addons.is_dir() and addons.name.casefold() == "addons", "AddOns folder missing")
    import game_data
    shared = game_data.shared(addons)
    folder = addons / (game_data.RESULTS if shared else FOLDER)
    if not total.abilities and not folder.exists():
        return None
    require(not folder.is_symlink() and not folder.is_junction(), "The damage folder is a link")
    folder.mkdir(exist_ok=True)
    lock = folder / ".publish.lock"
    require(not lock.is_symlink() and not lock.is_junction(), "The lock file is a link")
    with exclusive(lock):
        for name, prefix in ((DATA, HEADER),) if shared else ((DATA, HEADER), (TOC, MANIFEST)):
            path = folder / name
            require(not path.is_symlink(), "The damage file is a link")
            if path.exists():
                with path.open("rb") as file:
                    require(file.read(len(prefix)) == prefix, "Unknown file in the damage folder")
        if not shared:
            return publish(folder, DATA, TOC, chunks(total), manifest=MANIFEST)
        size = publish(folder, DATA, folder.name + ".toc", chunks(total),
                       manifest=game_data.manifest(addons, game_data.RESULTS, (DATA,)))
    game_data.retire(addons, FOLDER, DATA, HEADER)
    return size
