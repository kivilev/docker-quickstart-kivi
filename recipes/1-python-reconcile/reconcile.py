"""Kivi Bank (fictional bank): daily reconciliation of our payments against the partner bank statement.

Usage:  python reconcile.py payments.csv partner_statement.csv report.txt
Only the standard library is used, no packages to install.
"""
import csv
import sys
from decimal import Decimal


def load_ours(path):
    with open(path, newline="", encoding="utf-8") as f:
        return {row["payment_id"]: Decimal(row["amount"]) for row in csv.DictReader(f)}


def load_partner(path):
    with open(path, newline="", encoding="utf-8") as f:
        return {row["reference"]: Decimal(row["amount"]) for row in csv.DictReader(f)}


def main(argv):
    if len(argv) != 4:
        print("usage: python reconcile.py payments.csv partner_statement.csv report.txt")
        return 2
    ours = load_ours(argv[1])
    partner = load_partner(argv[2])

    missing_at_partner = sorted(set(ours) - set(partner))
    extra_at_partner = sorted(set(partner) - set(ours))
    mismatch = sorted(pid for pid in set(ours) & set(partner) if ours[pid] != partner[pid])

    lines = [
        "Kivi Bank reconciliation report",
        f"our payments: {len(ours)}, partner rows: {len(partner)}",
        f"our total: {sum(ours.values()):.2f}, partner total: {sum(partner.values()):.2f}",
        "",
        f"missing at partner ({len(missing_at_partner)}):",
        *[f"  {pid} {ours[pid]:.2f}" for pid in missing_at_partner],
        f"extra at partner ({len(extra_at_partner)}):",
        *[f"  {pid} {partner[pid]:.2f}" for pid in extra_at_partner],
        f"amount mismatch ({len(mismatch)}):",
        *[f"  {pid} ours {ours[pid]:.2f} partner {partner[pid]:.2f}" for pid in mismatch],
        "",
        f"RESULT: {len(missing_at_partner) + len(extra_at_partner) + len(mismatch)} discrepancies",
    ]
    with open(argv[3], "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("\n".join(lines))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
