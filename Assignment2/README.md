# Section A: Advanced SQL Recap

## Student Information
* **Name:** Isano Manyovu Prince
* **Student ID:** 29762
* **Course:** INSY 8311 – Database Development with PL/SQL
* **Branch:** `29762_isano_manyovu_prince_assignment2`

 ## Section A: SQL Recap

### Approach Used
* **Part (a):** I used a `LEFT JOIN` with `DEPARTMENTS` and `EMPLOYEES` to ensure every department appears, combined with `COUNT`, `SUM`, `NVL`, and `ROUND`. To avoid incorrect employee aggregation, I used a correlated inline subquery to count courses separately, then ordered the final result by total salary descending.
* **Part (b):** I joined `DEPARTMENTS` and `EMPLOYEES`, then used `GROUP BY` and a `HAVING` clause (`SUM(e.salary) > d.budget`) to filter only the departments whose salary expenses exceed their budget.

### Key Question: Why joining EMPLOYEES and COURSES directly to DEPARTMENTS gives wrong counts
Joining both `EMPLOYEES` and `COURSES` directly to `DEPARTMENTS` in a single multi-table join creates a Cartesian product (fan trap). This causes employee rows and course rows to multiply against each other, resulting in heavily inflated, incorrect aggregate counts and salary sums.

### Challenges Faced & Lessons Learned
* **Challenge:** Preventing row multiplication when aggregating multiple independent child tables (employees and courses) at the same time.
* **Lesson Learned:** Using scalar correlated subqueries for independent lookups (like counting courses) keeps aggregate totals accurate without distorting main table joins.