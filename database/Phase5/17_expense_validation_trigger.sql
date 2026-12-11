create or replace trigger trg_validate_expense
before insert or update on expense_claims
for each row
declare
    v_role varchar2(30);
begin
    if :new.amount <= 0 then
        raise_application_error(
            -20120,
            'Expense amount must be greater than zero.'
        );
    end if;

    if :new.category is null
       or trim(:new.category) is null then
        raise_application_error(
            -20121,
            'Expense category is required.'
        );
    end if;

    if :new.reference_no is null
       or trim(:new.reference_no) is null then
        raise_application_error(
            -20122,
            'Expense reference is required.'
        );
    end if;

    if :new.approval_status = 'approved' then

        if :new.approved_by is null
           or :new.approved_at is null then
            raise_application_error(
                -20123,
                'Approved expenses require approver and approval date.'
            );
        end if;

        select role
        into v_role
        from app_users
        where user_id = :new.approved_by;

        if v_role not in ('admin', 'cashier') then
            raise_application_error(
                -20124,
                'Only admin or cashier can approve expenses.'
            );
        end if;

    end if;

end;
/

