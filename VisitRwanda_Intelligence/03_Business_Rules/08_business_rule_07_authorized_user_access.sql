
/*
===============================================================
VISITRWANDA INTELLIGENCE
BUSINESS RULE 7: AUTHORIZED USERS ONLY
INSPECTION AND DOCUMENTATION
===============================================================

ORIGINAL BUSINESS RULE:
Only authorized users can add, update, or delete records.

BUSINESS REASON:
Only approved users should be allowed to modify tourism
historical records. This protects data integrity and prevents
unauthorized changes.

AFFECTED TABLES:
- ESTABLISHMENT
- PARK_VISITS
- VISITOR_STATISTICS
- ACCOMMODATION_CAPACITY
- GORILLA_STATISTICS
- TOURISM_INVESTMENT
- Other project tables containing business data.

===============================================================
SECTION 1: INSPECT THE CURRENT DATABASE USER
===============================================================
*/

SELECT
    USER AS CURRENT_DATABASE_USER
FROM DUAL;


/*
===============================================================
SECTION 2: INSPECT ROLES GRANTED TO THE CURRENT USER
===============================================================
*/

SELECT
    GRANTED_ROLE,
    ADMIN_OPTION,
    DEFAULT_ROLE
FROM USER_ROLE_PRIVS
ORDER BY GRANTED_ROLE;


/*
===============================================================
SECTION 3: INSPECT SYSTEM PRIVILEGES
===============================================================
*/

SELECT
    PRIVILEGE,
    ADMIN_OPTION
FROM USER_SYS_PRIVS
ORDER BY PRIVILEGE;


/*
===============================================================
SECTION 4: INSPECT OBJECT PRIVILEGES
===============================================================
*/

SELECT
    TABLE_NAME,
    PRIVILEGE,
    GRANTABLE
FROM USER_TAB_PRIVS
ORDER BY TABLE_NAME, PRIVILEGE;


/*
===============================================================
SECTION 5: INSPECT ACCESS-RELATED PROCEDURES AND PACKAGES
===============================================================
*/

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE UPPER(OBJECT_NAME) LIKE '%USER%'
   OR UPPER(OBJECT_NAME) LIKE '%ROLE%'
   OR UPPER(OBJECT_NAME) LIKE '%ACCESS%'
   OR UPPER(OBJECT_NAME) LIKE '%AUTH%'
   OR UPPER(OBJECT_NAME) LIKE '%SECURITY%'
ORDER BY OBJECT_TYPE, OBJECT_NAME;


/*
===============================================================
SECTION 6: INSPECT THE CURRENT DATABASE ACCOUNT
===============================================================
*/

SELECT
    USERNAME,
    USER_ID,
    CREATED
FROM ALL_USERS
WHERE USERNAME = USER;


/*
===============================================================
SECTION 7: INSPECTION FINDINGS
===============================================================

ACTUAL INSPECTION RESULTS:

1. CURRENT DATABASE USER:
   VR_INTELLIGENCE

2. GRANTED ROLES:
   CONNECT
   RESOURCE

3. SYSTEM PRIVILEGES:
   No rows returned by USER_SYS_PRIVS.

4. OBJECT PRIVILEGES:
   INHERIT PRIVILEGES was returned for VR_INTELLIGENCE.

5. ACCESS-RELATED PROCEDURES AND PACKAGES:
   No matching objects were found.

6. DATABASE ACCOUNT:
   VR_INTELLIGENCE exists in ALL_USERS.
   USER_ID = 110.

===============================================================
SECTION 8: IMPLEMENTATION PLAN
===============================================================

1. Establish separate database accounts for authorized users.

2. Create appropriate application roles.

3. Grant only the necessary privileges to each role.

4. Restrict direct INSERT, UPDATE, and DELETE access.

5. Provide controlled PL/SQL procedures for permitted
   database operations.

6. Ensure business-rule validation is applied through
   the approved procedures.

7. Keep the VR_INTELLIGENCE project-owner account available
   for administration and development.

===============================================================
SECTION 9: TEST SCENARIOS
===============================================================

TEST 1:
Inspect the current database user and granted roles.

EXPECTED RESULT:
VR_INTELLIGENCE with CONNECT and RESOURCE roles.

ACTUAL RESULT:
PASSED.

TEST 2:
Inspect system privileges.

EXPECTED RESULT:
No additional system privileges returned.

ACTUAL RESULT:
PASSED.

TEST 3:
Inspect access-related procedures and packages.

EXPECTED RESULT:
No matching objects found.

ACTUAL RESULT:
PASSED.

TEST 4:
Attempt data modification using an unauthorized account.

EXPECTED RESULT:
Modification must be denied.

ACTUAL RESULT:
PENDING.

REASON:
A separate unauthorized account and access-control
structure have not yet been created.

===============================================================
SECTION 10: FINAL BUSINESS RULE STATUS
===============================================================

STATUS:
NEEDS ADDITIONAL STRUCTURES - IMPLEMENTATION PENDING.

REASON:
The current project uses the VR_INTELLIGENCE account.
Separate application users, roles, and controlled access
procedures have not yet been implemented.

IMPLEMENTATION LOCATION:
04_User_Access

IMPORTANT:
This file contains inspection queries and documentation only.
No users, roles, privileges, or historical records were
modified.

===============================================================
END OF BUSINESS RULE 7
===============================================================
*/
