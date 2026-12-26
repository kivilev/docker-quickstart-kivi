-- Kivi Bank (fictional bank). Lesson 10: self-check after restoring the dump.
select 'accounts' as table_name, count(*) as row_count from accounts
union all
select 'clients', count(*) from clients
union all
select 'transfers', count(*) from transfers
order by table_name;

select count(*) as done_transfers, sum(amount) as done_amount
from transfers
where status = 'DONE';
