#!/usr/bin/env bash
set -euo pipefail

mkdir -p /root/local-input /root/local-conf

printf 'Hello Wordcount!\nHello Hadoop!\n' > /root/local-input/file.txt

printf "2012-01-01\t09:00\tSan Jose\tMen's Clothing\t10.50\tCash\n2012-01-01\t09:01\tSan Jose\tCameras\t4.50\tVisa\n2012-01-01\t09:02\tNew York\tCameras\t7.00\tAmex\n" > /root/local-input/sales.txt

cat > /root/local-conf/core-site.xml <<'EOF'
<configuration>
  <property>
    <name>fs.defaultFS</name>
    <value>file:///</value>
  </property>
</configuration>
EOF

cat > /root/local-conf/mapred-site.xml <<'EOF'
<configuration>
  <property>
    <name>mapreduce.framework.name</name>
    <value>local</value>
  </property>
</configuration>
EOF

rm -rf /root/local-output /root/local-sales-out

CP="/root/local-conf:$(hadoop classpath --glob):/root/wordcount.jar"

echo "=== LOCAL WORDCOUNT ==="
HADOOP_CONF_DIR=/root/local-conf java -cp "$CP" \
  hadoop.mapreduce.tp1.WordCount \
  file:///root/local-input/file.txt \
  file:///root/local-output
echo "--- local wordcount result ---"
cat /root/local-output/part-r-00000

echo "=== LOCAL SALES ==="
HADOOP_CONF_DIR=/root/local-conf java -cp "$CP" \
  hadoop.mapreduce.tp1.SalesByStore \
  file:///root/local-input/sales.txt \
  file:///root/local-sales-out
echo "--- local sales result ---"
cat /root/local-sales-out/part-r-00000
