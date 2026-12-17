"""Inspect stable private copies of saved OmniView data, retaining verified per-stream cursors."""
import argparse
from datetime import datetime
import hashlib
import json
from pathlib import Path
from backup_paths import backup_folder, game_folder
import tempfile
import time

from economy_projection import check_links, checkpoint, events, project
from item_evidence import item_history
from kill_history import kill_history
from movement_history import movement_history, player_summary
from private_lock import exclusive
from journal_archive import root_journal, require, safe_output
from savedvariables import read, bounded, save_files


def sources(wtf):
    account = wtf / "Account"
    require(account.is_dir(), "WTF/Account is missing")
    folders = set(account.glob("*/SavedVariables")) | set(account.glob("*/*/*/SavedVariables"))
    return save_files(p for p in folders if p.is_dir())


def stable_copies(wtf, dest):
    for _ in range(3):
        paths=sources(wtf)
        copies={}
        for i,path in enumerate(paths):
            data=bounded(path)
            copy=dest / (str(i)+".lua")
            copy.write_bytes(data)
            copies[path]=(copy,hashlib.sha256(data).hexdigest())
        if paths==sources(wtf) and all(sha_file(p)==h for p,(_,h) in copies.items()):
            return copies
    raise ValueError("The game is saving right now. Nothing was changed.")


def sha_file(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f,"sha256").hexdigest()


def collection(value):
    return value if isinstance(value,dict) else {}


def analyze(wtf, output):
    wtf=wtf.resolve()
    output=safe_output(output)
    require(not output.is_relative_to(wtf), "The target is inside the data source")
    output.mkdir(parents=True,exist_ok=True)
    with exclusive(output / ".audit.lock"):
        return analyze_locked(wtf,output)


def prior_report(output, cursor):
    reference = cursor.get("report")
    if reference is None:
        return {}
    name = reference["name"]
    require(isinstance(name, str) and Path(name).name == name, "Invalid report path")
    path = (output / name).resolve()
    require(path.parent == output and path.is_file(), "Confirmed report missing")
    raw = path.read_bytes()
    require(hashlib.sha256(raw).hexdigest() == reference["sha256"], "Confirmed report changed")
    return {entry["stream"]: entry for entry in json.loads(raw)["streams"]}


def revised_wallet(previous, current, parent):
    old_rows = {row["seq"]: row for row in previous["wallet"]}
    revisions = []
    for row in current["wallet"]:
        old = old_rows.get(row["seq"])
        if old is None:
            continue
        def classification(value):
            return {k: value.get(k, []) for k in ("status", "unallocated", "allocations", "evidence", "component_candidates")}
        before, after = classification(old), classification(row)
        if before != after:
            revisions.append({"type": "projection.revised@1", "wallet": row["seq"],
                              "previous_report_sha256": parent["sha256"],
                              "previous_rules": previous["rules"], "rules": current["rules"],
                              "before": before, "after": after})
    return revisions


def analyze_locked(wtf,output):
    pointer=output / "cursor.json"
    old=json.loads(pointer.read_text()) if pointer.exists() else {}
    previous = prior_report(output, old)
    new={"streams":dict(old.get("streams",{})),"files":{}}
    report={"inspected":datetime.now().astimezone().isoformat(),"files":0,"bytes":0,"changed_files":0,
            "characters":0,"accounts":0,"new_events":0,"legacy_session_entries":0,"legacy_mail_entries":0,
            "streams":[],"findings":[]}
    seen=set()
    actors={}
    with tempfile.TemporaryDirectory(prefix="copies-",dir=output) as temp:
        for path,(copy,digest) in stable_copies(wtf,Path(temp)).items():
            file_id=hashlib.sha256(str(path.relative_to(wtf)).casefold().encode()).hexdigest()
            prior=old.get("files",{}).get(file_id,{})
            size=copy.stat().st_size
            report["files"]+=1
            report["bytes"]+=size
            report["changed_files"]+=int(digest!=prior.get("sha256"))
            entry={"sha256":digest,"bytes":size}
            new["files"][file_id]=entry
            stats={}
            roots=read(copy,stats)
            if path.parent.parent.parent==wtf/"Account":
                db=collection(roots.get("OmniViewDB"))
                require("OmniViewDB" in roots,"Account data missing")
                report["accounts"]+=1
                report["legacy_mail_entries"]+=sum(len(collection(collection(v).get("letters"))) for v in collection(db.get("mail")).values())
                if "reloaded" not in db:
                    require(not prior.get("stream"),"Confirmed journal missing in the account copy")
                    continue
                stream,catalog,rows=root_journal(roots)
                require(stream not in seen,"Stream in mehreren Accountdateien")
                seen.add(stream)
                actors[stream]={i for i,row in enumerate(rows,1) if row[0]=='identity.actor@1'}
                entry["stream"]=stream
                if prior.get("stream") and prior["stream"]!=stream:
                    report["findings"].append("Neue Streamkennung am bekannten Speicherort")
                parent=new["streams"].get(stream,{})
                cp=checkpoint(catalog,rows,parent)
                decoded=list(events(catalog,rows))
                finding=project(decoded)
                finding['integrity_errors'].extend(check_links(decoded))
                try:
                    finding["items"]=item_history(decoded,finding)
                    if finding["items"]["integrity_errors"]: report["findings"].append("Item history has integrity errors")
                except (KeyError, TypeError, ValueError) as err:
                    finding["items"]={"error":type(err).__name__+": "+str(err)}
                    report["findings"].append("Item history not readable")
                try:
                    finding["kills"]=kill_history(decoded)
                except (KeyError, TypeError, ValueError) as err:
                    finding["kills"]={"error":type(err).__name__+": "+str(err)}
                    report["findings"].append("Kill history not readable")
                try:
                    finding["movement"]=movement_history(decoded)
                    finding["player"]=player_summary(decoded)
                    if finding["movement"]["decode_errors"]: report["findings"].append("Movement blocks not readable")
                except (KeyError, TypeError, ValueError) as err:
                    finding["movement"]={"error":type(err).__name__+": "+str(err)}
                    report["findings"].append("Movement or players not readable")
                fresh=cp["sequence"]-parent.get("sequence",0)
                finding.update(stream=stream,sequence=len(rows),new_events=fresh,
                               bytes=stats.get("journal_bytes"),file_growth=size-prior["bytes"] if "bytes" in prior else None)
                finding["revisions"] = (revised_wallet(previous[stream], finding, old["report"])
                                        if stream in previous else [])
                report["streams"].append(finding)
                report["new_events"]+=fresh
                if finding["integrity_errors"]: report["findings"].append("Integrity errors")
                else: new["streams"][stream]=cp
            else:
                require("OmniViewDBChar" in roots,"Character data missing")
                char=collection(roots["OmniViewDBChar"])
                report["characters"]+=1
                report["legacy_session_entries"]+=len(collection(collection(char.get("session")).get("history")))
                marker=collection(char.get("reloaded"))
                if marker: entry["marker"]=[marker.get("stream"),marker.get("actor")]
    for fid,info in new["files"].items():
        if "marker" in info:
            stream,actor=info["marker"]
            if actor not in actors.get(stream,set()): report["findings"].append("Character marker without a valid actor in the account journal")
    if set(old.get("files",{}))-set(new["files"]):
        report["findings"].append("A source file seen before is missing")
    report["growth_bytes"]=report["bytes"]-sum(x["bytes"] for x in old["files"].values()) if "files" in old else None
    target=output / (datetime.now().strftime("%Y%m%d-%H%M%S-%f")+".json")
    with target.open("x",encoding="utf-8") as file:
        json.dump(report,file,ensure_ascii=False)
    if not report["findings"]:
        new["report"]={"name":target.name,"sha256":sha_file(target)}
        with tempfile.NamedTemporaryFile("w",dir=output,delete=False,encoding="utf-8") as file:
            json.dump(new,file,ensure_ascii=False)
        Path(file.name).replace(pointer)
    return report,target


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--wtf",type=Path,default=game_folder() / "WTF")
    parser.add_argument("--output", type=Path)
    args=parser.parse_args()
    if args.output is None:
        args.output = backup_folder() / "Auswertungen"
    start=time.perf_counter()
    from history_vault import backup
    print("Privater Rohdaten-Sicherungsstand:", backup(args.wtf.parent, backup_folder() / "history.sqlite"))
    # P5.32: archive new journal events and renew the relief receipt whenever the client is closed
    from journal_offload import main as offload
    try:
        for result in offload(args.wtf.parent):
            print("Journalarchiv und Auslagerung:",json.dumps(result,ensure_ascii=True))
    except RuntimeError as error:
        print("Journalarchiv übersprungen:",error)
    report,path=analyze(args.wtf,args.output)
    print(json.dumps({k:v for k,v in report.items() if k!="streams"},ensure_ascii=True))
    print("Streams:",len(report["streams"]),"Dauer:",round(time.perf_counter()-start,3),"s","Bericht:",path)
    if report["findings"]: raise SystemExit(2)
