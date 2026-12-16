* Sorts the rows of a child operator by one or more SQL ORDER BY terms.
* The sort is stable, so equal keys keep the child operator's row order.
* Large inputs are written as sorted runs to temporary VFS files and merged,
* so the sort only keeps one buffer of rows in memory at a time.
CLASS zcl_sqlite_sort DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_sqlite_operator.

    CONSTANTS c_default_buffer_rows TYPE i VALUE 5000.
    CONSTANTS c_merge_fan_in TYPE i VALUE 16.

    TYPES: BEGIN OF ty_term,
             position  TYPE i,
             direction TYPE string,
             nulls     TYPE string,
             collation TYPE string,
           END OF ty_term.
    TYPES ty_terms TYPE STANDARD TABLE OF ty_term WITH DEFAULT KEY.

    METHODS constructor
      IMPORTING io_source      TYPE REF TO zif_sqlite_operator
                it_terms       TYPE ty_terms
                io_vfs         TYPE REF TO zif_sqlite_vfs OPTIONAL
                iv_buffer_rows TYPE i OPTIONAL.

    METHODS spilled
      RETURNING VALUE(rv_spilled) TYPE abap_bool.

    METHODS run_count
      RETURNING VALUE(rv_count) TYPE i.

  PRIVATE SECTION.
    TYPES ty_values TYPE zcl_sqlite_row=>ty_values.

    TYPES: BEGIN OF ty_sort_row,
             row      TYPE REF TO zcl_sqlite_row,
             keys     TYPE ty_values,
             sequence TYPE int8,
           END OF ty_sort_row.
    TYPES ty_sort_rows TYPE STANDARD TABLE OF ty_sort_row WITH DEFAULT KEY.

    TYPES: BEGIN OF ty_run,
             name          TYPE string,
             file          TYPE REF TO zif_sqlite_file,
             size          TYPE i,
             offset        TYPE i,
             buffer        TYPE xstring,
             buffer_offset TYPE i,
             buffer_length TYPE i,
           END OF ty_run,
           ty_runs TYPE STANDARD TABLE OF ty_run WITH DEFAULT KEY.

    TYPES: BEGIN OF ty_merge_entry,
             run     TYPE ty_run,
             row     TYPE ty_sort_row,
             has_row TYPE abap_bool,
           END OF ty_merge_entry,
           ty_merge_entries TYPE STANDARD TABLE OF ty_merge_entry WITH DEFAULT KEY.

    CONSTANTS c_read_buffer_size TYPE i VALUE 65536.
    CONSTANTS c_write_chunk_size TYPE i VALUE 1048576.
    CONSTANTS c_record_header_size TYPE i VALUE 12.

    CLASS-DATA gv_next_sort TYPE i.

    DATA mo_source      TYPE REF TO zif_sqlite_operator.
    DATA mt_terms       TYPE ty_terms.
    DATA mo_vfs         TYPE REF TO zif_sqlite_vfs.
    DATA mv_buffer_rows TYPE i.
    DATA mv_sequence    TYPE int8.
    DATA mv_spilled     TYPE abap_bool.
    DATA mv_run_count   TYPE i.
    DATA mv_temp_prefix TYPE string.
    DATA mv_external    TYPE abap_bool.
    DATA mt_rows        TYPE ty_sort_rows.
    DATA mt_buffer      TYPE ty_sort_rows.
    DATA mt_runs        TYPE ty_runs.
    DATA mt_merge       TYPE ty_merge_entries.
    DATA mt_template    TYPE zcl_sqlite_row=>ty_cells.
    DATA mv_index       TYPE i.
    DATA mo_row         TYPE REF TO zcl_sqlite_row.

    METHODS cleanup.

    METHODS load_rows
      RAISING zcx_sqlite_error.

    METHODS write_buffer
      RAISING zcx_sqlite_error.

    METHODS build_keys
      IMPORTING io_row        TYPE REF TO zcl_sqlite_row
      RETURNING VALUE(rs_row) TYPE ty_sort_row
      RAISING   zcx_sqlite_error.

    METHODS row_from_values
      IMPORTING it_values     TYPE ty_values
      RETURNING VALUE(ro_row) TYPE REF TO zcl_sqlite_row.

    METHODS merge_sort
      IMPORTING it_input         TYPE ty_sort_rows
      RETURNING VALUE(rt_sorted) TYPE ty_sort_rows
      RAISING   zcx_sqlite_error.

    METHODS compare_rows
      IMPORTING is_left           TYPE ty_sort_row
                is_right          TYPE ty_sort_row
      RETURNING VALUE(rv_compare) TYPE i
      RAISING   zcx_sqlite_error.

    METHODS write_run
      IMPORTING it_rows       TYPE ty_sort_rows
      RETURNING VALUE(rs_run) TYPE ty_run
      RAISING   zcx_sqlite_error.

    METHODS encode_row
      IMPORTING is_row         TYPE ty_sort_row
      RETURNING VALUE(rv_data) TYPE xstring
      RAISING   zcx_sqlite_error.

    METHODS merge_runs
      IMPORTING it_runs        TYPE ty_runs
      RETURNING VALUE(rt_runs) TYPE ty_runs
      RAISING   zcx_sqlite_error.

    METHODS merge_group
      IMPORTING it_runs       TYPE ty_runs
      RETURNING VALUE(rs_run) TYPE ty_run
      RAISING   zcx_sqlite_error.

    METHODS start_merge
      RAISING zcx_sqlite_error.

    METHODS next_merged
      RETURNING VALUE(rv_found) TYPE abap_bool
      RAISING   zcx_sqlite_error.

    METHODS read_record
      EXPORTING ev_found TYPE abap_bool
                es_row   TYPE ty_sort_row
      CHANGING  cs_run   TYPE ty_run
      RAISING   zcx_sqlite_error.

    METHODS run_read_bytes
      IMPORTING iv_amount TYPE i
      CHANGING cs_run     TYPE ty_run
               cv_data    TYPE xstring
      RAISING   zcx_sqlite_error.

    METHODS new_run_name
      RETURNING VALUE(rv_name) TYPE string.

ENDCLASS.


CLASS zcl_sqlite_sort IMPLEMENTATION.

  METHOD constructor.
    mo_source = io_source.
    mt_terms = it_terms.
    mo_vfs = io_vfs.
    IF mo_vfs IS NOT BOUND.
      mv_buffer_rows = 0.
    ELSEIF iv_buffer_rows > 0.
      mv_buffer_rows = iv_buffer_rows.
    ELSE.
      mv_buffer_rows = c_default_buffer_rows.
    ENDIF.
  ENDMETHOD.

  METHOD zif_sqlite_operator~open.
    gv_next_sort = gv_next_sort + 1.
    mv_temp_prefix = |#sqlite_sort_{ gv_next_sort }|.

    cleanup( ).
    CLEAR: mt_rows, mt_buffer, mt_merge, mt_template.
    CLEAR: mv_sequence, mv_spilled, mv_run_count, mv_external, mv_index, mo_row.

    IF mo_source IS BOUND.
      mo_source->close( ).
      mo_source->open( ).
    ENDIF.

    load_rows( ).
    IF mv_external = abap_true.
      start_merge( ).
    ELSE.
      mv_index = 1.
    ENDIF.
  ENDMETHOD.

  METHOD zif_sqlite_operator~next.
    DATA ls_row TYPE ty_sort_row.

    IF mv_external = abap_true.
      rv_found = next_merged( ).
      RETURN.
    ENDIF.

    IF mv_index > lines( mt_rows ).
      CLEAR mo_row.
      rv_found = abap_false.
      RETURN.
    ENDIF.

    READ TABLE mt_rows INTO ls_row INDEX mv_index.
    mo_row = ls_row-row.
    mv_index = mv_index + 1.
    rv_found = abap_true.

  ENDMETHOD.

  METHOD zif_sqlite_operator~row.
    ro_row = mo_row.
  ENDMETHOD.

  METHOD zif_sqlite_operator~close.
    cleanup( ).
    CLEAR: mt_rows, mt_buffer, mt_merge, mt_template.
    CLEAR: mv_external, mv_index, mo_row.
    IF mo_source IS BOUND.
      mo_source->close( ).
    ENDIF.
  ENDMETHOD.

  METHOD spilled.
    rv_spilled = mv_spilled.
  ENDMETHOD.

  METHOD run_count.
    rv_count = mv_run_count.
  ENDMETHOD.

  METHOD cleanup.
    DATA ls_run TYPE ty_run.

    IF mo_vfs IS BOUND.
      LOOP AT mt_runs INTO ls_run.
        IF ls_run-file IS BOUND.
          ls_run-file->close( ).
        ENDIF.
        mo_vfs->delete( ls_run-name ).
      ENDLOOP.
    ENDIF.
    CLEAR mt_runs.
    CLEAR mt_merge.
  ENDMETHOD.

  METHOD load_rows.
    DATA ls_row TYPE ty_sort_row.

    CLEAR mt_rows.
    CLEAR mt_buffer.
    CLEAR mt_template.
    WHILE mo_source->next( ) = abap_true.
      ls_row = build_keys( mo_source->row( ) ).
      mv_sequence = mv_sequence + 1.
      ls_row-sequence = mv_sequence.
      APPEND ls_row TO mt_buffer.
      IF mv_buffer_rows > 0
          AND lines( mt_buffer ) >= mv_buffer_rows.
        write_buffer( ).
      ENDIF.
    ENDWHILE.

    IF mv_spilled = abap_false.
      mt_rows = merge_sort( mt_buffer ).
      CLEAR mt_buffer.
      RETURN.
    ENDIF.

    IF lines( mt_buffer ) > 0.
      write_buffer( ).
    ENDIF.
    mv_external = abap_true.
  ENDMETHOD.

  METHOD write_buffer.
    DATA ls_run TYPE ty_run.

    IF lines( mt_buffer ) = 0.
      RETURN.
    ENDIF.

    mt_buffer = merge_sort( mt_buffer ).
    ls_run = write_run( mt_buffer ).
    APPEND ls_run TO mt_runs.
    mv_spilled = abap_true.
    CLEAR mt_buffer.
  ENDMETHOD.

  METHOD build_keys.
    DATA lt_values TYPE zcl_sqlite_row=>ty_values.
    DATA ls_term   TYPE ty_term.
    DATA lo_value  TYPE REF TO zcl_sqlite_value.

    IF lines( mt_template ) = 0.
      mt_template = io_row->cells( ).
    ENDIF.

    lt_values = io_row->values( ).
    rs_row-row = io_row.
    LOOP AT mt_terms INTO ls_term.
      READ TABLE lt_values INTO lo_value INDEX ls_term-position.
      IF sy-subrc <> 0.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING iv_message = 'ORDER BY position is out of range'.
      ENDIF.
      APPEND lo_value TO rs_row-keys.
    ENDLOOP.
  ENDMETHOD.

  METHOD row_from_values.
    DATA ls_template TYPE zcl_sqlite_row=>ty_cell.
    DATA lo_value    TYPE REF TO zcl_sqlite_value.
    DATA lv_index    TYPE i.

    ro_row = NEW zcl_sqlite_row( ).
    LOOP AT it_values INTO lo_value.
      lv_index = sy-tabix.
      READ TABLE mt_template INTO ls_template INDEX lv_index.
      IF sy-subrc = 0.
        ro_row->add_cell(
          iv_name       = ls_template-name
          iv_table_name = ls_template-table_name
          io_value      = lo_value
          iv_collation  = ls_template-collation
          iv_hidden     = ls_template-hidden ).
      ELSE.
        ro_row->add_cell(
          iv_name  = |column{ lv_index }|
          io_value = lo_value ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD merge_sort.
    DATA lt_source TYPE ty_sort_rows.
    DATA lt_target TYPE ty_sort_rows.
    DATA lv_count  TYPE i.
    DATA lv_width  TYPE i VALUE 1.
    DATA lv_start  TYPE i.
    DATA lv_middle TYPE i.
    DATA lv_end    TYPE i.
    DATA lv_left   TYPE i.
    DATA lv_right  TYPE i.
    DATA ls_row    TYPE ty_sort_row.
    DATA ls_left   TYPE ty_sort_row.
    DATA ls_right  TYPE ty_sort_row.

    lt_source = it_input.
    lv_count = lines( lt_source ).
    IF lv_count < 2.
      rt_sorted = lt_source.
      RETURN.
    ENDIF.

    WHILE lv_width < lv_count.
      CLEAR lt_target.
      lv_start = 1.
      WHILE lv_start <= lv_count.
        lv_middle = lv_start + lv_width - 1.
        IF lv_middle > lv_count.
          lv_middle = lv_count.
        ENDIF.
        lv_end = lv_start + lv_width * 2 - 1.
        IF lv_end > lv_count.
          lv_end = lv_count.
        ENDIF.

        lv_left = lv_start.
        lv_right = lv_middle + 1.
        WHILE lv_left <= lv_middle OR lv_right <= lv_end.
          IF lv_left > lv_middle.
            READ TABLE lt_source INTO ls_row INDEX lv_right.
            APPEND ls_row TO lt_target.
            lv_right = lv_right + 1.
          ELSEIF lv_right > lv_end.
            READ TABLE lt_source INTO ls_row INDEX lv_left.
            APPEND ls_row TO lt_target.
            lv_left = lv_left + 1.
          ELSE.
            READ TABLE lt_source INTO ls_left INDEX lv_left.
            READ TABLE lt_source INTO ls_right INDEX lv_right.
            IF compare_rows( is_left  = ls_left
                             is_right = ls_right ) <= 0.
              APPEND ls_left TO lt_target.
              lv_left = lv_left + 1.
            ELSE.
              APPEND ls_right TO lt_target.
              lv_right = lv_right + 1.
            ENDIF.
          ENDIF.
        ENDWHILE.

        lv_start = lv_end + 1.
      ENDWHILE.

      lt_source = lt_target.
      lv_width = lv_width * 2.
    ENDWHILE.

    rt_sorted = lt_source.
  ENDMETHOD.

  METHOD compare_rows.
    DATA ls_term    TYPE ty_term.
    DATA lo_left    TYPE REF TO zcl_sqlite_value.
    DATA lo_right   TYPE REF TO zcl_sqlite_value.
    DATA lv_compare TYPE i.

    LOOP AT mt_terms INTO ls_term.
      READ TABLE is_left-keys INTO lo_left INDEX sy-tabix.
      READ TABLE is_right-keys INTO lo_right INDEX sy-tabix.

      IF lo_left->is_null( ) = abap_true AND lo_right->is_null( ) = abap_true.
        CONTINUE.
      ENDIF.

      IF lo_left->is_null( ) = abap_true.
        IF ls_term-nulls = 'FIRST'.
          rv_compare = -1.
        ELSE.
          rv_compare = 1.
        ENDIF.
        RETURN.
      ENDIF.

      IF lo_right->is_null( ) = abap_true.
        IF ls_term-nulls = 'FIRST'.
          rv_compare = 1.
        ELSE.
          rv_compare = -1.
        ENDIF.
        RETURN.
      ENDIF.

      lv_compare = zcl_sqlite_expr_eval=>compare_values(
        io_left      = lo_left
        io_right     = lo_right
        iv_collation = ls_term-collation ).
      IF lv_compare <> 0.
        IF ls_term-direction = 'DESC'.
          rv_compare = 0 - lv_compare.
        ELSE.
          rv_compare = lv_compare.
        ENDIF.
        RETURN.
      ENDIF.
    ENDLOOP.

    IF is_left-sequence < is_right-sequence.
      rv_compare = -1.
    ELSEIF is_left-sequence > is_right-sequence.
      rv_compare = 1.
    ELSE.
      rv_compare = 0.
    ENDIF.
  ENDMETHOD.

  METHOD write_run.
    DATA lo_file     TYPE REF TO zif_sqlite_file.
    DATA lv_name     TYPE string.
    DATA lv_offset   TYPE i.
    DATA lv_data     TYPE xstring.
    DATA lv_header   TYPE xstring.
    DATA lv_chunk    TYPE xstring.
    DATA ls_row      TYPE ty_sort_row.

    lv_name = new_run_name( ).
    lo_file = mo_vfs->open( lv_name ).

    LOOP AT it_rows INTO ls_row.
      lv_data = encode_row( ls_row ).
      lv_header = '000000000000000000000000'.
      TRY.
          lv_header = zcl_sqlite_bytes=>write_u32(
            iv_data   = lv_header
            iv_offset = 0
            iv_value  = CONV int8( xstrlen( lv_data ) ) ).
          lv_header = zcl_sqlite_bytes=>write_i64(
            iv_data   = lv_header
            iv_offset = 4
            iv_value  = ls_row-sequence ).
        CATCH cx_sy_range_out_of_bounds cx_sy_conversion_overflow.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING iv_message = 'could not encode sort record'.
      ENDTRY.

      lv_chunk = lv_chunk && lv_header && lv_data.
      IF xstrlen( lv_chunk ) >= c_write_chunk_size.
        TRY.
            lo_file->write(
              iv_offset = lv_offset
              iv_data   = lv_chunk ).
          CATCH cx_sy_range_out_of_bounds.
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING iv_message = 'could not write sort run'.
        ENDTRY.
        lv_offset = lv_offset + xstrlen( lv_chunk ).
        CLEAR lv_chunk.
      ENDIF.
    ENDLOOP.

    IF xstrlen( lv_chunk ) > 0.
      TRY.
          lo_file->write(
            iv_offset = lv_offset
            iv_data   = lv_chunk ).
        CATCH cx_sy_range_out_of_bounds.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING iv_message = 'could not write sort run'.
      ENDTRY.
      lv_offset = lv_offset + xstrlen( lv_chunk ).
    ENDIF.

    rs_run-name = lv_name.
    rs_run-file = lo_file.
    rs_run-size = lv_offset.
    rs_run-offset = 0.
    rs_run-buffer_offset = 0.
    rs_run-buffer_length = 0.
  ENDMETHOD.

  METHOD encode_row.
    rv_data = zcl_sqlite_record=>encode( is_row-row->values( ) ).
  ENDMETHOD.

  METHOD merge_runs.
    DATA lt_current TYPE ty_runs.
    DATA lt_next    TYPE ty_runs.
    DATA lt_group   TYPE ty_runs.
    DATA ls_run     TYPE ty_run.
    DATA lv_start   TYPE i.
    DATA lv_end     TYPE i.
    DATA lv_index   TYPE i.

    lt_current = it_runs.
    WHILE lines( lt_current ) > c_merge_fan_in.
      CLEAR lt_next.
      lv_start = 1.
      WHILE lv_start <= lines( lt_current ).
        lv_end = lv_start + c_merge_fan_in - 1.
        IF lv_end > lines( lt_current ).
          lv_end = lines( lt_current ).
        ENDIF.

        CLEAR lt_group.
        lv_index = lv_start.
        WHILE lv_index <= lv_end.
          READ TABLE lt_current INTO ls_run INDEX lv_index.
          APPEND ls_run TO lt_group.
          lv_index = lv_index + 1.
        ENDWHILE.

        ls_run = merge_group( lt_group ).
        APPEND ls_run TO lt_next.

        LOOP AT lt_group INTO ls_run.
          IF ls_run-file IS BOUND.
            ls_run-file->close( ).
          ENDIF.
          mo_vfs->delete( ls_run-name ).
        ENDLOOP.

        lv_start = lv_end + 1.
      ENDWHILE.
      lt_current = lt_next.
    ENDWHILE.

    rt_runs = lt_current.
  ENDMETHOD.

  METHOD merge_group.
    DATA lt_entries TYPE ty_merge_entries.
    DATA ls_entry   TYPE ty_merge_entry.
    DATA ls_best    TYPE ty_merge_entry.
    DATA ls_run     TYPE ty_run.
    DATA ls_row     TYPE ty_sort_row.
    DATA lo_file    TYPE REF TO zif_sqlite_file.
    DATA lv_name    TYPE string.
    DATA lv_offset  TYPE i.
    DATA lv_data    TYPE xstring.
    DATA lv_header  TYPE xstring.
    DATA lv_chunk   TYPE xstring.
    DATA lv_index   TYPE i.
    DATA lv_min     TYPE i.
    FIELD-SYMBOLS <ls_entry> TYPE ty_merge_entry.

    LOOP AT it_runs INTO ls_run.
      CLEAR ls_entry.
      ls_entry-run = ls_run.
      read_record(
        IMPORTING
          ev_found = ls_entry-has_row
          es_row   = ls_entry-row
        CHANGING
          cs_run   = ls_entry-run ).
      APPEND ls_entry TO lt_entries.
    ENDLOOP.

    lv_name = new_run_name( ).
    lo_file = mo_vfs->open( lv_name ).

    DO.
      lv_min = 0.
      LOOP AT lt_entries INTO ls_entry.
        lv_index = sy-tabix.
        IF ls_entry-has_row = abap_false.
          CONTINUE.
        ENDIF.
        IF lv_min = 0.
          lv_min = lv_index.
        ELSE.
          READ TABLE lt_entries INTO ls_best INDEX lv_min.
          IF compare_rows(
              is_left  = ls_entry-row
              is_right = ls_best-row ) < 0.
            lv_min = lv_index.
          ENDIF.
        ENDIF.
      ENDLOOP.

      IF lv_min = 0.
        EXIT.
      ENDIF.

      READ TABLE lt_entries ASSIGNING <ls_entry> INDEX lv_min.
      ls_row = <ls_entry>-row.
      lv_data = encode_row( ls_row ).
      lv_header = '000000000000000000000000'.
      TRY.
          lv_header = zcl_sqlite_bytes=>write_u32(
            iv_data   = lv_header
            iv_offset = 0
            iv_value  = CONV int8( xstrlen( lv_data ) ) ).
          lv_header = zcl_sqlite_bytes=>write_i64(
            iv_data   = lv_header
            iv_offset = 4
            iv_value  = ls_row-sequence ).
        CATCH cx_sy_range_out_of_bounds cx_sy_conversion_overflow.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING iv_message = 'could not encode sort record'.
      ENDTRY.

      lv_chunk = lv_chunk && lv_header && lv_data.
      IF xstrlen( lv_chunk ) >= c_write_chunk_size.
        TRY.
            lo_file->write(
              iv_offset = lv_offset
              iv_data   = lv_chunk ).
          CATCH cx_sy_range_out_of_bounds.
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING iv_message = 'could not write sort run'.
        ENDTRY.
        lv_offset = lv_offset + xstrlen( lv_chunk ).
        CLEAR lv_chunk.
      ENDIF.

      read_record(
        IMPORTING
          ev_found = <ls_entry>-has_row
          es_row   = <ls_entry>-row
        CHANGING
          cs_run   = <ls_entry>-run ).
    ENDDO.

    IF xstrlen( lv_chunk ) > 0.
      TRY.
          lo_file->write(
            iv_offset = lv_offset
            iv_data   = lv_chunk ).
        CATCH cx_sy_range_out_of_bounds.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING iv_message = 'could not write sort run'.
      ENDTRY.
      lv_offset = lv_offset + xstrlen( lv_chunk ).
    ENDIF.

    LOOP AT lt_entries INTO ls_entry.
      IF ls_entry-run-file IS BOUND.
        ls_entry-run-file->close( ).
      ENDIF.
    ENDLOOP.

    rs_run-name = lv_name.
    rs_run-file = lo_file.
    rs_run-size = lv_offset.
    rs_run-offset = 0.
    rs_run-buffer_offset = 0.
    rs_run-buffer_length = 0.
  ENDMETHOD.

  METHOD start_merge.
    DATA ls_run   TYPE ty_run.
    DATA ls_entry TYPE ty_merge_entry.

    mt_runs = merge_runs( mt_runs ).
    CLEAR mt_merge.

    LOOP AT mt_runs INTO ls_run.
      CLEAR ls_entry.
      ls_entry-run = ls_run.
      read_record(
        IMPORTING
          ev_found = ls_entry-has_row
          es_row   = ls_entry-row
        CHANGING
          cs_run   = ls_entry-run ).
      APPEND ls_entry TO mt_merge.
    ENDLOOP.
  ENDMETHOD.

  METHOD next_merged.
    DATA ls_entry TYPE ty_merge_entry.
    DATA ls_best  TYPE ty_merge_entry.
    DATA lv_index TYPE i.
    DATA lv_min   TYPE i.
    FIELD-SYMBOLS <ls_entry> TYPE ty_merge_entry.

    lv_min = 0.
    LOOP AT mt_merge INTO ls_entry.
      lv_index = sy-tabix.
      IF ls_entry-has_row = abap_false.
        CONTINUE.
      ENDIF.
      IF lv_min = 0.
        lv_min = lv_index.
      ELSE.
        READ TABLE mt_merge INTO ls_best INDEX lv_min.
        IF compare_rows(
            is_left  = ls_entry-row
            is_right = ls_best-row ) < 0.
          lv_min = lv_index.
        ENDIF.
      ENDIF.
    ENDLOOP.

    IF lv_min = 0.
      cleanup( ).
      CLEAR mo_row.
      rv_found = abap_false.
      RETURN.
    ENDIF.

    READ TABLE mt_merge ASSIGNING <ls_entry> INDEX lv_min.
    mo_row = <ls_entry>-row-row.
    read_record(
      IMPORTING
        ev_found = <ls_entry>-has_row
        es_row   = <ls_entry>-row
      CHANGING
        cs_run   = <ls_entry>-run ).
    rv_found = abap_true.

  ENDMETHOD.

  METHOD read_record.
    DATA lv_header TYPE xstring.
    DATA lv_data   TYPE xstring.
    DATA lv_length TYPE int8.
    DATA lv_seq    TYPE int8.
    DATA lt_values TYPE ty_values.
    DATA ls_row    TYPE ty_sort_row.

    IF cs_run-offset >= cs_run-size.
      ev_found = abap_false.
      RETURN.
    ENDIF.

    IF cs_run-size - cs_run-offset < c_record_header_size.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING iv_message = 'sort run is truncated'.
    ENDIF.

    run_read_bytes(
      EXPORTING
        iv_amount = c_record_header_size
      CHANGING
        cs_run    = cs_run
        cv_data   = lv_header ).

    TRY.
        lv_length = zcl_sqlite_bytes=>read_u32(
          iv_data   = lv_header
          iv_offset = 0 ).
        lv_seq = zcl_sqlite_bytes=>read_i64(
          iv_data   = lv_header
          iv_offset = 4 ).
      CATCH cx_sy_range_out_of_bounds.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING iv_message = 'sort run is truncated'.
    ENDTRY.

    IF lv_length < 0
        OR lv_length > CONV int8( cs_run-size - cs_run-offset ).
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING iv_message = 'sort run is truncated'.
    ENDIF.

    run_read_bytes(
      EXPORTING
        iv_amount = CONV i( lv_length )
      CHANGING
        cs_run    = cs_run
        cv_data   = lv_data ).
    lt_values = zcl_sqlite_record=>decode( lv_data ).
    ls_row = build_keys( row_from_values( lt_values ) ).
    ls_row-sequence = lv_seq.
    es_row = ls_row.
    ev_found = abap_true.
  ENDMETHOD.

  METHOD run_read_bytes.
    DATA lv_remaining TYPE i.
    DATA lv_amount    TYPE i.
    DATA lv_position  TYPE i.
    DATA lv_available TYPE i.
    DATA lv_take      TYPE i.

    CLEAR cv_data.
    IF cs_run-offset + iv_amount > cs_run-size.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING iv_message = 'sort run is truncated'.
    ENDIF.

    WHILE xstrlen( cv_data ) < iv_amount.
      IF cs_run-buffer_length = 0
          OR cs_run-offset < cs_run-buffer_offset
          OR cs_run-offset >= cs_run-buffer_offset + cs_run-buffer_length.
        lv_remaining = cs_run-size - cs_run-offset.
        lv_amount = c_read_buffer_size.
        IF lv_amount > lv_remaining.
          lv_amount = lv_remaining.
        ENDIF.
        IF lv_amount <= 0.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING iv_message = 'sort run is truncated'.
        ENDIF.
        TRY.
            cs_run-buffer = cs_run-file->read(
              iv_offset = cs_run-offset
              iv_amount = lv_amount )-data.
          CATCH cx_sy_range_out_of_bounds.
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING iv_message = 'could not read sort run'.
        ENDTRY.
        cs_run-buffer_offset = cs_run-offset.
        cs_run-buffer_length = xstrlen( cs_run-buffer ).
      ENDIF.

      lv_position = cs_run-offset - cs_run-buffer_offset.
      lv_available = cs_run-buffer_length - lv_position.
      lv_take = iv_amount - xstrlen( cv_data ).
      IF lv_take > lv_available.
        lv_take = lv_available.
      ENDIF.
      IF lv_take <= 0.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING iv_message = 'sort run is truncated'.
      ENDIF.

      cv_data = cv_data && cs_run-buffer+lv_position(lv_take).
      cs_run-offset = cs_run-offset + lv_take.
    ENDWHILE.
  ENDMETHOD.

  METHOD new_run_name.
    mv_run_count = mv_run_count + 1.
    rv_name = |{ mv_temp_prefix }_{ mv_run_count }|.
  ENDMETHOD.

ENDCLASS.
