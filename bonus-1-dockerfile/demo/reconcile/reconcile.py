"""Kivi Bank (fictional bank): daily reconciliation of our payments against the partner bank statement.

Usage:  python reconcile.py payments.csv partner_statement.csv [report.xlsx]
Without the third argument the report is only printed. With it the report is also saved to an Excel file.
"""
import csv
import sys
from decimal import Decimal


def load(path, key):
    with open(path, newline="", encoding="utf-8") as f:
        return {row[key]: Decimal(row["amount"]) for row in csv.DictReader(f)}


def save_xlsx(lines, path):
    from openpyxl import Workbook  # needs the openpyxl package, see requirements.txt

    book = Workbook()
    for line in lines:
        book.active.append([line])
    book.save(path)
    print(f"saved: {path}")


def main(argv):
    if len(argv) not in (3, 4):
        print("usage: python reconcile.py payments.csv partner_statement.csv [report.xlsx]")
        return 2
    ours, partner = load(argv[1], "payment_id"), load(argv[2], "reference")

    missing = sorted(set(ours) - set(partner))
    extra = sorted(set(partner) - set(ours))
    mismatch = sorted(p for p in set(ours) & set(partner) if ours[p] != partner[p])

    lines = [
        "Kivi Bank reconciliation report",
        f"our payments: {len(ours)}, partner rows: {len(partner)}",
        f"missing at partner: {len(missing)}, extra at partner: {len(extra)}, amount mismatch: {len(mismatch)}",
        f"RESULT: {len(missing) + len(extra) + len(mismatch)} discrepancies",
    ]
    print("\n".join(lines))
    if len(argv) == 4:
        save_xlsx(lines, argv[3])
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
