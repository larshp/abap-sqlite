// Deterministic corruption fuzzer. Mutate bytes in every fixture database and
// exercise the transpiled engine. A corrupt database may fail with
// ZCX_SQLITE_ERROR, but any other exception is a crash/short dump and fails
// the run.
import {readdir, readFile} from "node:fs/promises";
import path from "node:path";
import "../../output/init.mjs";

const {zcl_sqlite_vfs_memory} = await import(
  "../../output/project/zcl_sqlite_vfs_memory.clas.mjs"
);
const {zcl_sqlite_database} = await import(
  "../../output/project/zcl_sqlite_database.clas.mjs"
);
const {zcx_sqlite_error} = await import(
  "../../output/project/zcx_sqlite_error.clas.mjs"
);

const fixturesDir = "test/fixtures";
const fixtures = (await readdir(fixturesDir))
  .filter((name) => name.endsWith(".db"))
  .sort();

let seed = 123456789;
function random(limit) {
  seed = (seed * 48271) % 2147483647;
  return seed % limit;
}

function quote(name) {
  return `"${String(name).replaceAll("\"", "\"\"")}"`;
}

function errorText(error) {
  const type = error?.constructor?.name ?? typeof error;
  return `${type}: ${error?.message ?? String(error)}`;
}

async function runQueries(database) {
  await database.query({iv_sql: "SELECT * FROM sqlite_schema"});

  const tables = await database.query({
    iv_sql: "SELECT name FROM sqlite_schema " +
      "WHERE type = 'table' AND name NOT LIKE 'sqlite_%' LIMIT 3",
  });
  for (const row of tables.value.rows.value) {
    const name = (await row.value[0].as_text()).get();
    await database.query({iv_sql: `SELECT * FROM ${quote(name)} LIMIT 10`});
    await database.query({iv_sql: `SELECT * FROM ${quote(name)} ORDER BY 1 LIMIT 10`});
  }

  const indexes = await database.query({
    iv_sql: "SELECT name, tbl_name FROM sqlite_schema " +
      "WHERE type = 'index' AND name NOT LIKE 'sqlite_autoindex_%' LIMIT 3",
  });
  for (const row of indexes.value.rows.value) {
    const name = (await row.value[0].as_text()).get();
    const table = (await row.value[1].as_text()).get();
    await database.query({
      iv_sql: `SELECT * FROM ${quote(table)} INDEXED BY ${quote(name)} LIMIT 10`,
    });
  }
}

async function exercise(bytes) {
  const vfs = new zcl_sqlite_vfs_memory();
  await vfs.constructor_();
  await vfs.zif_sqlite_vfs$delete({iv_name: "fuzz.db"});

  const file = (await vfs.zif_sqlite_vfs$open({iv_name: "fuzz.db"})).get();
  await file.zif_sqlite_file$write({
    iv_offset: 0,
    iv_data: bytes.toString("hex").toUpperCase(),
  });
  await file.zif_sqlite_file$close();

  let database = null;
  let failure = null;
  try {
    database = (await zcl_sqlite_database.open({
      iv_name: "fuzz.db",
      io_vfs: vfs,
      ro_database: 1,
    })).get();
    await runQueries(database);
  } catch (error) {
    if (!(error instanceof zcx_sqlite_error)) {
      failure = errorText(error);
    }
  }

  if (database !== null) {
    try {
      await database.close();
    } catch (error) {
      if (!(error instanceof zcx_sqlite_error) && failure === null) {
        failure = `close: ${errorText(error)}`;
      }
    }
  }

  await vfs.zif_sqlite_vfs$delete({iv_name: "fuzz.db"});
  return failure;
}

const failures = [];
let cases = 0;

async function check(fixture, bytes, label) {
  cases += 1;
  const failure = await exercise(bytes);
  if (failure !== null) {
    failures.push({fixture, label, failure});
    console.error(`${fixture}: ${label} -> ${failure}`);
  }
}

for (const fixture of fixtures) {
  const original = await readFile(path.join(fixturesDir, fixture));
  const pageSize = original[16] === 0 && original[17] === 1
    ? 65536
    : original.readUInt16BE(16);
  const pages = Math.floor(original.length / pageSize);

  // Corrupt each byte of every b-tree page header.
  for (let page = 0; page < pages; page += 1) {
    const pageHeader = page * pageSize + (page === 0 ? 100 : 0);
    for (let byteIndex = 0; byteIndex < 16; byteIndex += 1) {
      const offset = pageHeader + byteIndex;
      if (offset >= original.length) {
        continue;
      }
      const bytes = Buffer.from(original);
      bytes[offset] = 0xff;
      await check(fixture, bytes, `page ${page + 1} header byte ${byteIndex}`);
    }
  }

  // Flip random bytes across the complete file, including the content area.
  for (let iteration = 0; iteration < 60; iteration += 1) {
    const bytes = Buffer.from(original);
    const flipCount = iteration % 5 === 0 ? 4 : 1;
    const offsets = [];
    for (let flip = 0; flip < flipCount; flip += 1) {
      const offset = random(bytes.length);
      bytes[offset] ^= 1 << random(8);
      offsets.push(offset);
    }
    await check(fixture, bytes, `random offsets ${offsets.join(",")}`);
  }
}

if (failures.length !== 0) {
  console.error(`fuzz-corruption: ${failures.length} failure(s) in ${cases} cases`);
  process.exitCode = 1;
} else {
  console.log(`fuzz-corruption: ${fixtures.length} fixtures, ${cases} cases ok`);
}
