-- Kivi Bank (fictional bank). Ticket KB-412: the daily report must work after the upgrade from PostgreSQL 13 to 18.
-- Run the same file on both versions and compare.
select version();

create temp table t (id int, amount numeric(14,2), created_at timestamp, status text);
insert into t values
  (1, 1500.00, '2026-11-18 09:15:00', 'DONE'),
  (2,  200.00, '2026-11-18 10:00:00', 'REJECTED'),
  (3, 9999.99, '2026-11-18 23:59:59', 'DONE'),
  (4,   10.00, '2026-11-19 00:00:01', 'DONE');

-- 1. daily totals with a running sum (window functions are the same in 13 and 18)
select created_at::date as day, count(*) filter (where status = 'DONE') as done,
       sum(amount) filter (where status = 'DONE') as done_amount
from t group by 1 order by 1;

-- 2. this one comes from the ticket: it works on 18, but fails on 13
select any_value(status) as any_status from t;
