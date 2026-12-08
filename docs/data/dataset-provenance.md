# Dataset Provenance — 2024 National Survey of Children's Health

## 1. Dataset selected for this project

The project proposal identifies the **2024 National Survey of Children's Health (NSCH), CAHMI Data Resource Center CSV Indicator Dataset** as its secondary-analysis dataset.

The dataset is provided through the Child and Adolescent Health Measurement Initiative (CAHMI), Data Resource Center for Child and Adolescent Health. The underlying National Survey of Children's Health is supported by the U.S. Department of Health and Human Services, Health Resources and Services Administration (HRSA), Maternal and Child Health Bureau (MCHB), with data collected by the U.S. Census Bureau.

- Dataset year: 2024
- Dataset type: CSV Indicator Dataset
- Geographic scope: United States
- Reporting basis: caregiver-reported survey responses
- Provider identified in the proposal: CAHMI / Data Resource Center for Child and Adolescent Health
- Dataset portal: https://www.childhealthdata.org/dataset
- Original survey data page: https://www.census.gov/programs-surveys/nsch/data/datasets.2024.html
- HRSA/MCHB survey information: https://mchb.hrsa.gov/data/national-surveys

## 2. Files supplied with the project materials

The supplied archive contains:

1. `NSCH 2024e_Topical_CAHMI_DRC.csv` — the main topical indicator data file.
2. `2024 NSCH Codebook_CAHMI_DRC.pdf` — codebook/reference documentation.
3. `NSCH_2024e_Topical_Variable Labels_CAHMI_DRC.xlsx` — variable names and human-readable labels.

The CSV is included in the downloaded archive but is intentionally not copied into this documentation bundle or committed to Git. Keep the original data in the local `data/raw/` directory, subject to the provider's terms and access conditions.

## 3. Verified local file profile

The CSV supplied in the project archive was inspected locally.

| Property | Verified value |
|---|---:|
| Data rows (excluding header) | 51,375 |
| Columns | 902 |
| CSV file size | 110,417,528 bytes (approximately 105.3 MiB) |
| Variable-label workbook | 903 rows including header; 2 columns |
| Workbook sheet | `Sheet1` |

These figures describe the exact local file inspected. Re-check them if a replacement or updated download is obtained.

## 4. Autism-related variables named in the proposal

The proposal identifies these public-use variables:

| Variable | Label in supplied variable-label workbook | Intended use |
|---|---|---|
| `K2Q35A` | Autism ASD | Survey response concerning whether a health-care provider ever told the caregiver that the child has autism/ASD. Confirm response codes in the codebook before analysis. |
| `K2Q35B` | Autism ASD Currently | Survey response concerning whether the child currently has autism/ASD, conditional on the prior question. Confirm skip patterns and response codes in the codebook. |
| `K2Q35C` | Autism ASD Severity Description | Caregiver-reported severity description. Confirm applicable population, response categories and missing/skip codes in the codebook. |

The raw CSV also contains `K2Q35A_1_YEARS`, labelled `Autism ASD - First Told Age in Years`. This is an additional related field present in the supplied variable-label workbook. Do not use it without reviewing the codebook and confirming its analytical meaning and valid values.

**Important:** The codebook explains that a derived current-autism indicator uses the ever-told and currently-has-condition responses, and that an ever-told response alone does not establish current prevalence. The derived indicator described in the codebook is restricted to children aged 3–17 for that measure. Apply the codebook's age and denominator rules when reproducing any official indicator.

## 5. Correct interpretation and project boundary

This survey is used for secondary, population-level analysis and to inform the project's analytical design. It is not the source of the application's individual child profiles, support goals, activities or observations.

The NSCH is a U.S. survey. Its results must not be presented as representative of children in Rwanda. Caregiver reports are survey responses, not independent clinical verification.

The application itself will use synthetic child records during development and demonstrations. Any future use of real child information requires an appropriate lawful basis, informed governance, access controls and privacy safeguards.

## 6. Dataset ownership, acknowledgement and citation

The project proposal attributes the CSV Indicator Dataset to CAHMI / Data Resource Center for Child and Adolescent Health and identifies the underlying NSCH as an HRSA/MCHB survey collected by the U.S. Census Bureau.

Use the provider's current terms and required acknowledgement when redistributing, quoting or publishing derived material. Do not assume that the right to download a dataset also grants permission to republish the raw microdata.

Suggested acknowledgement, aligned with the proposal:

> Child and Adolescent Health Measurement Initiative (CAHMI). (2026). 2024 National Survey of Children's Health, CSV Indicator Dataset. Data Resource Center for Child and Adolescent Health, supported by the U.S. Department of Health and Human Services, Health Resources and Services Administration (HRSA), Maternal and Child Health Bureau (MCHB). Retrieved November 18, 2026, from https://www.childhealthdata.org/.

Original survey source: Health Resources and Services Administration, Maternal and Child Health Bureau, National Survey of Children's Health; data collected by the U.S. Census Bureau. https://mchb.hrsa.gov/data/national-surveys

## 7. Reproducibility record

For each data download or replacement, record:

- download date and source URL;
- exact filename and file size;
- SHA-256 checksum;
- row and column counts;
- codebook/version used;
- any transformations performed;
- the person/process that performed the import.

Do not overwrite the original raw file during cleaning. Preserve it unchanged and create cleaned/staged derivatives through repeatable scripts or SQL.
