"""R4-114 (owner 14.12.2026): problems, suggestions, logs and crash reports to the developer in one or two clicks,
without an account. The add-on cannot send anything; the Companion builds one small text, shows exactly these
bytes and sends them only after the click. No names, no paths, no journal data."""
import json
import os
import platform
import re
from datetime import datetime
from pathlib import Path

import applog
from report_delivery import MAX_DIAGNOSTIC_BYTES as MAX_BYTES

# The receiver the developer set up (a form service that accepts JSON, e.g. Formspree). Empty: nothing can be
# sent, the Companion saves the text as a file instead. companion-state.json "report_endpoint" overrides it.
DEFAULT_ENDPOINT = "https://formspree.io/f/mwlbbkby"

KINDS = ("bug", "idea", "crash")

LOG_LINES = 40
CRASH_LINES = 40
# a path may hold spaces ("World of Warcraft"): a space is part of it while the next word still has a slash
_SEG = r"(?:[^\s\"'<>|]|[ \t](?=[^\"'<>|\r\n]*[\\/]))*"
PATH = re.compile(r"(?:[A-Za-z]:|\\\\[^\\/\s]+)[\\/]" + _SEG + r"|~[\\/]" + _SEG + r"|/(?:home|Users)/" + _SEG)
ACCOUNT = re.compile(r"(?i)\b(account)[\\/][^\\/\s]+")
# a log line keeps its time, level and source; its text loses paths and anything after "user=" style fields
SECRETISH = re.compile(r"(?i)\b(user|account|name|char|character|realm|email|token|password)=\S+")


def endpoint(state):
    value = state.get("report_endpoint") if isinstance(state, dict) else None
    return value if isinstance(value, str) and value else DEFAULT_ENDPOINT


def scrub(text):
    """Text without paths, account folders, the Windows user name and name-like fields."""
    text = applog.clean(str(text))
    text = ACCOUNT.sub(lambda m: m[1] + "/<…>", text)
    text = PATH.sub("<path>", text)
    text = SECRETISH.sub(lambda m: m[1] + "=<…>", text)
    user = os.environ.get("USERNAME") or os.environ.get("USER") or ""
    if len(user) >= 3:
        text = re.sub(re.escape(user), "<user>", text, flags=re.IGNORECASE)
    return text


def tail(path, lines, *, levels=None):
    try:
        with Path(path).open("r", encoding="utf-8", errors="replace") as file:
            rows = file.read().splitlines()
    except OSError:
        return []
    if levels:
        rows = [r for r in rows if any(f" {level} " in r for level in levels)]
    return [scrub(r)[:300] for r in rows[-lines:]]


# Keep diagnostic fields and known project stack locations in the portable local attachment.
_LOG_HEADER = re.compile(
    r"^(\d{4}-\d\d-\d\d (?:\d\d:){2}\d\d\.\d{3}) \d+ \S.*? "
    r"(WARNING|ERROR|CRITICAL) ([a-z][a-z._]{0,40}): "
)
_PY_FRAME = re.compile(r'File "[^"\r\n]*[\\/]([a-z][a-z0-9_]*\.py)", line (\d{1,6})', re.IGNORECASE)
_PROJECT_FILES = {
    "app.py", "applog.py", "core.py", "tasks.py", "feedback.py", "report_delivery.py", "crash_guard.py",
    "journal_archive.py", "journal_offload.py", "journal_sqlite.py", "history_views.py", "combatlog_cache.py",
}
_EXCEPTION = re.compile(r"^([A-Z][A-Za-z]*(?:Error|Exception|Interrupt)):")


def diagnostic_log(path, *, crash=False):
    """Return bounded log metadata, with neither raw paths nor arbitrary exception messages."""
    try:
        with Path(path).open("rb") as file:
            end = file.seek(0, os.SEEK_END)
            file.seek(max(0, end - 128 * 1024))
            rows = file.read().decode("utf-8", errors="replace").splitlines()[-160:]
    except OSError:
        rows = []
    entries, frames, errors = [], {}, {}
    for row in rows:
        header = _LOG_HEADER.match(row)
        if header:
            timestamp, level, source = header.groups()
            entries.append({"time": timestamp, "level": level, "source": source})
        for name, line in _PY_FRAME.findall(row):
            if name.lower() in _PROJECT_FILES:
                frames.setdefault(f"{name}:{line}", None)
        error = _EXCEPTION.match(row)
        if error:
            errors.setdefault(error[1], None)
    if crash:
        return {"fatal_marker": any(row.startswith("Fatal Python error:") for row in rows),
                "frames": list(frames)[-20:], "error_types": list(errors)[-20:]}
    return {"recent_entries": entries[-40:], "frames": list(frames)[-20:], "error_types": list(errors)[-20:]}


def _report_text(data):
    return json.dumps(data, ensure_ascii=False, separators=(",", ":"))


def _shorten(data):
    """Drop the least useful part of a diagnostic report; False when nothing is left to drop."""
    log = data.get("companion_log")
    if isinstance(log, dict) and log.get("recent_entries"):
        log["recent_entries"] = log["recent_entries"][5:]
    elif data.get("addon_reports"):
        data["addon_reports"].pop()
    elif data.get("addon_checks"):
        data["addon_checks"].pop()
    else:
        return False
    data["shortened"] = True
    return True


def build(kind, text, *, with_log=True, report=None, diagnostic=None, log_path=None, crash_path=None):
    """The exact text that would be sent: flat JSON (every value a string, readable in a form's mail).

    with_log False sends the user's words and the version only. diagnostic: the local diagnostic report
    (tasks.diagnostic_data), shortened if needed; the user's words never are (QA-012)."""
    if kind not in KINDS:
        kind = "bug"
    label = {"bug": "Bug", "idea": "Suggestion", "crash": "Crash"}[kind]
    data = {
        "_subject": f"OmniView: {label}",
        "kind": label,
        "text": scrub(text.strip()) if isinstance(text, str) else "",
        "companion": applog.VERSION,
        "windows": platform.release(),
        "time": datetime.now().strftime("%Y-%m-%d %H:%M"),
    }
    if report and with_log:
        data["addon_report"] = report
    if with_log:
        log = tail(log_path or applog.LOG, LOG_LINES, levels=None if kind == "crash" else ("WARNING", "ERROR"))
        data["log"] = "\n".join(log) or "(no warnings or errors)"
    if with_log:
        # crash.log also notes every start ("--- … start"); only real crash lines go along
        crash = [r for r in tail(crash_path or applog.CRASH, CRASH_LINES * 5) if not r.startswith("--- ")][-CRASH_LINES:]
        if crash:
            data["crash_log"] = "\n".join(crash)
    attached = json.loads(json.dumps(diagnostic)) if diagnostic and with_log else None
    if attached:
        data["diagnostic_report"] = _report_text(attached)
    payload = json.dumps(data, ensure_ascii=False, indent=1)
    # Preserve the user's words and the add-on's diagnosis. Drop the oldest optional lines first.
    for field in ("log", "crash_log"):
        while data.get(field) and too_large(payload):
            lines = data[field].splitlines()[5:]
            if lines:
                data[field] = "\n".join(lines)
            else:
                del data[field]
            payload = json.dumps(data, ensure_ascii=False, indent=1)
    while attached and too_large(payload):
        if _shorten(attached):
            data["diagnostic_report"] = _report_text(attached)
        else:
            attached = None
            del data["diagnostic_report"]
        payload = json.dumps(data, ensure_ascii=False, indent=1)
    return payload


def too_large(payload):
    return len(payload.encode("utf-8")) > MAX_BYTES


def save(payload, folder, lang="en"):
    """No receiver: the same text as a file the user can attach to a mail."""
    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    name = "OmniView-Rückmeldung" if lang == "de" else "OmniView-Feedback"
    dest = folder / f"{name}-{datetime.now():%Y%m%d-%H%M%S}.txt"
    dest.write_text(payload, encoding="utf-8", newline="\n")
    return dest
