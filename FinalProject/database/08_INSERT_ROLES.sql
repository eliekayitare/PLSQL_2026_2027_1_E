
-- NTAIMS: Insert the three system roles

INSERT INTO ROLES (ROLE_NAME, DESCRIPTION)
VALUES (
    'SYSTEM_ADMINISTRATOR',
    'Manages users, roles, detection rules and system settings.'
);

INSERT INTO ROLES (ROLE_NAME, DESCRIPTION)
VALUES (
    'SECURITY_ANALYST',
    'Investigates security alerts and manages incidents.'
);

INSERT INTO ROLES (ROLE_NAME, DESCRIPTION)
VALUES (
    'AUDITOR',
    'Reviews system records and audit history without modifying data.'
);

COMMIT;

-- Verify inserted roles
SELECT ROLE_ID, ROLE_NAME, DESCRIPTION
FROM ROLES
ORDER BY ROLE_ID;
