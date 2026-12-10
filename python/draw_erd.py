"""draw_erd.py - draws docs/ERD.png from the REAL foreign keys in the database.

Usage:  python python/draw_erd.py
Each box = one table (PK, FKs, main columns). Each line = one foreign key,
'1' at the parent end and 'N' at the child end.
"""
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch
import oracledb

from db_config import db_params
INK, MUTED, GRID = "#191919", "#666666", "#c8c8c8"
GROUPS = {  # column, colour, tables top->bottom
    "Users & security": (0, "#257de0", ["ROLES", "ROLE_PERMISSIONS", "SYSTEM_USERS", "AUDIT_LOG"]),
    "Farm operations":  (1, "#00b894", ["FARMERS", "PLOTS", "CROP_PRODUCTION", "POST_HARVEST_EVENTS", "ALERTS"]),
    "Reference data":   (2, "#f2a600", ["PROVINCES", "DISTRICTS", "CROPS", "CROP_ALIASES", "SEASONS"]),
    "NISR facts & prediction": (3, "#6a4ce2", ["NISR_CROP_STATS", "NISR_PRODUCTION_USE", "NISR_FERTILIZER_USE",
                                               "PRODUCTION_FORECASTS"]),
    "ETL (staging & rejects)": (4, "#f47230", ["ETL_LOAD_RUNS", "STG_NISR_RAW", "ETL_REJECTED_RECORDS"]),
}
EXTRA = {  # a few business columns to show (besides PK / FK)
    "ROLES": ["role_name"], "ROLE_PERMISSIONS": ["action_code"],
    "SYSTEM_USERS": ["username", "account_status"], "AUDIT_LOG": ["action_type", "old/new_values", "logged_at"],
    "FARMERS": ["national_id", "plot_count, total_area_ha"], "PLOTS": ["plot_code", "area_ha"],
    "CROP_PRODUCTION": ["planting/harvest_date", "harvest_qty_kg", "production_status"],
    "POST_HARVEST_EVENTS": ["event_type SALE/STORAGE/LOSS", "quantity_kg"],
    "ALERTS": ["alert_type", "alert_status"], "PROVINCES": ["province_name"], "DISTRICTS": ["district_name"],
    "CROPS": ["crop_name", "max_yield_kg_ha"], "CROP_ALIASES": ["alias_name (PK)"], "SEASONS": ["survey_year, season_code"],
    "NISR_CROP_STATS": ["harvested_area_ha", "yield_kg_ha", "production_mt"],
    "NISR_PRODUCTION_USE": ["use_category", "pct_of_production"],
    "NISR_FERTILIZER_USE": ["fertilizer_type", "pct_value"],
    "PRODUCTION_FORECASTS": ["ma / lt forecast", "chosen_method"],
    "ETL_LOAD_RUNS": ["rows_read/loaded/rejected"], "STG_NISR_RAW": ["raw_value (text)", "load_status"],
    "ETL_REJECTED_RECORDS": ["reject_category", "rejection_reason"],
}


def ymin_note(boxes):
    return min(b[1] for b in boxes.values())


def main():
    conn = oracledb.connect(**db_params())
    cur = conn.cursor()
    cur.execute("""SELECT c.table_name, p.table_name, cc.column_name FROM user_constraints c
                     JOIN user_constraints p ON p.constraint_name = c.r_constraint_name
                     JOIN user_cons_columns cc ON cc.constraint_name = c.constraint_name
                    WHERE c.constraint_type = 'R'""")
    fks = cur.fetchall()
    cur.execute("""SELECT cc.table_name, LISTAGG(LOWER(cc.column_name), ', ') WITHIN GROUP (ORDER BY cc.position)
                     FROM user_constraints c JOIN user_cons_columns cc ON cc.constraint_name = c.constraint_name
                    WHERE c.constraint_type = 'P' GROUP BY cc.table_name""")
    pks = dict(cur.fetchall())
    conn.close()

    W, colgap, top = 3.3, 1.0, 0
    fig, ax = plt.subplots(figsize=(22, 13.5))
    boxes = {}
    for gname, (col, colour, tables) in GROUPS.items():
        x = col * (W + colgap)
        ax.text(x + W / 2, top + 0.9, gname, ha="center", va="bottom", fontsize=13, weight="bold", color=colour)
        y = top
        for t in tables:
            fk_cols = sorted({c.lower() for ch, _, c in fks if ch == t})
            lines = [("PK " + pks.get(t, ""), INK, "bold")] + [("FK " + c, MUTED, "normal") for c in fk_cols] \
                + [("   " + e, MUTED, "normal") for e in EXTRA.get(t, [])]
            h = 0.62 + 0.33 * len(lines)
            ax.add_patch(FancyBboxPatch((x, y - h), W, h, boxstyle="round,pad=0,rounding_size=0.12",
                                        fc="white", ec=colour, lw=2, zorder=3))
            ax.add_patch(FancyBboxPatch((x, y - 0.55), W, 0.55, boxstyle="round,pad=0,rounding_size=0.12",
                                        fc=colour, ec=colour, lw=2, zorder=4))
            ax.text(x + W / 2, y - 0.28, t, ha="center", va="center", color="white", fontsize=10.5,
                    weight="bold", zorder=5)
            for i, (txt, c, w) in enumerate(lines):
                ax.text(x + 0.12, y - 0.82 - 0.33 * i, txt, ha="left", va="center", fontsize=8.6, color=c,
                        weight=w, zorder=5)
            boxes[t] = (x, y - h, W, h)
            y -= h + 0.55

    def anchor(t, other):
        x, y, w, h = boxes[t]
        ox, oy, ow, oh = boxes[other]
        if abs((ox + ow / 2) - (x + w / 2)) < 0.1:          # same column: top / bottom edge
            return (x + w * 0.8, y + h) if oy > y else (x + w * 0.8, y)
        return (x + w, y + h / 2) if ox > x else (x, y + h / 2)

    skipped = []
    for child, parent, col in fks:
        if abs(boxes[child][0] - boxes[parent][0]) > 1.5 * (W + colgap):   # would cross other boxes
            skipped.append(f"{child}.{col.lower()} -> {parent}")
            continue
        (x1, y1), (x2, y2) = anchor(child, parent), anchor(parent, child)
        ax.plot([x1, x2], [y1, y2], color=GRID, lw=1.1, zorder=1)
        for (px, py), (qx, qy), lab in (((x1, y1), (x2, y2), "N"), ((x2, y2), (x1, y1), "1")):
            ax.text(px + (qx - px) * 0.06, py + (qy - py) * 0.06 + 0.12, lab, fontsize=7.5, color=MUTED,
                    ha="center", zorder=2)

    ax.text(-0.2, ymin_note(boxes) - 0.2, "Not drawn (long lines), but real FKs: " + "; ".join(sorted(skipped)),
            fontsize=9, color=MUTED, ha="left", va="top")
    ax.set_title("Agricultural Production Management System - ERD (21 tables, 39 foreign keys; line = FK, 1 -> N)",
                 fontsize=15, weight="bold", color=INK, loc="left")
    ax.set_xlim(-0.3, 5 * (W + colgap))
    ymin = min(b[1] for b in boxes.values())
    ax.set_ylim(ymin - 1.0, top + 1.7)
    ax.axis("off")
    fig.savefig("docs/ERD.png", dpi=130, bbox_inches="tight", facecolor="white")
    print("written docs/ERD.png")


if __name__ == "__main__":
    main()
