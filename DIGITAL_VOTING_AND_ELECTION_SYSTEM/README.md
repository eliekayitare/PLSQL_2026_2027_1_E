DIGITAL VOTING AND ELECTION SYSTEM

Student Name: Umuhoza Chanisse 
 
Student ID: 27769
 
Project: Digital Voting and Election System 
 
Academic Year: 2026–2027  

 1. Project Overview

The Digital Voting and Election System is a database-driven project developed using Oracle Database and PL/SQL.

The project demonstrates how database technology and stored procedures can support election data management, voting-related operations, election
 result reporting, data validation, auditing, and election information retrieval.

The project uses Rwanda's 2024 election data to demonstrate election analytics and reporting.

 2. Technologies Used

- Oracle Database XE

- Oracle SQL Developer

- PL/SQL

- SQL

- Windows Command Prompt

 3. Main Project Objectives

- Design and implement a relational election database.

- Manage application roles and user access.

- Store voter, election, candidate, and electoral area information.

- Implement voting-related business rules.

- Validate and clean imported election data.

- Store historical election results.

- Generate election reports and statistical findings.

- Develop a PL/SQL-based Election Q&A Assistant.

- Provide a simple PL/SQL menu for accessing system features.

 4. Main System Features

 Database Management
The database manages users, roles, voters, elections, electoral areas, candidates, parties, ballots, and election results.

 Security and Access Management

The system includes application roles such as:

- ADMIN

- ELECTION_OFFICER

- VOTER

- ANALYST

 Voting Operations

The system includes voter eligibility, voter participation, ballot submission, ballot choices, and related database integrity checks.

 Data Loading and Cleaning

Election data is loaded into staging and historical tables. Validation checks help identify missing, invalid, and duplicate records before data is used 
for reporting.

 Election Analytics and Reporting

The system generates reports covering:

- Presidential election results.

- Parliamentary election results.

- Voter turnout.

- Invalid votes.

- Main election findings.

 Election Q&A Assistant

The PL/SQL Election Q&A Assistant allows users to ask questions about election results and receive answers based on the available project data.

 PL/SQL Menu

The system provides a menu through `RUN_ELECTION_MENU` with six options for accessing election reports and the Q&A Assistant.

 5. Database Design

The database contains tables for application security, geographical administration, voter registration, election management, voting operations, 
historical results, and data quality management.

Important database objects include:

- APP_USERS

- APP_ROLES

- USER_ROLES

- AUDIT_LOG

- PROVINCES

- DISTRICTS

- VOTERS

- ELECTIONS

- ELECTORAL_AREAS

- CANDIDATES

- CONTESTS

- VOTER_ELIGIBILITY

- VOTER_PARTICIPATION

- BALLOTS

- BALLOT_CHOICES

- HIST_ELECTIONS

- HIST_ELECTION_RESULTS

The database also uses sequences, indexes, constraints, triggers, procedures, functions, and packages to support system operations and data integrity.

 6. Data Sources

The project uses Rwanda 2024 election information from the following organizations:

- Rwanda National Electoral Commission (NEC)

- International Institute for Democracy and Electoral Assistance (International IDEA)

- Inter-Parliamentary Union (IPU)

The sources are documented in the project's data-loading and documentation folders.

 7. Main Findings from the Rwanda 2024 Dataset

The project reports the following findings:

Presidential Election

- Paul Kagame: 8,822,794 votes (99.18%).

- Frank Habineza: 44,479 votes (0.50%).

- Philippe Mpayimana: 28,466 votes (0.32%).

- Total valid votes represented in the dataset: 8,895,739.

Parliamentary Election

- FPR-Inkotanyi: 6,126,433 votes (68.83%).

- The dataset represents 37 of the 53 directly elected seats.

Voter Turnout

- Registered voters: 9,071,157.

- Votes cast: 8,907,876.

- Calculated turnout: approximately 98.20%.

Invalid Votes

- Presidential: 12,137.

- Parliamentary: 6,423.

These figures are presented according to the project's loaded data and documented sources. The reporting-area coverage and scope of each 
dataset should be considered when interpreting the findings.

 8. How to Run the System

1. Open Oracle SQL Developer.

2. Connect to the VOTING_OWNER database schema.

3. Open and execute the required database design and setup scripts.

4. Execute the data-loading and cleaning scripts.

5. Compile the PL/SQL procedures and packages.

6. Enable DBMS Output.

7. Display the system menu:


SET SERVEROUTPUT ON;

BEGIN
    SHOW_ELECTION_MENU;
END;


8. Run a selected menu option. For example, to view presidential election results:


SET SERVEROUTPUT ON;

BEGIN
    RUN_ELECTION_MENU(1);
END;
/


The menu options are:

 Option            Function 

 1                 View Presidential Election Results 

 2                 View Parliamentary Election Results 

 3                 View Voter Turnout 


 4                 View Invalid Votes 

 5                 View Main Election Findings 

 6                 Ask the Election Q&A Assistant 

 0                 Exit 

To test the Q&A package directly, execute:

SET SERVEROUTPUT ON;

DECLARE
    V_ANSWER VARCHAR2(4000);
BEGIN
    V_ANSWER := ELECTION_QA_PKG.ANSWER_QUESTION(
        'Who won the presidential election?'
    );

    DBMS_OUTPUT.PUT_LINE(V_ANSWER);
END;
/


 9. Testing and Verification

The project includes database and PL/SQL testing covering:

- Database object validity.

- Data-loading and validation checks.

- Voter eligibility.

- Voter participation uniqueness.

- Ballot and ballot-choice relationships.

- Election result calculations.

- PL/SQL menu functionality.

- Election Q&A responses.

All six menu options were successfully tested, and the Q&A Assistant returned the expected answer in the final test.



 10. Limitations and Future Improvements

- The project is a database-focused academic implementation and does not include a public-facing web application.

- The historical election dataset has defined reporting-area coverage and should not be interpreted beyond its documented scope.

- The Q&A Assistant uses programmed PL/SQL question-handling logic and stored election data; it is not a connection to an external generative AI service.

- Future improvements could include additional election datasets, expanded reporting, stronger user authentication, and a secure graphical interface.

 11. Conclusion

The Digital Voting and Election System demonstrates the use of Oracle Database and PL/SQL in developing a structured election database, implementing 
business rules, validating data, recording voting-related operations, and producing election reports.



Developed by: Umuhoza Chanisse 
 
Student ID: 27769