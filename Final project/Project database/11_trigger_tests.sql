update queue_tickets
set queue_status = 'waiting'
where queue_id = 4;

insert into queue_history (
    history_id,
    queue_id,
    staff_id,
    action_type,
    action_time,
    remarks
)
values (
    queue_history_seq.nextval,
    5,
    101,
    'called',
    systimestamp,
    'testing invalid history event.'
);

delete from queue_history
where history_id = 10;

select
    queue_id,
    queue_number,
    queue_status
from queue_tickets
where queue_id in (4, 5)
order by queue_id;

select * from table(dbms_xplan.display_cursor(sql_id=>'null', format=>'allstats last'));
