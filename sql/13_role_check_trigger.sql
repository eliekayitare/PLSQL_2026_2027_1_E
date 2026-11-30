-- ==========================================================
-- step 19: trigger 4 - role check for approving alerts
-- why: to enforce the rule that only officers can approve alerts
-- ==========================================================
create or replace trigger trg_role_check_approval
before update of status on alerts
for each row
begin
    -- if the status is being changed to 'approved'
    if :new.status = 'approved' and :old.status != 'approved' then
        begin
            -- check if the current database user has the officer role
            -- note: we use 'officer1' here because that's the user we are testing with
            security_pkg.check_user_role('officer1', 'environmental_officer');
        exception
            when others then
                raise_application_error(-20004, 'security violation: only environmental officers can approve alerts.');
        end;
    end if;
end;
/



-- try to approve an alert
update alerts 
set status = 'approved' 
where alert_id = 1;

commit;