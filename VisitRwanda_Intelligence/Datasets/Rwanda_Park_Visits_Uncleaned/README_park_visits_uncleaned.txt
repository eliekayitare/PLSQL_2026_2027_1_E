VISITRWANDA INTELLIGENCE - DATASET 2
Rwanda National Park Visits (2005-2024)

FILES
- rwanda_park_visits_2005_2024_uncleaned.csv: training copy for Oracle staging import
- README_park_visits_uncleaned.txt: notes about intentional data-quality issues

RECOMMENDED ORACLE STAGING TABLE
STG_PARK_VISITS

CLEAN DESTINATION TABLE (create later, after validation design)
PARK_VISITS

SOURCE
The CSV is based on the user's supplied file rwanda_park_visits_2005_2024.csv.
The original source file is not modified.

UNCLEANED COPY PROFILE
- Original source: 20 rows, 5 columns
- Training copy: 21 rows, 5 columns
- Intentional issues introduced: 4 issue instances
  1. Missing nyungwe_visitors value for 2012.
  2. Negative akagera_visitors value for 2016.
  3. total_visitors mismatch for 2018 (does not equal the sum of the three park counts).
  4. Duplicate 2019 record.

IMPORTANT
These issues were deliberately introduced for the PL/SQL data-cleaning exercise.
They are not claimed to exist in the original source.
This dataset has only 20 original annual observations and does NOT meet the
project's 10,000-row minimum. It is supporting annual trend data only, not a
replacement for a visitor-level dataset or a basis for strong seasonal prediction.
