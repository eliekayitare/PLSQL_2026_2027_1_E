----------------------------------------------------------------------------------------------
                        SEBATWARE BONNY'S ASSIGNMENT REPORT
                        ID: 28321, GROUP: E

GUIDE TO RUN SQL COMMANDS IN VS CODE USING ORACLE DEVELOPER TOOL FOR VS CODE OR SQL DEVELOPER
----------------------------------------------------------------------------------------------
DISCLAIMER: I ADDED TWO FILES 28321_bonny_sebatware_setup.sql AND 28321_bonny_sebatware_reset.sql NOT REQUIRED IN ASSIGNMENT SUBMISSION BUT ARE ESSENTIAL TO SET UP THE DATABASE AND TO TEST ON REAL DATA SAME AS USED IN THE ASSIGNMENT. I HAVE SAVED THOSE TWO SETUPS IN FOLDER ADDITIONAL SETUPS


**TOOL NEEDED**:
1. VS CODE IDE Or a SQL Developer Setup.
2. For VS CODE, User Needs to install Oracle Developer tool in Extensions.
3. Oracle Database Connection: username, password, host, port and service name (Provided by The Instructor)

**ESTABLISHING CONNECTION**
**For VS CODE**
1. Click the **SQL Developer** icon in the left sidebar of VS Code.(Some Times you have to wait for it To be Activated, Close and re-Open the VS Code for any Failure)
2. Under **Connections**, click **+** (Create Connection).
3. Enter the connection details from the lecturer and click **Test**.
4. When the test is successful, click **Save**, then **Connect**.
5. Expand the connection. You should see folders such as **Tables** and **Views**.

**FOR SQL DEVELOPER**
1. Launch SqlDeveloper Open panel: Click the green "+" icon in the top-left Connections panel.
2. Fill credentials: Enter a Connection Name, your database Username, and your Password as instructed by the lecturer.
3. Enter network data: Input the Hostname (e.g., localhost), Port (usually 1521), and SID or Service Name.
4. Test connection: Click Test and verify that the status reads Success.
5. Save and connect: Click Connect to save your settings and open a new SQL worksheet.

**FILE SUBMITTED**
1. PDF REPORT: 28321_bonny_sebatware_assignment1.pdf : For Approach Description and Results
2. 28321_bonny_sebatware_assignment1.sql : Question and Queries


**STEP A: CREATE THE LECTURER USER (once, as SYS)**
 NB: You can Create any user(Lecturer user is not Mandatory)
Open Command Prompt and log in to the XEPDB1 database as SYS:
```
sqlplus sys/<your_sys_password>@localhost:1521/XEPDB1 as sysdba
```
Then run:
```sql
CREATE USER lecturer IDENTIFIED BY <choose_a_password>;
GRANT CONNECT, RESOURCE TO lecturer;
GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE PROCEDURE,
      CREATE SEQUENCE, CREATE TRIGGER TO lecturer;
GRANT UNLIMITED TABLESPACE TO lecturer;
EXIT;
```
**STEP B: CONNECT AS LECTURER**
 
Create the connection as shown above with Username `lecturer`, Hostname `localhost`, Port `1521`, and **Service Name `XEPDB1`**.
(Use Service Name XEPDB1, not SID XE: the lecturer user was created inside XEPDB1.)
 
**STEP C: RUN THE SETUP FILE**
1. Open `28321_bonny_sebatware_setup.sql`.
2. Press **F5** (Run Script) to run the whole file.
3. At the end, the check query should show: STUDENTS 50, COURSES 15, ENROLLMENTS 75, EMPLOYEES 40, DEPARTMENTS 6.

 Run the setup file **only once**. Running it again gives `ORA-00955: name is already used by an existing object`.
 
**TO START AGAIN FROM ZERO**
1. Run `28321_bonny_sebatware_reset.sql` with **F5**.
2. Run `28321_bonny_sebatware_setup.sql` again with **F5**.
(The reset file also deletes the sequences. If they are not deleted, the student IDs would start at 1051 and the enrollments would fail.)

--------------------------------------------------------------------------------------------------
                              HOW TO RUN STATEMENTS/QUERIES
--------------------------------------------------------------------------------------------------

This is the best way to check each question separately. The keys are the same in VS Code and SQL Developer.
 
1. Click inside the query you want to run (or highlight the whole query).
2. Press **Ctrl + Enter** (Run Statement).
3. Look at the result at the bottom:
   - `SELECT` queries → **Query Result** tab
   - `ALTER`, `UPDATE`, `DELETE`, `CREATE VIEW` → **Script Output** tab
4. Move to the next query and repeat.
**STEP 3: RUN THE WHOLE FILE (OPTIONAL)**
 
1. Press **F5** (Run Script).
2. All statements run from top to bottom, and the results appear in the **Script Output** tab.
**STEP 4: RUN THE QUESTIONS IN ORDER (A → F)**
 
Section E changes the data:
- **E1** adds a column to STUDENTS (it gives an error if run twice).
- **E2** increases Engineering salaries by 5% (running it again adds another 5%).
- **E3** deletes 5 enrollments.
If you run Section E before the other sections, some results will be different from the report. For example, C1 returns 70 rows instead of 75.
 
**STEP 5: SAVE OR UNDO CHANGES**
- `COMMIT;` → saves the changes made by UPDATE and DELETE.
- `ROLLBACK;` → undoes those changes (only before COMMIT).
- `ALTER TABLE` and `CREATE VIEW` are saved automatically and cannot be undone with ROLLBACK.


 