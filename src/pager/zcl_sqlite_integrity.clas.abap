* Structural integrity checker behind PRAGMA integrity_check.
*
* The checker walks every b-tree from sqlite_schema, validates the page and
* cell layout, follows overflow chains, checks the freelist, and compares the
* entries of every index with the keys derived from its table. Corruption is
* returned as text, like SQLite does, instead of escaping as an exception.
CLASS zcl_sqlite_integrity DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    CLASS-METHODS check
      IMPORTING io_pager         TYPE REF TO zcl_sqlite_pager
                io_schema        TYPE REF TO zcl_sqlite_schema
      RETURNING VALUE(rt_errors) TYPE string_table.

  PROTECTED SECTION.
  PRIVATE SECTION.
    TYPES ty_pages TYPE HASHED TABLE OF i WITH UNIQUE KEY table_line.
    TYPES ty_signatures TYPE STANDARD TABLE OF string WITH DEFAULT KEY.
    TYPES:
      BEGIN OF ty_range,
        start TYPE i,
        size  TYPE i,
        what  TYPE string,
      END OF ty_range,
      ty_ranges TYPE STANDARD TABLE OF ty_range WITH DEFAULT KEY.

    CONSTANTS:
      c_kind_table TYPE c VALUE 'T',
      c_kind_index TYPE c VALUE 'I',
      c_hex_digits TYPE string VALUE '0123456789ABCDEF'.

    DATA mo_pager      TYPE REF TO zcl_sqlite_pager.
    DATA mo_schema     TYPE REF TO zcl_sqlite_schema.
    DATA mv_page_count TYPE i.
    DATA mv_page_size  TYPE i.
    DATA mv_usable_size TYPE i.
    DATA mt_errors     TYPE string_table.
    DATA mt_used       TYPE ty_pages.
    DATA mt_btree      TYPE ty_pages.
    DATA mt_free       TYPE ty_pages.
    DATA mv_text_invalid TYPE abap_bool.

    METHODS run
      IMPORTING io_pager  TYPE REF TO zcl_sqlite_pager
                io_schema TYPE REF TO zcl_sqlite_schema.

    METHODS add_error
      IMPORTING iv_message TYPE string.

    METHODS mark_used
      IMPORTING iv_page TYPE i
                iv_what TYPE string.

    METHODS visit_btree
      IMPORTING iv_page  TYPE i
                iv_kind  TYPE c
                iv_label TYPE string
      RAISING   zcx_sqlite_error.

    METHODS check_table_leaf
      IMPORTING iv_page TYPE i
                is_raw  TYPE zcl_sqlite_pager=>ty_page
                is_page TYPE zcl_sqlite_page=>ty_page
      RAISING   zcx_sqlite_error.

    METHODS check_table_interior
      IMPORTING iv_page  TYPE i
                is_raw   TYPE zcl_sqlite_pager=>ty_page
                is_page  TYPE zcl_sqlite_page=>ty_page
                iv_kind  TYPE c
                iv_label TYPE string
      RAISING   zcx_sqlite_error.

    METHODS check_index_leaf
      IMPORTING iv_page TYPE i
                is_raw  TYPE zcl_sqlite_pager=>ty_page
                is_page TYPE zcl_sqlite_page=>ty_page
      RAISING   zcx_sqlite_error.

    METHODS check_index_interior
      IMPORTING iv_page  TYPE i
                is_raw   TYPE zcl_sqlite_pager=>ty_page
                is_page  TYPE zcl_sqlite_page=>ty_page
                iv_kind  TYPE c
                iv_label TYPE string
      RAISING   zcx_sqlite_error.

    METHODS check_payload
      IMPORTING iv_page_data      TYPE xstring
                iv_payload_offset TYPE i
                iv_payload_size   TYPE int8
                iv_table_leaf     TYPE abap_bool
      RETURNING VALUE(rt_values)  TYPE zcl_sqlite_record=>ty_values
      RAISING   zcx_sqlite_error.

    METHODS check_overflow_chain
      IMPORTING iv_first_page TYPE int8
                iv_remaining  TYPE int8
      RAISING   zcx_sqlite_error.

    METHODS check_freelist
      RAISING zcx_sqlite_error.

    METHODS check_ptrmap
      RAISING zcx_sqlite_error.

    METHODS check_page_ranges
      IMPORTING is_page TYPE zcl_sqlite_page=>ty_page
                is_raw  TYPE zcl_sqlite_pager=>ty_page
      RAISING   zcx_sqlite_error.

    METHODS add_range
      IMPORTING iv_start  TYPE i
                iv_size   TYPE i
                iv_what   TYPE string
      CHANGING  ct_ranges TYPE ty_ranges
      RAISING   zcx_sqlite_error.

    METHODS check_free_page_number
      IMPORTING iv_page TYPE i
      RAISING   zcx_sqlite_error.

    METHODS check_indexes.

    METHODS check_index
      IMPORTING is_table TYPE zcl_sqlite_schema=>ty_table
                is_index TYPE zcl_sqlite_schema=>ty_index
      RAISING   zcx_sqlite_error.

    METHODS expected_index_signatures
      IMPORTING is_table             TYPE zcl_sqlite_schema=>ty_table
                is_index             TYPE zcl_sqlite_schema=>ty_index
      RETURNING VALUE(rt_signatures) TYPE ty_signatures
      RAISING   zcx_sqlite_error.

    METHODS actual_index_signatures
      IMPORTING is_index             TYPE zcl_sqlite_schema=>ty_index
      RETURNING VALUE(rt_signatures) TYPE ty_signatures
      RAISING   zcx_sqlite_error.

    METHODS collect_index_payloads
      IMPORTING iv_page       TYPE i
      CHANGING  ct_seen       TYPE ty_pages
                ct_signatures TYPE ty_signatures
      RAISING   zcx_sqlite_error.

    METHODS read_raw_payload
      IMPORTING iv_page_data      TYPE xstring
                iv_payload_offset TYPE i
                iv_payload_size   TYPE int8
      RETURNING VALUE(rv_payload) TYPE xstring
      RAISING   zcx_sqlite_error.

    METHODS index_key
      IMPORTING is_table         TYPE zcl_sqlite_schema=>ty_table
                is_index         TYPE zcl_sqlite_schema=>ty_index
                it_values        TYPE zcl_sqlite_record=>ty_values
                iv_rowid         TYPE int8
      RETURNING VALUE(rt_values) TYPE zcl_sqlite_record=>ty_values
      RAISING   zcx_sqlite_error.

    METHODS from_storage_values
      IMPORTING is_table         TYPE zcl_sqlite_schema=>ty_table
                it_values        TYPE zcl_sqlite_record=>ty_values
      RETURNING VALUE(rt_values) TYPE zcl_sqlite_record=>ty_values.

    METHODS signature
      IMPORTING it_values           TYPE zcl_sqlite_record=>ty_values
      RETURNING VALUE(rv_signature) TYPE string
      RAISING   zcx_sqlite_error.

    METHODS data_to_hex
      IMPORTING iv_data        TYPE xstring
      RETURNING VALUE(rv_text) TYPE string
      RAISING   zcx_sqlite_error.

    METHODS column_value
      IMPORTING is_table        TYPE zcl_sqlite_schema=>ty_table
                iv_name         TYPE string
                it_values       TYPE zcl_sqlite_record=>ty_values
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value.

    METHODS index_has_column
      IMPORTING is_index        TYPE zcl_sqlite_schema=>ty_index
                iv_name         TYPE string
      RETURNING VALUE(rv_found) TYPE abap_bool.

    METHODS fail
      IMPORTING iv_message TYPE string
      RAISING   zcx_sqlite_error.
ENDCLASS.


CLASS zcl_sqlite_integrity IMPLEMENTATION.

  METHOD check.
    DATA lo_checker TYPE REF TO zcl_sqlite_integrity.

    lo_checker = NEW zcl_sqlite_integrity( ).
    lo_checker->run(
      io_pager  = io_pager
      io_schema = io_schema ).
    rt_errors = lo_checker->mt_errors.
  ENDMETHOD.

  METHOD run.
    DATA ls_header  TYPE zcl_sqlite_header=>ty_header.
    DATA lt_entries TYPE zcl_sqlite_catalog=>ty_entries.
    DATA ls_entry   TYPE zcl_sqlite_catalog=>ty_entry.
    DATA ls_table   TYPE zcl_sqlite_schema=>ty_table.
    DATA lo_error   TYPE REF TO zcx_sqlite_error.
    DATA lv_kind    TYPE c.
    DATA lv_page    TYPE i.

    mo_pager = io_pager.
    mo_schema = io_schema.

    ls_header = mo_pager->header( ).
    mv_page_count = mo_pager->page_count( ).
    mv_page_size = ls_header-page_size.
    mv_usable_size = mv_page_size - CONV i( ls_header-reserved_bytes ).

    IF mv_page_count < 1.
      add_error( 'database has no pages' ).
      RETURN.
    ENDIF.
    IF mv_usable_size < zcl_sqlite_btree=>c_min_usable_size.
      add_error( 'usable page size is too small' ).
      RETURN.
    ENDIF.

* Page 1 holds sqlite_schema. Walk it first so a damaged catalog is still
* reported as a page problem and not only as a failed catalog read.
    TRY.
        visit_btree(
          iv_page  = 1
          iv_kind  = c_kind_table
          iv_label = 'sqlite_schema' ).
      CATCH zcx_sqlite_error INTO lo_error.
        add_error( |sqlite_schema: { lo_error->message }| ).
    ENDTRY.

    TRY.
        lt_entries = zcl_sqlite_catalog=>read( mo_pager ).
      CATCH zcx_sqlite_error INTO lo_error.
        add_error( |sqlite_schema: { lo_error->message }| ).
    ENDTRY.

    LOOP AT lt_entries INTO ls_entry.
      IF ls_entry-type <> 'table' AND ls_entry-type <> 'index'.
        CONTINUE.
      ENDIF.
      IF ls_entry-rootpage < 1 OR ls_entry-rootpage > mv_page_count.
        add_error( |{ ls_entry-type } { ls_entry-name } has an invalid root page| ).
        CONTINUE.
      ENDIF.

      lv_page = ls_entry-rootpage.
      lv_kind = c_kind_table.
      IF ls_entry-type = 'index'.
        lv_kind = c_kind_index.
      ELSE.
        ls_table = mo_schema->table( ls_entry-name ).
        IF ls_table-without_rowid = abap_true.
          lv_kind = c_kind_index.
        ENDIF.
      ENDIF.

      TRY.
          visit_btree(
            iv_page  = lv_page
            iv_kind  = lv_kind
            iv_label = |{ ls_entry-type } { ls_entry-name }| ).
        CATCH zcx_sqlite_error INTO lo_error.
          add_error( |{ ls_entry-type } { ls_entry-name }: { lo_error->message }| ).
      ENDTRY.
    ENDLOOP.

    TRY.
        check_freelist( ).
      CATCH zcx_sqlite_error INTO lo_error.
        add_error( |freelist: { lo_error->message }| ).
    ENDTRY.

    TRY.
        check_ptrmap( ).
      CATCH zcx_sqlite_error INTO lo_error.
        add_error( |pointer map: { lo_error->message }| ).
    ENDTRY.

    LOOP AT mt_free INTO lv_page.
      READ TABLE mt_used TRANSPORTING NO FIELDS
        WITH TABLE KEY table_line = lv_page.
      IF sy-subrc = 0.
        add_error( |Page { lv_page } is both free and in use| ).
      ENDIF.
    ENDLOOP.

* Every page not reachable from a root and not on the freelist is orphaned.
    DO mv_page_count TIMES.
      lv_page = sy-index.
      IF lv_page = 1.
        CONTINUE.
      ENDIF.
      READ TABLE mt_used TRANSPORTING NO FIELDS
        WITH TABLE KEY table_line = lv_page.
      IF sy-subrc = 0.
        CONTINUE.
      ENDIF.
      READ TABLE mt_free TRANSPORTING NO FIELDS
        WITH TABLE KEY table_line = lv_page.
      IF sy-subrc = 0.
        CONTINUE.
      ENDIF.
      add_error( |Page { lv_page } is never used| ).
    ENDDO.

    check_indexes( ).
  ENDMETHOD.

  METHOD add_error.
    APPEND iv_message TO mt_errors.
  ENDMETHOD.

  METHOD mark_used.
    READ TABLE mt_used TRANSPORTING NO FIELDS
      WITH TABLE KEY table_line = iv_page.
    IF sy-subrc = 0.
      add_error( |Page { iv_page } is used more than once ({ iv_what })| ).
      RETURN.
    ENDIF.
    INSERT iv_page INTO TABLE mt_used.
  ENDMETHOD.

  METHOD visit_btree.
    DATA ls_raw  TYPE zcl_sqlite_pager=>ty_page.
    DATA ls_page TYPE zcl_sqlite_page=>ty_page.
    DATA lo_error TYPE REF TO zcx_sqlite_error.

    IF iv_page < 1 OR iv_page > mv_page_count.
      add_error( |{ iv_label }: page { iv_page } is outside the database| ).
      RETURN.
    ENDIF.

    READ TABLE mt_btree TRANSPORTING NO FIELDS
      WITH TABLE KEY table_line = iv_page.
    IF sy-subrc = 0.
      add_error( |{ iv_label }: page { iv_page } is used by more than one b-tree| ).
      RETURN.
    ENDIF.
    INSERT iv_page INTO TABLE mt_btree.
    mark_used(
      iv_page = iv_page
      iv_what = iv_label ).

    TRY.
        ls_raw = mo_pager->get_page( iv_page ).
        ls_page = zcl_sqlite_page=>parse(
          iv_data   = ls_raw-data
          iv_offset = ls_raw-btree_offset ).
      CATCH zcx_sqlite_error INTO lo_error.
        add_error( |{ iv_label }: page { iv_page }: { lo_error->message }| ).
        RETURN.
    ENDTRY.

    IF iv_kind = c_kind_table.
      IF ls_page-page_type <> zcl_sqlite_page=>c_table_leaf
          AND ls_page-page_type <> zcl_sqlite_page=>c_table_interior.
        add_error( |{ iv_label }: page { iv_page } is not a table page| ).
        RETURN.
      ENDIF.
    ELSEIF ls_page-page_type <> zcl_sqlite_page=>c_index_leaf
        AND ls_page-page_type <> zcl_sqlite_page=>c_index_interior.
      add_error( |{ iv_label }: page { iv_page } is not an index page| ).
      RETURN.
    ENDIF.

    TRY.
        check_page_ranges(
          is_page = ls_page
          is_raw  = ls_raw ).

        CASE ls_page-page_type.
          WHEN zcl_sqlite_page=>c_table_leaf.
            check_table_leaf(
              iv_page = iv_page
              is_raw  = ls_raw
              is_page = ls_page ).
          WHEN zcl_sqlite_page=>c_table_interior.
            check_table_interior(
              iv_page  = iv_page
              is_raw   = ls_raw
              is_page  = ls_page
              iv_kind  = iv_kind
              iv_label = iv_label ).
          WHEN zcl_sqlite_page=>c_index_leaf.
            check_index_leaf(
              iv_page = iv_page
              is_raw  = ls_raw
              is_page = ls_page ).
          WHEN zcl_sqlite_page=>c_index_interior.
            check_index_interior(
              iv_page  = iv_page
              is_raw   = ls_raw
              is_page  = ls_page
              iv_kind  = iv_kind
              iv_label = iv_label ).
        ENDCASE.
      CATCH zcx_sqlite_error INTO lo_error.
        add_error( |{ iv_label }: page { iv_page }: { lo_error->message }| ).
    ENDTRY.
  ENDMETHOD.

  METHOD check_table_leaf.
    DATA lv_cell_offset    TYPE i.
    DATA lv_payload_size   TYPE int8.
    DATA lv_rowid_offset   TYPE i.
    DATA lv_rowid          TYPE int8.
    DATA lv_payload_offset TYPE i.
    DATA lv_previous       TYPE int8.
    DATA lv_have_previous  TYPE abap_bool.

    LOOP AT is_page-cell_offsets INTO lv_cell_offset.
      TRY.
          lv_payload_size = zcl_sqlite_bytes=>read_varint(
            iv_data   = is_raw-data
            iv_offset = lv_cell_offset ).
          lv_rowid_offset = lv_cell_offset
            + zcl_sqlite_bytes=>varint_length(
              iv_data   = is_raw-data
              iv_offset = lv_cell_offset ).
          lv_rowid = zcl_sqlite_bytes=>read_varint(
            iv_data   = is_raw-data
            iv_offset = lv_rowid_offset ).
          lv_payload_offset = lv_rowid_offset
            + zcl_sqlite_bytes=>varint_length(
              iv_data   = is_raw-data
              iv_offset = lv_rowid_offset ).
        CATCH cx_sy_range_out_of_bounds.
          fail( 'table cell header is truncated' ).
      ENDTRY.

      IF lv_payload_size < 0.
        fail( 'table cell payload size is negative' ).
      ENDIF.
      IF lv_have_previous = abap_true AND lv_rowid <= lv_previous.
        fail( 'table rowids are not strictly increasing' ).
      ENDIF.
      lv_have_previous = abap_true.
      lv_previous = lv_rowid.

      check_payload(
        iv_page_data      = is_raw-data
        iv_payload_offset = lv_payload_offset
        iv_payload_size   = lv_payload_size
        iv_table_leaf     = abap_true ).
    ENDLOOP.
  ENDMETHOD.

  METHOD check_table_interior.
    DATA lv_cell_offset TYPE i.
    DATA lv_child       TYPE int8.
    DATA lv_rowid       TYPE int8.
    DATA lv_previous    TYPE int8.
    DATA lv_have_previous TYPE abap_bool.

    LOOP AT is_page-cell_offsets INTO lv_cell_offset.
      TRY.
          lv_child = zcl_sqlite_bytes=>read_u32(
            iv_data   = is_raw-data
            iv_offset = lv_cell_offset ).
          lv_rowid = zcl_sqlite_bytes=>read_varint(
            iv_data   = is_raw-data
            iv_offset = lv_cell_offset + 4 ).
        CATCH cx_sy_range_out_of_bounds.
          fail( 'table interior cell is truncated' ).
      ENDTRY.

      IF lv_child < 1 OR lv_child > mv_page_count.
        fail( 'table interior child page is outside the database' ).
      ENDIF.
      IF lv_have_previous = abap_true AND lv_rowid <= lv_previous.
        fail( 'table interior keys are not strictly increasing' ).
      ENDIF.
      lv_have_previous = abap_true.
      lv_previous = lv_rowid.

      visit_btree(
        iv_page  = CONV i( lv_child )
        iv_kind  = iv_kind
        iv_label = iv_label ).
    ENDLOOP.

    IF is_page-rightmost_pointer < 1
        OR is_page-rightmost_pointer > mv_page_count.
      fail( 'table right-most child page is outside the database' ).
    ENDIF.
    visit_btree(
      iv_page  = is_page-rightmost_pointer
      iv_kind  = iv_kind
      iv_label = iv_label ).
  ENDMETHOD.

  METHOD check_index_leaf.
    DATA lv_cell_offset    TYPE i.
    DATA lv_payload_size   TYPE int8.
    DATA lv_payload_offset TYPE i.
    DATA lt_values         TYPE zcl_sqlite_record=>ty_values.

    LOOP AT is_page-cell_offsets INTO lv_cell_offset.
      TRY.
          lv_payload_size = zcl_sqlite_bytes=>read_varint(
            iv_data   = is_raw-data
            iv_offset = lv_cell_offset ).
          lv_payload_offset = lv_cell_offset
            + zcl_sqlite_bytes=>varint_length(
              iv_data   = is_raw-data
              iv_offset = lv_cell_offset ).
        CATCH cx_sy_range_out_of_bounds.
          fail( 'index cell header is truncated' ).
      ENDTRY.

      IF lv_payload_size < 0.
        fail( 'index cell payload size is negative' ).
      ENDIF.

      lt_values = check_payload(
        iv_page_data      = is_raw-data
        iv_payload_offset = lv_payload_offset
        iv_payload_size   = lv_payload_size
        iv_table_leaf     = abap_false ).
      IF mv_text_invalid = abap_false AND lines( lt_values ) = 0.
        fail( 'index entry has no values' ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD check_index_interior.
    DATA lv_cell_offset    TYPE i.
    DATA lv_child          TYPE int8.
    DATA lv_payload_size   TYPE int8.
    DATA lv_payload_offset TYPE i.
    DATA lt_values         TYPE zcl_sqlite_record=>ty_values.

    LOOP AT is_page-cell_offsets INTO lv_cell_offset.
      TRY.
          lv_child = zcl_sqlite_bytes=>read_u32(
            iv_data   = is_raw-data
            iv_offset = lv_cell_offset ).
          lv_payload_size = zcl_sqlite_bytes=>read_varint(
            iv_data   = is_raw-data
            iv_offset = lv_cell_offset + 4 ).
          lv_payload_offset = lv_cell_offset + 4
            + zcl_sqlite_bytes=>varint_length(
              iv_data   = is_raw-data
              iv_offset = lv_cell_offset + 4 ).
        CATCH cx_sy_range_out_of_bounds.
          fail( 'index interior cell is truncated' ).
      ENDTRY.

      IF lv_child < 1 OR lv_child > mv_page_count.
        fail( 'index interior child page is outside the database' ).
      ENDIF.
      IF lv_payload_size < 0.
        fail( 'index interior payload size is negative' ).
      ENDIF.

      lt_values = check_payload(
        iv_page_data      = is_raw-data
        iv_payload_offset = lv_payload_offset
        iv_payload_size   = lv_payload_size
        iv_table_leaf     = abap_false ).
      IF mv_text_invalid = abap_false AND lines( lt_values ) = 0.
        fail( 'index entry has no values' ).
      ENDIF.

      visit_btree(
        iv_page  = CONV i( lv_child )
        iv_kind  = iv_kind
        iv_label = iv_label ).
    ENDLOOP.

    IF is_page-rightmost_pointer < 1
        OR is_page-rightmost_pointer > mv_page_count.
      fail( 'index right-most child page is outside the database' ).
    ENDIF.
    visit_btree(
      iv_page  = is_page-rightmost_pointer
      iv_kind  = iv_kind
      iv_label = iv_label ).
  ENDMETHOD.

  METHOD check_payload.
    DATA lv_local_size    TYPE int8.
    DATA lv_local_length  TYPE i.
    DATA lv_pointer_offset TYPE i.
    DATA lv_first_page    TYPE int8.

    lv_local_size = zcl_sqlite_btree=>local_payload_size(
      iv_payload_size = iv_payload_size
      iv_usable_size  = mv_usable_size
      iv_table_leaf   = iv_table_leaf ).
    lv_local_length = lv_local_size.

    IF iv_payload_offset < 0
        OR iv_payload_offset + lv_local_length > xstrlen( iv_page_data ).
      fail( 'local payload is truncated' ).
    ENDIF.

    IF iv_payload_size > lv_local_size.
      lv_pointer_offset = iv_payload_offset + lv_local_length.
      IF lv_pointer_offset + 4 > xstrlen( iv_page_data ).
        fail( 'overflow page pointer is truncated' ).
      ENDIF.
      TRY.
          lv_first_page = zcl_sqlite_bytes=>read_u32(
            iv_data   = iv_page_data
            iv_offset = lv_pointer_offset ).
        CATCH cx_sy_range_out_of_bounds.
          fail( 'overflow page pointer is truncated' ).
      ENDTRY.
      check_overflow_chain(
        iv_first_page = lv_first_page
        iv_remaining  = iv_payload_size - lv_local_size ).
    ENDIF.

    mv_text_invalid = abap_false.
    TRY.
        rt_values = zcl_sqlite_record=>decode(
          zcl_sqlite_btree=>read_payload(
            io_pager          = mo_pager
            iv_page_data      = iv_page_data
            iv_payload_offset = iv_payload_offset
            iv_payload_size   = iv_payload_size
            iv_usable_size    = mv_usable_size
            iv_table_leaf     = iv_table_leaf ) ).
      CATCH zcx_sqlite_error INTO DATA(lo_error).
* SQLite's integrity_check does not validate the text encoding of records.
        IF lo_error->message = 'record text is not valid UTF-8'.
          mv_text_invalid = abap_true.
          RETURN.
        ENDIF.
        RAISE EXCEPTION lo_error.
    ENDTRY.
  ENDMETHOD.

  METHOD check_overflow_chain.
    DATA lv_page       TYPE int8.
    DATA lv_remaining  TYPE int8.
    DATA lv_iterations TYPE i.
    DATA lv_next       TYPE int8.
    DATA lv_raw        TYPE zcl_sqlite_pager=>ty_page.
    DATA lv_chunk      TYPE int8.

    lv_page = iv_first_page.
    lv_remaining = iv_remaining.

    WHILE lv_remaining > 0.
      lv_iterations = lv_iterations + 1.
      IF lv_iterations > mv_page_count.
        fail( 'overflow chain is too long' ).
      ENDIF.
      IF lv_page < 1 OR lv_page > mv_page_count.
        fail( 'overflow page is outside the database' ).
      ENDIF.

      mark_used(
        iv_page = CONV i( lv_page )
        iv_what = 'overflow page' ).
      lv_raw = mo_pager->get_page( CONV i( lv_page ) ).
      IF xstrlen( lv_raw-data ) < mv_usable_size.
        fail( 'overflow page is shorter than the usable page size' ).
      ENDIF.

      TRY.
          lv_next = zcl_sqlite_bytes=>read_u32(
            iv_data   = lv_raw-data
            iv_offset = 0 ).
        CATCH cx_sy_range_out_of_bounds.
          fail( 'overflow page pointer is truncated' ).
      ENDTRY.

      lv_chunk = mv_usable_size - 4.
      IF lv_remaining <= lv_chunk.
        lv_remaining = 0.
        IF lv_next <> 0.
          fail( 'overflow chain is longer than the payload' ).
        ENDIF.
      ELSE.
        lv_remaining = lv_remaining - lv_chunk.
      ENDIF.
      lv_page = lv_next.
    ENDWHILE.
  ENDMETHOD.

  METHOD check_page_ranges.
    DATA lt_ranges      TYPE ty_ranges.
    DATA ls_freeblock   TYPE zcl_sqlite_page=>ty_freeblock.
    DATA lv_offset      TYPE i.
    DATA lv_payload_size TYPE int8.
    DATA lv_varint_size TYPE i.
    DATA lv_rowid_size  TYPE i.
    DATA lv_local_size  TYPE int8.
    DATA lv_length      TYPE i.

    IF is_page-fragmented_free_bytes > 3.
      fail( 'fragmented free byte count is invalid' ).
    ENDIF.

    LOOP AT is_page-freeblocks INTO ls_freeblock.
      add_range(
        EXPORTING
          iv_start  = ls_freeblock-offset
          iv_size   = ls_freeblock-size
          iv_what   = 'freeblock'
        CHANGING
          ct_ranges = lt_ranges ).
    ENDLOOP.

    LOOP AT is_page-cell_offsets INTO lv_offset.
      CLEAR: lv_payload_size, lv_varint_size, lv_rowid_size, lv_local_size.
      TRY.
          CASE is_page-page_type.
            WHEN zcl_sqlite_page=>c_table_leaf.
              lv_payload_size = zcl_sqlite_bytes=>read_varint(
                iv_data   = is_raw-data
                iv_offset = lv_offset ).
              lv_varint_size = zcl_sqlite_bytes=>varint_length(
                iv_data   = is_raw-data
                iv_offset = lv_offset ).
              lv_rowid_size = zcl_sqlite_bytes=>varint_length(
                iv_data   = is_raw-data
                iv_offset = lv_offset + lv_varint_size ).
              lv_length = lv_varint_size + lv_rowid_size.
            WHEN zcl_sqlite_page=>c_table_interior.
              lv_varint_size = zcl_sqlite_bytes=>varint_length(
                iv_data   = is_raw-data
                iv_offset = lv_offset + 4 ).
              lv_length = 4 + lv_varint_size.
            WHEN zcl_sqlite_page=>c_index_leaf.
              lv_payload_size = zcl_sqlite_bytes=>read_varint(
                iv_data   = is_raw-data
                iv_offset = lv_offset ).
              lv_varint_size = zcl_sqlite_bytes=>varint_length(
                iv_data   = is_raw-data
                iv_offset = lv_offset ).
              lv_length = lv_varint_size.
            WHEN zcl_sqlite_page=>c_index_interior.
              lv_payload_size = zcl_sqlite_bytes=>read_varint(
                iv_data   = is_raw-data
                iv_offset = lv_offset + 4 ).
              lv_varint_size = zcl_sqlite_bytes=>varint_length(
                iv_data   = is_raw-data
                iv_offset = lv_offset + 4 ).
              lv_length = 4 + lv_varint_size.
            WHEN OTHERS.
              fail( 'unknown b-tree page type' ).
          ENDCASE.
        CATCH cx_sy_range_out_of_bounds.
          fail( 'b-tree cell header is truncated' ).
      ENDTRY.

      IF lv_payload_size < 0.
        fail( 'b-tree cell payload size is negative' ).
      ENDIF.
      IF lv_payload_size > 0
          OR is_page-page_type = zcl_sqlite_page=>c_table_leaf
          OR is_page-page_type = zcl_sqlite_page=>c_index_leaf
          OR is_page-page_type = zcl_sqlite_page=>c_index_interior.
        lv_local_size = zcl_sqlite_btree=>local_payload_size(
          iv_payload_size = lv_payload_size
          iv_usable_size  = mv_usable_size
          iv_table_leaf   = boolc(
            is_page-page_type = zcl_sqlite_page=>c_table_leaf ) ).
        lv_length = lv_length + lv_local_size.
        IF lv_payload_size > lv_local_size.
          lv_length = lv_length + 4.
        ENDIF.
      ENDIF.

      add_range(
        EXPORTING
          iv_start  = lv_offset
          iv_size   = lv_length
          iv_what   = 'cell'
        CHANGING
          ct_ranges = lt_ranges ).
    ENDLOOP.
  ENDMETHOD.

  METHOD add_range.
    DATA ls_range TYPE ty_range.

    IF iv_start < 0 OR iv_size < 0
        OR iv_start + iv_size > mv_usable_size.
      fail( 'cell or freeblock extends into the reserved area' ).
    ENDIF.

    LOOP AT ct_ranges INTO ls_range.
      IF iv_start < ls_range-start + ls_range-size
          AND ls_range-start < iv_start + iv_size.
        fail( |multiple uses for byte { iv_start } of the page| ).
      ENDIF.
    ENDLOOP.

    APPEND VALUE #(
      start = iv_start
      size  = iv_size
      what  = iv_what ) TO ct_ranges.
  ENDMETHOD.

  METHOD check_freelist.
    DATA ls_header    TYPE zcl_sqlite_header=>ty_header.
    DATA lv_trunk     TYPE int8.
    DATA lv_leaves    TYPE int8.
    DATA lv_leaf      TYPE int8.
    DATA lv_next      TYPE int8.
    DATA lv_index     TYPE i.
    DATA lv_iterations TYPE i.
    DATA lv_total     TYPE int8.
    DATA lv_max       TYPE int8.
    DATA lv_raw       TYPE zcl_sqlite_pager=>ty_page.

    ls_header = mo_pager->header( ).
    lv_trunk = ls_header-freelist_trunk.
    lv_max = ( mv_page_size - CONV i( ls_header-reserved_bytes ) ) DIV 4 - 2.

    WHILE lv_trunk <> 0.
      lv_iterations = lv_iterations + 1.
      IF lv_iterations > mv_page_count.
        fail( 'freelist trunk chain contains a cycle' ).
      ENDIF.
      check_free_page_number( CONV i( lv_trunk ) ).
      READ TABLE mt_free TRANSPORTING NO FIELDS
        WITH TABLE KEY table_line = CONV i( lv_trunk ).
      IF sy-subrc = 0.
        fail( 'freelist contains a page more than once' ).
      ENDIF.
      INSERT CONV i( lv_trunk ) INTO TABLE mt_free.
      lv_total = lv_total + 1.

      lv_raw = mo_pager->get_page( CONV i( lv_trunk ) ).
      TRY.
          lv_leaves = zcl_sqlite_bytes=>read_u32(
            iv_data   = lv_raw-data
            iv_offset = 4 ).
          lv_next = zcl_sqlite_bytes=>read_u32(
            iv_data   = lv_raw-data
            iv_offset = 0 ).
        CATCH cx_sy_range_out_of_bounds.
          fail( 'freelist page is truncated' ).
      ENDTRY.
      IF lv_leaves < 0 OR lv_leaves > lv_max.
        fail( 'freelist trunk leaf count is invalid' ).
      ENDIF.

      lv_index = 0.
      WHILE lv_index < lv_leaves.
        TRY.
            lv_leaf = zcl_sqlite_bytes=>read_u32(
              iv_data   = lv_raw-data
              iv_offset = 8 + lv_index * 4 ).
          CATCH cx_sy_range_out_of_bounds.
            fail( 'freelist leaf array is truncated' ).
        ENDTRY.
        check_free_page_number( CONV i( lv_leaf ) ).
        READ TABLE mt_free TRANSPORTING NO FIELDS
          WITH TABLE KEY table_line = CONV i( lv_leaf ).
        IF sy-subrc = 0.
          fail( 'freelist contains a page more than once' ).
        ENDIF.
        INSERT CONV i( lv_leaf ) INTO TABLE mt_free.
        lv_total = lv_total + 1.
        lv_index = lv_index + 1.
      ENDWHILE.

      lv_trunk = lv_next.
    ENDWHILE.

    IF lv_total <> ls_header-freelist_pages.
      add_error( |freelist page count is { lv_total }, header says { ls_header-freelist_pages }| ).
    ENDIF.
  ENDMETHOD.

  METHOD check_ptrmap.
    DATA ls_header TYPE zcl_sqlite_header=>ty_header.
    DATA ls_raw    TYPE zcl_sqlite_pager=>ty_page.
    DATA lv_ptrmap TYPE i.
    DATA lv_stride TYPE i.
    DATA lv_entries TYPE i.
    DATA lv_index  TYPE i.
    DATA lv_page   TYPE i.
    DATA lv_offset TYPE i.
    DATA lv_type   TYPE int8.
    DATA lv_parent TYPE int8.

    ls_header = mo_pager->header( ).
    IF ls_header-largest_root_page = 0.
      RETURN.
    ENDIF.

* Auto-vacuum databases reserve one pointer-map page every usable_size/5+1
* pages. Nothing in the b-tree or freelist points at those pages.
    lv_stride = mv_usable_size DIV 5 + 1.
    lv_entries = mv_usable_size DIV 5.
    lv_ptrmap = 2.
    WHILE lv_ptrmap <= mv_page_count.
      mark_used(
        iv_page = lv_ptrmap
        iv_what = 'pointer map page' ).
      ls_raw = mo_pager->get_page( lv_ptrmap ).

      lv_index = 0.
      WHILE lv_index < lv_entries.
        lv_page = lv_ptrmap + 1 + lv_index.
        IF lv_page > mv_page_count.
          EXIT.
        ENDIF.
        lv_offset = lv_index * 5.
        TRY.
            lv_type = zcl_sqlite_bytes=>read_u8(
              iv_data   = ls_raw-data
              iv_offset = lv_offset ).
            lv_parent = zcl_sqlite_bytes=>read_u32(
              iv_data   = ls_raw-data
              iv_offset = lv_offset + 1 ).
          CATCH cx_sy_range_out_of_bounds.
            fail( 'pointer map page is truncated' ).
        ENDTRY.

        IF lv_type < 1 OR lv_type > 5.
          fail( |bad pointer map entry for page { lv_page }| ).
        ENDIF.
        IF lv_parent < 0 OR lv_parent > mv_page_count.
          fail( |pointer map parent for page { lv_page } is invalid| ).
        ENDIF.
        IF ( lv_type = 1 OR lv_type = 2 ) AND lv_parent <> 0.
          fail( |pointer map parent for page { lv_page } is invalid| ).
        ENDIF.

        READ TABLE mt_free TRANSPORTING NO FIELDS
          WITH TABLE KEY table_line = lv_page.
        IF sy-subrc = 0 AND lv_type <> 2.
          fail( |free page { lv_page } has the wrong pointer map type| ).
        ENDIF.
        READ TABLE mt_used TRANSPORTING NO FIELDS
          WITH TABLE KEY table_line = lv_page.
        IF sy-subrc = 0 AND lv_type = 2.
          fail( |used page { lv_page } is marked free in the pointer map| ).
        ENDIF.

        lv_index = lv_index + 1.
      ENDWHILE.

      lv_ptrmap = lv_ptrmap + lv_stride.
    ENDWHILE.
  ENDMETHOD.

  METHOD check_free_page_number.
    IF iv_page < 2 OR iv_page > mv_page_count.
      fail( 'freelist page number is outside the database' ).
    ENDIF.
  ENDMETHOD.

  METHOD check_indexes.
    DATA lt_indexes TYPE zcl_sqlite_schema=>ty_indexes.
    DATA ls_index   TYPE zcl_sqlite_schema=>ty_index.
    DATA ls_table   TYPE zcl_sqlite_schema=>ty_table.
    DATA lo_error   TYPE REF TO zcx_sqlite_error.

    lt_indexes = mo_schema->indexes( ).
    LOOP AT lt_indexes INTO ls_index.
      IF ls_index-rootpage <= 0.
        add_error( |index { ls_index-name } has no root page| ).
        CONTINUE.
      ENDIF.

      ls_table = mo_schema->table( ls_index-tbl_name ).
      IF ls_table-name IS INITIAL.
* internal tables such as sqlite_sequence do not appear in the schema
        CONTINUE.
      ENDIF.

      TRY.
          check_index(
            is_table = ls_table
            is_index = ls_index ).
        CATCH zcx_sqlite_error INTO lo_error.
          add_error( |index { ls_index-name }: { lo_error->message }| ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD check_index.
    DATA lt_expected TYPE ty_signatures.
    DATA lt_actual   TYPE ty_signatures.
    DATA ls_column   TYPE zcl_sqlite_schema=>ty_index_column.
    DATA lv_index    TYPE i.
    DATA lv_expected TYPE string.
    DATA lv_actual   TYPE string.
    DATA lo_error    TYPE REF TO zcx_sqlite_error.

    IF is_index-partial = abap_true.
      RETURN.
    ENDIF.
    LOOP AT is_index-columns INTO ls_column.
      IF ls_column-cid < 0.
* expression indexes are not part of the supported feature set
        RETURN.
      ENDIF.
    ENDLOOP.

    TRY.
        lt_expected = expected_index_signatures(
          is_table = is_table
          is_index = is_index ).
        lt_actual = actual_index_signatures( is_index ).
      CATCH zcx_sqlite_error INTO lo_error.
* SQLite's integrity_check does not validate the text encoding of records.
        IF lo_error->message = 'record text is not valid UTF-8'.
          RETURN.
        ENDIF.
        RAISE EXCEPTION lo_error.
    ENDTRY.

    SORT lt_expected.
    SORT lt_actual.
    IF lines( lt_expected ) <> lines( lt_actual ).
      add_error( |wrong number of entries in index { is_index-name }| ).
      RETURN.
    ENDIF.

    LOOP AT lt_expected INTO lv_expected.
      lv_index = sy-tabix.
      READ TABLE lt_actual INTO lv_actual INDEX lv_index.
      IF sy-subrc <> 0 OR lv_expected <> lv_actual.
        add_error( |index { is_index-name } does not match its table| ).
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD expected_index_signatures.
    DATA lo_cursor       TYPE REF TO zcl_sqlite_cursor.
    DATA lo_index_cursor TYPE REF TO zcl_sqlite_index_cursor.
    DATA lt_values       TYPE zcl_sqlite_record=>ty_values.
    DATA lt_key          TYPE zcl_sqlite_record=>ty_values.

    IF is_table-without_rowid = abap_true.
      lo_index_cursor = NEW zcl_sqlite_index_cursor(
        io_pager     = mo_pager
        iv_root_page = CONV i( is_table-rootpage ) ).
      IF lo_index_cursor->first( ) = abap_false.
        RETURN.
      ENDIF.
      DO.
        lt_values = from_storage_values(
          is_table  = is_table
          it_values = lo_index_cursor->values( ) ).
        lt_key = index_key(
          is_table  = is_table
          is_index  = is_index
          it_values = lt_values
          iv_rowid  = 0 ).
        APPEND signature( lt_key ) TO rt_signatures.
        IF lo_index_cursor->next( ) = abap_false.
          EXIT.
        ENDIF.
      ENDDO.
      RETURN.
    ENDIF.

    lo_cursor = NEW zcl_sqlite_cursor(
      io_pager     = mo_pager
      iv_root_page = CONV i( is_table-rootpage ) ).
    IF lo_cursor->first( ) = abap_false.
      RETURN.
    ENDIF.
    DO.
      lt_values = lo_cursor->values( ).
      lt_key = index_key(
        is_table  = is_table
        is_index  = is_index
        it_values = lt_values
        iv_rowid  = lo_cursor->rowid( ) ).
      APPEND signature( lt_key ) TO rt_signatures.
      IF lo_cursor->next( ) = abap_false.
        EXIT.
      ENDIF.
    ENDDO.
  ENDMETHOD.

  METHOD actual_index_signatures.
    DATA lt_seen TYPE ty_pages.

    collect_index_payloads(
      EXPORTING
        iv_page       = CONV i( is_index-rootpage )
      CHANGING
        ct_seen       = lt_seen
        ct_signatures = rt_signatures ).
  ENDMETHOD.

  METHOD collect_index_payloads.
    DATA ls_raw           TYPE zcl_sqlite_pager=>ty_page.
    DATA ls_page          TYPE zcl_sqlite_page=>ty_page.
    DATA lv_cell_offset   TYPE i.
    DATA lv_child         TYPE int8.
    DATA lv_payload_size  TYPE int8.
    DATA lv_payload_offset TYPE i.
    DATA lv_payload       TYPE xstring.

    IF iv_page < 1 OR iv_page > mv_page_count.
      fail( 'index page is outside the database' ).
    ENDIF.
    READ TABLE ct_seen TRANSPORTING NO FIELDS
      WITH TABLE KEY table_line = iv_page.
    IF sy-subrc = 0.
      fail( 'index b-tree contains a cycle' ).
    ENDIF.
    INSERT iv_page INTO TABLE ct_seen.

    ls_raw = mo_pager->get_page( iv_page ).
    ls_page = zcl_sqlite_page=>parse(
      iv_data   = ls_raw-data
      iv_offset = ls_raw-btree_offset ).

    CASE ls_page-page_type.
      WHEN zcl_sqlite_page=>c_index_leaf.
        LOOP AT ls_page-cell_offsets INTO lv_cell_offset.
          TRY.
              lv_payload_size = zcl_sqlite_bytes=>read_varint(
                iv_data   = ls_raw-data
                iv_offset = lv_cell_offset ).
              lv_payload_offset = lv_cell_offset
                + zcl_sqlite_bytes=>varint_length(
                  iv_data   = ls_raw-data
                  iv_offset = lv_cell_offset ).
            CATCH cx_sy_range_out_of_bounds.
              fail( 'index cell header is truncated' ).
          ENDTRY.
          lv_payload = read_raw_payload(
            iv_page_data      = ls_raw-data
            iv_payload_offset = lv_payload_offset
            iv_payload_size   = lv_payload_size ).
          APPEND data_to_hex( lv_payload ) TO ct_signatures.
        ENDLOOP.

      WHEN zcl_sqlite_page=>c_index_interior.
        LOOP AT ls_page-cell_offsets INTO lv_cell_offset.
          TRY.
              lv_child = zcl_sqlite_bytes=>read_u32(
                iv_data   = ls_raw-data
                iv_offset = lv_cell_offset ).
              lv_payload_size = zcl_sqlite_bytes=>read_varint(
                iv_data   = ls_raw-data
                iv_offset = lv_cell_offset + 4 ).
              lv_payload_offset = lv_cell_offset + 4
                + zcl_sqlite_bytes=>varint_length(
                  iv_data   = ls_raw-data
                  iv_offset = lv_cell_offset + 4 ).
            CATCH cx_sy_range_out_of_bounds.
              fail( 'index interior cell is truncated' ).
          ENDTRY.
          lv_payload = read_raw_payload(
            iv_page_data      = ls_raw-data
            iv_payload_offset = lv_payload_offset
            iv_payload_size   = lv_payload_size ).
          APPEND data_to_hex( lv_payload ) TO ct_signatures.
          collect_index_payloads(
            EXPORTING
              iv_page       = CONV i( lv_child )
            CHANGING
              ct_seen       = ct_seen
              ct_signatures = ct_signatures ).
        ENDLOOP.
        collect_index_payloads(
          EXPORTING
            iv_page       = ls_page-rightmost_pointer
          CHANGING
            ct_seen       = ct_seen
            ct_signatures = ct_signatures ).

      WHEN OTHERS.
        fail( 'index b-tree contains a non-index page' ).
    ENDCASE.
  ENDMETHOD.

  METHOD read_raw_payload.
    DATA lv_local_size   TYPE int8.
    DATA lv_local_length TYPE i.
    DATA lv_pointer_offset TYPE i.

    lv_local_size = zcl_sqlite_btree=>local_payload_size(
      iv_payload_size = iv_payload_size
      iv_usable_size  = mv_usable_size
      iv_table_leaf   = abap_false ).
    lv_local_length = lv_local_size.
    IF iv_payload_offset < 0
        OR iv_payload_offset + lv_local_length > xstrlen( iv_page_data ).
      fail( 'local payload is truncated' ).
    ENDIF.
    lv_pointer_offset = iv_payload_offset + lv_local_length.
    IF iv_payload_size > lv_local_size
        AND lv_pointer_offset + 4 > xstrlen( iv_page_data ).
      fail( 'overflow page pointer is truncated' ).
    ENDIF.

    rv_payload = zcl_sqlite_btree=>read_payload(
      io_pager          = mo_pager
      iv_page_data      = iv_page_data
      iv_payload_offset = iv_payload_offset
      iv_payload_size   = iv_payload_size
      iv_usable_size    = mv_usable_size
      iv_table_leaf     = abap_false ).
  ENDMETHOD.

  METHOD index_key.
    DATA ls_index_column TYPE zcl_sqlite_schema=>ty_index_column.
    DATA ls_column       TYPE zcl_sqlite_schema=>ty_column.
    DATA lo_value        TYPE REF TO zcl_sqlite_value.
    DATA lv_found        TYPE abap_bool.
    DATA lv_name         TYPE string.

    LOOP AT is_index-columns INTO ls_index_column.
      CLEAR: lo_value, lv_found.
      lv_name = to_upper( ls_index_column-name ).

      LOOP AT is_table-columns INTO ls_column.
        IF to_upper( ls_column-name ) = lv_name.
          READ TABLE it_values INTO lo_value INDEX ls_column-cid + 1.
          IF sy-subrc <> 0.
            lo_value = zcl_sqlite_value=>null( ).
          ENDIF.
          IF ls_column-rowid_alias = abap_true.
            lo_value = zcl_sqlite_value=>integer( iv_rowid ).
          ENDIF.
          lv_found = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.

      IF lv_found = abap_false.
        IF lv_name = 'ROWID' OR lv_name = '_ROWID_' OR lv_name = 'OID'.
          lo_value = zcl_sqlite_value=>integer( iv_rowid ).
        ELSE.
          fail( |index column { ls_index_column-name } is missing| ).
        ENDIF.
      ENDIF.
      APPEND lo_value TO rt_values.
    ENDLOOP.

    IF is_table-without_rowid = abap_true.
      LOOP AT is_table-pk_columns INTO lv_name.
        IF index_has_column(
             is_index = is_index
             iv_name  = lv_name ) = abap_false.
          APPEND column_value(
            is_table  = is_table
            iv_name   = lv_name
            it_values = it_values ) TO rt_values.
        ENDIF.
      ENDLOOP.
      RETURN.
    ENDIF.

    APPEND zcl_sqlite_value=>integer( iv_rowid ) TO rt_values.
  ENDMETHOD.

  METHOD from_storage_values.
    DATA lv_name         TYPE string.
    DATA ls_column       TYPE zcl_sqlite_schema=>ty_column.
    DATA lo_value        TYPE REF TO zcl_sqlite_value.
    DATA lv_stored_index TYPE i.
    DATA lv_is_pk        TYPE abap_bool.

    DO lines( is_table-columns ) TIMES.
      APPEND zcl_sqlite_value=>null( ) TO rt_values.
    ENDDO.

    LOOP AT is_table-pk_columns INTO lv_name.
      lv_stored_index = lv_stored_index + 1.
      READ TABLE it_values INTO lo_value INDEX lv_stored_index.
      IF sy-subrc <> 0.
        lo_value = zcl_sqlite_value=>null( ).
      ENDIF.
      LOOP AT is_table-columns INTO ls_column.
        IF to_upper( ls_column-name ) = to_upper( lv_name ).
          MODIFY rt_values FROM lo_value INDEX ls_column-cid + 1.
          EXIT.
        ENDIF.
      ENDLOOP.
    ENDLOOP.

    LOOP AT is_table-columns INTO ls_column.
      lv_is_pk = abap_false.
      LOOP AT is_table-pk_columns INTO lv_name.
        IF to_upper( lv_name ) = to_upper( ls_column-name ).
          lv_is_pk = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF lv_is_pk = abap_true.
        CONTINUE.
      ENDIF.

      lv_stored_index = lv_stored_index + 1.
      READ TABLE it_values INTO lo_value INDEX lv_stored_index.
      IF sy-subrc <> 0.
        lo_value = zcl_sqlite_value=>null( ).
      ENDIF.
      MODIFY rt_values FROM lo_value INDEX ls_column-cid + 1.
    ENDLOOP.
  ENDMETHOD.

  METHOD signature.
    rv_signature = data_to_hex( zcl_sqlite_record=>encode( it_values ) ).
  ENDMETHOD.

  METHOD data_to_hex.
    DATA lv_offset TYPE i.
    DATA lv_byte   TYPE int8.
    DATA lv_high   TYPE i.
    DATA lv_low    TYPE i.

    DO xstrlen( iv_data ) TIMES.
      lv_offset = sy-index - 1.
      TRY.
          lv_byte = zcl_sqlite_bytes=>read_u8(
            iv_data   = iv_data
            iv_offset = lv_offset ).
        CATCH cx_sy_range_out_of_bounds.
          fail( 'could not encode a value signature' ).
      ENDTRY.
      lv_high = lv_byte DIV 16.
      lv_low = lv_byte MOD 16.
      rv_text = rv_text
        && substring(
          val = c_hex_digits
          off = lv_high
          len = 1 )
        && substring(
          val = c_hex_digits
          off = lv_low
          len = 1 ).
    ENDDO.
  ENDMETHOD.

  METHOD column_value.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.

    ro_value = zcl_sqlite_value=>null( ).
    LOOP AT is_table-columns INTO ls_column.
      IF to_upper( ls_column-name ) = to_upper( iv_name ).
        READ TABLE it_values INTO ro_value INDEX ls_column-cid + 1.
        IF sy-subrc <> 0.
          ro_value = zcl_sqlite_value=>null( ).
        ENDIF.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD index_has_column.
    DATA ls_index_column TYPE zcl_sqlite_schema=>ty_index_column.

    LOOP AT is_index-columns INTO ls_index_column.
      IF to_upper( ls_index_column-name ) = to_upper( iv_name ).
        rv_found = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD fail.
    RAISE EXCEPTION TYPE zcx_sqlite_error
      EXPORTING
        iv_code    = zcx_sqlite_error=>sqlite_corrupt
        iv_message = iv_message.
  ENDMETHOD.

ENDCLASS.
