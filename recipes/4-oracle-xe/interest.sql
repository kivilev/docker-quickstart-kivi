-- Kivi Bank (fictional bank). Old core banking system on Oracle: monthly interest accrual procedure.
-- Run: sqlplus -S system/<password>@localhost/XEPDB1 @/work/interest.sql
set serveroutput on
set feedback off
whenever sqlerror exit failure

create table kivi_deposits (
    id        number primary key,
    balance   number(14,2) not null,
    rate_pct  number(5,2)  not null,
    interest  number(14,2) default 0 not null
);

insert into kivi_deposits values (1, 100000, 12.00, 0);
insert into kivi_deposits values (2,  50000,  8.50, 0);
insert into kivi_deposits values (3, 250000, 10.00, 0);
commit;

create or replace procedure kivi_accrue_interest(p_days in number, p_total out number) is
begin
    update kivi_deposits
       set interest = interest + round(balance * rate_pct / 100 * p_days / 365, 2);
    select sum(interest) into p_total from kivi_deposits;
end;
/

declare
    v_total number;
begin
    kivi_accrue_interest(30, v_total);
    dbms_output.put_line('accrued for 30 days, total interest: ' || to_char(v_total, 'FM999999990.00'));
end;
/

column id format 99
column balance format 999999990.00
column interest format 999990.00
set feedback on
select id, balance, rate_pct, interest from kivi_deposits order by id;

drop procedure kivi_accrue_interest;
drop table kivi_deposits purge;
exit
