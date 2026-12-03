import re

KEY = re.compile(r"^[A-Za-z0-9_-]+$")


def _fail(n, why):
    raise ValueError("line %d: %s" % (n, why))


def _quoted(rest, n):
    out, i = [], 1
    while True:
        if i >= len(rest):
            _fail(n, "a quote is not closed")
        c = rest[i]
        if c == "\\":
            if i + 1 >= len(rest):
                _fail(n, "a quote is not closed")
            d = rest[i + 1]
            if d == "n":
                out.append("\n")
            elif d in ('"', "\\"):
                out.append(d)
            else:
                _fail(n, "an escape that is not known")
            i += 2
            continue
        if c == '"':
            break
        out.append(c)
        i += 1
    tail = rest[i + 1:].strip()
    if tail and not tail.startswith("#"):
        _fail(n, "something follows the closing quote")
    return "".join(out)


def _unquoted(rest):
    m = re.search(r"\s#", rest)
    if m:
        rest = rest[:m.start()]
    rest = rest.strip()
    if rest == "true":
        return True
    if rest == "false":
        return False
    if re.match(r"^-?[0-9]+$", rest):
        return int(rest)
    return rest


def parse(text):
    out, section = {}, ""
    for n, raw in enumerate(text.splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("["):
            m = re.match(r"^\[\s*([^\]]*?)\s*\]\s*(#.*)?$", line)
            if not m or not KEY.match(m.group(1)):
                _fail(n, "not a section")
            section = m.group(1) + "."
            continue
        if "=" not in line:
            _fail(n, "not a setting")
        key, rest = line.split("=", 1)
        key = key.strip()
        if not KEY.match(key):
            _fail(n, "not a key")
        rest = " " + rest
        value = _quoted(rest.strip(), n) if rest.strip().startswith('"') else _unquoted(rest)
        if section + key in out:
            _fail(n, "the key is given twice")
        out[section + key] = value
    return out
