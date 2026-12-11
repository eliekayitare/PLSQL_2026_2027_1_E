"""Generate short PDF final report covering problem, design, cleaning, results, 3 findings, and prediction."""
import json
from pathlib import Path
from fpdf import FPDF

ROOT = Path(__file__).resolve().parents[1]
CHARTS = ROOT / "reports" / "charts"
SUMMARY = json.loads((ROOT / "reports" / "analytics_summary.json").read_text(encoding="utf-8"))


def clean_text(text: str) -> str:
    return text.replace("\u2014", "-").replace("\u2013", "-").encode("latin-1", "replace").decode("latin-1")


class ReportPDF(FPDF):
    def header(self):
        self.set_font("Helvetica", "B", 9)
        self.set_text_color(80, 90, 105)
        self.cell(0, 6, "INSY 8311 | Household Electricity Consumption & Bill Forecasting System (MUHIRE Daddy - 29637)", align="R")
        self.ln(7)

    def footer(self):
        self.set_y(-12)
        self.set_font("Helvetica", "I", 8)
        self.set_text_color(120, 120, 120)
        self.cell(0, 8, f"Page {self.page_no()}", align="C")

    def section_title(self, title: str):
        self.set_font("Helvetica", "B", 11)
        self.set_text_color(20, 55, 110)
        self.cell(0, 6.5, clean_text(title), new_x="LMARGIN", new_y="NEXT")
        self.set_draw_color(37, 99, 235)
        self.line(10, self.get_y(), 200, self.get_y())
        self.ln(2)

    def body_text(self, text: str):
        self.set_font("Helvetica", "", 9.2)
        self.set_text_color(30, 30, 30)
        self.multi_cell(0, 4.5, clean_text(text))
        self.ln(1.5)


def build_pdf():
    pdf = ReportPDF()
    pdf.set_auto_page_break(auto=True, margin=15)
    pdf.add_page()

    # Title Block
    pdf.set_font("Helvetica", "B", 16)
    pdf.set_text_color(15, 35, 75)
    pdf.cell(0, 9, "ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)", align="C", new_x="LMARGIN", new_y="NEXT")
    pdf.set_font("Helvetica", "B", 13)
    pdf.cell(0, 7, "INSY 8311: Household Electricity Consumption & Bill Forecasting System", align="C", new_x="LMARGIN", new_y="NEXT")
    pdf.set_font("Helvetica", "", 10)
    pdf.set_text_color(70, 70, 70)
    pdf.cell(0, 6, "Student: MUHIRE Daddy (ID: 29637)  |  Instructor: Elie KAYITARE  |  2026-2027/1", align="C", new_x="LMARGIN", new_y="NEXT")
    pdf.ln(5)

    # 1. Problem Statement & Roles
    pdf.section_title("1. Problem Statement, Users & Roles")
    pdf.body_text(
        "Residential households and small businesses face unexpected monthly utility bill spikes and sudden prepaid "
        "CashPower token depletion because they lack visibility into hourly appliance demand, peak-hour behavior, and "
        "progressive tariff tiers (0-15, 15-50, >50 kWh). This Oracle PL/SQL system enforces strict role-based governance "
        "across three roles: (1) Household Consumer (registers appliances, sets monthly kWh/RWF budgets, logs smart-meter "
        "readings, tracks forecasts, and queries the AI assistant), (2) Utility Billing Officer (updates tariff brackets, "
        "validates consumption anomalies, inspects ETL rejections), and (3) System Administrator (governs user statuses/roles, "
        "runs ETL batches, and audits trigger logs)."
    )

    # 2. Database Design
    pdf.section_title("2. Database Design (13 Normalized Tables)")
    pdf.body_text(
        "Designed 13 Oracle tables with identity PKs, foreign keys, CHECK constraints, UNIQUE composite keys, and indexes: "
        "USERS, HOUSEHOLDS, SMART_METERS, APPLIANCES, TARIFF_TIERS, STAGING_RAW_ENERGY, ETL_BATCH_SUMMARY, "
        "ETL_REJECTION_LOG, CONSUMPTION_LOGS (unique meter_id + reading_timestamp), HOUSEHOLD_BUDGETS, MONTHLY_BILLS, "
        "BUDGET_ALERTS, and AUDIT_HISTORY."
    )

    # 3. Data Loading & Cleaning
    pdf.section_title("3. Staging ETL & PL/SQL Data Cleaning (PKG_ENERGY_ETL)")
    pdf.body_text(
        f"Loaded {SUMMARY['row_count']:,} real hourly smart-meter rows across {SUMMARY['unique_customers']} customers from "
        "Kaggle's 'Power Customer Energy Behavior Data' into STAGING_RAW_ENERGY (Batch 1), plus a 16-row QA validation "
        "feed (Batch 2) testing missing values, malformed timestamps/numbers, Watt-to-kWh and Fahrenheit-to-Celsius unit "
        "standardization, unsupported units (BTU/MJ), duplicate customer-hour timestamps, and sensor outliers (<0 or >15 kWh). "
        "PKG_ENERGY_ETL uses explicit cursors, BULK COLLECT (LIMIT 500), and FORALL SAVE EXCEPTIONS while routing rejected "
        "rows with error codes and payloads into ETL_REJECTION_LOG and updating ETL_BATCH_SUMMARY."
    )

    # 4. Business Rules, Triggers & Ask Your System
    pdf.section_title("4. PL/SQL Business Rules, Triggers & Interfaces")
    pdf.body_text(
        "Enforced 7 rules in PKG_SECURITY_CTX and PKG_ENERGY_APP with custom exceptions (ORA-20001 inactive/suspended user "
        "block, ORA-20002 unauthorized role, ORA-20003 sensor bounds, ORA-20004 duplicate timestamp, ORA-20005 invalid config, "
        "ORA-20006 ownership/not found, ORA-20007 inactive meter). Implemented 5 triggers: TRG_CONSUMPTION_VALIDATE_GUARD, "
        "TRG_CONSUMPTION_BUDGET_ALERT (auto-updates cumulative kWh/RWF and creates 80%/100% alerts), TRG_AUDIT_TARIFF_TIERS, "
        "TRG_AUDIT_USERS_STATUS, and TRG_AUDIT_CONSUMPTION_CHANGES. Option A Streamlit web app calls PL/SQL packages directly, "
        "while 'Ask Your System' uses local Ollama (qwen2.5-coder:7b) restricted strictly to read-only VW_* analytical views."
    )

    # 5. Findings & Forecast
    pdf.section_title("5. Key Findings & End-of-Month Bill Prediction")
    for title, desc in SUMMARY["findings"]:
        pdf.set_font("Helvetica", "B", 9.3)
        pdf.cell(0, 4.8, clean_text(title), new_x="LMARGIN", new_y="NEXT")
        pdf.body_text(desc)

    pdf.body_text(
        f"End-of-Month Forecast ({SUMMARY['forecast_month']}): Evaluated from Day-15 midpoint against actual EOM total "
        f"({SUMMARY['actual_eom_kwh']:,.2f} kWh). Moving Average projected {SUMMARY['moving_avg_eom_kwh']:,.2f} kWh "
        f"({SUMMARY['moving_avg_error_pct']}% error) and Linear Regression projected {SUMMARY['linear_reg_eom_kwh']:,.2f} kWh "
        f"({SUMMARY['linear_reg_error_pct']}% error). Example household {SUMMARY['sample_customer_id']} projected "
        f"{SUMMARY['sample_projected_eom_kwh']} kWh (estimated progressive bill: {SUMMARY['sample_projected_eom_bill_rwf']:,.2f} RWF), "
        "triggering FORECAST_OVERRUN warnings when projected usage exceeds household budgets."
    )

    # Page 2: Charts 1-2
    pdf.add_page()
    pdf.section_title("6. Analytical Results & Visual Evidence")
    for fname, cap in [
        ("q1_hourly_behavior_consumption.png", "Figure 1 (Q1): Hourly Average Consumption by Behavior Category"),
        ("q2_household_appliance_drivers.png", "Figure 2 (Q2): Customer Type, EV Ownership & Appliance Correlations"),
    ]:
        p = CHARTS / fname
        if p.exists():
            pdf.set_font("Helvetica", "B", 9.5)
            pdf.cell(0, 6, cap, new_x="LMARGIN", new_y="NEXT")
            pdf.image(str(p), w=185)
            pdf.ln(3)

    # Page 3: Charts 3-4
    pdf.add_page()
    for fname, cap in [
        ("q3_monthly_seasonal_trends.png", "Figure 3 (Q3): Monthly Total kWh & Mean Temperature Across Seasons"),
        ("q4_eom_forecast_comparison.png", "Figure 4 (Q4): EOM Projection (Linear Regression vs Moving Average)"),
    ]:
        p = CHARTS / fname
        if p.exists():
            pdf.set_font("Helvetica", "B", 9.5)
            pdf.cell(0, 6, cap, new_x="LMARGIN", new_y="NEXT")
            pdf.image(str(p), w=185)
            pdf.ln(3)

    # Page 4: Chart 5
    pdf.add_page()
    p5 = CHARTS / "q5_daily_spikes_over_40pct.png"
    if p5.exists():
        pdf.set_font("Helvetica", "B", 9.5)
        pdf.cell(0, 6, "Figure 5 (Q5): Top 15 Daily Consumption Spikes >40% Above Moving Average", new_x="LMARGIN", new_y="NEXT")
        pdf.image(str(p5), w=185)

    out_pdf = ROOT / "reports" / "29637_MUHIRE_Daddy_Final_Report.pdf"
    pdf.output(str(out_pdf))
    print("Generated PDF report:", out_pdf)


if __name__ == "__main__":
    build_pdf()
