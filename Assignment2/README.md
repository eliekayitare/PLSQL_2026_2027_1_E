PL/SQL Assignment 2 

Kavumbagu Kenny David 

Tool: Oracle SQL Developer

What this is about

This README breaks down exactly how I tackled Assignment 2. The assignment started with some SQL review, then moved into variables, IF statements, CASE, loops, and wrapped up with a tougher problem that brought everything together. The whole thing’s organized from A to G. I mostly worked with the departments, employees, courses, enrollments, and students tables.

How I worked

Here’s the pattern I stuck to for each question. First, I looked closely at what was being asked—figured out which table and row the block should use. Then I wrote out my code and ran it in SQL Developer (with SET SERVEROUTPUT ON). After I saw it working, I’d take a screenshot of the output and jot down a quick explanation of my approach.

Some habits I kept along the way:

- Used %TYPE and %ROWTYPE instead of hardcoding datatypes, so my code doesn’t break if the table changes.
- Watched out for NULL values—I used NVL in calculations and checked IS NULL before running CASE and IF.
- Made sure to use TO_CHAR when printing dates and numbers with DBMS_OUTPUT.PUT_LINE.
- Double-checked my answers for consistency, especially where numbers should match across questions (like the Computer Science data in A1, E2, and G1).

What I did in each section

Section A (SQL recap)
In A1(a), I used a LEFT JOIN to make sure every department shows up, even the ones with no employees. I counted employees with COUNT(e.employee_id), not COUNT(*), to avoid empty departments showing “1.” For the course count, I used a subquery—keeps the joins clean. In A1(b), to check if a department was over budget, I used HAVING SUM(e.salary) > d.budget, because WHERE can’t look at grouped totals. Only Computer Science went over budget: 1,147,000 vs. 750,000.

Section B (variables)
B1: Declared four variables, loaded the course name with SELECT INTO, and printed everything. Used CASE to print the boolean, TO_CHAR for the date. B2: Used %TYPE to pull one course row. B3: Used %ROWTYPE for an employee row, then pulled out the hire year and figured out years of service with TRUNC(MONTHS_BETWEEN(...)/12).

Section C (IF / ELSIF / ELSE)
C1: Checked an employee’s commission and salary with IF/ELSIF, then printed their total possible earnings (used NVL so missing commission was treated as 0). C2: Counted enrollments for a course, compared that to max students, and printed a message about the status. C3: Calculated a student’s age, printed their age group, and had a separate IF for the “cohort” message, so both could show at once.

Section D (CASE)
D1: Used a searched CASE to translate a test score into a grade. Checked IS NULL first to avoid treating missing scores as F’s. I compared the computed grade to the one stored. D2: Simple CASE on department name for the building code, then another CASE for budget status. D3: Searched CASE for job rank, with exact matches before pattern matches, then an IF for promotion eligibility.

Section E (loops)
E1: Simple LOOP, adding course credits starting from 101, stopping when I hit 15 or the table runs out. Tuition’s just credits times 150,000. (17 credits = RWF 2,550,000.) E2: WHILE loop with a cursor for Computer Science staff. Fetched once before the loop, looped while %FOUND, and fetched again at the bottom, so I didn’t miss or repeat anyone. E3: Numeric FOR loop over students 1001 to 1010, with a CASE for honors and one for course load, plus counters for the summary stats.

Section F (combined challenge)
One big block for employee 5: figured out service status (IF/ELSIF), pay grade (CASE), and whether to recommend a 10% raise. Then I used a FOR loop to scan the employee’s department for the highest salary, count co-workers (excluding the employee himself), and see how many earn more. In the end, it prints a formatted summary.

Section G (SQL)
G1: Did the E2 analysis as a single SELECT, using COUNT(CASE WHEN ...) for groups and KEEP (DENSE_RANK FIRST ORDER BY salary DESC) for the top earner’s name. The numbers matched what I had in E2.

Main results

- Computer Science has 16 employees. Their combined salary is RWF 1,147,000.
- Average salary: RWF 71,687.50
- 5 people make over 75,000; 4 make less than 65,000
- Amy Professor is the highest paid at RWF 102,000
- E1’s final tuition: 17 credits, RWF 2,550,000

How to run

1. Connect to the database in SQL Developer.
2. Run SET SERVEROUTPUT ON;
3. For each block, use Run Script (F5)—the trailing / keeps it clean.
4. Check the Script Output tab for the results.

What I learned

If you just want a summary, plain SQL is faster—databases do that sort of work best. But as soon as you need to use variables, make decisions, or handle things row by row, PL/SQL feels more natural. Doing the report in both E2 and G1 made that difference stand out to me.