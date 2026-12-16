// Run a selected subset of SQLite's sqllogictest corpus against the
// transpiled ABAP engine. The test files under test/sqllogictest/sqlite
// are copied from SQLite's public sqllogictest corpus; see the README.
import assert from "node:assert/strict";
import {readFile, readdir} from "node:fs/promises";
import path from "node:path";
import {fileURLToPath} from "node:url";

import "../../output/init.mjs";

const here = path.dirname(fileURLToPath(import.meta.url));
const corpusDir = path.resolve(here, "..", "sqllogictest", "sqlite");

const {zcl_sqlite_database} = await import(
  "../../output/project/zcl_sqlite_database.clas.mjs"
);
const {zcl_sqlite_vfs_table} = await import(
  "../../output/project/zcl_sqlite_vfs_table.clas.mjs"
);

const engineNames = new Set(["sqlite", "abap-sqlite"]);

function compareStrings(left, right) {
  if (left < right) {
    return -1;
  }
  if (left > right) {
    return 1;
  }
  return 0;
}

function compareRows(left, right) {
  for (let index = 0; index < Math.min(left.length, right.length); index += 1) {
    const compared = compareStrings(left[index], right[index]);
    if (compared !== 0) {
      return compared;
    }
  }
  return left.length - right.length;
}

function conditionsRun(directives) {
  for (const directive of directives) {
    const matches = engineNames.has(directive.target.toLowerCase());
    if (directive.kind === "onlyif" && matches === false) {
      return false;
    }
    if (directive.kind === "skipif" && matches === true) {
      return false;
    }
  }
  return true;
}

function parseFile(text, file) {
  const lines = text.replace(/\r\n?/g, "\n").split("\n");
  const records = [];
  let directives = [];
  let index = 0;

  while (index < lines.length) {
    const line = lines[index].trim();
    if (line === "" || line.startsWith("#") || line.startsWith("hash-threshold")) {
      index += 1;
      continue;
    }

    if (line.startsWith("onlyif ") || line.startsWith("skipif ")) {
      const [kind, target] = line.split(/\s+/);
      directives.push({kind, target});
      index += 1;
      continue;
    }

    if (line === "halt") {
      records.push({kind: "halt", line: index + 1, directives});
      directives = [];
      index += 1;
      continue;
    }

    const statementMatch = /^statement\s+(ok|error)\b/.exec(line);
    if (statementMatch) {
      const lineNumber = index + 1;
      index += 1;
      const sqlLines = [];
      while (
        index < lines.length &&
        lines[index].trim() !== "" &&
        lines[index].trim() !== "----"
      ) {
        sqlLines.push(lines[index]);
        index += 1;
      }

      let expectedError = null;
      if (index < lines.length && lines[index].trim() === "----") {
        index += 1;
        const errorLines = [];
        while (index < lines.length && lines[index].trim() !== "") {
          errorLines.push(lines[index]);
          index += 1;
        }
        expectedError = errorLines.join("\n").trim();
      }

      records.push({
        kind: "statement",
        which: statementMatch[1],
        sql: sqlLines.join("\n").trim(),
        expectedError,
        line: lineNumber,
        directives,
      });
      directives = [];
      continue;
    }

    const queryMatch = /^query\s+([IRT]+)(?:\s+(.*))?$/.exec(line);
    if (queryMatch) {
      const lineNumber = index + 1;
      const types = queryMatch[1];
      const options = (queryMatch[2] ?? "").split(/\s+/).filter(Boolean);
      let sortMode = "nosort";
      for (const option of options) {
        if (["nosort", "rowsort", "valuesort"].includes(option)) {
          sortMode = option;
        } else if (option.startsWith("label-") === false) {
          throw new Error(`${file}:${lineNumber}: unknown query option ${option}`);
        }
      }

      index += 1;
      const sqlLines = [];
      while (
        index < lines.length &&
        lines[index].trim() !== "" &&
        lines[index].trim() !== "----"
      ) {
        sqlLines.push(lines[index]);
        index += 1;
      }
      if (index >= lines.length || lines[index].trim() !== "----") {
        throw new Error(`${file}:${lineNumber}: query has no ---- marker`);
      }
      index += 1;

      const expected = [];
      while (index < lines.length && lines[index].trim() !== "") {
        expected.push(lines[index].trim());
        index += 1;
      }

      records.push({
        kind: "query",
        types,
        sortMode,
        sql: sqlLines.join("\n").trim(),
        expected,
        line: lineNumber,
        directives,
      });
      directives = [];
      continue;
    }

    throw new Error(`${file}:${index + 1}: unsupported sqllogictest line ${line}`);
  }

  return records;
}

function errorText(error) {
  if (error === null || error === undefined) {
    return String(error);
  }
  if (typeof error === "string") {
    return error;
  }
  if (error.message !== undefined) {
    return error.message.value ?? String(error.message);
  }
  return String(error);
}

async function valueText(cell, typeCode) {
  const value = cell.value;
  const type = Number((await value.value_type()).get());
  if (type === 0) {
    return "NULL";
  }
  if (type === 1) {
    return (await value.as_integer()).value.toString();
  }
  if (type === 2) {
    const real = (await value.as_real()).value;
    return typeCode === "R" ? real.toFixed(3) : String(real);
  }
  if (type === 3) {
    return (await value.as_text()).value;
  }
  if (type === 4) {
    return (await value.as_blob()).value;
  }
  throw new Error(`unknown SQLite value type ${type}`);
}

async function queryRows(database, sql, types) {
  const result = await database.query({iv_sql: sql});
  const rows = result.value.rows.value;
  const output = [];
  for (const row of rows) {
    const values = [];
    for (let index = 0; index < row.value.length; index += 1) {
      values.push(await valueText(row.value[index], types[index] ?? "T"));
    }
    output.push(values);
  }
  return output;
}

async function runFile(file, index, failures) {
  const text = await readFile(file, "utf8");
  const records = parseFile(text, path.basename(file));
  const vfs = new zcl_sqlite_vfs_table();
  await vfs.constructor_();
  const databaseName = `sqllogictest/${index}-${path.basename(file)}.db`;
  await vfs.zif_sqlite_vfs$delete({iv_name: databaseName});
  const database = (await zcl_sqlite_database.open({
    iv_name: databaseName,
    ro_database: 1,
  })).get();

  let statements = 0;
  let queries = 0;
  let skipped = 0;

  try {
    for (const record of records) {
      const runs = conditionsRun(record.directives);
      if (record.kind === "halt") {
        if (runs) {
          break;
        }
        skipped += 1;
        continue;
      }
      if (runs === false) {
        skipped += 1;
        continue;
      }

      if (record.kind === "statement") {
        statements += 1;
        try {
          await database.execute({iv_sql: record.sql});
          if (record.which === "error") {
            failures.push(
              `${path.basename(file)}:${record.line}: expected error but statement succeeded: ${record.sql}`,
            );
          }
        } catch (error) {
          if (record.which === "ok") {
            failures.push(
              `${path.basename(file)}:${record.line}: unexpected error: ${record.sql}\n  ${errorText(error)}`,
            );
          }
        }
        continue;
      }

      queries += 1;
      let actual;
      try {
        actual = await queryRows(database, record.sql, record.types);
      } catch (error) {
        failures.push(
          `${path.basename(file)}:${record.line}: query error: ${record.sql}\n  ${errorText(error)}`,
        );
        continue;
      }

      const expectedRows = [];
      for (let offset = 0; offset < record.expected.length; offset += record.types.length) {
        expectedRows.push(record.expected.slice(offset, offset + record.types.length));
      }

      let actualRows = actual;
      let wantedRows = expectedRows;
      if (record.sortMode === "rowsort") {
        actualRows = [...actual].sort(compareRows);
        wantedRows = [...expectedRows].sort(compareRows);
      } else if (record.sortMode === "valuesort") {
        actualRows = actual.flat().sort(compareStrings);
        wantedRows = expectedRows.flat().sort(compareStrings);
      }

      try {
        assert.deepEqual(actualRows, wantedRows);
      } catch {
        failures.push(
          `${path.basename(file)}:${record.line}: result mismatch: ${record.sql}\n` +
            `  expected ${JSON.stringify(wantedRows)}\n` +
            `  actual   ${JSON.stringify(actualRows)}`,
        );
      }
    }
  } finally {
    await database.close();
  }

  return {statements, queries, skipped};
}

async function main() {
  const entries = await readdir(corpusDir, {withFileTypes: true});
  const files = entries
    .filter((entry) => entry.isFile() && entry.name.endsWith(".test"))
    .map((entry) => path.join(corpusDir, entry.name))
    .sort();

  assert.ok(files.length > 0, `no .test files found in ${corpusDir}`);

  const failures = [];
  let statements = 0;
  let queries = 0;
  let skipped = 0;

  for (const [index, file] of files.entries()) {
    const before = failures.length;
    const result = await runFile(file, index, failures);
    statements += result.statements;
    queries += result.queries;
    skipped += result.skipped;
    const status = failures.length === before ? "ok" : "FAILED";
    const message =
      `sqllogictest: ${path.basename(file)} ${status} ` +
      `(${result.statements} statements, ${result.queries} queries, ${result.skipped} skipped)`;
    if (status === "ok") {
      console.log(message);
    } else {
      console.error(message);
    }
  }

  if (failures.length > 0) {
    console.error(failures.join("\n"));
    console.error(
      `sqllogictest: ${failures.length} failure(s), ` +
        `${statements} statements, ${queries} queries, ${skipped} skipped`,
    );
    process.exitCode = 1;
    return;
  }

  console.log(
    `sqllogictest: ${files.length} file(s) ok, ` +
      `${statements} statements, ${queries} queries, ${skipped} skipped`,
  );
}

await main();
