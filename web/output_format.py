"""output_format.py - turns the DBMS_OUTPUT text printed by agri_ui_pkg into blocks
the web page can show nicely (titles, status messages, real HTML tables, AI answers).

Nothing here changes what PL/SQL does: it only reads the lines PL/SQL printed.
The raw text is still shown on the page under "Raw PL/SQL output".
"""
import re

RULE_EQ = re.compile(r"^=+\s*$")
RULE_DASH = re.compile(r"^-{5,}\s*$")
STATUS = re.compile(r"^\[([A-Z ]+)\]\s*(.*)$")
ALERT = re.compile(r"^#(\d+)\s+(\S+)\s+(\S+)\s+(.*)$")
NUMBER = re.compile(r"^-?[\d,]*\.?\d+%?$")


def _is_rule(line):
    return bool(RULE_EQ.match(line) or RULE_DASH.match(line))


def _ends_table(line):
    s = line.strip()
    return (not s or _is_rule(line) or s.startswith(("[", ">>", "---", "###", "QUESTION", "ANSWER", "FACTS")))


def _header_tokens(line):
    """words of a header line, split on 2+ spaces -> [(start, end, text)]"""
    return [(m.start(), m.end(), m.group()) for m in re.finditer(r"\S+(?: \S+)*", line)]


def _split_table(header_lines, rows):
    """cuts fixed-width lines into cells, using the header words as column names"""
    every = header_lines + rows
    width = max(len(l) for l in every)
    blank = [all(p >= len(l) or l[p] == " " for l in every) for p in range(width)]
    # runs of non-blank positions = pieces of columns
    segs, start = [], None
    for p in range(width + 1):
        if p < width and not blank[p]:
            start = p if start is None else start
        elif start is not None:
            segs.append([start, p]); start = None
    tokens = _header_tokens(header_lines[0])
    # join pieces that belong to the same header word (e.g. "MA MAPE%") or to no header word ("Irish" + "potato")
    cols = []
    for s, e in segs:
        owners = {i for i, (ts, te, _) in enumerate(tokens) if ts < e and te > s}
        if cols and (not owners or owners & cols[-1][2]):
            cols[-1][1] = e; cols[-1][2] |= owners
        else:
            cols.append([s, e, set(owners)])
    names = []
    for s, e, _ in cols:
        parts = [hl[s:e].strip() for hl in header_lines]
        names.append(" ".join(p for p in parts if p))
    cells = [[r[s:e].strip() for s, e, _ in cols] for r in rows]
    numeric = []
    for i in range(len(cols)):
        vals = [c[i] for c in cells if c[i] and c[i] != "-"]   # "-" = no value
        numeric.append(bool(vals) and sum(bool(NUMBER.match(v)) for v in vals) >= 0.8 * len(vals))
    return names, cells, numeric


def parse(lines):
    """DBMS_OUTPUT lines -> list of blocks (dicts with a 'kind')"""
    lines = [l.rstrip().replace("\t", "    ") for l in lines]
    blocks, text, i, n = [], [], 0, len(lines)

    def flush():
        while text and not text[-1].strip():
            text.pop()
        if any(t.strip() for t in text):
            blocks.append({"kind": "text", "lines": list(text)})
        text.clear()

    while i < n:
        line = lines[i]
        s = line.strip()
        # ==== TITLE ====
        if RULE_EQ.match(line) and i + 2 < n and RULE_EQ.match(lines[i + 2]) and lines[i + 1].strip():
            flush(); blocks.append({"kind": "title", "text": lines[i + 1].strip()}); i += 3; continue
        # table: 1 or 2 header lines, then a dashed rule, then rows
        hdr = None
        if s and not _is_rule(line) and not _ends_table(line):
            if i + 1 < n and RULE_DASH.match(lines[i + 1]):
                hdr = [line]
            elif (i + 2 < n and RULE_DASH.match(lines[i + 2]) and lines[i + 1].strip()
                  and not _is_rule(lines[i + 1])):
                hdr = [line, lines[i + 1]]
        if hdr:
            flush()
            j = i + len(hdr) + 1
            rows = []
            multi = len(_header_tokens(hdr[0])) > 1
            # a row has columns (2+ spaces somewhere); a plain sentence after the rows is a note, not a row
            while j < n and not _ends_table(lines[j]) and (not multi or re.search(r"\S {2,}\S", lines[j])):
                rows.append(lines[j]); j += 1
            names, cells, numeric = _split_table(hdr, rows) if rows else ([h for _, _, h in _header_tokens(hdr[0])], [], [])
            blocks.append({"kind": "table", "columns": names, "rows": cells, "numeric": numeric})
            i = j; continue
        # alert lines  "#107  LOSS_RATE  MEDIUM  message"
        if ALERT.match(line):
            flush()
            rows = []
            while i < n and ALERT.match(lines[i]):
                m = ALERT.match(lines[i]); rows.append([m.group(1), m.group(2), m.group(3), m.group(4)]); i += 1
            blocks.append({"kind": "table", "columns": ["Alert", "Type", "Severity", "Message"],
                           "rows": rows, "numeric": [True, False, False, False]})
            continue
        # AI answer printed by agri_ai_pkg.ask
        if s.startswith("QUESTION :"):
            flush()
            ai = {"kind": "ai", "question": s.split(":", 1)[1].strip(), "facts": [], "answer": None, "note": None}
            i += 1
            while i < n:
                t = lines[i].strip()
                if t.startswith("ANSWER"):
                    ai["answer"] = t.split(":", 1)[1].strip() if ":" in t else t
                elif t.startswith("FACTS"):
                    pass
                elif t.startswith("(model"):
                    ai["note"] = t.strip("()")
                elif t.startswith(("[", ">>")):
                    break
                elif t:
                    ai["facts"].append(t)
                i += 1
            blocks.append(ai); continue
        m = STATUS.match(s)
        if m:
            flush()
            kind = m.group(1)
            msg = re.sub(r"^ORA-\d+:\s*", "", m.group(2))
            blocks.append({"kind": "status", "ok": kind == "OK", "label": kind, "text": msg,
                           "code": (re.match(r"ORA-\d+", m.group(2)) or [None])[0]})
            i += 1; continue
        if s.startswith(">>"):
            flush(); blocks.append({"kind": "action", "text": s[2:].strip()}); i += 1; continue
        if s.startswith(("---", "###")) and not RULE_DASH.match(line):
            flush(); blocks.append({"kind": "section", "text": s.strip("-# ").strip()}); i += 1; continue
        if _is_rule(line):
            flush(); i += 1; continue
        text.append(line); i += 1
    flush()
    return blocks
