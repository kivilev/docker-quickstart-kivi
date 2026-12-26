#!/usr/bin/env bash
# Kivi Bank (fictional bank): nightly export of completed transfers for one day.
# Usage: bash export.sh transfers.csv 2026-11-18 out/
# Writes out/transfers_<date>.csv and prints a summary.
set -euo pipefail

src="${1:?input csv}"
day="${2:?date YYYY-MM-DD}"
outdir="${3:-out}"
mkdir -p "$outdir"
out="$outdir/transfers_${day}.csv"

head -n 1 "$src" > "$out"
awk -F';' -v d="$day" 'NR > 1 && substr($2, 1, 10) == d && $6 == "DONE" && $5 + 0 >= 1000' "$src" | sort -t';' -k1,1n >> "$out"

rows=$(( $(wc -l < "$out") - 1 ))
total=$(awk -F';' 'NR > 1 { s += $5 } END { printf "%.2f", s }' "$out")
echo "exported $rows transfers for $day, total $total -> $out"
