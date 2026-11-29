package hadoop.mapreduce.tp1;

import org.apache.hadoop.conf.Configuration;
import org.apache.hadoop.fs.Path;
import org.apache.hadoop.io.DoubleWritable;
import org.apache.hadoop.io.Text;
import org.apache.hadoop.mapreduce.Job;
import org.apache.hadoop.mapreduce.Mapper;
import org.apache.hadoop.mapreduce.Reducer;
import org.apache.hadoop.mapreduce.lib.input.FileInputFormat;
import org.apache.hadoop.mapreduce.lib.output.FileOutputFormat;

import java.io.IOException;
import java.util.Locale;

public class SalesByStore {

    public static class SalesMapper extends Mapper<Object, Text, Text, DoubleWritable> {

        private final Text store = new Text();
        private final DoubleWritable cost = new DoubleWritable();

        @Override
        protected void map(Object key, Text value, Context context)
                throws IOException, InterruptedException {

            String line = value.toString().trim();
            if (line.isEmpty()) return;

            /*
             * purchases.txt is tab-separated and store/product names contain spaces.
             * The whitespace fallback is only for simple local test files.
             */
            String[] parts = line.contains("\t")
                    ? line.split("\t+")
                    : line.split("\\s+");

            if (parts.length < 5) return;

            try {
                String amount = parts[4].replace("$", "").trim();

                store.set(parts[2].trim());
                cost.set(Double.parseDouble(amount));

                context.write(store, cost);
            } catch (NumberFormatException e) {
                context.getCounter("Sales", "BadAmount").increment(1);
            }
        }
    }

    public static class SalesCombiner extends Reducer<Text, DoubleWritable, Text, DoubleWritable> {

        private final DoubleWritable partial = new DoubleWritable();

        @Override
        protected void reduce(Text key, Iterable<DoubleWritable> values, Context context)
                throws IOException, InterruptedException {

            double sum = 0.0;
            for (DoubleWritable value : values) {
                sum += value.get();
            }

            partial.set(sum);
            context.write(key, partial);
        }
    }

    public static class SalesReducer extends Reducer<Text, DoubleWritable, Text, Text> {

        @Override
        protected void reduce(Text key, Iterable<DoubleWritable> values, Context context)
                throws IOException, InterruptedException {

            double sum = 0.0;
            for (DoubleWritable value : values) {
                sum += value.get();
            }

            context.write(key, new Text(String.format(Locale.US, "%.2f", sum)));
        }
    }

    public static void main(String[] args) throws Exception {
        Configuration conf = new Configuration();
        Job job = Job.getInstance(conf, "total sales by store");

        job.setJarByClass(SalesByStore.class);

        job.setMapperClass(SalesMapper.class);
        job.setCombinerClass(SalesCombiner.class);
        job.setReducerClass(SalesReducer.class);

        job.setMapOutputKeyClass(Text.class);
        job.setMapOutputValueClass(DoubleWritable.class);

        job.setOutputKeyClass(Text.class);
        job.setOutputValueClass(Text.class);

        FileInputFormat.addInputPath(job, new Path(args[0]));
        FileOutputFormat.setOutputPath(job, new Path(args[1]));

        System.exit(job.waitForCompletion(true) ? 0 : 1);
    }
}
