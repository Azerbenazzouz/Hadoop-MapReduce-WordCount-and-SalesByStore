#!/usr/bin/env bash
set -euo pipefail

hdfs dfs -mkdir -p sales_input
hdfs dfs -put -f /root/sales-new.txt sales_input
hdfs dfs -rm -r -f sales_output

echo "=== CLUSTER SALES FROM EDITED FILE ==="
hadoop jar /root/wordcount.jar hadoop.mapreduce.tp1.SalesByStore sales_input sales_output

echo "=== OUTPUT DIRECTORY ==="
hdfs dfs -ls sales_output

hdfs dfs -get -f sales_output/part-r-00000 /root/sales-from-new-file.txt

echo "=== RESULT ==="
cat /root/sales-from-new-file.txt
