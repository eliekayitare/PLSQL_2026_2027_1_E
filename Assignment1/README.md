\*\*Names:\*\* ONDO ABESSOLO Diamant Anthony  

\*\*ID:\*\* 26237  



\---



\## Overview and Testing Strategy

This document details the rigorous validation and diagnostic process applied to each SQL query in this assignment. Testing was performed against the official configuration schema baseline: \*\*50 students, 15 courses, 75 enrollments, 40 employees, and 6 departments\*\*.



Rather than simply verifying that the code ran without throwing standard syntax errors, the data sets were cross-audited across multiple sections to ensure logical accuracy and rule out silent data regressions.



\---



\## Key Testing Logs and Diagnostic Deep-Dives



\### 1. Section D4: Investigating the "Empty Set" Result (No Rows Returned)

When first executing \*\*D4\*\* (finding courses that have never had a single enrollment using a subquery), the query executed perfectly but returned \*\*0 rows\*\*. Rather than blindly accepting that the code worked, the integrity of the data distribution was triaged using three distinct verification angles:

\* \*\*Cross-Audit with B2:\*\* Reviewed the output of query B2 sorted in ascending order. The lowest enrollment count for any course in the entire database was \*\*2\*\*, proving that every course has active students.

\* \*\*Distinct Matrix Count:\*\* Executed a baseline `SELECT COUNT(DISTINCT course\_id) FROM enrollments;` which returned exactly \*\*15 out of 15\*\* possible courses, confirming 100% course coverage in the data tracking system.

\* \*\*Nullability Check:\*\* Checked for orphan records with `SELECT COUNT(\*) FROM enrollments WHERE course\_id IS NULL;`. The count returned \*\*0\*\*, verifying that no student rows were unassigned.

\* \*Conclusion:\* The query returning no rows was logically accurate based on the underlying state of the database.




\### 2. Section C5: Changing INNER JOIN to LEFT JOIN:  I initially wrote C5 using standard INNER JOIN logic to connect departments, managers, and employees. However, during testing, I realized this logic was fragile: if a department was newly added and didn't have an active manager assigned yet, or if it had zero staff assigned to it, that entire department record would completely vanish from the output. To fix this, I changed both connections to LEFT JOIN statements. This ensures that every department in the schema stays visible in the final report regardless of temporary staffing or management vacancies.


\### 3. My original draft used HAVING AVG(score) IS NOT NULL to filter out inactive student tracks. While it worked technically because Oracle's aggregate functions naturally skip empty cells, it felt like an indirect way of checking for activity. I rewrote the condition to use HAVING COUNT(e.score) >= 1 instead. This reflects the requirement directly by explicitly forcing the engine to check that the student has at least one actual, recorded grade submission.


\### 4. Before executing the potentially destructive DELETE transaction, I wanted to confirm exactly which rows would be wiped out. I ran the equivalent SELECT statement first, which flagged exactly 5 rows matching the active status, 'C' grade, and sub-73 score criteria. After executing the DELETE, Oracle confirmed that exactly 5 rows were affected, and a quick query on the table showed the total enrollment count dropped from 75 to 70 after the E3 delete. This perfect match proved the cleanup target was completely accurate.



\### 5. When I queried the newly built honor\_roll view, I noticed it only displayed two distinct cohort dates. To make sure my query wasn't cutting off data, I manually checked the missing 15-JAN-24 cohort in the base table. It turned out the top GPA in that entire group was exactly 3.5, which falls below the view's strict 3.7 cutoff filter. This confirmed the missing dates weren't a bug; the view is filtering the data exactly as intended.




\### 6. I checked the window function results row-by-row to see if DENSE\_RANK() was behaving. The output cleanly separated into three distinct date partitions, with the rank counter correctly restarting at 1 for each new cohort group. Summing up the sizes of the three cohorts (25 + 13 + 12) gave exactly 50, which perfectly matches our total student count. I also verified a specific edge case where four students tied with a 3.8 GPA; all four were assigned rank 2, and the next unique student became rank 3 without skipping any numbers, confirming the dense ranking math works perfectly.



