def merge_events(events):
    """One record for each (user, kind), in order of first appearance."""
    seen = {}
    for e in events:
        key = ((e.get("user") or "").strip().casefold(), e["kind"])
        o = seen.get(key)
        if o is None:
            seen[key] = {"user": e.get("user"), "kind": e["kind"], "at": e["at"], "note": e.get("note"), "count": 1}
            continue
        o["count"] += 1
        if e["at"] > o["at"]:
            o["at"] = e["at"]
            o["note"] = e.get("note", o["note"])
    return list(seen.values())
