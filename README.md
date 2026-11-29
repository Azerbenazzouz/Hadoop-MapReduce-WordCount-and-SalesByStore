# Hadoop MapReduce TP1 — WordCount and SalesByStore

This project contains the MapReduce jobs for TP1 *Le traitement Batch avec Hadoop HDFS et Map Reduce*.

It runs on a 3-node Hadoop cluster in Docker:

| Container | Role | Ports published on Windows |
|---|---|---|
| `hadoop-master` | NameNode + ResourceManager | `9870`, `8088`, `7077`, `16010` |
| `hadoop-worker1` | DataNode + NodeManager | `8040 -> 8042` |
| `hadoop-worker2` | DataNode + NodeManager | `8041 -> 8042` |

Web interfaces:

```text
http://localhost:9870    HDFS NameNode
http://localhost:8088    YARN ResourceManager
http://localhost:8040    worker1 NodeManager
http://localhost:8041    worker2 NodeManager
```

---

## 1. Project structure

```text
D:\hadoop project\
├── steps cmd.txt
├── change the sales.txt
├── wordcount-result.txt          # WordCount result from purchases.txt
├── sales-by-store.txt            # Sales result from purchases.txt
├── sales-from-new-file.txt       # Sales result from edited sales.txt
└── wordcount\
    ├── README.md
    ├── pom.xml
    ├── compile.sh
    ├── local-test.sh
    ├── local-sales-only.sh
    ├── cluster-wordcount.sh
    ├── cluster-sales.sh
    ├── cluster-sales-new.sh
    └── src\main\
        ├── java\hadoop\mapreduce\tp1\
        │   ├── TokenizerMapper.java
        │   ├── IntSumReducer.java
        │   ├── WordCount.java
        │   └── SalesByStore.java
        └── resources\input\
            ├── file.txt          # small WordCount test
            └── sales.txt         # editable sales test data
```

### Java classes

| File | Role |
|---|---|
| `TokenizerMapper.java` | Splits each line into words and emits `(word, 1)`. |
| `IntSumReducer.java` | Sums the `1` values for each word. Also used as WordCount combiner. |
| `WordCount.java` | Configures and launches the WordCount job. |
| `SalesByStore.java` | Configures and launches the sales-per-store job. Contains mapper, combiner, and reducer. |

### Helper scripts

| Script | Purpose |
|---|---|
| `compile.sh` | Compiles all Java classes inside the container and creates `/root/wordcount.jar`. |
| `local-test.sh` | Runs small local tests. **Warning:** it regenerates the old 3-row sales input. |
| `local-sales-only.sh` | Runs `SalesByStore` locally using the current `/root/local-input/sales.txt`. |
| `cluster-wordcount.sh` | Runs WordCount on HDFS `input` → `output`. |
| `cluster-sales.sh` | Runs `SalesByStore` on HDFS `input` → `output_sales`. |
| `cluster-sales-new.sh` | Runs `SalesByStore` on HDFS `sales_input` → `sales_output`. |

---

## 2. Important note about editing `sales.txt`

Editing this file on Windows:

```text
D:\hadoop project\wordcount\src\main\resources\input\sales.txt
```

does **not** automatically change:

- the container copy,
- the local test input,
- or the HDFS input used by the cluster.

You must copy it into the container and, for a cluster run, upload it to HDFS. See section 8.

Also, do **not** use `local-test.sh` to test an edited `sales.txt`; it overwrites `/root/local-input/sales.txt` with its own hardcoded 3 rows. Use `local-sales-only.sh` instead.

---

## 3. Start the Docker cluster

All commands in this section run in **PowerShell** from:

```powershell
cd "D:\hadoop project"
```

Check containers:

```powershell
docker ps -a --filter name=hadoop --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
```

If the containers already exist but are stopped, start them in this order:

```powershell
docker start hadoop-worker2 hadoop-worker1 hadoop-master
```

Verify:

```powershell
docker ps --filter name=hadoop --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
```

Expected:

```text
hadoop-master    Up    ... 9870, 8088, 7077, 16010
hadoop-worker1   Up    ... 8040->8042
hadoop-worker2   Up    ... 8041->8042
```

Do not run `docker run` again if the containers already exist; the names are already taken.

If you ever need to recreate them from scratch, use the commands from the TP page:

```powershell
docker network create --driver=bridge hadoop

docker run -itd --net=hadoop -p 9870:9870 -p 8088:8088 -p 7077:7077 -p 16010:16010 --name hadoop-master --hostname hadoop-master liliasfaxi/hadoop-cluster:latest

docker run -itd -p 8040:8042 --net=hadoop --name hadoop-worker1 --hostname hadoop-worker1 liliasfaxi/hadoop-cluster:latest

docker run -itd -p 8041:8042 --net=hadoop --name hadoop-worker2 --hostname hadoop-worker2 liliasfaxi/hadoop-cluster:latest
```

---

## 4. Start HDFS and YARN

Start Hadoop services from the master:

```powershell
docker exec hadoop-master bash -lc './start-hadoop.sh'
```

Check Java processes:

```powershell
docker exec hadoop-master jps
docker exec hadoop-worker1 jps
docker exec hadoop-worker2 jps
```

Expected on `hadoop-master`:

```text
NameNode
SecondaryNameNode
ResourceManager
Jps
```

Expected on each worker:

```text
DataNode
NodeManager
Jps
```

If the NameNode is in safe mode, leave it:

```powershell
docker exec hadoop-master hdfs dfsadmin -safemode get
docker exec hadoop-master hdfs dfsadmin -safemode leave
docker exec hadoop-master hdfs dfsadmin -safemode get
```

You should see:

```text
Safe mode is OFF
```

---

## 5. Prepare HDFS input

The container already contains `/root/purchases.txt` (about 202 MB). Upload it to HDFS:

```powershell
docker exec hadoop-master bash -lc 'hdfs dfs -mkdir -p input; hdfs dfs -put -f /root/purchases.txt input; hdfs dfs -ls input; hdfs dfs -tail input/purchases.txt'
```

Expected listing:

```text
-rw-r--r--   2 root supergroup  211312924  ... /user/root/input/purchases.txt
```

Meaning:

- permissions: `-rw-r--r--`
- replication: `2`
- owner: `root`
- group: `supergroup`
- size: `211312924` bytes
- path: `/user/root/input/purchases.txt`

Check the last rows:

```powershell
docker exec hadoop-master hdfs dfs -tail input/purchases.txt
```

The data is tab-separated:

```text
2012-01-01	09:00	San Jose	Men's Clothing	214.05	Amex
```

Columns:

```text
date    time    store    product    cost    payment
```

Store and product names can contain spaces, so the sales mapper splits on tabs first.

---

## 6. Compile the project

The Windows host has Java 11 and no Maven, while the container has Java 8 and Hadoop. Therefore, compile **inside the container**.

Copy the project and scripts:

```powershell
docker cp "D:\hadoop project\wordcount" hadoop-master:/root/wordcount
docker cp "D:\hadoop project\wordcount\compile.sh" hadoop-master:/root/compile.sh
```

Compile:

```powershell
docker exec hadoop-master bash /root/compile.sh
```

The script runs:

```bash
cd /root/wordcount
rm -rf /root/wordcount-classes
mkdir -p /root/wordcount-classes

CP="$(hadoop classpath --glob)"

javac -cp "$CP" -d /root/wordcount-classes $(find src/main/java -name "*.java")
jar -cvf /root/wordcount.jar -C /root/wordcount-classes .
```

The final JAR is:

```text
/root/wordcount.jar
```

All job commands specify the main class explicitly, so a manifest is not required.

---

## 7. Local tests

### 7.1 Local WordCount

`local-test.sh` creates its own test file:

```text
Hello Wordcount!
Hello Hadoop!
```

Run:

```powershell
docker cp "D:\hadoop project\wordcount\local-test.sh" hadoop-master:/root/local-test.sh
docker exec hadoop-master bash /root/local-test.sh
```

Expected WordCount output:

```text
Hadoop!	1
Hello	2
Wordcount!	1
```

Explanation:

- `StringTokenizer` splits on whitespace.
- Punctuation stays attached: `Wordcount!` is different from `Wordcount`.
- `Hello` appears twice, so its count is `2`.
- Output is sorted by key.

### 7.2 Local sales test using `local-test.sh`

The old hardcoded rows are:

```text
2012-01-01	09:00	San Jose	Men's Clothing	10.50	Cash
2012-01-01	09:01	San Jose	Cameras	4.50	Visa
2012-01-01	09:02	New York	Cameras	7.00	Amex
```

Expected result:

```text
New York	7.00
San Jose	15.00
```

---

## 8. Run the edited `sales2.txt`

This is the recommended workflow when you change:

```text
D:\hadoop project\wordcount\src\main\resources\input\sales2.txt
```

### 8.1 Local run with the edited file

Copy the edited file and the script:

```powershell
docker cp "D:\hadoop project\wordcount\src\main\resources\input\sales2.txt" hadoop-master:/root/local-input/sales2.txt
docker cp "D:\hadoop project\wordcount\local-sales-only.sh" hadoop-master:/root/local-sales-only.sh
```

Run:

```powershell
docker exec hadoop-master bash /root/local-sales-only.sh
```

Expected output from the current 50-row file:

```text
Chicago	862.47
Los Angeles	1004.49
New York	1066.98
Paris	1153.99
San Jose	1454.00
Tunisia	578.98
```

Grand total:

```text
6120.91
```

### 8.2 Cluster run with the edited file

Use separate HDFS directories so you do not overwrite the big `purchases.txt` input.

Copy the edited file:

```powershell
docker cp "D:\hadoop project\wordcount\src\main\resources\input\sales2.txt" hadoop-master:/root/sales-new.txt
```

Upload it to HDFS:

```powershell
docker exec hadoop-master hdfs dfs -mkdir -p sales_input
docker exec hadoop-master hdfs dfs -put -f /root/sales-new.txt sales_input
```

Run the job:

```powershell
docker exec hadoop-master hdfs dfs -rm -r -f sales_output
docker exec hadoop-master hadoop jar /root/wordcount.jar hadoop.mapreduce.tp1.SalesByStore sales_input sales_output
```

View the result:

```powershell
docker exec hadoop-master hdfs dfs -cat sales_output/part-r-00000
```

Or use the helper script:

```powershell
docker cp "D:\hadoop project\wordcount\cluster-sales-new.sh" hadoop-master:/root/cluster-sales-new.sh
docker exec hadoop-master bash /root/cluster-sales-new.sh
```

Export to Windows:

```powershell
docker exec hadoop-master hdfs dfs -get -f sales_output/part-r-00000 /root/sales-from-new-file.txt
docker cp hadoop-master:/root/sales-from-new-file.txt "D:\hadoop project\sales-from-new-file.txt"
```

---

## 9. Run WordCount on the cluster

Run:

```powershell
docker cp "D:\hadoop project\wordcount\cluster-wordcount.sh" hadoop-master:/root/cluster-wordcount.sh
docker exec hadoop-master bash /root/cluster-wordcount.sh
```

Core commands:

```bash
hdfs dfs -rm -r -f output
hadoop jar /root/wordcount.jar hadoop.mapreduce.tp1.WordCount input output
hdfs dfs -ls output
hdfs dfs -get -f output/part-r-00000 /root/wordcount-result.txt
```

Successful job line:

```text
Job job_... completed successfully
```

Output directory:

```text
output/_SUCCESS
output/part-r-00000    499048 bytes
```

First lines:

```text
0	86
0.01	78
0.02	83
0.03	80
0.04	89
```

Last lines:

```text
Winston–Salem	40208
Women's	230050
Worth	40336
York	40364
and	229667
```

Explanation:

- `_SUCCESS` is an empty marker file meaning the job completed.
- `part-r-00000` is the reducer output.
- Each line is `word<TAB>count`.
- Keys are sorted alphabetically.
- Numbers such as `0.01` are real tokens from the dataset.
- WordCount splits multi-word city names: `Fort Worth` becomes `Fort` and `Worth`.

Export:

```powershell
docker cp hadoop-master:/root/wordcount-result.txt "D:\hadoop project\wordcount-result.txt"
```

---

## 10. Run SalesByStore on the big `purchases.txt`

Run:

```powershell
docker cp "D:\hadoop project\wordcount\cluster-sales.sh" hadoop-master:/root/cluster-sales.sh
docker exec hadoop-master bash /root/cluster-sales.sh
```

Core commands:

```bash
hdfs dfs -rm -r -f output_sales
hadoop jar /root/wordcount.jar hadoop.mapreduce.tp1.SalesByStore input output_sales
hdfs dfs -ls output_sales
hdfs dfs -get -f output_sales/part-r-00000 /root/sales-by-store.txt
```

Output directory:

```text
output_sales/_SUCCESS
output_sales/part-r-00000    2204 bytes
```

Result: 103 stores.

First lines, alphabetical:

```text
Albuquerque	10052311.42
Anaheim	10076416.36
Anchorage	9933500.40
Arlington	10072207.97
Atlanta	9997146.70
```

Top stores:

```text
Philadelphia	10190080.26
Durham	10153890.21
Laredo	10144604.98
Newark	10144052.80
Cincinnati	10139505.74
```

Total:

```text
TOTAL_SALES=773766977.96
```

Export:

```powershell
docker cp hadoop-master:/root/sales-by-store.txt "D:\hadoop project\sales-by-store.txt"
```

---

## 11. How the MapReduce jobs work

### WordCount

```text
Input line: Hello Hadoop!
   |
   | mapper
   v
(Hello, 1)  (Hadoop!, 1)
   |
   | combiner + shuffle + reducer
   v
Hello    2
Hadoop!  1
```

Mapper:

- Uses `StringTokenizer`.
- Emits `(word, 1)`.

Combiner:

- Uses `IntSumReducer`.
- Pre-sums counts locally before shuffle.

Reducer:

- Sums all values for each word.
- Writes `word<TAB>total`.

### SalesByStore

```text
Input line: 2012-01-01  09:00  San Jose  Cameras  120.00  Mastercard
   |
   | mapper
   v
(San Jose, 120.00)
   |
   | combiner + shuffle + reducer
   v
San Jose  1454.00
```

Mapper:

- Splits the line on tabs.
- Uses column `2` as store.
- Uses column `4` as cost.
- Emits `(store, cost)`.
- Increments a `BadAmount` counter if the cost cannot be parsed.

Combiner:

- Pre-sums costs per store on each mapper node.

Reducer:

- Sums partial totals.
- Writes `store<TAB>total`.
- Formats the total with `String.format(Locale.US, "%.2f", sum)`.

Why tabs matter:

```text
San Jose
Fort Worth
Baton Rouge
New York
Los Angeles
```

These store names contain spaces. Splitting on whitespace would break them into multiple keys.

---

## 12. How to read MapReduce output

| Item | Meaning |
|---|---|
| `_SUCCESS` | Empty marker file; the job completed successfully. |
| `part-r-00000` | Output from reducer number 0. |
| `word<TAB>count` | WordCount output format. |
| `store<TAB>total` | SalesByStore output format. |
| Sorted order | Hadoop sorts keys before the reducer. |
| `Reduce input groups` | Number of distinct keys. |
| `Reduce output records` | Number of output lines. |

To display output:

```bash
hdfs dfs -cat output/part-r-00000
hdfs dfs -tail output/part-r-00000
hdfs dfs -ls output
```

Do not use `hdfs dfs -cat` on `input/purchases.txt`; it is 202 MB and will flood the terminal. Use `hdfs dfs -tail`.

---

## 13. Important counters

### WordCount

| Counter | Value | Meaning |
|---|---:|---|
| `HDFS: Number of bytes read` | 211,317,260 | Whole purchases file was read from HDFS. |
| Map input records | 4,138,476 | Number of input lines. |
| Map output records | 27,982,895 | Number of word tokens emitted. |
| Combine input records | 28,488,079 | Word/count pairs processed by combiners. |
| Combine output records | 606,926 | Pairs after local aggregation. |
| Reduce input groups | 51,053 | Distinct words. |
| Reduce output records | 51,053 | One output line per word. |
| HDFS bytes written | 499,048 | Size of `part-r-00000`. |

### SalesByStore on `purchases.txt`

| Counter | Value | Meaning |
|---|---:|---|
| Map input records | 4,138,476 | Same input lines. |
| Map output records | 4,138,476 | One `(store, cost)` per line. |
| Combine input records | 4,138,476 | All records passed through combiner. |
| Combine output records | 309 | Partial per-store sums before shuffle. |
| Reduce input groups | 103 | Distinct stores. |
| Reduce output records | 103 | Final output lines. |
| HDFS bytes written | 2,204 | Size of formatted result. |

### SalesByStore on edited `sales.txt`

| Counter | Value | Meaning |
|---|---:|---|
| Map input records | 51 | 50 data rows plus one leading blank line. |
| Map output records | 50 | The blank line was skipped by the mapper. |
| Combine input records | 50 | All real rows passed through combiner. |
| Combine output records | 6 | Six partial per-store totals. |
| Reduce input groups | 6 | Six distinct stores. |
| Reduce output records | 6 | Six final output lines. |
| HDFS bytes written | 98 | Size of the small result file. |

`Killed map tasks=1` with `Launched map tasks=3` can appear on large jobs. This is usually a speculative duplicate that Hadoop kills after another copy finishes. It is not a job failure.

If no custom `BadAmount` counter appears, all cost fields parsed successfully.

---

## 14. Troubleshooting

### `Name node is in safe mode`

Run:

```bash
hdfs dfsadmin -safemode leave
```

### `Output directory already exists`

MapReduce refuses to overwrite an existing output directory:

```bash
hdfs dfs -rm -r -f output
hdfs dfs -rm -r -f output_sales
hdfs dfs -rm -r -f sales_output
```

### Edited `sales.txt` has no effect

You must copy it into the container and upload it to HDFS:

```powershell
docker cp "D:\hadoop project\wordcount\src\main\resources\input\sales.txt" hadoop-master:/root/sales-new.txt
docker exec hadoop-master hdfs dfs -put -f /root/sales-new.txt sales_input
```

Then run the job with `sales_input sales_output`, not `input output_sales`.

### PowerShell quoting errors

Inline bash expressions such as `$(...)` can be mangled by PowerShell. Use the provided `.sh` scripts instead of pasting long bash commands into PowerShell.

### Local mode fails with `FileNotFoundException`

If a local file path is read by a YARN task, the workers cannot see the master’s local filesystem. `local-sales-only.sh` forces true local mode by placing `/root/local-conf` first on the classpath.

### Scientific notation in sales output

`DoubleWritable` prints values like `1.005231142E7`. The reducer now emits `Text` formatted with `%.2f`, producing readable values such as:

```text
10052311.42
```

---

## 15. Stop the cluster

When finished:

```powershell
docker stop hadoop-master hadoop-worker1 hadoop-worker2
```

Restart later with:

```powershell
docker start hadoop-worker2 hadoop-worker1 hadoop-master
```
