Section 1: Verification 
 
I first run a verify query where i noticed i had 4 duplicates so i had to drop all tables and then re-run the script from scratch to get rid of all the duplicates and remain with a clean sheet 
 

Section 2: Testing approach 

At each task, I cleared the worksheet and wrote a new query then run it alone in run single statement. 

 
Section 3: Issue with self-join in C3 

For employees with no manager, I had used NVL(m.first_name || ' ' || m.last_name, 'No Manager') and it was showing blank instead of ‘no manager’ where nvl concatenates null values into an empty string not null so I changed it to check if m.employee_id is null with a case statement without using nvl. 

 
 