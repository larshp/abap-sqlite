* A PRAGMA statement.
CLASS zcl_sqlite_ast_pragma DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC
  INHERITING FROM zcl_sqlite_ast_node.

  PUBLIC SECTION.
    METHODS constructor
      IMPORTING iv_name      TYPE string
                iv_separator TYPE string OPTIONAL
                iv_value     TYPE string OPTIONAL.

    METHODS get_name
      RETURNING VALUE(rv_name) TYPE string.

    METHODS get_separator
      RETURNING VALUE(rv_separator) TYPE string.

    METHODS get_value
      RETURNING VALUE(rv_value) TYPE string.

* True when querying the pragma returns a result set. Setters for page_size,
* user_version and application_id return no rows, like SQLite.
    METHODS returns_rows
      RETURNING VALUE(rv_rows) TYPE abap_bool.

    METHODS dump REDEFINITION.

  PRIVATE SECTION.
    DATA mv_name      TYPE string.
    DATA mv_separator TYPE string.
    DATA mv_value     TYPE string.

ENDCLASS.


CLASS zcl_sqlite_ast_pragma IMPLEMENTATION.

  METHOD constructor.
    super->constructor( ).
    mv_name = iv_name.
    mv_separator = iv_separator.
    mv_value = iv_value.
  ENDMETHOD.

  METHOD get_name.
    rv_name = mv_name.
  ENDMETHOD.

  METHOD get_separator.
    rv_separator = mv_separator.
  ENDMETHOD.

  METHOD get_value.
    rv_value = mv_value.
  ENDMETHOD.

  METHOD returns_rows.
    DATA lv_name   TYPE string.
    DATA lv_offset TYPE i.

    lv_name = to_upper( mv_name ).
    FIND '.' IN lv_name MATCH OFFSET lv_offset.
    IF sy-subrc = 0.
      lv_name = substring(
        val = lv_name
        off = lv_offset + 1 ).
    ENDIF.

    CASE lv_name.
      WHEN 'PAGE_SIZE' OR 'USER_VERSION' OR 'APPLICATION_ID' OR 'FOREIGN_KEYS'.
        rv_rows = xsdbool( mv_value IS INITIAL ).
      WHEN OTHERS.
        rv_rows = abap_true.
    ENDCASE.
  ENDMETHOD.

  METHOD dump.
    rv_text = |PRAGMA { mv_name }|.
    CASE mv_separator.
      WHEN '='.
        rv_text = rv_text && | = | && mv_value.
      WHEN '('.
        rv_text = rv_text && |(| && mv_value && |)|.
    ENDCASE.
  ENDMETHOD.

ENDCLASS.
