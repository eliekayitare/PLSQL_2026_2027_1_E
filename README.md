----------------------------------------------------------------------------------------------
                        SEBATWARE BONNY'S ASSIGNMENT REPORT
                        ID: 28321, GROUP: E

  GUIDE TO RUN SQL COMMANDS IN VS CODE USING ORACLE DEVELOPER TOOL FOR VS OR SQLDEVELOPER
----------------------------------------------------------------------------------------------


SECTION A: FILTERING SORTING AND EXPRESSION

A1: I run this query  in VS Code. The output was 25 Students, with Columns First_name, Last_name and Email. To verify I tempory added column GPA before commit to ensure the output was correct. Emma Davis was the first student with GPA 3.9 While Amy King was the last with the lowest GPA 3.5.

A2: I observed 5 Outputs belonging to the department 'Computer Science' and having 4 credits, with Column Course_name, course_code ,instructor from Table Courses.

A3: Query Returned was 50 students. I used || '' || to Concatenate First_name and last name as Student_names, and using case I added a new Derived Column 'Standing' that Classfy Students into 'Honors(GPA>=3.7),Good(GPA >=3.0 AND GPA <3.7>) and Probation(GPA<3>) According to GPA as Criteria.

To Verify I added a temporary Column the First result was  Alice Johnson having GPA 3.8 and Standing 'Honors'

A4: Query successfully returned 25 Students that meet criteria of being having domain '@email.com' (Which all 50 Students Have) and enrollment on 1 Jan 2024 or after ordered by enrollement date. 
I used TO_DATE() a built function to convert String into date data type that a database can Understand.

The First Student was Having domain with '@email.com' and Being Registered on 1st Jan 2024 after was enrolled on 15TH Jan 2024 while the last was 1ST Sept 2024 as observed on Query result.

**SECTION B: Aggregation and Grouping**

**B1**: Query Successful Returned 6 Departments(LEFT JOINING DEPARTMENTS TO EMPLOYEES), English Department with NULL as No Employee works in that Department.  The Department with  Highest Salary Average  is  Mathematics Department with Avaerage Salary of 82,500 while the least,Business Department with average Salary 57,444.44. I observed that All Average salaries are rounded to 2 decimal Places.

**B2**: Query Successful returned 15 Courses and the Higest number of student enrolled in a course are 10 in Both Introduction to Programming and PL/SQL Programming. I used RIGHT JOIN to ensure that all COURSES are Included even if they are not enrolled.

**B3**: I used "LEFT JOIN" To display Courses Name, The Query Returned Five Course that meets the Condition  of Being enrolled by 5 or more Students.

**B4**: The Query successful returned all studenets(50) as all 50 Students had a Non-Null Scores. I used HAVING COUNT(e.score)>0 Grouped by student_id , to loop for each students to check the number of NULLS

**B5**: The Query Returned Three Columns Showing Highest_GPA=3.9 , Lowest_Gpa= 2.7 and Average= 3.386

**SECTION C**: **JOINS**

**C1**: INNER Join Made the output of for only student enrolled in A course. It Resulted into 75 Rows as One Student can be enrolled in more than one Course.

**C2**: I used Left Join to make sure that all courses are Listed even if they don't have the bugdet. The Query successfuly returned 15 Courses and No Course returned NULL On Budget.

**C3**: Query returned 31 Employees with Managers and Other 9 Employees with No Manager. I used case and Self Join to return all employees with No Managers and to display Column with Managers_Name

**C4** : The Query Returned 0 students as all Students have enrollements.

**C5** : I Left joined Twice Employees: 1. to to find manager's name , 2.to  count to Employees match with department name.

**SECTION D: SUBQUERIES**

**D1**: I nested Queries to Dispay Students studying PL/SQL Programming. It Query Returned 10 Students

 **D2**: Coralated Queries Compared the return value of the inner Query for calculating the overall average. The Query Returned 9 COurses out 15.

 **D3**:  Query returned 5 Employess from Different 5 departments with the highest Salary.

 **D4**: By Using NOT IN , The Query returned 0 rows as No course is not enrolled.

 **SECTION E: Data Definition and Manipulation**

 **E1**:  The Query Altered the Table Students, and by SELECT * FROM STUDENTS; The ADVISOR_ID Appeared with Null auto completed

 **E2**:  Six Records where updated after the Query. after we SET SALARY = SALARY * 1.05 which is Equivalent to 5%

 **E3**: PART 1
        The Query returned 5 /75 rows that will be affected
        PART 2

        