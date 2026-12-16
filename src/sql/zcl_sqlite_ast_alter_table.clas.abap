* An ALTER TABLE statement. SQLite supports rename and column changes, but no
* arbitrary column type changes.
CLASS zcl_sqlite_ast_alter_table DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC
  INHERITING FROM zcl_sqlite_ast_node.

  PUBLIC SECTION.
    CONSTANTS:
      c_rename_to     TYPE string VALUE 'RENAME TO',
      c_rename_column TYPE string VALUE 'RENAME COLUMN',
      c_add_column    TYPE string VALUE 'ADD COLUMN',
      c_drop_column   TYPE string VALUE 'DROP COLUMN'.

    METHODS constructor
      IMPORTING iv_table_name TYPE string
                iv_action     TYPE string
                iv_new_name   TYPE string OPTIONAL
                iv_old_column TYPE string OPTIONAL
                iv_new_column TYPE string OPTIONAL
                io_column     TYPE REF TO zcl_sqlite_ast_column_def OPTIONAL.

    METHODS get_table_name
      RETURNING VALUE(rv_table_name) TYPE string.

    METHODS get_action
      RETURNING VALUE(rv_action) TYPE string.

    METHODS get_new_name
      RETURNING VALUE(rv_new_name) TYPE string.

    METHODS get_old_column
      RETURNING VALUE(rv_old_column) TYPE string.

    METHODS get_new_column
      RETURNING VALUE(rv_new_column) TYPE string.

    METHODS get_column
      RETURNING VALUE(ro_column) TYPE REF TO zcl_sqlite_ast_column_def.

    METHODS dump REDEFINITION.

  PRIVATE SECTION.
    DATA mv_table_name TYPE string.
    DATA mv_action     TYPE string.
    DATA mv_new_name   TYPE string.
    DATA mv_old_column TYPE string.
    DATA mv_new_column TYPE string.
    DATA mo_column     TYPE REF TO zcl_sqlite_ast_column_def.

ENDCLASS.


CLASS zcl_sqlite_ast_alter_table IMPLEMENTATION.

  METHOD constructor.
    super->constructor( ).
    mv_table_name = iv_table_name.
    mv_action = iv_action.
    mv_new_name = iv_new_name.
    mv_old_column = iv_old_column.
    mv_new_column = iv_new_column.
    mo_column = io_column.
  ENDMETHOD.

  METHOD get_table_name.
    rv_table_name = mv_table_name.
  ENDMETHOD.

  METHOD get_action.
    rv_action = mv_action.
  ENDMETHOD.

  METHOD get_new_name.
    rv_new_name = mv_new_name.
  ENDMETHOD.

  METHOD get_old_column.
    rv_old_column = mv_old_column.
  ENDMETHOD.

  METHOD get_new_column.
    rv_new_column = mv_new_column.
  ENDMETHOD.

  METHOD get_column.
    ro_column = mo_column.
  ENDMETHOD.

  METHOD dump.
    rv_text = |ALTER TABLE { mv_table_name } |.
    CASE mv_action.
      WHEN c_rename_to.
        rv_text = rv_text && |RENAME TO { mv_new_name }|.
      WHEN c_rename_column.
        rv_text = rv_text && |RENAME COLUMN { mv_old_column } TO { mv_new_column }|.
      WHEN c_add_column.
        rv_text = rv_text && |ADD COLUMN { mo_column->dump( ) }|.
      WHEN c_drop_column.
        rv_text = rv_text && |DROP COLUMN { mv_old_column }|.
    ENDCASE.
  ENDMETHOD.

ENDCLASS.
