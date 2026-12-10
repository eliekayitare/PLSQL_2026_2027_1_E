"""make_report.py - builds the short project report (PDF):
docs/Final_Project_Report_29643_Mutimura_Danny.pdf

Usage:  python python/make_report.py      (after the notebook has produced docs/charts)
"""
from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import (Image, KeepTogether, PageBreak, Paragraph, SimpleDocTemplate, Spacer, Table,
                                TableStyle)

OUT = "docs/Final_Project_Report_29643_Mutimura_Danny.pdf"
ss = getSampleStyleSheet()
H1 = ParagraphStyle("h1", parent=ss["Heading1"], fontSize=14, spaceBefore=10, spaceAfter=4,
                    textColor=colors.HexColor("#191919"))
H2 = ParagraphStyle("h2", parent=ss["Heading2"], fontSize=11.5, spaceBefore=8, spaceAfter=3)
P = ParagraphStyle("p", parent=ss["BodyText"], fontSize=9.6, leading=13.2, spaceAfter=4)
SMALL = ParagraphStyle("s", parent=P, fontSize=8.3, leading=10.5, textColor=colors.HexColor("#666666"))
CAP = ParagraphStyle("c", parent=SMALL, alignment=TA_CENTER, spaceAfter=8)
TITLE = ParagraphStyle("t", parent=ss["Title"], fontSize=18, leading=22)


def para(t, s=P):
    return Paragraph(t, s)


def bullets(items):
    return [Paragraph("&bull;&nbsp;" + i, ParagraphStyle("b", parent=P, leftIndent=12, firstLineIndent=-8))
            for i in items]


def table(rows, widths, header=True):
    data = [[Paragraph(str(c), SMALL if r else ParagraphStyle("th", parent=SMALL, textColor=colors.white,
                                                              fontName="Helvetica-Bold"))
             for c in row] for r, row in enumerate(rows)]
    t = Table(data, colWidths=[w * cm for w in widths], repeatRows=1)
    t.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#257de0")),
        ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.HexColor("#f3f6fa")]),
        ("GRID", (0, 0), (-1, -1), 0.3, colors.HexColor("#c8c8c8")),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
        ("TOPPADDING", (0, 0), (-1, -1), 2), ("BOTTOMPADDING", (0, 0), (-1, -1), 2),
    ]))
    return t


def img(path, width_cm, caption):
    from reportlab.lib.utils import ImageReader
    w, h = ImageReader(path).getSize()
    return KeepTogether([Image(path, width=width_cm * cm, height=width_cm * cm * h / w), para(caption, CAP)])


def footer(canvas, doc):
    canvas.saveState()
    canvas.setFont("Helvetica", 7.5)
    canvas.setFillColor(colors.HexColor("#666666"))
    canvas.drawString(2 * cm, 1.2 * cm, "INSY 8311 Final Project - MUTIMURA Danny (29643) - Group E")
    canvas.drawRightString(A4[0] - 2 * cm, 1.2 * cm, f"page {doc.page}")
    canvas.restoreState()


def main():
    s = []
    s += [para("Agricultural Production Management System for Rwandan Smallholder Farmers", TITLE),
          para("INSY 8311 - Database Development with PL/SQL - Final Project Report<br/>"
               "MUTIMURA Danny (ID 29643) - Group E - Oracle XE 21c (XEPDB1) - Interface: Option B", CAP)]

    s += [para("1. Problem", H1),
          para("District agronomists in Rwanda see crop production only through yearly NISR reports, and farm records of "
               "harvest, sales, storage and losses are kept on paper. Officers cannot quickly tell which crops each district "
               "grows best, where harvests are lost, whether fertilizer pays, which districts fall behind, or which farmer "
               "is losing more than a fifth of a harvest. The system answers these five questions from official data, "
               "enforces data-entry rules, warns officers automatically and predicts next year's production.")]

    s += [para("2. Design", H1),
          para("The database has <b>21 related tables</b> (21 primary keys, 39 foreign keys, 36 CHECK and 11 UNIQUE "
               "constraints) in five groups: users and security, reference data, farm operations, NISR facts and "
               "prediction, and ETL. All logic lives in <b>6 PL/SQL packages</b> (security, operations, ETL, analytics, "
               "user interface, AI), <b>14 triggers</b> and <b>15 views</b>."),
          img("docs/ERD.png", 17, "Figure 1 - Entity relationship diagram (generated from the real foreign keys)."),
          para("<b>Roles and access.</b> Every action calls <i>agri_security_pkg.verify_access(user, action)</i>: the user "
               "must exist, be ACTIVE, and the role must hold the permission in ROLE_PERMISSIONS. DATA_ENTRY records "
               "farmers, plots, harvests and events; AGRI_OFFICER verifies records, reviews alerts, runs forecasts and "
               "reports; ADMIN manages users, reference data and the ETL and reads the audit trail (but cannot enter "
               "production). Refused attempts are logged in an autonomous transaction."),
          table([["Business rule", "Enforced by", "Error"],
                 ["BR1 only active, authorised users", "security package", "-20001/-20002/-20003"],
                 ["BR2 existing farmer, plot of that farmer, active crop", "ops package", "-20010/-20011/-20012"],
                 ["BR3 quantity and plot area > 0", "package + CHECK", "-20013"],
                 ["BR4 harvest date >= planting date, not in the future", "package + CHECK", "-20014"],
                 ["BR5 losses <= harvest", "package + trigger", "-20015"],
                 ["BR6 sold + lost (+ stored) <= harvest", "package + trigger", "-20016/-20017"],
                 ["BR7 loss rate > 20% => alert + FLAGGED", "triggers", "automatic"],
                 ["BR8 only PENDING/FLAGGED records decided; no events on REJECTED", "package + trigger", "-20019"]],
                [9.2, 4.3, 3.5]),
          Spacer(1, 6),
          para("<b>Automatic actions</b> (triggers): yield filled in on each harvest; farmer plot totals kept up to date; "
               "rule-breaking sale/storage/loss rows blocked even when typed directly in SQL; loss alert and FLAGGED status "
               "when loss passes 20%; YIELD_DROP alerts after each ETL run (yield down more than 30%); last active admin "
               "protected; reviewer and time stamped on alerts, closed alerts cannot be re-opened. Six audit triggers "
               "record who, what (old and new values) and when in AUDIT_LOG."),
          para("<b>PL/SQL features:</b> procedures, functions, explicit cursors, packages, triggers (4 compound), custom "
               "exceptions -20001 to -20050 with clear messages, BULK COLLECT ... LIMIT with FORALL MERGE / INSERT / UPDATE, "
               "savepoints and an autonomous transaction.")]

    s += [PageBreak(), para("3. Data and cleaning", H1),
          para("Source: NISR <i>Seasonal Agricultural Survey</i> annual tables 2021, 2022, 2023, 2024 and 2025 (five public "
               "Excel workbooks, 373 sheets). The proposal named the SAS 2021 micro-data; the tables were used instead "
               "because five consecutive years are needed for trends and prediction."),
          para("A Python script only reshapes each district x crop table into one row per cell. SQL*Loader puts the "
               "<b>57,838 raw text rows</b> into the staging table STG_NISR_RAW. The PL/SQL package agri_etl_pkg then reads "
               "the staging rows with BULK COLLECT, identifies the metric, year and season from each table title, maps "
               "districts and crops (with a table of spellings), converts and checks the values, merges valid rows into the "
               "fact tables with FORALL MERGE and stores every rejected row with a category and reason."),
          table([["Result", "Rows"], ["Read from staging", "57,838"], ["Loaded (clean)", "34,472 (59.6%)"],
                 ["Rejected, kept with reason", "23,366"]], [8, 4]),
          Spacer(1, 4),
          table([["Reject category", "Rows", "Reason"],
                 ["TABLE_VARIANT", "8,736", "large-scale-farmer / site tables repeating the main table"],
                 ["CATEGORY_SUBTOTAL", "5,046", "columns such as 'All crops' that sum other columns"],
                 ["UNMAPPED_CROP", "4,545", "crop outside the system crop list (chia, fodder, other crops)"],
                 ["AGGREGATE_ROW", "3,606", "total, national, province and comparison rows"],
                 ["MISSING_VALUE", "1,364", "empty cell or '-'"],
                 ["DUPLICATE / OUT_OF_RANGE / NON_NUMERIC", "60 / 5 / 4", "repeated value, % above 100, text"]],
                [5.2, 2, 9.8]),
          Spacer(1, 4),
          para("Loaded facts: 6,741 district x crop x season rows of area, yield and production (about 1,250-1,380 per "
               "year), 1,694 rows of use of production and 6,548 rows of fertilizer use. Farm-level records used to "
               "demonstrate the rules (9 harvests, 15 sales/storage/loss events) are labelled SIMULATED_DEMO.")]

    s += [para("4. Results", H1),
          para("<b>Q1 - Top crops per district.</b> Roots, tubers and bananas lead most districts; Nyabihu is the largest "
               "single producer (Irish potato, 210,920 MT in 2025)."),
          img("docs/charts/01b_national_trend.png", 13, "Figure 2 - National production of the five largest crops."),
          para("<b>Q2 - Post-harvest loss.</b> Using district production and NISR loss shares per crop, Nyagatare has the "
               "highest estimated loss rate; paddy rice has the highest loss share (about 1.9%)."),
          para("<b>Q3 - Fertilizer and yield.</b> Yield is clearly higher where more farmers use inorganic fertilizer for "
               "Irish potato and maize, much less so for other crops."),
          img("docs/charts/03_fertilizer_vs_yield.png", 13, "Figure 3 - Fertilizer use and yield per district and season."),
          para("<b>Q4 - Sold, stored, lost.</b> The sold share of the harvest grew from 42.4% (2023) to 57% (2025); "
               "reported losses stay below 1%."),
          img("docs/charts/04_sold_stored_lost.png", 13, "Figure 4 - Use of the national harvest by year."),
          para("<b>Q5 - Lowest yields.</b> A yield index (100 = national average of each crop) is averaged per district."),
          img("docs/charts/05_yield_index.png", 13, "Figure 5 - Districts with the lowest yield index.")]

    s += [para("5. Three findings", H1)] + bullets([
        "<b>Fertilizer pays most for Irish potato and maize.</b> Where at least half of farmers use inorganic fertilizer, "
        "Irish potato yields about 6,400-6,600 kg/ha against about 3,400 kg/ha where fewer than 20% do (r = 0.54 in "
        "Season B); maize gives about 1,740 vs 1,320 kg/ha in Season A. Climbing beans show a moderate link (r about 0.33); the link is weak for bush beans and negative for cassava.",
        "<b>Farmers sell more and report small losses.</b> The sold share rose from 42.4% to 57% between 2023 and 2025, "
        "while reported losses stay under 1% nationally; the 20% alert is therefore a farm-level tool.",
        "<b>The low-yield districts are known.</b> In 2025 Nyarugenge (85.7), Ruhango (87.1) and Kayonza (87.9) have the "
        "lowest average yield index - candidates for extension visits."])
    s += [para("Caveat: NISR losses are farmer-reported shares; 2021-2022 publish use of production for Season C only.", SMALL)]

    s += [para("6. Prediction", H1),
          para("For each district x crop series (500 in Season A, 511 in Season B) the 2026 production is forecast with "
               "<b>M1, a 3-year moving average</b>, and <b>M2, a linear trend</b> (REGR_SLOPE / REGR_INTERCEPT). Both are "
               "back-tested by fitting on 2021-2024 and measuring the error on the real 2025 value; the method with the "
               "lower error is kept for that series (stored in PRODUCTION_FORECASTS with FORALL MERGE)."),
          table([["Season", "Series", "MA mean error", "LT mean error", "MA median", "LT median"],
                 ["A", "500", "39.4%", "37.1%", "18.0%", "16.6%"],
                 ["B", "511", "34.5%", "34.7%", "14.7%", "15.7%"]], [2, 2, 3.2, 3.2, 3, 3]),
          Spacer(1, 4),
          para("Each method wins about half of the series, so choosing per series is better than one global method. "
               "<b>Use in the system:</b> when the chosen forecast is at least 15% below 2025 (and 2025 was at least "
               "1,000 MT) a FORECAST_DROP alert warns officers (35 in Season A, 13 in Season B)."),
          img("docs/charts/06_forecast.png", 16, "Figure 6 - Example series and accuracy of both methods.")]

    s += [para("7. Interface and AI", H1),
          para("<b>Interface:</b> the package agri_ui_pkg has one procedure per action (register farmer, record harvest, "
               "record sale/storage/loss, verify, review alert, the five reports, forecasts, ETL, user admin, audit trail). "
               "Each one checks the role and prints a clear [OK] result or a labelled PL/SQL error. A simple local web page "
               "(Flask) calls these procedures and shows their output and errors; the same actions are also available in "
               "SQL Developer through a pop-up menu script (menu.sql)."),
          para("<b>Ask your system:</b> a free local model (Ollama qwen2.5:3b) answers questions in normal words. The role "
               "and status are checked in PL/SQL first. The model only chooses one of 13 vetted question types and the crop "
               "or district; a fixed SELECT on a view runs in a read-only transaction, and the answer is written only from "
               "the returned rows. Requests to change data are refused, and questions outside 2021-2025 get 'not in the "
               "data'. The same assistant can be called from PL/SQL (agri_ai_pkg, UTL_HTTP) once SYS grants the network "
               "permission."),
          para("8. Limitations", H1)] + bullets([
        "The NISR tables are district estimates, not individual farms; farm-level records are simulated and labelled.",
        "Five years is a short history, so forecast errors are large for small or irregular crops.",
        "Loss data are farmer-reported shares and published for Season C only in 2021-2022."])

    doc = SimpleDocTemplate(OUT, pagesize=A4, leftMargin=2 * cm, rightMargin=2 * cm, topMargin=1.6 * cm,
                            bottomMargin=1.8 * cm, title="Agricultural Production Management System - Final Report",
                            author="MUTIMURA Danny (29643)")
    doc.build(s, onFirstPage=footer, onLaterPages=footer)
    print("written", OUT)


if __name__ == "__main__":
    main()
