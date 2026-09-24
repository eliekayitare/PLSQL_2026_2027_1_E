
# Assignment 1 — SQL Mastery Report

**Student:** Regis Ikaze (Student ID: 28757)  
**Course:** INSY 8311 — Database Development with PL/SQL  
**Branch:** 28757_ikaze_regis_assignment1

---

## 1. Introduction

This assignment covered the full practical range of SQL on Oracle 21c Express Edition — filtering and sorting, aggregate functions, joins, subqueries, DDL/DML, and a bonus look at window functions. Every query was written and executed in Oracle SQL Developer against the `students`, `courses`, `enrollments`, `employees`, and `departments` tables we built earlier in the course, and the finished script was pushed to the branch named above via Git Bash. My working method was the same throughout: read the prompt carefully, write the query, run it, check the row count against what the data should produce, and only then move on. For destructive DML (E2, E3), I ran a preview SELECT first and committed only after verifying. Wherever a result surprised me, I dug into the data rather than assuming the query was wrong — most of my findings below come from that instinct.

---

## 2. Section A — Filtering, Sorting, Expressions

### A1

**a. What the task asked**  
List first name, last name, and email of every student with a GPA of 3.5 or higher, ordered from highest GPA to lowest.

**b. What my approach was**  
Wrote a `select` from `students` with `where gpa >= 3.5` and `order by gpa desc`. Ordering by `gpa` even though it isn't in the select list is allowed in Oracle and keeps the query tidy.

**c. How I tested / verified**  
Scrolled the result to confirm the highest GPAs (3.9) appeared at the top, then ran `select count(*) from students where gpa >= 3.5;` as an independent cross-check.

**d. What I observed**  
The query returned 25 rows; the cross-check count also returned 25. Highest GPAs at the top, lowest (3.5) at the bottom.

**e. The query used**

```sql
-- A1) List of students with GPA >= 3.5, showing first name, last name,
--     and email only, in descending order of GPA.
select first_name, last_name, email
from students
where gpa >= 3.5
order by gpa desc;
```

### A2

**a. What the task asked**  
List all courses in the "Computer Science" department with 4 credits, showing course name, course code, and instructor only — no sort specified.

**b. What my approach was**  
Wrote a `select` from `courses` with `where department = 'Computer Science' and credits = 4`, deliberately leaving `order by` off since the task didn't ask for one.

**c. How I tested / verified**  
Checked that every returned row's course code started with CS, and that all five rows corresponded to 4-credit courses in the CS department.

**d. What I observed**  
5 rows returned — Database Management Systems, Data Structures, Algorithms, Operating Systems, and Machine Learning. Kept the exact capitalisation of `'Computer Science'`; lowercase would have silently returned zero rows.

**e. The query used**

```sql
-- A2) List of Computer Science courses with 4 credits while showing
--     course name, code, and instructor.
select course_name, course_code, instructor
from courses
where department = 'Computer Science'
and   credits = 4;
```

### A3

**a. What the task asked**  
Classify every student by GPA standing using a `case` expression — Honors (≥ 3.7), Good (3.0–3.69), Probation (< 3.0).

**b. What my approach was**  
Wrote a `case` block aliased as `standing`, with three branches plus an `else` catch-all. Kept the branches ordered Honors → Good → Probation.

**c. How I tested / verified**  
Checked the result had no NULLs in the standing column, and spot-checked the visible rows to confirm each GPA fell into the correct bucket.

**d. What I observed**  
50 rows returned, one per student. Alice (3.8) → Honors, Bob (3.2) → Good, David (2.9) → Probation. Ranges don't overlap, so branch order isn't critical, but ranking order reads best.

**e. The query used**

```sql
-- A3) Classify every student by GPA standing into Honors (>=3.7),
--     Good (3.0-3.69), Probation (<3.0).
select first_name, last_name,
       case
         when gpa >= 3.7 then 'Honors'
         when gpa between 3.0 and 3.69 then 'Good'
         else 'Probation'
       end as standing
from students;
```

### A4

**a. What the task asked**  
List students whose email domain is `email.com` who enrolled on or after 1 January 2024, showing name and enrollment date, sorted by date.

**b. What my approach was**  
Wrote `where email like '%@email.com' and enrollment_date >= date '2024-01-01'`, sorted ascending by `enrollment_date`.

**c. How I tested / verified**  
Confirmed all returned enrollment dates were on or after 01-JAN-24, and used the `date '...'` literal instead of a quoted string to avoid NLS-dependent coercion.

**d. What I observed**  
25 rows returned, all dated 01-SEP-24. Used the `@` in the `like` pattern for a stricter match than `'%email.com'`.

**e. The query used**

```sql
-- A4) List of students with email.com domain who enrolled on or after
--     2024-01-01, showing name and enrollment date, sorted by date.
select first_name, last_name, enrollment_date
from students
where email like '%@email.com'
  and enrollment_date >= date '2024-01-01'
order by enrollment_date;
```

---

## 3. Section B — Aggregates

### B1

**a. What the task asked**  
For each department, show the name and average salary, rounded to 2 decimal places, ordered by average salary descending.

**b. What my approach was**  
Wrote `group by department` with `round(avg(salary), 2)` aliased as `avg_salary`, sorted with `order by avg_salary desc`.

**c. How I tested / verified**  
Scanned the group list for anything unexpected, noticed one extra group, and investigated to trace the cause.

**d. What I observed**  
6 rows returned — one more than expected. The extra group is `'ComputerScience'` (no space), a data quirk covered in Finding 1. Output: Mathematics 82,500; Computer Science 72,133.33; Engineering 69,666.67; Psychology 67,000; ComputerScience 65,000; Business 57,444.44.

**e. The query used**

```sql
-- B1) Average salary per department, rounded to 2 decimal places,
--     descending.
select department,
       round(avg(salary), 2) as avg_salary
from employees
group by department
order by avg_salary desc;
```

### B2

**a. What the task asked**  
Show each course's name and enrollment count, including zero-enrollment courses, sorted by count descending.

**b. What my approach was**  
Wrote `courses c left join enrollments e on c.course_id = e.course_id`, grouped by course, counting `e.enrollment_id` rather than `count(*)`.

**c. How I tested / verified**  
Confirmed the row count matched the total number of courses in the `courses` table, and checked that no course was missing from the output.

**d. What I observed**  
15 rows returned, one per course. No zeros appear in the current data, but the `left join` is still correct. Counting `e.enrollment_id` rather than `count(*)` matters because the left join produces a NULL-filled row for unmatched courses, which `count(*)` would wrongly count as 1.

**e. The query used**

```sql
-- B2) Enrollment count per course, including zero-enrollment courses,
--     sorted by count descending.
select c.course_name,
       count(e.enrollment_id) as enrollment_count
from courses c
left join enrollments e on c.course_id = e.course_id
group by c.course_id, c.course_name
order by enrollment_count desc;
```

### B3

**a. What the task asked**  
List only courses with more than 5 enrollments, using `having`.

**b. What my approach was**  
Wrote an inner join between `courses` and `enrollments`, grouped by course, with `having count(*) > 5`.

**c. How I tested / verified**  
Confirmed every returned count was strictly greater than 5, and that no course with ≤ 5 enrollments leaked into the result. Switched to an inner join here rather than the `left join` used in B2, because a course with zero enrollments can't have more than 5.

**d. What I observed**  
5 rows returned — Introduction to Programming (10), PL/SQL Programming (10), Database Management Systems (9), Web Development (6), Data Structures (6). This is the task where the technique matters: `count(*) > 5` in a `where` clause would throw `"ORA-00934: group function is not allowed here"`.

**e. The query used**

```sql
-- B3) Courses with more than 5 enrollments using HAVING.
select c.course_name,
       count(*) as enrollment_count
from courses c
join enrollments e on c.course_id = e.course_id
group by c.course_id, c.course_name
having count(*) > 5
order by enrollment_count desc;
```

### B4

**a. What the task asked**  
For each student, show full name and average enrollment score (rounded to 1 dp), including only students with at least one non-NULL score.

**b. What my approach was**  
Wrote a `join` between `students` and `enrollments` filtered with `where e.score is not null`, grouped by student, computing `round(avg(e.score), 1)`. Used the `||` operator for the full name rather than `concat()`.

**c. How I tested / verified**  
Checked the row count against the total number of students, and confirmed every returned average fell within a sensible score range.

**d. What I observed**  
50 rows returned — every student had at least one scored enrollment. `avg()` skips NULLs automatically; the `where` clause is what drops students who had nothing but NULL scores. Used `||` instead of `concat()` because `concat()` takes only two arguments and wouldn't insert the space.

**e. The query used**

```sql
-- B4) Each student's average score across enrollments with non-NULL score,
--     rounded to 1 decimal place.
select s.first_name || ' ' || s.last_name as full_name,
       round(avg(e.score), 1) as avg_score
from students s
join enrollments e on s.student_id = e.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name
order by full_name;
```

### B5

**a. What the task asked**  
Find the highest, lowest, and average GPA across all students in a single query, each in its own labelled column.

**b. What my approach was**  
Wrote `max(gpa)`, `min(gpa)`, and `round(avg(gpa), 2)` from `students`, aliased `max_gpa`, `min_gpa`, and `avg_gpa`. No `group by`, since the point is a single summary row.

**c. How I tested / verified**  
Checked the returned min and max against the individual student GPAs I'd seen in earlier queries, and confirmed the average was between them.

**d. What I observed**  
1 row returned — `max_gpa 3.9`, `min_gpa 2.7`, `avg_gpa 3.39`. Rounded the average for readability, even though the task didn't explicitly require rounding.

**e. The query used**

```sql
-- B5) Highest, lowest, and average GPA of all students.
select max(gpa)           as max_gpa,
       min(gpa)           as min_gpa,
       round(avg(gpa), 2) as avg_gpa
from students;
```

---

## 4. Section C — Joins

### C1

**a. What the task asked**  
List every enrollment as student full name, course name, and grade, using an inner join across the three relevant tables.

**b. What my approach was**  
Wrote `students s join enrollments e on s.student_id = e.student_id join courses c on e.course_id = c.course_id`, listing the concatenated name, course name, and grade, sorted by full name.

**c. How I tested / verified**  
Confirmed the row count matched the total number of enrollment rows at that point in the script, and spot-checked that each student-course pair looked plausible.

**d. What I observed**  
75 rows returned, one per enrollment row. `enrollments` is the bridge table — the only one that knows which student is in which course. Qualified every column with its table alias to avoid `"ORA-00918: column ambiguously defined"` if names ever overlapped.

**e. The query used**

```sql
-- C1) Each enrollment as student full name, course name, and grade using
--     inner join across students, enrollments and courses.
select s.first_name || ' ' || s.last_name as full_name, c.course_name, e.grade
from students s
join enrollments e on s.student_id = e.student_id
join courses c on e.course_id = c.course_id
order by full_name;
```

### C2

**a. What the task asked**  
List every course with its department's budget, including unmatched courses, matching on `courses.department = departments.department_name`.

**b. What my approach was**  
Wrote `courses c left join departments d on c.department = d.department_name`.

**c. How I tested / verified**  
Confirmed the row count matched the total number of courses, and checked for NULL budgets (none appeared in the current data).

**d. What I observed**  
15 rows returned, one per course, all with non-NULL budgets. Every course happens to match in the current data, but the `left join` is required by the task — an inner join would silently drop any unmatched course if the data ever changed.

**e. The query used**

```sql
-- C2) Every course with its department's budget using left join so courses
--     without a matching department still appear.
select c.course_name, c.department, d.budget
from courses c
left join departments d on c.department = d.department_name
order by c.course_name;
```

### C3

**a. What the task asked**  
List every employee's name next to their manager's name using a self-join on `employees`, showing 'No Manager' for anyone without one.

**b. What my approach was**  
Wrote `employees e left join employees m on e.manager_id = m.employee_id`, with a `case` block for the manager name. First version used `nvl(...)` and was rewritten after diagnosing a NULL-handling issue.

**c. How I tested / verified**  
Counted the rows returned against the total employee count, and specifically checked the rows for the department heads (whose `manager_id` is NULL) to confirm 'No Manager' appeared rather than blanks.

**d. What I observed**  
40 rows returned, and the 9 department heads correctly show 'No Manager'. My first version — `nvl(m.first_name || ' ' || m.last_name, 'No Manager')` — produced blank spaces instead of 'No Manager'; diagnosed and fixed in Finding 3.

**e. The query used**

```sql
-- C3) Each employee next to their manager's name using self-join on
--     employees and show 'No Manager' when there isn't one.
select e.first_name || ' ' || e.last_name as employee_name,
       case when m.employee_id is null then 'No Manager'
            else m.first_name || ' ' || m.last_name
       end as manager_name
from employees e
left join employees m on e.manager_id = m.employee_id
order by employee_name;
```

### C4

**a. What the task asked**  
List students with no enrollments, using a join and filtering for the missing side, without a subquery.

**b. What my approach was**  
Wrote `students s left join enrollments e on s.student_id = e.student_id`, filtered with `where e.student_id is null`. Filtered on the right side of the join because the left side's `student_id` is a primary key and never NULL.

**c. How I tested / verified**  
Rather than assume a broken query, ran a sanity check: `select count(distinct student_id) from enrollments;` compared against `select count(*) from students;`.

**d. What I observed**  
0 rows returned. The sanity check returned 50 on both sides — every student has at least one enrollment, so the empty result is a data finding, not a query error.

**e. The query used**

```sql
-- C4) Students with no enrollments at all using left join + is null.
select s.student_id, s.first_name || ' ' || s.last_name as full_name
from students s
left join enrollments e on s.student_id = e.student_id
where e.student_id is null
order by full_name;
```

### C5

**a. What the task asked**  
List every department with its manager's name and the number of employees in that department, one row per department.

**b. What my approach was**  
Wrote `departments d left join employees m on d.manager_id = m.employee_id left join employees e on d.department_name = e.department`, grouped by department, with a `case` block for the manager name and `count(e.employee_id)` for the count.

**c. How I tested / verified**  
Confirmed the row count matched the total number of departments, that English (which has no manager and no staff) still appeared, and that its count showed 0 rather than 1.

**d. What I observed**  
6 rows returned — Business (9), Computer Science (15), Engineering (6), English (0), Mathematics (4), Psychology (5). `count(e.employee_id)` rather than `count(*)` gives the correct 0 for empty departments. Computer Science's count excludes one employee whose `department` value reads `'ComputerScience'` without a space — same quirk from B1, covered in Finding 1.

**e. The query used**

```sql
-- C5) Each department with its manager name and employee count.
select d.department_name,
       case when m.employee_id is null then 'No Manager'
            else m.first_name || ' ' || m.last_name
       end as manager_name,
       count(e.employee_id) as employee_count
from departments d
left join employees m on d.manager_id = m.employee_id
left join employees e on d.department_name = e.department
group by d.department_id, d.department_name, m.first_name, m.last_name
order by d.department_name;
```

---

## 5. Section D — Subqueries

### D1

**a. What the task asked**  
List students enrolled in PL/SQL Programming (CS202), using a subquery rather than a join.

**b. What my approach was**  
Wrote two levels of `in` — innermost subquery resolves `'CS202'` to its `course_id`, middle collects enrolled `student_id`s, outer pulls names from `students`. Resolved the course code via subquery rather than hardcoding the id.

**c. How I tested / verified**  
Checked for duplicate student names in the output (there were none, as `in (...)` treats the subquery as a set), and confirmed the count matched the number of CS202 enrollments I'd seen earlier in C1.

**d. What I observed**  
10 rows returned, no duplicates. The task specified subquery, so writing it as a join would have missed the point even with identical output.

**e. The query used**

```sql
-- D1) Students enrolled in PL/SQL Programming (CS202) using subquery only.
select first_name, last_name
from students
where student_id in (
  select student_id
  from enrollments
  where course_id in (
    select course_id
    from courses
    where course_code = 'CS202'
  )
);
```

### D2

**a. What the task asked**  
List courses whose average enrollment score is above the overall average, using a correlated subquery.

**b. What my approach was**  
Wrote `courses c` with a correlated subquery computing `avg(e.score)` per course (`where e.course_id = c.course_id`), compared against a plain subquery computing the global `avg(score)`.

**c. How I tested / verified**  
Manually checked that at least one course in the result had an average visibly above the global average, and that no course with an obviously low average leaked in. Qualified the correlation as `e.course_id = c.course_id` explicitly — unqualified would let Oracle resolve both sides to the inner table and silently produce the wrong result.

**d. What I observed**  
9 rows returned — Business Communication, Calculus I, Computer Networks, Database Management Systems, English Composition, Linear Algebra, Machine Learning, PL/SQL Programming, and one more. Courses with no enrollments produce NULL and drop out, which is correct.

**e. The query used**

```sql
-- D2) Courses whose average enrollment score is above the overall average
--     using a correlated subquery for the per-course average.
select c.course_name
from courses c
where (select avg(e.score)
       from enrollments e
       where e.course_id = c.course_id)
      > (select avg(score)
         from enrollments)
order by c.course_name;
```

### D3

**a. What the task asked**  
Find the employee(s) with the highest salary in their own department, using a correlated subquery.

**b. What my approach was**  
Wrote `where e.salary = (select max(e2.salary) from employees e2 where e2.department = e.department)`, ordered by department. Used `=` rather than `>` because ties should be included.

**c. How I tested / verified**  
Counted the returned rows against the number of distinct departments, noticed there was one extra, and investigated the cause.

**d. What I observed**  
6 rows returned — one more than expected. The extra row is Mike Analyst, whose department value reads `'ComputerScience'` without a space, forming his own single-person "department". The other five: Chris Analyst (Business, 68,000), Amy Professor (Computer Science, 102,000), Kyle Researcher (Engineering, 85,000), Tina Professor (Mathematics, 98,000), Laura Professor (Psychology, 91,000).

**e. The query used**

```sql
-- D3) Employee(s) earning the max salary in their own department using
--     a correlated subquery.
select e.first_name, e.last_name, e.department, e.salary
from employees e
where e.salary = (
    select max(e2.salary)
    from employees e2
    where e2.department = e.department
)
order by e.department;
```

### D4

**a. What the task asked**  
List courses never enrolled in, using `in` with a subquery.

**b. What my approach was**  
Wrote `where c.course_id not in (select e.course_id from enrollments e)`. Used `not in` rather than `not exists` because the task specified it.

**c. How I tested / verified**  
Ran the same verification pattern as C4: `select count(distinct course_id) from enrollments;` compared against `select count(*) from courses;`.

**d. What I observed**  
0 rows returned. The sanity check returned 15 on both sides — every course has at least one enrollment, so the empty result is correct. Worth knowing: `not in` has a NULL trap where a single NULL in the subquery would filter out everything, but the foreign key on `enrollments.course_id` prevents that here.

**e. The query used**

```sql
-- D4) Courses with zero enrollments ever using NOT IN with a subquery
--     (no joins, no NOT EXISTS).
select c.course_name
from courses c
where c.course_id not in (
    select distinct e.course_id
    from enrollments e)
order by c.course_name;
```

---

## 6. Section E — DDL & DML

### E1

**a. What the task asked**  
Add a new column `advisor_id NUMBER` to `students`, referencing `employees(employee_id)`.

**b. What my approach was**  
Wrote `alter table students add (advisor_id number references employees(employee_id));` — the `references` clause creates the foreign key inline, as the task required.

**c. How I tested / verified**  
Checked the success message, then noted that all 50 existing students would now have `advisor_id = NULL` since foreign key columns are nullable by default.

**d. What I observed**  
Statement succeeded with `"Table STUDENTS altered."`. Noted this can only be run once — re-running would throw `"ORA-01430: column being added already exists in table"`.

**e. The query used**

```sql
-- E1) Add advisor_id to students linking back to employees. Foreign key so
--     advisor_id can only point at a real employee (or stay NULL).
alter table students
  add (advisor_id number references employees(employee_id));
```

### E2

**a. What the task asked**  
Raise the salary of every employee in the Engineering department by 5%.

**b. What my approach was**  
Ran a preview SELECT first — `select employee_id, first_name, last_name, salary, salary * 1.05 as new_salary from employees where department = 'Engineering' order by employee_id;` — then wrote `update employees set salary = salary * 1.05 where department = 'Engineering';`.

**c. How I tested / verified**  
After the update, ran a verification SELECT showing the new salaries, and compared each one against the original × 1.05 figure from the preview. Committed only after confirming all six matched.

**d. What I observed**  
Preview returned 6 rows (Julia, Paul, George, Kyle, Patricia, Vera). The update returned `"6 rows updated."`. New salaries: Julia 50,400, Paul 75,600, George 79,800, Kyle 89,250, Patricia 80,850, Vera 63,000 — all matching `salary * 1.05`. Case-sensitivity matters here; `'engineering'` would have silently updated zero rows.

**e. The query used**

```sql
-- E2) Giving every Engineering employee a 5% raise.
update employees
set salary = salary * 1.05
where department = 'Engineering';

commit;
```

### E3

**a. What the task asked**  
Delete all enrollments with `status = 'Active'` and `grade = 'C'` and `score < 73`, and include both the preview SELECT and the DELETE in the submission.

**b. What my approach was**  
Ran the preview first — `select enrollment_id, student_id, course_id, grade, score, status from enrollments where status = 'Active' and grade = 'C' and score < 73;` — then wrote the DELETE with a WHERE clause character-for-character identical to the preview.

**c. How I tested / verified**  
After the DELETE, checked the total enrollment count before and after, and only committed once the delta matched the preview count.

**d. What I observed**  
Preview returned exactly 5 rows (enrollment_ids 8, 20, 26, 50, 70). The DELETE returned `"5 rows deleted."`. Total enrollment count went from 75 to 70 — a delta of exactly 5. Committed only after that verification, since unlike an UPDATE, a wrong DELETE can't be reversed with the inverse operation.

**e. The query used**

```sql
-- E3)1) Preview which enrollments would be deleted.
select enrollment_id, student_id, course_id, grade, score, status
from enrollments
where status = 'Active'
and grade = 'C'
and score < 73;

-- E3)2) Delete those same enrollments.
delete from enrollments
where status = 'Active'
and grade = 'C'
and score < 73;

commit;
```

### E4

**a. What the task asked**  
Create a view `honor_roll` showing full name, GPA, and enrollment date for every student with GPA ≥ 3.7, ordered by GPA descending, plus the check query `select * from honor_roll;`.

**b. What my approach was**  
Wrote `create or replace view honor_roll as select first_name || ' ' || last_name as full_name, gpa, enrollment_date from students where gpa >= 3.7 order by gpa desc;`, followed by `select * from honor_roll;`.

**c. How I tested / verified**  
Ran the check query and confirmed all returned GPAs were ≥ 3.7 and in descending order. Used `create or replace` rather than plain `create view`, because plain `create` throws `"ORA-00955: name is already used by an existing object"` on re-run.

**d. What I observed**  
The view was created successfully. The check query returned 17 rows in descending GPA order. Placed the `order by gpa desc` inside the view definition itself, matching the task's wording.

**e. The query used**

```sql
-- E4)1) Create honor_roll view: students with GPA >= 3.7 showing full name,
--       GPA, and enrollment date while considering the highest GPA first.
create or replace view honor_roll as
select first_name || ' ' || last_name as full_name, gpa, enrollment_date
from students
where gpa >= 3.7
order by gpa desc;

-- E4)2) Query the view to check it.
select * from honor_roll;
```

---

## 7. Section F — Bonus

### F1

**a. What the task asked**  
Rank students by GPA within each enrollment cohort, treating each distinct `enrollment_date` as a cohort, showing student name, enrollment date, GPA, and rank.

**b. What my approach was**  
Wrote `rank() over (partition by enrollment_date order by gpa desc) as gpa_rank` as an extra column, ordered by `enrollment_date, gpa_rank`.

**c. How I tested / verified**  
Checked that the rank restarted at 1 for each of the three cohorts, and inspected the tie behaviour at the visible tail of the output.

**d. What I observed**  
50 rows returned, one per student, with three cohorts (01-SEP-23, 15-JAN-24, 01-SEP-24). Students tied at GPA 3.7 all received rank 5, and the next received rank 8 — skipping 6 and 7. That's documented `rank()` behaviour; `dense_rank()` would give rank 6, and `row_number()` would give strict 5, 6, 7. Task allowed either; chose `rank()` as the more common default.

**e. The query used**

```sql
-- F1) Rank students by GPA within each enrollment cohort using RANK()
--     window function partitioned by enrollment_date.
select first_name || ' ' || last_name as full_name, enrollment_date, gpa,
       rank() over (partition by enrollment_date order by gpa desc) as gpa_rank
from students
order by enrollment_date, gpa_rank;
```

---

## 8. Findings & Observations

### Finding 1 — The "ComputerScience" data quirk

One row in `employees.department` reads `'ComputerScience'` (no space), while every other reference uses `'Computer Science'`. Since Oracle string comparison is sensitive to both case and spacing, the mismatched value behaves as a different department. Two effects stood out. In **C5**, the Computer Science employee count came out as 15 rather than 16, because the mismatched row doesn't match `departments.department_name` and gets excluded from the join. In **D3**, the same row formed its own single-person "department" in the correlated max-salary check, so the result contained 6 rows instead of 5. It also showed up in **B1** as a separate group. All three results are technically correct for the data as given; per the lecturer's instruction, the data was left unchanged. The lesson: one missing space is enough to split a group.

### Finding 2 — C4 and D4 correctly returned 0 rows

Both C4 (students with no enrollments) and D4 (courses with no enrollments) returned 0 rows. Empty result sets often look like a broken query, so I ran verification queries to prove the emptiness was genuine. For C4, `select count(distinct student_id) from enrollments;` returned 50, matching `select count(*) from students;`. For D4, `select count(distinct course_id) from enrollments;` returned 15, matching `select count(*) from courses;`. Every student has an enrollment; every course has an enrollment — so both queries correctly found nothing to return. This is a good reminder that "correct" doesn't always mean "rows came back".

### Finding 3 — The Oracle `||` NULL trap in C3

My first version of C3 used `nvl(m.first_name || ' ' || m.last_name, 'No Manager')` — looked correct, returned the right row count, but produced a blank space instead of 'No Manager' for employees with no manager. Tina Professor was the row that exposed it. The reason is subtle: in Oracle, `NULL || ' ' || NULL` evaluates to a space (`' '`), not NULL, because `||` treats NULL as an empty string. So `nvl(' ', 'No Manager')` sees a non-NULL value and returns the space unchanged. The fix was to check `m.employee_id` — which is genuinely NULL from the outer join — rather than the concatenated string: `case when m.employee_id is null then 'No Manager' else m.first_name || ' ' || m.last_name end`. After the rewrite, all 9 department heads correctly show 'No Manager'. This is a genuine Oracle gotcha that even experienced developers hit — I only caught it by inspecting the output rather than trusting that the query looked right.

### Finding 4 — RANK() skips numbers after ties in F1

F1 uses `rank()`, and the output shows that ties cause the next rank to skip. Three students tied at GPA 3.7 all received rank 5, and the next received rank 8 — skipping 6 and 7. This is the documented behaviour of `rank()`: tied rows share a rank and the next distinct value jumps past the skipped positions. `dense_rank()` would give rank 6 (no skipping), and `row_number()` would give a strict 5, 6, 7 with no ties at all. The task allowed either `rank()` or `dense_rank()`, and I chose `rank()` because it's the more common default and matches the task's first suggestion.

### Finding 5 — Preview-and-verify for E3's DELETE

Before running E3's DELETE, I ran the equivalent SELECT with the same three conditions. It returned exactly 5 rows (enrollment_ids 8, 20, 26, 50, 70). The DELETE reported `"5 rows deleted."` — exactly matching the preview. I did NOT commit immediately. First I verified the total enrollment count dropped from 75 to 70, a delta of 5, and only then did I commit. This preview-verify-then-commit workflow protects against data loss on destructive DML: unlike an UPDATE, a wrong DELETE can't be reversed with the inverse operation.

### Finding 6 — E2's UPDATE verified mathematically

E2's UPDATE raised the salary of 6 Engineering employees, and I verified it by comparing each new salary against the original × 1.05: Julia 48,000 → 50,400; Paul 72,000 → 75,600; George 76,000 → 79,800; Kyle 85,000 → 89,250; Patricia 77,000 → 80,850; Vera 60,000 → 63,000. Every value matched to the cent. Committed only after confirming all six. Trusting that an UPDATE "worked" because it reported a row count isn't the same as verifying the arithmetic — the row count could be right while the expression is wrong, so I checked both.

---

## 9. Conclusion

Working through this assignment end to end showed me that writing SQL is about more than getting a query to run. Tasks with a prescribed technique — `having` instead of `where` for aggregates, `not in` instead of `not exists` for the anti-list, a correlated subquery instead of a join, `rank()` for the window function — reminded me that the same answer can often be reached multiple ways, and choosing the right tool is about demonstrating the concept, not just returning the data. Tasks with edge cases taught me more: NULLs behave counterintuitively in both `avg()` and `||`, foreign keys affect how `not in` behaves, one missing space in a string is enough to split a group, and `rank()` handles ties in a specific and predictable way. The `'ComputerScience'` quirk surfacing three separate times was the perfect illustration — the queries did exactly what they were told, and every surprise in the output was about the data, not the SQL. That distinction between "the query is wrong" and "the query is correctly reporting imperfect data" is my biggest takeaway from this assignment.
