create or replace package finance_pkg as

    procedure record_fuel (
        p_trip_id in number,
        p_vehicle_id in number,
        p_liters in number,
        p_cost in number,
        p_odometer in number
    );

    procedure approve_expense (
        p_expense_id in number,
        p_approver_id in number
    );

    function get_invoice_balance (
        p_invoice_id in number
    ) return number;

end finance_pkg;
/


create or replace package body finance_pkg as

    procedure record_fuel (
        p_trip_id in number,
        p_vehicle_id in number,
        p_liters in number,
        p_cost in number,
        p_odometer in number
    ) is
        v_count number;
    begin
        if p_liters <= 0 or p_cost <= 0 then
            raise_application_error(
                -20030,
                'Fuel quantity and cost must be positive.'
            );
        end if;

        if p_odometer < 0 then
            raise_application_error(
                -20031,
                'Odometer reading cannot be negative.'
            );
        end if;

        select count(*)
        into v_count
        from trips
        where trip_id = p_trip_id
          and vehicle_id = p_vehicle_id;

        if v_count = 0 then
            raise_application_error(
                -20032,
                'Trip and vehicle do not match.'
            );
        end if;

        insert into fuel_logs (
            trip_id,
            vehicle_id,
            logged_at,
            liters,
            cost,
            odometer_km
        ) values (
            p_trip_id,
            p_vehicle_id,
            systimestamp,
            p_liters,
            p_cost,
            p_odometer
        );

        dbms_output.put_line('Fuel record saved successfully.');

    end record_fuel;


    procedure approve_expense (
        p_expense_id in number,
        p_approver_id in number
    ) is
        v_status varchar2(20);
        v_role varchar2(30);
    begin
        select role
        into v_role
        from app_users
        where user_id = p_approver_id;

        if v_role not in ('admin', 'cashier') then
            raise_application_error(
                -20033,
                'User is not authorized to approve expenses.'
            );
        end if;

        select approval_status
        into v_status
        from expense_claims
        where expense_id = p_expense_id
        for update;

        if v_status <> 'pending' then
            raise_application_error(
                -20034,
                'Only pending expenses can be approved.'
            );
        end if;

        update expense_claims
        set approval_status = 'approved',
            approved_by = p_approver_id,
            approved_at = systimestamp
        where expense_id = p_expense_id;

        dbms_output.put_line('Expense approved successfully.');

    exception
        when no_data_found then
            raise_application_error(
                -20035,
                'Expense or approver does not exist.'
            );
    end approve_expense;


    function get_invoice_balance (
        p_invoice_id in number
    ) return number is
        v_total number;
        v_paid number;
    begin
        select total_amount
        into v_total
        from invoices
        where invoice_id = p_invoice_id;

        select nvl(sum(amount), 0)
        into v_paid
        from payments
        where invoice_id = p_invoice_id;

        return v_total - v_paid;

    exception
        when no_data_found then
            raise_application_error(
                -20036,
                'Invoice does not exist.'
            );
    end get_invoice_balance;

end finance_pkg;
/