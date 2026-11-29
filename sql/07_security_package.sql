-- ==========================================================
-- step 12: security package
-- why: to enforce the rule that inactive users cannot act
-- and to create custom exceptions with clear messages
-- ==========================================================
set serveroutput on;

-- the package specification (what the package can do)
create or replace package security_pkg as
    -- custom exceptions
    e_inactive_user exception;
    e_unauthorized exception;

    -- procedure to check if a user is active
    procedure check_user_status(p_username in varchar2);
    
    -- procedure to check if a user has a specific role
    procedure check_user_role(p_username in varchar2, p_required_role in varchar2);
end security_pkg;
/

-- the package body (how it actually does it)
create or replace package body security_pkg as

    procedure check_user_status(p_username in varchar2) is
        v_status varchar2(20);
    begin
        -- get the user's status from the users table
        select status into v_status
        from users
        where username = p_username;
        
        -- if inactive, raise the custom exception
        if v_status = 'inactive' then
            raise e_inactive_user;
        end if;
        
    exception
        when no_data_found then
            raise_application_error(-20001, 'error: user ' || p_username || ' does not exist.');
        when e_inactive_user then
            -- this is the clear error message the assignment wants
            raise_application_error(-20002, 'access denied: account for ' || p_username || ' is inactive.');
    end check_user_status;

    procedure check_user_role(p_username in varchar2, p_required_role in varchar2) is
        v_role_name varchar2(50);
    begin
        -- join users and roles to find the user's role
        select r.role_name into v_role_name
        from users u
        join roles r on u.role_id = r.role_id
        where u.username = p_username;
        
        -- if the user doesn't have the required role, raise exception
        if v_role_name != p_required_role then
            raise e_unauthorized;
        end if;
        
    exception
        when e_unauthorized then
            raise_application_error(-20003, 'access denied: this action requires the ' || p_required_role || ' role.');
    end check_user_role;

end security_pkg;
/

-- test the package
begin
    dbms_output.put_line('testing active user...');
    security_pkg.check_user_status('citizen1');
    dbms_output.put_line('citizen1 is active.');
    
    dbms_output.put_line('testing inactive user...');
    begin
        security_pkg.check_user_status('inactive_user');
    exception
        when others then
            dbms_output.put_line('caught error: ' || sqlerrm);
    end;
end;
/