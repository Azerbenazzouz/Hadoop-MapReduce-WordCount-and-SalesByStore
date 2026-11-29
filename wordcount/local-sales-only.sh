#!/usr/bin/env bash
set -euo pipefail

mkdir -p /root/local-input
rm -rf /root/local-sales-out

CP="/root/local-conf:$(hadoop classpath --glob):/root/wordcount.jar"

HADOOP_CONF_DIR=/root/local-conf java -cp "$CP" \
  hadoop.mapreduce.tp1.SalesByStore \
  file:///root/local-input/sales2.txt \
  file:///root/local-sales-out

echo "=== LOCAL SALES FROM EDITED FILE ==="
cat /root/local-sales-out/part-r-00000
