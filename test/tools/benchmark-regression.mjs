// M8.5: run the engine workload a few times and compare median throughput
// against conservative floors. CI runners are shared, so the floors are a
// fraction of the reference numbers in test/benchmarks/m8_5.json.
import assert from "node:assert/strict";
import {readFile} from "node:fs/promises";
import path from "node:path";
import {fileURLToPath} from "node:url";

import "../../output/init.mjs";

const {zcl_sqlite_benchmark} = await import("../../output/project/zcl_sqlite_benchmark.clas.mjs");

const here = path.dirname(fileURLToPath(import.meta.url));
const baseline = JSON.parse(
  await readFile(path.resolve(here, "..", "benchmarks", "m8_5.json"), "utf8"),
);

const runs = Number(process.env.BENCHMARK_RUNS ?? baseline.runs);
assert.ok(Number.isInteger(runs) && runs > 0, "BENCHMARK_RUNS must be a positive integer");
assert.ok(baseline.minimum_ratio > 0, "minimum_ratio must be positive");

async function measure() {
  const result = await zcl_sqlite_benchmark.run_engine();
  const fields = result.get();
  const value = (name) => Number(fields[name].get());
  return {
    insert: {rows: value("row_count"), us: value("insert_us")},
    lookup: {rows: value("lookup_count"), us: value("lookup_us")},
    scan: {rows: value("scan_rows"), us: value("scan_us")},
  };
}

function median(values) {
  const sorted = [...values].sort((left, right) => left - right);
  const middle = Math.floor(sorted.length / 2);
  return sorted.length % 2 === 0
    ? (sorted[middle - 1] + sorted[middle]) / 2
    : sorted[middle];
}

const samples = [];
for (let run = 0; run < runs; run += 1) {
  samples.push(await measure());
}

for (const sample of samples) {
  for (const [operation, measurement] of Object.entries(sample)) {
    assert.ok(measurement.rows > 0, `${operation} reported no rows`);
    assert.ok(measurement.us > 0, `${operation} reported no time`);
  }
  assert.equal(sample.insert.rows, samples[0].insert.rows, "insert row count changed");
  assert.equal(sample.lookup.rows, samples[0].lookup.rows, "lookup row count changed");
  assert.equal(sample.scan.rows, samples[0].scan.rows, "scan row count changed");
}

const perSecond = (sample, operation) =>
  sample[operation].rows / (sample[operation].us / 1000000);

const operations = ["insert", "lookup", "scan"];
const actual = {};
for (const operation of operations) {
  actual[operation] = median(samples.map((sample) => perSecond(sample, operation)));
}

const floors = {
  insert: baseline.reference.insert_rows_per_sec * baseline.minimum_ratio,
  lookup: baseline.reference.lookup_rows_per_sec * baseline.minimum_ratio,
  scan: baseline.reference.scan_rows_per_sec * baseline.minimum_ratio,
};

console.log(`Node ${process.version} on ${process.platform} ${process.arch}`);
console.log(`benchmark-regression: ${runs} run(s), median rows/sec`);
console.log("operation      rows   median ms   rows/sec       floor   headroom");
for (const operation of operations) {
  const rows = samples[0][operation].rows;
  const milliseconds = (rows / actual[operation]) * 1000;
  console.log(
    operation.padEnd(10),
    String(rows).padStart(7),
    milliseconds.toFixed(2).padStart(11),
    actual[operation].toFixed(2).padStart(11),
    floors[operation].toFixed(2).padStart(11),
    `${(actual[operation] / floors[operation]).toFixed(1)}x`.padStart(10),
  );
}

let failed = false;
for (const operation of operations) {
  if (actual[operation] < floors[operation]) {
    console.error(
      `benchmark-regression: ${operation} throughput ${actual[operation].toFixed(2)} rows/sec` +
        ` is below the ${floors[operation].toFixed(2)} rows/sec floor`,
    );
    failed = true;
  }
}

if (failed) {
  process.exitCode = 1;
} else {
  console.log("benchmark-regression: ok");
}
