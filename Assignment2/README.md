Section A: SQL Recap (Plain SQL)

Joining employees and courses to departments  creates a Cartesian product because the two child tables lack a direct relationship.Computer Science's numbers as a concrete example: 15 employees × 10 courses would produce 150 joined rows for that department alone, wildly overcounting both sides.

Steps:1.Open a blank SQL worksheet in your database.
      2.Highlight the entire SELECT query.
      3.Click the "Run Statement" play button.
      4.Look at the standard data grid at the bottom of the screen to see the rows and columns

For Sections B, C, and D (Basic PL/SQL Blocks)

Steps:1.Run SET SERVEROUTPUT ON; first so the database is allowed to print text to your screen.
      2.Highlight the entire block of code, starting from DECLARE all the way down to END;.
      3.Click the "Run Statement" play button.
      4.Open the "Script Output" tab at the bottom to read the text messages (like the student's age group or the calculated letter grades).

Section E: Loops 

Steps:1. Make sure your server output is still turned on.
      2.Highlight the entire block of code (these are longer, so make sure you grab the whole thing down to END;).
     3.Click "Run".
    4.Watch the "Script Output" tab as the loop prints out multiple lines one by one, or generates the fully formatted employee report.
 And Note: For E1 Run the select course_id from courses order by course_id; check first that determines whether the loop I wrote  works as is or needs a small fix 
 And for E3 Quick check first select count(*) from students where student_id between 1001 and 1010; If it returns 10, you're safe to run the FOR loop as is If less than 10 then something is wrong 

Section F: Combined Challenge

Steps:1.Make sure your server output is still turned on.
      2.Highlight the entire block of code (these are longer, so make sure you grab the whole thing down to END;).
      3.Click "Run".
      4.Watch the "Script Output" tab as the loop prints out multiple lines one by one, or generates the fully formatted employee report.

Section G: SQL

Steps:1.Open a blank SQL worksheet in your database.
      2.Highlight the entire SELECT query.
      3.Click the "Run Statement" play button.
      4.Look at the standard data grid at the bottom of the screen to see the rows and columns.

And for the record after running each code verify if you get these;
A1(a): 6 rows; CS = 15 employees  / 1,082,000 total; English shows 0s but still appears; Engineering shows 0 courses; sorted by salary desc.
A1(b): All rows show positive over-budget amount; matches A1(a) salary totals.
B1: 4 lines print in order; boolean shows as TRUE/FALSE text, not raw.
B2: Course 110 = Machine Learning; "Limited seats" line only if max_students ≤ 25.
C1: Employee 1 = John Manager; message matches his actual commission/salary; earnings math = salary + salary×commission.
C2: Course 103 = PL/SQL Programming; status band matches enrolled vs max_students ratio.
C3: Student 1020 = Tom Clark; age math correct; both IF blocks (age + enrollment year) print independently.
D1: Enrollment 5; check grade boundaries (80, 90 exactly); mismatch message shows real stored/computed values.
D2: CS → 'BLD-CS | ICT Wing'; budget status matches A1(a)'s CS budget band.
D3: Employee 14 = Nina, Assistant Professor → Rank 3; correctly NOT promotion eligible.
E1: Starts course_id 101; exits right at ≥15 credits; avg cost per credit math checks out.
E2: Must equal A1(a) CS row exactly (15 emp, 1,082,000).
E3: All 10 students (1001–1010) print; label counts sum to exactly 10.
F1: Employee 5 = Tom Engineer, CS; service status/pay grade bands documented and sensible; Dept. Colleagues = 14; raise math = salary×1.10 if applicable.
G1: Must equal E2's numbers exactly (same totals, same highest-paid name/salary)