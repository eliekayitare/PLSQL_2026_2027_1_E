# NSCH Data Quality and Preparation Plan

## 1. Objective

Define a repeatable, auditable process for inspecting, validating, staging and preparing the 2024 NSCH CSV for population-level analysis using PostgreSQL. This process is separate from the application's operational child-support records.

## 2. Guiding principles

1. Preserve the downloaded source file unchanged.
2. Never silently discard invalid or unrecognized records.
3. Keep raw, staging and curated analytical data separate.
4. Follow the official codebook for valid values, skip patterns, universes and denominators.
5. Record each import batch and each transformation.
6. Do not interpret survey data as clinical records or individual recommendations.
7. Do not expose household identifiers in public outputs.

## 3. Proposed PostgreSQL data zones

| Zone | Purpose | Example objects |
|---|---|---|
| Raw source archive | Original file preserved outside Git | Local `data/raw/NSCH 2024e_Topical_CAHMI_DRC.csv` |
| Staging | Import source values with minimal transformation | `stg_nsch_2024_topical` |
| Import control | Track import batch, filename, timestamp, counts and status | `etl_import_batch` |
| Rejected rows | Record row number, batch, reason and safe diagnostic context | `etl_rejected_row` |
| Curated analytics | Validated and consistently typed fields needed for analysis | `analytics_nsch_2024` or focused views |
| Reporting | Aggregated outputs for charts and summary tables | `vw_nsch_autism_summary` and other approved views |

These are proposed names. Final names and table structures will be confirmed during the ERD and database-design commits.

## 4. Quality dimensions and checks

### 4.1 File integrity
- Confirm the file exists and is the expected 2024 NSCH topical CSV.
- Record file size and SHA-256 checksum.
- Confirm the header row is present.
- Confirm the expected column count (902 for the supplied file).
- Check that each parsed record has the expected number of fields.
- Record the import date, filename and source.

### 4.2 Completeness
- Measure null/blank frequency for every selected variable.
- Distinguish blank values from explicit survey codes such as refused, don't know or not in universe.
- Do not replace missing or inapplicable values with zero.
- Report missingness before deciding whether a variable is suitable for an analysis.

### 4.3 Validity
- Compare values of selected fields with the codebook.
- Validate data types and numeric ranges.
- Confirm that category codes are recognized before recoding.
- Treat unknown codes as review/reject candidates, not as valid categories by default.

### 4.4 Consistency and skip logic
- Check relationships among `K2Q35A`, `K2Q35B` and `K2Q35C` against the codebook's routing rules.
- Do not assume `K2Q35B` or `K2Q35C` should be populated for every record.
- Review the codebook's age restrictions and denominator definitions before calculating a prevalence-like indicator.
- Confirm that any derived indicator follows the documented official algorithm rather than a guessed rule.

### 4.5 Uniqueness and duplicates
- Profile potential duplicate rows using the source's documented record structure.
- Do not assume a single field is a safe primary key without checking the codebook and disclosure rules.
- Preserve source row number / import sequence in staging for traceability.
- Do not publish household identifiers.

### 4.6 Plausibility
- Check age and other selected numeric fields against codebook-defined ranges.
- Investigate out-of-range or impossible values.
- Do not silently cap, round or alter values without documenting the rule.

## 5. Import workflow

1. Download the dataset from the official CAHMI/DRC source and retain the original archive.
2. Place the extracted CSV in local `data/raw/`.
3. Calculate and record its checksum, byte size, row count and column count.
4. Review the codebook and variable-label workbook before selecting fields.
5. Create a PostgreSQL staging table or controlled import process.
6. Load the file using a reproducible import script/process.
7. Reconcile source rows, successfully loaded rows and rejected rows.
8. Run validation queries and store findings in the batch report.
9. Transform only approved variables into curated analytical tables/views.
10. Build aggregate reports and document denominators and limitations.

## 6. Rejected-row policy

Rows that fail structural or agreed validation checks must not disappear silently. Record at least:

- import batch identifier;
- source row number;
- validation rule identifier;
- rejection reason;
- timestamp;
- safe diagnostic information.

Avoid copying unnecessary sensitive or identifying values into error logs. A rejected row may be reprocessed after the validation rule or source issue is understood.

## 7. PostgreSQL implementation notes

- Use PostgreSQL `COPY` or a controlled import script for bulk loading, depending on the local environment and file encoding.
- Use a staging table that can preserve source representations before casting.
- Use explicit casts and validation queries; do not let a malformed value abort an entire uncontrolled import without recording the cause.
- Use transactions for controlled batch operations.
- Keep database credentials outside the repository.
- Use versioned SQL migrations for staging tables, control tables, curated structures and views.
- Avoid loading all 902 fields into the final analytical model if only a subset is needed.

## 8. Reconciliation metrics

For each import batch, report:

| Metric | Meaning |
|---|---|
| Source row count | Number of data records in the source CSV |
| Loaded staging rows | Rows successfully copied into staging |
| Rejected rows | Rows held out with a documented reason |
| Curated rows | Rows accepted into the analytical dataset after agreed rules |
| Selected-variable missingness | Missing / special-code counts for each analysis variable |
| Duplicate profile | Number and method of potential duplicate detections |
| Validation failures | Counts by validation rule |

The source file's initial verified count is 51,375 rows and 902 columns. The actual loaded/rejected/curated counts will be reported only after the import is implemented and run.

## 9. Data-quality deliverables

- Dataset provenance record.
- Initial and completed variable dictionary.
- Repeatable file-profile script or SQL checks.
- PostgreSQL staging and import design.
- Validation query set.
- Rejected-row handling design.
- Per-batch reconciliation report.
- Documented limitations and codebook decisions.

## 10. Limitations

The NSCH is a survey dataset and its responses are subject to survey design, caregiver reporting, nonresponse and codebook-defined eligibility. Do not calculate population estimates or confidence intervals as if this were a simple random sample unless the survey design, weights, strata and other required methods are properly handled. Any formal population estimate must follow the NSCH technical guidance.
