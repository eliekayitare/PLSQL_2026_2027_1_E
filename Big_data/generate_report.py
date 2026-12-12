from pathlib import Path
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle

ROOT = Path(__file__).resolve().parent.parent
OUTPUT = ROOT / "SHORT_REPORT.pdf"


def main():
    styles = getSampleStyleSheet()
    doc = SimpleDocTemplate(
        str(OUTPUT), pagesize=A4,
        rightMargin=2 * cm, leftMargin=2 * cm,
        topMargin=1.5 * cm, bottomMargin=1.5 * cm,
    )
    story = [
        Paragraph("Non-Registered Land Analysis System", styles["Title"]),
        Paragraph("INSY8311 Final Project - Evidence Summary", styles["Heading2"]),
        Spacer(1, 0.25 * cm),
        Paragraph(
            "Student: Ishimwe Vanessa (27968). This report summarizes actual "
            "repository and Oracle/XEPDB1 results. Synthetic test records are "
            "separate from real source-data findings.",
            styles["BodyText"],
        ),
        Paragraph("Problem and Scope", styles["Heading2"]),
        Paragraph(
            "The system identifies registration gaps in Rwandan land parcels, "
            "supports a registration application workflow, and provides "
            "district, right-type, dispute, and prediction views.",
            styles["BodyText"],
        ),
        Paragraph("Three Evidence-Backed Findings", styles["Heading2"]),
        Paragraph(
            "1. Of 11,140 loaded parcels, 5,009 were UNREGISTERED, 3,256 "
            "PARTIALLY_REGISTERED, 2,861 REGISTERED, and 14 PENDING_REG.",
            styles["BodyText"],
        ),
        Paragraph(
            "2. Customary, Freehold, and Leasehold parcels totaled 5,709, "
            "2,723, and 2,708 respectively.",
            styles["BodyText"],
        ),
        Paragraph(
            "3. The Oracle gap view identified district patterns, but source "
            "district-name variants and 620 rejected rows limit interpretation.",
            styles["BodyText"],
        ),
        Paragraph("Data Cleaning and ETL", styles["Heading2"]),
        Paragraph(
            "The source has 12,000 rows and 13 fields. Oracle external staging "
            "was reconciled with the CSV; 11,380 staging rows passed validation "
            "and 620 were logged in ETL_REJECT_LOG with reasons.",
            styles["BodyText"],
        ),
        Paragraph("Prediction Methodology", styles["Heading2"]),
        Paragraph(
            "Python compares a last-observation baseline against Linear "
            "Regression using available district-year shares. Predictions are "
            "stored in Oracle and are not observed facts. District spelling "
            "variants and sparse histories limit forecast reliability.",
            styles["BodyText"],
        ),
        Paragraph("Live PL/SQL and AI Evidence", styles["Heading2"]),
        Paragraph(
            "The approval test changed an UNREGISTERED parcel to REGISTERED. "
            "An inactive user was rejected with ORA-20001 and an audit update "
            "was rejected with ORA-20006. AI_LAND_ANALYST can query only five "
            "curated views; direct base-table access is denied.",
            styles["BodyText"],
        ),
        Paragraph("Both Required Interfaces", styles["Heading2"]),
        Paragraph(
            "Option A is a responsive Flask website for landholders, officers, "
            "and administrators. It supports login, dashboards, parcel and "
            "application workflows, district-scoped disputes, reports, and "
            "account/parameter administration. Option B is a PL/SQL package "
            "menu with DBMS_OUTPUT reports and wrappers for the same core "
            "workflow actions; business rules remain enforced in Oracle.",
            styles["BodyText"],
        ),
        Paragraph(
            "The web account accesses only approved views and workflow/auth "
            "packages; direct base-table access was denied. The separate "
            "read-only AI account can query approved aggregates only. The local "
            "Ollama model classifies the question into a fixed topic; Python "
            "selects a pre-approved query and never executes model-generated "
            "SQL. A live website question returned an Oracle-backed answer.",
            styles["BodyText"],
        ),
        Paragraph(
            "The officer/admin EDA page summarizes live Oracle staging quality, "
            "registration-status mix, right types, and district gaps. Its ML "
            "comparison exposes 39 stored one-year holdout rows: the last-"
            "observation baseline averages 0.1394 RMSE, versus 0.2361 for "
            "linear regression; the baseline is better on average, while the "
            "linear model wins on 19 rows. Sparse histories limit conclusions.",
            styles["BodyText"],
        ),
        Paragraph(
            "The manual Jupyter workbook runs CSV profiling, EDA, charts, and "
            "the holdout model comparison without Flask. An optional final cell "
            "can ask the local Ollama assistant using the dedicated read-only "
            "Oracle account. Raw-CSV results may differ from Oracle-backed web "
            "summaries because the two begin with different validation stages.",
            styles["BodyText"],
        ),
        Paragraph("Limitations", styles["Heading2"]),
        Paragraph(
            "The supplied CSV's exact public-source provenance and date coverage "
            "must be verified before claiming the proposed public-source URL.",
            styles["BodyText"],
        ),
    ]
    table_data = [
        ["Evidence", "Result"],
        ["External/source rows", "12,000"],
        ["Clean staging rows", "11,380"],
        ["Loaded parcels", "11,140"],
        ["Reject log rows", "620"],
        ["Stored predictions", "39"],
        ["Python tests", "23 passed"],
    ]
    table = Table(table_data, colWidths=[7 * cm, 7 * cm])
    table.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#1F4E79")),
        ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
        ("GRID", (0, 0), (-1, -1), 0.5, colors.grey),
    ]))
    story.append(Spacer(1, 0.25 * cm))
    story.append(table)
    doc.build(story)
    print(OUTPUT)


if __name__ == "__main__":
    main()
