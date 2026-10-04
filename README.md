# PLSQL_2026_2027_1_E 

Section A:
Joining Employee and Courses to Department in the same query would give wrong counts because the join would create a Cartesian product of the employees and courses for each department, leading to inflated counts. Instead, it is better to use subqueries or separate queries to get accurate counts for employees and courses per department.


