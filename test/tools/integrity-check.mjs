// Compare PRAGMA integrity_check with sql.js. Both engines must agree on
// whether a database is healthy. The cases cover every fixture as-is, then
// deterministic page-header mutations and one index-key mutation per fixture.
import assert from "node:assert/strict";
import {readdir, readFile} from "node:fs/promises";
import path from "node:path";
import initSqlJs from "sql.js";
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

const SQL = await initSqlJs();
const fixturesDir = "test/fixtures";
const fixtures = (await readdir(fixturesDir))
  .filter((name) => name.endsWith(".db"))
  .sort();

async function ourResult(bytes) {
  const vfs = new zcl_sqlite_vfs_memory();
  await vfs.constructor_();
  await vfs.zif_sqlite_vfs$delete({iv_name: "integrity.db"});

  const file = (await vfs.zif_sqlite_vfs$open({iv_name: "integrity.db"})).get();
  await file.zif_sqlite_file$write({
    iv_offset: 0,
    iv_data: bytes.toString("hex").toUpperCase(),
  });
  await file.zif_sqlite_file$close();

  let database = null;
  try {
    database = (await zcl_sqlite_database.open({
      iv_name: "integrity.db",
      io_vfs: vfs,
      ro_database: 1,
    })).get();
    const result = await database.query({iv_sql: "PRAGMA integrity_check"});
    const rows = [];
    for (const row of result.value.rows.value) {
      rows.push((await row.value[0].value.as_text()).value);
    }
    return rows;
  } catch (error) {
    if (!(error instanceof zcx_sqlite_error)) {
      throw error;
    }
    return [`error: ${error.message.value ?? error.message}`];
  } finally {
    if (database !== null) {
      await database.close();
    }
    await vfs.zif_sqlite_vfs$delete({iv_name: "integrity.db"});
  }
}

function sqliteResult(bytes) {
  let database;
  try {
    database = new SQL.Database(bytes);
    const result = database.exec("PRAGMA integrity_check");
    if (result.length === 0) {
      return [];
    }
    return result[0].values.map((row) => row[0]);
  } catch (error) {
    return [`error: ${error.message}`];
  } finally {
    database?.close();
  }
}

function isOk(rows) {
  return rows.length === 1 && rows[0] === "ok";
}

const failures = [];
let cases = 0;
let indexMutations = 0;

async function check(fixture, bytes, label) {
  cases += 1;
  const ours = await ourResult(bytes);
  const theirs = sqliteResult(bytes);
  const oursOk = isOk(ours);
  const theirsOk = isOk(theirs);
  if (oursOk !== theirsOk) {
    failures.push({
      fixture,
      label,
      ours: ours.slice(0, 4),
      theirs: theirs.slice(0, 4),
    });
  }
}

function pageSizeOf(bytes) {
  return bytes[16] === 0 && bytes[17] === 1
    ? 65536
    : bytes.readUInt16BE(16);
}

function readVarint(bytes, offset) {
  let value = 0;
  for (let index = 0; index < 9; index += 1) {
    const byte = bytes[offset + index];
    value = value * 128 + (byte & 0x7f);
    if ((byte & 0x80) === 0) {
      return {value, length: index + 1};
    }
  }
  return null;
}

function serialLength(serialType) {
  if (serialType === 0 || serialType === 8 || serialType === 9) {
    return 0;
  }
  if (serialType >= 1 && serialType <= 4) {
    return serialType;
  }
  if (serialType === 5) {
    return 6;
  }
  if (serialType === 6 || serialType === 7) {
    return 8;
  }
  if (serialType >= 12) {
    return (serialType - 12) >> 1;
  }
  return null;
}

// Find an explicit index with a text key and change one ASCII byte in that
// text. The b-tree stays structurally valid, so only an index/table
// consistency check can notice the damage.
function mutateIndexText(bytes) {
  const database = new SQL.Database(bytes);
  try {
    const result = database.exec(
      "SELECT name, rootpage FROM sqlite_master " +
      "WHERE type = 'index' AND sql IS NOT NULL ORDER BY name LIMIT 1",
    );
    if (result.length === 0 || result[0].values.length === 0) {
      return null;
    }
    const rootPage = result[0].values[0][1];
    if (rootPage < 1) {
      return null;
    }

    const pageSize = pageSizeOf(bytes);
    const pageOffset = (rootPage - 1) * pageSize;
    const pageType = bytes[pageOffset];
    let cellOffset;
    if (pageType === 10) {
      const cellCount = bytes.readUInt16BE(pageOffset + 3);
      if (cellCount === 0) {
        return null;
      }
      cellOffset = pageOffset + bytes.readUInt16BE(pageOffset + 8);
    } else if (pageType === 2) {
      const cellCount = bytes.readUInt16BE(pageOffset + 3);
      if (cellCount === 0) {
        return null;
      }
      cellOffset = pageOffset + bytes.readUInt16BE(pageOffset + 12) + 4;
    } else {
      return null;
    }

    const payloadSize = readVarint(bytes, cellOffset);
    if (payloadSize === null) {
      return null;
    }
    const payloadOffset = cellOffset + payloadSize.length;
    const headerSize = readVarint(bytes, payloadOffset);
    if (headerSize === null || headerSize.value > 4096) {
      return null;
    }

    let serialOffset = payloadOffset + headerSize.length;
    let bodyOffset = payloadOffset + headerSize.value;
    while (serialOffset < payloadOffset + headerSize.value) {
      const serial = readVarint(bytes, serialOffset);
      if (serial === null) {
        return null;
      }
      serialOffset += serial.length;
      const length = serialLength(serial.value);
      if (length === null) {
        return null;
      }
      if (serial.value >= 13 && serial.value % 2 === 1 && length > 0) {
        const first = bytes[bodyOffset];
        if ((first >= 0x41 && first <= 0x5a) ||
            (first >= 0x61 && first <= 0x7a)) {
          const mutated = Buffer.from(bytes);
          mutated[bodyOffset] = first === 0x7a
            ? 0x61
            : first === 0x5a
              ? 0x41
              : first + 1;
          return mutated;
        }
        return null;
      }
      bodyOffset += length;
    }
    return null;
  } finally {
    database.close();
  }
}

for (const fixture of fixtures) {
  const original = await readFile(path.join(fixturesDir, fixture));

  await check(fixture, original, "unmodified");

  const pageSize = pageSizeOf(original);
  const pages = Math.floor(original.length / pageSize);
  const headerPages = Math.min(pages, 4);

  for (let page = 0; page < headerPages; page += 1) {
    const header = page * pageSize + (page === 0 ? 100 : 0);
    for (const [name, offset] of [
      ["type", 0],
      ["first-freeblock", 1],
      ["cell-count", 3],
      ["cell-content", 5],
      ["fragmented", 7],
    ]) {
      const target = header + offset;
      if (target + 1 >= original.length) {
        continue;
      }
      const bytes = Buffer.from(original);
      bytes[target] = 0xff;
      bytes[target + 1] = 0xff;
      await check(fixture, bytes, `page ${page + 1} ${name}`);
    }
  }

  const indexMutation = mutateIndexText(original);
  if (indexMutation !== null) {
    indexMutations += 1;
    await check(fixture, indexMutation, "index text");
  }
}

if (failures.length !== 0) {
  for (const failure of failures.slice(0, 20)) {
    console.error(
      `${failure.fixture}: ${failure.label}\n` +
      `  ours: ${JSON.stringify(failure.ours)}\n` +
      `  sql.js: ${JSON.stringify(failure.theirs)}`,
    );
  }
  console.error(`integrity-check: ${failures.length} mismatch(es) in ${cases} cases`);
  process.exitCode = 1;
} else {
  console.log(
    `integrity-check: ${fixtures.length} fixtures, ${cases} cases ` +
    `(${indexMutations} index mutations) ok`,
  );
}

assert.ok(indexMutations > 0);
