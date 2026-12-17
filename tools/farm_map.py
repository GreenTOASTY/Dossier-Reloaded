"""Private farm values for OmniView's load-on-demand map source."""
import math
from pathlib import Path
from tempfile import NamedTemporaryFile

from journal_archive import require
from journal_history import name_text
from private_lock import exclusive

FOLDER = "OmniView_FarmValues"
DATA = "FarmValues.lua"
TOC = FOLDER + ".toc"
HEADER = b"-- Private OmniView farm values. Data only, never publish.\n"
MANIFEST = (b"## Interface: 16001\n## Title: OmniView - Farm Values\n"
            b"## Dependencies: OmniView\n## LoadOnDemand: 1\nFarmValues.lua\n")


def records(db):
    """Use exactly the historical prices and FIFO portions from the full local export."""
    return db.execute("""
        SELECT acquired, actor, item, map, x, y, quantity, sold_quantity, open_sale_quantity,
               priced_sale_quantity, historical_market_copper, observed_net_copper,
               sale_quantity_after_assumed_return
        FROM farm_loot_values
        WHERE acquired IS NOT NULL AND actor IS NOT NULL AND item IS NOT NULL
        ORDER BY acquired, origin
    """).fetchall()


def number(value):
    if value is None:
        return b"nil"
    require(type(value) in (float, int) and math.isfinite(value), "Invalid map value")
    return repr(value).encode("ascii")


def chunks(streams):
    yield HEADER + b"OmniViewFarmValues={version=1,streams={\n"
    for stream, rows in sorted(streams.items()):
        yield b"[" + name_text(stream) + b"]={\n"
        for row in rows:
            yield b"{" + b",".join(map(number, row)) + b"},\n"
        yield b"},\n"
    yield b"}}\n"


def atomic_file(target, parts, game_closed):
    temp = None
    try:
        with NamedTemporaryFile(prefix=".farm-values-", dir=target.parent, delete=False) as handle:
            temp = Path(handle.name)
            handle.writelines(parts)
        require(game_closed(), "WoW is running")
        temp.replace(target)
    finally:
        if temp is not None:
            temp.unlink(missing_ok=True)


def publish(addons, streams, *, game_closed):
    """Publish one complete, account-scoped snapshot after the game is closed."""
    require(game_closed(), "WoW is running")
    addons = Path(addons).resolve()
    require(addons.is_dir() and addons.name.casefold() == "addons", "AddOns folder missing")
    import game_data
    shared = game_data.shared(addons)
    folder = addons / (game_data.RESULTS if shared else FOLDER)
    require(not folder.is_symlink() and not folder.is_junction(), "The farm value folder is a link")
    folder.mkdir(exist_ok=True)
    data, toc = folder / DATA, folder / TOC
    lock = folder / ".publish.lock"
    require(not lock.is_symlink() and not lock.is_junction(), "The lock file is a link")
    with exclusive(lock):
        for path, prefix in ((data, HEADER),) if shared else ((data, HEADER), (toc, MANIFEST)):
            require(not path.is_symlink(), "The farm value file is a link")
            if path.exists():
                with path.open("rb") as file:
                    require(file.read(len(prefix)) == prefix, "Unknown file in the farm value folder")
        atomic_file(data, chunks(streams), game_closed)
        if shared:
            game_data.refresh(addons, game_data.RESULTS)
        elif not toc.exists():
            atomic_file(toc, (MANIFEST,), game_closed)
    if shared:
        game_data.retire(addons, FOLDER, DATA, HEADER)
