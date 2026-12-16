# abap-sqlite

A pure ABAP implementation of the SQLite database engine. It reads and writes the
[SQLite file format](https://www.sqlite.org/fileformat2.html), so databases can move
between this implementation and real SQLite. All storage goes through one regular
transparent ABAP table: no application server file system, no kernel calls, no native code.

See [PLAN.md](PLAN.md) for the architecture, the milestones and the current progress.

## Requirements

- Node.js 22 or later
- git — the transpiler clones [open-abap-core](https://github.com/open-abap/open-abap-core) when it runs
- network access (at least on the first run, to clone the dependency)

## Usage

`ZCL_SQLITE_DATABASE` is the public entry point. Its default VFS stores each
database in transparent table `ZSQLITE_FILES`, so the application server file
system is not involved.

```abap
DATA lo_database TYPE REF TO zcl_sqlite_database.

lo_database = zcl_sqlite_database=>open( 'demo.db' ).

lo_database->exec(
  'CREATE TABLE items (' &&
  ' id INTEGER PRIMARY KEY,' &&
  ' name TEXT NOT NULL,' &&
  ' qty INTEGER NOT NULL DEFAULT 0,' &&
  ' price REAL)' ).
```

`open` creates the file unless `iv_create = abap_false`; pass `io_vfs` to use a
different store. Call `close( )` when you are done.

Run one statement with `execute`, or a script with `exec`. Outside a transaction
both autocommit through the pager:

```abap
lo_database->execute(
  'INSERT INTO items (id, name, qty, price) VALUES (1, ''apple'', 3, 0.5)' ).

lo_database->exec(
  'UPDATE items SET qty = qty + 1;' &&
  'DELETE FROM items WHERE qty = 0' ).
```

Use prepared statements for repeated DML. Bindings are one-based, and the
statement can be reset and run again:

```abap
DATA lo_statement TYPE REF TO zif_sqlite_statement.

lo_statement = lo_database->prepare(
  'UPDATE items SET qty = qty + ? WHERE name = ?' ).
lo_statement->bind(
  iv_index = 1
  io_value = zcl_sqlite_value=>integer( 2 ) ).
lo_statement->bind(
  iv_index = 2
  io_value = zcl_sqlite_value=>text( 'apple' ) ).
lo_statement->step( ).
```

For typed access, `insert_table` bulk inserts an internal table, and
`select_into` fills one by matching result columns to row components by name.
Both convert the common ABAP types (`i`, `int8`, `p`, `f`, `c`, `n`, `string`,
`d`, `t`, `x`, `xstring`). SQL `NULL` becomes the initial value; a result column
without a matching component is ignored.

```abap
TYPES: BEGIN OF ty_item,
         id    TYPE i,
         name  TYPE string,
         qty   TYPE i,
         price TYPE p LENGTH 8 DECIMALS 2,
       END OF ty_item.
TYPES ty_items TYPE STANDARD TABLE OF ty_item WITH DEFAULT KEY.

DATA lt_items  TYPE ty_items.
DATA lt_report TYPE ty_items.
DATA ls_item   TYPE ty_item.

ls_item-id = 2.
ls_item-name = 'banana'.
ls_item-qty = 4.
ls_item-price = '0.25'.
APPEND ls_item TO lt_items.

lo_database->insert_table(
  iv_table_name = 'items'
  it_data       = lt_items ).

lo_database->select_into(
  EXPORTING
    iv_sql   = 'SELECT id, name, qty, price FROM items ORDER BY id'
  CHANGING
    ct_table = lt_report ).
```

Transactions use `begin( )`, `commit( )` and `rollback( )`. `insert_table`
joins the caller's transaction when one is active; otherwise it commits its own
batch.

```abap
lo_database->begin( ).
lo_database->execute( 'DELETE FROM items' ).
lo_database->rollback( ).
```

`query` returns the raw result with columns and dynamically typed values, and
`plan_dump` returns the chosen query plan. Errors raise `zcx_sqlite_error`; its
`code` uses the SQLite result codes in `zcx_sqlite_error` and `message` carries
the text.

The complete running example is `src/zsqlite_demo.prog.abap`:

```sh
npm run demo
```

It prints:

```text
Items after the prepared update
1 apple 5 0.50
2 banana 4 0.25
3 cherry 1 2.00
Total value: 5.50
Rows after rollback: 3
```

The same API calls are covered by the ABAP Unit tests in
`src/api/zcl_sqlite_database.clas.testclasses.abap`.

## Run the tests locally

```sh
npm install
npm test
```

`npm test` runs all test layers:

| Command | What it does |
|---------|--------------|
| `npm run lint` | abaplint with the rule set in `abaplint.jsonc`, using open-abap syntax |
| `npm run lint:750` | abaplint with the same rule set in `abaplint-v750.jsonc`, checking ABAP 7.50 syntax |
| `npm run unit` | transpiles `src/` and `test/abap/` to JavaScript in `output/` and runs the ABAP Unit tests on Node |
| `npm run fuzz` | corrupts page bytes in every fixture database and checks that the engine only raises `ZCX_SQLITE_ERROR`, never an uncaught exception |
| `npm run sqllogictest` | runs the selected SQLite sqllogictest subset against the transpiled engine |
| `npm run verify` | runs compatibility scenarios through the transpiled engine and verifies the exported databases with sql.js |
| `npm run large` | opens, reads, sorts and appends to a 100 MiB database with one million rows through the table VFS and verifies the result with sql.js |
| `npm run benchmark:ci` | compares the M8.4 engine workload with the throughput floors in `test/benchmarks/m8_5.json` |

The layers can also be run on their own. `npm run unit` empties `output/` first, so run it
again after every ABAP change; the result is only as fresh as the last transpile.
`npm run fuzz`, `npm run integrity`, `npm run sqllogictest`, `npm run verify`,
`npm run large` and `npm run benchmark:ci` read that transpiled output.

The first `npm run unit` additionally clones open-abap-core and therefore takes longer than
later runs.

The source targets ABAP 7.50 syntax while remaining transpilable by open-abap, so
both lint configurations are part of `npm test`. Downporting below 7.50 is out
of scope, so the `downport` rule is disabled in both profiles.

### Where the unit tests live

| Folder | Deployed by abapGit | Runs on |
|--------|---------------------|---------|
| `src/` | yes | a real SAP system and the transpiled run |
| `test/abap/` | no | the transpiled run only |

Tests in `src/` build their own data and need no setup, so they also pass in ABAP Unit or
Code Inspector on a real system. Tests that read the committed SQLite files in
`test/fixtures/` live in `test/abap/`, in holder classes named after the class under test plus `_FIXT`, for example
`ZCL_SQLITE_PAGER_FIXT`. Before the transpiled
tests run, `test/setup.mjs` loads those files into `ZSQLITE_FILES` as `fixtures/<name>.db`
and `queries.json` into `ZSQLITE_QUERIES`. A new test that opens a `fixtures/` file belongs
in the matching `_FIXT` class. Nothing in `src/` may refer to a class in `test/abap/`.

## Debugging

Set `SQLITE_TRACE=1` to log every statement the transpiler sends to its SQLite database
(see `test/setup.mjs`).

```sh
SQLITE_TRACE=1 npm run unit
```

## Performance baseline

M0.7 measures the transpiler and the SQLite client, not the engine yet. Runs on
Node v22.18.0, Windows 11 (x64), in-memory SQLite:

| Operation | Count | Total | Per operation |
|-----------|-------|-------|---------------|
| `xstring` slice, 4 bytes (`lv_data+off(4)`) | 10,000 | 13–18 ms | 1.3–1.8 µs |
| table row write, 512 bytes (`MODIFY ... FROM TABLE`) | 1,000 | 29–31 ms | ~30 µs |
| table row read, 512 bytes (`SELECT ... INTO TABLE`) | 1,000 | 7–9 ms | 7–9 µs |

```sh
npm run benchmark
```

reproduces the numbers from `zcl_sqlite_benchmark`. The loops are ABAP, the timing uses
`GET RUN TIME FIELD` around the operation only: building the 1,000 input rows, `COMMIT WORK`
and the cleanup are outside the measured section. Run-to-run noise is around ±20%; treat these
as order-of-magnitude numbers for Phase 8.

### M8.4 engine workload

M8.4 adds an engine-level workload to the same command: 500 rows with a secondary index,
prepared inserts inside one transaction, 500 primary-key lookups and an ordered scan, all on
the in-memory VFS. Before/after numbers from the same Windows machine:

| Operation | Before M8.4 | After M8.4 | Change |
|-----------|-------------|------------|--------|
| insert row, 4 columns, 1 secondary index | 63.5 ms | 23.5 ms | 2.7× |
| commit, 500 rows | 1.8 ms | 2.0 ms | unchanged |
| point lookup by primary key | 4.1 ms | 4.3 ms | unchanged |
| ordered scan, 500 rows | 220 ms | 219 ms | unchanged |

The insert gain comes from four changes:

- `max_rowid` descends to the rightmost leaf of the table b-tree instead of scanning every row.
- A statement savepoint now stores an undo entry only for pages the statement changes, instead
  of copying all dirty pages on every statement.
- Index leaves are patched in place while they have room, instead of being rebuilt cell by cell.
- The page cache defaults to 512 pages, updates its LRU tick in place and uses direct key
  deletes for cached and dirty pages.

Point lookup is unchanged because each `step()` still renders the bound values into SQL and
re-parses the statement. That is a separate API-level optimization, not part of M8.4.

### M8.5 CI benchmark

`npm test` ends with `npm run benchmark:ci`. It runs the M8.4 engine workload three times and
compares the median throughput with `test/benchmarks/m8_5.json`:

| Operation | Reference rows/sec | CI floor (25%) |
|-----------|--------------------|----------------|
| insert | 42.64 | 10.66 |
| point lookup | 233.24 | 58.31 |
| scan | 2,287.40 | 571.85 |

The floors are deliberately conservative: GitHub's shared runners are slower and noisier than a
local machine, but a large regression still fails the build. The current numbers are printed on
every CI run, so the trend is visible in the logs. Set `BENCHMARK_RUNS` to override the number of
samples.

### M8.6 large-file gate

`npm test` also runs `npm run large`. It generates an approximately 106 MiB database with 1,000,000 rows
using sql.js, loads it into `ZSQLITE_FILES` as 4096-byte blocks, and opens it through
`ZCL_SQLITE_VFS_TABLE`. The check reads primary keys from the first, middle and last pages of
the b-tree, scans a ten-row range, streams a 6,000-row `ORDER BY` through a prepared statement,
appends a row in a transaction, exports the bytes and verifies the result with sql.js:
`PRAGMA integrity_check`, the row count, the id range, the sorted keys and the appended payload
must all agree. The sort check also confirms that runs spilled to temporary files and that the
files were removed afterwards.

The limits live in `test/benchmarks/m8_6.json`: 300 seconds for the whole tool, 60 seconds for
the engine work on the large file and 1.5 GiB peak RSS. They are deliberately loose because the
transpiler's in-memory SQLite client holds the test database, not the engine's page cache. The
gate catches a regression in large-file handling, not a few percent of noise; M8.5 measures
throughput separately.

### M8.7 memory limits

A prepared `SELECT` is opened as a pull operator and stepped one row at a time by
`ZCL_SQLITE_STATEMENT`, so it does not materialize the full result set before the first row.
`ZCL_SQLITE_DATABASE=>query` still returns a complete result, but its operators close cleanly
after materialization.

`ORDER BY` uses an external merge sort when a VFS is available. It keeps at most 5,000 rows in
memory per run, writes each sorted run to `#sqlite_sort_*` files through the VFS, merges at most
16 runs at a time and keeps equal keys in their original order through a sequence number. The
temporary files are deleted when the stream is exhausted, reset or closed, including early
termination. Without a VFS the sort keeps the previous in-memory behavior.

## CI

`.github/workflows/test.yml` runs `npm ci` and `npm test` on every push and pull request.
`npm test` includes the large-file gate and the benchmark regression check, so the workflow
tracks both scale and throughput.
