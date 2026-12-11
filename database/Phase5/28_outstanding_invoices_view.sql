create or replace view vw_outstanding_invoices as
select
    i.invoice_id,
    i.invoice_no,
    i.shipment_id,
    i.total_amount,
    nvl(sum(p.amount), 0) as amount_paid,
    i.total_amount - nvl(sum(p.amount), 0) as balance
from invoices i
left join payments p
  on p.invoice_id = i.invoice_id
where i.status in ('unpaid', 'partially_paid')
group by
    i.invoice_id,
    i.invoice_no,
    i.shipment_id,
    i.total_amount;