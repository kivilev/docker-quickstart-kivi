"""Kivi Bank (fictional bank): reconciliation of payments stored in PostgreSQL against the partner bank statement.

Our payments are read from the database (DB_HOST, DB_USER, DB_PASSWORD, DB_NAME),
the partner statement from the CSV file /data/partner_statement.csv. The report is printed to the log.
"""
import csv
import os
import sys
from decimal import Decimal

import psycopg

STATEMENT = "/data/partner_statement.csv"


def load_ours():
    missing = [v for v in ("DB_HOST", "DB_USER", "DB_PASSWORD", "DB_NAME") if not os.environ.get(v)]
    if missing:
        sys.exit("FATAL: environment variable(s) not set: " + ", ".join(missing))
    env = os.environ
    try:
        with psycopg.connect(host=env["DB_HOST"], user=env["DB_USER"], password=env["DB_PASSWORD"],
                             dbname=env["DB_NAME"], connect_timeout=3) as conn:
            return dict(conn.execute("select payment_id, amount from payments").fetchall())
    except psycopg.OperationalError as error:
        sys.exit(f"FATAL: cannot connect to the database at {env['DB_HOST']}: {str(error).splitlines()[0]}")


def load_partner():
    try:
        with open(STATEMENT, newline="", encoding="utf-8") as f:
            return {row["reference"]: Decimal(row["amount"]) for row in csv.DictReader(f)}
    except FileNotFoundError:
        sys.exit(f"FATAL: {STATEMENT} not found, mount the folder with the statement to /data")


def main():
    partner, ours = load_partner(), load_ours()
    missing = sorted(set(ours) - set(partner))
    extra = sorted(set(partner) - set(ours))
    mismatch = sorted(p for p in set(ours) & set(partner) if ours[p] != partner[p])
    print("Kivi Bank reconciliation report (payments from the database)")
    print(f"our payments: {len(ours)}, partner rows: {len(partner)}")
    print(f"missing at partner: {len(missing)}, extra at partner: {len(extra)}, amount mismatch: {len(mismatch)}")
    print(f"RESULT: {len(missing) + len(extra) + len(mismatch)} discrepancies")


if __name__ == "__main__":
    main()
