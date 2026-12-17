"""Read the data set catalog (OmniView/Journal/Catalog.lua) as data and write DATENSATZKATALOG.md.

The catalog is the single description of all journal types (P6.1). This reader only accepts the
one-line C(...) and T(...) calls and the plain tables of that file; nothing is executed."""
import re
import sys
from pathlib import Path

# In the Companion build (PyInstaller) the catalog is bundled next to the program files.
ROOT = Path(getattr(sys, "_MEIPASS", "")) if getattr(sys, "frozen", False) else Path(__file__).resolve().parents[1]
SOURCE = ROOT / "OmniView" / "Journal" / "Catalog.lua"
TARGET = ROOT / "DATENSATZKATALOG.md"
ARG = re.compile(r'\s*(?:"((?:[^"\\]|\\.)*)"|(nil)|(-?\d+))\s*(?:,|$)')
LEVELS = {1: "kompakt", 2: "detailliert", 3: "vollständig"}


def args(text):
    out, pos = [], 0
    while pos < len(text):
        m = ARG.match(text, pos)
        if not m:
            raise ValueError("Katalogzeile nicht lesbar")
        out.append(m.group(1) if m.group(1) is not None else (None if m.group(2) else int(m.group(3))))
        pos = m.end()
    return out


def load(path=SOURCE):
    categories, order, types = {}, [], {}
    for line in path.read_text(encoding="utf-8").splitlines():
        m = re.match(r'^([CT])\((.*)\)\s*$', line)
        if not m:
            continue
        a = args(m.group(2))
        if m.group(1) == "C":
            cid, parent, de, en, dde, den = a
            categories[cid] = dict(id=cid, parent=parent, de=de, en=en, descDe=dde, descEn=den, children=[], types=[])
            if parent:
                categories[parent]["children"].append(cid)
            order.append(cid)
        else:
            kind, cat, level, flags, de, en, dde, den, tags = a
            types[kind] = dict(kind=kind, category=cat, level=level, flags=flags, de=de, en=en, descDe=dde,
                               descEn=den, tags=tags.split())
            categories[cat]["types"].append(kind)
    return categories, order, types


def render(categories, order, types):
    lines = ["# Datensatzkatalog", "",
             "Automatisch erzeugt aus `OmniView/Journal/Catalog.lua` mit `python -B tools/catalog_doc.py`. Nicht von Hand ändern.", "",
             f"{len(types)} Datensatztypen in {len(categories)} Kategorien. Profil: ab welchem Exportprofil der Typ standardmäßig enthalten ist. "
             "Merkmale: E technisch notwendig (nicht abschaltbar), P enthält Namen anderer Spieler, T enthält Spiel- oder Systemtext (nie Spielerchat), H hohes Datenvolumen.", ""]

    def walk(cid, depth):
        c = categories[cid]
        lines.append("#" * min(depth + 2, 6) + f" {c['de']} · {c['en']}")
        lines.append("")
        lines.append(c["descDe"])
        lines.append("")
        if c["types"]:
            lines.append("| Typ | Bezeichnung | Profil | Merkmale | Beschreibung |")
            lines.append("|---|---|---|---|---|")
            for kind in c["types"]:
                t = types[kind]
                lines.append(f"| `{kind}` | {t['de']} | {LEVELS[t['level']]} | {t['flags'] or '–'} | {t['descDe']} |")
            lines.append("")
        for child in c["children"]:
            walk(child, depth + 1)

    walk("all", 0)
    return "\n".join(lines).rstrip() + "\n"


def main(check=False):
    text = render(*load())
    if check:
        return TARGET.exists() and TARGET.read_text(encoding="utf-8") == text
    TARGET.write_text(text, encoding="utf-8", newline="\n")
    return True


if __name__ == "__main__":
    ok = main(check="--check" in sys.argv)
    print("aktuell" if ok else "veraltet: python -B tools/catalog_doc.py ausführen")
    sys.exit(0 if ok else 1)
