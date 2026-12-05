# EICV7 Rwanda Household Poverty Analysis — Data README

## 1. Dataset identity

| Metadata | Description |
|---|---|
| Survey | Rwanda Integrated Household Living Conditions Survey (EICV7) |
| Survey period | October 2023 – October 2024 |
| Dataset sample | Cross-sectional sample |
| Producer | National Institute of Statistics of Rwanda (NISR), Ministry of Finance and Economic Planning |
| DDI identifier | `RWA-NISR-EICV7-2023-2024-v01` |
| Public-use version | v1, edited anonymous dataset |
| Geographic coverage | Rwanda, rural and urban; designed for province- and district-level estimates of key indicators |
| Units of analysis | Households and individuals |
| Core poverty file | `CS_EICV7_poverty_file` |
| Core file observations | 15,054 households |
| Core file variables | 32 |
| Source documentation | NISR Rwanda National Data Archive, EICV7 DDI documentation (report generated 30 May 2025) |

The survey was collected over nine cycles to capture seasonal variation in household income and consumption. The survey documentation reports 15,054 completed interviews from 15,066 targeted households (response rate above 99%).

## 2. Core household poverty file

**File/table:** `CS_EICV7_poverty_file`  
**Unit of observation:** One household per record (15,054 records).  
**Primary household identifier:** `hhid`.

The following are the 32 variables documented for this file. Descriptions follow the labels in the NISR documentation; where a label is abbreviated, the README does not assume an undocumented definition.

| Column name | Description / meaning | Data type in DDI |
|---|---|---|
| `hhid` | Household identification number; use to identify and link household records. | Numeric, continuous |
| `clust` | Enumeration-area / sampling cluster identifier (“Clust” in source). | Numeric, continuous |
| `province` | Province code. | Numeric, discrete |
| `district` | District code. | Numeric, discrete |
| `ur` | Area of residence (urban/rural classification; exact numeric codes require the value-label codebook). | Numeric, discrete |
| `ae` | Household size adjusted by adult-equivalence (“hhsize A/E” in source). | Numeric, continuous |
| `member` | Household size / number of members (“hhsize” in source). | Numeric, discrete |
| `Food_at_school` | Education expenses / food at school. | Numeric, continuous |
| `exp1` | Total education expenditures. | Numeric, continuous |
| `exp2` | Imputed rents. | Numeric, continuous |
| `exp3` | Actual rents. | Numeric, continuous |
| `exp4` | Water expenses. | Numeric, continuous |
| `exp5` | Electricity expenses. | Numeric, continuous |
| `exp6` | Annual non-food expenditures. | Numeric, continuous |
| `exp7` | Monthly non-food expenditures. | Numeric, continuous |
| `exp8` | Frequent non-food expenditures. | Numeric, continuous |
| `exp9` | Food consumption at home. | Numeric, continuous |
| `exp10` | Food outside-home expenditures. | Numeric, continuous |
| `exp11` | Use values of durable goods. | Numeric, continuous |
| `hh_index` | Household index. The documentation does not further define its construction in this variable list. | Numeric, continuous |
| `weight` | Household sampling weight. Use for household-level population-representative estimates. | Numeric, continuous |
| `pop_wt` | Population weight. Use where the analysis unit/estimate is population-based, following the survey methodology. | Numeric, continuous |
| `sol_jan` | Aggregate consumption per adult-equivalent at January 2024 prices. | Numeric, continuous |
| `quintile` | Quintile of real consumption per adult-equivalent. | Numeric, discrete |
| `food` | Total food expenditures. | Numeric, continuous |
| `cons1` | Aggregate consumption. | Numeric, continuous |
| `cons1ae` | Aggregate consumption per adult-equivalent. | Numeric, continuous |
| `pov_jan` | Total poverty headcount ratio / poverty indicator (source label). | Numeric, discrete |
| `poverty` | Welfare categories. | Numeric, discrete |
| `epov_jan` | Extreme poverty headcount ratio / extreme poverty indicator (source label). | Numeric, discrete |
| `Poverty_line` | Value of the poverty line at January 2024 prices. | Numeric, discrete |
| `Extreme_line` | Value of the food poverty line at January 2024 prices. | Numeric, discrete |

### Important interpretation notes

- `cons1ae` is aggregate consumption per adult-equivalent; `sol_jan` is explicitly labelled as consumption per adult-equivalent at January 2024 prices. Check the data and methodological report before treating these as interchangeable.
- `Poverty_line` and `Extreme_line` are poverty thresholds expressed at January 2024 prices. The DDI variable list does not state their currency/unit or whether each record repeats a common threshold or contains a geographically adjusted threshold. Verify against the EICV7 poverty methodology before applying them.
- The source labels `pov_jan` and `epov_jan` as headcount ratios in the core file, while linked files sometimes label them “Poverty Rate” or “Extreme Poverty”. Inspect their actual values and value labels before interpreting them as binary household flags or continuous rates.
- `poverty` is the welfare-category variable. Its category names and numeric code meanings are not provided in the variable list reproduced in the DDI. Obtain the official value labels/codebook before assigning meanings such as poor/non-poor.
- `quintile` is an ordinal consumption group. Do not assume which numeric code represents the poorest or richest group until the value labels are checked.
- The DDI variable inventory gives storage types (continuous/discrete and numeric); it does not provide full units, value labels, missing-value codes, or derivation formulas for every field.

## 3. Supporting data files for richer household poverty analysis

The core poverty file is useful for consumption-based poverty analysis. The DDI also documents related files that can add explanatory variables and support multidimensional analysis. These files are not all one-row-per-household; check their observation unit before merging.

| Dataset/file name | Records | Variables | Content and potential analytical use |
|---|---:|---:|---|
| `CS_S0_S1_S2_S3_S4_S6A_S6B_S6C_Person` | 62,110 | 157 | Person-level demographics, migration, health, education, digital access, employment and time use. |
| `CS_S01_S5_S7_Household` | 15,054 | 112 | Household characteristics, dwelling, housing costs, water, electricity, sanitation, shocks, livestock and welfare/weight fields. |
| `CS_S5F_access_to_services` | 225,810 | 22 | Household access to basic services, distance, travel time, transport and service satisfaction. |
| `CS_S8A1_Expenditure` | 1,159,158 | 17 | Expenditure records, section 8A1. |
| `CS_S8A2_Expenditure` | 978,382 | 17 | Expenditure records, section 8A2. |
| `CS_S8A3_Expenditure` | 346,220 | 21 | Expenditure records, section 8A3. |
| `CS_S8B_Food_Expenditure_Consumption` | 2,227,992 | 68 | Food expenditure and consumption records, including food source/consumption details. |
| `CS_S8C_Food_Away_from_home` | 62,110 | 72 | Food consumed away from home. |
| `CS_S9A_transfers_out` | 68,175 | 25 | Household transfers given / transfers out. |
| `CS_S9B_transfers_in` | 33,353 | 22 | Transfers received by households. |
| `CS_S9C_other_expenditure` | 198,588 | 13 | Other household expenditure. |
| `CS_S9D1_Direct_Support` | 15,056 | 37 | Direct support / VUP-related support. |
| `CS_S9D2_Classic_Public_Work` | 15,054 | 40 | Classic public works / VUP component. |
| `CS_S9D3_Expanded_Public_Work` | 15,055 | 41 | Expanded public works / VUP component. |
| `CS_S9D4_NSDS` | 15,057 | 46 | Nutrition Sensitive Direct Support (NSDS). |
| `CS_S9D5_Financial_Services` | 15,054 | 23 | VUP financial services and loans. |
| `CS_S9E_other_income` | 397,176 | 15 | Other household income. |
| `CS_S10A1_A2_credits` | 20,509 | 20 | Credit access, loan applications, borrowing and repayment. |
| `CS_S10B_durables` | 406,458 | 19 | Durable goods ownership, quantity and current value. |
| `CS_S10C_Savings` | 43,810 | 19 | Bank/mobile-money/tontine accounts and savings participation. |

### 3.1 Useful fields in the household characteristics file

Dataset: `CS_S01_S5_S7_Household`. The following fields are especially relevant to household living conditions. They are listed using the names and labels in the DDI.

| Column name | Description |
|---|---|
| `s5aq1` | Type of habitat |
| `s5aq2` | Type of dwelling |
| `s5aq3` | Number of rooms used for sleeping |
| `s5aq4y`, `s5aq4m` | Duration the household has inhabited the dwelling (years/months) |
| `s5aq7` | Owner of the dwelling |
| `s5aq8` | Current occupancy status |
| `s5bq1` | Current estimated value of dwelling if sold |
| `s5bq2a`, `s5bq2b` | Estimated rent and its time period |
| `s5bq3a`, `s5bq3b` | Actual cash rent paid and its time period |
| `s5cq1` | Main source of water used by household |
| `s5cq2a`, `s5cq2b` | Distance to water source and round-trip collection time |
| `s5cq3` | Main source of drinking water |
| `s5cq8` | Whether the household lacked sufficient water at any time in the previous four weeks |
| `s5cq14` | Whether the household is connected to the electricity grid |
| `s5cq16` | Main source of energy for home lighting |
| `s5cq17` | Main source of electricity mostly used |
| `s5cq20` | Electricity payment over the last four weeks |
| `s5cq20a` | Whether the household has an internet connection |
| `s5cq21` | Type of primary cook stove |
| `s5cq22a`, `s5cq22b`, `s5cq22c` | Main cooking-fuel sources (first, second and third most used) |
| `s5cq24` | Household rubbish/garbage disposal method |
| `s5cq25` | Type of toilet used |
| `s5cq26` | Whether toilet facility is shared |
| `s5dq1` | Main exterior wall construction material |
| `s5dq2` | Main roofing material |
| `s5dq3` | Main floor material |
| `s5dq4` | Dwelling floor area (outside, as labelled in source) |
| `s5eq1` | Whether an unusual negative situation affected the household |
| `s5eq2a`, `s5eq2b`, `s5eq2c` | Main household problems/shocks (first, second and third most severe) |
| `s5eq3a`, `s5eq3b`, `s5eq3c` | Household responses to consequences of shocks |
| `s5eq4a`, `s5eq4b`, `s5eq4c` | Months taken to recover from the reported shock |
| `s7aq4` | Whether any household member owned/raised livestock |
| `s7aq4a`–`s7aq4f` | Household counts of cattle, goats, sheep, pigs, poultry and other livestock |
| `weight` | Household weight |
| `pop_wt` | Population weight |
| `strata_id` | Sampling stratum identifier |
| `pov_jan`, `epov_jan`, `poverty`, `quintile` | Poverty/welfare outcomes and consumption quintile fields included in this file |

### 3.2 Useful fields in the person characteristics file

Dataset: `CS_S0_S1_S2_S3_S4_S6A_S6B_S6C_Person`. This file has multiple records per household (62,110 people). Selected fields include:

| Column name | Description |
|---|---|
| `pid` | Person ID number |
| `s1q1` | Sex |
| `s1q2` | Relationship to household head |
| `s1q3y`, `s1q3m` | Age in years/months |
| `s1q4` | Marital status |
| `s1q7a`, `s1q7` | Absence during the previous 12 months and duration away |
| `s3q2` | Current health insurance coverage |
| `s3q4` | Illness or injury in the previous four weeks |
| `s3q5` | Medical consultation in the previous four weeks |
| `s3q7`–`s3q12` | Difficulties seeing, hearing, moving, remembering/concentrating, communicating and self-care |
| `s4aq1` | Ever attended school or organized learning |
| `s4aq2` | Highest class successfully attended |
| `s4aq2a` | Years of schooling completed at that level |
| `s4aq3` | Highest diploma/certificate/degree obtained |
| `s4aq7` | Attended school in the previous 12 months |
| `s4bq4`–`s4bq7` | Ability to read, write and perform written calculations |
| `s4bq8` | Owns a mobile telephone |
| `s4bq13a` | Owns a computer |
| `s4bq15` | Used the internet in the previous three months |
| `s6aq2` | Worked on own farm without payment |
| `s6aq4` | Carried out agricultural activity |
| `s6aq5` | Worked for salary/wages in non-farm sector |
| `s6aq6` | Ran a non-farm business for cash or profit |
| `s6aq7` | Worked in a non-farm business |
| `s6bq1`, `s6bq2` | Usual weekly hours and hours actually worked in the previous seven days |
| `s6bq3` | ISCO level 1 occupation classification |
| `s6bq4` | ISIC level 1 industry classification |
| `s6bq7` | Status in economic activity |
| `s6bq9a`, `s6bq9b` | Usual earnings in main job (amount and unit) |

The DDI contains additional variables beyond those listed here. Refer to the full variable inventory for complete person-level and household-level fields.

## 4. Join keys and table structure

Use the following identifiers as documented:

- `hhid`: household identifier. This is the main key for linking household-level records.
- `pid`: person identifier within the household/person datasets. Use with `hhid` when identifying a person.
- `clust`: cluster identifier.
- `province`, `district`, `ur`: geographic/residence identifiers.
- `strata_id`: sampling stratum identifier, where present.

**Recommended linkage pattern:**

- Household poverty file ↔ household characteristics: join on `hhid`.
- Household poverty file ↔ person file: join on `hhid`, retaining multiple person rows per household.
- Person file ↔ person-level modules: use `hhid` and `pid` where both are available.
- Expenditure, food, transfer, asset and service-access files may contain multiple rows per household. Aggregate them to the household level using the relevant item/period/quantity fields before joining to a one-row-per-household modelling table.

Do not join a one-to-many file directly to the poverty file and then treat the expanded rows as independent households. This duplicates household outcomes and can bias analysis.

## 5. Suggested poverty-analysis domains

The following domains can be investigated using the documented EICV7 files:

| Domain | Relevant data |
|---|---|
| Consumption and expenditure welfare | `cons1`, `cons1ae`, `sol_jan`, `food`, `exp1`–`exp11`, food and expenditure modules |
| Poverty outcome/reference classification | `pov_jan`, `epov_jan`, `poverty`, `Poverty_line`, `Extreme_line`, `quintile` |
| Household size and dependency context | `member`, `ae`, person-level age and relationship fields |
| Housing quality and tenure | Dwelling type, rooms, tenure, rent, dwelling value and construction materials |
| Water, sanitation and hygiene | Water source, collection distance/time, water sufficiency, toilet type and sharing |
| Energy and connectivity | Electricity connection, lighting, cooking fuel, stove, internet access |
| Education | School attendance, attainment, literacy, education expenses and school feeding |
| Health and disability | Insurance, illness, care-seeking and functional difficulties |
| Employment and livelihoods | Employment status, occupation, industry, hours worked and earnings |
| Agriculture and productive assets | Agricultural activity, livestock and durable goods |
| Financial inclusion | Loans, credit, savings, bank/mobile-money/tontine accounts |
| Social protection and transfers | VUP components, direct support, NSDS, transfers received and other income |
| Vulnerability and resilience | Household shocks, coping responses and recovery time |
| Access to services | Service distance, travel time, use and satisfaction |

These are analytical groupings based on the documented survey questions; they are not an official NISR multidimensional poverty index.

## 6. Sampling, weights and representativeness

The EICV7 cross-sectional sample used a stratified, two-stage design:

1. The country's 30 districts were used as strata.
2. Enumeration areas (EAs) were selected using probability proportional to size (PPS).
3. Nine households were selected per sampled EA.
4. The sample was distributed across nine cycles over the October 2023–October 2024 fieldwork period.

The DDI states that cross-sectional weights were calculated from selection probabilities at each sampling stage. Non-interviewed households were replaced, resulting in nine completed interviews per sampled cluster; the documentation says no additional non-response adjustment was needed for the cross-sectional weights.

For population-representative estimates, use the appropriate survey weight and account for the survey design (including strata and cluster structure). Do not treat the raw sample as a simple random sample. Confirm the correct weight for the particular unit of analysis: household estimates and person/population estimates are not interchangeable.

## 7. Poverty analysis and machine-learning guidance

### A. Descriptive poverty analysis

- Use `pov_jan`, `epov_jan` and `poverty` to describe the survey's documented poverty/welfare outcomes after checking value labels.
- Use `weight` for household-weighted estimates, and verify whether `pop_wt` is appropriate for a population/person estimate.
- Compare poverty outcomes across `province`, `district` and `ur`, applying survey weights and design.
- Examine `cons1ae` and `sol_jan` alongside the poverty thresholds, after confirming units and definitions in the official methodology.

### B. Predictive modelling

If the objective is to predict poverty status for a household:

- Define the target using an official outcome field only after validating its value labels and meaning.
- Exclude target-derived fields and direct leakage variables from model predictors. In particular, do not use `pov_jan`, `epov_jan`, `poverty`, `quintile`, `cons1`, `cons1ae`, `sol_jan`, `Poverty_line` or `Extreme_line` as predictors when the target is derived from those same welfare/consumption calculations.
- Decide whether consumption/expenditure fields are allowed. If the aim is to estimate poverty using easy-to-collect proxy indicators, exclude the consumption aggregates and expenditure variables that directly construct the official welfare measure.
- Split data by household, not by individual or duplicated item rows. Keep all members/items from a household in the same train/test partition.
- For national generalization, consider geographic or cluster-aware validation; random row splitting can overstate performance when related observations are split across sets.
- Report weighted as well as unweighted performance where appropriate, and document the validation design.

### C. Multidimensional analysis

Housing, education, health, water, sanitation, energy, employment, assets and social protection can be analysed as separate deprivation dimensions. Do not label a custom combination as the official NISR poverty measure unless it follows NISR's published methodology.

## 8. Data quality, coding and limitations

- Most variables in the DDI are stored as numeric codes, including discrete categorical variables. Numeric storage does **not** mean the numbers are continuous measurements.
- The DDI variable list does not show all category/value labels. Retrieve the official dataset codebook/value labels before interpreting codes for sex, residence, education, dwelling, water, sanitation, poverty categories, quintiles, etc.
- Do not assume missing values are coded as zero. Check the dataset's missing-value conventions and inspect missingness by variable.
- Check currency, unit and reference period for every expenditure, income, rent and asset-value variable before combining them.
- Some variables refer to the previous 7 days, 4 weeks, 12 months, school years or a specific reference period. Preserve those periods in derived features.
- EICV7 changed some questionnaire modules relative to earlier rounds. For example, the employment section focuses on the respondent's main job, and the consumption module distinguishes food consumption sources and non-food purchases/in-kind receipts. Avoid assuming perfect comparability with older EICV rounds without harmonization.
- Several auxiliary files are item-level or person-level and have many more records than households. Aggregate or link them at the correct level.
- The DDI inventory's “continuous/discrete” labels are storage/measurement descriptions, not a substitute for a complete statistical codebook.

## 9. Provenance and citation

Source: **National Institute of Statistics of Rwanda (NISR), Rwanda – Integrated Household Living Conditions Survey (EICV7), 2023–2024, Cross-Sectional Sample**, Rwanda National Data Archive, DDI document `RWA-NISR-EICV7-2023-2024-v01`, report generated 30 May 2025.

The core poverty-file variable inventory appears on printed pages 12–13 of the DDI. Person-level variables appear from printed page 14 onward; household characteristics appear from printed page 19 onward; expenditure, food, transfer, credit, durable-goods and savings files are documented in the subsequent file descriptions.

**Important:** This README is a practical data guide based on the supplied DDI documentation. It is not a replacement for the original questionnaire, full value-label/codebook, microdata, or EICV7 methodological report. Where the DDI does not define a code, unit or derivation, this README explicitly leaves it for verification rather than guessing.
