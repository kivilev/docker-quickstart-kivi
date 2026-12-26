-- Kivi Bank (fictional bank): reference data for the training stand, loaded on the first start only.
\set ON_ERROR_STOP on
create table currency_rates (code char(3) primary key, rate numeric(10,4) not null);
insert into currency_rates values ('USD', 1.0000), ('EUR', 1.1000), ('GBP', 1.3000);
-- imitation of a large dump: the load takes 20 seconds
select pg_sleep(20);
