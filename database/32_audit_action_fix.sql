-- Match audit trigger action values with the audit table constraint.

alter table audit_log drop constraint ck_audit_action;

alter table audit_log
    add constraint ck_audit_action
    check (action_type in ('insert', 'update', 'delete',
                           'INSERT', 'UPDATE', 'DELETE'));
