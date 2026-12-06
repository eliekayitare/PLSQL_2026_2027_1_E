
/*
===============================================================
VISITRWANDA INTELLIGENCE
PHASE 04: USER ACCESS
FILE: 01_user_access_inspections.sql
PURPOSE: Inspect existing database users, roles and privileges
===============================================================

IMPORTANT:
These queries are READ ONLY.
They do not create users, change permissions, or modify data.
*/

-- 1. Identify the current database user.
SELECT
    USER AS CURRENT_DATABASE_USER
FROM DUAL;


-- 2. Inspect roles granted to the current user.
SELECT
    GRANTED_ROLE,
    ADMIN_OPTION,
    DEFAULT_ROLE
FROM USER_ROLE_PRIVS
ORDER BY GRANTED_ROLE;


-- 3. Inspect system privileges.
SELECT
    PRIVILEGE,
    ADMIN_OPTION
FROM USER_SYS_PRIVS
ORDER BY PRIVILEGE;


-- 4. Inspect object privileges granted to the current user.
SELECT
    TABLE_NAME,
    PRIVILEGE,
    GRANTABLE
FROM USER_TAB_PRIVS
ORDER BY TABLE_NAME, PRIVILEGE;


-- 5. Inspect project database tables.
SELECT
    TABLE_NAME
FROM USER_TABLES
ORDER BY TABLE_NAME;


-- 6. Inspect existing database users visible to this account.
SELECT
    USERNAME,
    USER_ID,
    CREATED
FROM ALL_USERS
ORDER BY USERNAME;


/*
===============================================================
END OF READ-ONLY INSPECTION
===============================================================
*/
/*
===============================================================
7. INSPECT EFFECTIVE SYSTEM PRIVILEGES
===============================================================
*/

SELECT
    PRIVILEGE
FROM SESSION_PRIVS
ORDER BY PRIVILEGE;
/*
===============================================================
8. CHECK PRIVILEGES REQUIRED FOR USER AND ROLE ADMINISTRATION
===============================================================
*/

SELECT
    PRIVILEGE
FROM SESSION_PRIVS
WHERE PRIVILEGE IN (
    'CREATE USER',
    'CREATE ROLE',
    'GRANT ANY PRIVILEGE',
    'GRANT ANY ROLE',
    'ALTER USER',
    'DROP USER'
)
ORDER BY PRIVILEGE;

/*
===============================================================
9. FINAL INSPECTION FINDINGS
===============================================================

CURRENT DATABASE USER:
VR_INTELLIGENCE

EXISTING ROLES:
- CONNECT
- RESOURCE

AVAILABLE SYSTEM PRIVILEGES:
- CREATE SESSION
- CREATE TABLE
- CREATE PROCEDURE
- CREATE TRIGGER
- CREATE SEQUENCE
- CREATE TYPE
- CREATE CLUSTER
- CREATE INDEXTYPE
- CREATE OPERATOR
- SET CONTAINER

ADMINISTRATIVE PRIVILEGES:
The following privileges were not available:
- CREATE USER
- CREATE ROLE
- GRANT ANY PRIVILEGE
- GRANT ANY ROLE
- ALTER USER
- DROP USER

CONCLUSION:

The current project account can create database objects
such as procedures, triggers, tables and sequences.

However, it cannot administer database users and roles.

IMPLEMENTATION DECISION:

1. Preserve the existing VR_INTELLIGENCE account.
2. Do not attempt unauthorized user or role administration.
3. Implement project-level access validation using PL/SQL.
4. Use controlled database operations where appropriate.
5. Request administrator assistance if actual database
   users or roles must be created.

INSPECTION STATUS:
COMPLETED.

No database privileges or historical records were modified.

===============================================================
END OF INSPECTION
===============================================================
*/


-- =====================================================
-- INSPECTION: APPLICATION ROLES AND PERMISSIONS
-- =====================================================

SELECT
    R.ROLE_ID,
    R.ROLE_NAME,
    R.ROLE_DESCRIPTION,
    P.PERMISSION_ID,
    P.PERMISSION_NAME,
    P.PERMISSION_DESCRIPTION
FROM APP_ROLES R
LEFT JOIN APP_ROLE_PERMISSIONS RP
    ON R.ROLE_ID = RP.ROLE_ID
LEFT JOIN APP_PERMISSIONS P
    ON RP.PERMISSION_ID = P.PERMISSION_ID
ORDER BY R.ROLE_ID, P.PERMISSION_ID;
-- =====================================================
-- INSPECTION: COMPLETE ROLE-PERMISSION MATRIX
-- =====================================================

SELECT
    R.ROLE_NAME,
    P.PERMISSION_NAME
FROM APP_ROLE_PERMISSIONS RP
JOIN APP_ROLES R
    ON RP.ROLE_ID = R.ROLE_ID
JOIN APP_PERMISSIONS P
    ON RP.PERMISSION_ID = P.PERMISSION_ID
ORDER BY
    R.ROLE_ID,
    P.PERMISSION_NAME;
