# Commit 03 — Dataset Documentation and Data Quality Plan

## Objective

Document the 2024 National Survey of Children's Health (NSCH) CAHMI Data Resource Center CSV Indicator Dataset identified in the project proposal, profile the supplied local files, identify proposal-relevant variables and define a controlled PostgreSQL data-quality and preparation workflow.

## Work completed in this commit

- Recorded dataset provenance, ownership/acknowledgement and source links.
- Documented the supplied CSV, codebook and variable-label workbook.
- Profiled the supplied CSV: 51,375 data rows, 902 columns and 110,417,528 bytes.
- Confirmed variable labels for `K2Q35A`, `K2Q35B`, `K2Q35C` and the related `K2Q35A_1_YEARS` field from the supplied label workbook.
- Defined the distinction between population-level survey analysis and individual operational child records.
- Defined a PostgreSQL-oriented staging, validation, rejected-row and curated-analytics approach.
- Documented quality checks for integrity, completeness, validity, skip logic, duplicates and plausibility.

## Files included

- `docs/data/dataset-provenance.md`
- `docs/data/dataset-inventory.md`
- `docs/data/data-quality-plan.md`
- `docs/data/reference/2024 NSCH Codebook_CAHMI_DRC.pdf`
- `docs/data/reference/NSCH_2024e_Topical_Variable Labels_CAHMI_DRC.xlsx`
- `docs/commit-reports/commit-03-dataset-documentation.md`

## Verification and evidence

- The exact `Project Proposal.docx` contained in `Final Project Requirement.zip` identifies the 2024 NSCH CAHMI Data Resource Center CSV Indicator Dataset.
- The CSV was parsed locally and the header/data rows counted.
- The Excel variable-label workbook was inspected for the proposal-relevant variable names and labels.
- The codebook was searched for autism indicator logic and age/denominator notes.

## Important decisions and limitations

- PostgreSQL + PL/pgSQL is the selected database direction following the lecturer's acceptance.
- The raw CSV is approximately 105.3 MiB and exceeds GitHub's ordinary 100 MB per-file limit. It is not included in this commit bundle. Keep it locally under `data/raw/` and add that path to `.gitignore`.
- Do not publish the raw dataset unless the provider's terms allow redistribution.
- The NSCH is a U.S. caregiver-reported survey. It is not a clinical dataset, not a source of individual child-care records and not representative of Rwandan children.
- Exact coding, skip patterns, valid values and denominators must be taken from the supplied codebook before analytics are implemented.
- The actual database import and validation have not yet been implemented; this commit documents the plan, not completed ETL execution.

## Project impact

The project now has a traceable dataset source, verified file profile, initial variable inventory and an explicit quality-control plan. This reduces the risk of unsupported analysis and prepares the dataset workflow for later PostgreSQL implementation.

## Next step

Proceed to Commit 04 — System Analysis and Diagrams. Create system context, use-case, activity and data-flow diagrams based on the approved project scope, roles and business rules.
