# Data quality: EICV7 profile and cleaning decisions

Source: NISR EICV7 microdata (12 files, see `data_prep/convert_eicv.py`).
Measured with `db/tests/phase2_profile.sql` on the staged files (8 Dec 2026).
The microdata itself is licensed and is not in this repository.

## 1. What the profile found

| Area | Check | Rows |
|---|---|---|
| Keys | households repeated / persons repeated / services repeated | 0 / 0 / 0 |
| Keys | persons, household rows, transfers with an unknown household | 0 |
| Keys | households with **two beneficiary members** in a support file (VUP DS 2, VUP ePW 1, NSDS 3) | 6 |
| Types | numeric columns holding text | 0 |
| Missing | district, weight, consumption, water source, sex, age | 0 |
| Missing | travel time to a service the household **does not use** | 67,118 |
| Missing | travel time to a service the household uses | 0 |
| Range | unknown district, weight <= 0, household size outside 1-30, age outside 0-120, sex outside 1/2 | 0 |
| Range | travel time to a service above 10 hours | 6 |
| Range | distance to a service above 50 km | 6 |
| Consistency | household size different from the number of persons listed | 0 |
| Outliers | consumption per adult equivalent above Q3 + 3 x IQR (median 663,909 RWF, maximum 34.5 million) | 713 |

Finding: the NISR data is clean. The real issues are few and specific, and the import
rules below handle each one. The rules still check every row, so a damaged or edited
file is caught (see the test file with deliberate errors).

## 2. Decisions

| # | Issue | Decision | Logged as |
|---|---|---|---|
| D1 | A household has two beneficiary members in one support file | One support record per household, programme and year (rule R2). The first row is loaded; the other member's row is rejected and kept with its amount | `REJECTED`, reason `DUP_HH` |
| D2 | No travel time because the service is not used | Load as NULL, never 0: "not used" is not "0 minutes", and 0 would make access look better than it is | not an error |
| D3 | Travel time above 10 hours or distance above 50 km | Only that value becomes NULL; the rest of the row (use, satisfaction) is kept | `CORRECTED`, reason `RANGE` |
| D4 | Consumption outliers | Kept and flagged `is_outlier = 'Y'`: they are real households counted by NISR, and deleting them would change the poverty rate | flag only |
| D5 | S9C has no health or education spending (only taxes, ceremonies, gifts) | Add the S8A1 (12 months) and S8A2 (4 weeks) expenditure modules; all rows are converted, PKG_IMPORT loads only the health items (S8A1 66-76, S8A2 55-65) | not an error |
| D6 | S8A2 amounts cover 4 weeks | Annualised x 13 (52 weeks / 4), stored as 12 months, so every amount is per year | not an error |
| D7 | Education, water and electricity spending exist only as totals in the poverty file | Loaded as EDUCATION (item 9001 = exp1) and HOUSING (9004 = exp4 water, 9005 = exp5 electricity) | not an error |

## 3. Codes used by the import

| Column | EICV7 codes | UHIS value |
|---|---|---|
| `ur` | 1 Urban, 2 Rural | URBAN / RURAL |
| `poverty` | 1 Severely poor, 2 Moderately poor, 3 Non poor | EXTREME_POOR / POOR / NON_POOR |
| `s5cq14` grid | 1 grid, 2 solar, 3 grid and solar, 4 no | Y for 1 and 3, else N |
| `s5cq20a` internet | 1 Yes, 2 No | Y / N |
| `s5cq2b` | minutes to fetch water and come back | water_minutes |
| `s1q1` sex | 1 Male, 2 Female | M / F |
| `s1q2` | relationship to head, 1-14 | relation_to_head |
| `s5fq1` use of service | 1 not at all, 2 sometimes, 3 often, 4 regularly, 5 not aware | use_frequency |
| `s5fq3a`, `s5fq3b` | hours and minutes to reach the service | minutes = hours x 60 + minutes |
| `s5fq4` | distance in metres | distance_km = metres / 1000 |
| `s5fq6` | 1 Satisfied, 2 Not satisfied | Y / N |
| `s3q2` insurance | 1 Yes, 2 No, 3 Don't know | Y / N / NULL |
| `s3q7`-`s3q12` | difficulty seeing, hearing, moving, remembering, communicating, self-care (1 none ... 4 cannot) | has_disability = Y when any domain is 3 or 4 (Washington Group cut-off), N when answered, else NULL |
| `s4aq7` | attended school in the last 12 months, 1 Yes, 2 No | Y / N |
| support flags | `s9d1q2`, `s9d2q1`, `s9d3q1`, `s9d4q1` = 1; `s9d5q2` = 1 (loan approved) | one BENEFICIARY_SUPPORT row, period_year 2024 |
| support amounts | `s9d1q4`, `s9d2q11`, `s9d3q10`, `s9d5q4`; NSDS = `s9d4q8a`+`b`+`c`+`d` (four quarters) | amount_rwf, received in the last 12 months |

Assumption: EICV7 ran from October 2023 to October 2024 and asks about the last 12 months,
so all programme support is recorded with period_year 2024 (`pkg_import.c_eicv7_year`).

### Spending, income and assets (piece 3)

| Source | Rows loaded | Rule |
|---|---|---|
| S9C `s9cq1` / `s9cq2` | amount > 0 | items 1, 2, 13 (taxes, other) = OTHER; 3-12 (mutual aid, gifts, weddings, funerals, religious) = SOCIAL |
| S8A1 `s8a1q0` 66-76, `s8a1q2` = 1 | `s8a1q3` | HEALTH. Item 71 is the insurance premium (Mutuelle, RAMA, MMI): kept, but excluded from out-of-pocket spending in the catastrophic indicator (WHO SDG 3.8.2) |
| S8A2 `s8a2q0` 55-65, `s8a2q2` = 1 | `s8a2q3` x 13 | HEALTH (medicines, consultations) |
| S9B `s9bq0` = 1 | `s9bq8` | HOUSEHOLD_INCOME, TRANSFER_IN, one row per sender. `s9bq7` ("sent any cash") is empty in every row, so it is not used |
| S10C `s10cq4` = 1 | institution `s10cq5`: 1-3 banks and microfinance = BANK_ACCOUNT, 4 = SACCO, 5-6 MoMo/MoKash = MOBILE_MONEY, 7 = OTHER | interest `s10cq7` = Y / N |
| S10C `s10cq8` = 1 | TONTINE | a person can have an account and a tontine: two rows |

## 4. Results of the full import (run_import.sql, 8 Dec 2026)

| Load | Read | Loaded | Corrected | Rejected |
|---|---:|---:|---:|---:|
| households | 15,054 | 15,054 | 0 | 0 |
| members | 62,110 | 62,110 | 0 | 0 |
| services | 225,810 | 225,810 | 6 (12 values) | 0 |
| programme support | 2,049 | 2,043 | 0 | 6 (`DUP_HH`, D1) |
| income | 25,039 | 25,039 | 0 | 0 |
| expenditure | 115,848 | 115,848 | 0 | 0 |
| assets | 56,218 | 56,218 | 0 | 0 |

Validation against the published figure: population-weighted poverty 27.37 %, extreme
poverty 5.44 % (SUM(weight x hh_size)); compare with the NISR EICV7 main indicators report.

Known limitation: NSDS amounts are missing for 559 of the 561 NSDS beneficiary rows.
NSDS beneficiary counts are used; NSDS amounts are not used in any calculation.
