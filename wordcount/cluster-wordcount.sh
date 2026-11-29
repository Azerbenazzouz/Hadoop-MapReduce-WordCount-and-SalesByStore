#!/usr/bin/env bash
set -euo pipefail

hdfs dfs -rm -r -f output

echo "=== CLUSTER WORDCOUNT ==="
hadoop jar /root/wordcount.jar hadoop.mapreduce.tp1.WordCount input output

echo "=== OUTPUT DIRECTORY ==="
hdfs dfs -ls output

hdfs dfs -get -f output/part-r-00000 /root/wordcount-result.txt

echo "=== FIRST 20 LINES OF part-r-00000 ==="
head -20 /root/wordcount-result.txt

echo "=== LAST 20 LINES OF part-r-00000 ==="
tail -20 /root/wordcount-result.txt

echo "=== YARN APPLICATIONS ==="
yarn application -list
