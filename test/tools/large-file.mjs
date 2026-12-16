// M8.6: open, read and append to a 100 MiB database with one million rows
// through the table VFS, then verify the exported bytes with sql.js.
import assert from "node:assert/strict";
import {readFile} from "node:fs/promises";
import path from "node:path";
import {fileURLToPath} from "node:url";
import initSqlJs from "sql.js";

import "../../output/init.mjs";

const {zcl_sqlite_database} = await import(
  "../../output/project/zcl_sqlite_database.clas.mjs"
);
const {zcl_sqlite_vfs_table} = await import(
  "../../output/project/zcl_sqlite_vfs_table.clas.mjs"
);

const here = path.dirname(fileURLToPath(import.meta.url));
const limits = JSON.parse(
  await readFile(path.resolve(here, "..", "benchmarks", "m8_6.json"), "utf8"),
);

const blockSize = 4096;
const filename = "large/m8_6.db";
const SQL = await initSqlJs();
const client = abap.context.databaseConnections?.DEFAULT;
assert.ok(client, "transpiler SQLite connection is not available");

const mandt = abap.builtin.sy.get().mandt.get();
const started = performance.now();
let peakRss = process.memoryUsage().rss;
const rssTimer = setInterval(() => {
  peakRss = Math.max(peakRss, process.memoryUsage().rss);
}, 100);
rssTimer.unref();

function sampleRss() {
  peakRss = Math.max(peakRss, process.memoryUsage().rss);
  return peakRss;
}

function rssMiB() {
  return sampleRss() / 1024 / 1024;
}

function sortKey(id) {
  return `key-${String((id * 7919) % limits.sort_rows).padStart(6, "0")}`;
}

function makeDatabase(rows, payloadBytes) {
  const database = new SQL.Database();
  try {
    database.run("PRAGMA page_size = 4096");
    database.run(
      "CREATE TABLE big (" +
      " id INTEGER PRIMARY KEY," +
      " payload TEXT NOT NULL," +
      " n INTEGER NOT NULL," +
      " r REAL NOT NULL)",
    );
    database.run(
      "CREATE TABLE sortable (" +
      " id INTEGER PRIMARY KEY," +
      " sort_key TEXT NOT NULL)",
    );

    const filler = "x".repeat(payloadBytes);
    database.run("BEGIN");
    const insert = database.prepare(
      "INSERT INTO big (id, payload, n, r) VALUES (?, ?, ?, ?)",
    );
    const sortInsert = database.prepare(
      "INSERT INTO sortable (id, sort_key) VALUES (?, ?)",
    );
    try {
      for (let id = 1; id <= rows; id += 1) {
        insert.run([
          id,
          `row-${String(id).padStart(7, "0")}-${filler}`,
          id % 97,
          id / 7,
        ]);
        if (id <= limits.sort_rows) {
          sortInsert.run([id, sortKey(id)]);
        }
      }
    } finally {
      insert.free();
      sortInsert.free();
    }
    database.run("COMMIT");

    const pageSize = database.exec("PRAGMA page_size")[0].values[0][0];
    const pageCount = database.exec("PRAGMA page_count")[0].values[0][0];
    const bytes = Buffer.from(database.export());
    return {bytes, filler, pageCount, pageSize};
  } finally {
    database.close();
  }
}

async function loadFile(bytes) {
  await client.execute([
    `DELETE FROM zsqlite_files WHERE mandt = '${mandt}' AND filename = '${filename}'`,
  ]);
  await client.beginTransaction();
  try {
    let statements = [];
    for (let offset = 0; offset < bytes.length; offset += blockSize) {
      const blockno = offset / blockSize;
      const block = bytes.subarray(
        offset,
        Math.min(offset + blockSize, bytes.length),
      );
      statements.push(
        `INSERT INTO zsqlite_files (mandt, filename, blockno, data) VALUES (` +
        `'${mandt}', '${filename}', ${blockno}, ` +
        `'${block.toString("hex").toUpperCase()}')`,
      );
      if (statements.length === 500 || offset + blockSize >= bytes.length) {
        await client.execute(statements);
        statements = [];
      }
    }
    await client.commit();
  } catch (error) {
    await client.rollback();
    throw error;
  }
}

async function valueOfObject(value) {
  const type = Number((await value.value_type()).get());
  if (type === 0) {
    return null;
  }
  if (type === 1) {
    return Number((await value.as_integer()).get());
  }
  if (type === 2) {
    return (await value.as_real()).get();
  }
  if (type === 3) {
    return (await value.as_text()).get();
  }
  if (type === 4) {
    return (await value.as_blob()).get();
  }
  throw new Error(`unknown SQLite value type ${type}`);
}

async function valueOf(cell) {
  return valueOfObject(cell.value);
}

async function queryRows(database, sql) {
  const result = (await database.query({iv_sql: sql})).value;
  const rows = [];
  for (const row of result.rows.value) {
    const values = [];
    for (const cell of row.value) {
      values.push(await valueOf(cell));
    }
    rows.push(values);
  }
  return rows;
}

async function scalar(database, sql) {
  const rows = await queryRows(database, sql);
  assert.equal(rows.length, 1, `${sql}: expected one result row`);
  assert.equal(rows[0].length, 1, `${sql}: expected one result column`);
  return rows[0][0];
}

async function lookup(database, filler, id) {
  const rows = await queryRows(
    database,
    `SELECT id, payload FROM big WHERE id = ${id}`,
  );
  assert.equal(rows.length, 1, `lookup ${id}: expected one row`);
  assert.equal(rows[0][0], id, `lookup ${id}: wrong id`);
  assert.equal(
    rows[0][1],
    `row-${String(id).padStart(7, "0")}-${filler}`,
    `lookup ${id}: wrong payload`,
  );
}

function blockBytes(value) {
  if (typeof value === "string") {
    assert.match(value, /^[0-9a-f]*$/i, "ZSQLITE_FILES block is not hex text");
    return Buffer.from(value, "hex");
  }
  if (value instanceof Uint8Array) {
    return Buffer.from(value);
  }
  throw new Error(`unexpected ZSQLITE_FILES data type: ${typeof value}`);
}

async function exportFile() {
  const selected = await client.select({
    select:
      `SELECT blockno, data FROM zsqlite_files ` +
      `WHERE mandt = '${mandt}' AND filename = '${filename}' ORDER BY blockno`,
  });
  selected.rows.forEach((row, index) => {
    assert.equal(Number(row.blockno), index, `missing block ${index}`);
  });
  return {
    blocks: selected.rows.length,
    bytes: Buffer.concat(selected.rows.map((row) => blockBytes(row.data))),
  };
}

function sqliteScalar(database, sql) {
  const result = database.exec(sql);
  assert.ok(result.length > 0 && result[0].values.length > 0, `no result for ${sql}`);
  return result[0].values[0][0];
}

function sqliteRows(database, sql) {
  const result = database.exec(sql);
  return result.length === 0 ? [] : result[0].values;
}

let database = null;
let verify = null;
let engineSeconds = 0;
try {
  const generatedAt = performance.now();
  const generated = makeDatabase(limits.rows, limits.payload_bytes);
  const generateSeconds = (performance.now() - generatedAt) / 1000;
  sampleRss();

  assert.equal(generated.pageSize, blockSize, "generated page size is not 4096");
  assert.equal(
    generated.bytes.length,
    generated.pageCount * generated.pageSize,
    "generated file size does not match page_count",
  );
  assert.ok(
    generated.bytes.length >= limits.minimum_bytes,
    `generated database is ${generated.bytes.length} bytes, ` +
      `expected at least ${limits.minimum_bytes}`,
  );

  const generatedBytes = generated.bytes.length;
  const loadAt = performance.now();
  await loadFile(generated.bytes);
  const loadSeconds = (performance.now() - loadAt) / 1000;
  sampleRss();
  generated.bytes = null;

  const vfs = new zcl_sqlite_vfs_table();
  await vfs.constructor_();
  const engineAt = performance.now();
  database = (await zcl_sqlite_database.open({
    iv_name: filename,
    io_vfs: vfs,
    ro_database: 1,
  })).get();

  const pageSize = await scalar(database, "PRAGMA page_size");
  const pageCount = await scalar(database, "PRAGMA page_count");
  assert.equal(pageSize, generated.pageSize, "page_size differs");
  assert.equal(pageCount, generated.pageCount, "page_count differs");

  const lookupIds = [
    1,
    2,
    Math.floor(limits.rows / 2),
    Math.floor(limits.rows / 2) + 1,
    limits.rows - 1,
    limits.rows,
  ];
  for (const id of lookupIds) {
    await lookup(database, generated.filler, id);
  }

  const rangeStart = Math.floor(limits.rows / 2) - 4;
  const range = await queryRows(
    database,
    `SELECT id, payload FROM big WHERE id BETWEEN ${rangeStart} ` +
      `AND ${rangeStart + 9} ORDER BY id`,
  );
  assert.equal(range.length, 10, "range scan returned the wrong row count");
  range.forEach(([id, payload], index) => {
    assert.equal(id, rangeStart + index, "range scan returned the wrong id");
    assert.equal(
      payload,
      `row-${String(id).padStart(7, "0")}-${generated.filler}`,
      "range scan returned the wrong payload",
    );
  });

  const missing = await queryRows(
    database,
    `SELECT id FROM big WHERE id = ${limits.rows + 100}`,
  );
  assert.equal(missing.length, 0, "lookup past the last row found a row");

  const sortAt = performance.now();
  const sortStatement = (
    await database.prepare({
      iv_sql: "SELECT id, sort_key FROM sortable ORDER BY sort_key",
      ro_statement: 1,
    })
  ).get();
  let sortCount = 0;
  let previousKey = null;
  let sawTemp = false;
  try {
    while (
      abap.compare.eq(
        await sortStatement.zif_sqlite_statement$step(),
        abap.builtin.abap_true,
      )
    ) {
      if (sortCount === 0) {
        sawTemp = (await vfs.zif_sqlite_vfs$list()).value
          .map((name) => name.get())
          .some((name) => name.startsWith("#sqlite_sort_"));
      }
      const id = await valueOfObject(
        (
          await sortStatement.zif_sqlite_statement$column_value({iv_index: 1})
        ).get(),
      );
      const key = await valueOfObject(
        (
          await sortStatement.zif_sqlite_statement$column_value({iv_index: 2})
        ).get(),
      );
      assert.equal(key, sortKey(id), "streaming ORDER BY returned the wrong key");
      if (previousKey !== null) {
        assert.ok(
          previousKey < key,
          "streaming ORDER BY returned keys out of order",
        );
      }
      previousKey = key;
      sortCount += 1;
    }
  } finally {
    await sortStatement.zif_sqlite_statement$reset();
  }
  assert.equal(sortCount, limits.sort_rows, "streaming ORDER BY lost rows");
  assert.ok(sawTemp, "large ORDER BY did not spill to temporary files");
  const leftovers = (await vfs.zif_sqlite_vfs$list()).value
    .map((name) => name.get())
    .filter((name) => name.startsWith("#sqlite_sort_"));
  assert.deepEqual(
    leftovers,
    [],
    "streaming ORDER BY left temporary files behind",
  );
  const sortSeconds = (performance.now() - sortAt) / 1000;

  const appendId = limits.rows + 1;
  await database.begin();
  await database.execute({
    iv_sql:
      `INSERT INTO big (id, payload, n, r) VALUES (` +
      `${appendId}, 'row-${appendId}-${generated.filler}', 1, 1.5)`,
  });
  await database.commit();
  assert.equal(Number((await database.changes()).get()), 1, "append changed the wrong row count");
  await lookup(database, generated.filler, appendId);

  await database.close();
  database = null;
  engineSeconds = (performance.now() - engineAt) / 1000;
  sampleRss();

  const exportAt = performance.now();
  const exported = await exportFile();
  sampleRss();
  assert.equal(
    exported.bytes.length % blockSize,
    0,
    "exported file size is not a multiple of the block size",
  );
  assert.ok(
    exported.bytes.length >= generatedBytes,
    "exported file shrank",
  );

  verify = new SQL.Database(new Uint8Array(exported.bytes));
  sampleRss();
  const exportSeconds = (performance.now() - exportAt) / 1000;

  assert.equal(
    sqliteScalar(verify, "PRAGMA integrity_check"),
    "ok",
    "sql.js integrity_check failed",
  );
  assert.deepEqual(
    sqliteRows(
      verify,
      `SELECT count(*), min(id), max(id) FROM big`,
    )[0],
    [appendId, 1, appendId],
    "sql.js row count or id range differs",
  );
  assert.equal(
    sqliteScalar(
      verify,
      `SELECT payload FROM big WHERE id = ${appendId}`,
    ),
    `row-${appendId}-${generated.filler}`,
    "sql.js appended payload differs",
  );

  const verifiedSort = sqliteRows(
    verify,
    "SELECT id, sort_key FROM sortable ORDER BY sort_key",
  );
  assert.equal(verifiedSort.length, limits.sort_rows, "sql.js lost sorted rows");
  let verifiedPrevious = null;
  for (const [id, key] of verifiedSort) {
    assert.equal(key, sortKey(id), "sql.js sorted table has the wrong key");
    if (verifiedPrevious !== null) {
      assert.ok(verifiedPrevious < key, "sql.js sorted table is out of order");
    }
    verifiedPrevious = key;
  }

  const totalSeconds = (performance.now() - started) / 1000;
  sampleRss();
  const rss = rssMiB();
  console.log(
    `large-file: ${limits.rows.toLocaleString("en-US")} rows, ` +
      `${(exported.bytes.length / 1024 / 1024).toFixed(1)} MiB, ` +
      `${exported.blocks} blocks`,
  );
  console.log(
    `large-file: generate ${generateSeconds.toFixed(2)} s, ` +
      `load ${loadSeconds.toFixed(2)} s, ` +
      `engine ${engineSeconds.toFixed(2)} s ` +
      `(sort ${sortSeconds.toFixed(2)} s), ` +
      `export/verify ${exportSeconds.toFixed(2)} s`,
  );
  console.log(
    `large-file: total ${totalSeconds.toFixed(2)} s ` +
      `(limit ${limits.maximum_total_seconds} s), ` +
      `engine ${engineSeconds.toFixed(2)} s ` +
      `(limit ${limits.maximum_engine_seconds} s), ` +
      `peak RSS ${rss.toFixed(0)} MiB ` +
      `(limit ${(limits.maximum_rss_bytes / 1024 / 1024).toFixed(0)} MiB)`,
  );

  assert.ok(
    totalSeconds <= limits.maximum_total_seconds,
    `total time ${totalSeconds.toFixed(2)} s exceeds ${limits.maximum_total_seconds} s`,
  );
  assert.ok(
    engineSeconds <= limits.maximum_engine_seconds,
    `engine time ${engineSeconds.toFixed(2)} s exceeds ${limits.maximum_engine_seconds} s`,
  );
  assert.ok(
    peakRss <= limits.maximum_rss_bytes,
    `peak RSS ${peakRss} bytes exceeds ${limits.maximum_rss_bytes} bytes`,
  );
  console.log("large-file: ok");
} finally {
  clearInterval(rssTimer);
  if (verify !== null) {
    verify.close();
  }
  if (database !== null) {
    await database.close();
  }
  await client.execute([
    `DELETE FROM zsqlite_files WHERE mandt = '${mandt}' AND filename = '${filename}'`,
  ]);
}
