// Compatibility gate: run transpiled ABAP scenarios, export the bytes their
// writes left in ZSQLITE_FILES, and verify the resulting databases with sql.js.
import assert from "node:assert/strict";
import {mkdtemp, readFile, rm, writeFile} from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import {fileURLToPath} from "node:url";
import initSqlJs from "sql.js";

import "../../output/init.mjs";

const here = path.dirname(fileURLToPath(import.meta.url));
const fixturesDir = path.resolve(here, "..", "fixtures");

const {zcl_sqlite_scenario} = await import("../../output/project/zcl_sqlite_scenario.clas.mjs");

function quoteIdentifier(name) {
  return `"${String(name).replaceAll("\"", "\"\"")}"`;
}

function scalar(db, sql) {
  const result = db.exec(sql);
  assert.ok(result.length > 0 && result[0].values.length > 0, `no result for ${sql}`);
  return result[0].values[0][0];
}

function rows(db, sql) {
  const result = db.exec(sql);
  return result.length === 0 ? [] : result[0].values;
}

function tableNames(db) {
  return rows(
    db,
    "SELECT name FROM sqlite_schema WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name",
  ).map(([name]) => name);
}

function snapshot(db) {
  return {
    pageSize: scalar(db, "PRAGMA page_size"),
    pageCount: scalar(db, "PRAGMA page_count"),
    freelistCount: scalar(db, "PRAGMA freelist_count"),
    schemaVersion: scalar(db, "PRAGMA schema_version"),
    userVersion: scalar(db, "PRAGMA user_version"),
    applicationId: scalar(db, "PRAGMA application_id"),
    encoding: scalar(db, "PRAGMA encoding"),
    schema: rows(db, "SELECT type, name, tbl_name, rootpage, sql FROM sqlite_schema ORDER BY rowid"),
    tables: tableNames(db).map((name) => ({
      name,
      rows: rows(db, `SELECT * FROM ${quoteIdentifier(name)}`),
    })),
  };
}

function typedRows(db, tableName, columns) {
  const expressions = [
    "rowid",
    ...columns.flatMap((column) => [
      `typeof(${quoteIdentifier(column)})`,
      `quote(${quoteIdentifier(column)})`,
    ]),
  ];
  return rows(
    db,
    `SELECT ${expressions.join(", ")} FROM ${quoteIdentifier(tableName)} ORDER BY rowid`,
  );
}

function typedRowsWithoutRowid(db, tableName, columns) {
  const expressions = columns.flatMap((column) => [
    `typeof(${quoteIdentifier(column)})`,
    `quote(${quoteIdentifier(column)})`,
  ]);
  const order = columns.map((column) => quoteIdentifier(column)).join(", ");
  return rows(
    db,
    `SELECT ${expressions.join(", ")} FROM ${quoteIdentifier(tableName)} ORDER BY ${order}`,
  );
}

const randomRounds = 12;
const randomRoundOperations = 1000;
const randomCheckpointRound = 2;
const randomInsertCount = 20;
const randomUpdateCount = 490;
const randomDeleteCount = 490;
const randomSeed = 12345;

function randomBelow(state, limit) {
  state.seed = (state.seed * 48271) % 2147483647;
  return state.seed % limit;
}

function randomWorkload() {
  const state = {seed: randomSeed};
  const largeBody = "A".repeat(12000);
  const mediumBody = "B".repeat(6000);
  const largeBlob = "DEADBEEF".repeat(512);
  const schema = [
    "CREATE TABLE items (id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE, qty INTEGER, tag TEXT)",
    "CREATE INDEX idx_qty ON items (qty)",
    "CREATE INDEX idx_tag ON items (tag)",
    "CREATE INDEX idx_qty_tag ON items (qty, tag)",
    "CREATE TABLE payloads (id INTEGER PRIMARY KEY, item_id INTEGER, body TEXT, bin BLOB)",
    `INSERT INTO payloads (id, item_id, body, bin) VALUES ` +
      `(1, 1, '${largeBody}', x'${largeBlob}'), ` +
      `(2, 2, '${mediumBody}', NULL), ` +
      `(3, 3, '${largeBody}', x'${largeBlob}'), ` +
      `(4, 4, '${mediumBody}', NULL)`,
  ];
  const rounds = [];
  let insertSeq = 0;

  for (let round = 1; round <= randomRounds; round += 1) {
    const statements = [];

    const values = [];
    for (let row = 1; row <= randomInsertCount; row += 1) {
      insertSeq += 1;
      const id = 1 + ((insertSeq * 7919) % 6000);
      const qty = randomBelow(state, 1000);
      const tag = randomBelow(state, 100);

      values.push(`(${id}, 'name-${id}', ${qty}, 'tag-${tag}')`);
    }
    statements.push(`INSERT INTO items (id, name, qty, tag) VALUES ${values.join(", ")}`);

    const updateIds = [];
    for (let row = 1; row <= randomUpdateCount; row += 1) {
      updateIds.push(1 + randomBelow(state, 6000));
    }
    const delta = randomBelow(state, 1000) + 1;
    const tag = randomBelow(state, 100);
    statements.push(
      `UPDATE items SET qty = qty + ${delta}, tag = 'tag-${tag}', ` +
        `name = 'name-' || id || '-u${round}' WHERE id IN (${updateIds.join(", ")})`,
    );

    const deleteIds = [];
    for (let row = 1; row <= randomDeleteCount; row += 1) {
      deleteIds.push(1 + randomBelow(state, 6000));
    }
    statements.push(`DELETE FROM items WHERE id IN (${deleteIds.join(", ")})`);

    const payloadId = ((round - 1) % 4) + 1;
    const payloadBody = round % 2 === 0 ? largeBody : mediumBody;
    statements.push(
      `UPDATE payloads SET body = '${payloadBody}', bin = x'${largeBlob}' WHERE id = ${payloadId}`,
    );

    rounds.push(statements);
  }

  return {schema, rounds};
}

function assertRandomState(actual, expected, label) {
  const actualIds = rows(actual, "SELECT id FROM items ORDER BY id").map((row) => row[0]);
  const expectedIds = rows(expected, "SELECT id FROM items ORDER BY id").map((row) => row[0]);
  const actualSet = new Set(actualIds);
  const expectedSet = new Set(expectedIds);
  const missing = expectedIds.filter((id) => !actualSet.has(id));
  const extra = actualIds.filter((id) => !expectedSet.has(id));
  if (missing.length !== 0 || extra.length !== 0) {
    console.error(`${label}: ids actual=${actualIds.length} expected=${expectedIds.length}`);
    console.error(`${label}: missing=${JSON.stringify(missing.slice(0, 30))}`);
    console.error(`${label}: extra=${JSON.stringify(extra.slice(0, 30))}`);
  }
  assert.equal(scalar(actual, "PRAGMA integrity_check"), "ok", `${label}: integrity_check failed`);
  assert.deepEqual(
    rows(actual, "SELECT type, name, tbl_name, sql FROM sqlite_schema ORDER BY type, name"),
    rows(expected, "SELECT type, name, tbl_name, sql FROM sqlite_schema ORDER BY type, name"),
    `${label}: sqlite_schema differs`,
  );
  assert.deepEqual(
    rows(actual, "PRAGMA index_list(items)"),
    rows(expected, "PRAGMA index_list(items)"),
    `${label}: index list differs`,
  );
  assert.deepEqual(
    typedRows(actual, "items", ["id", "name", "qty", "tag"]),
    typedRows(expected, "items", ["id", "name", "qty", "tag"]),
    `${label}: item rows differ`,
  );
  assert.deepEqual(
    typedRows(actual, "payloads", ["id", "item_id", "body", "bin"]),
    typedRows(expected, "payloads", ["id", "item_id", "body", "bin"]),
    `${label}: payload rows differ`,
  );

  const indexQueries = [
    "SELECT id, qty, tag FROM items INDEXED BY idx_qty WHERE qty BETWEEN 100 AND 110 ORDER BY qty, id",
    "SELECT id, tag FROM items INDEXED BY idx_tag WHERE tag = 'tag-42' ORDER BY id",
    "SELECT id, qty, tag FROM items INDEXED BY idx_qty_tag WHERE qty BETWEEN 500 AND 510 ORDER BY qty, tag, id",
    "SELECT id, name FROM items INDEXED BY sqlite_autoindex_items_1 WHERE name >= 'name-1000' AND name < 'name-1001' ORDER BY name",
  ];
  for (const sql of indexQueries) {
    assert.deepEqual(rows(actual, sql), rows(expected, sql), `${label}: index query differs: ${sql}`);
  }
}

async function verifyRandomWorkload(SQL, tempDir) {
  // Earlier scenarios leave thousands of blocks in ZSQLITE_FILES. The random
  // workload is independent and would be dominated by writes to that shared
  // table, so start it from a clean store.
  console.error("random clear start", Date.now());
  await clearFiles();
  console.error("random clear done", Date.now());
  console.error("random scenario start", Date.now());
  const fileName = (await zcl_sqlite_scenario.random_workload({rv_name: 1})).get();
  console.error("random scenario done", Date.now());
  const exported = await openExported(SQL, tempDir, fileName, "random.db");
  const reference = new SQL.Database();
  const workload = randomWorkload();

  try {
    for (const sql of workload.schema) {
      reference.run(sql);
    }

    for (let roundIndex = 0; roundIndex < workload.rounds.length; roundIndex += 1) {
      for (const sql of workload.rounds[roundIndex]) {
        reference.run(sql);
      }

      const round = roundIndex + 1;
      if (round % randomCheckpointRound !== 0) {
        continue;
      }

      const operation = round * randomRoundOperations;
      const checkpointName = `compat/random-${operation}.db`;
      const checkpoint = await openExported(
        SQL,
        tempDir,
        checkpointName,
        `random-${operation}.db`,
      );
      try {
        assertRandomState(checkpoint.db, reference, `checkpoint ${operation}`);
      } finally {
        checkpoint.db.close();
      }
    }

    assertRandomState(exported.db, reference, "final workload");
  } finally {
    exported.db.close();
    reference.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, ` +
      `${randomRounds * randomRoundOperations} random operations)`,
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

const client = abap.context.databaseConnections?.DEFAULT;
assert.ok(client, "transpiler SQLite connection is not available");
const mandt = abap.builtin.sy.get().mandt.get();

async function clearFiles() {
  await client.execute([`DELETE FROM zsqlite_files WHERE mandt = '${mandt}'`]);
}

async function exportDatabase(fileName) {
  const selected = await client.select({
    select: `SELECT blockno, filename, data FROM zsqlite_files WHERE mandt = '${mandt}' ORDER BY filename, blockno`,
  });
  const blocks = selected.rows.filter((row) => String(row.filename).trimEnd() === fileName);
  assert.ok(blocks.length > 0, `no ZSQLITE_FILES blocks for ${fileName}`);
  blocks.forEach((row, index) => {
    assert.equal(Number(row.blockno), index, `missing block ${index} for ${fileName}`);
  });

  return {
    blocks: blocks.length,
    bytes: Buffer.concat(blocks.map((row) => blockBytes(row.data))),
  };
}

async function openExported(SQL, tempDir, fileName, localName) {
  const exported = await exportDatabase(fileName);
  const databasePath = path.join(tempDir, localName);
  await writeFile(databasePath, exported.bytes);
  const db = new SQL.Database(new Uint8Array(await readFile(databasePath)));
  return {...exported, db};
}

async function verifyCreateTable(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.create_table({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "create-table.db");

  try {
    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.equal(scalar(exported.db, "PRAGMA schema_version"), 3, "schema cookie mismatch");
    assert.equal(scalar(exported.db, "PRAGMA page_count"), 3, "page_count mismatch");
    assert.equal(scalar(exported.db, "PRAGMA freelist_count"), 0, "freelist_count mismatch");
    assert.deepEqual(
      rows(exported.db, "SELECT type, name, tbl_name, rootpage, sql FROM sqlite_schema ORDER BY rowid"),
      [
        [
          "table",
          "created",
          "created",
          2,
          "CREATE TABLE created (id INTEGER PRIMARY KEY, name TEXT NOT NULL, price REAL)",
        ],
        ["table", "notes", "notes", 3, "CREATE TABLE notes (body TEXT)"],
      ],
      "sqlite_schema rows differ",
    );
    assert.deepEqual(
      rows(exported.db, "PRAGMA table_info(created)"),
      [
        [0, "id", "INTEGER", 0, null, 1],
        [1, "name", "TEXT", 1, null, 0],
        [2, "price", "REAL", 0, null, 0],
      ],
      "created table columns differ",
    );
    assert.equal(scalar(exported.db, "SELECT COUNT(*) FROM created"), 0, "created table is not empty");
  } finally {
    exported.db.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, 2 tables created)`,
  );
}

async function verifyEmpty(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.create_empty({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "empty.db");
  const reference = new SQL.Database(await readFile(path.join(fixturesDir, "empty.db")));

  try {
    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.deepEqual(snapshot(exported.db), snapshot(reference), "created database contents differ");
  } finally {
    exported.db.close();
    reference.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks)`,
  );
}

async function verifyPragmas(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.pragmas({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "pragmas.db");

  try {
    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.equal(scalar(exported.db, "PRAGMA page_size"), 1024, "page_size differs");
    assert.equal(scalar(exported.db, "PRAGMA user_version"), 321, "user_version differs");
    assert.equal(scalar(exported.db, "PRAGMA application_id"), 654, "application_id differs");
    assert.equal(scalar(exported.db, "PRAGMA freelist_count"), 0, "freelist_count differs");
    assert.deepEqual(
      rows(exported.db, "SELECT id, name FROM items ORDER BY id"),
      [[1, "one"], [2, "two"]],
      "rows differ",
    );
  } finally {
    exported.db.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, pragmas)`,
  );
}

async function verifyInsert(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.insert_rows({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "insert.db");

  try {
    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.equal(scalar(exported.db, "PRAGMA page_count"), 2, "insert should not grow the file");
    assert.equal(scalar(exported.db, "PRAGMA freelist_count"), 0, "freelist_count mismatch");
    assert.deepEqual(
      rows(exported.db, "SELECT id, name, price FROM items ORDER BY id"),
      [
        [0, "zero", 0],
        [1, "alpha", 1.5],
        [2, "beta", 2.25],
        [3, "gamma", null],
        [4, "delta", 4.5],
        [5, "epsilon", null],
        [7, "x".repeat(2000), 7.5],
        [10, "ten", -1.25],
      ],
      "inserted rows differ",
    );
  } finally {
    exported.db.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, 5 rows inserted)`,
  );
}

async function verifyInsertStatements(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.insert_statements({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "insert-statements.db");
  const reference = new SQL.Database();
  const statements = [
    "CREATE TABLE items (id INTEGER PRIMARY KEY, name TEXT NOT NULL DEFAULT 'anon', qty INTEGER DEFAULT 7, price REAL, note TEXT, bin BLOB)",
    "INSERT INTO items (name, qty, price) VALUES ('alpha', 2, 3.5)",
    "INSERT INTO items (id, name, price) VALUES (10, 'beta', 4)",
    "INSERT INTO items DEFAULT VALUES",
    "INSERT INTO items VALUES (NULL, 'gamma', '8', '2.5', 'x', x'0102'), (100, 'delta', 9, 0, NULL, NULL)",
    "CREATE TABLE source (id INTEGER PRIMARY KEY, label TEXT, amount NUMERIC)",
    "CREATE TABLE dest (id INTEGER PRIMARY KEY, label TEXT NOT NULL, amount REAL DEFAULT 1.0, status TEXT DEFAULT 'new')",
    "INSERT INTO source VALUES (1, 'one', 10), (2, 'two', 2.5), (3, 'three', '4')",
    "INSERT INTO dest (label, amount) SELECT label, amount FROM source ORDER BY id",
    "INSERT INTO dest (label) SELECT 'four'",
    "INSERT INTO dest SELECT 100, 'five', 5.5, 'old'",
    "INSERT INTO dest (label, amount, status) SELECT label, amount, status FROM dest WHERE id = 100",
    "INSERT INTO dest (label) VALUES ('six')",
  ];

  try {
    for (const sql of statements) {
      reference.run(sql);
    }

    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.deepEqual(
      rows(exported.db, "SELECT type, name, tbl_name, rootpage, sql FROM sqlite_schema ORDER BY rowid"),
      rows(reference, "SELECT type, name, tbl_name, rootpage, sql FROM sqlite_schema ORDER BY rowid"),
      "sqlite_schema rows differ",
    );
    assert.equal(scalar(exported.db, "SELECT COUNT(*) FROM items"), 5, "items row count mismatch");
    assert.equal(scalar(exported.db, "SELECT COUNT(*) FROM source"), 3, "source row count mismatch");
    assert.equal(scalar(exported.db, "SELECT COUNT(*) FROM dest"), 7, "dest row count mismatch");
    assert.deepEqual(
      typedRows(exported.db, "items", ["id", "name", "qty", "price", "note", "bin"]),
      typedRows(reference, "items", ["id", "name", "qty", "price", "note", "bin"]),
      "items typed rows differ",
    );
    assert.deepEqual(
      typedRows(exported.db, "source", ["id", "label", "amount"]),
      typedRows(reference, "source", ["id", "label", "amount"]),
      "source typed rows differ",
    );
    assert.deepEqual(
      typedRows(exported.db, "dest", ["id", "label", "amount", "status"]),
      typedRows(reference, "dest", ["id", "label", "amount", "status"]),
      "dest typed rows differ",
    );
  } finally {
    exported.db.close();
    reference.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, typed DML rows)`,
  );
}

async function verifyColumnConstraints(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.column_constraints({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "constraints.db");
  const reference = new SQL.Database();
  const statements = [
    "CREATE TABLE constrained (id INTEGER PRIMARY KEY, code TEXT NOT NULL COLLATE NOCASE, rcode TEXT COLLATE RTRIM, qty INTEGER DEFAULT (1 + 2) CHECK (qty > 0), label TEXT DEFAULT (lower('MiXeD')), amount INTEGER, CONSTRAINT amount_ok CHECK (amount >= 0))",
    "INSERT INTO constrained (id, code, rcode, qty, label, amount) VALUES (1, 'alpha', 'x ', 1, 'one', 10)",
    "INSERT INTO constrained (id, code, rcode, qty, label, amount) VALUES (2, 'Beta', 'y  ', 2, 'two', 0)",
    "INSERT INTO constrained (id, code, rcode, amount) VALUES (3, 'ALPHA', 'z', 5)",
    "INSERT INTO constrained (id, code, rcode, qty, label, amount) VALUES (4, 'aLpHa', NULL, 4, 'last', 7)",
    "UPDATE constrained SET amount = amount + 1 WHERE id = 2",
  ];
  const columns = ["id", "code", "rcode", "qty", "label", "amount"];

  try {
    for (const sql of statements) {
      reference.run(sql);
    }

    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.deepEqual(
      rows(exported.db, "SELECT type, name, tbl_name, rootpage, sql FROM sqlite_schema ORDER BY rowid"),
      rows(reference, "SELECT type, name, tbl_name, rootpage, sql FROM sqlite_schema ORDER BY rowid"),
      "sqlite_schema rows differ",
    );
    assert.equal(scalar(exported.db, "SELECT COUNT(*) FROM constrained"), 4, "row count mismatch");
    assert.deepEqual(
      typedRows(exported.db, "constrained", columns),
      typedRows(reference, "constrained", columns),
      "constrained typed rows differ",
    );
  } finally {
    exported.db.close();
    reference.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, column constraints)`,
  );
}

async function verifyForeignKeys(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.foreign_keys({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "foreign-keys.db");
  const reference = new SQL.Database();
  const statements = [
    "PRAGMA foreign_keys = ON",
    "CREATE TABLE parent (id INTEGER PRIMARY KEY, code TEXT UNIQUE)",
    "CREATE TABLE cascade_child (id INTEGER PRIMARY KEY, pid INTEGER REFERENCES parent(id) ON DELETE CASCADE ON UPDATE CASCADE)",
    "CREATE TABLE null_child (id INTEGER PRIMARY KEY, code TEXT REFERENCES parent(code) ON DELETE SET NULL ON UPDATE CASCADE)",
    "INSERT INTO parent VALUES (1, 'a'), (2, 'b'), (3, 'c')",
    "INSERT INTO cascade_child VALUES (1, 1), (2, 2)",
    "INSERT INTO null_child VALUES (1, 'a'), (2, 'b')",
    "UPDATE parent SET id = 10, code = 'aa' WHERE id = 1",
    "DELETE FROM parent WHERE id = 2",
    "CREATE TABLE default_parent (id INTEGER PRIMARY KEY)",
    "CREATE TABLE default_child (id INTEGER PRIMARY KEY, pid INTEGER DEFAULT 1 REFERENCES default_parent(id) ON DELETE SET DEFAULT ON UPDATE SET DEFAULT)",
    "INSERT INTO default_parent VALUES (1), (2)",
    "INSERT INTO default_child VALUES (1, 1), (2, 2)",
    "UPDATE default_parent SET id = 3 WHERE id = 2",
    "DELETE FROM default_parent WHERE id = 3",
    "CREATE TABLE composite_parent (a INTEGER, b INTEGER, PRIMARY KEY (a, b))",
    "CREATE TABLE composite_child (id INTEGER PRIMARY KEY, a INTEGER, b INTEGER, FOREIGN KEY (a, b) REFERENCES composite_parent(a, b) ON DELETE CASCADE)",
    "INSERT INTO composite_parent VALUES (1, 2), (3, 4)",
    "INSERT INTO composite_child VALUES (1, 1, 2), (2, 3, 4), (3, 3, NULL)",
    "DELETE FROM composite_parent WHERE a = 1",
    "CREATE TABLE self_ref (id INTEGER PRIMARY KEY, pid INTEGER REFERENCES self_ref(id))",
    "INSERT INTO self_ref VALUES (2, 1), (1, 1)",
    "CREATE TABLE no_key (id INTEGER, code TEXT)",
    "CREATE TABLE bad_ref (id INTEGER PRIMARY KEY, pid INTEGER REFERENCES no_key(id))",
  ];
  const failures = [
    "INSERT INTO cascade_child VALUES (3, 99)",
    "INSERT INTO null_child VALUES (3, 'zz')",
    "INSERT INTO self_ref VALUES (3, 99)",
    "INSERT INTO bad_ref VALUES (1, 1)",
  ];
  const tables = {
    parent: ["id", "code"],
    cascade_child: ["id", "pid"],
    null_child: ["id", "code"],
    default_parent: ["id"],
    default_child: ["id", "pid"],
    composite_parent: ["a", "b"],
    composite_child: ["id", "a", "b"],
    self_ref: ["id", "pid"],
    no_key: ["id", "code"],
    bad_ref: ["id", "pid"],
  };

  try {
    for (const sql of statements) {
      reference.run(sql);
    }
    for (const sql of failures) {
      assert.throws(
        () => reference.run(sql),
        /(FOREIGN KEY constraint failed|foreign key mismatch)/,
        `reference should reject: ${sql}`,
      );
    }

    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.deepEqual(
      rows(exported.db, "SELECT type, name, tbl_name, rootpage, sql FROM sqlite_schema ORDER BY rowid"),
      rows(reference, "SELECT type, name, tbl_name, rootpage, sql FROM sqlite_schema ORDER BY rowid"),
      "sqlite_schema rows differ",
    );
    for (const [table, columns] of Object.entries(tables)) {
      assert.deepEqual(
        typedRows(exported.db, table, columns),
        typedRows(reference, table, columns),
        `${table} typed rows differ`,
      );
    }
  } finally {
    exported.db.close();
    reference.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, foreign keys)`,
  );
}

async function verifyUniqueKeys(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.unique_keys({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "unique.db");
  const reference = new SQL.Database();
  const statements = [
    [
      "CREATE TABLE unique_basic (id INTEGER PRIMARY KEY, code TEXT NOT NULL UNIQUE, part_a TEXT, part_b TEXT, UNIQUE (part_a, part_b))",
      false,
    ],
    [
      "INSERT INTO unique_basic VALUES (1, 'alpha', 'x', 'y'), (2, 'Beta', 'x', 'z'), (3, 'gamma', NULL, 'y'), (4, 'delta', NULL, 'y')",
      false,
    ],
    ["INSERT INTO unique_basic VALUES (5, 'alpha', 'n', 'm')", true],
    ["INSERT INTO unique_basic VALUES (6, 'epsilon', 'x', 'y')", true],
    ["INSERT INTO unique_basic VALUES (7, 'zeta', 'n', 'm')", false],
    [
      "CREATE TABLE unique_nocase (id INTEGER PRIMARY KEY, code TEXT COLLATE NOCASE UNIQUE, tag TEXT COLLATE RTRIM, UNIQUE (tag, code))",
      false,
    ],
    [
      "INSERT INTO unique_nocase VALUES (1, 'Alpha', 'x '), (2, 'Beta', 'y'), (3, 'Gamma', NULL), (4, 'Delta', NULL)",
      false,
    ],
    ["INSERT INTO unique_nocase VALUES (5, 'alpha', 'z')", true],
    ["UPDATE unique_nocase SET code = 'ALPHA' WHERE id = 3", true],
    ["UPDATE unique_basic SET code = 'eta' WHERE id = 1", false],
    ["UPDATE unique_nocase SET tag = 'z' WHERE id = 3", false],
  ];

  function indexShape(db, table) {
    return rows(db, `PRAGMA index_list(${quoteIdentifier(table)})`)
      .map(([, name, unique, origin, partial]) => [name, unique, origin, partial])
      .sort((left, right) => String(left[0]).localeCompare(String(right[0])));
  }

  function indexColumns(db, name) {
    return rows(db, `PRAGMA index_info(${quoteIdentifier(name)})`).map(([, , column]) => column);
  }

  try {
    for (const [sql, shouldFail] of statements) {
      let failed = false;
      try {
        reference.run(sql);
      } catch (error) {
        failed = true;
        if (shouldFail === false) {
          throw error;
        }
        assert.match(String(error.message), /UNIQUE constraint failed/, `unexpected error: ${sql}`);
      }
      assert.equal(failed, shouldFail, `statement failure mismatch: ${sql}`);
    }

    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.deepEqual(
      rows(exported.db, "SELECT type, name, tbl_name, sql FROM sqlite_schema ORDER BY type, name"),
      rows(reference, "SELECT type, name, tbl_name, sql FROM sqlite_schema ORDER BY type, name"),
      "sqlite_schema rows differ",
    );

    for (const table of ["unique_basic", "unique_nocase"]) {
      assert.deepEqual(indexShape(exported.db, table), indexShape(reference, table), `index list differs for ${table}`);
      assert.deepEqual(
        typedRows(exported.db, table, table === "unique_basic"
          ? ["id", "code", "part_a", "part_b"]
          : ["id", "code", "tag"]),
        typedRows(reference, table, table === "unique_basic"
          ? ["id", "code", "part_a", "part_b"]
          : ["id", "code", "tag"]),
        `rows differ for ${table}`,
      );
    }

    for (const name of [
      "sqlite_autoindex_unique_basic_1",
      "sqlite_autoindex_unique_basic_2",
      "sqlite_autoindex_unique_nocase_1",
      "sqlite_autoindex_unique_nocase_2",
    ]) {
      assert.deepEqual(
        indexColumns(exported.db, name),
        indexColumns(reference, name),
        `index columns differ for ${name}`,
      );
    }

    const queries = [
      "SELECT id, code FROM unique_basic WHERE code = 'zeta' ORDER BY id",
      "SELECT id FROM unique_basic WHERE part_a = 'x' AND part_b = 'z' ORDER BY id",
      "SELECT id, code FROM unique_nocase WHERE code = 'alpha' ORDER BY id",
      "SELECT id, code, tag FROM unique_nocase ORDER BY id",
    ];
    for (const sql of queries) {
      assert.deepEqual(rows(exported.db, sql), rows(reference, sql), `unique query differs: ${sql}`);
    }
  } finally {
    exported.db.close();
    reference.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, unique keys)`,
  );
}

async function verifyAutoincrement(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.autoincrement_rows({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "autoincrement.db");
  const reference = new SQL.Database();
  const statements = [
    "CREATE TABLE auto_basic (id INTEGER PRIMARY KEY AUTOINCREMENT, v TEXT UNIQUE)",
    "INSERT INTO auto_basic (v) VALUES ('a')",
    "INSERT INTO auto_basic (v) VALUES ('b')",
    "DELETE FROM auto_basic WHERE id = 2",
    "INSERT INTO auto_basic (v) VALUES ('c')",
    "INSERT INTO auto_basic (id, v) VALUES (10, 'd')",
    "INSERT INTO auto_basic (id, v) VALUES (5, 'e')",
    "INSERT OR IGNORE INTO auto_basic (id, v) VALUES (20, 'c')",
    "INSERT INTO auto_basic (v) VALUES ('c') ON CONFLICT (v) DO NOTHING",
    "INSERT INTO auto_basic (v) VALUES ('g')",
    "CREATE TABLE auto_second (id INTEGER PRIMARY KEY AUTOINCREMENT, v TEXT)",
    "INSERT INTO auto_second (v) VALUES ('a')",
    "DROP TABLE auto_basic",
    "INSERT INTO auto_second (v) VALUES ('b')",
  ];

  try {
    for (const sql of statements) {
      reference.run(sql);
    }

    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.deepEqual(
      rows(exported.db, "SELECT type, name, tbl_name, sql FROM sqlite_schema ORDER BY type, name"),
      rows(reference, "SELECT type, name, tbl_name, sql FROM sqlite_schema ORDER BY type, name"),
      "sqlite_schema rows differ",
    );
    assert.deepEqual(
      typedRows(exported.db, "auto_second", ["id", "v"]),
      typedRows(reference, "auto_second", ["id", "v"]),
      "autoincrement rows differ",
    );
    assert.deepEqual(
      typedRows(exported.db, "sqlite_sequence", ["name", "seq"]),
      typedRows(reference, "sqlite_sequence", ["name", "seq"]),
      "sqlite_sequence rows differ",
    );

    const queries = [
      "SELECT id, v FROM auto_second ORDER BY id",
      "SELECT name, seq FROM sqlite_sequence ORDER BY name",
    ];
    for (const sql of queries) {
      assert.deepEqual(rows(exported.db, sql), rows(reference, sql), `autoincrement query differs: ${sql}`);
    }
  } finally {
    exported.db.close();
    reference.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, autoincrement)`,
  );
}

async function verifyWithoutRowid(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.without_rowid_writes({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "without-rowid.db");
  const reference = new SQL.Database();
  const statements = [
    "CREATE TABLE wr (a TEXT, b TEXT, c INTEGER, d TEXT, PRIMARY KEY (c, a)) WITHOUT ROWID",
    "CREATE INDEX wr_b ON wr(b)",
    "CREATE UNIQUE INDEX wr_d ON wr(d)",
    "INSERT INTO wr VALUES ('a2', 'b2', 2, 'd2'), ('a1', 'b1', 1, 'd1'), ('a3', 'b3', 3, 'd3')",
    "UPDATE wr SET b = 'B2', d = 'D2' WHERE c = 2 AND a = 'a2'",
    "UPDATE wr SET c = 4 WHERE c = 3 AND a = 'a3'",
    "INSERT OR IGNORE INTO wr VALUES ('a1', 'ignored', 1, 'd9')",
    "INSERT OR REPLACE INTO wr VALUES ('a2', 'b8', 2, 'd8')",
    "INSERT INTO wr VALUES ('a2', 'b7', 2, 'd7') ON CONFLICT (c, a) DO UPDATE SET b = excluded.b",
    "INSERT INTO wr VALUES ('a4', 'b4', 4, 'd4')",
    "UPDATE wr SET d = 'D4' WHERE c = 4 AND a = 'a4'",
    "DELETE FROM wr WHERE c = 1 AND a = 'a1'",
    "CREATE TABLE wr_nocase (k TEXT COLLATE NOCASE PRIMARY KEY, v TEXT) WITHOUT ROWID",
    "INSERT INTO wr_nocase VALUES ('Beta', 'b'), ('alpha', 'a'), ('Gamma', 'g')",
    "UPDATE wr_nocase SET v = 'A' WHERE k = 'ALPHA'",
  ];

  try {
    for (const sql of statements) {
      reference.run(sql);
    }

    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.deepEqual(
      rows(exported.db, "SELECT type, name, tbl_name, rootpage, sql FROM sqlite_schema ORDER BY rowid"),
      rows(reference, "SELECT type, name, tbl_name, rootpage, sql FROM sqlite_schema ORDER BY rowid"),
      "sqlite_schema rows differ",
    );
    assert.deepEqual(
      typedRowsWithoutRowid(exported.db, "wr", ["a", "b", "c", "d"]),
      typedRowsWithoutRowid(reference, "wr", ["a", "b", "c", "d"]),
      "without rowid rows differ",
    );
    assert.deepEqual(
      typedRowsWithoutRowid(exported.db, "wr_nocase", ["k", "v"]),
      typedRowsWithoutRowid(reference, "wr_nocase", ["k", "v"]),
      "without rowid nocase rows differ",
    );

    const queries = [
      "SELECT a, b, c, d FROM wr ORDER BY c, a",
      "SELECT k, v FROM wr_nocase ORDER BY k",
      "SELECT a FROM wr WHERE b = 'b7'",
      "SELECT d FROM wr WHERE c = 4 ORDER BY d",
    ];
    for (const sql of queries) {
      assert.deepEqual(rows(exported.db, sql), rows(reference, sql), `without rowid query differs: ${sql}`);
    }
  } finally {
    exported.db.close();
    reference.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, without rowid)`,
  );
}

async function verifyConflict(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.conflict_rows({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "conflict.db");
  const reference = new SQL.Database();
  const statements = [
    [
      "CREATE TABLE conflict_rows (id INTEGER PRIMARY KEY, code TEXT UNIQUE, amount INTEGER)",
      false,
    ],
    ["INSERT INTO conflict_rows VALUES (1, 'alpha', 10), (2, 'beta', 20)", false],
    ["INSERT OR IGNORE INTO conflict_rows VALUES (1, 'ignored', 99)", false],
    ["INSERT OR REPLACE INTO conflict_rows VALUES (3, 'beta', 30)", false],
    [
      "INSERT OR FAIL INTO conflict_rows VALUES (4, 'gamma', 40), (3, 'delta', 50)",
      true,
    ],
    ["INSERT INTO conflict_rows VALUES (5, 'epsilon', 50), (3, 'zeta', 60)", true],
    [
      "INSERT INTO conflict_rows VALUES (6, 'alpha', 5) " +
        "ON CONFLICT (code) DO UPDATE SET amount = amount + excluded.amount",
      false,
    ],
    [
      "INSERT INTO conflict_rows VALUES (7, 'beta', 7) " +
        "ON CONFLICT (code) DO NOTHING",
      false,
    ],
    ["INSERT INTO conflict_rows VALUES (8, 'eta', 80)", false],
    ["UPDATE OR IGNORE conflict_rows SET code = 'alpha' WHERE id = 4", false],
    ["UPDATE OR REPLACE conflict_rows SET code = 'alpha' WHERE id = 4", false],
    ["UPDATE conflict_rows SET amount = amount + 1 WHERE id = 4", false],
    ["INSERT INTO conflict_rows VALUES (9, 'theta', 90)", false],
    ["UPDATE conflict_rows SET amount = amount + 2 WHERE id = 9", false],
    ["DELETE FROM conflict_rows WHERE id = 9", false],
  ];

  try {
    for (const [sql, shouldFail] of statements) {
      let failed = false;
      try {
        reference.run(sql);
      } catch (error) {
        failed = true;
        if (shouldFail === false) {
          throw error;
        }
        assert.match(String(error.message), /UNIQUE constraint failed/, `unexpected error: ${sql}`);
      }
      assert.equal(failed, shouldFail, `statement failure mismatch: ${sql}`);
    }

    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.deepEqual(
      rows(exported.db, "SELECT type, name, tbl_name, sql FROM sqlite_schema ORDER BY type, name"),
      rows(reference, "SELECT type, name, tbl_name, sql FROM sqlite_schema ORDER BY type, name"),
      "sqlite_schema rows differ",
    );
    assert.deepEqual(
      typedRows(exported.db, "conflict_rows", ["id", "code", "amount"]),
      typedRows(reference, "conflict_rows", ["id", "code", "amount"]),
      "conflict rows differ",
    );

    const queries = [
      "SELECT id, code, amount FROM conflict_rows ORDER BY id",
      "SELECT id FROM conflict_rows WHERE code = 'alpha' ORDER BY id",
      "SELECT id, amount FROM conflict_rows WHERE amount >= 30 ORDER BY amount, id",
    ];
    for (const sql of queries) {
      assert.deepEqual(rows(exported.db, sql), rows(reference, sql), `conflict query differs: ${sql}`);
    }
  } finally {
    exported.db.close();
    reference.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, conflict handling)`,
  );
}

async function verifyFreelist(SQL, tempDir) {  const fileName = (await zcl_sqlite_scenario.freelist_cycle({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "freelist.db");

  try {
    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.equal(scalar(exported.db, "PRAGMA page_count"), 15, "page_count mismatch");
    assert.equal(scalar(exported.db, "PRAGMA freelist_count"), 14, "freelist_count mismatch");
  } finally {
    exported.db.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, freelist 14)`,
  );
}

async function verifyOverflow(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.overflow_rows({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "overflow-write.db");

  try {
    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.equal(
      scalar(exported.db, "SELECT rootpage FROM sqlite_schema WHERE name = 'payloads'"),
      2,
      "root page number changed",
    );
    assert.ok(scalar(exported.db, "PRAGMA page_count") > 11, "overflow rows should grow the file");
    assert.equal(scalar(exported.db, "PRAGMA freelist_count"), 0, "freelist_count mismatch");
    assert.equal(scalar(exported.db, "SELECT COUNT(*) FROM payloads"), 6, "row count mismatch");
    assert.equal(
      scalar(
        exported.db,
        "SELECT COUNT(*) FROM payloads WHERE name IN ('text_near', 'blob_near', 'text_multi', 'blob_multi')",
      ),
      4,
      "existing overflow rows are missing",
    );
    assert.deepEqual(
      rows(
        exported.db,
        `SELECT rowid, name, typeof(value), length(value),
                hex(substr(value, 1, 8)), hex(substr(value, -8, 8))
         FROM payloads WHERE rowid IN (100, 101) ORDER BY rowid`,
      ),
      [
        [100, "large_text", "text", 10000, "5A5A5A5A5A5A5A5A", "5A5A5A5A5A5A5A5A"],
        [101, "large_blob", "blob", 12000, "0011223344556677", "8899AABBCCDDEEFF"],
      ],
      "overflow rows differ",
    );
  } finally {
    exported.db.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, overflow rows)`,
  );
}

async function verifySplit(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.split_rows({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "split.db");
  const suffix = "x".repeat(100);

  try {
    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.equal(
      scalar(exported.db, "SELECT rootpage FROM sqlite_schema WHERE name = 'items'"),
      2,
      "root page number changed",
    );
    assert.ok(scalar(exported.db, "PRAGMA page_count") > 100, "split tree should span many pages");
    assert.equal(scalar(exported.db, "PRAGMA freelist_count"), 0, "freelist_count mismatch");
    assert.equal(scalar(exported.db, "SELECT COUNT(*) FROM items"), 20003, "row count mismatch");
    assert.equal(
      scalar(exported.db, "SELECT COUNT(*) FROM items WHERE id BETWEEN 1000 AND 10999"),
      10000,
      "sequential rows are missing",
    );
    assert.equal(
      scalar(exported.db, "SELECT COUNT(*) FROM items WHERE id BETWEEN 100000 AND 109999"),
      10000,
      "shuffled rows are missing",
    );
    assert.deepEqual(
      rows(exported.db, "SELECT id, name FROM items WHERE id IN (1000, 10999, 100000, 109999) ORDER BY id"),
      [
        [1000, `seq-1000-${suffix}`],
        [10999, `seq-10999-${suffix}`],
        [100000, `rnd-100000-${suffix}`],
        [109999, `rnd-109999-${suffix}`],
      ],
      "split rows differ",
    );
  } finally {
    exported.db.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, 20k rows)`,
  );
}

async function verifyDelete(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.delete_rows({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "delete.db");
  const reference = new SQL.Database();
  const suffix = "x".repeat(40);
  const statements = [
    "CREATE TABLE items (id INTEGER PRIMARY KEY, name TEXT NOT NULL, amount REAL)",
  ];

  for (let from = 1; from <= 10000; from += 500) {
    const to = Math.min(from + 499, 10000);
    const values = [];
    for (let id = from; id <= to; id += 1) {
      values.push(`(${id}, 'row-${id}-${suffix}', ${id})`);
    }
    statements.push(`INSERT INTO items (id, name, amount) VALUES ${values.join(", ")}`);
  }

  statements.push(
    "DELETE FROM items WHERE id % 7 = 0",
    "DELETE FROM items WHERE id BETWEEN 2000 AND 2999",
    "DELETE FROM items WHERE id % 11 = 0 AND id > 5000",
    "DELETE FROM items WHERE id BETWEEN 7000 AND 8500 AND id % 3 <> 0",
    "DELETE FROM items WHERE id IN (1, 2, 3, 9999, 10000)",
    "DELETE FROM items WHERE id = 123456",
  );

  try {
    for (const sql of statements) {
      reference.run(sql);
    }

    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.equal(
      scalar(exported.db, "SELECT rootpage FROM sqlite_schema WHERE name = 'items'"),
      2,
      "root page number changed",
    );
    assert.ok(scalar(exported.db, "PRAGMA freelist_count") > 0, "deletes freed no pages");
    assert.deepEqual(
      rows(exported.db, "SELECT type, name, tbl_name, rootpage, sql FROM sqlite_schema ORDER BY rowid"),
      rows(reference, "SELECT type, name, tbl_name, rootpage, sql FROM sqlite_schema ORDER BY rowid"),
      "sqlite_schema rows differ",
    );
    assert.deepEqual(
      typedRows(exported.db, "items", ["id", "name", "amount"]),
      typedRows(reference, "items", ["id", "name", "amount"]),
      "delete rows differ",
    );
    assert.equal(
      scalar(exported.db, "SELECT COUNT(*) FROM items"),
      scalar(reference, "SELECT COUNT(*) FROM items"),
      "row count mismatch",
    );
    assert.ok(scalar(exported.db, "SELECT COUNT(*) FROM items") < 10000, "deletes removed no rows");
  } finally {
    exported.db.close();
    reference.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, random deletes)`,
  );
}

async function verifyUpdate(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.update_rows({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "update.db");
  const reference = new SQL.Database();
  const suffix = "x".repeat(40);
  const statements = [
    "CREATE TABLE items (id INTEGER PRIMARY KEY, name TEXT NOT NULL, amount REAL, note TEXT, bin BLOB)",
  ];

  for (let from = 1; from <= 2000; from += 500) {
    const to = Math.min(from + 499, 2000);
    const values = [];
    for (let id = from; id <= to; id += 1) {
      values.push(`(${id}, 'row-${id}-${suffix}', ${id})`);
    }
    statements.push(`INSERT INTO items (id, name, amount) VALUES ${values.join(", ")}`);
  }

  statements.push(
    "UPDATE items SET name = name || '-u', amount = amount * 2, note = 'n-' || id WHERE id % 5 = 0",
    "UPDATE items AS x SET amount = amount + x.id WHERE x.id BETWEEN 100 AND 199",
    "UPDATE items SET note = 'first', note = 'last' WHERE id = 7",
    "UPDATE items SET id = id + 10000 WHERE id BETWEEN 1 AND 100",
    "UPDATE items SET id = id - 5000 WHERE id BETWEEN 10001 AND 10100",
    "UPDATE items SET rowid = rowid + 20000 WHERE id BETWEEN 500 AND 599",
    "UPDATE items SET oid = oid + 30000 WHERE id BETWEEN 600 AND 699",
    "UPDATE items SET rowid = rowid WHERE id BETWEEN 1000 AND 1099",
    "UPDATE items SET amount = amount WHERE id = 123456",
    "UPDATE items SET name = 'all-' || id",
    "UPDATE items SET bin = x'DEADBEEF' WHERE id % 7 = 0",
    "UPDATE items SET bin = NULL WHERE id % 11 = 0",
    "UPDATE items SET amount = 42 WHERE id BETWEEN 700 AND 799",
    "CREATE TABLE payloads (id INTEGER PRIMARY KEY, label TEXT, body TEXT)",
    `INSERT INTO payloads VALUES (1, 'small', '${"A".repeat(100)}'), ` +
      `(2, 'large', '${"B".repeat(6000)}'), ` +
      `(3, 'huge', '${"C".repeat(12000)}'), ` +
      `(4, 'medium', '${"D".repeat(200)}')`,
    `UPDATE payloads SET body = '${"E".repeat(12000)}' WHERE id = 1`,
    "UPDATE payloads SET body = 'tiny' WHERE id = 2",
    `UPDATE payloads SET body = '${"F".repeat(6000)}' WHERE id = 3`,
    "UPDATE payloads SET body = body || body WHERE id = 4",
    "UPDATE payloads SET id = id + 10",
    "UPDATE payloads SET label = label || '-u' WHERE id % 2 = 0",
  );

  try {
    for (const sql of statements) {
      reference.run(sql);
    }

    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.deepEqual(
      rows(exported.db, "SELECT type, name, tbl_name, sql FROM sqlite_schema ORDER BY rowid"),
      rows(reference, "SELECT type, name, tbl_name, sql FROM sqlite_schema ORDER BY rowid"),
      "sqlite_schema rows differ",
    );
    assert.ok(
      scalar(exported.db, "SELECT rootpage FROM sqlite_schema WHERE name = 'payloads'") > 0,
      "payloads root page is missing",
    );
    assert.equal(scalar(exported.db, "SELECT COUNT(*) FROM items"), 2000, "items row count mismatch");
    assert.deepEqual(
      typedRows(exported.db, "items", ["id", "name", "amount", "note", "bin"]),
      typedRows(reference, "items", ["id", "name", "amount", "note", "bin"]),
      "updated item rows differ",
    );
    assert.deepEqual(
      typedRows(exported.db, "payloads", ["id", "label", "body"]),
      typedRows(reference, "payloads", ["id", "label", "body"]),
      "updated payload rows differ",
    );
  } finally {
    exported.db.close();
    reference.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, update corpus)`,
  );
}

async function verifyIndex(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.index_rows({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "index.db");
  const reference = new SQL.Database();
  const statements = [
    "CREATE TABLE items (id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE, qty INTEGER, tag TEXT)",
  ];

  function addBatch(from, to, multiplier, modulus) {
    const values = [];
    for (let id = from; id <= to; id += 1) {
      values.push(`(${id}, 'name-${id}', ${(id * multiplier) % modulus}, 'tag-${id}')`);
    }
    statements.push(`INSERT INTO items (id, name, qty, tag) VALUES ${values.join(", ")}`);
  }

  addBatch(1, 400, 7, 23);
  statements.push(
    "CREATE INDEX idx_qty ON items (qty)",
    "CREATE UNIQUE INDEX idx_tag ON items (tag)",
    "UPDATE items SET name = name || '-u', qty = qty + 1, tag = tag || '-u' WHERE id % 7 = 0",
    "UPDATE items SET id = id + 1000 WHERE id BETWEEN 50 AND 99",
    "DELETE FROM items WHERE id % 11 = 0",
    "DELETE FROM items WHERE id BETWEEN 200 AND 249",
    "UPDATE items SET tag = NULL WHERE id % 13 = 0",
  );
  addBatch(401, 600, 5, 17);
  statements.push(
    "INSERT INTO items VALUES (601, 'null-1', NULL, NULL), (602, 'null-2', NULL, NULL)",
    "UPDATE items SET qty = NULL WHERE id % 19 = 0",
    "DELETE FROM items WHERE id BETWEEN 300 AND 329",
    "INSERT INTO items VALUES (603, 'name-603', 9, 'tag-603'), (604, 'name-604', 9, 'tag-604')",
  );

  function indexShape(db) {
    return rows(db, "PRAGMA index_list(items)")
      .map(([, name, unique, origin, partial]) => [name, unique, origin, partial])
      .sort((left, right) => String(left[0]).localeCompare(String(right[0])));
  }

  function indexColumns(db, name) {
    return rows(db, `PRAGMA index_info(${quoteIdentifier(name)})`).map(([, , column]) => column);
  }

  try {
    for (const sql of statements) {
      reference.run(sql);
    }

    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.deepEqual(
      rows(
        exported.db,
        "SELECT type, name, tbl_name, sql FROM sqlite_schema ORDER BY type, name",
      ),
      rows(
        reference,
        "SELECT type, name, tbl_name, sql FROM sqlite_schema ORDER BY type, name",
      ),
      "sqlite_schema rows differ",
    );
    for (const [type, name, rootpage] of rows(
      exported.db,
      "SELECT type, name, rootpage FROM sqlite_schema ORDER BY type, name",
    )) {
      assert.ok(Number(rootpage) > 0, `${type} ${name} has no root page`);
    }

    assert.deepEqual(indexShape(exported.db), indexShape(reference), "index list differs");
    for (const name of ["sqlite_autoindex_items_1", "idx_qty", "idx_tag"]) {
      assert.deepEqual(
        indexColumns(exported.db, name),
        indexColumns(reference, name),
        `index columns differ for ${name}`,
      );
    }

    assert.deepEqual(
      typedRows(exported.db, "items", ["id", "name", "qty", "tag"]),
      typedRows(reference, "items", ["id", "name", "qty", "tag"]),
      "indexed rows differ",
    );

    const indexQueries = [
      "SELECT id, qty FROM items INDEXED BY idx_qty WHERE qty IS NOT NULL ORDER BY qty, id",
      "SELECT id, tag FROM items INDEXED BY idx_tag WHERE tag IS NULL ORDER BY id",
      "SELECT id, tag FROM items INDEXED BY idx_tag WHERE tag >= 'tag-5' ORDER BY tag, id",
      "SELECT id, name FROM items INDEXED BY sqlite_autoindex_items_1 WHERE name >= 'name-50' ORDER BY name",
    ];
    for (const sql of indexQueries) {
      assert.deepEqual(rows(exported.db, sql), rows(reference, sql), `index query differs: ${sql}`);
    }
  } finally {
    exported.db.close();
    reference.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, index maintenance)`,
  );
}

async function verifyViews(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.views({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "views.db");
  const reference = new SQL.Database();
  const statements = [
    "CREATE TABLE authors (id INTEGER PRIMARY KEY, name TEXT)",
    "CREATE TABLE books (id INTEGER PRIMARY KEY, author_id INTEGER, title TEXT, price)",
    "INSERT INTO authors VALUES (1, 'Ada'), (2, 'Grace')",
    "INSERT INTO books VALUES (1, 1, 'Alpha', 10), (2, 1, 'Beta', 20), (3, 2, 'Gamma', NULL)",
    "CREATE VIEW book_view AS SELECT a.id AS author_id, a.name AS author_name, b.id AS book_id, b.title FROM authors a JOIN books b ON a.id = b.author_id",
    "CREATE VIEW book_names(book_id, title) AS SELECT id, title FROM books",
    "CREATE VIEW pricey_books AS SELECT book_id, title FROM book_view WHERE book_id > 1",
    "CREATE VIEW all_ids AS SELECT id FROM authors UNION SELECT id FROM books",
    "CREATE VIEW cte_books AS WITH c AS (SELECT id, title FROM books WHERE price > 10) SELECT * FROM c",
    "CREATE TABLE cte_target (id INTEGER PRIMARY KEY, title TEXT)",
    "WITH c AS (SELECT id, title FROM books WHERE price > 10) INSERT INTO cte_target SELECT * FROM c",
    "WITH c AS (SELECT 2 AS id) UPDATE cte_target SET title = 'changed' WHERE id IN (SELECT id FROM c)",
    "WITH c AS (SELECT 2 AS id) DELETE FROM cte_target WHERE id IN (SELECT id FROM c)",
    "WITH RECURSIVE cnt(x) AS (VALUES(10) UNION ALL SELECT x + 1 FROM cnt WHERE x < 12) INSERT INTO cte_target SELECT x, 'r' FROM cnt",
    "CREATE VIEW dropped AS SELECT 1",
    "DROP VIEW dropped",
  ];

  try {
    for (const sql of statements) {
      reference.run(sql);
    }

    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.equal(
      scalar(exported.db, "PRAGMA page_count"),
      scalar(reference, "PRAGMA page_count"),
      "views must not allocate pages",
    );
    assert.equal(scalar(exported.db, "PRAGMA freelist_count"), 0, "freelist_count mismatch");
    assert.deepEqual(
      rows(exported.db, "SELECT type, name, tbl_name, rootpage, sql FROM sqlite_schema ORDER BY rowid"),
      rows(reference, "SELECT type, name, tbl_name, rootpage, sql FROM sqlite_schema ORDER BY rowid"),
      "sqlite_schema rows differ",
    );
    assert.deepEqual(tableNames(exported.db), tableNames(reference), "table list differs");
    for (const sql of [
      "SELECT author_id, author_name, book_id, title FROM book_view ORDER BY book_id",
      "SELECT * FROM book_names ORDER BY book_id",
      "SELECT * FROM pricey_books ORDER BY book_id",
      "SELECT id FROM all_ids ORDER BY 1",
      "SELECT id FROM authors UNION SELECT id FROM books ORDER BY 1",
      "SELECT id FROM authors INTERSECT SELECT id FROM books ORDER BY 1",
      "SELECT id FROM authors EXCEPT SELECT id FROM books ORDER BY 1",
      "SELECT id, title FROM cte_books ORDER BY id",
      "SELECT id, title FROM cte_target ORDER BY id",
      "WITH RECURSIVE cnt(x) AS (VALUES(1) UNION ALL SELECT x + 1 FROM cnt WHERE x < 3) SELECT * FROM cnt",
    ]) {
      assert.deepEqual(rows(exported.db, sql), rows(reference, sql), `view query differs: ${sql}`);
    }
  } finally {
    exported.db.close();
    reference.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, views/compound)`,
  );
}

async function verifyAlterTable(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.alter_table({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "alter-table.db");
  const reference = new SQL.Database();
  const statements = [
    "CREATE TABLE people (id INTEGER PRIMARY KEY, name TEXT, score INTEGER)",
    "INSERT INTO people VALUES (1, 'Ada', 10), (2, 'Grace', 20), (3, 'Linus', 30)",
    "CREATE INDEX people_name ON people(name)",
    "CREATE VIEW people_view AS SELECT id, name, score FROM people WHERE score >= 20",
    "ALTER TABLE people ADD COLUMN active INTEGER DEFAULT 1",
    "INSERT INTO people VALUES (4, 'Margaret', 40, 0)",
    "ALTER TABLE people RENAME COLUMN score TO points",
    "ALTER TABLE people RENAME TO persons",
    "CREATE TABLE notes (id INTEGER PRIMARY KEY, person_id INTEGER, body TEXT)",
    "INSERT INTO notes VALUES (1, 1, 'first'), (2, 2, 'second')",
    "ALTER TABLE notes ADD COLUMN tag TEXT DEFAULT 'new'",
    "ALTER TABLE notes DROP COLUMN body",
    "CREATE TABLE scratch (id INTEGER PRIMARY KEY, a TEXT, b INTEGER)",
    "INSERT INTO scratch VALUES (1, 'x', 5), (2, 'y', 6)",
    "ALTER TABLE scratch DROP COLUMN a",
    "CREATE INDEX scratch_b ON scratch(b)",
    "ALTER TABLE scratch RENAME COLUMN b TO value",
    "ALTER TABLE scratch RENAME TO scratch2",
  ];

  try {
    for (const sql of statements) {
      reference.run(sql);
    }

    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.deepEqual(
      rows(exported.db, "SELECT type, name, tbl_name, rootpage, sql FROM sqlite_schema ORDER BY rowid"),
      rows(reference, "SELECT type, name, tbl_name, rootpage, sql FROM sqlite_schema ORDER BY rowid"),
      "sqlite_schema rows differ",
    );
    assert.deepEqual(tableNames(exported.db), tableNames(reference), "table list differs");
    assert.deepEqual(
      typedRows(exported.db, "persons", ["id", "name", "points", "active"]),
      typedRows(reference, "persons", ["id", "name", "points", "active"]),
      "rows after RENAME/ADD differ",
    );
    assert.deepEqual(
      typedRows(exported.db, "notes", ["id", "person_id", "tag"]),
      typedRows(reference, "notes", ["id", "person_id", "tag"]),
      "rows after ADD/DROP differ",
    );
    assert.deepEqual(
      typedRows(exported.db, "scratch2", ["id", "value"]),
      typedRows(reference, "scratch2", ["id", "value"]),
      "rows after DROP/RENAME differ",
    );

    for (const sql of [
      "SELECT id, name, points, active FROM persons ORDER BY id",
      "SELECT * FROM people_view ORDER BY id",
      "SELECT id, name FROM persons INDEXED BY people_name WHERE name >= 'Grace' ORDER BY name",
      "SELECT id, value FROM scratch2 INDEXED BY scratch_b WHERE value > 5 ORDER BY value",
    ]) {
      assert.deepEqual(rows(exported.db, sql), rows(reference, sql), `ALTER TABLE query differs: ${sql}`);
    }
  } finally {
    exported.db.close();
    reference.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, alter table)`,
  );
}

async function verifyDrop(SQL, tempDir) {
  const fileName = (await zcl_sqlite_scenario.drop_objects({rv_name: 1})).get();
  const exported = await openExported(SQL, tempDir, fileName, "drop.db");
  const reference = new SQL.Database();
  const statements = [
    "CREATE TABLE items (id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE, body TEXT)",
  ];

  for (let from = 1; from <= 600; from += 200) {
    const values = [];
    for (let id = from; id <= Math.min(from + 199, 600); id += 1) {
      values.push(`(${id}, 'name-${id}', 'body-${id}')`);
    }
    statements.push(`INSERT INTO items VALUES ${values.join(", ")}`);
  }
  statements.push(
    `INSERT INTO items VALUES (601, 'long', '${"L".repeat(9000)}')`,
    "CREATE INDEX idx_body ON items (body)",
    "CREATE INDEX idx_name ON items (name)",
    "CREATE TABLE temp (id INTEGER PRIMARY KEY, value TEXT)",
  );

  const tempValues = [];
  for (let id = 1; id <= 200; id += 1) {
    tempValues.push(`(${id}, 'temp-${id}')`);
  }
  statements.push(
    `INSERT INTO temp VALUES ${tempValues.join(", ")}`,
    "CREATE INDEX temp_idx ON temp (value)",
    "DROP INDEX idx_body",
    "DROP TABLE temp",
  );

  function indexShape(db) {
    return rows(db, "PRAGMA index_list(items)")
      .map(([, name, unique, origin, partial]) => [name, unique, origin, partial])
      .sort((left, right) => String(left[0]).localeCompare(String(right[0])));
  }

  try {
    for (const sql of statements) {
      reference.run(sql);
    }

    assert.equal(scalar(exported.db, "PRAGMA integrity_check"), "ok", "integrity_check failed");
    assert.deepEqual(
      rows(
        exported.db,
        "SELECT type, name, tbl_name, sql FROM sqlite_schema ORDER BY type, name",
      ),
      rows(
        reference,
        "SELECT type, name, tbl_name, sql FROM sqlite_schema ORDER BY type, name",
      ),
      "sqlite_schema rows differ",
    );
    assert.deepEqual(indexShape(exported.db), indexShape(reference), "index list differs");
    assert.deepEqual(
      typedRows(exported.db, "items", ["id", "name", "body"]),
      typedRows(reference, "items", ["id", "name", "body"]),
      "rows after DROP differ",
    );

    const freePages = scalar(exported.db, "PRAGMA freelist_count");
    const pageCount = scalar(exported.db, "PRAGMA page_count");
    assert.ok(freePages > 0, "dropped pages are not on the freelist");
    assert.ok(freePages < pageCount, "the schema page was freed");

    const indexQuery =
      "SELECT id, name FROM items INDEXED BY idx_name WHERE name >= 'name-50' ORDER BY name";
    assert.deepEqual(
      rows(exported.db, indexQuery),
      rows(reference, indexQuery),
      "index query after DROP differs",
    );
  } finally {
    exported.db.close();
    reference.close();
  }

  console.log(
    `export-and-verify: ${fileName} ok (${exported.bytes.length} bytes, ${exported.blocks} blocks, drop objects)`,
  );
}

const SQL = await initSqlJs();
const tempDir = await mkdtemp(path.join(os.tmpdir(), "abap-sqlite-"));
const only = process.env.SQLITE_VERIFY_ONLY;

try {
  const steps = [
    ["create-table", verifyCreateTable],
    ["empty", verifyEmpty],
    ["pragmas", verifyPragmas],
    ["insert", verifyInsert],
    ["insert-statements", verifyInsertStatements],
    ["constraints", verifyColumnConstraints],
    ["foreign-keys", verifyForeignKeys],
    ["unique", verifyUniqueKeys],
    ["views", verifyViews],
    ["alter-table", verifyAlterTable],
    ["conflict", verifyConflict],
    ["autoincrement", verifyAutoincrement],
    ["without-rowid", verifyWithoutRowid],
    ["index", verifyIndex],
    ["drop", verifyDrop],
    ["freelist", verifyFreelist],
    ["overflow", verifyOverflow],
    ["split", verifySplit],
    ["delete", verifyDelete],
    ["update", verifyUpdate],
    ["random", verifyRandomWorkload],
  ];
  for (const [name, step] of steps) {
    if (only && only !== name) {
      continue;
    }
    console.error(`verify step ${name} start`, Date.now());
    await step(SQL, tempDir);
    console.error(`verify step ${name} done`, Date.now());
  }
} finally {
  await rm(tempDir, {recursive: true, force: true});
}
