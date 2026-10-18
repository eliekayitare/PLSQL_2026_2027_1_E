
Group Members :umutoni wase sonia 20251IMA013
               isimbi ange christa 20251IMA005



Software and Database Requirements
Before starting the assignment, ensure that the required software and database components are installed and configured:

Oracle Database 21c Express Edition (XE)
The XEPDB1 pluggable database
One of the following SQL development tools:
Visual Studio Code with the Oracle Developer Tools extension installed
Oracle SQL Developer desktop application
Database Connection Configuration
Create a database connection using the details listed below.


Setting	Configuration
Host	localhost
Port	1521
Service Name	XEPDB1
Username	lecturer
Password	The password assigned for your class database
Security reminder: Do not store your database password in a shared folder or public repository. Enter it directly into your SQL application when setting up the connection.

Running the SQL Assignment
First, establish a connection to the XEPDB1 database using the lecturer account. Once connected, open the SQL file containing the assignment tasks.

Option 1: Using Visual Studio Code
Open the project directory in Visual Studio Code.
Check that Oracle Developer Tools is installed and that your database connection is working.
Open the assignment's .sql file.
Highlight the SQL statement or code section you want to execute.
Press Ctrl + Enter on Windows or Linux, or Cmd + Enter on macOS.
Examine the results displayed in the output panel and resolve any errors that appear.
Option 2: Using Oracle SQL Developer
Launch Oracle SQL Developer.
Connect to the database using the saved lecturer connection for XEPDB1.
Load the SQL file for the assignment.
To execute an individual statement, position the cursor inside it or select the required section, then press Ctrl + Enter.
To execute the entire script, press F5.
Review the Script Output or query results to ensure that the commands execute correctly.
Important: Open the SQL file from its actual location in your project. If the file is stored in a different directory, use the correct path.

Task A2: Discussion of the Loop-Based Method
The loop-based solution handles course information individually, processing one course during each iteration. For every course, a SELECT statement retrieves its details from the COURSES table, while a separate query calculates the number of associated records in the ENROLLMENTS table.

Although this method produces the required information, it executes multiple queries as the loop progresses. This can increase the number of database operations, particularly when the database contains many courses.

An alternative is to use a single SQL query that combines the relevant information from both tables and applies grouping to calculate the enrollment totals. This approach can reduce repeated query execution, simplify the implementation, and potentially improve performance when working with larger datasets.

Final Verification
Before submitting the assignment, confirm the following:

The database connection points to the correct service, XEPDB1.
The correct assignment SQL file has been opened.
All required tasks have been executed.
The output has been checked, and any errors have been addressed.
The SQL file contains the correct task labels and filename.
The final report reflects the results produced by the latest version of the script.
Submission Guidelines
Once you have completed the assignment, prepare the final SQL file and include the README document if requested by your lecturer. Verify that the code runs correctly with the specified database account and that all results presented in your report are consistent with the final version of your script.