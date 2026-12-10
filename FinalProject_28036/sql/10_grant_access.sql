-- Run as SOCIAL_28036 after creating both Oracle logins.
BEGIN
    admin_pkg.set_user_access('SOCIAL_ANALYST_28036', 'ANALYST', 'Y');
    admin_pkg.set_user_access('SOCIAL_MANAGER_28036', 'MANAGER', 'Y');
    COMMIT;
END;
/
GRANT EXECUTE ON report_pkg TO social_analyst_28036;
GRANT EXECUTE ON report_pkg TO social_manager_28036;