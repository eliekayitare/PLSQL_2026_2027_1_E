----------------------------------------------------------------------------------------------
SEBATWARE BONNY'S ASSIGNMENT REPORT
ID: 28321
----------------------------------------------------------------------------------------------
Tool used: Oracle Developer Tool for VS Code

SECTION A: FILTERING SORTING AND EXPRESSION

A1: I run this query  in VS Code. The output was 25 Students, with Columns First_name, Last_name and Email. To verify I tempory added column GPA before commit to ensure the output was correct. Emma Davis was the first student with GPA 3.9 While Amy King was the last with the lowest GPA 3.5.

A2: I observed 5 Outputs belonging to the department 'Computer Science' and having 4 credits, with Column Course_name, course_code ,instructor from Table Courses.

A3: Query Returned was 50 students. I used || '' || to Concatenate First_name and last name as Student_names, and using case I added a new Derived Column 'Standing' that Classfy Students into 'Honors(GPA>=3.7),Good(GPA >=3.0 AND GPA <3.7>) and Probation(GPA<3>) According to GPA as Criteria.

To Verify I added a temporary Column the First result was  Alice Johnson having GPA 3.8 and Standing 'Honors'

A4: Query successfully returned 25 Students that meet criteria of being having domain '@email.com' (Which all 50 Students Have) and enrollment on 1 Jan 2024 or after ordered by enrollement date. 
I used TO_DATE() a built function to convert String into date data type that a database can Understand.

The First Student was Having domain with '@email.com' and Being Registered on 1st Jan 2024 after was enrolled on 15TH Jan 2024 while the last was 1ST Sept 2024 as observed on Query result.

