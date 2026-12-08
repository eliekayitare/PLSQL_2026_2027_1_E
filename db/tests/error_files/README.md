# Test files with deliberate errors

Synthetic rows (household ids 999001+), not NISR data. `tests/phase2_error_test.sql`
points the staging tables at these files, runs PKG_IMPORT, checks every planted error,
then points the tables back at the real files and reloads the real data.

| File | Line | Planted error | Expected |
|---|---|---|---|
| test_poverty.csv | 2 | valid household 999001 | loaded |
| | 3 | district 99 does not exist | REJECTED, BAD_VALUE, district |
| | 4 | weight 0 | REJECTED, BAD_VALUE, weight |
| | 5 | 45 persons in the household | REJECTED, BAD_VALUE, member |
| | 6 | poverty code 7 | REJECTED, BAD_VALUE, poverty |
| | 7 | weight is the text "abc" | REJECTED, BAD_VALUE, weight |
| | 8 | household 999001 a second time | REJECTED, DB_ERROR (unique key) |
| | 9 | household id missing | REJECTED, BAD_VALUE, hhid |
| | 10 | valid 999009; its water trip is 900 minutes (household file) | loaded, CORRECTED, water_minutes NULL |
| | 11 | valid household 999010 | loaded |
| test_person.csv | 2 | valid person 999001/1 | loaded |
| | 3 | age 150 | loaded, CORRECTED, age NULL |
| | 4 | person of household 999002, which was rejected | REJECTED, NO_HH |
| | 5 | household 888888 does not exist | REJECTED, NO_HH |
| | 6 | sex code 9 | REJECTED, BAD_VALUE, s1q1 |
| | 7 | person 999001/1 a second time | REJECTED, DB_ERROR (unique key) |
| | 8 | 999010/1 cannot move at all (s3q9 = 4) | loaded, has_disability = Y |

Also checked: every logged issue names the test file it came from (lineage), 23 checks in all.
Totals: households read 10, loaded 3, corrected 1, rejected 7;
members read 7, loaded 3, corrected 1, rejected 4.
