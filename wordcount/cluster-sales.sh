#!/usr/bin/env bash
set -euo pipefail

hdfs dfs -rm -r -f output_sales

echo "=== CLUSTER SALES BY STORE ==="
hadoop jar /root/wordcount.jar hadoop.mapreduce.tp1.SalesByStore input output_sales

echo "=== OUTPUT DIRECTORY ==="
hdfs dfs -ls output_sales

hdfs dfs -get -f output_sales/part-r-00000 /root/sales-by-store.txt

echo "=== NUMBER OF STORES ==="
wc -l /root/sales-by-store.txt

echo "=== FIRST 20 LINES (ALPHABETICAL) ==="
head -20 /root/sales-by-store.txt

echo "=== TOP 20 STORES BY TOTAL SALES ==="
sort -k2,2nr /root/sales-by-store.txt | head -20

echo "=== SUM OF ALL STORE TOTALS ==="
awk '{s += $2} END {printf "TOTAL_SALES=%.2f\n", s}' /root/sales-by-store.txt
