"""
unpivot_nisr.py  -  INSY 8311 Final Project (MUTIMURA Danny, 29643)

Turns the wide NISR Seasonal Agricultural Survey tables (district rows x crop
columns) into one long CSV: one line per Excel cell.

IMPORTANT: this script does NOT clean anything. It only changes the SHAPE of
the data. Every cell is written exactly as it is in Excel (blanks, '-',
'Total' rows, 'S/Total', subtotal columns, ...). All cleaning decisions are
made later in PL/SQL (agri_etl_pkg) so that bad rows can be kept with a reason.

Only the tables this system needs are exported (selected by their title):
  crop production (MT), cultivated area (Ha), harvested area (Ha),
  average yield (Kg/Ha), use of production (%), use of (in)organic fertilizer (%)

Usage:  python unpivot_nisr.py ../data ../etl/nisr_long.csv
"""
import csv
import re
import sys
from pathlib import Path

import openpyxl

TITLE_RE = re.compile(
    r"(crop production by crop|cultivated area by crop|harvested area by crop|"
    r"average yield .*by crop|use of (crop )?production|use of (in)?organic fertili)",
    re.IGNORECASE,
)

def text(v):
    return "" if v is None else str(v).strip()


NUM_RE = re.compile(r"^\s*-?[\d,]*\.?\d+([eE][-+]?\d+)?\s*$")


def looks_numeric(v):
    """True for numbers and for numbers stored as text ('693'). Used only to find
    where the data starts - the value itself is written unchanged."""
    if isinstance(v, bool):
        return False
    if isinstance(v, (int, float)):
        return True
    return isinstance(v, str) and bool(NUM_RE.match(v))


def raw(v):
    """Value exactly as stored in Excel, as text."""
    if v is None:
        return ""
    if isinstance(v, float):
        return repr(v)
    return str(v).strip()


def unpivot_sheet(ws, source_file, writer):
    rows = list(ws.iter_rows(values_only=True))
    n = 0
    i = 0
    while i < len(rows):
        cells = [text(c) for c in rows[i]]
        joined = " ".join(c for c in cells if c)
        if not TITLE_RE.search(joined):
            i += 1
            continue
        title = re.sub(r"\s+", " ", joined)[:300]
        # first data row = first row (within 8 rows) that has a text label followed by a number
        # (some workbooks store numbers as text, e.g. '693')
        first_data, label_col = None, None
        for j in range(i + 1, min(i + 9, len(rows))):
            rj = rows[j]
            firsts = [k for k, c in enumerate(rj) if text(c)]
            if not firsts:
                continue
            k0 = firsts[0]
            if not looks_numeric(rj[k0]) and any(looks_numeric(v) for v in rj[k0 + 1:]):
                first_data, label_col = j, k0
                break
        if first_data is None:
            i += 1
            continue
        # header = the row between title and data with the most labels right of the label column
        band = [j for j in range(i + 1, first_data)
                if any(text(c) for c in rows[j][label_col + 1:])]
        if not band:
            i += 1
            continue
        hdr_idx = max(band, key=lambda j: (sum(1 for c in rows[j][label_col + 1:] if text(c)), j))
        width = max(len(rows[j]) for j in range(i, first_data + 1))
        header = [text(c) for c in rows[hdr_idx]] + [""] * width
        header = header[:width]
        # optional group header (e.g. "Percentage of farmers who applied ...") above the header
        group = [""] * len(header)
        above = [j for j in band if j < hdr_idx]
        if above:
            g = [text(c) for c in rows[above[-1]]]
            last = ""
            for k in range(len(header)):
                if k < len(g) and g[k]:
                    last = g[k]
                group[k] = last if k > label_col else ""
        # data rows until next title / 'Source' line / end
        r = first_data
        while r < len(rows):
            vals = rows[r]
            cells_r = [text(c) for c in vals]
            joined_r = " ".join(c for c in cells_r if c)
            if TITLE_RE.search(joined_r) or joined_r.lower().startswith("source"):
                break
            if not joined_r:
                r += 1
                continue
            label = cells_r[label_col] if label_col < len(cells_r) else ""
            for k in range(label_col + 1, len(header)):
                if not header[k]:
                    continue
                v = vals[k] if k < len(vals) else None
                writer.writerow([source_file, ws.title, title, r + 1, label,
                                 group[k], header[k], raw(v)])
                n += 1
            r += 1
        i = r
    return n


def main(data_dir, out_csv):
    total = 0
    with open(out_csv, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f, quoting=csv.QUOTE_ALL)
        for xlsx in sorted(Path(data_dir).glob("*.xlsx")):
            wb = openpyxl.load_workbook(xlsx, data_only=True)
            file_total = 0
            for ws in wb.worksheets:
                if ws.title.lower().startswith(("content", "list of")):
                    continue
                file_total += unpivot_sheet(ws, xlsx.name, w)
            print(f"{xlsx.name:40s} {file_total:7d} cells")
            total += file_total
    print(f"{'TOTAL':40s} {total:7d} cells -> {out_csv}")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "data",
         sys.argv[2] if len(sys.argv) > 2 else "etl/nisr_long.csv")
