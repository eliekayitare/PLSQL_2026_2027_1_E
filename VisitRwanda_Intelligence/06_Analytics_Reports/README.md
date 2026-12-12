# Phase 06: Analytics and Reports

## 1. Overview

This phase analyzes Rwanda's tourism data to answer the eight questions in the VisitRwanda Intelligence project proposal.

SQL queries are used to retrieve and analyze tourism information from Oracle database tables. Python is used to create visualizations that make the findings easier to understand.

## 2. Project Questions

The eight questions addressed in this phase are:

1. How many tourists visited Rwanda during a selected period?
2. Which visitor groups contribute most?
3. Which years have the highest and lowest visitor numbers?
4. How have visitor numbers changed compared with previous periods?
5. How much revenue does tourism generate?
6. How much do visitors spend?
7. What is the predicted visitor demand for the next quarter, where sufficient historical data is available?
8. Which tourism periods may require better business preparation?

## 3. Folder Structure

```text
06_Analytics_Reports/
│
├── 1_questions_01_to_08.sql
│
├── 2_phase_06_findings.md
│
├── README.md
│
└── python/
    └── Analytics_charts.ipynb
```

## 4. SQL Analysis

The SQL file contains queries for all eight project questions.

| Question | Main analysis | Data source |
|---|---|---|
| Q1 | Annual visitor numbers and summary | VISITOR_STATISTICS |
| Q2 | Visitor group composition | VISITOR_STATISTICS |
| Q3 | Highest and lowest annual visitor numbers | PARK_VISITS |
| Q4 | Annual visitor changes | VISITOR_STATISTICS |
| Q5 | Tourism revenue | Supplementary NISR figures |
| Q6 | Average daily visitor expenditure | Supplementary NISR figures |
| Q7 | Annual visitor demand prediction | VISITOR_STATISTICS |
| Q8 | Annual visitor changes and business preparation | VISITOR_STATISTICS and ACCOMMODATION_CAPACITY |

## 5. Python Visualizations

Three charts were developed in the Python notebook:

1. Annual Park Visitor Trend in Rwanda (2005–2024).
2. Visitor Group Composition in Rwanda (2008–2024).
3. Annual Change in Rwanda Visitor Numbers (2009–2024).

The charts support the findings obtained from the SQL analysis.

## 6. Data Sources

The analysis uses the following Oracle tables:

- `VISITOR_STATISTICS`
- `PARK_VISITS`
- `ACCOMMODATION_CAPACITY`

Supplementary NISR travel revenue and visitor expenditure figures are also included in the relevant SQL queries.

## 7. Data Limitations

- Country-level visitor origin information was unavailable in the loaded destination tables. Visitor categories were analyzed instead.
- Quarterly visitor statistics were unavailable. Annual analysis and annual prediction were used as alternatives.
- Tourism revenue and visitor expenditure figures were supplementary and were not stored in the Oracle destination tables.
- Park visits and total tourist arrivals represent different measures and were analyzed separately.
- Missing accommodation values were preserved rather than automatically treated as zero.

## 8. Prediction

The detailed comparison of the Three-Year Moving Average and Linear Regression methods is documented in Phase 07.

Linear Regression was selected because it achieved the lower Mean Absolute Error.

The prediction system also generates a demand warning to help tourism businesses review their plans.

## 9. Findings

The main findings are documented in:

`2_phase_06_findings.md`

They cover visitor numbers, visitor groups, annual changes, tourism revenue, visitor expenditure, future demand and business preparation.

## 10. Conclusion

Phase 06 provides SQL-based analysis and Python visualizations for the eight questions in the VisitRwanda Intelligence project proposal.

Where the available data did not support the original quarterly or country-level analysis, an alternative was used and its limitation documented.