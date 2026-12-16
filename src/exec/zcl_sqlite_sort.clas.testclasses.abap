CLASS ltcl_sort DEFINITION FINAL FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    METHODS external_sort FOR TESTING RAISING zcx_sqlite_error.
    METHODS in_memory_sort FOR TESTING RAISING zcx_sqlite_error.
    METHODS close_cleans_temp FOR TESTING RAISING zcx_sqlite_error.

    METHODS prepare_source
      IMPORTING io_vfs         TYPE REF TO zcl_sqlite_vfs_memory
                iv_buffer_rows TYPE i
      RETURNING VALUE(ro_sort) TYPE REF TO zcl_sqlite_sort
      RAISING   zcx_sqlite_error.

    METHODS collect
      IMPORTING io_sort        TYPE REF TO zcl_sqlite_sort
      RETURNING VALUE(rt_rows) TYPE zif_sqlite_subquery_runner=>ty_rows
      RAISING   zcx_sqlite_error.

    METHODS assert_sorted
      IMPORTING it_rows TYPE zif_sqlite_subquery_runner=>ty_rows
      RAISING   zcx_sqlite_error.

ENDCLASS.


CLASS ltcl_sort IMPLEMENTATION.

  METHOD external_sort.
    DATA lo_vfs        TYPE REF TO zcl_sqlite_vfs_memory.
    DATA lo_sort       TYPE REF TO zcl_sqlite_sort.
    DATA lt_rows       TYPE zif_sqlite_subquery_runner=>ty_rows.
    DATA lt_files      TYPE string_table.

    lo_vfs = NEW zcl_sqlite_vfs_memory( ).
    lo_sort = prepare_source(
      io_vfs         = lo_vfs
      iv_buffer_rows = 7 ).
    lo_sort->zif_sqlite_operator~open( ).
    cl_abap_unit_assert=>assert_equals(
      act = lo_sort->spilled( )
      exp = abap_true
      msg = 'small buffer forces external sort' ).
    cl_abap_unit_assert=>assert_true(
      act = xsdbool( lo_sort->run_count( ) > 1 )
      msg = 'external sort writes multiple runs' ).

    lt_rows = collect( lo_sort ).
    cl_abap_unit_assert=>assert_equals(
      act = lines( lt_rows )
      exp = 50
      msg = 'external sort returns every row' ).
    lt_files = lo_vfs->zif_sqlite_vfs~list( ).
    cl_abap_unit_assert=>assert_equals(
      act = lines( lt_files )
      exp = 0
      msg = 'external sort removes temporary files' ).
    assert_sorted( lt_rows ).
  ENDMETHOD.

  METHOD in_memory_sort.
    DATA lo_vfs   TYPE REF TO zcl_sqlite_vfs_memory.
    DATA lo_sort  TYPE REF TO zcl_sqlite_sort.
    DATA lt_rows  TYPE zif_sqlite_subquery_runner=>ty_rows.
    DATA lt_files TYPE string_table.

    lo_vfs = NEW zcl_sqlite_vfs_memory( ).
    lo_sort = prepare_source(
      io_vfs         = lo_vfs
      iv_buffer_rows = 1000 ).
    lo_sort->zif_sqlite_operator~open( ).
    cl_abap_unit_assert=>assert_equals(
      act = lo_sort->spilled( )
      exp = abap_false
      msg = 'large buffer keeps sort in memory' ).

    lt_rows = collect( lo_sort ).
    cl_abap_unit_assert=>assert_equals(
      act = lines( lt_rows )
      exp = 50
      msg = 'in-memory sort returns every row' ).
    lt_files = lo_vfs->zif_sqlite_vfs~list( ).
    cl_abap_unit_assert=>assert_equals(
      act = lines( lt_files )
      exp = 0
      msg = 'in-memory sort writes no temporary files' ).
    assert_sorted( lt_rows ).
  ENDMETHOD.

  METHOD close_cleans_temp.
    DATA lo_vfs   TYPE REF TO zcl_sqlite_vfs_memory.
    DATA lo_sort  TYPE REF TO zcl_sqlite_sort.
    DATA lt_files TYPE string_table.

    lo_vfs = NEW zcl_sqlite_vfs_memory( ).
    lo_sort = prepare_source(
      io_vfs         = lo_vfs
      iv_buffer_rows = 7 ).
    lo_sort->zif_sqlite_operator~open( ).
    lt_files = lo_vfs->zif_sqlite_vfs~list( ).
    cl_abap_unit_assert=>assert_true(
      act = xsdbool( lines( lt_files ) > 0 )
      msg = 'external sort creates temporary files' ).

    lo_sort->zif_sqlite_operator~close( ).
    lt_files = lo_vfs->zif_sqlite_vfs~list( ).
    cl_abap_unit_assert=>assert_equals(
      act = lines( lt_files )
      exp = 0
      msg = 'close removes temporary files' ).
  ENDMETHOD.

  METHOD prepare_source.
    DATA lt_columns TYPE zcl_sqlite_join=>ty_columns.
    DATA ls_column  TYPE zcl_sqlite_join=>ty_column.
    DATA lt_terms   TYPE zcl_sqlite_sort=>ty_terms.
    DATA ls_term    TYPE zcl_sqlite_sort=>ty_term.
    DATA lt_rows    TYPE zif_sqlite_subquery_runner=>ty_rows.
    DATA lt_values  TYPE zcl_sqlite_record=>ty_values.
    DATA lo_source  TYPE REF TO zcl_sqlite_row_source.
    DATA lv_id      TYPE i.
    DATA lv_key     TYPE i.

    ls_column-name = 'key'.
    APPEND ls_column TO lt_columns.
    ls_column-name = 'id'.
    APPEND ls_column TO lt_columns.

    DO 50 TIMES.
      lv_id = sy-index.
      lv_key = lv_id MOD 5.
      CLEAR lt_values.
      APPEND zcl_sqlite_value=>integer( CONV int8( lv_key ) ) TO lt_values.
      APPEND zcl_sqlite_value=>integer( CONV int8( lv_id ) ) TO lt_values.
      APPEND lt_values TO lt_rows.
    ENDDO.

    ls_term-position = 1.
    ls_term-direction = 'ASC'.
    ls_term-nulls = 'FIRST'.
    ls_term-collation = 'BINARY'.
    APPEND ls_term TO lt_terms.

    lo_source = NEW zcl_sqlite_row_source(
      it_columns = lt_columns
      it_rows    = lt_rows ).
    ro_sort = NEW zcl_sqlite_sort(
      io_source      = lo_source
      it_terms       = lt_terms
      io_vfs         = io_vfs
      iv_buffer_rows = iv_buffer_rows ).
  ENDMETHOD.

  METHOD collect.
    DATA lo_row TYPE REF TO zcl_sqlite_row.

    WHILE io_sort->zif_sqlite_operator~next( ) = abap_true.
      lo_row = io_sort->zif_sqlite_operator~row( ).
      APPEND lo_row->values( ) TO rt_rows.
    ENDWHILE.
  ENDMETHOD.

  METHOD assert_sorted.
    DATA lo_key      TYPE REF TO zcl_sqlite_value.
    DATA lo_id       TYPE REF TO zcl_sqlite_value.
    DATA lt_values   TYPE zcl_sqlite_record=>ty_values.
    DATA lv_key      TYPE i.
    DATA lv_id       TYPE i.
    DATA lv_last_key TYPE i.
    DATA lv_last_id  TYPE i.
    DATA lv_have     TYPE abap_bool.

    LOOP AT it_rows INTO lt_values.
      READ TABLE lt_values INTO lo_key INDEX 1.
      READ TABLE lt_values INTO lo_id INDEX 2.
      lv_key = lo_key->as_integer( ).
      lv_id = lo_id->as_integer( ).
      IF lv_have = abap_true
          AND ( lv_key < lv_last_key
            OR ( lv_key = lv_last_key AND lv_id < lv_last_id ) ).
        cl_abap_unit_assert=>fail( 'sort result is not ordered' ).
      ENDIF.
      lv_last_key = lv_key.
      lv_last_id = lv_id.
      lv_have = abap_true.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
