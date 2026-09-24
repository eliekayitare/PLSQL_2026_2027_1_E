# Assignment 1: SQL Query

**INSY 8311: Database Development with PL/SQL**
Keza Edwina, ID 28073
Branch: `28073_keza_edwina_assignment1`

## What's in this folder

- `28073_keza_edwina_assignment1.sql`: all 20 required queries plus the bonus, in order (Section A through Section F), each one commented above with what it does and why I wrote it that way.
- `28073_keza_edwina_assignment1.pdf`: the write-up, with a short explanation and the actual result I got for each task when I ran it against my own XEPDB1 instance.
- This readme.

## How to run the queries

1. Open SQL Developer and connect using the `lecturer` connection against XEPDB1 (the one set up in the install guide, with STUDENTS/COURSES/ENROLLMENTS/EMPLOYEES/DEPARTMENTS already loaded and seeded).
2. Go to File > Open and select `28073_keza_edwina_assignment1.sql`. It opens as a new SQL worksheet tab.
3. Run the whole thing with **Run Script** (the script icon, or F5) rather than Run Statement (Ctrl+Enter). Run Script executes every statement top to bottom in order and prints all the output together in the Script Output panel below, which is what you want for a file with 20+ queries in it.
4. If you'd rather check one query at a time, place your cursor inside a single statement and use Run Statement (Ctrl+Enter) instead, the file is laid out section by section (A through F) with a comment above each query, so it's easy to jump around.
5. A couple of things worth flagging before you just hit "Run Script":
   - **E1** adds a column (`advisor_id`) to STUDENTS. If you run the file more than once it will error out the second time since the column already exists, drop it first if you need to re-run (`ALTER TABLE students DROP COLUMN advisor_id;`).
   - **E2** actually raises Engineering salaries by 5% every time it's executed. Run it once, not on every re-run, unless you mean to keep compounding it.
   - **E3** is set up on purpose as SELECT-then-DELETE. Run the SELECT first and look at the rows before running the DELET, that's the whole point of that task.
   - **E4** creates the `honor_roll` view. If it already exists from a previous run, either drop it (`DROP VIEW honor_roll;`) or use `CREATE OR REPLACE VIEW` instead.

## A couple of notes on my approach

- For C4 (students with no enrollments) and D4 (courses nobody has enrolled in), both queries came back with zero rows on the seeded dataset. That's not a mistake, it just means every one of the 50 students has at least one enrollment row, and all 15 courses have been enrolled in by somebody. I checked this manually against the row counts before assuming the queries were broken.
- Section D specifically asks for subquery techniques even where a join would honestly be shorter (D1, D4 especially). I kept them as subqueries on purpose rather than "fixing" them into joins, since that's what's being graded there.
- B4 only counts a student's average score across enrollments where the score isn't NULL, which matters because several students have an "in progress" enrollment with no grade yet (score is NULL until it's assigned) - those rows would otherwise drag averages down incorrectly if I averaged over them as zero.


