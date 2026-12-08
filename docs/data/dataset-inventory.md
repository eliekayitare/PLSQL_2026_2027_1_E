# Dataset Inventory and Initial Data Dictionary

## 1. Purpose

This document records the files supplied for the NSCH analysis and the first set of variables relevant to the proposal. It is an initial inventory, not a complete 902-column data dictionary.

## 2. Supplied data assets

| Asset | Filename | Role | Repository handling |
|---|---|---|---|
| Main dataset | `NSCH 2024e_Topical_CAHMI_DRC.csv` | 2024 NSCH topical indicator records | Keep locally under `data/raw/`; do not commit the 110 MB CSV to ordinary Git. |
| Codebook | `2024 NSCH Codebook_CAHMI_DRC.pdf` | Definitions, universes, coding, derived measures and interpretation | Keep a project reference copy under `docs/data/reference/` if provider terms permit. |
| Variable labels | `NSCH_2024e_Topical_Variable Labels_CAHMI_DRC.xlsx` | Variable-name-to-label mapping | Keep a reference copy under `docs/data/reference/` if provider terms permit. |

## 3. Initial file profile

- Rows: 51,375 (header excluded)
- Columns: 902
- CSV size: 110,417,528 bytes
- Variable-label workbook: `Sheet1`, 903 rows including header, 2 columns (`Name`, `Label`)

The counts were measured against the local CSV and workbook supplied in the project archive. Repeat the profile after any new download.

## 4. Initial proposal-relevant variable dictionary

| Variable | Label | Initial interpretation / review required |
|---|---|---|
| `K2Q35A` | Autism ASD | Ever told by a health-care provider that the child has autism/ASD, as reported by the caregiver. Verify codes and universe in the codebook. |
| `K2Q35B` | Autism ASD Currently | Whether the child currently has the condition. Review skip logic and valid denominator. |
| `K2Q35C` | Autism ASD Severity Description | Caregiver-reported severity category. Review universe, response labels and missing/skip codes. |
| `K2Q35A_1_YEARS` | Autism ASD - First Told Age in Years | Related age field present in the raw file. Review codebook before deciding whether it belongs in analysis. |
| `SC_AGE_YEARS` | Child age in years (label to verify in workbook) | Potential age stratification field; confirm exact label, universe and coding before use. |
| `SC_SEX` | Child sex (label to verify in workbook) | Potential descriptive grouping variable; confirm exact label and response coding before use. |
| `FIPSST` | State FIPS code (label to verify in workbook) | Potential geographic grouping variable; use only if relevant and interpret carefully. |

Do not assume the provisional descriptions above are sufficient for analysis. The supplied workbook and codebook are the authority for exact labels, valid values, skip patterns and denominators.

## 5. General survey fields and handling

The CSV contains survey and child-level fields beyond the autism variables. The initial columns include fields such as `HEIGHT`, `FIPSST`, `STRATUM`, `HHID`, `FORMTYPE`, `TOTKIDS_R`, `TENURE`, `HHLANGUAGE`, `SC_AGE_YEARS` and `SC_SEX`.

Do not use household identifiers or other potentially identifying survey fields in public reports. Determine whether each field is required before importing it into an analytical schema. Prefer a reduced analysis dataset containing only variables required for approved questions.

## 6. Proposed analysis questions

Subject to codebook review and valid sample sizes, the analytics work may examine:

1. How do the codebook-defined autism-related indicators vary across the eligible age groups?
2. What population-level patterns appear in the caregiver-reported current-autism indicator?
3. How are caregiver-reported severity categories distributed among the eligible respondents?
4. How do selected descriptive characteristics relate to these indicators, when permitted by the survey design and denominator rules?

These are exploratory population-level questions. They do not predict an individual child's development or determine what support a particular child needs.

## 7. Data dictionary completion process

For every variable selected for analysis, document:

- exact raw variable name;
- exact label from the supplied workbook;
- definition from the codebook;
- data type and observed format;
- valid values and their labels;
- missing, refused, don't-know and not-in-universe codes;
- universe / eligibility / skip logic;
- denominator for any derived indicator;
- transformation or recoding performed;
- reason for inclusion in the analysis.

The full 902-variable dictionary should not be copied blindly into the operational child-care schema. Survey analytics and application records are separate data domains.
