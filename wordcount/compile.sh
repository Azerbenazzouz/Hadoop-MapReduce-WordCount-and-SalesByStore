#!/usr/bin/env bash
set -euo pipefail

cd /root/wordcount
rm -rf /root/wordcount-classes
mkdir -p /root/wordcount-classes

CP="$(hadoop classpath --glob)"

javac -cp "$CP" -d /root/wordcount-classes $(find src/main/java -name "*.java")
jar -cvf /root/wordcount.jar -C /root/wordcount-classes .
