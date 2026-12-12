

    PROJECT: DIGITAL VOTING AND ELECTION SYSTEM
    FILE: 07_create_user_voter_links.sql
    PURPOSE: Link application accounts to registered voters.

    RULES:
    1. One application account can link to only one voter.
    2. One voter can link to only one application account.
    3. Staff accounts do not require a voter link.
    4. Ballot and ballot-choice records are not linked to voter IDs.

    AUTHOR: Umuhoza Chanisse
    STUDENT ID: 27769




SET SERVEROUTPUT ON;

CREATE TABLE USER_VOTER_LINKS (
    USER_ID NUMBER NOT NULL,
    VOTER_ID NUMBER NOT NULL,
    LINKED_AT TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,

    CONSTRAINT PK_USER_VOTER_LINKS
        PRIMARY KEY (USER_ID),

    CONSTRAINT UQ_UVL_VOTER
        UNIQUE (VOTER_ID),

    CONSTRAINT FK_UVL_USER
        FOREIGN KEY (USER_ID)
        REFERENCES APP_USERS (USER_ID),

    CONSTRAINT FK_UVL_VOTER
        FOREIGN KEY (VOTER_ID)
        REFERENCES VOTERS (VOTER_ID)
);

-- Verify that the table was created.

SELECT TABLE_NAME
FROM USER_TABLES
WHERE TABLE_NAME = 'USER_VOTER_LINKS';

-- Verify the columns.

SELECT COLUMN_ID,
       COLUMN_NAME,
       DATA_TYPE,
       NULLABLE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME = 'USER_VOTER_LINKS'
ORDER BY COLUMN_ID;

-- Verify all constraints.

SELECT CONSTRAINT_NAME,
       CONSTRAINT_TYPE,
       STATUS
FROM USER_CONSTRAINTS
WHERE TABLE_NAME = 'USER_VOTER_LINKS'
ORDER BY CONSTRAINT_TYPE, CONSTRAINT_NAME;

-- Verify that the table is initially empty.

SELECT COUNT(*) AS TOTAL_LINKS
FROM USER_VOTER_LINKS;

