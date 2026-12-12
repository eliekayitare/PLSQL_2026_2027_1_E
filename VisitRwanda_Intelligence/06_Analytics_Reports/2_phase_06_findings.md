# Phase 06: Analytics and Reports — Findings

## 1. Objective

The objective of this phase is to analyze Rwanda's tourism data and answer the eight questions in the VisitRwanda Intelligence project proposal.

The analysis uses SQL queries, Oracle database records, supplementary NISR figures and Python visualizations.

## 2. Question 1: How many tourists visited Rwanda during a selected period?

**Source:** `VISITOR_STATISTICS`

**Available period:** 2008–2024

The analysis examines:
- Annual visitor numbers.
- Total of the recorded annual visitor counts.
- Average annual visitor numbers.
- Highest and lowest annual visitor counts.

**Current findings:**
- Number of annual records: 17.
- Sum of annual visitor counts: 1,316,474.
- Average annual visitors: 77,439.65.
- Highest annual visitor count: 150,525.
- Lowest annual visitor count: 36,019.

**Interpretation:**

The figures describe annual visitor counts. Their sum is not the number of unique individuals who visited Rwanda over the entire period.

## 3. Question 2: Which visitor groups contribute most?

**Source:** `VISITOR_STATISTICS`

The loaded database supports analysis by visitor category rather than country of origin.

| Visitor group | Count | Percentage |
|---|---:|---:|
| Foreign Visits | 824,506 | 62.63% |
| Rwandan Residents | 373,250 | 28.35% |
| Foreign Residents | 118,718 | 9.02% |

**Interpretation:**

Foreign Visits represent the largest category in the available historical records.

These percentages represent shares of accumulated annual category counts, not unique individual visitors.

## 4. Question 3: Which years have the highest and lowest visitor numbers?

**Source:** `PARK_VISITS`

Annual analysis is used because quarterly visitor records are unavailable.

Current findings:
- Highest recorded year: 2024 — 150,525 visitors.
- Lowest recorded year: 2005 — 24,120 visitors.

**Interpretation:**

The analysis identifies the highest and lowest recorded annual park visitor counts. Park visits are different from total tourist arrivals and are therefore analyzed separately.

## 5. Question 4: How have visitor numbers changed compared with previous periods?

**Source:** `VISITOR_STATISTICS`

The analysis uses annual visitor numbers and compares each year with the previous year.

Current findings:
- 2020 recorded a decline of 67.59%.
- 2022 recorded an increase of 138.33%.
- 2024 recorded an increase of 10.79%.
- Overall change between 2008 and 2024 was an increase of 249.38%.

**Interpretation:**

The results show substantial changes in visitor numbers, including a major decline followed by recovery.

## 6. Question 5: How much revenue does tourism generate?

**Source:** Supplementary NISR travel revenue figures.

**Unit:** Million USD.

| Year | Tourism revenue |
|---|---:|
| 2023 | 563.9 |
| 2024 | 579.5 |
| 2025 | 604.5 |

**Interpretation:**

The supplementary figures show an increase in reported tourism revenue over these years.

**Limitation:**

These figures are included directly in the SQL query. They are not stored in the Oracle destination tables.

## 7. Question 6: How much do visitors spend?

**Source:** Supplementary NISR visitor expenditure information.

**Period:** November 2025 – January 2026.

**Unit:** USD per visitor per day.

The analysis examines average daily expenditure according to:
- Travel mode.
- Region of origin.
- Purpose of travel.

Current finding:
- The highest recorded value in the supplied expenditure data was USD 180 per visitor per day for air travellers from the Rest of the World travelling for holidays.

**Interpretation:**

Visitor spending differs according to travel mode, region and purpose of travel.

Missing expenditure values are preserved as NULL rather than treated as zero.

**Limitation:**

The supplementary expenditure information is included directly in the SQL query and is not stored in Oracle destination tables.

## 8. Question 7: What is the predicted visitor demand for the next quarter?

**Original proposal question:** Predict visitor demand for the next quarter, where sufficient historical data is available.

**Adaptation:** Annual visitor demand prediction is used because sufficient quarterly historical data is unavailable.

**Source:** `VISITOR_STATISTICS`

Two prediction methods were compared in Phase 07:

1. Three-Year Moving Average.
2. Linear Regression.

Linear Regression was selected because it achieved the lower Mean Absolute Error.

Current forecast results:

| Year | Predicted annual visitors |
|---|---:|
| 2025 | 121,182 |
| 2026 | 126,043 |
| 2027 | 130,903 |

**Interpretation:**

The model estimates 130,903 annual visitors for 2027.

These values are predictions, not actual visitor counts.

The detailed comparison, prediction procedure, Python analysis and demand-warning implementation are documented in Phase 07.

## 9. Question 8: Which tourism periods may require better business preparation?

**Sources:** `VISITOR_STATISTICS` and `ACCOMMODATION_CAPACITY`.

The analysis uses annual visitor changes to identify years that may require business attention.

Current findings:
- The 2020 decline indicates a period when tourism businesses may need to review operating costs and resource commitments.
- The recovery recorded in 2022 and continued growth through 2024 indicate a need to prepare resources for increasing demand.
- The 2027 forecast is lower than the 2024 actual visitor count, suggesting that businesses should review future plans.

### Accommodation capacity in 2024

| Province | Rooms | Accommodation establishments |
|---|---:|---:|
| Kigali | 11,428 | 550 |
| Eastern | 4,153 | 291 |
| Northern | 2,652 | 188 |
| Southern | 2,621 | 145 |
| Western | 4,476 | 286 |
| **Total** | **25,330** | **1,460** |

**Interpretation:**

Accommodation capacity is concentrated differently across Rwanda's provinces. This information can help businesses understand the distribution of accommodation resources.

**Limitation:**

The available analysis is annual. It does not identify exact busy or quiet quarters because quarterly visitor data is unavailable.

## 10. Data Limitations

1. Country-level visitor origin data was unavailable in the loaded destination tables. Visitor categories were analyzed instead.
2. Quarterly visitor statistics were unavailable. Annual comparisons and predictions were used as alternatives.
3. Tourism revenue and expenditure figures were supplementary and were not stored in the Oracle destination tables.
4. Park visits and total tourist arrivals measure different things and were analyzed separately.
5. Some accommodation capacity records were missing. Missing values were not automatically converted to zero.
6. Annual predictions are estimates and should not be treated as guaranteed future visitor numbers.

## 11. Conclusion

Phase 06 analyzes Rwanda's tourism data to answer all eight questions in the project proposal.

The analysis covers visitor numbers, visitor categories, annual changes, tourism revenue, visitor expenditure, predicted demand and business preparation.

Where the required quarterly or country-level data was unavailable, an alternative analysis was used and its limitation documented.

The findings provide a foundation for the tourism analytics and prediction features of VisitRwanda Intelligence.