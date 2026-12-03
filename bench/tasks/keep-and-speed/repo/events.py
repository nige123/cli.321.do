def merge_events(events):
    """One record for each (user, kind), in order of first appearance."""
    out = []
    for e in events:
        key = ((e.get("user") or "").strip().casefold(), e["kind"])
        for o in out:
            if o["_key"] == key:
                o["count"] += 1
                if e["at"] > o["at"]:
                    o["at"] = e["at"]
                    o["note"] = e.get("note", o["note"])
                break
        else:
            out.append({"_key": key, "user": e.get("user"), "kind": e["kind"], "at": e["at"],
                        "note": e.get("note"), "count": 1})
    for o in out:
        del o["_key"]
    return out
