# Kivi Bank (fictional bank). Written for Python 2 in 2011, nobody has touched it since.
# Usage:  python old_buckets.py payments.csv
# Counts payments by size: how many are below 10k, 10-20k, 20-30k and so on.
import csv
import sys

STEP = 10000

buckets = {}
for row in csv.DictReader(open(sys.argv[1], "rb")):
    amount = int(float(row["amount"]))
    key = amount / STEP
    if not buckets.has_key(key):
        buckets[key] = 0
    buckets[key] += 1

print "payments by size, python %d.%d" % sys.version_info[:2]
for key in xrange(max(buckets) + 1):
    print "%3dk - %3dk: %4d" % (key * 10, key * 10 + 10, buckets.get(key, 0))
print "TOTAL: %d" % sum(buckets.values())
