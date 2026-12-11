# SQLite sqllogictest subset

The files in `sqlite/` are a selected subset of SQLite's public
[sqllogictest](https://www.sqlite.org/sqllogictest/) corpus, pinned to commit
`515601a7f89e34b8c1d0325a521f314568eddc0d` of the
[sqlite-sqllogictest-corpus](https://github.com/jzombie/sqlite-sqllogictest-corpus)
mirror:

| File | Source |
|------|--------|
| `slt_lang_dropindex.test` | `test/evidence/slt_lang_dropindex.test` |
| `slt_lang_droptable.test` | `test/evidence/slt_lang_droptable.test` |
| `slt_lang_dropview.test` | `test/evidence/slt_lang_dropview.test` |
| `slt_lang_update.test` | `test/evidence/slt_lang_update.test` |
| `in2.selected.test` | `test/evidence/in2.test`, with the empty-RHS `IN` records removed |

`in2.selected.test` omits the section that tests `IN ()` and `NOT IN ()`;
abap-sqlite intentionally rejects empty `IN` lists. The remaining records are
unchanged. SQLite's test files are in the public domain.

Run the subset after transpiling the ABAP sources:

```sh
npm run unit
npm run sqllogictest
```

The runner in `../tools/sqllogictest.mjs` executes each file against a fresh
transpiled ABAP database and compares the results with the expected values in
the file. It supports `statement ok`, `statement error`, `query`, `skipif`,
`onlyif`, `halt`, and the `nosort`, `rowsort`, and `valuesort` modes used by
these files.
