-- Kivi Bank (fictional bank). First look at an unfamiliar PostgreSQL: version, uptime, databases, sessions.
-- Run:  psql -U postgres -f first_look.sql
\pset footer off

select split_part(version(), ' on ', 1) as version,
       date_trunc('second', now() - pg_postmaster_start_time()) as uptime;

select datname as database, pg_size_pretty(pg_database_size(datname)) as size
from pg_database
where not datistemplate
order by pg_database_size(datname) desc, datname;

select usename as user_name, coalesce(client_addr::text, 'inside the container') as client, count(*) as sessions
from pg_stat_activity
where backend_type = 'client backend'
group by 1, 2
order by 3 desc;
