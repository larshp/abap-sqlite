CLASS zcl_sqlite_benchmark DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
* baseline for Phase 8, see README.md
    CONSTANTS c_slices TYPE i VALUE 10000.
    CONSTANTS c_rows TYPE i VALUE 1000.
    CONSTANTS c_block_size TYPE i VALUE 512.
    CONSTANTS c_filename TYPE string VALUE 'benchmark/m0_7.db'.

* M8.4 engine workload, run separately so the unit test only exercises the
* low-level baseline
    CONSTANTS c_engine_rows TYPE i VALUE 500.
    CONSTANTS c_engine_lookups TYPE i VALUE 500.
    CONSTANTS c_engine_filename TYPE string VALUE 'benchmark/m8_4.db'.

    TYPES: BEGIN OF ty_result,
             slice_count TYPE i,
             slice_us    TYPE i,
             write_count TYPE i,
             write_us    TYPE i,
             read_count  TYPE i,
             read_us     TYPE i,
           END OF ty_result.

    TYPES: BEGIN OF ty_engine_result,
             row_count    TYPE i,
             lookup_count TYPE i,
             insert_us    TYPE i,
             commit_us    TYPE i,
             lookup_us    TYPE i,
             scan_us      TYPE i,
             scan_rows    TYPE i,
           END OF ty_engine_result.

    CLASS-METHODS run
      RETURNING VALUE(rs_result) TYPE ty_result.

    CLASS-METHODS run_engine
      RETURNING VALUE(rs_result) TYPE ty_engine_result
      RAISING   zcx_sqlite_error.

  PROTECTED SECTION.
  PRIVATE SECTION.
    CLASS-METHODS build_block
      IMPORTING iv_size        TYPE i
      RETURNING VALUE(rv_data) TYPE xstring.

    CLASS-METHODS build_rows
      RETURNING VALUE(rt_rows) TYPE zcl_sqlite_files=>ty_blocks.
ENDCLASS.


CLASS zcl_sqlite_benchmark IMPLEMENTATION.

  METHOD run.
    DATA lv_start TYPE i.
    DATA lv_end TYPE i.
    DATA lv_data TYPE xstring.
    DATA lv_slice TYPE xstring.
    DATA lv_index TYPE i.
    DATA lv_length TYPE i.
    DATA lt_rows TYPE zcl_sqlite_files=>ty_blocks.
    DATA lt_read TYPE zcl_sqlite_files=>ty_blocks.

    lv_data = build_block( 16 ).

    GET RUN TIME FIELD lv_start.
    DO c_slices TIMES.
      lv_index = sy-index MOD 13.
      lv_slice = lv_data+lv_index(4).
      lv_length = lv_length + xstrlen( lv_slice ).
    ENDDO.
    GET RUN TIME FIELD lv_end.
    rs_result-slice_count = c_slices.
    rs_result-slice_us = lv_end - lv_start.

* start from a clean file
    DELETE FROM zsqlite_files WHERE filename = @c_filename.
    COMMIT WORK.

    lt_rows = build_rows( ).

    GET RUN TIME FIELD lv_start.
    MODIFY zsqlite_files FROM TABLE @lt_rows.
    GET RUN TIME FIELD lv_end.
    rs_result-write_count = sy-dbcnt.
    rs_result-write_us = lv_end - lv_start.

    COMMIT WORK.

    GET RUN TIME FIELD lv_start.
    SELECT mandt, filename, blockno, data FROM zsqlite_files
      WHERE filename = @c_filename
      ORDER BY blockno
      INTO TABLE @lt_read.
    GET RUN TIME FIELD lv_end.
    rs_result-read_count = lines( lt_read ).
    rs_result-read_us = lv_end - lv_start.

    DELETE FROM zsqlite_files WHERE filename = @c_filename.
    COMMIT WORK.
  ENDMETHOD.

  METHOD run_engine.
    DATA lo_vfs TYPE REF TO zcl_sqlite_vfs_memory.
    DATA lo_database TYPE REF TO zcl_sqlite_database.
    DATA lo_insert TYPE REF TO zif_sqlite_statement.
    DATA lo_lookup TYPE REF TO zif_sqlite_statement.
    DATA rs_scan TYPE zcl_sqlite_database=>ty_result.
    DATA lv_start TYPE i.
    DATA lv_end TYPE i.
    DATA lv_id TYPE int8.
    DATA lv_price TYPE f.

    lo_vfs = NEW zcl_sqlite_vfs_memory( ).
    lo_vfs->zif_sqlite_vfs~delete( c_engine_filename ).
    lo_database = zcl_sqlite_database=>open(
      iv_name = c_engine_filename
      io_vfs  = lo_vfs ).
    lo_database->execute( 'CREATE TABLE items (id INTEGER PRIMARY KEY, name TEXT, qty INTEGER, price REAL)' ).
    lo_database->execute( 'CREATE INDEX items_name ON items(name)' ).

    lo_insert = lo_database->prepare( 'INSERT INTO items (id, name, qty, price) VALUES (?, ?, ?, ?)' ).

    lo_database->begin( ).
    GET RUN TIME FIELD lv_start.
    DO c_engine_rows TIMES.
      lv_id = sy-index.
      lv_price = sy-index / 7.
      lo_insert->bind(
        iv_index = 1
        io_value = zcl_sqlite_value=>integer( lv_id ) ).
      lo_insert->bind(
        iv_index = 2
        io_value = zcl_sqlite_value=>text( |row-{ lv_id }| ) ).
      lo_insert->bind(
        iv_index = 3
        io_value = zcl_sqlite_value=>integer( sy-index MOD 97 ) ).
      lo_insert->bind(
        iv_index = 4
        io_value = zcl_sqlite_value=>real( lv_price ) ).
      lo_insert->step( ).
      lo_insert->reset( ).
    ENDDO.
    GET RUN TIME FIELD lv_end.
    rs_result-row_count = c_engine_rows.
    rs_result-insert_us = lv_end - lv_start.

    GET RUN TIME FIELD lv_start.
    lo_database->commit( ).
    GET RUN TIME FIELD lv_end.
    rs_result-commit_us = lv_end - lv_start.

    lo_lookup = lo_database->prepare( 'SELECT id, name, qty, price FROM items WHERE id = ?' ).
    GET RUN TIME FIELD lv_start.
    DO c_engine_lookups TIMES.
      lv_id = ( sy-index * 7919 ) MOD c_engine_rows + 1.
      lo_lookup->bind(
        iv_index = 1
        io_value = zcl_sqlite_value=>integer( lv_id ) ).
      IF lo_lookup->step( ) = abap_false.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_message = 'benchmark lookup did not find its row'.
      ENDIF.
      lo_lookup->reset( ).
    ENDDO.
    GET RUN TIME FIELD lv_end.
    rs_result-lookup_count = c_engine_lookups.
    rs_result-lookup_us = lv_end - lv_start.

    GET RUN TIME FIELD lv_start.
    rs_scan = lo_database->query( 'SELECT id, name, qty, price FROM items ORDER BY id' ).
    GET RUN TIME FIELD lv_end.
    rs_result-scan_us = lv_end - lv_start.
    rs_result-scan_rows = lines( rs_scan-rows ).

    lo_database->close( ).
    lo_vfs->zif_sqlite_vfs~delete( c_engine_filename ).
  ENDMETHOD.

  METHOD build_block.
    CONSTANTS c_pattern TYPE xstring VALUE '00112233445566778899AABBCCDDEEFF'.
    rv_data = c_pattern.
    WHILE xstrlen( rv_data ) < iv_size.
      rv_data = rv_data && rv_data.
    ENDWHILE.
    rv_data = rv_data+0(iv_size).
  ENDMETHOD.

  METHOD build_rows.
    DATA ls_row TYPE zsqlite_files.
    DATA lv_data TYPE xstring.

    lv_data = build_block( c_block_size ).

    DO c_rows TIMES.
      ls_row-mandt = sy-mandt.
      ls_row-filename = c_filename.
      ls_row-blockno = sy-index - 1.
      ls_row-data = lv_data.
      APPEND ls_row TO rt_rows.
    ENDDO.
  ENDMETHOD.

ENDCLASS.
