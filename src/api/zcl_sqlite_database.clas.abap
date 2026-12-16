* Public database API. It opens a database through a VFS (the table VFS by
* default), executes SQL and exposes the statement, transaction and metadata
* operations used by the rest of the engine.
CLASS zcl_sqlite_database DEFINITION
  PUBLIC
  FINAL
  CREATE PRIVATE.

  PUBLIC SECTION.
    INTERFACES zif_sqlite_subquery_runner.

    TYPES ty_row TYPE zif_sqlite_subquery_runner=>ty_row.
    TYPES ty_rows TYPE zif_sqlite_subquery_runner=>ty_rows.
    TYPES ty_column_names TYPE zif_sqlite_subquery_runner=>ty_column_names.
    TYPES ty_result TYPE zif_sqlite_subquery_runner=>ty_result.

    TYPES: BEGIN OF ty_query_stream,
             columns  TYPE ty_column_names,
             operator TYPE REF TO zif_sqlite_operator,
           END OF ty_query_stream.

    CLASS-METHODS open
      IMPORTING iv_name            TYPE string
                io_vfs             TYPE REF TO zif_sqlite_vfs OPTIONAL
                iv_create          TYPE abap_bool DEFAULT abap_true
      RETURNING VALUE(ro_database) TYPE REF TO zcl_sqlite_database
      RAISING   zcx_sqlite_error.

    METHODS close.

    METHODS query
      IMPORTING iv_sql           TYPE string
      RETURNING VALUE(rs_result) TYPE ty_result
      RAISING   zcx_sqlite_error.

* open a SELECT as a pull operator; the caller steps it with next_query( )
    METHODS open_query
      IMPORTING iv_sql           TYPE string
      RETURNING VALUE(rs_stream) TYPE ty_query_stream
      RAISING   zcx_sqlite_error.

    METHODS next_query
      IMPORTING io_operator     TYPE REF TO zif_sqlite_operator
      RETURNING VALUE(rv_found) TYPE abap_bool
      RAISING   zcx_sqlite_error.

* prepare one statement; parameters can be bound before step( )
    METHODS prepare
      IMPORTING iv_sql              TYPE string
      RETURNING VALUE(ro_statement) TYPE REF TO zif_sqlite_statement
      RAISING   zcx_sqlite_error.

* execute one non-query statement; outside a transaction it autocommits
    METHODS execute
      IMPORTING iv_sql TYPE string
      RAISING   zcx_sqlite_error.

* execute a script with zero or more statements; result rows are discarded
    METHODS exec
      IMPORTING iv_sql TYPE string
      RAISING   zcx_sqlite_error.

* run a SELECT and map the result columns onto an internal table by name
    METHODS select_into
      IMPORTING iv_sql   TYPE string
      CHANGING  ct_table TYPE STANDARD TABLE
      RAISING   zcx_sqlite_error.

* insert all rows of an internal table into an existing table
    METHODS insert_table
      IMPORTING iv_table_name TYPE string
                it_data       TYPE ANY TABLE
      RAISING   zcx_sqlite_error.

    METHODS begin
      RAISING zcx_sqlite_error.

    METHODS commit
      RAISING zcx_sqlite_error.

    METHODS rollback
      RAISING zcx_sqlite_error.

* issue COMMIT WORK after every SQLite commit, instead of leaving the ABAP
* LUW open so the caller can commit or roll back the bytes
    METHODS set_auto_commit_work
      IMPORTING iv_auto_commit_work TYPE abap_bool.

    METHODS last_insert_rowid
      RETURNING VALUE(rv_rowid) TYPE int8.

    METHODS changes
      RETURNING VALUE(rv_changes) TYPE i.

    METHODS plan_dump
      IMPORTING iv_sql         TYPE string
      RETURNING VALUE(rv_plan) TYPE string
      RAISING   zcx_sqlite_error.

    METHODS constructor
      IMPORTING io_file   TYPE REF TO zif_sqlite_file
                io_vfs    TYPE REF TO zif_sqlite_vfs
                io_pager  TYPE REF TO zcl_sqlite_pager
                io_schema TYPE REF TO zcl_sqlite_schema.

  PRIVATE SECTION.
    TYPES ty_from_columns TYPE zcl_sqlite_join=>ty_columns.

    TYPES: BEGIN OF ty_order_result,
             columns TYPE zcl_sqlite_project=>ty_columns,
             terms   TYPE zcl_sqlite_sort=>ty_terms,
           END OF ty_order_result.

    TYPES: BEGIN OF ty_from_plan,
             operator TYPE REF TO zif_sqlite_operator,
             columns  TYPE ty_from_columns,
           END OF ty_from_plan.

    TYPES: BEGIN OF ty_select_plan,
             columns       TYPE zcl_sqlite_project=>ty_columns,
             visible_count TYPE i,
             operator      TYPE REF TO zif_sqlite_operator,
           END OF ty_select_plan.

    TYPES: BEGIN OF ty_insert_column,
             column       TYPE zcl_sqlite_schema=>ty_column,
             source_index TYPE i,
           END OF ty_insert_column,
           ty_insert_columns TYPE STANDARD TABLE OF ty_insert_column WITH DEFAULT KEY.

    TYPES: BEGIN OF ty_insert_result,
             rowid     TYPE int8,
             max_rowid TYPE int8,
             have_max  TYPE abap_bool,
           END OF ty_insert_result.

    TYPES: BEGIN OF ty_update_target,
             column_index TYPE i,
             is_rowid     TYPE abap_bool,
           END OF ty_update_target.

    TYPES: BEGIN OF ty_update_row,
             old_rowid TYPE int8,
             new_rowid TYPE int8,
             payload   TYPE xstring,
           END OF ty_update_row,
           ty_update_rows TYPE STANDARD TABLE OF ty_update_row WITH DEFAULT KEY.

    TYPES: BEGIN OF ty_memory_row,
             rowid  TYPE int8,
             values TYPE zcl_sqlite_record=>ty_values,
           END OF ty_memory_row,
           ty_memory_rows TYPE STANDARD TABLE OF ty_memory_row WITH DEFAULT KEY.

    TYPES: BEGIN OF ty_foreign_key_check,
             table_name TYPE string,
             payload    TYPE xstring,
           END OF ty_foreign_key_check,
           ty_foreign_key_checks TYPE STANDARD TABLE OF ty_foreign_key_check WITH DEFAULT KEY.

    TYPES: BEGIN OF ty_conflict,
             rowid           TYPE int8,
             is_rowid        TYPE abap_bool,
             is_pk           TYPE abap_bool,
             index_name      TYPE string,
             constraint_text TYPE string,
           END OF ty_conflict,
           ty_conflicts TYPE STANDARD TABLE OF ty_conflict WITH DEFAULT KEY.

    TYPES: BEGIN OF ty_insert_mapping,
             component_index TYPE i,
             column_name     TYPE string,
           END OF ty_insert_mapping,
           ty_insert_mappings TYPE STANDARD TABLE OF ty_insert_mapping WITH DEFAULT KEY.

    TYPES ty_source_indexes TYPE STANDARD TABLE OF i WITH DEFAULT KEY.
    TYPES ty_upper_names TYPE STANDARD TABLE OF string WITH DEFAULT KEY.

    TYPES: BEGIN OF ty_cte_scope,
             name             TYPE string,
             columns          TYPE ty_column_names,
             rows             TYPE ty_rows,
             statement        TYPE REF TO zcl_sqlite_ast_node,
             explicit_columns TYPE zcl_sqlite_ast_node=>ty_names,
             recursive        TYPE abap_bool,
             materialized     TYPE abap_bool,
             resolving        TYPE abap_bool,
           END OF ty_cte_scope,
           ty_cte_scopes TYPE STANDARD TABLE OF ty_cte_scope WITH DEFAULT KEY.

    TYPES: BEGIN OF ty_statement,
             create_table   TYPE REF TO zcl_sqlite_ast_create_table,
             create_index   TYPE REF TO zcl_sqlite_ast_create_index,
             create_view    TYPE REF TO zcl_sqlite_ast_create_view,
             alter_table    TYPE REF TO zcl_sqlite_ast_alter_table,
             insert         TYPE REF TO zcl_sqlite_ast_insert,
             update         TYPE REF TO zcl_sqlite_ast_update,
             delete         TYPE REF TO zcl_sqlite_ast_delete,
             drop           TYPE REF TO zcl_sqlite_ast_drop,
             transaction    TYPE REF TO zcl_sqlite_ast_transaction,
             pragma         TYPE REF TO zcl_sqlite_ast_pragma,
             schema_changed TYPE abap_bool,
             index_created  TYPE abap_bool,
             view_created   TYPE abap_bool,
             inserted       TYPE abap_bool,
             updated        TYPE abap_bool,
           END OF ty_statement.

    CONSTANTS c_max_rowid TYPE int8 VALUE '9223372036854775807'.

    DATA mo_file   TYPE REF TO zif_sqlite_file.
    DATA mo_vfs    TYPE REF TO zif_sqlite_vfs.
    DATA mo_pager  TYPE REF TO zcl_sqlite_pager.
    DATA mo_schema TYPE REF TO zcl_sqlite_schema.
    DATA mt_view_stack TYPE zcl_sqlite_ast_node=>ty_names.
    DATA mt_cte_scope TYPE ty_cte_scopes.
    DATA mv_last_insert_rowid TYPE int8.
    DATA mv_changes           TYPE i.
    DATA mv_in_transaction    TYPE abap_bool.
    DATA mv_auto_commit_work  TYPE abap_bool.
    DATA mv_foreign_keys      TYPE abap_bool.
    DATA mt_foreign_key_checks TYPE ty_foreign_key_checks.

    CLASS-METHODS empty_page
      RETURNING VALUE(rv_page) TYPE xstring
      RAISING   zcx_sqlite_error.

    METHODS query_select
      IMPORTING io_select        TYPE REF TO zcl_sqlite_ast_select
                io_outer         TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(rs_result) TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS query_select_internal
      IMPORTING io_select        TYPE REF TO zcl_sqlite_ast_select
                io_outer         TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(rs_result) TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS build_select_plan
      IMPORTING io_select      TYPE REF TO zcl_sqlite_ast_select
                io_outer       TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(rs_plan) TYPE ty_select_plan
      RAISING   zcx_sqlite_error.

    METHODS query_any
      IMPORTING io_statement     TYPE REF TO zcl_sqlite_ast_node
                io_outer         TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(rs_result) TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS query_component
      IMPORTING io_statement     TYPE REF TO zcl_sqlite_ast_node
                io_outer         TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(rs_result) TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS query_values_internal
      IMPORTING io_values        TYPE REF TO zcl_sqlite_ast_values
      RETURNING VALUE(rs_result) TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS query_compound_internal
      IMPORTING io_compound      TYPE REF TO zcl_sqlite_ast_compound
                io_outer         TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(rs_result) TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS query_with
      IMPORTING io_with          TYPE REF TO zcl_sqlite_ast_with
                io_outer         TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(rs_result) TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS execute_with
      IMPORTING io_with          TYPE REF TO zcl_sqlite_ast_with
                is_statement     TYPE ty_statement
                iv_sql           TYPE string
      RETURNING VALUE(rs_result) TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS enter_with_scope
      IMPORTING io_with            TYPE REF TO zcl_sqlite_ast_with
      RETURNING VALUE(rt_previous) TYPE ty_cte_scopes
      RAISING   zcx_sqlite_error.

    METHODS find_cte_index
      IMPORTING iv_name         TYPE string
      RETURNING VALUE(rv_index) TYPE i.

    METHODS ensure_cte
      IMPORTING iv_name TYPE string
      RAISING   zcx_sqlite_error.

    METHODS materialize_recursive_cte
      IMPORTING iv_name TYPE string
      RAISING   zcx_sqlite_error.

    METHODS recursive_limit_target
      IMPORTING io_compound  TYPE REF TO zcl_sqlite_ast_compound
      EXPORTING ev_has_limit TYPE abap_bool
                ev_target    TYPE int8
      RAISING   zcx_sqlite_error.

    METHODS append_recursive_seed
      IMPORTING io_compound    TYPE REF TO zcl_sqlite_ast_compound
                it_seed_rows   TYPE ty_rows
      RETURNING VALUE(rt_rows) TYPE ty_rows
      RAISING   zcx_sqlite_error.

    METHODS append_recursive_term
      IMPORTING io_compound  TYPE REF TO zcl_sqlite_ast_compound
                iv_has_limit TYPE abap_bool
                iv_target    TYPE int8
                it_term_rows TYPE ty_rows
      CHANGING  ct_rows      TYPE ty_rows
                ct_frontier  TYPE ty_rows
      RAISING   zcx_sqlite_error.

    METHODS finalize_recursive_result
      IMPORTING io_compound      TYPE REF TO zcl_sqlite_ast_compound
                is_output        TYPE ty_result
                it_seed_columns  TYPE ty_column_names
      RETURNING VALUE(rs_result) TYPE ty_result
      RAISING   zcx_sqlite_error.

    CLASS-METHODS statement_references_table
      IMPORTING io_statement    TYPE REF TO zcl_sqlite_ast_node
                iv_name         TYPE string
      RETURNING VALUE(rv_found) TYPE abap_bool.

    CLASS-METHODS from_item_references_table
      IMPORTING io_item         TYPE REF TO zcl_sqlite_ast_node
                iv_name         TYPE string
      RETURNING VALUE(rv_found) TYPE abap_bool.

    METHODS has_result_row
      IMPORTING it_rows         TYPE ty_rows
                is_row          TYPE ty_row
      RETURNING VALUE(rv_found) TYPE abap_bool
      RAISING   zcx_sqlite_error.

    METHODS sort_result_rows
      IMPORTING is_result        TYPE ty_result
                it_terms         TYPE zcl_sqlite_sort=>ty_terms
      RETURNING VALUE(rs_result) TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS limit_result_rows
      IMPORTING is_result        TYPE ty_result
                io_limit         TYPE REF TO zcl_sqlite_ast_node OPTIONAL
                io_offset        TYPE REF TO zcl_sqlite_ast_node OPTIONAL
      RETURNING VALUE(rs_result) TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS resolve_result_order_terms
      IMPORTING it_order_by     TYPE zcl_sqlite_ast_order_by=>ty_list
                it_columns      TYPE ty_column_names
      RETURNING VALUE(rt_terms) TYPE zcl_sqlite_sort=>ty_terms
      RAISING   zcx_sqlite_error.

    METHODS build_result_sort_terms
      IMPORTING iv_column_count TYPE i
      RETURNING VALUE(rt_terms) TYPE zcl_sqlite_sort=>ty_terms.

    CLASS-METHODS ordinal
      IMPORTING iv_number      TYPE i
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS is_query_statement
      IMPORTING io_statement     TYPE REF TO zcl_sqlite_ast_node
      RETURNING VALUE(rv_result) TYPE abap_bool.

    METHODS classify_statement
      IMPORTING io_statement        TYPE REF TO zcl_sqlite_ast_node
      RETURNING VALUE(rs_statement) TYPE ty_statement
      RAISING   zcx_sqlite_error.

    METHODS has_returning
      IMPORTING is_statement  TYPE ty_statement
      RETURNING VALUE(rv_has) TYPE abap_bool.

    METHODS execute_statement
      IMPORTING is_statement     TYPE ty_statement
                iv_sql           TYPE string
      RETURNING VALUE(rs_result) TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS query_pragma
      IMPORTING io_statement     TYPE REF TO zcl_sqlite_ast_pragma
      RETURNING VALUE(rs_result) TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS query_explain
      IMPORTING io_statement     TYPE REF TO zcl_sqlite_ast_explain
      RETURNING VALUE(rs_result) TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS apply_pragma
      IMPORTING io_statement     TYPE REF TO zcl_sqlite_ast_pragma
      RETURNING VALUE(rs_result) TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS pragma_table_info
      IMPORTING iv_table         TYPE string
      RETURNING VALUE(rs_result) TYPE ty_result.

    METHODS pragma_index_list
      IMPORTING iv_table         TYPE string
      RETURNING VALUE(rs_result) TYPE ty_result.

    METHODS pragma_index_info
      IMPORTING iv_index         TYPE string
      RETURNING VALUE(rs_result) TYPE ty_result.

    METHODS pragma_integrity_check
      IMPORTING iv_value         TYPE string
      RETURNING VALUE(rs_result) TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS pragma_single
      IMPORTING iv_column        TYPE string
                iv_value         TYPE int8
      RETURNING VALUE(rs_result) TYPE ty_result.

    METHODS pragma_name
      IMPORTING iv_name        TYPE string
      RETURNING VALUE(rv_name) TYPE string.

    METHODS pragma_identifier
      IMPORTING iv_value        TYPE string
      RETURNING VALUE(rv_value) TYPE string.

    METHODS pragma_integer
      IMPORTING iv_value        TYPE string
      RETURNING VALUE(rv_value) TYPE int8
      RAISING   zcx_sqlite_error.

    METHODS foreign_keys_value
      IMPORTING iv_value          TYPE string
      RETURNING VALUE(rv_enabled) TYPE abap_bool
      RAISING   zcx_sqlite_error.

    METHODS pragma_sign32
      IMPORTING iv_value        TYPE int8
      RETURNING VALUE(rv_value) TYPE int8.

    METHODS pragma_schema_empty
      RETURNING VALUE(rv_empty) TYPE abap_bool.

    METHODS execute_create_table
      IMPORTING io_statement TYPE REF TO zcl_sqlite_ast_create_table
                iv_sql       TYPE string
      RAISING   zcx_sqlite_error.

    METHODS execute_create_view
      IMPORTING io_statement TYPE REF TO zcl_sqlite_ast_create_view
                iv_sql       TYPE string
      RAISING   zcx_sqlite_error.

    METHODS execute_alter_table
      IMPORTING io_statement TYPE REF TO zcl_sqlite_ast_alter_table
                iv_sql       TYPE string
      RAISING   zcx_sqlite_error.

    METHODS alter_rename_table
      IMPORTING io_statement TYPE REF TO zcl_sqlite_ast_alter_table
      RAISING   zcx_sqlite_error.

    METHODS alter_rename_column
      IMPORTING io_statement TYPE REF TO zcl_sqlite_ast_alter_table
      RAISING   zcx_sqlite_error.

    METHODS alter_add_column
      IMPORTING io_statement TYPE REF TO zcl_sqlite_ast_alter_table
                iv_sql       TYPE string
      RAISING   zcx_sqlite_error.

    METHODS alter_drop_column
      IMPORTING io_statement TYPE REF TO zcl_sqlite_ast_alter_table
      RAISING   zcx_sqlite_error.

    METHODS alter_rewrite_rows
      IMPORTING is_old_table TYPE zcl_sqlite_schema=>ty_table
                is_new_table TYPE zcl_sqlite_schema=>ty_table
                iv_add_value TYPE REF TO zcl_sqlite_value
                iv_add       TYPE abap_bool DEFAULT abap_false
                iv_drop_cid  TYPE i DEFAULT -1
      RAISING   zcx_sqlite_error.

    METHODS validate_drop_column
      IMPORTING io_ast         TYPE REF TO zcl_sqlite_ast_create_table
                is_table       TYPE zcl_sqlite_schema=>ty_table
                iv_column_name TYPE string
      RETURNING VALUE(rv_cid)  TYPE i
      RAISING   zcx_sqlite_error.

    METHODS validate_drop_constraint
      IMPORTING io_constraint  TYPE REF TO zcl_sqlite_ast_constraint
                iv_table_name  TYPE string
                iv_column_name TYPE string
      RAISING   zcx_sqlite_error.

    METHODS validate_drop_index
      IMPORTING is_index       TYPE zcl_sqlite_schema=>ty_index
                it_entries     TYPE zcl_sqlite_catalog=>ty_entries
                iv_column_name TYPE string
      RAISING   zcx_sqlite_error.

    METHODS validate_drop_views
      IMPORTING iv_column_name TYPE string
      RAISING   zcx_sqlite_error.

    METHODS validate_view_query
      IMPORTING io_statement TYPE REF TO zcl_sqlite_ast_node
      RAISING   zcx_sqlite_error.

    METHODS validate_select_references
      IMPORTING io_select TYPE REF TO zcl_sqlite_ast_select
      RAISING   zcx_sqlite_error.

    CLASS-METHODS is_result_alias
      IMPORTING io_expression      TYPE REF TO zcl_sqlite_ast_node
                it_project_columns TYPE zcl_sqlite_project=>ty_columns
      RETURNING VALUE(rv_alias)    TYPE abap_bool.

    CLASS-METHODS add_column_sql
      IMPORTING iv_table_sql  TYPE string
                iv_alter_sql  TYPE string
      RETURNING VALUE(rv_sql) TYPE string.

    CLASS-METHODS drop_column_sql
      IMPORTING iv_table_sql   TYPE string
                iv_column_name TYPE string
      RETURNING VALUE(rv_sql)  TYPE string.

    CLASS-METHODS replace_table_declaration
      IMPORTING iv_sql        TYPE string
                iv_new_name   TYPE string
      RETURNING VALUE(rv_sql) TYPE string.

    CLASS-METHODS replace_index_table
      IMPORTING iv_sql        TYPE string
                iv_new_name   TYPE string
      RETURNING VALUE(rv_sql) TYPE string.

    CLASS-METHODS extract_add_column
      IMPORTING iv_sql        TYPE string
      RETURNING VALUE(rv_sql) TYPE string.

    CLASS-METHODS find_column_list_close
      IMPORTING iv_sql           TYPE string
      RETURNING VALUE(rv_offset) TYPE i.

    CLASS-METHODS keep_column_segment
      IMPORTING iv_sql         TYPE string
                iv_start       TYPE i
                iv_end         TYPE i
                iv_column_name TYPE string
      CHANGING  ct_kept        TYPE string_table.

    CLASS-METHODS replace_identifiers
      IMPORTING iv_sql        TYPE string
                iv_old        TYPE string
                iv_new        TYPE string
      RETURNING VALUE(rv_sql) TYPE string.

    CLASS-METHODS sql_references_table
      IMPORTING iv_sql          TYPE string
                iv_type         TYPE string
                iv_table_name   TYPE string
      RETURNING VALUE(rv_found) TYPE abap_bool.

    CLASS-METHODS quote_identifier
      IMPORTING iv_name        TYPE string
      RETURNING VALUE(rv_name) TYPE string.

    CLASS-METHODS has_identifier
      IMPORTING iv_sql          TYPE string
                iv_name         TYPE string
      RETURNING VALUE(rv_found) TYPE abap_bool.

    CLASS-METHODS catalog_entry
      IMPORTING it_entries      TYPE zcl_sqlite_catalog=>ty_entries
                iv_name         TYPE string
      RETURNING VALUE(rs_entry) TYPE zcl_sqlite_catalog=>ty_entry.

    METHODS rename_sequence
      IMPORTING iv_old_name TYPE string
                iv_new_name TYPE string
      RAISING   zcx_sqlite_error.

    METHODS execute_transaction
      IMPORTING io_statement TYPE REF TO zcl_sqlite_ast_transaction
      RAISING   zcx_sqlite_error.

    METHODS check_open
      RAISING zcx_sqlite_error.

    METHODS refresh_external
      RAISING zcx_sqlite_error.

    METHODS assign_field
      IMPORTING io_value TYPE REF TO zcl_sqlite_value
      CHANGING  cv_field TYPE any
      RAISING   zcx_sqlite_error.

    METHODS field_to_value
      IMPORTING io_type         TYPE REF TO cl_abap_typedescr
                iv_field        TYPE any
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS value_text
      IMPORTING io_value       TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(rv_text) TYPE string
      RAISING   zcx_sqlite_error.

    CLASS-METHODS date_text
      IMPORTING iv_text        TYPE string
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS time_text
      IMPORTING iv_text        TYPE string
      RETURNING VALUE(rv_text) TYPE string.

    METHODS split_script
      IMPORTING iv_sql               TYPE string
      RETURNING VALUE(rt_statements) TYPE string_table.

    METHODS commit_work_if_requested.

    METHODS execute_create_index
      IMPORTING io_statement TYPE REF TO zcl_sqlite_ast_create_index
                iv_sql       TYPE string
      RAISING   zcx_sqlite_error.

    METHODS execute_drop
      IMPORTING io_statement TYPE REF TO zcl_sqlite_ast_drop
      RAISING   zcx_sqlite_error.

    METHODS execute_drop_table
      IMPORTING io_statement TYPE REF TO zcl_sqlite_ast_drop
      RAISING   zcx_sqlite_error.

    METHODS execute_drop_index
      IMPORTING io_statement TYPE REF TO zcl_sqlite_ast_drop
      RAISING   zcx_sqlite_error.

    METHODS execute_drop_view
      IMPORTING io_statement TYPE REF TO zcl_sqlite_ast_drop
      RAISING   zcx_sqlite_error.

    METHODS drop_table_tree
      IMPORTING is_table TYPE zcl_sqlite_schema=>ty_table
      RAISING   zcx_sqlite_error.

    METHODS drop_index_tree
      IMPORTING is_index TYPE zcl_sqlite_schema=>ty_index
      RAISING   zcx_sqlite_error.

    METHODS strip_schema_name
      IMPORTING iv_name        TYPE string
      RETURNING VALUE(rv_name) TYPE string.

    METHODS create_autoindexes
      IMPORTING iv_table_name TYPE string
      RAISING   zcx_sqlite_error.

    METHODS build_index
      IMPORTING is_table TYPE zcl_sqlite_schema=>ty_table
                is_index TYPE zcl_sqlite_schema=>ty_index
      RAISING   zcx_sqlite_error.

    METHODS rebuild_table_indexes
      IMPORTING is_table TYPE zcl_sqlite_schema=>ty_table
      RAISING   zcx_sqlite_error.

    METHODS insert_index_entries
      IMPORTING is_table  TYPE zcl_sqlite_schema=>ty_table
                it_values TYPE zcl_sqlite_record=>ty_values
                iv_rowid  TYPE int8
      RAISING   zcx_sqlite_error.

    METHODS index_key
      IMPORTING is_table         TYPE zcl_sqlite_schema=>ty_table
                is_index         TYPE zcl_sqlite_schema=>ty_index
                it_values        TYPE zcl_sqlite_record=>ty_values
                iv_rowid         TYPE int8
      RETURNING VALUE(rt_values) TYPE zcl_sqlite_record=>ty_values
      RAISING   zcx_sqlite_error.

    METHODS validate_index_statement
      IMPORTING is_table     TYPE zcl_sqlite_schema=>ty_table
                io_statement TYPE REF TO zcl_sqlite_ast_create_index
      RAISING   zcx_sqlite_error.

    METHODS execute_insert
      IMPORTING io_statement  TYPE REF TO zcl_sqlite_ast_insert
      EXPORTING ev_changes    TYPE i
                ev_last_rowid TYPE int8
                es_result     TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS execute_insert_conflict
      IMPORTING io_statement         TYPE REF TO zcl_sqlite_ast_insert
                is_table             TYPE zcl_sqlite_schema=>ty_table
                it_columns           TYPE ty_insert_columns
                it_input_rows        TYPE ty_rows
                it_upserts           TYPE zcl_sqlite_ast_insert=>ty_upserts
                it_returning_columns TYPE zcl_sqlite_project=>ty_columns
      EXPORTING ev_changes           TYPE i
                ev_last_rowid        TYPE int8
                es_result            TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS apply_upsert
      IMPORTING is_table             TYPE zcl_sqlite_schema=>ty_table
                io_upsert            TYPE REF TO zcl_sqlite_ast_upsert
                it_conflicts         TYPE ty_conflicts
                it_candidate_values  TYPE zcl_sqlite_record=>ty_values
                iv_candidate_rowid   TYPE int8
                it_returning_columns TYPE zcl_sqlite_project=>ty_columns
      CHANGING  ct_rows              TYPE ty_memory_rows
                cv_changes           TYPE i
                cv_last_rowid        TYPE int8
                cs_result            TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS execute_delete
      IMPORTING io_statement TYPE REF TO zcl_sqlite_ast_delete
      EXPORTING ev_changes   TYPE i
                es_result    TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS execute_delete_without_rowid
      IMPORTING io_statement TYPE REF TO zcl_sqlite_ast_delete
                is_table     TYPE zcl_sqlite_schema=>ty_table
      EXPORTING ev_changes   TYPE i
                es_result    TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS execute_update
      IMPORTING io_statement TYPE REF TO zcl_sqlite_ast_update
      EXPORTING ev_changes   TYPE i
                es_result    TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS execute_update_conflict
      IMPORTING io_statement TYPE REF TO zcl_sqlite_ast_update
                is_table     TYPE zcl_sqlite_schema=>ty_table
      EXPORTING ev_changes   TYPE i
                es_result    TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS resolve_update_target
      IMPORTING is_table         TYPE zcl_sqlite_schema=>ty_table
                iv_name          TYPE string
      RETURNING VALUE(rs_target) TYPE ty_update_target
      RAISING   zcx_sqlite_error.

    METHODS update_rowid
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
                iv_type         TYPE string
      RETURNING VALUE(rv_rowid) TYPE int8
      RAISING   zcx_sqlite_error.

    METHODS update_context
      IMPORTING is_table          TYPE zcl_sqlite_schema=>ty_table
                iv_table_name     TYPE string
                iv_rowid          TYPE int8
                it_values         TYPE zcl_sqlite_record=>ty_values
      RETURNING VALUE(ro_context) TYPE REF TO zcl_sqlite_row.

    METHODS update_row
      IMPORTING is_table       TYPE zcl_sqlite_schema=>ty_table
                it_assignments TYPE zcl_sqlite_ast_update=>ty_assignments
                io_context     TYPE REF TO zcl_sqlite_row
                it_old_values  TYPE zcl_sqlite_record=>ty_values
                iv_rowid       TYPE int8
      RETURNING VALUE(rs_row)  TYPE ty_update_row
      RAISING   zcx_sqlite_error.

    METHODS check_foreign_key_child
      IMPORTING is_table  TYPE zcl_sqlite_schema=>ty_table
                it_values TYPE zcl_sqlite_record=>ty_values
                iv_rowid  TYPE int8
      RAISING   zcx_sqlite_error.

    METHODS queue_foreign_key_check
      IMPORTING is_table  TYPE zcl_sqlite_schema=>ty_table
                it_values TYPE zcl_sqlite_record=>ty_values
      RAISING   zcx_sqlite_error.

    METHODS clear_foreign_key_checks.

    METHODS check_pending_foreign_keys
      RAISING zcx_sqlite_error.

    METHODS has_foreign_key_assignment
      IMPORTING is_table         TYPE zcl_sqlite_schema=>ty_table
                it_assignments   TYPE zcl_sqlite_ast_update=>ty_assignments
      RETURNING VALUE(rv_result) TYPE abap_bool
      RAISING   zcx_sqlite_error.

    METHODS apply_delete_foreign_keys
      IMPORTING is_table TYPE zcl_sqlite_schema=>ty_table
                it_rows  TYPE ty_memory_rows
                iv_depth TYPE i DEFAULT 0
      RAISING   zcx_sqlite_error.

    METHODS apply_update_foreign_keys
      IMPORTING is_table    TYPE zcl_sqlite_schema=>ty_table
                it_old_rows TYPE ty_memory_rows
                it_new_rows TYPE ty_memory_rows
                iv_depth    TYPE i DEFAULT 0
      RAISING   zcx_sqlite_error.

    METHODS foreign_key_parent
      IMPORTING is_child          TYPE zcl_sqlite_schema=>ty_table
                is_foreign_key    TYPE zcl_sqlite_schema=>ty_foreign_key
      EXPORTING es_parent         TYPE zcl_sqlite_schema=>ty_table
                et_parent_columns TYPE zcl_sqlite_ast_node=>ty_names
      RAISING   zcx_sqlite_error.

    METHODS foreign_key_columns_unique
      IMPORTING is_parent        TYPE zcl_sqlite_schema=>ty_table
                it_columns       TYPE zcl_sqlite_ast_node=>ty_names
      RETURNING VALUE(rv_unique) TYPE abap_bool.

    METHODS foreign_key_name_in_list
      IMPORTING it_names        TYPE zcl_sqlite_ast_node=>ty_names
                iv_name         TYPE string
      RETURNING VALUE(rv_found) TYPE abap_bool.

    METHODS foreign_key_index_has_column
      IMPORTING is_index        TYPE zcl_sqlite_schema=>ty_index
                iv_name         TYPE string
      RETURNING VALUE(rv_found) TYPE abap_bool.

    METHODS foreign_key_value
      IMPORTING is_table        TYPE zcl_sqlite_schema=>ty_table
                iv_name         TYPE string
                it_values       TYPE zcl_sqlite_record=>ty_values
                iv_rowid        TYPE int8
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value.

    METHODS foreign_key_values
      IMPORTING is_table         TYPE zcl_sqlite_schema=>ty_table
                it_columns       TYPE zcl_sqlite_ast_node=>ty_names
                it_values        TYPE zcl_sqlite_record=>ty_values
                iv_rowid         TYPE int8
      RETURNING VALUE(rt_values) TYPE zcl_sqlite_record=>ty_values.

    METHODS foreign_key_child_row_matches
      IMPORTING is_parent         TYPE zcl_sqlite_schema=>ty_table
                is_child          TYPE zcl_sqlite_schema=>ty_table
                is_foreign_key    TYPE zcl_sqlite_schema=>ty_foreign_key
                it_parent_columns TYPE zcl_sqlite_ast_node=>ty_names
                it_parent_values  TYPE zcl_sqlite_record=>ty_values
                is_row            TYPE ty_memory_row
      RETURNING VALUE(rv_matches) TYPE abap_bool
      RAISING   zcx_sqlite_error.

    METHODS foreign_key_column
      IMPORTING is_table         TYPE zcl_sqlite_schema=>ty_table
                iv_name          TYPE string
      RETURNING VALUE(rs_column) TYPE zcl_sqlite_schema=>ty_column.

    METHODS foreign_key_keys_equal
      IMPORTING is_parent       TYPE zcl_sqlite_schema=>ty_table
                it_columns      TYPE zcl_sqlite_ast_node=>ty_names
                it_old_values   TYPE zcl_sqlite_record=>ty_values
                iv_old_rowid    TYPE int8
                it_new_values   TYPE zcl_sqlite_record=>ty_values
                iv_new_rowid    TYPE int8
      RETURNING VALUE(rv_equal) TYPE abap_bool
      RAISING   zcx_sqlite_error.

    METHODS apply_foreign_key_child_action
      IMPORTING is_parent            TYPE zcl_sqlite_schema=>ty_table
                is_child             TYPE zcl_sqlite_schema=>ty_table
                is_foreign_key       TYPE zcl_sqlite_schema=>ty_foreign_key
                it_parent_columns    TYPE zcl_sqlite_ast_node=>ty_names
                it_parent_values     TYPE zcl_sqlite_record=>ty_values
                iv_parent_rowid      TYPE int8
                it_new_parent_values TYPE zcl_sqlite_record=>ty_values
                iv_new_parent_rowid  TYPE int8
                iv_action            TYPE string
                iv_delete            TYPE abap_bool DEFAULT abap_false
                iv_depth             TYPE i
      RAISING   zcx_sqlite_error.

    METHODS update_foreign_key_rows
      IMPORTING is_parent            TYPE zcl_sqlite_schema=>ty_table
                is_child             TYPE zcl_sqlite_schema=>ty_table
                is_foreign_key       TYPE zcl_sqlite_schema=>ty_foreign_key
                it_parent_columns    TYPE zcl_sqlite_ast_node=>ty_names
                it_parent_values     TYPE zcl_sqlite_record=>ty_values
                iv_parent_rowid      TYPE int8
                it_new_parent_values TYPE zcl_sqlite_record=>ty_values
                iv_new_parent_rowid  TYPE int8
                iv_action            TYPE string
                iv_depth             TYPE i
      RAISING   zcx_sqlite_error.

    METHODS delete_foreign_key_rows
      IMPORTING is_child TYPE zcl_sqlite_schema=>ty_table
                it_rows  TYPE ty_memory_rows
                iv_depth TYPE i
      RAISING   zcx_sqlite_error.

    METHODS foreign_key_error
      RAISING   zcx_sqlite_error.

    METHODS foreign_key_mismatch
      IMPORTING is_child  TYPE zcl_sqlite_schema=>ty_table
                is_parent TYPE zcl_sqlite_schema=>ty_table
      RAISING   zcx_sqlite_error.

    METHODS rowid_select_name
      IMPORTING is_table       TYPE zcl_sqlite_schema=>ty_table
      RETURNING VALUE(rv_name) TYPE string
      RAISING   zcx_sqlite_error.

    METHODS build_insert_columns
      IMPORTING io_statement      TYPE REF TO zcl_sqlite_ast_insert
                it_table_columns  TYPE zcl_sqlite_schema=>ty_columns
      RETURNING VALUE(rt_columns) TYPE ty_insert_columns
      RAISING   zcx_sqlite_error.

    METHODS insert_one
      IMPORTING is_table     TYPE zcl_sqlite_schema=>ty_table
                it_columns   TYPE ty_insert_columns
                it_input     TYPE ty_row
                iv_max_rowid TYPE int8
                iv_have_max  TYPE abap_bool
                iv_seq       TYPE int8 DEFAULT 0
                iv_have_seq  TYPE abap_bool DEFAULT abap_false
      EXPORTING et_values    TYPE zcl_sqlite_record=>ty_values
                es_result    TYPE ty_insert_result
      RAISING   zcx_sqlite_error.

    METHODS build_insert_row
      IMPORTING is_table     TYPE zcl_sqlite_schema=>ty_table
                it_columns   TYPE ty_insert_columns
                it_input     TYPE ty_row
                iv_max_rowid TYPE int8
                iv_have_max  TYPE abap_bool
                iv_seq       TYPE int8 DEFAULT 0
                iv_have_seq  TYPE abap_bool DEFAULT abap_false
      EXPORTING et_values    TYPE zcl_sqlite_record=>ty_values
                es_result    TYPE ty_insert_result
      RAISING   zcx_sqlite_error.

    METHODS ensure_sequence_table
      RAISING   zcx_sqlite_error.

    METHODS read_sequence
      IMPORTING iv_table TYPE string
      EXPORTING ev_seq   TYPE int8
                ev_found TYPE abap_bool
      RAISING   zcx_sqlite_error.

    METHODS set_sequence
      IMPORTING is_table     TYPE zcl_sqlite_schema=>ty_table
                iv_new_seq   TYPE int8
      CHANGING  cv_seq       TYPE int8
                cv_have_seq  TYPE abap_bool
                cv_seq_dirty TYPE abap_bool.

    METHODS write_sequence
      IMPORTING iv_table TYPE string
                iv_seq   TYPE int8
      RAISING   zcx_sqlite_error.

    METHODS remove_sequence
      IMPORTING iv_table TYPE string
      RAISING   zcx_sqlite_error.

    METHODS write_insert_row
      IMPORTING is_table          TYPE zcl_sqlite_schema=>ty_table
                it_values         TYPE zcl_sqlite_record=>ty_values
                iv_rowid          TYPE int8
                iv_update_indexes TYPE abap_bool DEFAULT abap_true
      RAISING   zcx_sqlite_error.

    METHODS read_table_rows
      IMPORTING is_table       TYPE zcl_sqlite_schema=>ty_table
      RETURNING VALUE(rt_rows) TYPE ty_memory_rows
      RAISING   zcx_sqlite_error.

    METHODS write_table_rows
      IMPORTING is_table TYPE zcl_sqlite_schema=>ty_table
                it_rows  TYPE ty_memory_rows
      RAISING   zcx_sqlite_error.

    METHODS write_without_rowid_rows
      IMPORTING is_table TYPE zcl_sqlite_schema=>ty_table
                it_rows  TYPE ty_memory_rows
      RAISING   zcx_sqlite_error.

    METHODS primary_key_values
      IMPORTING is_table         TYPE zcl_sqlite_schema=>ty_table
                it_values        TYPE zcl_sqlite_record=>ty_values
      RETURNING VALUE(rt_values) TYPE zcl_sqlite_record=>ty_values
      RAISING   zcx_sqlite_error.

    METHODS primary_key_collations
      IMPORTING is_table         TYPE zcl_sqlite_schema=>ty_table
      RETURNING VALUE(rt_values) TYPE string_table.

    METHODS wr_pk_constraint_text
      IMPORTING is_table       TYPE zcl_sqlite_schema=>ty_table
      RETURNING VALUE(rv_text) TYPE string.

    METHODS column_value
      IMPORTING is_table        TYPE zcl_sqlite_schema=>ty_table
                iv_name         TYPE string
                it_values       TYPE zcl_sqlite_record=>ty_values
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value.

    METHODS index_has_column
      IMPORTING is_index        TYPE zcl_sqlite_schema=>ty_index
                iv_name         TYPE string
      RETURNING VALUE(rv_found) TYPE abap_bool.

    METHODS to_storage_values
      IMPORTING is_table         TYPE zcl_sqlite_schema=>ty_table
                it_values        TYPE zcl_sqlite_record=>ty_values
      RETURNING VALUE(rt_values) TYPE zcl_sqlite_record=>ty_values
      RAISING   zcx_sqlite_error.

    METHODS from_storage_values
      IMPORTING is_table         TYPE zcl_sqlite_schema=>ty_table
                it_values        TYPE zcl_sqlite_record=>ty_values
      RETURNING VALUE(rt_values) TYPE zcl_sqlite_record=>ty_values
      RAISING   zcx_sqlite_error.

    METHODS find_conflicts
      IMPORTING is_table            TYPE zcl_sqlite_schema=>ty_table
                it_values           TYPE zcl_sqlite_record=>ty_values
                iv_rowid            TYPE int8
                it_rows             TYPE ty_memory_rows
                iv_ignore_rowid     TYPE int8 OPTIONAL
      RETURNING VALUE(rt_conflicts) TYPE ty_conflicts
      RAISING   zcx_sqlite_error.

    METHODS target_matches
      IMPORTING is_table          TYPE zcl_sqlite_schema=>ty_table
                is_conflict       TYPE ty_conflict
                it_target_columns TYPE zcl_sqlite_ast_upsert=>ty_target_columns
      RETURNING VALUE(rv_match)   TYPE abap_bool
      RAISING   zcx_sqlite_error.

    METHODS matching_upsert
      IMPORTING it_upserts       TYPE zcl_sqlite_ast_insert=>ty_upserts
                it_conflicts     TYPE ty_conflicts
                is_table         TYPE zcl_sqlite_schema=>ty_table
                it_rows          TYPE ty_memory_rows
      RETURNING VALUE(ro_upsert) TYPE REF TO zcl_sqlite_ast_upsert
      RAISING   zcx_sqlite_error.

    METHODS upsert_context
      IMPORTING is_table          TYPE zcl_sqlite_schema=>ty_table
                it_old_values     TYPE zcl_sqlite_record=>ty_values
                iv_rowid          TYPE int8
                it_excluded       TYPE zcl_sqlite_record=>ty_values
      RETURNING VALUE(ro_context) TYPE REF TO zcl_sqlite_row
      RAISING   zcx_sqlite_error.

    METHODS prepare_returning
      IMPORTING is_table     TYPE zcl_sqlite_schema=>ty_table
                it_returning TYPE zcl_sqlite_ast_result_column=>ty_list
      EXPORTING et_columns   TYPE zcl_sqlite_project=>ty_columns
                es_result    TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS add_returning_row
      IMPORTING is_table   TYPE zcl_sqlite_schema=>ty_table
                it_values  TYPE zcl_sqlite_record=>ty_values
                iv_rowid   TYPE int8
                it_columns TYPE zcl_sqlite_project=>ty_columns
      CHANGING  cs_result  TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS add_returning_if_requested
      IMPORTING is_table   TYPE zcl_sqlite_schema=>ty_table
                it_values  TYPE zcl_sqlite_record=>ty_values
                iv_rowid   TYPE int8
                it_columns TYPE zcl_sqlite_project=>ty_columns
      CHANGING  cs_result  TYPE ty_result
      RAISING   zcx_sqlite_error.

    METHODS max_memory_rowid
      IMPORTING it_rows      TYPE ty_memory_rows
      EXPORTING ev_max_rowid TYPE int8
                ev_have_max  TYPE abap_bool.

    METHODS find_memory_row
      IMPORTING it_rows         TYPE ty_memory_rows
                iv_rowid        TYPE int8
      RETURNING VALUE(rv_index) TYPE i.

    METHODS remove_conflict_rows
      IMPORTING it_conflicts TYPE ty_conflicts
      CHANGING  ct_rows      TYPE ty_memory_rows.

    METHODS max_rowid
      IMPORTING is_table     TYPE zcl_sqlite_schema=>ty_table
      EXPORTING ev_max_rowid TYPE int8
                ev_have_max  TYPE abap_bool
      RAISING   zcx_sqlite_error.

    CLASS-METHODS normalized_sql
      IMPORTING iv_sql        TYPE string
      RETURNING VALUE(rv_sql) TYPE string.

    METHODS build_from_list
      IMPORTING it_from        TYPE zcl_sqlite_ast_select=>ty_from
                io_planner     TYPE REF TO zcl_sqlite_planner
                io_outer       TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(rs_plan) TYPE ty_from_plan
      RAISING   zcx_sqlite_error.

    METHODS build_from
      IMPORTING io_item        TYPE REF TO zcl_sqlite_ast_node
                io_planner     TYPE REF TO zcl_sqlite_planner
                io_outer       TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(rs_plan) TYPE ty_from_plan
      RAISING   zcx_sqlite_error.

    METHODS build_table
      IMPORTING io_table_ref   TYPE REF TO zcl_sqlite_ast_table_ref
                io_planner     TYPE REF TO zcl_sqlite_planner
                io_outer       TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(rs_plan) TYPE ty_from_plan
      RAISING   zcx_sqlite_error.

    METHODS build_view
      IMPORTING io_table_ref   TYPE REF TO zcl_sqlite_ast_table_ref
                is_view        TYPE zcl_sqlite_schema=>ty_view
                io_outer       TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(rs_plan) TYPE ty_from_plan
      RAISING   zcx_sqlite_error.

    METHODS build_join
      IMPORTING io_join        TYPE REF TO zcl_sqlite_ast_join
                io_planner     TYPE REF TO zcl_sqlite_planner
                io_outer       TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(rs_plan) TYPE ty_from_plan
      RAISING   zcx_sqlite_error.

    METHODS build_subquery
      IMPORTING io_subquery_ref TYPE REF TO zcl_sqlite_ast_subquery_ref
                io_outer        TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(rs_plan)  TYPE ty_from_plan
      RAISING   zcx_sqlite_error.

    METHODS combine_plans
      IMPORTING is_left        TYPE ty_from_plan
                is_right       TYPE ty_from_plan
                iv_join_type   TYPE string
                io_on          TYPE REF TO zcl_sqlite_ast_node OPTIONAL
                it_using       TYPE zcl_sqlite_join=>ty_names OPTIONAL
      RETURNING VALUE(rs_plan) TYPE ty_from_plan
      RAISING   zcx_sqlite_error.

    METHODS natural_columns
      IMPORTING is_left         TYPE ty_from_plan
                is_right        TYPE ty_from_plan
      RETURNING VALUE(rt_names) TYPE zcl_sqlite_join=>ty_names.

    METHODS validate_using
      IMPORTING is_left  TYPE ty_from_plan
                is_right TYPE ty_from_plan
                it_using TYPE zcl_sqlite_join=>ty_names
      RAISING   zcx_sqlite_error.

    METHODS project_columns
      IMPORTING it_result_columns TYPE zcl_sqlite_ast_select=>ty_columns
                it_table_columns  TYPE ty_from_columns OPTIONAL
      RETURNING VALUE(rt_columns) TYPE zcl_sqlite_project=>ty_columns
      RAISING   zcx_sqlite_error.

    METHODS star_qualifier
      IMPORTING io_expression       TYPE REF TO zcl_sqlite_ast_node
      RETURNING VALUE(rv_qualifier) TYPE string.

    METHODS resolve_order_terms
      IMPORTING it_order_by        TYPE zcl_sqlite_ast_order_by=>ty_list
                it_project_columns TYPE zcl_sqlite_project=>ty_columns
                it_table_columns   TYPE ty_from_columns OPTIONAL
                iv_visible_count   TYPE i
      RETURNING VALUE(rs_result)   TYPE ty_order_result
      RAISING   zcx_sqlite_error.

    METHODS resolve_group_by
      IMPORTING it_group_by           TYPE zcl_sqlite_ast_select=>ty_expressions
                it_project_columns    TYPE zcl_sqlite_project=>ty_columns
                iv_visible_count      TYPE i
      RETURNING VALUE(rt_expressions) TYPE zcl_sqlite_ast_select=>ty_expressions
      RAISING   zcx_sqlite_error.

    METHODS is_star
      IMPORTING io_expression  TYPE REF TO zcl_sqlite_ast_node
      RETURNING VALUE(rv_star) TYPE abap_bool.

    METHODS simple_column_name
      IMPORTING iv_name        TYPE string
      RETURNING VALUE(rv_name) TYPE string.

    METHODS expression_collation
      IMPORTING io_expression       TYPE REF TO zcl_sqlite_ast_node
                it_table_columns    TYPE ty_from_columns OPTIONAL
      RETURNING VALUE(rv_collation) TYPE string
      RAISING   zcx_sqlite_error.

    METHODS from_column_collation
      IMPORTING it_columns          TYPE ty_from_columns
                iv_name             TYPE string
      RETURNING VALUE(rv_collation) TYPE string.

    METHODS row_context
      IMPORTING is_table          TYPE zcl_sqlite_schema=>ty_table
                iv_table_name     TYPE string OPTIONAL
                it_values         TYPE zcl_sqlite_record=>ty_values
                iv_rowid          TYPE int8
      RETURNING VALUE(ro_context) TYPE REF TO zcl_sqlite_row.

    METHODS check_row
      IMPORTING is_table   TYPE zcl_sqlite_schema=>ty_table
                io_context TYPE REF TO zif_sqlite_eval_context
      RAISING   zcx_sqlite_error.

    METHODS check_failed
      IMPORTING is_check TYPE zcl_sqlite_schema=>ty_check
      RAISING   zcx_sqlite_error.

    METHODS index_collations
      IMPORTING is_table             TYPE zcl_sqlite_schema=>ty_table
                is_index             TYPE zcl_sqlite_schema=>ty_index
      RETURNING VALUE(rt_collations) TYPE string_table.

    METHODS unique_constraint_text
      IMPORTING is_table       TYPE zcl_sqlite_schema=>ty_table
                is_index       TYPE zcl_sqlite_schema=>ty_index
      RETURNING VALUE(rv_text) TYPE string.

    METHODS primary_key_constraint_text
      IMPORTING is_table       TYPE zcl_sqlite_schema=>ty_table
      RETURNING VALUE(rv_text) TYPE string.

ENDCLASS.


CLASS zcl_sqlite_database IMPLEMENTATION.

  METHOD open.
    DATA lo_vfs    TYPE REF TO zif_sqlite_vfs.
    DATA lo_file   TYPE REF TO zif_sqlite_file.
    DATA lo_pager  TYPE REF TO zcl_sqlite_pager.
    DATA lo_schema TYPE REF TO zcl_sqlite_schema.
    DATA lv_page   TYPE xstring.

    IF io_vfs IS BOUND.
      lo_vfs = io_vfs.
    ELSE.
      lo_vfs = NEW zcl_sqlite_vfs_table( ).
    ENDIF.

    IF lo_vfs->exists( iv_name ) = abap_false.
      IF iv_create = abap_false.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_cantopen
            iv_message = |unable to open database file: { iv_name }|.
      ENDIF.

      lv_page = empty_page( ).
      lo_file = lo_vfs->open( iv_name ).
      TRY.
          lo_file->write( iv_offset = 0
                          iv_data   = lv_page ).
          lo_file->sync( ).
          lo_file->close( ).
        CATCH cx_sy_range_out_of_bounds.
          lo_file->close( ).
          lo_vfs->delete( iv_name ).
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code    = zcx_sqlite_error=>sqlite_ioerr
              iv_message = |could not write new database { iv_name }|.
      ENDTRY.
    ENDIF.

    lo_file = lo_vfs->open( iv_name ).
    lo_pager = NEW zcl_sqlite_pager( lo_file ).
    lo_schema = zcl_sqlite_schema=>read( lo_pager ).

    ro_database = NEW zcl_sqlite_database(
      io_file   = lo_file
      io_vfs    = lo_vfs
      io_pager  = lo_pager
      io_schema = lo_schema ).
  ENDMETHOD.

  METHOD constructor.
    mo_file = io_file.
    mo_vfs = io_vfs.
    mo_pager = io_pager.
    mo_schema = io_schema.
  ENDMETHOD.

  METHOD empty_page.
    DATA lv_tree  TYPE xstring.
    DATA lv_zeros TYPE xstring.

    lv_tree = '0000000000000000'.
    TRY.
        lv_tree = zcl_sqlite_bytes=>write_u8(
          iv_data   = lv_tree
          iv_offset = 0
          iv_value  = zcl_sqlite_page=>c_table_leaf ).
        lv_tree = zcl_sqlite_bytes=>write_u16(
          iv_data   = lv_tree
          iv_offset = 5
          iv_value  = CONV int8( zcl_sqlite_header=>c_default_page_size ) ).
      CATCH cx_sy_conversion_overflow cx_sy_range_out_of_bounds.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_internal
            iv_message = 'could not build an empty sqlite_schema page'.
    ENDTRY.

    lv_zeros = repeat(
      val = '00'
      occ = zcl_sqlite_header=>c_default_page_size
          - zcl_sqlite_header=>c_header_size
          - xstrlen( lv_tree ) ).
    rv_page = zcl_sqlite_header=>build( ) && lv_tree && lv_zeros.
  ENDMETHOD.

  METHOD close.
    IF mo_pager IS BOUND.
      mo_pager->rollback( ).
    ENDIF.
    IF mo_file IS BOUND.
      mo_file->close( ).
    ENDIF.
    CLEAR mo_file.
    CLEAR mo_vfs.
    CLEAR mo_pager.
    CLEAR mo_schema.
    CLEAR mv_last_insert_rowid.
    CLEAR mv_changes.
    CLEAR mv_in_transaction.
  ENDMETHOD.

  METHOD last_insert_rowid.
    rv_rowid = mv_last_insert_rowid.
  ENDMETHOD.

  METHOD changes.
    rv_changes = mv_changes.
  ENDMETHOD.

  METHOD set_auto_commit_work.
    mv_auto_commit_work = iv_auto_commit_work.
  ENDMETHOD.

  METHOD check_open.
    IF mo_pager IS NOT BOUND OR mo_schema IS NOT BOUND.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_misuse
          iv_message = 'database is closed'.
    ENDIF.
  ENDMETHOD.

  METHOD refresh_external.
    DATA ls_before TYPE zcl_sqlite_header=>ty_header.

    IF mo_pager IS NOT BOUND.
      RETURN.
    ENDIF.

    ls_before = mo_pager->header( ).
    IF mo_pager->refresh( ) = abap_false.
      RETURN.
    ENDIF.

    IF mo_pager->header( )-schema_cookie <> ls_before-schema_cookie.
      mo_schema = zcl_sqlite_schema=>read( mo_pager ).
    ENDIF.
  ENDMETHOD.

  METHOD prepare.
    check_open( ).

    ro_statement = NEW zcl_sqlite_statement(
      io_database = me
      iv_sql      = iv_sql ).
  ENDMETHOD.

  METHOD query.
    DATA lo_statement TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_with      TYPE REF TO zcl_sqlite_ast_with.
    DATA ls_statement TYPE ty_statement.

    check_open( ).
    refresh_external( ).
    lo_statement = zcl_sqlite_parser=>parse_statement( iv_sql ).
    IF lo_statement IS INSTANCE OF zcl_sqlite_ast_with.
      lo_with ?= lo_statement.
      IF is_query_statement( lo_with->get_statement( ) ) = abap_true.
        rs_result = query_with( lo_with ).
        RETURN.
      ENDIF.

      ls_statement = classify_statement( lo_with->get_statement( ) ).
      IF has_returning( ls_statement ) = abap_false.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING iv_message = 'only SELECT statements are supported'.
      ENDIF.
      rs_result = execute_with(
        io_with      = lo_with
        is_statement = ls_statement
        iv_sql       = iv_sql ).
      RETURN.
    ENDIF.

    IF is_query_statement( lo_statement ) = abap_true.
      rs_result = query_any( lo_statement ).
      RETURN.
    ENDIF.

    ls_statement = classify_statement( lo_statement ).
    IF has_returning( ls_statement ) = abap_false.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING iv_message = 'only SELECT statements are supported'.
    ENDIF.
    rs_result = execute_statement(
      is_statement = ls_statement
      iv_sql       = iv_sql ).
  ENDMETHOD.

  METHOD open_query.
    DATA lo_statement TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_select    TYPE REF TO zcl_sqlite_ast_select.
    DATA lo_previous  TYPE REF TO zif_sqlite_subquery_runner.
    DATA lo_error     TYPE REF TO zcx_sqlite_error.
    DATA ls_plan      TYPE ty_select_plan.
    DATA ls_column    TYPE zcl_sqlite_project=>ty_column.

    check_open( ).
    refresh_external( ).
    lo_statement = zcl_sqlite_parser=>parse_statement( iv_sql ).
    IF lo_statement IS NOT INSTANCE OF zcl_sqlite_ast_select.
      RETURN.
    ENDIF.

    lo_select ?= lo_statement.
    ls_plan = build_select_plan( lo_select ).
    IF ls_plan-operator IS NOT BOUND.
      RETURN.
    ENDIF.

    lo_previous = zcl_sqlite_expr_eval=>get_subquery_runner( ).
    zcl_sqlite_expr_eval=>set_subquery_runner( me ).
    TRY.
        ls_plan-operator->open( ).
      CATCH zcx_sqlite_error INTO lo_error.
        ls_plan-operator->close( ).
        zcl_sqlite_expr_eval=>set_subquery_runner( lo_previous ).
        RAISE EXCEPTION lo_error.
    ENDTRY.
    zcl_sqlite_expr_eval=>set_subquery_runner( lo_previous ).

    LOOP AT ls_plan-columns INTO ls_column FROM 1 TO ls_plan-visible_count.
      APPEND ls_column-name TO rs_stream-columns.
    ENDLOOP.
    rs_stream-operator = ls_plan-operator.
  ENDMETHOD.

  METHOD next_query.
    DATA lo_previous TYPE REF TO zif_sqlite_subquery_runner.
    DATA lo_error    TYPE REF TO zcx_sqlite_error.

    lo_previous = zcl_sqlite_expr_eval=>get_subquery_runner( ).
    zcl_sqlite_expr_eval=>set_subquery_runner( me ).
    TRY.
        rv_found = io_operator->next( ).
      CATCH zcx_sqlite_error INTO lo_error.
        io_operator->close( ).
        zcl_sqlite_expr_eval=>set_subquery_runner( lo_previous ).
        RAISE EXCEPTION lo_error.
    ENDTRY.
    zcl_sqlite_expr_eval=>set_subquery_runner( lo_previous ).
  ENDMETHOD.

  METHOD zif_sqlite_subquery_runner~run.
    IF is_query_statement( io_statement ) = abap_false.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING iv_message = 'unsupported subquery'.
    ENDIF.

    rs_result = query_any(
      io_statement = io_statement
      io_outer     = io_outer ).
  ENDMETHOD.

  METHOD query_select.
    rs_result = query_any(
      io_statement = io_select
      io_outer     = io_outer ).
  ENDMETHOD.

  METHOD query_any.
    DATA lo_previous TYPE REF TO zif_sqlite_subquery_runner.
    DATA lo_error    TYPE REF TO zcx_sqlite_error.

    lo_previous = zcl_sqlite_expr_eval=>get_subquery_runner( ).
    zcl_sqlite_expr_eval=>set_subquery_runner( me ).
    TRY.
        rs_result = query_component(
          io_statement = io_statement
          io_outer     = io_outer ).
        zcl_sqlite_expr_eval=>set_subquery_runner( lo_previous ).
      CATCH zcx_sqlite_error INTO lo_error.
        zcl_sqlite_expr_eval=>set_subquery_runner( lo_previous ).
        RAISE EXCEPTION lo_error.
    ENDTRY.
  ENDMETHOD.

  METHOD query_component.
    DATA lo_select       TYPE REF TO zcl_sqlite_ast_select.
    DATA lo_values       TYPE REF TO zcl_sqlite_ast_values.
    DATA lo_compound     TYPE REF TO zcl_sqlite_ast_compound.
    DATA lo_subquery_ref TYPE REF TO zcl_sqlite_ast_subquery_ref.
    DATA lo_with         TYPE REF TO zcl_sqlite_ast_with.
    DATA lo_pragma       TYPE REF TO zcl_sqlite_ast_pragma.
    DATA lo_explain      TYPE REF TO zcl_sqlite_ast_explain.

    IF io_statement IS INSTANCE OF zcl_sqlite_ast_select.
      lo_select ?= io_statement.
      rs_result = query_select_internal(
        io_select = lo_select
        io_outer  = io_outer ).
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_values.
      lo_values ?= io_statement.
      rs_result = query_values_internal( lo_values ).
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_compound.
      lo_compound ?= io_statement.
      rs_result = query_compound_internal(
        io_compound = lo_compound
        io_outer    = io_outer ).
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_subquery_ref.
      lo_subquery_ref ?= io_statement.
      rs_result = query_component(
        io_statement = lo_subquery_ref->get_statement( )
        io_outer     = io_outer ).
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_with.
      lo_with ?= io_statement.
      rs_result = query_with(
        io_with  = lo_with
        io_outer = io_outer ).
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_pragma.
      lo_pragma ?= io_statement.
      rs_result = query_pragma( lo_pragma ).
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_explain.
      lo_explain ?= io_statement.
      rs_result = query_explain( lo_explain ).
    ELSE.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING iv_message = 'unsupported query statement'.
    ENDIF.
  ENDMETHOD.

  METHOD query_values_internal.
    DATA lo_row          TYPE REF TO zcl_sqlite_ast_values_row.
    DATA lo_expression   TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_value        TYPE REF TO zcl_sqlite_value.
    DATA lt_expressions  TYPE zcl_sqlite_ast_node=>ty_nodes.
    DATA lt_row          TYPE zcl_sqlite_record=>ty_values.
    DATA lv_column_count TYPE i.
    DATA lv_index        TYPE i.

    check_open( ).

    LOOP AT io_values->get_rows( ) INTO lo_row.
      lt_expressions = lo_row->get_values( ).
      IF lv_column_count = 0.
        lv_column_count = lines( lt_expressions ).
      ELSEIF lines( lt_expressions ) <> lv_column_count.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING iv_message = 'all VALUES must have the same number of terms'.
      ENDIF.

      CLEAR lt_row.
      LOOP AT lt_expressions INTO lo_expression.
        lo_value = zcl_sqlite_expr_eval=>evaluate( lo_expression ).
        APPEND lo_value TO lt_row.
      ENDLOOP.
      APPEND lt_row TO rs_result-rows.
    ENDLOOP.

    DO lv_column_count TIMES.
      lv_index = sy-index.
      APPEND |column{ lv_index }| TO rs_result-columns.
    ENDDO.

    IF lines( io_values->get_order_by( ) ) > 0.
      rs_result = sort_result_rows(
        is_result = rs_result
        it_terms  = resolve_result_order_terms(
          it_order_by = io_values->get_order_by( )
          it_columns  = rs_result-columns ) ).
    ENDIF.
    rs_result = limit_result_rows(
      is_result = rs_result
      io_limit  = io_values->get_limit( )
      io_offset = io_values->get_offset( ) ).
  ENDMETHOD.

  METHOD query_compound_internal.
    DATA rs_left         TYPE ty_result.
    DATA rs_right        TYPE ty_result.
    DATA lt_terms        TYPE zcl_sqlite_sort=>ty_terms.
    DATA ls_row          TYPE ty_row.
    DATA lv_operator     TYPE string.
    DATA lv_distinct     TYPE abap_bool.
    DATA lv_auto_sort    TYPE abap_bool.

    rs_left = query_component(
      io_statement = io_compound->get_left( )
      io_outer     = io_outer ).
    rs_right = query_component(
      io_statement = io_compound->get_right( )
      io_outer     = io_outer ).

    lv_operator = io_compound->get_operator( ).
    IF io_compound->is_all( ) = abap_true.
      lv_operator = lv_operator && ' ALL'.
    ENDIF.
    IF lines( rs_left-columns ) <> lines( rs_right-columns ).
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_message = |SELECTs to the left and right of { lv_operator } do not have| &&
                       | the same number of result columns|.
    ENDIF.

    rs_result-columns = rs_left-columns.
    lv_distinct = xsdbool( io_compound->is_all( ) = abap_false ).
    lv_auto_sort = lv_distinct.

    CASE io_compound->get_operator( ).
      WHEN 'UNION'.
        IF lv_distinct = abap_false.
          rs_result-rows = rs_left-rows.
          APPEND LINES OF rs_right-rows TO rs_result-rows.
        ELSE.
          LOOP AT rs_left-rows INTO ls_row.
            IF has_result_row( it_rows = rs_result-rows
                               is_row  = ls_row ) = abap_false.
              APPEND ls_row TO rs_result-rows.
            ENDIF.
          ENDLOOP.
          LOOP AT rs_right-rows INTO ls_row.
            IF has_result_row( it_rows = rs_result-rows
                               is_row  = ls_row ) = abap_false.
              APPEND ls_row TO rs_result-rows.
            ENDIF.
          ENDLOOP.
        ENDIF.
      WHEN 'INTERSECT'.
        LOOP AT rs_left-rows INTO ls_row.
          IF has_result_row( it_rows = rs_result-rows
                             is_row  = ls_row ) = abap_true.
            CONTINUE.
          ENDIF.
          IF has_result_row( it_rows = rs_right-rows
                             is_row  = ls_row ) = abap_true.
            APPEND ls_row TO rs_result-rows.
          ENDIF.
        ENDLOOP.
      WHEN 'EXCEPT'.
        LOOP AT rs_left-rows INTO ls_row.
          IF has_result_row( it_rows = rs_result-rows
                             is_row  = ls_row ) = abap_true.
            CONTINUE.
          ENDIF.
          IF has_result_row( it_rows = rs_right-rows
                             is_row  = ls_row ) = abap_false.
            APPEND ls_row TO rs_result-rows.
          ENDIF.
        ENDLOOP.
      WHEN OTHERS.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING iv_message = |unsupported compound operator: { io_compound->get_operator( ) }|.
    ENDCASE.

    IF lv_auto_sort = abap_true.
      rs_result = sort_result_rows(
        is_result = rs_result
        it_terms  = build_result_sort_terms( lines( rs_result-columns ) ) ).
    ENDIF.

    IF lines( io_compound->get_order_by( ) ) > 0.
      lt_terms = resolve_result_order_terms(
        it_order_by = io_compound->get_order_by( )
        it_columns  = rs_result-columns ).
      rs_result = sort_result_rows(
        is_result = rs_result
        it_terms  = lt_terms ).
    ENDIF.

    rs_result = limit_result_rows(
      is_result = rs_result
      io_limit  = io_compound->get_limit( )
      io_offset = io_compound->get_offset( ) ).
  ENDMETHOD.

  METHOD query_with.
    DATA lt_previous TYPE ty_cte_scopes.
    DATA lo_error    TYPE REF TO zcx_sqlite_error.

    lt_previous = enter_with_scope( io_with ).
    TRY.
        IF is_query_statement( io_with->get_statement( ) ) = abap_false.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING iv_message = 'unsupported query statement'.
        ENDIF.

        rs_result = query_any(
          io_statement = io_with->get_statement( )
          io_outer     = io_outer ).
        mt_cte_scope = lt_previous.
      CATCH zcx_sqlite_error INTO lo_error.
        mt_cte_scope = lt_previous.
        RAISE EXCEPTION lo_error.
    ENDTRY.
  ENDMETHOD.

  METHOD execute_with.
    DATA lt_previous TYPE ty_cte_scopes.
    DATA lo_error    TYPE REF TO zcx_sqlite_error.

    lt_previous = enter_with_scope( io_with ).
    TRY.
        rs_result = execute_statement(
          is_statement = is_statement
          iv_sql       = iv_sql ).
        mt_cte_scope = lt_previous.
      CATCH zcx_sqlite_error INTO lo_error.
        mt_cte_scope = lt_previous.
        RAISE EXCEPTION lo_error.
    ENDTRY.
  ENDMETHOD.

  METHOD enter_with_scope.
    DATA lt_scope  TYPE ty_cte_scopes.
    DATA lt_names  TYPE ty_upper_names.
    DATA lo_cte    TYPE REF TO zcl_sqlite_ast_cte.
    DATA ls_cte    TYPE ty_cte_scope.
    DATA lv_name   TYPE string.
    DATA lv_upper  TYPE string.

    rt_previous = mt_cte_scope.
    lt_scope = mt_cte_scope.

    LOOP AT io_with->get_ctes( ) INTO lo_cte.
      lv_name = lo_cte->get_name( ).
      lv_upper = to_upper( lv_name ).
      READ TABLE lt_names TRANSPORTING NO FIELDS
        WITH KEY table_line = lv_upper.
      IF sy-subrc = 0.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING iv_message = |duplicate WITH table name: { lv_name }|.
      ENDIF.
      APPEND lv_upper TO lt_names.

      CLEAR ls_cte.
      ls_cte-name = lv_name.
      ls_cte-statement = lo_cte->get_statement( ).
      ls_cte-explicit_columns = lo_cte->get_columns( ).
      ls_cte-recursive = io_with->is_recursive( ).
      APPEND ls_cte TO lt_scope.
    ENDLOOP.

    mt_cte_scope = lt_scope.
  ENDMETHOD.

  METHOD find_cte_index.
    DATA ls_cte TYPE ty_cte_scope.

    IF iv_name CA '.'.
      RETURN.
    ENDIF.

    rv_index = lines( mt_cte_scope ).
    WHILE rv_index >= 1.
      READ TABLE mt_cte_scope INTO ls_cte INDEX rv_index.
      IF to_upper( ls_cte-name ) = to_upper( iv_name ).
        RETURN.
      ENDIF.
      rv_index = rv_index - 1.
    ENDWHILE.
    CLEAR rv_index.
  ENDMETHOD.

  METHOD ensure_cte.
    DATA lv_index    TYPE i.
    DATA ls_cte      TYPE ty_cte_scope.
    DATA lt_explicit TYPE zcl_sqlite_ast_node=>ty_names.
    DATA rs_result   TYPE ty_result.
    DATA lo_error    TYPE REF TO zcx_sqlite_error.

    lv_index = find_cte_index( iv_name ).
    IF lv_index = 0.
      RETURN.
    ENDIF.
    READ TABLE mt_cte_scope INTO ls_cte INDEX lv_index.
    IF ls_cte-materialized = abap_true.
      RETURN.
    ENDIF.
    IF ls_cte-resolving = abap_true.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING iv_message = |circular reference: { ls_cte-name }|.
    ENDIF.

    ls_cte-resolving = abap_true.
    MODIFY mt_cte_scope FROM ls_cte INDEX lv_index.
    TRY.
        IF statement_references_table(
            io_statement = ls_cte-statement
            iv_name      = ls_cte-name ) = abap_true.
          IF ls_cte-recursive = abap_false.
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING iv_message = |circular reference: { ls_cte-name }|.
          ENDIF.
          materialize_recursive_cte( ls_cte-name ).
        ELSE.
          rs_result = query_any( ls_cte-statement ).
          lt_explicit = ls_cte-explicit_columns.
          IF lines( lt_explicit ) > 0
              AND lines( lt_explicit ) <> lines( rs_result-columns ).
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING
                iv_message = |table { ls_cte-name } has { lines( rs_result-columns ) } values| &&
                             | for { lines( lt_explicit ) } columns|.
          ENDIF.

          lv_index = find_cte_index( ls_cte-name ).
          READ TABLE mt_cte_scope INTO ls_cte INDEX lv_index.
          IF lines( lt_explicit ) > 0.
            ls_cte-columns = lt_explicit.
          ELSE.
            ls_cte-columns = rs_result-columns.
          ENDIF.
          ls_cte-rows = rs_result-rows.
          ls_cte-materialized = abap_true.
          ls_cte-resolving = abap_false.
          MODIFY mt_cte_scope FROM ls_cte INDEX lv_index.
        ENDIF.
      CATCH zcx_sqlite_error INTO lo_error.
        lv_index = find_cte_index( ls_cte-name ).
        IF lv_index > 0.
          READ TABLE mt_cte_scope INTO ls_cte INDEX lv_index.
          ls_cte-resolving = abap_false.
          MODIFY mt_cte_scope FROM ls_cte INDEX lv_index.
        ENDIF.
        RAISE EXCEPTION lo_error.
    ENDTRY.
  ENDMETHOD.

  METHOD materialize_recursive_cte.
    DATA lv_index      TYPE i.
    DATA ls_cte        TYPE ty_cte_scope.
    DATA lo_compound   TYPE REF TO zcl_sqlite_ast_compound.
    DATA rs_seed       TYPE ty_result.
    DATA rs_term       TYPE ty_result.
    DATA rs_output     TYPE ty_result.
    DATA lt_frontier   TYPE ty_rows.
    DATA lt_next       TYPE ty_rows.
    DATA lt_explicit   TYPE zcl_sqlite_ast_node=>ty_names.
    DATA lv_operator   TYPE string.
    DATA lv_iterations TYPE i.
    DATA lv_has_limit  TYPE abap_bool.
    DATA lv_target     TYPE int8.
    DATA lo_error      TYPE REF TO zcx_sqlite_error.

    lv_index = find_cte_index( iv_name ).
    READ TABLE mt_cte_scope INTO ls_cte INDEX lv_index.

    IF ls_cte-statement IS NOT INSTANCE OF zcl_sqlite_ast_compound.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING iv_message = |circular reference: { ls_cte-name }|.
    ENDIF.
    lo_compound ?= ls_cte-statement.
    lv_operator = lo_compound->get_operator( ).
    IF lv_operator = 'UNION' AND lo_compound->is_all( ) = abap_true.
      lv_operator = 'UNION ALL'.
    ENDIF.
    IF lv_operator <> 'UNION' AND lv_operator <> 'UNION ALL'.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING iv_message = |circular reference: { ls_cte-name }|.
    ENDIF.

    TRY.
        rs_seed = query_any( lo_compound->get_left( ) ).
        lt_explicit = ls_cte-explicit_columns.
        IF lines( lt_explicit ) > 0
            AND lines( lt_explicit ) <> lines( rs_seed-columns ).
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_message = |table { ls_cte-name } has { lines( rs_seed-columns ) } values| &&
                           | for { lines( lt_explicit ) } columns|.
        ENDIF.

        IF lines( lt_explicit ) > 0.
          rs_output-columns = lt_explicit.
        ELSE.
          rs_output-columns = rs_seed-columns.
        ENDIF.
        rs_output-rows = append_recursive_seed(
          io_compound  = lo_compound
          it_seed_rows = rs_seed-rows ).
        lt_frontier = rs_output-rows.

        recursive_limit_target(
          EXPORTING
            io_compound  = lo_compound
          IMPORTING
            ev_has_limit = lv_has_limit
            ev_target    = lv_target ).
        IF lv_has_limit = abap_true AND lines( rs_output-rows ) >= lv_target.
          CLEAR lt_frontier.
        ENDIF.

        WHILE lines( lt_frontier ) > 0.
          lv_iterations = lv_iterations + 1.
          IF lv_iterations > 10000.
            EXIT.
          ENDIF.

          lv_index = find_cte_index( ls_cte-name ).
          READ TABLE mt_cte_scope INTO ls_cte INDEX lv_index.
          ls_cte-columns = rs_output-columns.
          ls_cte-rows = lt_frontier.
          ls_cte-materialized = abap_true.
          ls_cte-resolving = abap_false.
          MODIFY mt_cte_scope FROM ls_cte INDEX lv_index.

          rs_term = query_any( lo_compound->get_right( ) ).
          IF lines( rs_term-columns ) <> lines( rs_output-columns ).
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING
                iv_message = |SELECTs to the left and right of { lv_operator }| &&
                             | do not have the same number of result columns|.
          ENDIF.

          CLEAR lt_next.
          append_recursive_term(
            EXPORTING
              io_compound  = lo_compound
              iv_has_limit = lv_has_limit
              iv_target    = lv_target
              it_term_rows = rs_term-rows
            CHANGING
              ct_rows      = rs_output-rows
              ct_frontier  = lt_next ).
          lt_frontier = lt_next.
        ENDWHILE.

        rs_output = finalize_recursive_result(
          io_compound     = lo_compound
          is_output       = rs_output
          it_seed_columns = rs_seed-columns ).

        lv_index = find_cte_index( ls_cte-name ).
        READ TABLE mt_cte_scope INTO ls_cte INDEX lv_index.
        ls_cte-columns = rs_output-columns.
        ls_cte-rows = rs_output-rows.
        ls_cte-materialized = abap_true.
        ls_cte-resolving = abap_false.
        MODIFY mt_cte_scope FROM ls_cte INDEX lv_index.
      CATCH zcx_sqlite_error INTO lo_error.
        lv_index = find_cte_index( ls_cte-name ).
        IF lv_index > 0.
          READ TABLE mt_cte_scope INTO ls_cte INDEX lv_index.
          ls_cte-resolving = abap_false.
          MODIFY mt_cte_scope FROM ls_cte INDEX lv_index.
        ENDIF.
        RAISE EXCEPTION lo_error.
    ENDTRY.
  ENDMETHOD.

  METHOD recursive_limit_target.
    DATA lo_value  TYPE REF TO zcl_sqlite_value.
    DATA lv_limit  TYPE int8.
    DATA lv_offset TYPE int8.

    IF io_compound->get_limit( ) IS BOUND.
      lo_value = zcl_sqlite_expr_eval=>evaluate( io_compound->get_limit( ) ).
      IF lo_value->is_null( ) = abap_false.
        lv_limit = zcl_sqlite_expr_eval=>value_to_integer( lo_value ).
        IF lv_limit >= 0.
          ev_has_limit = abap_true.
        ENDIF.
      ENDIF.
    ENDIF.
    IF io_compound->get_offset( ) IS BOUND.
      lo_value = zcl_sqlite_expr_eval=>evaluate( io_compound->get_offset( ) ).
      IF lo_value->is_null( ) = abap_false.
        lv_offset = zcl_sqlite_expr_eval=>value_to_integer( lo_value ).
        IF lv_offset < 0.
          lv_offset = 0.
        ENDIF.
      ENDIF.
    ENDIF.

    ev_target = lv_limit + lv_offset.
    IF io_compound->is_all( ) = abap_false.
      ev_target = 0.
    ENDIF.
  ENDMETHOD.

  METHOD append_recursive_seed.
    DATA ls_row TYPE ty_row.

    IF io_compound->is_all( ) = abap_true.
      rt_rows = it_seed_rows.
      RETURN.
    ENDIF.

    LOOP AT it_seed_rows INTO ls_row.
      IF has_result_row(
          it_rows = rt_rows
          is_row  = ls_row ) = abap_false.
        APPEND ls_row TO rt_rows.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD append_recursive_term.
    DATA ls_row TYPE ty_row.

    IF io_compound->is_all( ) = abap_true.
      ct_frontier = it_term_rows.
      APPEND LINES OF it_term_rows TO ct_rows.
      IF iv_has_limit = abap_true AND lines( ct_rows ) >= iv_target.
        CLEAR ct_frontier.
      ENDIF.
      RETURN.
    ENDIF.

    LOOP AT it_term_rows INTO ls_row.
      IF has_result_row(
          it_rows = ct_rows
          is_row  = ls_row ) = abap_false.
        APPEND ls_row TO ct_rows.
        APPEND ls_row TO ct_frontier.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD finalize_recursive_result.
    rs_result = is_output.

    IF io_compound->is_all( ) = abap_false.
      rs_result = sort_result_rows(
        is_result = rs_result
        it_terms  = build_result_sort_terms( lines( rs_result-columns ) ) ).
    ENDIF.
    IF lines( io_compound->get_order_by( ) ) > 0.
      rs_result = sort_result_rows(
        is_result = rs_result
        it_terms  = resolve_result_order_terms(
          it_order_by = io_compound->get_order_by( )
          it_columns  = it_seed_columns ) ).
    ENDIF.
    rs_result = limit_result_rows(
      is_result = rs_result
      io_limit  = io_compound->get_limit( )
      io_offset = io_compound->get_offset( ) ).
  ENDMETHOD.

  METHOD statement_references_table.
    DATA lo_compound     TYPE REF TO zcl_sqlite_ast_compound.
    DATA lo_select       TYPE REF TO zcl_sqlite_ast_select.
    DATA lo_subquery_ref TYPE REF TO zcl_sqlite_ast_subquery_ref.
    DATA lo_with         TYPE REF TO zcl_sqlite_ast_with.
    DATA lo_item         TYPE REF TO zcl_sqlite_ast_node.

    IF io_statement IS INSTANCE OF zcl_sqlite_ast_compound.
      lo_compound ?= io_statement.
      rv_found = statement_references_table(
        io_statement = lo_compound->get_left( )
        iv_name      = iv_name ).
      IF rv_found = abap_false.
        rv_found = statement_references_table(
          io_statement = lo_compound->get_right( )
          iv_name      = iv_name ).
      ENDIF.
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_select.
      lo_select ?= io_statement.
      LOOP AT lo_select->get_from( ) INTO lo_item.
        rv_found = from_item_references_table(
          io_item = lo_item
          iv_name = iv_name ).
        IF rv_found = abap_true.
          RETURN.
        ENDIF.
      ENDLOOP.
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_subquery_ref.
      lo_subquery_ref ?= io_statement.
      rv_found = statement_references_table(
        io_statement = lo_subquery_ref->get_statement( )
        iv_name      = iv_name ).
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_with.
      lo_with ?= io_statement.
      rv_found = statement_references_table(
        io_statement = lo_with->get_statement( )
        iv_name      = iv_name ).
    ENDIF.
  ENDMETHOD.

  METHOD from_item_references_table.
    DATA lo_table_ref    TYPE REF TO zcl_sqlite_ast_table_ref.
    DATA lo_join         TYPE REF TO zcl_sqlite_ast_join.
    DATA lo_subquery_ref TYPE REF TO zcl_sqlite_ast_subquery_ref.

    IF io_item IS INSTANCE OF zcl_sqlite_ast_table_ref.
      lo_table_ref ?= io_item.
      rv_found = xsdbool(
        to_upper( lo_table_ref->get_name( ) ) = to_upper( iv_name ) ).
    ELSEIF io_item IS INSTANCE OF zcl_sqlite_ast_join.
      lo_join ?= io_item.
      rv_found = from_item_references_table(
        io_item = lo_join->get_left( )
        iv_name = iv_name ).
      IF rv_found = abap_false.
        rv_found = from_item_references_table(
          io_item = lo_join->get_right( )
          iv_name = iv_name ).
      ENDIF.
    ELSEIF io_item IS INSTANCE OF zcl_sqlite_ast_subquery_ref.
      lo_subquery_ref ?= io_item.
      rv_found = statement_references_table(
        io_statement = lo_subquery_ref->get_statement( )
        iv_name      = iv_name ).
    ENDIF.
  ENDMETHOD.

  METHOD has_result_row.
    DATA ls_existing TYPE ty_row.
    DATA lo_left     TYPE REF TO zcl_sqlite_value.
    DATA lo_right    TYPE REF TO zcl_sqlite_value.
    DATA lv_index    TYPE i.
    DATA lv_match    TYPE abap_bool.

    LOOP AT it_rows INTO ls_existing.
      lv_match = abap_true.
      DO lines( is_row ) TIMES.
        lv_index = sy-index.
        READ TABLE ls_existing INTO lo_left INDEX lv_index.
        READ TABLE is_row INTO lo_right INDEX lv_index.
        IF lo_left->is_null( ) = abap_true AND lo_right->is_null( ) = abap_true.
          CONTINUE.
        ENDIF.
        IF lo_left->is_null( ) = abap_true OR lo_right->is_null( ) = abap_true.
          lv_match = abap_false.
          EXIT.
        ENDIF.
        IF zcl_sqlite_expr_eval=>compare_values(
            io_left      = lo_left
            io_right     = lo_right
            iv_collation = 'BINARY' ) <> 0.
          lv_match = abap_false.
          EXIT.
        ENDIF.
      ENDDO.
      IF lv_match = abap_true.
        rv_found = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD sort_result_rows.
    DATA ls_column TYPE zcl_sqlite_join=>ty_column.
    DATA lt_columns TYPE zcl_sqlite_join=>ty_columns.
    DATA lo_source TYPE REF TO zif_sqlite_operator.
    DATA lo_sort   TYPE REF TO zif_sqlite_operator.
    DATA lo_row    TYPE REF TO zcl_sqlite_row.
    DATA lv_name   TYPE string.

    rs_result = is_result.
    IF lines( is_result-rows ) < 2 OR lines( it_terms ) = 0.
      RETURN.
    ENDIF.

    LOOP AT is_result-columns INTO lv_name.
      CLEAR ls_column.
      ls_column-name = lv_name.
      APPEND ls_column TO lt_columns.
    ENDLOOP.
    lo_source = NEW zcl_sqlite_row_source(
      it_columns = lt_columns
      it_rows    = is_result-rows ).
    lo_sort = NEW zcl_sqlite_sort(
      io_source = lo_source
      it_terms  = it_terms ).
    lo_sort->open( ).
    CLEAR rs_result-rows.
    WHILE lo_sort->next( ) = abap_true.
      lo_row = lo_sort->row( ).
      APPEND lo_row->values( ) TO rs_result-rows.
    ENDWHILE.
  ENDMETHOD.

  METHOD limit_result_rows.
    DATA ls_column TYPE zcl_sqlite_join=>ty_column.
    DATA lt_columns TYPE zcl_sqlite_join=>ty_columns.
    DATA lo_source TYPE REF TO zif_sqlite_operator.
    DATA lo_limit  TYPE REF TO zif_sqlite_operator.
    DATA lo_row    TYPE REF TO zcl_sqlite_row.
    DATA lv_name   TYPE string.

    rs_result = is_result.
    IF io_limit IS NOT BOUND AND io_offset IS NOT BOUND.
      RETURN.
    ENDIF.

    LOOP AT is_result-columns INTO lv_name.
      CLEAR ls_column.
      ls_column-name = lv_name.
      APPEND ls_column TO lt_columns.
    ENDLOOP.
    lo_source = NEW zcl_sqlite_row_source(
      it_columns = lt_columns
      it_rows    = is_result-rows ).
    lo_limit = NEW zcl_sqlite_limit(
      io_source = lo_source
      io_limit  = io_limit
      io_offset = io_offset ).
    lo_limit->open( ).
    CLEAR rs_result-rows.
    WHILE lo_limit->next( ) = abap_true.
      lo_row = lo_limit->row( ).
      APPEND lo_row->values( ) TO rs_result-rows.
    ENDWHILE.
  ENDMETHOD.

  METHOD resolve_result_order_terms.
    DATA lo_order_by  TYPE REF TO zcl_sqlite_ast_order_by.
    DATA lo_expression TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_literal   TYPE REF TO zcl_sqlite_ast_literal.
    DATA lo_name      TYPE REF TO zcl_sqlite_ast_name.
    DATA lo_value     TYPE REF TO zcl_sqlite_value.
    DATA ls_term       TYPE zcl_sqlite_sort=>ty_term.
    DATA lv_position   TYPE i.
    DATA lv_term_index TYPE i.
    DATA lv_offset     TYPE i.
    DATA lv_column     TYPE string.
    DATA lv_text       TYPE string.
    DATA lv_number     TYPE int8.

    LOOP AT it_order_by INTO lo_order_by.
      lv_term_index = sy-tabix.
      lv_position = 0.
      lo_expression = lo_order_by->get_expression( ).

      IF lo_expression IS INSTANCE OF zcl_sqlite_ast_literal.
        lo_literal ?= lo_expression.
        IF lo_literal->get_kind( ) = 'INTEGER'.
          lo_value = zcl_sqlite_expr_eval=>evaluate( lo_expression ).
          lv_number = zcl_sqlite_expr_eval=>value_to_integer( lo_value ).
          IF lv_number < 1 OR lv_number > lines( it_columns ).
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING
                iv_message = |{ ordinal( lv_term_index ) } ORDER BY term out of range - should be| &&
                             | between 1 and { lines( it_columns ) }|.
          ENDIF.
          lv_position = lv_number.
        ENDIF.
      ENDIF.

      IF lv_position = 0 AND lo_expression IS INSTANCE OF zcl_sqlite_ast_name.
        lo_name ?= lo_expression.
        lv_text = lo_name->get_text( ).
        lv_offset = 0.
        WHILE lv_offset < strlen( lv_text ).
          IF substring( val = lv_text
                        off = lv_offset
                        len = 1 ) = '.'.
            lv_text = substring( val = lv_text
                                 off = lv_offset + 1 ).
            EXIT.
          ENDIF.
          lv_offset = lv_offset + 1.
        ENDWHILE.
        LOOP AT it_columns INTO lv_column.
          IF to_upper( lv_column ) = to_upper( lv_text ).
            lv_position = sy-tabix.
            EXIT.
          ENDIF.
        ENDLOOP.
      ENDIF.

      IF lv_position = 0.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_message = |{ ordinal( lv_term_index ) } ORDER BY term does not match any column| &&
                         | in the result set|.
      ENDIF.

      CLEAR ls_term.
      ls_term-position = lv_position.
      ls_term-direction = lo_order_by->get_direction( ).
      IF ls_term-direction IS INITIAL.
        ls_term-direction = 'ASC'.
      ENDIF.
      ls_term-nulls = lo_order_by->get_nulls( ).
      IF ls_term-nulls IS INITIAL.
        IF ls_term-direction = 'DESC'.
          ls_term-nulls = 'LAST'.
        ELSE.
          ls_term-nulls = 'FIRST'.
        ENDIF.
      ENDIF.
      ls_term-collation = 'BINARY'.
      APPEND ls_term TO rt_terms.
    ENDLOOP.
  ENDMETHOD.

  METHOD build_result_sort_terms.
    DATA ls_term TYPE zcl_sqlite_sort=>ty_term.

    DO iv_column_count TIMES.
      CLEAR ls_term.
      ls_term-position = sy-index.
      ls_term-direction = 'ASC'.
      ls_term-nulls = 'FIRST'.
      ls_term-collation = 'BINARY'.
      APPEND ls_term TO rt_terms.
    ENDDO.
  ENDMETHOD.

  METHOD ordinal.
    DATA lv_last_two TYPE i.
    DATA lv_last_one TYPE i.
    DATA lv_suffix   TYPE string.

    lv_last_two = iv_number MOD 100.
    IF lv_last_two >= 11 AND lv_last_two <= 13.
      lv_suffix = 'th'.
    ELSE.
      lv_last_one = iv_number MOD 10.
      CASE lv_last_one.
        WHEN 1.
          lv_suffix = 'st'.
        WHEN 2.
          lv_suffix = 'nd'.
        WHEN 3.
          lv_suffix = 'rd'.
        WHEN OTHERS.
          lv_suffix = 'th'.
      ENDCASE.
    ENDIF.
    rv_text = |{ iv_number }{ lv_suffix }|.
  ENDMETHOD.

  METHOD is_query_statement.
    DATA lo_with    TYPE REF TO zcl_sqlite_ast_with.
    DATA lo_pragma  TYPE REF TO zcl_sqlite_ast_pragma.
    DATA lo_explain TYPE REF TO zcl_sqlite_ast_explain.

    IF io_statement IS INSTANCE OF zcl_sqlite_ast_select
        OR io_statement IS INSTANCE OF zcl_sqlite_ast_values
        OR io_statement IS INSTANCE OF zcl_sqlite_ast_compound
        OR io_statement IS INSTANCE OF zcl_sqlite_ast_subquery_ref.
      rv_result = abap_true.
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_with.
      lo_with ?= io_statement.
      rv_result = is_query_statement( lo_with->get_statement( ) ).
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_pragma.
      lo_pragma ?= io_statement.
      rv_result = lo_pragma->returns_rows( ).
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_explain.
      lo_explain ?= io_statement.
      rv_result = lo_explain->is_query_plan( ).
    ENDIF.
  ENDMETHOD.

  METHOD query_select_internal.
    DATA lo_row           TYPE REF TO zcl_sqlite_row.
    DATA lo_cell_value    TYPE REF TO zcl_sqlite_value.
    DATA lo_error         TYPE REF TO zcx_sqlite_error.
    DATA ls_plan          TYPE ty_select_plan.
    DATA ls_project_column TYPE zcl_sqlite_project=>ty_column.
    DATA lt_result_row    TYPE ty_row.
    DATA lt_values        TYPE zcl_sqlite_record=>ty_values.

    ls_plan = build_select_plan(
      io_select = io_select
      io_outer  = io_outer ).
    IF ls_plan-operator IS NOT BOUND.
      RETURN.
    ENDIF.

    TRY.
        ls_plan-operator->open( ).
        WHILE ls_plan-operator->next( ) = abap_true.
          lo_row = ls_plan-operator->row( ).
          lt_values = lo_row->values( ).
          CLEAR lt_result_row.
          LOOP AT lt_values INTO lo_cell_value FROM 1 TO ls_plan-visible_count.
            APPEND lo_cell_value TO lt_result_row.
          ENDLOOP.
          APPEND lt_result_row TO rs_result-rows.
        ENDWHILE.
        ls_plan-operator->close( ).
      CATCH zcx_sqlite_error INTO lo_error.
        ls_plan-operator->close( ).
        RAISE EXCEPTION lo_error.
    ENDTRY.

    LOOP AT ls_plan-columns INTO ls_project_column FROM 1 TO ls_plan-visible_count.
      APPEND ls_project_column-name TO rs_result-columns.
    ENDLOOP.
  ENDMETHOD.

  METHOD build_select_plan.
    DATA lo_select          TYPE REF TO zcl_sqlite_ast_select.
    DATA lo_where           TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_having          TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_operator        TYPE REF TO zif_sqlite_operator.
    DATA lo_planner         TYPE REF TO zcl_sqlite_planner.
    DATA lt_from            TYPE zcl_sqlite_ast_select=>ty_from.
    DATA lt_result_columns  TYPE zcl_sqlite_ast_select=>ty_columns.
    DATA lt_project_columns TYPE zcl_sqlite_project=>ty_columns.
    DATA lt_group_by        TYPE zcl_sqlite_ast_select=>ty_expressions.
    DATA lt_order_by        TYPE zcl_sqlite_ast_order_by=>ty_list.
    DATA ls_order_result    TYPE ty_order_result.
    DATA ls_project_column  TYPE zcl_sqlite_project=>ty_column.
    DATA ls_from_plan       TYPE ty_from_plan.
    DATA lt_order_terms     TYPE zcl_sqlite_sort=>ty_terms.
    DATA lv_visible_count   TYPE i.
    DATA lv_aggregate       TYPE abap_bool.

    lo_select = io_select.
    check_open( ).

    lo_where = lo_select->get_where( ).
    lt_from = lo_select->get_from( ).
    lo_planner = NEW zcl_sqlite_planner(
      io_schema = mo_schema
      it_from   = lt_from
      io_where  = lo_where ).
    IF lines( lt_from ) > 0.
      ls_from_plan = build_from_list(
        it_from    = lt_from
        io_planner = lo_planner
        io_outer   = io_outer ).
    ENDIF.

    lt_result_columns = lo_select->get_columns( ).
    IF lines( lt_result_columns ) = 0.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING iv_message = 'SELECT statement has no result columns'.
    ENDIF.
    lt_project_columns = project_columns(
      it_result_columns = lt_result_columns
      it_table_columns  = ls_from_plan-columns ).
    lv_visible_count = lines( lt_project_columns ).
    lt_order_by = lo_select->get_order_by( ).
    ls_order_result = resolve_order_terms(
      it_order_by        = lt_order_by
      it_project_columns = lt_project_columns
      it_table_columns   = ls_from_plan-columns
      iv_visible_count   = lv_visible_count ).
    lt_project_columns = ls_order_result-columns.
    lt_order_terms = ls_order_result-terms.

    lt_group_by = resolve_group_by(
      it_group_by        = lo_select->get_group_by( )
      it_project_columns = lt_project_columns
      iv_visible_count   = lv_visible_count ).
    lo_having = lo_select->get_having( ).

    IF lines( lt_group_by ) > 0 OR lo_having IS BOUND.
      lv_aggregate = abap_true.
    ELSE.
      LOOP AT lt_project_columns INTO ls_project_column.
        IF zcl_sqlite_expr_eval=>contains_aggregate( ls_project_column-expression ) = abap_true.
          lv_aggregate = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
    ENDIF.

    IF ls_from_plan-operator IS BOUND.
      lo_operator = ls_from_plan-operator.
      IF lo_where IS BOUND.
        lo_operator = NEW zcl_sqlite_filter(
          io_source = lo_operator
          io_where  = lo_where ).
      ENDIF.
    ENDIF.

    IF lv_aggregate = abap_true.
      lo_operator = NEW zcl_sqlite_group(
        io_source        = lo_operator
        it_group_by      = lt_group_by
        it_columns       = lt_project_columns
        iv_visible_count = lv_visible_count
        io_having        = lo_having
        io_outer         = io_outer ).
    ELSE.
      lo_operator = NEW zcl_sqlite_project(
        io_source  = lo_operator
        it_columns = lt_project_columns
        io_outer   = io_outer ).
    ENDIF.

    IF lo_select->get_distinct( ) = abap_true.
      lo_operator = NEW zcl_sqlite_distinct(
        io_source        = lo_operator
        iv_visible_count = lv_visible_count ).
    ENDIF.
    IF lines( lt_order_terms ) > 0.
      lo_operator = NEW zcl_sqlite_sort(
        io_source = lo_operator
        it_terms  = lt_order_terms
        io_vfs    = mo_vfs ).
    ENDIF.
    IF lo_select->get_limit( ) IS BOUND OR lo_select->get_offset( ) IS BOUND.
      lo_operator = NEW zcl_sqlite_limit(
        io_source = lo_operator
        io_limit  = lo_select->get_limit( )
        io_offset = lo_select->get_offset( ) ).
    ENDIF.

    rs_plan-columns = lt_project_columns.
    rs_plan-visible_count = lv_visible_count.
    rs_plan-operator = lo_operator.
  ENDMETHOD.

  METHOD execute.
    DATA lo_statement TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_with      TYPE REF TO zcl_sqlite_ast_with.
    DATA ls_statement TYPE ty_statement.
    DATA ls_result TYPE ty_result.

    check_open( ).
    refresh_external( ).
    lo_statement = zcl_sqlite_parser=>parse_statement( iv_sql ).
    IF lo_statement IS INSTANCE OF zcl_sqlite_ast_with.
      lo_with ?= lo_statement.
      IF is_query_statement( lo_with->get_statement( ) ) = abap_true.
        ls_result = query_with( lo_with ).
        RETURN.
      ENDIF.

      ls_statement = classify_statement( lo_with->get_statement( ) ).
      ls_result = execute_with(
        io_with      = lo_with
        is_statement = ls_statement
        iv_sql       = iv_sql ).
      RETURN.
    ENDIF.

    ls_statement = classify_statement( lo_statement ).

    IF ls_statement-transaction IS BOUND.
      execute_transaction( ls_statement-transaction ).
      RETURN.
    ENDIF.

    ls_result = execute_statement(
      is_statement = ls_statement
      iv_sql       = iv_sql ).
  ENDMETHOD.

  METHOD exec.
    DATA lt_statements TYPE string_table.
    DATA lv_sql        TYPE string.
    DATA lo_statement  TYPE REF TO zcl_sqlite_ast_node.

    check_open( ).
    lt_statements = split_script( iv_sql ).
    LOOP AT lt_statements INTO lv_sql.
      lo_statement = zcl_sqlite_parser=>parse_statement( lv_sql ).
      IF is_query_statement( lo_statement ) = abap_true.
        query( lv_sql ).
      ELSE.
        execute( lv_sql ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD select_into.
    DATA rs_result TYPE ty_result.
    DATA ls_row    TYPE ty_row.
    DATA lo_value  TYPE REF TO zcl_sqlite_value.
    DATA lo_struct TYPE REF TO cl_abap_structdescr.
    DATA lv_column TYPE string.
    FIELD-SYMBOLS <ls_row>    TYPE any.
    FIELD-SYMBOLS <lv_field>  TYPE any.

    rs_result = query( iv_sql ).
    CLEAR ct_table.
    LOOP AT rs_result-rows INTO ls_row.
      APPEND INITIAL LINE TO ct_table ASSIGNING <ls_row>.
      IF lines( ct_table ) = 1.
        TRY.
            lo_struct ?= cl_abap_typedescr=>describe_by_data( <ls_row> ).
          CATCH cx_sy_move_cast_error.
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING
                iv_code    = zcx_sqlite_error=>sqlite_error
                iv_message = 'result table row type must be a structure'.
        ENDTRY.
      ENDIF.
      LOOP AT rs_result-columns INTO lv_column.
        READ TABLE ls_row INTO lo_value INDEX sy-tabix.
        IF lo_value IS NOT BOUND.
          CONTINUE.
        ENDIF.
        ASSIGN COMPONENT lv_column OF STRUCTURE <ls_row> TO <lv_field>.
        IF sy-subrc = 0.
          assign_field(
            EXPORTING io_value = lo_value
            CHANGING  cv_field = <lv_field> ).
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.

  METHOD insert_table.
    DATA lt_components TYPE abap_component_tab.
    DATA ls_component  TYPE abap_componentdescr.
    DATA lt_mappings   TYPE ty_insert_mappings.
    DATA ls_mapping    TYPE ty_insert_mapping.
    DATA ls_table      TYPE zcl_sqlite_schema=>ty_table.
    DATA ls_column     TYPE zcl_sqlite_schema=>ty_column.
    DATA lo_struct     TYPE REF TO cl_abap_structdescr.
    DATA lo_statement  TYPE REF TO zif_sqlite_statement.
    DATA lo_value      TYPE REF TO zcl_sqlite_value.
    DATA lv_table_name TYPE string.
    DATA lv_columns    TYPE string.
    DATA lv_values     TYPE string.
    DATA lv_sql        TYPE string.
    DATA lv_found      TYPE abap_bool.
    DATA lv_component  TYPE i.
    DATA lv_bind       TYPE i.
    DATA lv_started    TYPE abap_bool.
    DATA lo_error      TYPE REF TO zcx_sqlite_error.
    FIELD-SYMBOLS <lt_data>  TYPE ANY TABLE.
    FIELD-SYMBOLS <ls_row>   TYPE any.
    FIELD-SYMBOLS <lv_field> TYPE any.

    check_open( ).
    lv_table_name = strip_schema_name( iv_table_name ).
    ls_table = mo_schema->table( lv_table_name ).
    IF ls_table-name IS INITIAL.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |no such table: { iv_table_name }|.
    ENDIF.

    IF it_data IS INITIAL.
      RETURN.
    ENDIF.

    ASSIGN it_data TO <lt_data>.
    LOOP AT <lt_data> ASSIGNING <ls_row>.
      EXIT.
    ENDLOOP.
    TRY.
        lo_struct ?= cl_abap_typedescr=>describe_by_data( <ls_row> ).
      CATCH cx_sy_move_cast_error.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = 'internal table row type must be a structure'.
    ENDTRY.
    lt_components = lo_struct->get_components( ).

    LOOP AT lt_components INTO ls_component.
      lv_component = sy-tabix.
      CLEAR lv_found.
      LOOP AT ls_table-columns INTO ls_column.
        IF to_upper( ls_column-name ) = to_upper( ls_component-name ).
          lv_found = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF lv_found = abap_false.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = |table { ls_table-name } has no column named { ls_component-name }|.
      ENDIF.
      ls_mapping-component_index = lv_component.
      ls_mapping-column_name = ls_column-name.
      APPEND ls_mapping TO lt_mappings.
    ENDLOOP.

    IF lines( lt_mappings ) = 0.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |internal table has no columns for { ls_table-name }|.
    ENDIF.

    LOOP AT lt_mappings INTO ls_mapping.
      IF sy-tabix > 1.
        lv_columns = lv_columns && ', '.
        lv_values = lv_values && ', '.
      ENDIF.
      lv_columns = lv_columns && ls_mapping-column_name.
      lv_values = lv_values && '?'.
    ENDLOOP.
    lv_sql = |INSERT INTO { iv_table_name } ({ lv_columns }) VALUES ({ lv_values })|.
    lo_statement = prepare( lv_sql ).

    lv_started = xsdbool( mv_in_transaction = abap_false ).
    IF lv_started = abap_true.
      begin( ).
    ENDIF.
    TRY.
        LOOP AT <lt_data> ASSIGNING <ls_row>.
          LOOP AT lt_mappings INTO ls_mapping.
            lv_bind = sy-tabix.
            READ TABLE lt_components INTO ls_component INDEX ls_mapping-component_index.
            ASSIGN COMPONENT ls_component-name OF STRUCTURE <ls_row> TO <lv_field>.
            IF sy-subrc <> 0.
              RAISE EXCEPTION TYPE zcx_sqlite_error
                EXPORTING
                  iv_code    = zcx_sqlite_error=>sqlite_internal
                  iv_message = |could not read component { ls_component-name }|.
            ENDIF.
            lo_value = field_to_value(
              io_type  = ls_component-type
              iv_field = <lv_field> ).
            lo_statement->bind(
              iv_index = lv_bind
              io_value = lo_value ).
          ENDLOOP.
          lo_statement->step( ).
          lo_statement->reset( ).
        ENDLOOP.
        IF lv_started = abap_true.
          commit( ).
        ENDIF.
      CATCH zcx_sqlite_error INTO lo_error.
        IF lv_started = abap_true AND mv_in_transaction = abap_true.
          rollback( ).
        ENDIF.
        RAISE EXCEPTION lo_error.
    ENDTRY.
  ENDMETHOD.

  METHOD assign_field.
    DATA lo_type TYPE REF TO cl_abap_typedescr.
    DATA lv_text TYPE string.

    IF io_value IS NOT BOUND OR io_value->is_null( ) = abap_true.
      CLEAR cv_field.
      RETURN.
    ENDIF.

    lo_type = cl_abap_typedescr=>describe_by_data( cv_field ).
    TRY.
        CASE lo_type->type_kind.
          WHEN cl_abap_typedescr=>typekind_int
              OR cl_abap_typedescr=>typekind_int1
              OR cl_abap_typedescr=>typekind_int2
              OR cl_abap_typedescr=>typekind_int8.
            cv_field = zcl_sqlite_expr_eval=>value_to_integer( io_value ).
          WHEN cl_abap_typedescr=>typekind_packed
              OR cl_abap_typedescr=>typekind_float
              OR cl_abap_typedescr=>typekind_decfloat
              OR cl_abap_typedescr=>typekind_decfloat16
              OR cl_abap_typedescr=>typekind_decfloat34.
            cv_field = value_text( io_value ).
          WHEN cl_abap_typedescr=>typekind_date.
            cv_field = date_text( value_text( io_value ) ).
          WHEN cl_abap_typedescr=>typekind_time.
            cv_field = time_text( value_text( io_value ) ).
          WHEN cl_abap_typedescr=>typekind_hex
              OR cl_abap_typedescr=>typekind_xstring.
            IF io_value->value_type( ) = zcl_sqlite_value=>c_blob.
              cv_field = io_value->as_blob( ).
            ELSE.
              cv_field = value_text( io_value ).
            ENDIF.
          WHEN cl_abap_typedescr=>typekind_char
              OR cl_abap_typedescr=>typekind_string
              OR cl_abap_typedescr=>typekind_num.
            cv_field = value_text( io_value ).
          WHEN OTHERS.
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING
                iv_code    = zcx_sqlite_error=>sqlite_error
                iv_message = |unsupported ABAP type { lo_type->type_kind }|.
        ENDCASE.
      CATCH cx_sy_conversion_error.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_mismatch
            iv_message = 'could not convert SQLite value to ABAP field'.
    ENDTRY.
  ENDMETHOD.

  METHOD field_to_value.
    DATA lv_int8 TYPE int8.
    DATA lv_real TYPE f.
    DATA lv_text TYPE string.
    DATA lv_blob TYPE xstring.

    CASE io_type->type_kind.
      WHEN cl_abap_typedescr=>typekind_int
          OR cl_abap_typedescr=>typekind_int1
          OR cl_abap_typedescr=>typekind_int2
          OR cl_abap_typedescr=>typekind_int8.
        lv_int8 = iv_field.
        ro_value = zcl_sqlite_value=>integer( lv_int8 ).
      WHEN cl_abap_typedescr=>typekind_packed
          OR cl_abap_typedescr=>typekind_float
          OR cl_abap_typedescr=>typekind_decfloat
          OR cl_abap_typedescr=>typekind_decfloat16
          OR cl_abap_typedescr=>typekind_decfloat34.
        lv_real = iv_field.
        ro_value = zcl_sqlite_value=>real( lv_real ).
      WHEN cl_abap_typedescr=>typekind_date
          OR cl_abap_typedescr=>typekind_time
          OR cl_abap_typedescr=>typekind_char
          OR cl_abap_typedescr=>typekind_string
          OR cl_abap_typedescr=>typekind_num.
        lv_text = iv_field.
        IF io_type->type_kind = cl_abap_typedescr=>typekind_char
            OR io_type->type_kind = cl_abap_typedescr=>typekind_num.
          SHIFT lv_text RIGHT DELETING TRAILING space.
        ENDIF.
        ro_value = zcl_sqlite_value=>text( lv_text ).
      WHEN cl_abap_typedescr=>typekind_hex
          OR cl_abap_typedescr=>typekind_xstring.
        lv_blob = iv_field.
        ro_value = zcl_sqlite_value=>blob( lv_blob ).
      WHEN OTHERS.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = |unsupported ABAP type { io_type->type_kind }|.
    ENDCASE.
  ENDMETHOD.

  METHOD value_text.
    rv_text = zcl_sqlite_expr_eval=>value_to_text( io_value )->as_text( ).
  ENDMETHOD.

  METHOD date_text.
    IF strlen( iv_text ) >= 10
        AND iv_text+4(1) = '-'
        AND iv_text+7(1) = '-'.
      rv_text = iv_text(4) && iv_text+5(2) && iv_text+8(2).
    ELSEIF strlen( iv_text ) >= 8.
      rv_text = iv_text(8).
    ELSE.
      rv_text = iv_text.
    ENDIF.
  ENDMETHOD.

  METHOD time_text.
    IF strlen( iv_text ) >= 8
        AND iv_text+2(1) = ':'
        AND iv_text+5(1) = ':'.
      rv_text = iv_text(2) && iv_text+3(2) && iv_text+6(2).
    ELSEIF strlen( iv_text ) >= 6.
      rv_text = iv_text(6).
    ELSE.
      rv_text = iv_text.
    ENDIF.
  ENDMETHOD.

  METHOD begin.
    check_open( ).
    IF mv_in_transaction = abap_true.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = 'cannot start a transaction within a transaction'.
    ENDIF.
    mv_in_transaction = abap_true.
  ENDMETHOD.

  METHOD commit.
    check_open( ).
    IF mv_in_transaction = abap_false.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = 'cannot commit - no transaction is active'.
    ENDIF.
    mo_pager->commit( ).
    mv_in_transaction = abap_false.
    commit_work_if_requested( ).
  ENDMETHOD.

  METHOD rollback.
    check_open( ).
    IF mv_in_transaction = abap_false.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = 'cannot rollback - no transaction is active'.
    ENDIF.
    mo_pager->rollback( ).
    mv_in_transaction = abap_false.
    mo_schema = zcl_sqlite_schema=>read( mo_pager ).
    mv_changes = 0.
  ENDMETHOD.

  METHOD classify_statement.
    IF io_statement IS INSTANCE OF zcl_sqlite_ast_create_table.
      rs_statement-create_table ?= io_statement.
      rs_statement-schema_changed = abap_true.
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_create_index.
      rs_statement-create_index ?= io_statement.
      rs_statement-index_created = abap_true.
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_create_view.
      rs_statement-create_view ?= io_statement.
      rs_statement-view_created = abap_true.
      rs_statement-schema_changed = abap_true.
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_alter_table.
      rs_statement-alter_table ?= io_statement.
      rs_statement-schema_changed = abap_true.
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_insert.
      rs_statement-insert ?= io_statement.
      rs_statement-inserted = abap_true.
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_update.
      rs_statement-update ?= io_statement.
      rs_statement-updated = abap_true.
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_delete.
      rs_statement-delete ?= io_statement.
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_drop.
      rs_statement-drop ?= io_statement.
      rs_statement-schema_changed = abap_true.
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_transaction.
      rs_statement-transaction ?= io_statement.
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_pragma.
      rs_statement-pragma ?= io_statement.
    ELSE.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_message = 'only CREATE TABLE/INDEX/VIEW, ALTER TABLE, DROP TABLE/INDEX/VIEW,'
                    && ' INSERT, UPDATE, DELETE, PRAGMA and transaction control are supported'.
    ENDIF.
  ENDMETHOD.

  METHOD has_returning.
    DATA lv_count TYPE i.

    IF is_statement-insert IS BOUND.
      lv_count = lines( is_statement-insert->get_returning( ) ).
    ELSEIF is_statement-update IS BOUND.
      lv_count = lines( is_statement-update->get_returning( ) ).
    ELSEIF is_statement-delete IS BOUND.
      lv_count = lines( is_statement-delete->get_returning( ) ).
    ENDIF.
    rv_has = xsdbool( lv_count > 0 ).
  ENDMETHOD.

  METHOD execute_statement.
    DATA lv_changes TYPE i.
    DATA lv_last_rowid TYPE int8.
    DATA lo_previous TYPE REF TO zif_sqlite_subquery_runner.

    lo_previous = zcl_sqlite_expr_eval=>get_subquery_runner( ).
    zcl_sqlite_expr_eval=>set_subquery_runner( me ).
    TRY.
        IF mv_in_transaction = abap_true.
          mo_pager->begin_statement( ).
        ENDIF.

        IF is_statement-pragma IS BOUND.
          rs_result = apply_pragma( is_statement-pragma ).
        ELSEIF is_statement-drop IS BOUND.
          execute_drop( is_statement-drop ).
        ELSEIF is_statement-alter_table IS BOUND.
          execute_alter_table(
            io_statement = is_statement-alter_table
            iv_sql       = iv_sql ).
        ELSEIF is_statement-view_created = abap_true.
          execute_create_view(
            io_statement = is_statement-create_view
            iv_sql       = iv_sql ).
        ELSEIF is_statement-schema_changed = abap_true.
          execute_create_table(
            io_statement = is_statement-create_table
            iv_sql       = iv_sql ).
        ELSEIF is_statement-index_created = abap_true.
          execute_create_index(
            io_statement = is_statement-create_index
            iv_sql       = iv_sql ).
        ELSEIF is_statement-inserted = abap_true.
          execute_insert(
            EXPORTING
              io_statement  = is_statement-insert
            IMPORTING
              ev_changes    = lv_changes
              ev_last_rowid = lv_last_rowid
              es_result     = rs_result ).
        ELSEIF is_statement-updated = abap_true.
          execute_update(
            EXPORTING
              io_statement = is_statement-update
            IMPORTING
              ev_changes   = lv_changes
              es_result    = rs_result ).
        ELSE.
          execute_delete(
            EXPORTING
              io_statement = is_statement-delete
            IMPORTING
              ev_changes   = lv_changes
              es_result    = rs_result ).
        ENDIF.

        IF mv_in_transaction = abap_true.
          mo_pager->commit_statement( ).
        ELSE.
* autocommit per statement: write the statement's pages to the file now
          mo_pager->commit( ).
        ENDIF.

        IF is_statement-schema_changed = abap_true
            OR is_statement-index_created = abap_true.
          mo_schema = zcl_sqlite_schema=>read( mo_pager ).
          mv_changes = 0.
        ELSE.
          mv_changes = lv_changes.
          IF is_statement-inserted = abap_true AND lv_changes > 0.
            mv_last_insert_rowid = lv_last_rowid.
          ENDIF.
        ENDIF.

        IF mv_in_transaction = abap_false.
          commit_work_if_requested( ).
        ENDIF.
        zcl_sqlite_expr_eval=>set_subquery_runner( lo_previous ).
      CATCH zcx_sqlite_error INTO DATA(lo_error).
        zcl_sqlite_expr_eval=>set_subquery_runner( lo_previous ).
        IF lo_error->force_rollback = abap_true.
* ROLLBACK conflict resolution ends the transaction.
          mo_pager->rollback( ).
          IF mv_in_transaction = abap_true.
            mo_schema = zcl_sqlite_schema=>read( mo_pager ).
            mv_in_transaction = abap_false.
          ENDIF.
          mv_changes = 0.
        ELSEIF lo_error->suppress_rollback = abap_false.
          IF mv_in_transaction = abap_true.
* keep the earlier statements of the transaction, drop only this one
            mo_pager->rollback_statement( ).
          ELSE.
            mo_pager->rollback( ).
          ENDIF.
        ENDIF.
        IF is_statement-schema_changed = abap_true.
          mo_schema = zcl_sqlite_schema=>read( mo_pager ).
        ENDIF.
        RAISE EXCEPTION lo_error.
    ENDTRY.
  ENDMETHOD.

  METHOD execute_transaction.
    DATA lv_action TYPE string.

    lv_action = to_upper( io_statement->get_action( ) ).

    CASE lv_action.
      WHEN 'BEGIN'.
        begin( ).
      WHEN 'COMMIT' OR 'END'.
        commit( ).
      WHEN 'ROLLBACK'.
        IF io_statement->get_to( ) IS NOT INITIAL
            OR io_statement->is_savepoint( ) = abap_true.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code    = zcx_sqlite_error=>sqlite_error
              iv_message = 'ROLLBACK TO SAVEPOINT is not supported'.
        ENDIF.
        rollback( ).
      WHEN OTHERS.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = 'unknown transaction control statement'.
    ENDCASE.
  ENDMETHOD.

  METHOD split_script.
    DATA lt_tokens      TYPE zcl_sqlite_tokenizer=>ty_tokens.
    DATA ls_token       TYPE zcl_sqlite_tokenizer=>ty_token.
    DATA lv_start       TYPE i VALUE 1.
    DATA lv_length      TYPE i.
    DATA lv_has_content TYPE abap_bool.
    DATA lv_sql         TYPE string.

    lt_tokens = zcl_sqlite_tokenizer=>tokenize( iv_sql ).
    LOOP AT lt_tokens INTO ls_token.
      IF ls_token-kind = zcl_sqlite_tokenizer=>c_semicolon.
        IF lv_has_content = abap_true.
          lv_length = ls_token-offset - lv_start.
          IF lv_length > 0.
            lv_sql = substring(
              val = iv_sql
              off = lv_start - 1
              len = lv_length ).
            APPEND lv_sql TO rt_statements.
          ENDIF.
        ENDIF.
        lv_start = ls_token-offset + ls_token-length.
        CLEAR lv_has_content.
        CONTINUE.
      ENDIF.
      IF ls_token-kind <> zcl_sqlite_tokenizer=>c_eof
          AND ls_token-kind <> zcl_sqlite_tokenizer=>c_comment.
        lv_has_content = abap_true.
      ENDIF.
    ENDLOOP.

    IF lv_has_content = abap_true.
      lv_sql = substring(
        val = iv_sql
        off = lv_start - 1 ).
      APPEND lv_sql TO rt_statements.
    ENDIF.
  ENDMETHOD.

  METHOD commit_work_if_requested.
    IF mv_auto_commit_work = abap_true.
      COMMIT WORK.
    ENDIF.
  ENDMETHOD.

  METHOD query_explain.
    DATA lo_statement TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_select    TYPE REF TO zcl_sqlite_ast_select.
    DATA lo_planner   TYPE REF TO zcl_sqlite_planner.
    DATA lt_plan      TYPE zcl_sqlite_planner=>ty_plan_rows.
    DATA ls_plan      TYPE zcl_sqlite_planner=>ty_plan_row.
    DATA lt_row       TYPE ty_row.
    DATA lv_number    TYPE int8.

    check_open( ).

    IF io_statement->is_query_plan( ) = abap_false.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING iv_message = 'only EXPLAIN QUERY PLAN is supported'.
    ENDIF.

    lo_statement = io_statement->get_statement( ).
    IF lo_statement IS NOT INSTANCE OF zcl_sqlite_ast_select.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING iv_message = 'only SELECT statements are supported'.
    ENDIF.
    lo_select ?= lo_statement.

    lo_planner = NEW zcl_sqlite_planner(
      io_schema = mo_schema
      it_from   = lo_select->get_from( )
      io_where  = lo_select->get_where( ) ).
    lt_plan = lo_planner->query_plan( ).

    APPEND 'id' TO rs_result-columns.
    APPEND 'parent' TO rs_result-columns.
    APPEND 'notused' TO rs_result-columns.
    APPEND 'detail' TO rs_result-columns.

    LOOP AT lt_plan INTO ls_plan.
      CLEAR lt_row.
      lv_number = ls_plan-id.
      APPEND zcl_sqlite_value=>integer( lv_number ) TO lt_row.
      lv_number = ls_plan-parent.
      APPEND zcl_sqlite_value=>integer( lv_number ) TO lt_row.
      lv_number = ls_plan-notused.
      APPEND zcl_sqlite_value=>integer( lv_number ) TO lt_row.
      APPEND zcl_sqlite_value=>text( ls_plan-detail ) TO lt_row.
      APPEND lt_row TO rs_result-rows.
    ENDLOOP.
  ENDMETHOD.

  METHOD query_pragma.
    rs_result = apply_pragma( io_statement ).
  ENDMETHOD.

  METHOD apply_pragma.
    DATA lv_name    TYPE string.
    DATA lv_value   TYPE string.
    DATA lv_integer TYPE int8.

    lv_name = pragma_name( io_statement->get_name( ) ).
    lv_value = io_statement->get_value( ).

    CASE lv_name.
      WHEN 'TABLE_INFO'.
        rs_result = pragma_table_info( lv_value ).
      WHEN 'INDEX_LIST'.
        rs_result = pragma_index_list( lv_value ).
      WHEN 'INDEX_INFO'.
        rs_result = pragma_index_info( lv_value ).
      WHEN 'INTEGRITY_CHECK'.
        rs_result = pragma_integrity_check( lv_value ).
      WHEN 'PAGE_SIZE'.
        IF lv_value IS INITIAL.
          rs_result = pragma_single(
            iv_column = 'page_size'
            iv_value  = CONV int8( mo_pager->page_size( ) ) ).
        ELSEIF pragma_schema_empty( ) = abap_true
            AND mo_pager->page_count( ) = 1.
          lv_integer = pragma_integer( lv_value ).
          IF lv_integer >= 512 AND lv_integer <= 65536.
            mo_pager->set_page_size( CONV i( lv_integer ) ).
          ENDIF.
        ENDIF.
      WHEN 'USER_VERSION'.
        IF lv_value IS INITIAL.
          rs_result = pragma_single(
            iv_column = 'user_version'
            iv_value  = pragma_sign32( mo_pager->header( )-user_version ) ).
        ELSE.
          lv_integer = pragma_integer( lv_value ).
          IF lv_integer < -2147483648 OR lv_integer > 2147483647.
            lv_integer = 0.
          ENDIF.
          mo_pager->set_user_version( lv_integer ).
        ENDIF.
      WHEN 'APPLICATION_ID'.
        IF lv_value IS INITIAL.
          rs_result = pragma_single(
            iv_column = 'application_id'
            iv_value  = pragma_sign32( mo_pager->header( )-application_id ) ).
        ELSE.
          lv_integer = pragma_integer( lv_value ).
          IF lv_integer < -2147483648 OR lv_integer > 2147483647.
            lv_integer = 0.
          ENDIF.
          mo_pager->set_application_id( lv_integer ).
        ENDIF.
      WHEN 'PAGE_COUNT'.
        rs_result = pragma_single(
          iv_column = 'page_count'
          iv_value  = CONV int8( mo_pager->page_count( ) ) ).
      WHEN 'FREELIST_COUNT'.
        rs_result = pragma_single(
          iv_column = 'freelist_count'
          iv_value  = CONV int8( mo_pager->freelist_count( ) ) ).
      WHEN 'FOREIGN_KEYS'.
        IF lv_value IS INITIAL.
          IF mv_foreign_keys = abap_true.
            lv_integer = 1.
          ELSE.
            lv_integer = 0.
          ENDIF.
          rs_result = pragma_single(
            iv_column = 'foreign_keys'
            iv_value  = lv_integer ).
        ELSEIF mv_in_transaction = abap_false.
          mv_foreign_keys = foreign_keys_value( lv_value ).
        ENDIF.
      WHEN OTHERS.
* Unknown pragmas are accepted and return no rows, like SQLite.
        CLEAR rs_result.
    ENDCASE.
  ENDMETHOD.

  METHOD pragma_table_info.
    DATA ls_table  TYPE zcl_sqlite_schema=>ty_table.
    DATA ls_view   TYPE zcl_sqlite_schema=>ty_view.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lt_row    TYPE ty_row.
    DATA lv_name   TYPE string.
    DATA lv_column TYPE string.
    DATA lv_integer TYPE int8.

    APPEND 'cid' TO rs_result-columns.
    APPEND 'name' TO rs_result-columns.
    APPEND 'type' TO rs_result-columns.
    APPEND 'notnull' TO rs_result-columns.
    APPEND 'dflt_value' TO rs_result-columns.
    APPEND 'pk' TO rs_result-columns.

    lv_name = pragma_identifier( iv_table ).
    IF lv_name = 'sqlite_schema' OR lv_name = 'sqlite_master'.
      APPEND zcl_sqlite_value=>integer( 0 ) TO lt_row.
      APPEND zcl_sqlite_value=>text( 'type' ) TO lt_row.
      APPEND zcl_sqlite_value=>text( 'TEXT' ) TO lt_row.
      APPEND zcl_sqlite_value=>integer( 0 ) TO lt_row.
      APPEND zcl_sqlite_value=>null( ) TO lt_row.
      APPEND zcl_sqlite_value=>integer( 0 ) TO lt_row.
      APPEND lt_row TO rs_result-rows.

      CLEAR lt_row.
      APPEND zcl_sqlite_value=>integer( 1 ) TO lt_row.
      APPEND zcl_sqlite_value=>text( 'name' ) TO lt_row.
      APPEND zcl_sqlite_value=>text( 'TEXT' ) TO lt_row.
      APPEND zcl_sqlite_value=>integer( 0 ) TO lt_row.
      APPEND zcl_sqlite_value=>null( ) TO lt_row.
      APPEND zcl_sqlite_value=>integer( 0 ) TO lt_row.
      APPEND lt_row TO rs_result-rows.

      CLEAR lt_row.
      APPEND zcl_sqlite_value=>integer( 2 ) TO lt_row.
      APPEND zcl_sqlite_value=>text( 'tbl_name' ) TO lt_row.
      APPEND zcl_sqlite_value=>text( 'TEXT' ) TO lt_row.
      APPEND zcl_sqlite_value=>integer( 0 ) TO lt_row.
      APPEND zcl_sqlite_value=>null( ) TO lt_row.
      APPEND zcl_sqlite_value=>integer( 0 ) TO lt_row.
      APPEND lt_row TO rs_result-rows.

      CLEAR lt_row.
      APPEND zcl_sqlite_value=>integer( 3 ) TO lt_row.
      APPEND zcl_sqlite_value=>text( 'rootpage' ) TO lt_row.
      APPEND zcl_sqlite_value=>text( 'INT' ) TO lt_row.
      APPEND zcl_sqlite_value=>integer( 0 ) TO lt_row.
      APPEND zcl_sqlite_value=>null( ) TO lt_row.
      APPEND zcl_sqlite_value=>integer( 0 ) TO lt_row.
      APPEND lt_row TO rs_result-rows.

      CLEAR lt_row.
      APPEND zcl_sqlite_value=>integer( 4 ) TO lt_row.
      APPEND zcl_sqlite_value=>text( 'sql' ) TO lt_row.
      APPEND zcl_sqlite_value=>text( 'TEXT' ) TO lt_row.
      APPEND zcl_sqlite_value=>integer( 0 ) TO lt_row.
      APPEND zcl_sqlite_value=>null( ) TO lt_row.
      APPEND zcl_sqlite_value=>integer( 0 ) TO lt_row.
      APPEND lt_row TO rs_result-rows.
      RETURN.
    ENDIF.

    ls_table = mo_schema->table( lv_name ).
    IF ls_table-name IS NOT INITIAL.
      LOOP AT ls_table-columns INTO ls_column.
        CLEAR lt_row.
        APPEND zcl_sqlite_value=>integer( CONV int8( ls_column-cid ) ) TO lt_row.
        APPEND zcl_sqlite_value=>text( ls_column-name ) TO lt_row.
        APPEND zcl_sqlite_value=>text( ls_column-type ) TO lt_row.
        IF ls_column-notnull = abap_true.
          lv_integer = 1.
        ELSE.
          lv_integer = 0.
        ENDIF.
        APPEND zcl_sqlite_value=>integer( lv_integer ) TO lt_row.
        IF ls_column-dflt_value_is_null = abap_false.
          APPEND zcl_sqlite_value=>text( ls_column-dflt_value ) TO lt_row.
        ELSE.
          APPEND zcl_sqlite_value=>null( ) TO lt_row.
        ENDIF.
        APPEND zcl_sqlite_value=>integer( CONV int8( ls_column-pk ) ) TO lt_row.
        APPEND lt_row TO rs_result-rows.
      ENDLOOP.
      RETURN.
    ENDIF.

    ls_view = mo_schema->view( lv_name ).
    IF ls_view-name IS NOT INITIAL.
      LOOP AT ls_view-columns INTO lv_column.
        CLEAR lt_row.
        APPEND zcl_sqlite_value=>integer( CONV int8( sy-tabix - 1 ) ) TO lt_row.
        APPEND zcl_sqlite_value=>text( lv_column ) TO lt_row.
        APPEND zcl_sqlite_value=>text( '' ) TO lt_row.
        APPEND zcl_sqlite_value=>integer( 0 ) TO lt_row.
        APPEND zcl_sqlite_value=>null( ) TO lt_row.
        APPEND zcl_sqlite_value=>integer( 0 ) TO lt_row.
        APPEND lt_row TO rs_result-rows.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.

  METHOD pragma_index_list.
    DATA lt_indexes TYPE zcl_sqlite_schema=>ty_indexes.
    DATA lt_tables  TYPE zcl_sqlite_schema=>ty_tables.
    DATA ls_index   TYPE zcl_sqlite_schema=>ty_index.
    DATA ls_table   TYPE zcl_sqlite_schema=>ty_table.
    DATA lt_row     TYPE ty_row.
    DATA lv_integer TYPE int8.
    DATA lv_name    TYPE string.

    APPEND 'seq' TO rs_result-columns.
    APPEND 'name' TO rs_result-columns.
    APPEND 'unique' TO rs_result-columns.
    APPEND 'origin' TO rs_result-columns.
    APPEND 'partial' TO rs_result-columns.

    lv_name = pragma_identifier( iv_table ).
    lt_indexes = mo_schema->indexes_for_table( lv_name ).
    LOOP AT lt_indexes INTO ls_index.
      CLEAR lt_row.
      APPEND zcl_sqlite_value=>integer( CONV int8( ls_index-seq ) ) TO lt_row.
      APPEND zcl_sqlite_value=>text( ls_index-name ) TO lt_row.
      IF ls_index-is_unique = abap_true.
        lv_integer = 1.
      ELSE.
        lv_integer = 0.
      ENDIF.
      APPEND zcl_sqlite_value=>integer( lv_integer ) TO lt_row.
      APPEND zcl_sqlite_value=>text( ls_index-origin ) TO lt_row.
      IF ls_index-partial = abap_true.
        lv_integer = 1.
      ELSE.
        lv_integer = 0.
      ENDIF.
      APPEND zcl_sqlite_value=>integer( lv_integer ) TO lt_row.
      APPEND lt_row TO rs_result-rows.
    ENDLOOP.

    lt_tables = mo_schema->tables( ).
    LOOP AT lt_tables INTO ls_table.
      IF to_upper( ls_table-name ) = to_upper( lv_name )
          AND ls_table-implicit_index IS NOT INITIAL.
        CLEAR lt_row.
        APPEND zcl_sqlite_value=>integer( CONV int8( lines( lt_indexes ) ) ) TO lt_row.
        APPEND zcl_sqlite_value=>text( ls_table-implicit_index ) TO lt_row.
        APPEND zcl_sqlite_value=>integer( 1 ) TO lt_row.
        APPEND zcl_sqlite_value=>text( 'pk' ) TO lt_row.
        APPEND zcl_sqlite_value=>integer( 0 ) TO lt_row.
        APPEND lt_row TO rs_result-rows.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD pragma_index_info.
    DATA ls_index       TYPE zcl_sqlite_schema=>ty_index.
    DATA ls_column      TYPE zcl_sqlite_schema=>ty_index_column.
    DATA ls_table       TYPE zcl_sqlite_schema=>ty_table.
    DATA ls_column_def  TYPE zcl_sqlite_schema=>ty_column.
    DATA lt_tables      TYPE zcl_sqlite_schema=>ty_tables.
    DATA lt_row         TYPE ty_row.
    DATA lv_name        TYPE string.
    DATA lv_pk_name     TYPE string.
    DATA lv_cid         TYPE int8.

    APPEND 'seqno' TO rs_result-columns.
    APPEND 'cid' TO rs_result-columns.
    APPEND 'name' TO rs_result-columns.

    lv_name = pragma_identifier( iv_index ).
    ls_index = mo_schema->index( lv_name ).
    IF ls_index-name IS INITIAL.
      lt_tables = mo_schema->tables( ).
      LOOP AT lt_tables INTO ls_table.
        IF to_upper( ls_table-implicit_index ) <> to_upper( lv_name ).
          CONTINUE.
        ENDIF.
        LOOP AT ls_table-pk_columns INTO lv_pk_name.
          CLEAR lt_row.
          APPEND zcl_sqlite_value=>integer( CONV int8( sy-tabix - 1 ) ) TO lt_row.
          lv_cid = 0.
          LOOP AT ls_table-columns INTO ls_column_def.
            IF to_upper( ls_column_def-name ) = to_upper( lv_pk_name ).
              lv_cid = ls_column_def-cid.
            ENDIF.
          ENDLOOP.
          APPEND zcl_sqlite_value=>integer( lv_cid ) TO lt_row.
          APPEND zcl_sqlite_value=>text( lv_pk_name ) TO lt_row.
          APPEND lt_row TO rs_result-rows.
        ENDLOOP.
        RETURN.
      ENDLOOP.
      RETURN.
    ENDIF.

    LOOP AT ls_index-columns INTO ls_column.
      CLEAR lt_row.
      APPEND zcl_sqlite_value=>integer( CONV int8( ls_column-seqno ) ) TO lt_row.
      lv_cid = ls_column-cid.
      IF lv_cid < 0.
        lv_cid = -2.
      ENDIF.
      APPEND zcl_sqlite_value=>integer( lv_cid ) TO lt_row.
      IF ls_column-cid < 0.
        APPEND zcl_sqlite_value=>null( ) TO lt_row.
      ELSE.
        APPEND zcl_sqlite_value=>text( ls_column-name ) TO lt_row.
      ENDIF.
      APPEND lt_row TO rs_result-rows.
    ENDLOOP.
  ENDMETHOD.

  METHOD pragma_integrity_check.
    DATA lt_errors TYPE string_table.
    DATA lt_row    TYPE ty_row.
    DATA lv_error  TYPE string.
    DATA lv_limit  TYPE int8.

    APPEND 'integrity_check' TO rs_result-columns.

    lt_errors = zcl_sqlite_integrity=>check(
      io_pager  = mo_pager
      io_schema = mo_schema ).

    IF lines( lt_errors ) = 0.
      APPEND zcl_sqlite_value=>text( 'ok' ) TO lt_row.
      APPEND lt_row TO rs_result-rows.
      RETURN.
    ENDIF.

    lv_limit = 100.
    IF iv_value IS NOT INITIAL.
      lv_limit = pragma_integer( iv_value ).
      IF lv_limit < 1.
        lv_limit = lines( lt_errors ).
      ENDIF.
    ENDIF.

    LOOP AT lt_errors INTO lv_error.
      IF sy-tabix > lv_limit.
        EXIT.
      ENDIF.
      CLEAR lt_row.
      APPEND zcl_sqlite_value=>text( lv_error ) TO lt_row.
      APPEND lt_row TO rs_result-rows.
    ENDLOOP.
  ENDMETHOD.

  METHOD pragma_single.
    DATA lt_row TYPE ty_row.

    APPEND iv_column TO rs_result-columns.
    APPEND zcl_sqlite_value=>integer( iv_value ) TO lt_row.
    APPEND lt_row TO rs_result-rows.
  ENDMETHOD.

  METHOD pragma_name.
    DATA lv_offset TYPE i.

    rv_name = to_upper( iv_name ).
    FIND '.' IN rv_name MATCH OFFSET lv_offset.
    IF sy-subrc = 0.
      rv_name = substring(
        val = rv_name
        off = lv_offset + 1 ).
    ENDIF.
  ENDMETHOD.

  METHOD pragma_identifier.
    DATA lv_length TYPE i.
    DATA lv_first  TYPE string.
    DATA lv_last   TYPE string.

    rv_value = iv_value.
    lv_length = strlen( rv_value ).
    IF lv_length < 2.
      RETURN.
    ENDIF.

    lv_first = substring(
      val = rv_value
      len = 1 ).
    lv_last = substring(
      val = rv_value
      off = lv_length - 1
      len = 1 ).

    IF lv_first = '''' AND lv_last = ''''.
      rv_value = substring(
        val = rv_value
        off = 1
        len = lv_length - 2 ).
      REPLACE ALL OCCURRENCES OF '''''' IN rv_value WITH ''''.
    ELSEIF lv_first = '"' AND lv_last = '"'.
      rv_value = substring(
        val = rv_value
        off = 1
        len = lv_length - 2 ).
      REPLACE ALL OCCURRENCES OF '""' IN rv_value WITH '"'.
    ELSEIF lv_first = '`' AND lv_last = '`'.
      rv_value = substring(
        val = rv_value
        off = 1
        len = lv_length - 2 ).
      REPLACE ALL OCCURRENCES OF '``' IN rv_value WITH '`'.
    ELSEIF lv_first = '[' AND lv_last = ']'.
      rv_value = substring(
        val = rv_value
        off = 1
        len = lv_length - 2 ).
      REPLACE ALL OCCURRENCES OF ']]' IN rv_value WITH ']'.
    ENDIF.
  ENDMETHOD.

  METHOD pragma_integer.
    DATA lv_text TYPE string.

    lv_text = pragma_identifier( iv_value ).
    IF lv_text IS INITIAL.
      RETURN.
    ENDIF.
    IF lv_text(1) CO '+-0123456789'.
      rv_value = zcl_sqlite_expr_eval=>value_to_integer( zcl_sqlite_value=>text( lv_text ) ).
    ENDIF.
  ENDMETHOD.

  METHOD foreign_keys_value.
    DATA lv_text TYPE string.
    DATA lv_integer TYPE int8.

    lv_text = to_upper( pragma_identifier( iv_value ) ).
    CASE lv_text.
      WHEN 'ON' OR 'TRUE' OR 'YES'.
        rv_enabled = abap_true.
      WHEN 'OFF' OR 'FALSE' OR 'NO'.
        rv_enabled = abap_false.
      WHEN OTHERS.
        lv_integer = pragma_integer( iv_value ).
        rv_enabled = xsdbool( lv_integer > 0 ).
    ENDCASE.
  ENDMETHOD.

  METHOD pragma_sign32.
    IF iv_value > 2147483647.
      rv_value = iv_value - 4294967296.
    ELSE.
      rv_value = iv_value.
    ENDIF.
  ENDMETHOD.

  METHOD pragma_schema_empty.
    rv_empty = xsdbool(
      lines( mo_schema->tables( ) ) = 0
      AND lines( mo_schema->views( ) ) = 0
      AND lines( mo_schema->indexes( ) ) = 0 ).
  ENDMETHOD.

  METHOD execute_create_table.
    DATA ls_existing TYPE zcl_sqlite_schema=>ty_table.
    DATA ls_view TYPE zcl_sqlite_schema=>ty_view.
    DATA ls_entry TYPE zcl_sqlite_catalog=>ty_entry.
    DATA lo_schema TYPE REF TO zcl_sqlite_schema.
    DATA lv_root_page TYPE i.
    DATA lv_name TYPE string.
    DATA lt_columns TYPE zcl_sqlite_ast_create_table=>ty_columns.
    DATA lt_constraints TYPE zcl_sqlite_ast_column_def=>ty_constraints.
    DATA lo_column TYPE REF TO zcl_sqlite_ast_column_def.
    DATA lo_constraint TYPE REF TO zcl_sqlite_ast_constraint.

    lv_name = io_statement->get_name( ).
    IF io_statement->is_temporary( ) = abap_true.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = 'temporary tables are not supported'.
    ENDIF.

    ls_existing = mo_schema->table( lv_name ).
    IF ls_existing-name IS NOT INITIAL.
      IF io_statement->is_if_not_exists( ) = abap_true.
        RETURN.
      ENDIF.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |table { lv_name } already exists|.
    ENDIF.
    ls_view = mo_schema->view( lv_name ).
    IF ls_view-name IS NOT INITIAL.
      IF io_statement->is_if_not_exists( ) = abap_true.
        RETURN.
      ENDIF.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |view { lv_name } already exists|.
    ENDIF.

    lv_root_page = mo_pager->allocate_page( ).
    IF io_statement->is_without_rowid( ) = abap_true.
      mo_pager->put_page(
        iv_page = lv_root_page
        iv_data = zcl_sqlite_btree=>empty_index_leaf(
          mo_pager->page_size( ) ) ).
    ELSE.
      mo_pager->put_page(
        iv_page = lv_root_page
        iv_data = zcl_sqlite_btree=>empty_table_leaf(
          mo_pager->page_size( ) ) ).
    ENDIF.

    ls_entry-type = 'table'.
    ls_entry-name = lv_name.
    ls_entry-tbl_name = lv_name.
    ls_entry-rootpage = lv_root_page.
    ls_entry-sql = normalized_sql( iv_sql ).
    ls_entry-sql_is_null = abap_false.
    zcl_sqlite_catalog=>append(
      io_pager = mo_pager
      is_entry = ls_entry ).

    create_autoindexes( lv_name ).

    lo_schema = zcl_sqlite_schema=>read( mo_pager ).
    ls_existing = lo_schema->table( lv_name ).
    IF ls_existing-without_rowid = abap_true.
      IF lines( ls_existing-pk_columns ) = 0.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = |PRIMARY KEY missing on table { lv_name }|.
      ENDIF.
      lt_columns = io_statement->get_columns( ).
      LOOP AT lt_columns INTO lo_column.
        lt_constraints = lo_column->get_constraints( ).
        LOOP AT lt_constraints INTO lo_constraint.
          IF lo_constraint->is_autoincrement( ) = abap_true.
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING
                iv_code    = zcx_sqlite_error=>sqlite_error
                iv_message = 'AUTOINCREMENT not allowed on WITHOUT ROWID tables'.
          ENDIF.
        ENDLOOP.
      ENDLOOP.
    ENDIF.
    IF ls_existing-autoincrement = abap_true.
      ensure_sequence_table( ).
    ENDIF.

    mo_pager->bump_schema_cookie( ).
  ENDMETHOD.

  METHOD execute_create_view.
    DATA ls_table TYPE zcl_sqlite_schema=>ty_table.
    DATA ls_view TYPE zcl_sqlite_schema=>ty_view.
    DATA ls_entry TYPE zcl_sqlite_catalog=>ty_entry.
    DATA lv_name TYPE string.

    IF io_statement->is_temporary( ) = abap_true.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = 'temporary views are not supported'.
    ENDIF.

    lv_name = strip_schema_name( io_statement->get_name( ) ).
    ls_table = mo_schema->table( lv_name ).
    IF ls_table-name IS NOT INITIAL.
      IF io_statement->is_if_not_exists( ) = abap_true.
        RETURN.
      ENDIF.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |table { lv_name } already exists|.
    ENDIF.
    ls_view = mo_schema->view( lv_name ).
    IF ls_view-name IS NOT INITIAL.
      IF io_statement->is_if_not_exists( ) = abap_true.
        RETURN.
      ENDIF.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |view { lv_name } already exists|.
    ENDIF.

    ls_entry-type = 'view'.
    ls_entry-name = lv_name.
    ls_entry-tbl_name = lv_name.
    ls_entry-rootpage = 0.
    ls_entry-sql = normalized_sql( iv_sql ).
    ls_entry-sql_is_null = abap_false.
    zcl_sqlite_catalog=>append(
      io_pager = mo_pager
      is_entry = ls_entry ).

    mo_pager->bump_schema_cookie( ).
  ENDMETHOD.

  METHOD execute_alter_table.
    CASE io_statement->get_action( ).
      WHEN zcl_sqlite_ast_alter_table=>c_rename_to.
        alter_rename_table( io_statement ).
      WHEN zcl_sqlite_ast_alter_table=>c_rename_column.
        alter_rename_column( io_statement ).
      WHEN zcl_sqlite_ast_alter_table=>c_add_column.
        alter_add_column(
          io_statement = io_statement
          iv_sql       = iv_sql ).
      WHEN zcl_sqlite_ast_alter_table=>c_drop_column.
        alter_drop_column( io_statement ).
      WHEN OTHERS.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = |unsupported ALTER TABLE action: { io_statement->get_action( ) }|.
    ENDCASE.

    mo_pager->bump_schema_cookie( ).
  ENDMETHOD.

  METHOD alter_rename_table.
    DATA lt_entries TYPE zcl_sqlite_catalog=>ty_entries.
    DATA ls_entry TYPE zcl_sqlite_catalog=>ty_entry.
    DATA ls_index_entry TYPE zcl_sqlite_catalog=>ty_entry.
    DATA ls_table TYPE zcl_sqlite_schema=>ty_table.
    DATA lv_old_name TYPE string.
    DATA lv_new_name TYPE string.
    DATA lv_sql TYPE string.
    DATA lv_prefix TYPE string.
    DATA lv_suffix TYPE string.
    DATA lv_quoted_name TYPE string.

    lv_old_name = strip_schema_name( io_statement->get_table_name( ) ).
    ls_table = mo_schema->table( lv_old_name ).
    IF ls_table-name IS INITIAL.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |no such table: { lv_old_name }|.
    ENDIF.
    lv_new_name = strip_schema_name( io_statement->get_new_name( ) ).
    lv_quoted_name = quote_identifier( lv_new_name ).
    lt_entries = zcl_sqlite_catalog=>read( mo_pager ).

    LOOP AT lt_entries INTO ls_entry.
      IF to_upper( ls_entry-name ) = to_upper( lv_new_name ).
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = |there is already another table or index with this name: { lv_new_name }|.
      ENDIF.
    ENDLOOP.

    ls_entry = catalog_entry(
      it_entries = lt_entries
      iv_name    = lv_old_name ).
    ls_entry-name = lv_new_name.
    ls_entry-tbl_name = lv_new_name.
    ls_entry-sql = replace_table_declaration(
      iv_sql      = ls_entry-sql
      iv_new_name = lv_quoted_name ).
    zcl_sqlite_catalog=>update(
      io_pager = mo_pager
      iv_name  = lv_old_name
      is_entry = ls_entry ).

    LOOP AT lt_entries INTO ls_index_entry.
      IF to_upper( ls_index_entry-type ) <> 'INDEX'
          OR to_upper( ls_index_entry-tbl_name ) <> to_upper( lv_old_name ).
        CONTINUE.
      ENDIF.
      IF ls_index_entry-sql_is_null = abap_true.
        lv_prefix = |sqlite_autoindex_{ lv_old_name }_|.
        IF strlen( ls_index_entry-name ) > strlen( lv_prefix )
            AND to_upper( substring(
              val = ls_index_entry-name
              off = 0
              len = strlen( lv_prefix ) ) ) = to_upper( lv_prefix ).
          lv_suffix = substring(
            val = ls_index_entry-name
            off = strlen( lv_prefix )
            len = strlen( ls_index_entry-name ) - strlen( lv_prefix ) ).
          ls_index_entry-name = |sqlite_autoindex_{ lv_new_name }_{ lv_suffix }|.
        ENDIF.
      ELSE.
        ls_index_entry-sql = replace_index_table(
          iv_sql      = ls_index_entry-sql
          iv_new_name = lv_quoted_name ).
      ENDIF.
      ls_index_entry-tbl_name = lv_new_name.
      zcl_sqlite_catalog=>update(
        io_pager = mo_pager
        iv_name  = ls_index_entry-name
        is_entry = ls_index_entry ).
    ENDLOOP.

    LOOP AT lt_entries INTO ls_entry.
      IF ls_entry-sql_is_null = abap_true
          OR ( to_upper( ls_entry-type ) <> 'VIEW'
            AND to_upper( ls_entry-type ) <> 'TRIGGER' ).
        CONTINUE.
      ENDIF.
      lv_sql = replace_identifiers(
        iv_sql = ls_entry-sql
        iv_old = lv_old_name
        iv_new = lv_quoted_name ).
      IF lv_sql <> ls_entry-sql.
        ls_entry-sql = lv_sql.
        IF to_upper( ls_entry-tbl_name ) = to_upper( lv_old_name ).
          ls_entry-tbl_name = lv_new_name.
        ENDIF.
        zcl_sqlite_catalog=>update(
          io_pager = mo_pager
          iv_name  = ls_entry-name
          is_entry = ls_entry ).
      ENDIF.
    ENDLOOP.

    IF ls_table-autoincrement = abap_true.
      rename_sequence(
        iv_old_name = lv_old_name
        iv_new_name = lv_new_name ).
    ENDIF.
    mo_schema = zcl_sqlite_schema=>read( mo_pager ).
  ENDMETHOD.

  METHOD alter_rename_column.
    DATA lt_entries TYPE zcl_sqlite_catalog=>ty_entries.
    DATA ls_entry TYPE zcl_sqlite_catalog=>ty_entry.
    DATA ls_table TYPE zcl_sqlite_schema=>ty_table.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lv_table_name TYPE string.
    DATA lv_old_column TYPE string.
    DATA lv_new_column TYPE string.
    DATA lv_old_upper TYPE string.
    DATA lv_new_upper TYPE string.
    DATA lv_found TYPE abap_bool.
    DATA lv_sql TYPE string.

    lv_table_name = strip_schema_name( io_statement->get_table_name( ) ).
    ls_table = mo_schema->table( lv_table_name ).
    IF ls_table-name IS INITIAL.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |no such table: { lv_table_name }|.
    ENDIF.
    lv_old_column = io_statement->get_old_column( ).
    lv_new_column = io_statement->get_new_column( ).
    lv_old_upper = to_upper( lv_old_column ).
    lv_new_upper = to_upper( lv_new_column ).
    LOOP AT ls_table-columns INTO ls_column.
      CASE to_upper( ls_column-name ).
        WHEN lv_old_upper.
          lv_found = abap_true.
        WHEN lv_new_upper.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code    = zcx_sqlite_error=>sqlite_error
              iv_message = |duplicate column name: { lv_new_column }|.
      ENDCASE.
    ENDLOOP.
    IF lv_found = abap_false.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |no such column: "{ lv_old_column }"|.
    ENDIF.

    lt_entries = zcl_sqlite_catalog=>read( mo_pager ).
    ls_entry = catalog_entry(
      it_entries = lt_entries
      iv_name    = lv_table_name ).
    ls_entry-sql = replace_identifiers(
      iv_sql = ls_entry-sql
      iv_old = lv_old_column
      iv_new = lv_new_column ).
    zcl_sqlite_catalog=>update(
      io_pager = mo_pager
      iv_name  = lv_table_name
      is_entry = ls_entry ).

    LOOP AT lt_entries INTO ls_entry.
      IF to_upper( ls_entry-type ) = 'INDEX'
          AND to_upper( ls_entry-tbl_name ) = to_upper( lv_table_name )
          AND ls_entry-sql_is_null = abap_false.
        ls_entry-sql = replace_identifiers(
          iv_sql = ls_entry-sql
          iv_old = lv_old_column
          iv_new = lv_new_column ).
        zcl_sqlite_catalog=>update(
          io_pager = mo_pager
          iv_name  = ls_entry-name
          is_entry = ls_entry ).
      ELSEIF ls_entry-sql_is_null = abap_false
          AND ( to_upper( ls_entry-type ) = 'VIEW'
             OR to_upper( ls_entry-type ) = 'TRIGGER' ).
        IF sql_references_table(
            iv_sql        = ls_entry-sql
            iv_type       = ls_entry-type
            iv_table_name = lv_table_name ) = abap_false.
          CONTINUE.
        ENDIF.
        lv_sql = replace_identifiers(
          iv_sql = ls_entry-sql
          iv_old = lv_old_column
          iv_new = lv_new_column ).
        IF lv_sql <> ls_entry-sql.
          ls_entry-sql = lv_sql.
          zcl_sqlite_catalog=>update(
            io_pager = mo_pager
            iv_name  = ls_entry-name
            is_entry = ls_entry ).
        ENDIF.
      ENDIF.
    ENDLOOP.

    mo_schema = zcl_sqlite_schema=>read( mo_pager ).
  ENDMETHOD.

  METHOD alter_add_column.
    DATA lt_entries TYPE zcl_sqlite_catalog=>ty_entries.
    DATA ls_entry TYPE zcl_sqlite_catalog=>ty_entry.
    DATA ls_table TYPE zcl_sqlite_schema=>ty_table.
    DATA ls_new_table TYPE zcl_sqlite_schema=>ty_table.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA ls_new_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lo_column TYPE REF TO zcl_sqlite_ast_column_def.
    DATA lo_constraint TYPE REF TO zcl_sqlite_ast_constraint.
    DATA lt_constraints TYPE zcl_sqlite_ast_column_def=>ty_constraints.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA lo_default TYPE REF TO zcl_sqlite_ast_node.
    DATA lt_rows TYPE ty_memory_rows.
    DATA lv_table_name TYPE string.
    DATA lv_column_name TYPE string.
    DATA lv_has_not_null TYPE abap_bool.
    DATA lv_has_default TYPE abap_bool.

    lv_table_name = strip_schema_name( io_statement->get_table_name( ) ).
    ls_table = mo_schema->table( lv_table_name ).
    IF ls_table-name IS INITIAL.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |no such table: { lv_table_name }|.
    ENDIF.
    lo_column = io_statement->get_column( ).
    lv_column_name = lo_column->get_name( ).
    LOOP AT ls_table-columns INTO ls_column.
      IF to_upper( ls_column-name ) = to_upper( lv_column_name ).
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = |duplicate column name: { lv_column_name }|.
      ENDIF.
    ENDLOOP.

    lt_constraints = lo_column->get_constraints( ).
    LOOP AT lt_constraints INTO lo_constraint.
      CASE lo_constraint->get_kind( ).
        WHEN 'PRIMARY KEY'.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code    = zcx_sqlite_error=>sqlite_error
              iv_message = 'Cannot add a PRIMARY KEY column'.
        WHEN 'UNIQUE'.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code    = zcx_sqlite_error=>sqlite_error
              iv_message = 'Cannot add a UNIQUE column'.
        WHEN 'NOT NULL'.
          lv_has_not_null = abap_true.
        WHEN 'DEFAULT'.
          lv_has_default = abap_true.
          lo_default = lo_constraint->get_expression( ).
      ENDCASE.
    ENDLOOP.

    lt_rows = read_table_rows( ls_table ).
    IF lv_has_not_null = abap_true AND lines( lt_rows ) > 0.
      IF lv_has_default = abap_false.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = 'Cannot add a NOT NULL column with default value NULL'.
      ENDIF.
      lo_value = zcl_sqlite_expr_eval=>evaluate( lo_default ).
      IF lo_value->is_null( ) = abap_true.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = 'Cannot add a NOT NULL column with default value NULL'.
      ENDIF.
    ENDIF.

    lt_entries = zcl_sqlite_catalog=>read( mo_pager ).
    ls_entry = catalog_entry(
      it_entries = lt_entries
      iv_name    = lv_table_name ).
    ls_entry-sql = add_column_sql(
      iv_table_sql = ls_entry-sql
      iv_alter_sql = iv_sql ).
    zcl_sqlite_catalog=>update(
      io_pager = mo_pager
      iv_name  = lv_table_name
      is_entry = ls_entry ).

    mo_schema = zcl_sqlite_schema=>read( mo_pager ).
    ls_new_table = mo_schema->table( lv_table_name ).
    READ TABLE ls_new_table-columns INTO ls_new_column INDEX lines( ls_new_table-columns ).
    lo_value = zcl_sqlite_value=>null( ).
    IF ls_new_column-default_expression IS BOUND.
      lo_value = zcl_sqlite_expr_eval=>evaluate( ls_new_column-default_expression ).
    ENDIF.
    lo_value = zcl_sqlite_expr_eval=>apply_affinity(
      io_value = lo_value
      iv_type  = ls_new_column-type ).
    alter_rewrite_rows(
      is_old_table = ls_table
      is_new_table = ls_new_table
      iv_add_value = lo_value
      iv_add       = abap_true ).
  ENDMETHOD.

  METHOD alter_drop_column.
    DATA lt_entries TYPE zcl_sqlite_catalog=>ty_entries.
    DATA ls_entry TYPE zcl_sqlite_catalog=>ty_entry.
    DATA ls_table TYPE zcl_sqlite_schema=>ty_table.
    DATA ls_new_table TYPE zcl_sqlite_schema=>ty_table.
    DATA ls_index TYPE zcl_sqlite_schema=>ty_index.
    DATA lo_ast TYPE REF TO zcl_sqlite_ast_create_table.
    DATA lo_constraint TYPE REF TO zcl_sqlite_ast_constraint.
    DATA lv_table_name TYPE string.
    DATA lv_column_name TYPE string.
    DATA lv_cid TYPE i.

    lv_table_name = strip_schema_name( io_statement->get_table_name( ) ).
    ls_table = mo_schema->table( lv_table_name ).
    IF ls_table-name IS INITIAL.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |no such table: { lv_table_name }|.
    ENDIF.
    lv_column_name = io_statement->get_old_column( ).

    lt_entries = zcl_sqlite_catalog=>read( mo_pager ).
    ls_entry = catalog_entry(
      it_entries = lt_entries
      iv_name    = lv_table_name ).
    lo_ast ?= zcl_sqlite_parser=>parse_statement( ls_entry-sql ).

    lv_cid = validate_drop_column(
      io_ast         = lo_ast
      is_table       = ls_table
      iv_column_name = lv_column_name ).

    LOOP AT lo_ast->get_constraints( ) INTO lo_constraint.
      validate_drop_constraint(
        io_constraint  = lo_constraint
        iv_table_name  = lv_table_name
        iv_column_name = lv_column_name ).
    ENDLOOP.

    LOOP AT ls_table-indexes INTO ls_index.
      validate_drop_index(
        is_index       = ls_index
        it_entries     = lt_entries
        iv_column_name = lv_column_name ).
    ENDLOOP.

    ls_entry = catalog_entry(
      it_entries = lt_entries
      iv_name    = lv_table_name ).
    ls_entry-sql = drop_column_sql(
      iv_table_sql   = ls_entry-sql
      iv_column_name = lv_column_name ).
    zcl_sqlite_catalog=>update(
      io_pager = mo_pager
      iv_name  = lv_table_name
      is_entry = ls_entry ).

    mo_schema = zcl_sqlite_schema=>read( mo_pager ).
    ls_new_table = mo_schema->table( lv_table_name ).
    alter_rewrite_rows(
      is_old_table = ls_table
      is_new_table = ls_new_table
      iv_add_value = zcl_sqlite_value=>null( )
      iv_drop_cid  = lv_cid ).

    validate_drop_views( lv_column_name ).
  ENDMETHOD.

  METHOD validate_drop_column.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lo_column TYPE REF TO zcl_sqlite_ast_column_def.
    DATA lo_constraint TYPE REF TO zcl_sqlite_ast_constraint.
    DATA lv_name TYPE string.
    DATA lv_found TYPE abap_bool.

    LOOP AT is_table-columns INTO ls_column.
      IF to_upper( ls_column-name ) = to_upper( iv_column_name ).
        lv_found = abap_true.
        rv_cid = ls_column-cid.
        EXIT.
      ENDIF.
    ENDLOOP.
    IF lv_found = abap_false.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |no such column: "{ iv_column_name }"|.
    ENDIF.

    LOOP AT is_table-pk_columns INTO lv_name.
      IF to_upper( lv_name ) = to_upper( iv_column_name ).
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = |cannot drop PRIMARY KEY column: "{ iv_column_name }"|.
      ENDIF.
    ENDLOOP.

    LOOP AT io_ast->get_columns( ) INTO lo_column.
      IF to_upper( lo_column->get_name( ) ) <> to_upper( iv_column_name ).
        CONTINUE.
      ENDIF.
      LOOP AT lo_column->get_constraints( ) INTO lo_constraint.
        IF lo_constraint->get_kind( ) = 'UNIQUE'.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code    = zcx_sqlite_error=>sqlite_error
              iv_message = |cannot drop UNIQUE column: "{ iv_column_name }"|.
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.

  METHOD validate_drop_constraint.
    DATA lt_columns TYPE zcl_sqlite_ast_node=>ty_names.
    DATA lt_indexed TYPE zcl_sqlite_ast_constraint=>ty_indexed_columns.
    DATA lo_indexed TYPE REF TO zcl_sqlite_ast_indexed_column.
    DATA lv_name TYPE string.

    CASE io_constraint->get_kind( ).
      WHEN 'FOREIGN KEY'.
        lt_columns = io_constraint->get_columns( ).
        LOOP AT lt_columns INTO lv_name.
          IF to_upper( lv_name ) = to_upper( iv_column_name ).
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING
                iv_code    = zcx_sqlite_error=>sqlite_error
                iv_message = |error in table { iv_table_name } after drop column: | &&
                             |unknown column "{ iv_column_name }" in foreign key definition|.
          ENDIF.
        ENDLOOP.
      WHEN OTHERS.
        lt_indexed = io_constraint->get_indexed_columns( ).
        LOOP AT lt_indexed INTO lo_indexed.
          IF to_upper( lo_indexed->get_name( ) ) = to_upper( iv_column_name ).
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING
                iv_code    = zcx_sqlite_error=>sqlite_error
                iv_message = |error in table { iv_table_name } after drop column: | &&
                             |no such column: { iv_column_name }|.
          ENDIF.
        ENDLOOP.
        IF io_constraint->get_expression( ) IS BOUND
            AND has_identifier(
              iv_sql  = io_constraint->get_expression( )->dump( )
              iv_name = iv_column_name ) = abap_true.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code    = zcx_sqlite_error=>sqlite_error
              iv_message = |error in table { iv_table_name } after drop column: | &&
                           |no such column: { iv_column_name }|.
        ENDIF.
    ENDCASE.
  ENDMETHOD.

  METHOD validate_drop_index.
    DATA ls_index_column TYPE zcl_sqlite_schema=>ty_index_column.
    DATA ls_entry TYPE zcl_sqlite_catalog=>ty_entry.
    DATA lo_index TYPE REF TO zcl_sqlite_ast_create_index.

    LOOP AT is_index-columns INTO ls_index_column.
      IF to_upper( ls_index_column-name ) = to_upper( iv_column_name ).
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = |error in index { is_index-name } after drop column: | &&
                         |no such column: { iv_column_name }|.
      ENDIF.
    ENDLOOP.

    IF is_index-origin <> 'c'.
      RETURN.
    ENDIF.
    ls_entry = catalog_entry(
      it_entries = it_entries
      iv_name    = is_index-name ).
    lo_index ?= zcl_sqlite_parser=>parse_statement( ls_entry-sql ).
    IF lo_index->get_where( ) IS BOUND
        AND has_identifier(
          iv_sql  = lo_index->get_where( )->dump( )
          iv_name = iv_column_name ) = abap_true.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |error in index { is_index-name } after drop column: | &&
                       |no such column: { iv_column_name }|.
    ENDIF.
  ENDMETHOD.

  METHOD validate_drop_views.
    DATA ls_view  TYPE zcl_sqlite_schema=>ty_view.
    DATA lo_error TYPE REF TO zcx_sqlite_error.

    LOOP AT mo_schema->views( ) INTO ls_view.
      TRY.
          validate_view_query( ls_view-statement ).
        CATCH zcx_sqlite_error INTO lo_error.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code    = zcx_sqlite_error=>sqlite_error
              iv_message = |error in view { ls_view-name } after drop column: | &&
                           lo_error->message.
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD validate_view_query.
    DATA lo_select     TYPE REF TO zcl_sqlite_ast_select.
    DATA lo_compound   TYPE REF TO zcl_sqlite_ast_compound.
    DATA lo_subquery   TYPE REF TO zcl_sqlite_ast_subquery_ref.
    DATA lo_with       TYPE REF TO zcl_sqlite_ast_with.
    DATA lo_cte        TYPE REF TO zcl_sqlite_ast_cte.
    DATA lo_error      TYPE REF TO zcx_sqlite_error.
    DATA lt_previous   TYPE ty_cte_scopes.

    IF io_statement IS INSTANCE OF zcl_sqlite_ast_select.
      lo_select ?= io_statement.
      validate_select_references( lo_select ).
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_compound.
      lo_compound ?= io_statement.
      validate_view_query( lo_compound->get_left( ) ).
      validate_view_query( lo_compound->get_right( ) ).
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_subquery_ref.
      lo_subquery ?= io_statement.
      validate_view_query( lo_subquery->get_statement( ) ).
    ELSEIF io_statement IS INSTANCE OF zcl_sqlite_ast_with.
      lo_with ?= io_statement.
      lt_previous = enter_with_scope( lo_with ).
      TRY.
          LOOP AT lo_with->get_ctes( ) INTO lo_cte.
            validate_view_query( lo_cte->get_statement( ) ).
          ENDLOOP.
          validate_view_query( lo_with->get_statement( ) ).
          mt_cte_scope = lt_previous.
        CATCH zcx_sqlite_error INTO lo_error.
          mt_cte_scope = lt_previous.
          RAISE EXCEPTION lo_error.
      ENDTRY.
    ENDIF.
  ENDMETHOD.

  METHOD validate_select_references.
    DATA lo_planner       TYPE REF TO zcl_sqlite_planner.
    DATA lo_context       TYPE REF TO zcl_sqlite_row.
    DATA lo_expression    TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_order_by      TYPE REF TO zcl_sqlite_ast_order_by.
    DATA lt_from          TYPE zcl_sqlite_ast_select=>ty_from.
    DATA lt_project       TYPE zcl_sqlite_project=>ty_columns.
    DATA lt_group_by      TYPE zcl_sqlite_ast_select=>ty_expressions.
    DATA lt_order_by      TYPE zcl_sqlite_ast_order_by=>ty_list.
    DATA ls_project       TYPE zcl_sqlite_project=>ty_column.
    DATA ls_from_plan     TYPE ty_from_plan.
    DATA ls_from_column   TYPE zcl_sqlite_join=>ty_column.

    lt_from = io_select->get_from( ).
    IF lines( lt_from ) > 0.
      lo_planner = NEW zcl_sqlite_planner(
        io_schema = mo_schema
        it_from   = lt_from
        io_where  = io_select->get_where( ) ).
      ls_from_plan = build_from_list(
        it_from    = lt_from
        io_planner = lo_planner ).
    ENDIF.

    lt_project = project_columns(
      it_result_columns = io_select->get_columns( )
      it_table_columns  = ls_from_plan-columns ).

    lo_context = NEW zcl_sqlite_row( ).
    LOOP AT ls_from_plan-columns INTO ls_from_column.
      lo_context->add_cell(
        iv_name       = ls_from_column-name
        iv_table_name = ls_from_column-table_name
        io_value      = zcl_sqlite_value=>null( )
        iv_collation  = ls_from_column-collation
        iv_hidden     = ls_from_column-hidden ).
    ENDLOOP.

    LOOP AT lt_project INTO ls_project.
      zcl_sqlite_expr_eval=>validate_names(
        io_expression = ls_project-expression
        io_context    = lo_context ).
    ENDLOOP.

    IF io_select->get_where( ) IS BOUND.
      zcl_sqlite_expr_eval=>validate_names(
        io_expression = io_select->get_where( )
        io_context    = lo_context ).
    ENDIF.

    lt_group_by = io_select->get_group_by( ).
    LOOP AT lt_group_by INTO lo_expression.
      IF is_result_alias(
          io_expression      = lo_expression
          it_project_columns = lt_project ) = abap_false.
        zcl_sqlite_expr_eval=>validate_names(
          io_expression = lo_expression
          io_context    = lo_context ).
      ENDIF.
    ENDLOOP.

    IF io_select->get_having( ) IS BOUND
        AND is_result_alias(
          io_expression      = io_select->get_having( )
          it_project_columns = lt_project ) = abap_false.
      zcl_sqlite_expr_eval=>validate_names(
        io_expression = io_select->get_having( )
        io_context    = lo_context ).
    ENDIF.

    lt_order_by = io_select->get_order_by( ).
    LOOP AT lt_order_by INTO lo_order_by.
      IF is_result_alias(
          io_expression      = lo_order_by->get_expression( )
          it_project_columns = lt_project ) = abap_false.
        zcl_sqlite_expr_eval=>validate_names(
          io_expression = lo_order_by->get_expression( )
          io_context    = lo_context ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD is_result_alias.
    DATA lo_name    TYPE REF TO zcl_sqlite_ast_name.
    DATA ls_project TYPE zcl_sqlite_project=>ty_column.

    IF io_expression IS NOT INSTANCE OF zcl_sqlite_ast_name.
      RETURN.
    ENDIF.
    lo_name ?= io_expression.
    IF lo_name->get_kind( ) <> zcl_sqlite_ast_name=>c_column.
      RETURN.
    ENDIF.
    LOOP AT it_project_columns INTO ls_project.
      IF to_upper( ls_project-name ) = to_upper( lo_name->get_text( ) ).
        rv_alias = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD alter_rewrite_rows.
    DATA lt_rows TYPE ty_memory_rows.
    DATA ls_row TYPE ty_memory_row.
    DATA lv_tabix TYPE i.

    lt_rows = read_table_rows( is_old_table ).
    LOOP AT lt_rows INTO ls_row.
      lv_tabix = sy-tabix.
      IF iv_add = abap_true.
        APPEND iv_add_value TO ls_row-values.
      ENDIF.
      IF iv_drop_cid >= 0.
        DELETE ls_row-values INDEX iv_drop_cid + 1.
      ENDIF.
      MODIFY lt_rows FROM ls_row INDEX lv_tabix.
    ENDLOOP.
    write_table_rows(
      is_table = is_new_table
      it_rows  = lt_rows ).
  ENDMETHOD.

  METHOD add_column_sql.
    DATA lv_close TYPE i.
    DATA lv_definition TYPE string.

    lv_definition = extract_add_column( iv_alter_sql ).
    lv_close = find_column_list_close( iv_table_sql ).
    IF lv_definition IS INITIAL OR lv_close = 0.
      rv_sql = iv_table_sql.
      RETURN.
    ENDIF.

    rv_sql = substring(
      val = iv_table_sql
      off = 0
      len = lv_close - 1 ) && |, | && lv_definition && substring(
        val = iv_table_sql
        off = lv_close - 1 ).
  ENDMETHOD.

  METHOD drop_column_sql.
    DATA lt_tokens TYPE zcl_sqlite_tokenizer=>ty_tokens.
    DATA ls_token TYPE zcl_sqlite_tokenizer=>ty_token.
    DATA lt_kept TYPE string_table.
    DATA lv_depth TYPE i.
    DATA lv_segment_start TYPE i.
    DATA lv_inner_start TYPE i.
    DATA lv_close TYPE i.
    DATA lv_segment TYPE string.
    DATA lv_joined TYPE string.

    lt_tokens = zcl_sqlite_tokenizer=>tokenize( iv_table_sql ).
    LOOP AT lt_tokens INTO ls_token.
      CASE ls_token-kind.
        WHEN zcl_sqlite_tokenizer=>c_lparen.
          lv_depth = lv_depth + 1.
          IF lv_depth = 1.
            lv_inner_start = ls_token-offset + ls_token-length.
            lv_segment_start = lv_inner_start.
          ENDIF.
        WHEN zcl_sqlite_tokenizer=>c_comma.
          IF lv_depth = 1.
            keep_column_segment(
              EXPORTING
                iv_sql         = iv_table_sql
                iv_start       = lv_segment_start
                iv_end         = ls_token-offset
                iv_column_name = iv_column_name
              CHANGING
                ct_kept        = lt_kept ).
            lv_segment_start = ls_token-offset + ls_token-length.
          ENDIF.
        WHEN zcl_sqlite_tokenizer=>c_rparen.
          IF lv_depth > 0.
            lv_depth = lv_depth - 1.
            IF lv_depth = 0.
              keep_column_segment(
                EXPORTING
                  iv_sql         = iv_table_sql
                  iv_start       = lv_segment_start
                  iv_end         = ls_token-offset
                  iv_column_name = iv_column_name
                CHANGING
                  ct_kept        = lt_kept ).
              lv_close = ls_token-offset.
              EXIT.
            ENDIF.
          ENDIF.
      ENDCASE.
    ENDLOOP.

    IF lv_close = 0 OR lv_inner_start = 0.
      rv_sql = iv_table_sql.
      RETURN.
    ENDIF.

    LOOP AT lt_kept INTO lv_segment.
      IF lv_joined IS NOT INITIAL.
        lv_joined = lv_joined && |, |.
      ENDIF.
      lv_joined = lv_joined && lv_segment.
    ENDLOOP.

    rv_sql = substring(
      val = iv_table_sql
      off = 0
      len = lv_inner_start - 1 ) && lv_joined && substring(
        val = iv_table_sql
        off = lv_close - 1 ).
  ENDMETHOD.

  METHOD keep_column_segment.
    DATA lt_tokens TYPE zcl_sqlite_tokenizer=>ty_tokens.
    DATA ls_token TYPE zcl_sqlite_tokenizer=>ty_token.
    DATA lv_segment TYPE string.
    DATA lv_name TYPE string.

    IF iv_end <= iv_start.
      RETURN.
    ENDIF.
    lv_segment = substring(
      val = iv_sql
      off = iv_start - 1
      len = iv_end - iv_start ).
    lv_segment = shift_left( lv_segment ).
    lv_segment = shift_right( lv_segment ).
    lt_tokens = zcl_sqlite_tokenizer=>tokenize( lv_segment ).
    READ TABLE lt_tokens INTO ls_token INDEX 1.
    IF sy-subrc <> 0.
      APPEND lv_segment TO ct_kept.
      RETURN.
    ENDIF.
    IF ls_token-kind <> zcl_sqlite_tokenizer=>c_identifier
        AND ls_token-kind <> zcl_sqlite_tokenizer=>c_keyword.
      APPEND lv_segment TO ct_kept.
      RETURN.
    ENDIF.

    lv_name = to_upper( ls_token-value ).
    IF lv_name = 'CONSTRAINT'
        OR lv_name = 'PRIMARY'
        OR lv_name = 'UNIQUE'
        OR lv_name = 'CHECK'
        OR lv_name = 'FOREIGN'.
      APPEND lv_segment TO ct_kept.
      RETURN.
    ENDIF.
    IF lv_name <> to_upper( iv_column_name ).
      APPEND lv_segment TO ct_kept.
    ENDIF.
  ENDMETHOD.

  METHOD replace_table_declaration.
    DATA lt_tokens TYPE zcl_sqlite_tokenizer=>ty_tokens.
    DATA ls_token TYPE zcl_sqlite_tokenizer=>ty_token.
    DATA lv_after_table TYPE abap_bool.

    lt_tokens = zcl_sqlite_tokenizer=>tokenize( iv_sql ).
    LOOP AT lt_tokens INTO ls_token.
      IF lv_after_table = abap_false.
        IF ls_token-kind = zcl_sqlite_tokenizer=>c_keyword
            AND to_upper( ls_token-value ) = 'TABLE'.
          lv_after_table = abap_true.
        ENDIF.
        CONTINUE.
      ENDIF.
      IF ls_token-kind = zcl_sqlite_tokenizer=>c_keyword
          AND ( to_upper( ls_token-value ) = 'IF'
             OR to_upper( ls_token-value ) = 'NOT'
             OR to_upper( ls_token-value ) = 'EXISTS' ).
        CONTINUE.
      ENDIF.
      IF ls_token-kind <> zcl_sqlite_tokenizer=>c_identifier
          AND ls_token-kind <> zcl_sqlite_tokenizer=>c_keyword.
        CONTINUE.
      ENDIF.

      rv_sql = substring(
        val = iv_sql
        off = 0
        len = ls_token-offset - 1 ) && iv_new_name && substring(
          val = iv_sql
          off = ls_token-offset + ls_token-length - 1 ).
      RETURN.
    ENDLOOP.
    rv_sql = iv_sql.
  ENDMETHOD.

  METHOD replace_index_table.
    DATA lt_tokens TYPE zcl_sqlite_tokenizer=>ty_tokens.
    DATA ls_token TYPE zcl_sqlite_tokenizer=>ty_token.
    DATA lv_after_on TYPE abap_bool.

    lt_tokens = zcl_sqlite_tokenizer=>tokenize( iv_sql ).
    LOOP AT lt_tokens INTO ls_token.
      IF lv_after_on = abap_false.
        IF ls_token-kind = zcl_sqlite_tokenizer=>c_keyword
            AND to_upper( ls_token-value ) = 'ON'.
          lv_after_on = abap_true.
        ENDIF.
        CONTINUE.
      ENDIF.
      IF ls_token-kind <> zcl_sqlite_tokenizer=>c_identifier
          AND ls_token-kind <> zcl_sqlite_tokenizer=>c_keyword.
        CONTINUE.
      ENDIF.

      rv_sql = substring(
        val = iv_sql
        off = 0
        len = ls_token-offset - 1 ) && iv_new_name && substring(
          val = iv_sql
          off = ls_token-offset + ls_token-length - 1 ).
      RETURN.
    ENDLOOP.
    rv_sql = iv_sql.
  ENDMETHOD.

  METHOD extract_add_column.
    DATA lt_tokens TYPE zcl_sqlite_tokenizer=>ty_tokens.
    DATA ls_token TYPE zcl_sqlite_tokenizer=>ty_token.
    DATA lv_after_add TYPE abap_bool.
    DATA lv_start TYPE i.

    lt_tokens = zcl_sqlite_tokenizer=>tokenize( iv_sql ).
    LOOP AT lt_tokens INTO ls_token.
      IF lv_after_add = abap_false.
        IF ls_token-kind = zcl_sqlite_tokenizer=>c_keyword
            AND to_upper( ls_token-value ) = 'ADD'.
          lv_after_add = abap_true.
        ENDIF.
        CONTINUE.
      ENDIF.
      IF ls_token-kind = zcl_sqlite_tokenizer=>c_keyword
          AND to_upper( ls_token-value ) = 'COLUMN'.
        CONTINUE.
      ENDIF.
      lv_start = ls_token-offset.
      EXIT.
    ENDLOOP.

    IF lv_start > 0.
      rv_sql = normalized_sql( substring(
        val = iv_sql
        off = lv_start - 1 ) ).
    ENDIF.
  ENDMETHOD.

  METHOD find_column_list_close.
    DATA lt_tokens TYPE zcl_sqlite_tokenizer=>ty_tokens.
    DATA ls_token TYPE zcl_sqlite_tokenizer=>ty_token.
    DATA lv_depth TYPE i.

    lt_tokens = zcl_sqlite_tokenizer=>tokenize( iv_sql ).
    LOOP AT lt_tokens INTO ls_token.
      CASE ls_token-kind.
        WHEN zcl_sqlite_tokenizer=>c_lparen.
          lv_depth = lv_depth + 1.
        WHEN zcl_sqlite_tokenizer=>c_rparen.
          IF lv_depth > 0.
            lv_depth = lv_depth - 1.
            IF lv_depth = 0.
              rv_offset = ls_token-offset.
              RETURN.
            ENDIF.
          ENDIF.
      ENDCASE.
    ENDLOOP.
  ENDMETHOD.

  METHOD replace_identifiers.
    DATA lt_tokens TYPE zcl_sqlite_tokenizer=>ty_tokens.
    DATA ls_token TYPE zcl_sqlite_tokenizer=>ty_token.
    DATA lv_pos TYPE i VALUE 1.
    DATA lv_length TYPE i.
    DATA lv_changed TYPE abap_bool.

    lt_tokens = zcl_sqlite_tokenizer=>tokenize( iv_sql ).
    LOOP AT lt_tokens INTO ls_token.
      IF ls_token-kind <> zcl_sqlite_tokenizer=>c_identifier
          AND ls_token-kind <> zcl_sqlite_tokenizer=>c_keyword.
        CONTINUE.
      ENDIF.
      IF to_upper( ls_token-value ) <> to_upper( iv_old ).
        CONTINUE.
      ENDIF.
      lv_length = ls_token-offset - lv_pos.
      IF lv_length > 0.
        rv_sql = rv_sql && substring(
          val = iv_sql
          off = lv_pos - 1
          len = lv_length ).
      ENDIF.
      rv_sql = rv_sql && iv_new.
      lv_pos = ls_token-offset + ls_token-length.
      lv_changed = abap_true.
    ENDLOOP.

    IF lv_changed = abap_false.
      rv_sql = iv_sql.
      RETURN.
    ENDIF.
    lv_length = strlen( iv_sql ) - lv_pos + 1.
    IF lv_length > 0.
      rv_sql = rv_sql && substring(
        val = iv_sql
        off = lv_pos - 1
        len = lv_length ).
    ENDIF.
  ENDMETHOD.

  METHOD quote_identifier.
    rv_name = |"{ replace( val  = iv_name
                           sub  = '"'
                           with = '""'
                           occ  = 0 ) }"|.
  ENDMETHOD.

  METHOD sql_references_table.
    DATA lo_statement TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_view      TYPE REF TO zcl_sqlite_ast_create_view.

    IF to_upper( iv_type ) = 'VIEW'.
      TRY.
          lo_statement = zcl_sqlite_parser=>parse_statement( iv_sql ).
          IF lo_statement IS INSTANCE OF zcl_sqlite_ast_create_view.
            lo_view ?= lo_statement.
            rv_found = statement_references_table(
              io_statement = lo_view->get_statement( )
              iv_name      = iv_table_name ).
            RETURN.
          ENDIF.
        CATCH zcx_sqlite_error.
      ENDTRY.
    ENDIF.

    rv_found = has_identifier(
      iv_sql  = iv_sql
      iv_name = iv_table_name ).
  ENDMETHOD.

  METHOD has_identifier.
    DATA lt_tokens TYPE zcl_sqlite_tokenizer=>ty_tokens.
    DATA ls_token TYPE zcl_sqlite_tokenizer=>ty_token.

    lt_tokens = zcl_sqlite_tokenizer=>tokenize( iv_sql ).
    LOOP AT lt_tokens INTO ls_token.
      IF ( ls_token-kind = zcl_sqlite_tokenizer=>c_identifier
          OR ls_token-kind = zcl_sqlite_tokenizer=>c_keyword )
          AND to_upper( ls_token-value ) = to_upper( iv_name ).
        rv_found = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD catalog_entry.
    DATA ls_entry TYPE zcl_sqlite_catalog=>ty_entry.

    LOOP AT it_entries INTO ls_entry.
      IF to_upper( ls_entry-name ) = to_upper( iv_name ).
        rs_entry = ls_entry.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD rename_sequence.
    DATA ls_table TYPE zcl_sqlite_schema=>ty_table.
    DATA ls_row TYPE ty_memory_row.
    DATA lt_rows TYPE ty_memory_rows.
    DATA lo_value TYPE REF TO zcl_sqlite_value.

    ls_table = mo_schema->table( 'sqlite_sequence' ).
    IF ls_table-name IS INITIAL.
      RETURN.
    ENDIF.
    lt_rows = read_table_rows( ls_table ).
    LOOP AT lt_rows INTO ls_row.
      READ TABLE ls_row-values INTO lo_value INDEX 1.
      IF sy-subrc = 0
          AND lo_value->is_null( ) = abap_false
          AND to_upper( lo_value->as_text( ) ) = to_upper( iv_old_name ).
        MODIFY ls_row-values FROM zcl_sqlite_value=>text( iv_new_name ) INDEX 1.
        MODIFY lt_rows FROM ls_row INDEX sy-tabix.
      ENDIF.
    ENDLOOP.
    write_table_rows(
      is_table = ls_table
      it_rows  = lt_rows ).
  ENDMETHOD.

  METHOD execute_create_index.
    DATA ls_table TYPE zcl_sqlite_schema=>ty_table.
    DATA ls_existing TYPE zcl_sqlite_schema=>ty_index.
    DATA ls_entry TYPE zcl_sqlite_catalog=>ty_entry.
    DATA ls_index TYPE zcl_sqlite_schema=>ty_index.
    DATA lo_schema TYPE REF TO zcl_sqlite_schema.
    DATA lv_table_name TYPE string.
    DATA lv_name TYPE string.
    DATA lv_root_page TYPE i.

    lv_name = io_statement->get_name( ).
    lv_table_name = io_statement->get_table_name( ).
    ls_table = mo_schema->table( lv_table_name ).
    IF ls_table-name IS INITIAL.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |no such table: { lv_table_name }|.
    ENDIF.
    ls_existing = mo_schema->index( lv_name ).
    IF ls_existing-name IS NOT INITIAL.
      IF io_statement->is_if_not_exists( ) = abap_true.
        RETURN.
      ENDIF.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |index { lv_name } already exists|.
    ENDIF.

    validate_index_statement(
      is_table     = ls_table
      io_statement = io_statement ).

    lv_root_page = mo_pager->allocate_page( ).
    mo_pager->put_page(
      iv_page = lv_root_page
      iv_data = zcl_sqlite_btree=>empty_index_leaf(
        mo_pager->page_size( ) ) ).

    ls_entry-type = 'index'.
    ls_entry-name = lv_name.
    ls_entry-tbl_name = lv_table_name.
    ls_entry-rootpage = lv_root_page.
    ls_entry-sql = normalized_sql( iv_sql ).
    ls_entry-sql_is_null = abap_false.
    zcl_sqlite_catalog=>append(
      io_pager = mo_pager
      is_entry = ls_entry ).

    lo_schema = zcl_sqlite_schema=>read( mo_pager ).
    ls_index = lo_schema->index( lv_name ).
    ls_table = lo_schema->table( lv_table_name ).
    build_index(
      is_table = ls_table
      is_index = ls_index ).

    mo_pager->bump_schema_cookie( ).
  ENDMETHOD.

  METHOD execute_drop.
    DATA lv_object_type TYPE string.

    lv_object_type = to_upper( io_statement->get_object_type( ) ).
    CASE lv_object_type.
      WHEN 'TABLE'.
        execute_drop_table( io_statement ).
      WHEN 'INDEX'.
        execute_drop_index( io_statement ).
      WHEN 'VIEW'.
        execute_drop_view( io_statement ).
      WHEN OTHERS.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = |unsupported DROP object: { io_statement->get_object_type( ) }|.
    ENDCASE.
  ENDMETHOD.

  METHOD execute_drop_table.
    DATA ls_table TYPE zcl_sqlite_schema=>ty_table.
    DATA ls_view TYPE zcl_sqlite_schema=>ty_view.
    DATA ls_index TYPE zcl_sqlite_schema=>ty_index.
    DATA lt_names TYPE zcl_sqlite_catalog=>ty_names.
    DATA lv_name TYPE string.

    lv_name = strip_schema_name( io_statement->get_name( ) ).
    IF to_upper( lv_name ) = 'SQLITE_SEQUENCE'.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = 'table sqlite_sequence may not be dropped'.
    ENDIF.
    ls_view = mo_schema->view( lv_name ).
    IF ls_view-name IS NOT INITIAL.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |use DROP VIEW to delete view { lv_name }|.
    ENDIF.
    ls_table = mo_schema->table( lv_name ).
    IF ls_table-name IS INITIAL.
      IF io_statement->is_if_exists( ) = abap_true.
        RETURN.
      ENDIF.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |no such table: { lv_name }|.
    ENDIF.
    APPEND ls_table-name TO lt_names.
    IF ls_table-autoincrement = abap_true.
      remove_sequence( ls_table-name ).
    ENDIF.
    LOOP AT ls_table-indexes INTO ls_index.
      APPEND ls_index-name TO lt_names.
      IF ls_index-rootpage > 0.
        drop_index_tree( ls_index ).
      ENDIF.
    ENDLOOP.

    drop_table_tree( ls_table ).
    zcl_sqlite_catalog=>remove(
      io_pager = mo_pager
      it_names = lt_names ).
    mo_pager->bump_schema_cookie( ).
  ENDMETHOD.

  METHOD execute_drop_index.
    DATA ls_index TYPE zcl_sqlite_schema=>ty_index.
    DATA lt_names TYPE zcl_sqlite_catalog=>ty_names.
    DATA lv_name TYPE string.

    lv_name = strip_schema_name( io_statement->get_name( ) ).
    ls_index = mo_schema->index( lv_name ).
    IF ls_index-name IS INITIAL.
      IF io_statement->is_if_exists( ) = abap_true.
        RETURN.
      ENDIF.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |no such index: { lv_name }|.
    ENDIF.

    IF ls_index-origin = 'u' OR ls_index-origin = 'pk'.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = 'index associated with UNIQUE or PRIMARY KEY constraint cannot be dropped'.
    ENDIF.

    IF ls_index-rootpage > 0.
      drop_index_tree( ls_index ).
    ENDIF.
    APPEND ls_index-name TO lt_names.
    zcl_sqlite_catalog=>remove(
      io_pager = mo_pager
      it_names = lt_names ).
    mo_pager->bump_schema_cookie( ).
  ENDMETHOD.

  METHOD execute_drop_view.
    DATA ls_table TYPE zcl_sqlite_schema=>ty_table.
    DATA ls_view TYPE zcl_sqlite_schema=>ty_view.
    DATA lt_names TYPE zcl_sqlite_catalog=>ty_names.
    DATA lv_name TYPE string.

    lv_name = strip_schema_name( io_statement->get_name( ) ).
    ls_table = mo_schema->table( lv_name ).
    IF ls_table-name IS NOT INITIAL.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |use DROP TABLE to delete table { lv_name }|.
    ENDIF.
    ls_view = mo_schema->view( lv_name ).
    IF ls_view-name IS INITIAL.
      IF io_statement->is_if_exists( ) = abap_true.
        RETURN.
      ENDIF.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |no such view: { lv_name }|.
    ENDIF.

    APPEND ls_view-name TO lt_names.
    zcl_sqlite_catalog=>remove(
      io_pager = mo_pager
      it_names = lt_names ).
    mo_pager->bump_schema_cookie( ).
  ENDMETHOD.

  METHOD drop_table_tree.
    DATA lo_writer TYPE REF TO zcl_sqlite_btree_writer.
    DATA lo_index_writer TYPE REF TO zcl_sqlite_index_writer.

    IF is_table-rootpage <= 0.
      RETURN.
    ENDIF.
    IF is_table-without_rowid = abap_true.
      lo_index_writer = NEW zcl_sqlite_index_writer(
        io_pager     = mo_pager
        iv_root_page = CONV i( is_table-rootpage ) ).
      lo_index_writer->free_tree( ).
      RETURN.
    ENDIF.
    lo_writer = NEW zcl_sqlite_btree_writer(
      io_pager     = mo_pager
      iv_root_page = CONV i( is_table-rootpage ) ).
    lo_writer->free_tree( ).
  ENDMETHOD.

  METHOD drop_index_tree.
    DATA lo_writer TYPE REF TO zcl_sqlite_index_writer.

    IF is_index-rootpage <= 0.
      RETURN.
    ENDIF.
    lo_writer = NEW zcl_sqlite_index_writer(
      io_pager     = mo_pager
      iv_root_page = CONV i( is_index-rootpage ) ).
    lo_writer->free_tree( ).
  ENDMETHOD.

  METHOD strip_schema_name.
    rv_name = iv_name.
    IF strlen( iv_name ) > 5
        AND to_upper( iv_name(5) ) = 'MAIN.'.
      rv_name = iv_name+5.
    ENDIF.
  ENDMETHOD.

  METHOD create_autoindexes.
    DATA lo_schema TYPE REF TO zcl_sqlite_schema.
    DATA lt_indexes TYPE zcl_sqlite_schema=>ty_indexes.
    DATA ls_index TYPE zcl_sqlite_schema=>ty_index.
    DATA ls_entry TYPE zcl_sqlite_catalog=>ty_entry.
    DATA lv_root_page TYPE i.

    lo_schema = zcl_sqlite_schema=>read( mo_pager ).
    lt_indexes = lo_schema->indexes_in_definition_order( iv_table_name ).
    LOOP AT lt_indexes INTO ls_index.
      IF ls_index-rootpage > 0.
        CONTINUE.
      ENDIF.

      lv_root_page = mo_pager->allocate_page( ).
      mo_pager->put_page(
        iv_page = lv_root_page
        iv_data = zcl_sqlite_btree=>empty_index_leaf(
          mo_pager->page_size( ) ) ).

      CLEAR ls_entry.
      ls_entry-type = 'index'.
      ls_entry-name = ls_index-name.
      ls_entry-tbl_name = ls_index-tbl_name.
      ls_entry-rootpage = lv_root_page.
      ls_entry-sql_is_null = abap_true.
      zcl_sqlite_catalog=>append(
        io_pager = mo_pager
        is_entry = ls_entry ).
    ENDLOOP.
  ENDMETHOD.

  METHOD build_index.
    DATA lo_cursor TYPE REF TO zcl_sqlite_cursor.
    DATA lo_index_cursor TYPE REF TO zcl_sqlite_index_cursor.
    DATA lo_writer TYPE REF TO zcl_sqlite_index_writer.
    DATA lt_values TYPE zcl_sqlite_record=>ty_values.
    DATA lt_key TYPE zcl_sqlite_record=>ty_values.
    DATA lt_collations TYPE string_table.
    DATA lv_constraint TYPE string.
    DATA lv_root_page TYPE i.

    lv_root_page = is_index-rootpage.
    lo_writer = NEW zcl_sqlite_index_writer(
      io_pager     = mo_pager
      iv_root_page = lv_root_page ).
    lo_writer->clear_tree( ).

    lt_collations = index_collations(
      is_table = is_table
      is_index = is_index ).
    lv_constraint = unique_constraint_text(
      is_table = is_table
      is_index = is_index ).

    lv_root_page = is_table-rootpage.
    IF is_table-without_rowid = abap_true.
      lo_index_cursor = NEW zcl_sqlite_index_cursor(
        io_pager     = mo_pager
        iv_root_page = lv_root_page ).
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
        lo_writer->insert_entry(
          it_values        = lt_key
          iv_unique        = is_index-is_unique
          iv_prefix_length = lines( is_index-columns )
          it_collations    = lt_collations
          iv_constraint    = lv_constraint ).
        IF lo_index_cursor->next( ) = abap_false.
          EXIT.
        ENDIF.
      ENDDO.
      RETURN.
    ENDIF.

    lo_cursor = NEW zcl_sqlite_cursor(
      io_pager     = mo_pager
      iv_root_page = lv_root_page ).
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
      lo_writer->insert_entry(
        it_values        = lt_key
        iv_unique        = is_index-is_unique
        iv_prefix_length = lines( is_index-columns )
        it_collations    = lt_collations
        iv_constraint    = lv_constraint ).
      IF lo_cursor->next( ) = abap_false.
        EXIT.
      ENDIF.
    ENDDO.
  ENDMETHOD.

  METHOD rebuild_table_indexes.
    DATA ls_index TYPE zcl_sqlite_schema=>ty_index.

    LOOP AT is_table-indexes INTO ls_index.
      IF ls_index-rootpage <= 0.
        CONTINUE.
      ENDIF.
      build_index(
        is_table = is_table
        is_index = ls_index ).
    ENDLOOP.
  ENDMETHOD.

  METHOD insert_index_entries.
    DATA ls_index TYPE zcl_sqlite_schema=>ty_index.
    DATA lo_writer TYPE REF TO zcl_sqlite_index_writer.
    DATA lt_key TYPE zcl_sqlite_record=>ty_values.
    DATA lt_collations TYPE string_table.
    DATA lv_constraint TYPE string.
    DATA lv_root_page TYPE i.

    LOOP AT is_table-indexes INTO ls_index.
      IF ls_index-rootpage <= 0.
        CONTINUE.
      ENDIF.
      lv_root_page = ls_index-rootpage.
      lo_writer = NEW zcl_sqlite_index_writer(
        io_pager     = mo_pager
        iv_root_page = lv_root_page ).
      lt_key = index_key(
        is_table  = is_table
        is_index  = ls_index
        it_values = it_values
        iv_rowid  = iv_rowid ).
      lt_collations = index_collations(
        is_table = is_table
        is_index = ls_index ).
      lv_constraint = unique_constraint_text(
        is_table = is_table
        is_index = ls_index ).
      lo_writer->insert_entry(
        it_values        = lt_key
        iv_unique        = ls_index-is_unique
        iv_prefix_length = lines( ls_index-columns )
        it_collations    = lt_collations
        iv_constraint    = lv_constraint ).
    ENDLOOP.
  ENDMETHOD.

  METHOD index_collations.
    DATA ls_index_column TYPE zcl_sqlite_schema=>ty_index_column.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lv_collation TYPE string.
    DATA lv_pk_name TYPE string.
    DATA lv_found TYPE abap_bool.

    LOOP AT is_index-columns INTO ls_index_column.
      CLEAR lv_collation.
      LOOP AT is_table-columns INTO ls_column.
        IF to_upper( ls_column-name ) = to_upper( ls_index_column-name ).
          lv_collation = ls_column-collation.
          EXIT.
        ENDIF.
      ENDLOOP.
      APPEND lv_collation TO rt_collations.
    ENDLOOP.

    IF is_table-without_rowid = abap_false.
      RETURN.
    ENDIF.

* SQLite appends PRIMARY KEY columns that are not already part of the index
* key. They participate in the physical index ordering.
    LOOP AT is_table-pk_columns INTO lv_pk_name.
      lv_found = abap_false.
      LOOP AT is_index-columns INTO ls_index_column.
        IF to_upper( ls_index_column-name ) = to_upper( lv_pk_name ).
          lv_found = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF lv_found = abap_false.
        CLEAR lv_collation.
        LOOP AT is_table-columns INTO ls_column.
          IF to_upper( ls_column-name ) = to_upper( lv_pk_name ).
            lv_collation = ls_column-collation.
            EXIT.
          ENDIF.
        ENDLOOP.
        APPEND lv_collation TO rt_collations.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD unique_constraint_text.
    DATA ls_index_column TYPE zcl_sqlite_schema=>ty_index_column.

    LOOP AT is_index-columns INTO ls_index_column.
      IF sy-tabix > 1.
        rv_text = |{ rv_text }, |.
      ENDIF.
      rv_text = |{ rv_text }{ is_table-name }.{ ls_index_column-name }|.
    ENDLOOP.
  ENDMETHOD.

  METHOD primary_key_constraint_text.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.

    LOOP AT is_table-columns INTO ls_column.
      IF ls_column-rowid_alias = abap_true.
        rv_text = |{ is_table-name }.{ ls_column-name }|.
        RETURN.
      ENDIF.
    ENDLOOP.

    rv_text = |{ is_table-name }.rowid|.
  ENDMETHOD.

  METHOD index_key.
    DATA ls_index_column TYPE zcl_sqlite_schema=>ty_index_column.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA lv_found TYPE abap_bool.
    DATA lv_name TYPE string.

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
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code    = zcx_sqlite_error=>sqlite_error
              iv_message = |no such column: { ls_index_column-name }|.
        ENDIF.
      ENDIF.

      APPEND lo_value TO rt_values.
    ENDLOOP.

    IF is_table-without_rowid = abap_true.
      LOOP AT is_table-pk_columns INTO lv_name.
        IF index_has_column(
             is_index = is_index
             iv_name  = lv_name ) = abap_false.
          lo_value = column_value(
            is_table  = is_table
            iv_name   = lv_name
            it_values = it_values ).
          APPEND lo_value TO rt_values.
        ENDIF.
      ENDLOOP.
      RETURN.
    ENDIF.

    APPEND zcl_sqlite_value=>integer( iv_rowid ) TO rt_values.
  ENDMETHOD.

  METHOD validate_index_statement.
    DATA lt_columns TYPE zcl_sqlite_ast_create_index=>ty_columns.
    DATA lo_column TYPE REF TO zcl_sqlite_ast_indexed_column.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lv_found TYPE abap_bool.
    DATA lv_name TYPE string.
    DATA lv_collation TYPE string.
    DATA lv_order TYPE string.

    IF io_statement->get_where( ) IS BOUND.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = 'partial indexes are not supported yet'.
    ENDIF.

    lt_columns = io_statement->get_columns( ).
    LOOP AT lt_columns INTO lo_column.
      lv_name = to_upper( lo_column->get_name( ) ).
      lv_collation = to_upper( lo_column->get_collation( ) ).
      lv_order = to_upper( lo_column->get_order( ) ).
      IF lv_collation IS NOT INITIAL AND lv_collation <> 'BINARY'.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = |collation { lo_column->get_collation( ) } is not supported yet|.
      ENDIF.
      IF lv_order = 'DESC'.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = 'descending indexes are not supported yet'.
      ENDIF.

      lv_found = abap_false.
      LOOP AT is_table-columns INTO ls_column.
        IF to_upper( ls_column-name ) = lv_name.
          lv_found = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF lv_found = abap_false
          AND ( is_table-without_rowid = abap_true
            OR ( lv_name <> 'ROWID'
              AND lv_name <> '_ROWID_'
              AND lv_name <> 'OID' ) ).
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = |no such column: { lo_column->get_name( ) }|.
      ENDIF.
      IF lv_found = abap_true
          AND ls_column-collation IS NOT INITIAL
          AND to_upper( ls_column-collation ) <> 'BINARY'.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = |collation { ls_column-collation } is not supported yet|.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD execute_insert.
    DATA ls_table TYPE zcl_sqlite_schema=>ty_table.
    DATA lt_columns TYPE ty_insert_columns.
    DATA ls_insert_column TYPE ty_insert_column.
    DATA lt_input_rows TYPE ty_rows.
    DATA ls_input TYPE ty_row.
    DATA lo_values TYPE REF TO zcl_sqlite_ast_values.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA lo_expression TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_row TYPE REF TO zcl_sqlite_ast_values_row.
    DATA lo_select TYPE REF TO zcl_sqlite_ast_node.
    DATA lt_expressions TYPE zcl_sqlite_ast_node=>ty_nodes.
    DATA rs_select TYPE ty_result.
    DATA lv_source_count TYPE i.
    DATA lv_max_rowid TYPE int8.
    DATA lv_have_max TYPE abap_bool.
    DATA ls_result TYPE ty_insert_result.
    DATA lv_changes TYPE i.
    DATA lv_last_rowid TYPE int8.
    DATA lv_conflict_mode TYPE abap_bool.
    DATA lt_upserts TYPE zcl_sqlite_ast_insert=>ty_upserts.
    DATA lt_returning TYPE zcl_sqlite_ast_result_column=>ty_list.
    DATA lt_returning_columns TYPE zcl_sqlite_project=>ty_columns.
    DATA lt_rows TYPE ty_memory_rows.
    DATA ls_memory_row TYPE ty_memory_row.
    DATA lt_values TYPE zcl_sqlite_record=>ty_values.
    DATA lt_conflicts TYPE ty_conflicts.
    DATA ls_conflict TYPE ty_conflict.
    DATA lv_index TYPE i.
    DATA lo_upsert TYPE REF TO zcl_sqlite_ast_upsert.
    DATA lo_context TYPE REF TO zcl_sqlite_row.
    DATA ls_existing TYPE ty_memory_row.
    DATA ls_pending TYPE ty_update_row.
    DATA lt_new_values TYPE zcl_sqlite_record=>ty_values.
    DATA lt_upsert_conflicts TYPE ty_conflicts.
    DATA lv_action TYPE string.
    DATA lv_seq TYPE int8.
    DATA lv_have_seq TYPE abap_bool.
    DATA lv_seq_dirty TYPE abap_bool.

    clear_foreign_key_checks( ).
    ls_table = mo_schema->table( io_statement->get_table( ) ).
    IF ls_table-name IS INITIAL.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |no such table: { io_statement->get_table( ) }|.
    ENDIF.
    lt_columns = build_insert_columns(
      io_statement     = io_statement
      it_table_columns = ls_table-columns ).

    IF io_statement->is_default_values( ) = abap_true.
      IF lines( io_statement->get_columns( ) ) > 0.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = 'DEFAULT VALUES cannot be used with a column list'.
      ENDIF.
      LOOP AT lt_columns INTO ls_insert_column.
        CLEAR ls_insert_column-source_index.
        MODIFY lt_columns FROM ls_insert_column INDEX sy-tabix.
      ENDLOOP.
      lv_source_count = 0.
      APPEND ls_input TO lt_input_rows.
    ELSE.
      lv_source_count = lines( io_statement->get_columns( ) ).
      IF lv_source_count = 0.
        lv_source_count = lines( ls_table-columns ).
      ENDIF.

      lo_values = io_statement->get_values( ).
      IF lo_values IS BOUND.
        LOOP AT lo_values->get_rows( ) INTO lo_row.
          CLEAR ls_input.
          lt_expressions = lo_row->get_values( ).
          IF lines( lt_expressions ) <> lv_source_count.
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING
                iv_code    = zcx_sqlite_error=>sqlite_error
                iv_message = |table { ls_table-name } has { lv_source_count } columns| &&
                             | but { lines( lt_expressions ) } values were supplied|.
          ENDIF.
          LOOP AT lt_expressions INTO lo_expression.
            lo_value = zcl_sqlite_expr_eval=>evaluate( lo_expression ).
            APPEND lo_value TO ls_input.
          ENDLOOP.
          APPEND ls_input TO lt_input_rows.
        ENDLOOP.
      ELSE.
        lo_select = io_statement->get_select( ).
        IF is_query_statement( lo_select ) = abap_false.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code    = zcx_sqlite_error=>sqlite_error
              iv_message = 'unsupported INSERT source'.
        ENDIF.
        rs_select = query_any( lo_select ).
        IF lines( rs_select-columns ) <> lv_source_count.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code    = zcx_sqlite_error=>sqlite_error
              iv_message = |table { ls_table-name } has { lv_source_count } columns| &&
                           | but { lines( rs_select-columns ) } values were supplied|.
        ENDIF.
        lt_input_rows = rs_select-rows.
      ENDIF.
    ENDIF.

    lt_upserts = io_statement->get_upserts( ).
    lt_returning = io_statement->get_returning( ).
    IF lines( lt_returning ) > 0.
      prepare_returning(
        EXPORTING
          is_table     = ls_table
          it_returning = lt_returning
        IMPORTING
          et_columns   = lt_returning_columns
          es_result    = es_result ).
    ENDIF.

    lv_conflict_mode = xsdbool( io_statement->get_conflict( ) IS NOT INITIAL
                              OR lines( lt_upserts ) > 0
                              OR ls_table-without_rowid = abap_true ).

    IF lv_conflict_mode = abap_true.
      execute_insert_conflict(
        EXPORTING
          io_statement         = io_statement
          is_table             = ls_table
          it_columns           = lt_columns
          it_input_rows        = lt_input_rows
          it_upserts           = lt_upserts
          it_returning_columns = lt_returning_columns
        IMPORTING
          ev_changes           = lv_changes
          ev_last_rowid        = lv_last_rowid
          es_result            = es_result ).
      ev_changes = lv_changes.
      ev_last_rowid = lv_last_rowid.
      IF ls_table-without_rowid = abap_true.
        ev_last_rowid = 0.
      ENDIF.
      RETURN.
    ENDIF.

    max_rowid(
      EXPORTING
        is_table     = ls_table
      IMPORTING
        ev_max_rowid = lv_max_rowid
        ev_have_max  = lv_have_max ).

    IF ls_table-autoincrement = abap_true.
      read_sequence(
        EXPORTING
          iv_table = ls_table-name
        IMPORTING
          ev_seq   = lv_seq
          ev_found = lv_have_seq ).
    ENDIF.

    LOOP AT lt_input_rows INTO ls_input.
      insert_one(
        EXPORTING
          is_table     = ls_table
          it_columns   = lt_columns
          it_input     = ls_input
          iv_max_rowid = lv_max_rowid
          iv_have_max  = lv_have_max
          iv_seq       = lv_seq
          iv_have_seq  = lv_have_seq
        IMPORTING
          et_values    = lt_values
          es_result    = ls_result ).
      lv_max_rowid = ls_result-max_rowid.
      lv_have_max = ls_result-have_max.
      lv_last_rowid = ls_result-rowid.
      lv_changes = lv_changes + 1.
      queue_foreign_key_check(
        is_table  = ls_table
        it_values = lt_values ).
      IF ls_table-autoincrement = abap_true
          AND ( lv_have_seq = abap_false OR ls_result-rowid > lv_seq ).
        lv_seq = ls_result-rowid.
        lv_have_seq = abap_true.
        lv_seq_dirty = abap_true.
      ENDIF.
      add_returning_if_requested(
        EXPORTING
          is_table   = ls_table
          it_values  = lt_values
          iv_rowid   = ls_result-rowid
          it_columns = lt_returning_columns
        CHANGING
          cs_result  = es_result ).
    ENDLOOP.

    IF lv_seq_dirty = abap_true.
      write_sequence(
        iv_table = ls_table-name
        iv_seq   = lv_seq ).
    ENDIF.

    check_pending_foreign_keys( ).

    ev_changes = lv_changes.
    ev_last_rowid = lv_last_rowid.
  ENDMETHOD.

  METHOD execute_insert_conflict.
    DATA lt_rows TYPE ty_memory_rows.
    DATA ls_memory_row TYPE ty_memory_row.
    DATA lt_values TYPE zcl_sqlite_record=>ty_values.
    DATA ls_result TYPE ty_insert_result.
    DATA lt_conflicts TYPE ty_conflicts.
    DATA ls_conflict TYPE ty_conflict.
    DATA lo_upsert TYPE REF TO zcl_sqlite_ast_upsert.
    DATA lv_max_rowid TYPE int8.
    DATA lv_have_max TYPE abap_bool.
    DATA lv_changes TYPE i.
    DATA lv_last_rowid TYPE int8.
    DATA lv_action TYPE string.
    DATA ls_input TYPE ty_row.
    DATA lv_seq TYPE int8.
    DATA lv_have_seq TYPE abap_bool.
    DATA lv_seq_dirty TYPE abap_bool.
    DATA lv_new_seq TYPE int8.

    clear_foreign_key_checks( ).
    ev_changes = 0.
    ev_last_rowid = 0.

    lt_rows = read_table_rows( is_table ).
    max_memory_rowid(
      EXPORTING it_rows      = lt_rows
      IMPORTING ev_max_rowid = lv_max_rowid
                ev_have_max  = lv_have_max ).

    IF is_table-autoincrement = abap_true.
      read_sequence(
        EXPORTING
          iv_table = is_table-name
        IMPORTING
          ev_seq   = lv_seq
          ev_found = lv_have_seq ).
    ENDIF.

    LOOP AT it_input_rows INTO ls_input.
      build_insert_row(
        EXPORTING
          is_table     = is_table
          it_columns   = it_columns
          it_input     = ls_input
          iv_max_rowid = lv_max_rowid
          iv_have_max  = lv_have_max
          iv_seq       = lv_seq
          iv_have_seq  = lv_have_seq
        IMPORTING
          et_values    = lt_values
          es_result    = ls_result ).

      lv_new_seq = lv_seq.
      IF lv_have_seq = abap_false OR ls_result-rowid > lv_seq.
        lv_new_seq = ls_result-rowid.
      ENDIF.

      lt_conflicts = find_conflicts(
        is_table  = is_table
        it_values = lt_values
        iv_rowid  = ls_result-rowid
        it_rows   = lt_rows ).

      lo_upsert = matching_upsert(
        it_upserts   = it_upserts
        it_conflicts = lt_conflicts
        is_table     = is_table
        it_rows      = lt_rows ).

      IF lo_upsert IS BOUND.
        apply_upsert(
          EXPORTING
            is_table             = is_table
            io_upsert            = lo_upsert
            it_conflicts         = lt_conflicts
            it_candidate_values  = lt_values
            iv_candidate_rowid   = ls_result-rowid
            it_returning_columns = it_returning_columns
          CHANGING
            ct_rows              = lt_rows
            cv_changes           = lv_changes
            cv_last_rowid        = lv_last_rowid
            cs_result            = es_result ).
        set_sequence(
          EXPORTING
            is_table     = is_table
            iv_new_seq   = lv_new_seq
          CHANGING
            cv_seq       = lv_seq
            cv_have_seq  = lv_have_seq
            cv_seq_dirty = lv_seq_dirty ).
        CONTINUE.
      ENDIF.

      IF lines( lt_conflicts ) = 0.
        ls_memory_row-rowid = ls_result-rowid.
        ls_memory_row-values = lt_values.
        APPEND ls_memory_row TO lt_rows.
        lv_max_rowid = ls_result-max_rowid.
        lv_have_max = ls_result-have_max.
        lv_changes = lv_changes + 1.
        lv_last_rowid = ls_result-rowid.
        queue_foreign_key_check(
          is_table  = is_table
          it_values = lt_values ).
        set_sequence(
          EXPORTING
            is_table     = is_table
            iv_new_seq   = lv_new_seq
          CHANGING
            cv_seq       = lv_seq
            cv_have_seq  = lv_have_seq
            cv_seq_dirty = lv_seq_dirty ).
        add_returning_if_requested(
          EXPORTING
            is_table   = is_table
            it_values  = lt_values
            iv_rowid   = ls_result-rowid
            it_columns = it_returning_columns
          CHANGING
            cs_result  = es_result ).
        CONTINUE.
      ENDIF.

      lv_action = io_statement->get_conflict( ).
      IF lv_action = 'OR IGNORE'.
        set_sequence(
          EXPORTING
            is_table     = is_table
            iv_new_seq   = lv_new_seq
          CHANGING
            cv_seq       = lv_seq
            cv_have_seq  = lv_have_seq
            cv_seq_dirty = lv_seq_dirty ).
        CONTINUE.
      ENDIF.
      IF lv_action = 'OR REPLACE'.
        remove_conflict_rows(
          EXPORTING it_conflicts = lt_conflicts
          CHANGING  ct_rows      = lt_rows ).
        ls_memory_row-rowid = ls_result-rowid.
        ls_memory_row-values = lt_values.
        APPEND ls_memory_row TO lt_rows.
        lv_max_rowid = ls_result-max_rowid.
        lv_have_max = ls_result-have_max.
        lv_changes = lv_changes + 1.
        lv_last_rowid = ls_result-rowid.
        queue_foreign_key_check(
          is_table  = is_table
          it_values = lt_values ).
        set_sequence(
          EXPORTING
            is_table     = is_table
            iv_new_seq   = lv_new_seq
          CHANGING
            cv_seq       = lv_seq
            cv_have_seq  = lv_have_seq
            cv_seq_dirty = lv_seq_dirty ).
        add_returning_if_requested(
          EXPORTING
            is_table   = is_table
            it_values  = lt_values
            iv_rowid   = ls_result-rowid
            it_columns = it_returning_columns
          CHANGING
            cs_result  = es_result ).
        CONTINUE.
      ENDIF.

      READ TABLE lt_conflicts INTO ls_conflict INDEX 1.
      CASE lv_action.
        WHEN 'OR FAIL'.
          write_table_rows(
            is_table = is_table
            it_rows  = lt_rows ).
          IF lv_seq_dirty = abap_true.
            write_sequence(
              iv_table = is_table-name
              iv_seq   = lv_seq ).
          ENDIF.
          IF mv_in_transaction = abap_true.
            mo_pager->commit_statement( ).
          ELSE.
            mo_pager->commit( ).
          ENDIF.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code              = zcx_sqlite_error=>sqlite_constraint
              iv_message           = ls_conflict-constraint_text
              iv_suppress_rollback = abap_true.
        WHEN 'OR ROLLBACK'.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code           = zcx_sqlite_error=>sqlite_constraint
              iv_message        = ls_conflict-constraint_text
              iv_force_rollback = abap_true.
        WHEN OTHERS.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code    = zcx_sqlite_error=>sqlite_constraint
              iv_message = ls_conflict-constraint_text.
      ENDCASE.
    ENDLOOP.

    write_table_rows(
      is_table = is_table
      it_rows  = lt_rows ).

    IF lv_seq_dirty = abap_true.
      write_sequence(
        iv_table = is_table-name
        iv_seq   = lv_seq ).
    ENDIF.

    check_pending_foreign_keys( ).

    ev_changes = lv_changes.
    ev_last_rowid = lv_last_rowid.
  ENDMETHOD.

  METHOD apply_upsert.
    DATA lv_action TYPE string.
    DATA ls_conflict TYPE ty_conflict.
    DATA lv_index TYPE i.
    DATA ls_existing TYPE ty_memory_row.
    DATA lo_context TYPE REF TO zcl_sqlite_row.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA ls_pending TYPE ty_update_row.
    DATA lt_new_values TYPE zcl_sqlite_record=>ty_values.
    DATA lt_new_conflicts TYPE ty_conflicts.
    DATA ls_memory_row TYPE ty_memory_row.

    lv_action = io_upsert->get_action( ).
    IF lv_action = 'NOTHING'.
      RETURN.
    ENDIF.

    READ TABLE it_conflicts INTO ls_conflict INDEX 1.
    lv_index = find_memory_row(
      it_rows  = ct_rows
      iv_rowid = ls_conflict-rowid ).
    IF lv_index = 0.
      RETURN.
    ENDIF.
    ls_existing = ct_rows[ lv_index ].

    lo_context = upsert_context(
      is_table      = is_table
      it_old_values = ls_existing-values
      iv_rowid      = ls_existing-rowid
      it_excluded   = it_candidate_values ).
    IF io_upsert->get_where( ) IS BOUND.
      lo_value = zcl_sqlite_expr_eval=>evaluate(
        io_expression = io_upsert->get_where( )
        io_context    = lo_context ).
      IF zcl_sqlite_expr_eval=>is_true( lo_value ) = abap_false.
        RETURN.
      ENDIF.
    ENDIF.

    ls_pending = update_row(
      is_table       = is_table
      it_assignments = io_upsert->get_assignments( )
      io_context     = lo_context
      it_old_values  = ls_existing-values
      iv_rowid       = ls_existing-rowid ).
    lt_new_values = zcl_sqlite_record=>decode( ls_pending-payload ).

    DELETE ct_rows INDEX lv_index.
    lt_new_conflicts = find_conflicts(
      is_table  = is_table
      it_values = lt_new_values
      iv_rowid  = ls_pending-new_rowid
      it_rows   = ct_rows ).
    IF lines( lt_new_conflicts ) > 0.
      READ TABLE lt_new_conflicts INTO ls_conflict INDEX 1.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_constraint
          iv_message = ls_conflict-constraint_text.
    ENDIF.

    ls_memory_row-rowid = ls_pending-new_rowid.
    ls_memory_row-values = lt_new_values.
    APPEND ls_memory_row TO ct_rows.
    IF has_foreign_key_assignment(
         is_table       = is_table
         it_assignments = io_upsert->get_assignments( ) ) = abap_true.
      queue_foreign_key_check(
        is_table  = is_table
        it_values = lt_new_values ).
    ENDIF.
    cv_changes = cv_changes + 1.
    cv_last_rowid = ls_pending-new_rowid.
    IF lines( it_returning_columns ) > 0.
      add_returning_row(
        EXPORTING
          is_table   = is_table
          it_values  = lt_new_values
          iv_rowid   = ls_pending-new_rowid
          it_columns = it_returning_columns
        CHANGING
          cs_result  = cs_result ).
    ENDIF.
  ENDMETHOD.

  METHOD execute_delete.
    DATA ls_table TYPE zcl_sqlite_schema=>ty_table.
    DATA lt_columns TYPE zcl_sqlite_ast_select=>ty_columns.
    DATA lt_from TYPE zcl_sqlite_ast_select=>ty_from.
    DATA lo_result_column TYPE REF TO zcl_sqlite_ast_result_column.
    DATA lo_expression TYPE REF TO zcl_sqlite_ast_name.
    DATA lo_table_ref TYPE REF TO zcl_sqlite_ast_table_ref.
    DATA lo_select TYPE REF TO zcl_sqlite_ast_select.
    DATA rs_result TYPE ty_result.
    DATA ls_row TYPE ty_row.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA lo_writer TYPE REF TO zcl_sqlite_btree_writer.
    DATA lo_cursor TYPE REF TO zcl_sqlite_cursor.
    DATA lv_root_page TYPE i.
    DATA lv_rowid TYPE int8.
    DATA lv_changes TYPE i.
    DATA lt_returning TYPE zcl_sqlite_ast_result_column=>ty_list.
    DATA lt_returning_columns TYPE zcl_sqlite_project=>ty_columns.
    DATA lt_values TYPE zcl_sqlite_record=>ty_values.
    DATA lv_found TYPE abap_bool.
    DATA lt_deleted TYPE ty_memory_rows.
    DATA ls_deleted TYPE ty_memory_row.

    clear_foreign_key_checks( ).
    ls_table = mo_schema->table( io_statement->get_table( ) ).
    IF ls_table-name IS INITIAL.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |no such table: { io_statement->get_table( ) }|.
    ENDIF.
    IF ls_table-without_rowid = abap_true.
      execute_delete_without_rowid(
        EXPORTING
          io_statement = io_statement
          is_table     = ls_table
        IMPORTING
          ev_changes   = ev_changes
          es_result    = es_result ).
      RETURN.
    ENDIF.

    lo_expression = NEW zcl_sqlite_ast_name(
      iv_kind = zcl_sqlite_ast_name=>c_column
      iv_text = rowid_select_name( ls_table ) ).
    lo_result_column = NEW zcl_sqlite_ast_result_column(
      lo_expression ).
    APPEND lo_result_column TO lt_columns.

    lo_table_ref = NEW zcl_sqlite_ast_table_ref(
      iv_name  = io_statement->get_table( )
      iv_alias = io_statement->get_alias( ) ).
    APPEND lo_table_ref TO lt_from.

    lo_select = NEW zcl_sqlite_ast_select(
      it_columns = lt_columns
      it_from    = lt_from
      io_where   = io_statement->get_where( ) ).

    rs_result = query_select( lo_select ).

    lt_returning = io_statement->get_returning( ).
    IF lines( lt_returning ) > 0.
      prepare_returning(
        EXPORTING
          is_table     = ls_table
          it_returning = lt_returning
        IMPORTING
          et_columns   = lt_returning_columns
          es_result    = es_result ).
    ENDIF.

    lv_root_page = ls_table-rootpage.
    lo_writer = NEW zcl_sqlite_btree_writer(
      io_pager     = mo_pager
      iv_root_page = lv_root_page ).
    lo_cursor = NEW zcl_sqlite_cursor(
      io_pager     = mo_pager
      iv_root_page = lv_root_page ).

    LOOP AT rs_result-rows INTO ls_row.
      READ TABLE ls_row INTO lo_value INDEX 1.
      lv_rowid = lo_value->as_integer( ).
      lv_found = lo_cursor->seek( lv_rowid ).
      IF lv_found = abap_true.
        lt_values = lo_cursor->values( ).
        ls_deleted-rowid = lv_rowid.
        ls_deleted-values = lt_values.
        APPEND ls_deleted TO lt_deleted.
        IF lines( lt_returning ) > 0.
          add_returning_row(
            EXPORTING
              is_table   = ls_table
              it_values  = lt_values
              iv_rowid   = lv_rowid
              it_columns = lt_returning_columns
            CHANGING
              cs_result  = es_result ).
        ENDIF.
      ENDIF.
      lo_writer->delete_row( lv_rowid ).
      lv_changes = lv_changes + 1.
    ENDLOOP.

    rebuild_table_indexes( ls_table ).

    apply_delete_foreign_keys(
      is_table = ls_table
      it_rows  = lt_deleted ).

    check_pending_foreign_keys( ).

    ev_changes = lv_changes.
  ENDMETHOD.

  METHOD execute_delete_without_rowid.
    DATA lt_rows TYPE ty_memory_rows.
    DATA lt_kept TYPE ty_memory_rows.
    DATA ls_row TYPE ty_memory_row.
    DATA lo_context TYPE REF TO zcl_sqlite_row.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA lo_where TYPE REF TO zcl_sqlite_ast_node.
    DATA lv_matches TYPE abap_bool.
    DATA lv_table_name TYPE string.
    DATA lt_returning TYPE zcl_sqlite_ast_result_column=>ty_list.
    DATA lt_returning_columns TYPE zcl_sqlite_project=>ty_columns.
    DATA lt_deleted TYPE ty_memory_rows.

    clear_foreign_key_checks( ).
    ev_changes = 0.
    lo_where = io_statement->get_where( ).
    lv_table_name = io_statement->get_alias( ).
    IF lv_table_name IS INITIAL.
      lv_table_name = is_table-name.
    ENDIF.

    lt_returning = io_statement->get_returning( ).
    IF lines( lt_returning ) > 0.
      prepare_returning(
        EXPORTING
          is_table     = is_table
          it_returning = lt_returning
        IMPORTING
          et_columns   = lt_returning_columns
          es_result    = es_result ).
    ENDIF.

    lt_rows = read_table_rows( is_table ).
    LOOP AT lt_rows INTO ls_row.
      lo_context = row_context(
        is_table      = is_table
        iv_table_name = lv_table_name
        it_values     = ls_row-values
        iv_rowid      = ls_row-rowid ).

      lv_matches = abap_true.
      IF lo_where IS BOUND.
        lo_value = zcl_sqlite_expr_eval=>evaluate(
          io_expression = lo_where
          io_context    = lo_context ).
        lv_matches = zcl_sqlite_expr_eval=>is_true( lo_value ).
      ENDIF.

      IF lv_matches = abap_true.
        ev_changes = ev_changes + 1.
        APPEND ls_row TO lt_deleted.
        IF lines( lt_returning ) > 0.
          add_returning_row(
            EXPORTING
              is_table   = is_table
              it_values  = ls_row-values
              iv_rowid   = ls_row-rowid
              it_columns = lt_returning_columns
            CHANGING
              cs_result  = es_result ).
        ENDIF.
      ELSE.
        APPEND ls_row TO lt_kept.
      ENDIF.
    ENDLOOP.

    write_table_rows(
      is_table = is_table
      it_rows  = lt_kept ).

    apply_delete_foreign_keys(
      is_table = is_table
      it_rows  = lt_deleted ).

    check_pending_foreign_keys( ).
  ENDMETHOD.

  METHOD execute_update.
    DATA ls_table TYPE zcl_sqlite_schema=>ty_table.
    DATA lt_assignments TYPE zcl_sqlite_ast_update=>ty_assignments.
    DATA lo_assignment TYPE REF TO zcl_sqlite_ast_assignment.
    DATA ls_target TYPE ty_update_target.
    DATA lo_where TYPE REF TO zcl_sqlite_ast_node.
    DATA lt_old_values TYPE zcl_sqlite_record=>ty_values.
    DATA lo_context TYPE REF TO zcl_sqlite_row.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA lo_cursor TYPE REF TO zcl_sqlite_cursor.
    DATA lo_writer TYPE REF TO zcl_sqlite_btree_writer.
    DATA lt_pending TYPE ty_update_rows.
    DATA ls_pending TYPE ty_update_row.
    DATA lv_rowid TYPE int8.
    DATA lv_table_name TYPE string.
    DATA lv_matches_where TYPE abap_bool.
    DATA lv_root_page TYPE i.
    DATA lv_constraint TYPE string.
    DATA lo_error TYPE REF TO zcx_sqlite_error.
    DATA lt_returning TYPE zcl_sqlite_ast_result_column=>ty_list.
    DATA lt_returning_columns TYPE zcl_sqlite_project=>ty_columns.
    DATA lt_new_values TYPE zcl_sqlite_record=>ty_values.
    DATA lt_old_rows TYPE ty_memory_rows.
    DATA lt_new_rows TYPE ty_memory_rows.
    DATA ls_memory_row TYPE ty_memory_row.

    clear_foreign_key_checks( ).
    ls_table = mo_schema->table( io_statement->get_table( ) ).
    IF ls_table-name IS INITIAL.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |no such table: { io_statement->get_table( ) }|.
    ENDIF.
    IF lines( io_statement->get_from( ) ) > 0.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = 'UPDATE ... FROM is not supported yet'.
    ENDIF.

    lt_assignments = io_statement->get_assignments( ).
    LOOP AT lt_assignments INTO lo_assignment.
      ls_target = resolve_update_target(
        is_table = ls_table
        iv_name  = lo_assignment->get_column( ) ).
    ENDLOOP.

    IF ls_table-without_rowid = abap_true.
      execute_update_conflict(
        EXPORTING
          io_statement = io_statement
          is_table     = ls_table
        IMPORTING
          ev_changes   = ev_changes
          es_result    = es_result ).
      RETURN.
    ENDIF.

    lt_returning = io_statement->get_returning( ).
    IF io_statement->get_conflict( ) IS NOT INITIAL.
      execute_update_conflict(
        EXPORTING
          io_statement = io_statement
          is_table     = ls_table
        IMPORTING
          ev_changes   = ev_changes
          es_result    = es_result ).
      RETURN.
    ENDIF.

    IF lines( lt_returning ) > 0.
      prepare_returning(
        EXPORTING
          is_table     = ls_table
          it_returning = lt_returning
        IMPORTING
          et_columns   = lt_returning_columns
          es_result    = es_result ).
    ENDIF.

    lo_where = io_statement->get_where( ).
    lv_table_name = io_statement->get_alias( ).
    IF lv_table_name IS INITIAL.
      lv_table_name = ls_table-name.
    ENDIF.

    lv_root_page = ls_table-rootpage.
    lo_cursor = NEW zcl_sqlite_cursor(
      io_pager     = mo_pager
      iv_root_page = lv_root_page ).
    IF lo_cursor->first( ) = abap_false.
      RETURN.
    ENDIF.

    DO.
      lv_rowid = lo_cursor->rowid( ).
      lt_old_values = lo_cursor->values( ).
      lo_context = update_context(
        is_table      = ls_table
        iv_table_name = lv_table_name
        iv_rowid      = lv_rowid
        it_values     = lt_old_values ).

      lv_matches_where = abap_true.
      IF lo_where IS BOUND.
        lo_value = zcl_sqlite_expr_eval=>evaluate(
          io_expression = lo_where
          io_context    = lo_context ).
        lv_matches_where = zcl_sqlite_expr_eval=>is_true( lo_value ).
      ENDIF.

      IF lv_matches_where = abap_true.
        ls_memory_row-rowid = lv_rowid.
        ls_memory_row-values = lt_old_values.
        APPEND ls_memory_row TO lt_old_rows.
        APPEND update_row(
          is_table       = ls_table
          it_assignments = lt_assignments
          io_context     = lo_context
          it_old_values  = lt_old_values
          iv_rowid       = lv_rowid ) TO lt_pending.
      ENDIF.

      IF lo_cursor->next( ) = abap_false.
        EXIT.
      ENDIF.
    ENDDO.

    lo_writer = NEW zcl_sqlite_btree_writer(
      io_pager     = mo_pager
      iv_root_page = lv_root_page ).
    lv_constraint = primary_key_constraint_text( ls_table ).
    LOOP AT lt_pending INTO ls_pending.
      lo_writer->delete_row( ls_pending-old_rowid ).
      TRY.
          lo_writer->insert_row(
            iv_rowid   = ls_pending-new_rowid
            iv_payload = ls_pending-payload ).
        CATCH zcx_sqlite_error INTO lo_error.
          IF lo_error->code = zcx_sqlite_error=>sqlite_constraint
              AND lo_error->message = 'table rowid already exists'.
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING
                iv_code    = zcx_sqlite_error=>sqlite_constraint
                iv_message = |UNIQUE constraint failed: { lv_constraint }|.
          ENDIF.
          RAISE EXCEPTION lo_error.
      ENDTRY.
      lt_new_values = zcl_sqlite_record=>decode( ls_pending-payload ).
      ls_memory_row-rowid = ls_pending-new_rowid.
      ls_memory_row-values = lt_new_values.
      APPEND ls_memory_row TO lt_new_rows.
      IF has_foreign_key_assignment(
           is_table       = ls_table
           it_assignments = lt_assignments ) = abap_true.
        queue_foreign_key_check(
          is_table  = ls_table
          it_values = lt_new_values ).
      ENDIF.
      IF lines( lt_returning ) > 0.
        add_returning_row(
          EXPORTING
            is_table   = ls_table
            it_values  = lt_new_values
            iv_rowid   = ls_pending-new_rowid
            it_columns = lt_returning_columns
          CHANGING
            cs_result  = es_result ).
      ENDIF.
    ENDLOOP.

    apply_update_foreign_keys(
      is_table    = ls_table
      it_old_rows = lt_old_rows
      it_new_rows = lt_new_rows ).

    check_pending_foreign_keys( ).

    rebuild_table_indexes( ls_table ).

    ev_changes = lines( lt_pending ).
  ENDMETHOD.

  METHOD execute_update_conflict.
    DATA lt_assignments TYPE zcl_sqlite_ast_update=>ty_assignments.
    DATA lt_rows TYPE ty_memory_rows.
    DATA lt_original TYPE ty_memory_rows.
    DATA ls_original TYPE ty_memory_row.
    DATA ls_candidate TYPE ty_memory_row.
    DATA lt_new_values TYPE zcl_sqlite_record=>ty_values.
    DATA lt_conflicts TYPE ty_conflicts.
    DATA ls_conflict TYPE ty_conflict.
    DATA lo_context TYPE REF TO zcl_sqlite_row.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA lo_where TYPE REF TO zcl_sqlite_ast_node.
    DATA ls_pending TYPE ty_update_row.
    DATA lv_index TYPE i.
    DATA lv_matches TYPE abap_bool.
    DATA lv_action TYPE string.
    DATA lt_returning TYPE zcl_sqlite_ast_result_column=>ty_list.
    DATA lt_returning_columns TYPE zcl_sqlite_project=>ty_columns.
    DATA lv_table_name TYPE string.
    DATA lt_old_rows TYPE ty_memory_rows.
    DATA lt_new_rows TYPE ty_memory_rows.

    clear_foreign_key_checks( ).
    ev_changes = 0.
    lt_assignments = io_statement->get_assignments( ).
    lo_where = io_statement->get_where( ).
    lv_table_name = io_statement->get_alias( ).
    IF lv_table_name IS INITIAL.
      lv_table_name = is_table-name.
    ENDIF.
    lt_returning = io_statement->get_returning( ).
    IF lines( lt_returning ) > 0.
      prepare_returning(
        EXPORTING
          is_table     = is_table
          it_returning = lt_returning
        IMPORTING
          et_columns   = lt_returning_columns
          es_result    = es_result ).
    ENDIF.

    lt_rows = read_table_rows( is_table ).
    lt_original = lt_rows.

    LOOP AT lt_original INTO ls_original.
      lv_index = find_memory_row(
        it_rows  = lt_rows
        iv_rowid = ls_original-rowid ).
      IF lv_index = 0.
        CONTINUE.
      ENDIF.

      lo_context = update_context(
        is_table      = is_table
        iv_table_name = lv_table_name
        iv_rowid      = ls_original-rowid
        it_values     = ls_original-values ).
      lv_matches = abap_true.
      IF lo_where IS BOUND.
        lo_value = zcl_sqlite_expr_eval=>evaluate(
          io_expression = lo_where
          io_context    = lo_context ).
        lv_matches = zcl_sqlite_expr_eval=>is_true( lo_value ).
      ENDIF.
      IF lv_matches = abap_false.
        CONTINUE.
      ENDIF.

      ls_pending = update_row(
        is_table       = is_table
        it_assignments = lt_assignments
        io_context     = lo_context
        it_old_values  = ls_original-values
        iv_rowid       = ls_original-rowid ).
      lt_new_values = zcl_sqlite_record=>decode( ls_pending-payload ).

      lt_conflicts = find_conflicts(
        is_table        = is_table
        it_values       = lt_new_values
        iv_rowid        = ls_pending-new_rowid
        it_rows         = lt_rows
        iv_ignore_rowid = ls_original-rowid ).

      IF lines( lt_conflicts ) > 0.
        lv_action = io_statement->get_conflict( ).
        IF lv_action = 'OR IGNORE'.
          CONTINUE.
        ENDIF.
        IF lv_action = 'OR REPLACE'.
          remove_conflict_rows(
            EXPORTING it_conflicts = lt_conflicts
            CHANGING  ct_rows      = lt_rows ).
        ELSE.
          READ TABLE lt_conflicts INTO ls_conflict INDEX 1.
          CASE lv_action.
            WHEN 'OR FAIL'.
              write_table_rows(
                is_table = is_table
                it_rows  = lt_rows ).
              IF mv_in_transaction = abap_true.
                mo_pager->commit_statement( ).
              ELSE.
                mo_pager->commit( ).
              ENDIF.
              RAISE EXCEPTION TYPE zcx_sqlite_error
                EXPORTING
                  iv_code              = zcx_sqlite_error=>sqlite_constraint
                  iv_message           = ls_conflict-constraint_text
                  iv_suppress_rollback = abap_true.
            WHEN 'OR ROLLBACK'.
              RAISE EXCEPTION TYPE zcx_sqlite_error
                EXPORTING
                  iv_code           = zcx_sqlite_error=>sqlite_constraint
                  iv_message        = ls_conflict-constraint_text
                  iv_force_rollback = abap_true.
            WHEN OTHERS.
              RAISE EXCEPTION TYPE zcx_sqlite_error
                EXPORTING
                  iv_code    = zcx_sqlite_error=>sqlite_constraint
                  iv_message = ls_conflict-constraint_text.
          ENDCASE.
        ENDIF.
      ENDIF.

      DELETE lt_rows WHERE rowid = ls_original-rowid.
      ls_candidate-rowid = ls_pending-new_rowid.
      ls_candidate-values = lt_new_values.
      APPEND ls_candidate TO lt_rows.
      APPEND ls_original TO lt_old_rows.
      APPEND ls_candidate TO lt_new_rows.
      IF has_foreign_key_assignment(
           is_table       = is_table
           it_assignments = lt_assignments ) = abap_true.
        queue_foreign_key_check(
          is_table  = is_table
          it_values = lt_new_values ).
      ENDIF.
      ev_changes = ev_changes + 1.
      IF lines( lt_returning ) > 0.
        add_returning_row(
          EXPORTING
            is_table   = is_table
            it_values  = lt_new_values
            iv_rowid   = ls_pending-new_rowid
            it_columns = lt_returning_columns
          CHANGING
            cs_result  = es_result ).
      ENDIF.
    ENDLOOP.

    write_table_rows(
      is_table = is_table
      it_rows  = lt_rows ).

    apply_update_foreign_keys(
      is_table    = is_table
      it_old_rows = lt_old_rows
      it_new_rows = lt_new_rows ).

    check_pending_foreign_keys( ).
  ENDMETHOD.

  METHOD resolve_update_target.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lv_name TYPE string.

    lv_name = to_upper( iv_name ).
    LOOP AT is_table-columns INTO ls_column.
      IF to_upper( ls_column-name ) = lv_name.
        rs_target-column_index = sy-tabix.
        rs_target-is_rowid = ls_column-rowid_alias.
        RETURN.
      ENDIF.
    ENDLOOP.

    IF lv_name = 'ROWID' OR lv_name = '_ROWID_' OR lv_name = 'OID'.
      IF is_table-without_rowid = abap_true.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = |no such column: { iv_name }|.
      ENDIF.
      rs_target-is_rowid = abap_true.
      RETURN.
    ENDIF.

    RAISE EXCEPTION TYPE zcx_sqlite_error
      EXPORTING
        iv_code    = zcx_sqlite_error=>sqlite_error
        iv_message = |no such column: { iv_name }|.
  ENDMETHOD.

  METHOD update_rowid.
    DATA lo_value TYPE REF TO zcl_sqlite_value.

    lo_value = zcl_sqlite_expr_eval=>apply_affinity(
      io_value = io_value
      iv_type  = iv_type ).
    IF lo_value->is_null( ) = abap_true
        OR lo_value->value_type( ) <> zcl_sqlite_value=>c_integer.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_mismatch
          iv_message = 'datatype mismatch'.
    ENDIF.
    rv_rowid = lo_value->as_integer( ).
  ENDMETHOD.

  METHOD update_context.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lo_value TYPE REF TO zcl_sqlite_value.

    ro_context = NEW zcl_sqlite_row( ).
    LOOP AT is_table-columns INTO ls_column.
      READ TABLE it_values INTO lo_value INDEX sy-tabix.
      IF sy-subrc <> 0.
        lo_value = zcl_sqlite_value=>null( ).
      ENDIF.
      IF ls_column-rowid_alias = abap_true
          AND lo_value->is_null( ) = abap_true.
        lo_value = zcl_sqlite_value=>integer( iv_rowid ).
      ENDIF.
      ro_context->add_cell(
        iv_name       = ls_column-name
        iv_table_name = iv_table_name
        io_value      = lo_value
        iv_collation  = ls_column-collation ).
    ENDLOOP.

    ro_context->add_cell(
      iv_name       = 'rowid'
      iv_table_name = iv_table_name
      io_value      = zcl_sqlite_value=>integer( iv_rowid ) ).
    ro_context->add_cell(
      iv_name       = '_rowid_'
      iv_table_name = iv_table_name
      io_value      = zcl_sqlite_value=>integer( iv_rowid ) ).
    ro_context->add_cell(
      iv_name       = 'oid'
      iv_table_name = iv_table_name
      io_value      = zcl_sqlite_value=>integer( iv_rowid ) ).
  ENDMETHOD.

  METHOD update_row.
    DATA lt_new_values TYPE zcl_sqlite_record=>ty_values.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA lo_assignment TYPE REF TO zcl_sqlite_ast_assignment.
    DATA ls_target TYPE ty_update_target.
    DATA lv_new_rowid TYPE int8.
    DATA lv_type TYPE string.
    DATA lo_context TYPE REF TO zcl_sqlite_row.

    LOOP AT is_table-columns INTO ls_column.
      IF ls_column-rowid_alias = abap_true.
        APPEND zcl_sqlite_value=>null( ) TO lt_new_values.
      ELSE.
        READ TABLE it_old_values INTO lo_value INDEX sy-tabix.
        IF sy-subrc <> 0.
          lo_value = zcl_sqlite_value=>null( ).
        ENDIF.
        APPEND lo_value TO lt_new_values.
      ENDIF.
    ENDLOOP.

    lv_new_rowid = iv_rowid.
    LOOP AT it_assignments INTO lo_assignment.
      ls_target = resolve_update_target(
        is_table = is_table
        iv_name  = lo_assignment->get_column( ) ).
      lo_value = zcl_sqlite_expr_eval=>evaluate(
        io_expression = lo_assignment->get_expression( )
        io_context    = io_context ).

      IF ls_target-is_rowid = abap_true.
        IF ls_target-column_index > 0.
          READ TABLE is_table-columns INTO ls_column INDEX ls_target-column_index.
          lv_type = ls_column-type.
        ELSE.
          lv_type = 'INTEGER'.
        ENDIF.
        lv_new_rowid = update_rowid(
          io_value = lo_value
          iv_type  = lv_type ).
      ELSE.
        READ TABLE is_table-columns INTO ls_column INDEX ls_target-column_index.
        lo_value = zcl_sqlite_expr_eval=>apply_affinity(
          io_value = lo_value
          iv_type  = ls_column-type ).
        IF lo_value->is_null( ) = abap_true
            AND ls_column-notnull = abap_true.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code    = zcx_sqlite_error=>sqlite_constraint
              iv_message = |NOT NULL constraint failed: { is_table-name }.{ ls_column-name }|.
        ENDIF.
        MODIFY lt_new_values FROM lo_value INDEX ls_target-column_index.
      ENDIF.
    ENDLOOP.

    lo_context = row_context(
      is_table      = is_table
      iv_table_name = is_table-name
      it_values     = lt_new_values
      iv_rowid      = lv_new_rowid ).
    check_row(
      is_table   = is_table
      io_context = lo_context ).

    rs_row-old_rowid = iv_rowid.
    rs_row-new_rowid = lv_new_rowid.
    rs_row-payload = zcl_sqlite_record=>encode( lt_new_values ).
  ENDMETHOD.

  METHOD check_foreign_key_child.
    DATA ls_foreign_key TYPE zcl_sqlite_schema=>ty_foreign_key.
    DATA ls_parent TYPE zcl_sqlite_schema=>ty_table.
    DATA lt_parent_columns TYPE zcl_sqlite_ast_node=>ty_names.
    DATA lt_child_values TYPE zcl_sqlite_record=>ty_values.
    DATA lt_parent_rows TYPE ty_memory_rows.
    DATA ls_parent_row TYPE ty_memory_row.
    DATA lt_parent_values TYPE zcl_sqlite_record=>ty_values.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA lv_found TYPE abap_bool.
    DATA lv_has_null TYPE abap_bool.
    DATA lv_child_column TYPE string.

    IF mv_foreign_keys = abap_false
        OR lines( is_table-foreign_keys ) = 0.
      RETURN.
    ENDIF.

    LOOP AT is_table-foreign_keys INTO ls_foreign_key.
      CLEAR: lt_child_values, lv_has_null.
      LOOP AT ls_foreign_key-from_columns INTO lv_child_column.
        lo_value = foreign_key_value(
          is_table  = is_table
          iv_name   = lv_child_column
          it_values = it_values
          iv_rowid  = iv_rowid ).
        IF lo_value->is_null( ) = abap_true.
          lv_has_null = abap_true.
          EXIT.
        ENDIF.
        APPEND lo_value TO lt_child_values.
      ENDLOOP.
      IF lv_has_null = abap_true
          OR lines( lt_child_values ) = 0.
        CONTINUE.
      ENDIF.

      foreign_key_parent(
        EXPORTING
          is_child          = is_table
          is_foreign_key    = ls_foreign_key
        IMPORTING
          es_parent         = ls_parent
          et_parent_columns = lt_parent_columns ).

      lt_parent_rows = read_table_rows( ls_parent ).
      lv_found = abap_false.
      LOOP AT lt_parent_rows INTO ls_parent_row.
        lt_parent_values = foreign_key_values(
          is_table   = ls_parent
          it_columns = lt_parent_columns
          it_values  = ls_parent_row-values
          iv_rowid   = ls_parent_row-rowid ).
        IF foreign_key_child_row_matches(
             is_parent         = ls_parent
             is_child          = is_table
             is_foreign_key    = ls_foreign_key
             it_parent_columns = lt_parent_columns
             it_parent_values  = lt_parent_values
             is_row            = VALUE #(
               rowid  = iv_rowid
               values = it_values ) ) = abap_true.
          lv_found = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.

      IF lv_found = abap_false.
        foreign_key_error( ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD queue_foreign_key_check.
    DATA ls_check TYPE ty_foreign_key_check.

    IF mv_foreign_keys = abap_false
        OR lines( is_table-foreign_keys ) = 0.
      RETURN.
    ENDIF.

    ls_check-table_name = is_table-name.
    ls_check-payload = zcl_sqlite_record=>encode( it_values ).
    APPEND ls_check TO mt_foreign_key_checks.
  ENDMETHOD.

  METHOD clear_foreign_key_checks.
    CLEAR mt_foreign_key_checks.
  ENDMETHOD.

  METHOD check_pending_foreign_keys.
    DATA lt_checks TYPE ty_foreign_key_checks.
    DATA ls_check TYPE ty_foreign_key_check.
    DATA ls_table TYPE zcl_sqlite_schema=>ty_table.
    DATA lt_rows TYPE ty_memory_rows.
    DATA ls_row TYPE ty_memory_row.
    DATA lv_payload TYPE xstring.

    IF mv_foreign_keys = abap_false.
      clear_foreign_key_checks( ).
      RETURN.
    ENDIF.

    lt_checks = mt_foreign_key_checks.
    clear_foreign_key_checks( ).

    LOOP AT lt_checks INTO ls_check.
      ls_table = mo_schema->table( ls_check-table_name ).
      IF ls_table-name IS INITIAL
          OR lines( ls_table-foreign_keys ) = 0.
        CONTINUE.
      ENDIF.

      lt_rows = read_table_rows( ls_table ).
      LOOP AT lt_rows INTO ls_row.
        lv_payload = zcl_sqlite_record=>encode( ls_row-values ).
        IF lv_payload = ls_check-payload.
          check_foreign_key_child(
            is_table  = ls_table
            it_values = ls_row-values
            iv_rowid  = ls_row-rowid ).
          EXIT.
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.

  METHOD has_foreign_key_assignment.
    DATA lo_assignment TYPE REF TO zcl_sqlite_ast_assignment.
    DATA ls_target TYPE ty_update_target.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA ls_foreign_key TYPE zcl_sqlite_schema=>ty_foreign_key.

    IF lines( is_table-foreign_keys ) = 0.
      RETURN.
    ENDIF.

    LOOP AT it_assignments INTO lo_assignment.
      ls_target = resolve_update_target(
        is_table = is_table
        iv_name  = lo_assignment->get_column( ) ).
      IF ls_target-column_index <= 0.
        CONTINUE.
      ENDIF.
      READ TABLE is_table-columns INTO ls_column INDEX ls_target-column_index.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.

      LOOP AT is_table-foreign_keys INTO ls_foreign_key.
        IF foreign_key_name_in_list(
             it_names = ls_foreign_key-from_columns
             iv_name  = ls_column-name ) = abap_true.
          rv_result = abap_true.
          RETURN.
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.

  METHOD apply_delete_foreign_keys.
    DATA lt_tables TYPE zcl_sqlite_schema=>ty_tables.
    DATA ls_child TYPE zcl_sqlite_schema=>ty_table.
    DATA ls_foreign_key TYPE zcl_sqlite_schema=>ty_foreign_key.
    DATA ls_parent TYPE zcl_sqlite_schema=>ty_table.
    DATA lt_parent_columns TYPE zcl_sqlite_ast_node=>ty_names.
    DATA ls_parent_row TYPE ty_memory_row.
    DATA lt_parent_values TYPE zcl_sqlite_record=>ty_values.

    IF mv_foreign_keys = abap_false.
      RETURN.
    ENDIF.
    IF iv_depth > 1000.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_constraint
          iv_message = 'too many levels of foreign key constraints'.
    ENDIF.

    lt_tables = mo_schema->tables( ).
    LOOP AT lt_tables INTO ls_child.
      LOOP AT ls_child-foreign_keys INTO ls_foreign_key.
        IF to_upper( ls_foreign_key-table_name ) <> to_upper( is_table-name ).
          CONTINUE.
        ENDIF.

        foreign_key_parent(
          EXPORTING
            is_child          = ls_child
            is_foreign_key    = ls_foreign_key
          IMPORTING
            es_parent         = ls_parent
            et_parent_columns = lt_parent_columns ).

        LOOP AT it_rows INTO ls_parent_row.
          lt_parent_values = foreign_key_values(
            is_table   = is_table
            it_columns = lt_parent_columns
            it_values  = ls_parent_row-values
            iv_rowid   = ls_parent_row-rowid ).
          apply_foreign_key_child_action(
            is_parent            = is_table
            is_child             = ls_child
            is_foreign_key       = ls_foreign_key
            it_parent_columns    = lt_parent_columns
            it_parent_values     = lt_parent_values
            iv_parent_rowid      = ls_parent_row-rowid
            it_new_parent_values = lt_parent_values
            iv_new_parent_rowid  = ls_parent_row-rowid
            iv_action            = ls_foreign_key-on_delete
            iv_delete            = abap_true
            iv_depth             = iv_depth + 1 ).
        ENDLOOP.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.

  METHOD apply_update_foreign_keys.
    DATA lt_tables TYPE zcl_sqlite_schema=>ty_tables.
    DATA ls_child TYPE zcl_sqlite_schema=>ty_table.
    DATA ls_foreign_key TYPE zcl_sqlite_schema=>ty_foreign_key.
    DATA ls_parent TYPE zcl_sqlite_schema=>ty_table.
    DATA lt_parent_columns TYPE zcl_sqlite_ast_node=>ty_names.
    DATA ls_old_row TYPE ty_memory_row.
    DATA ls_new_row TYPE ty_memory_row.
    DATA lt_old_values TYPE zcl_sqlite_record=>ty_values.
    DATA lt_new_values TYPE zcl_sqlite_record=>ty_values.
    DATA lv_index TYPE i.

    IF mv_foreign_keys = abap_false.
      RETURN.
    ENDIF.
    IF iv_depth > 1000.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_constraint
          iv_message = 'too many levels of foreign key constraints'.
    ENDIF.

    lt_tables = mo_schema->tables( ).
    LOOP AT lt_tables INTO ls_child.
      LOOP AT ls_child-foreign_keys INTO ls_foreign_key.
        IF to_upper( ls_foreign_key-table_name ) <> to_upper( is_table-name ).
          CONTINUE.
        ENDIF.

        foreign_key_parent(
          EXPORTING
            is_child          = ls_child
            is_foreign_key    = ls_foreign_key
          IMPORTING
            es_parent         = ls_parent
            et_parent_columns = lt_parent_columns ).

        LOOP AT it_old_rows INTO ls_old_row.
          lv_index = sy-tabix.
          READ TABLE it_new_rows INTO ls_new_row INDEX lv_index.
          IF sy-subrc <> 0.
            CONTINUE.
          ENDIF.

          lt_old_values = foreign_key_values(
            is_table   = is_table
            it_columns = lt_parent_columns
            it_values  = ls_old_row-values
            iv_rowid   = ls_old_row-rowid ).
          lt_new_values = foreign_key_values(
            is_table   = is_table
            it_columns = lt_parent_columns
            it_values  = ls_new_row-values
            iv_rowid   = ls_new_row-rowid ).

          IF foreign_key_keys_equal(
               is_parent     = is_table
               it_columns    = lt_parent_columns
               it_old_values = lt_old_values
               iv_old_rowid  = ls_old_row-rowid
               it_new_values = lt_new_values
               iv_new_rowid  = ls_new_row-rowid ) = abap_true.
            CONTINUE.
          ENDIF.

          apply_foreign_key_child_action(
            is_parent            = is_table
            is_child             = ls_child
            is_foreign_key       = ls_foreign_key
            it_parent_columns    = lt_parent_columns
            it_parent_values     = lt_old_values
            iv_parent_rowid      = ls_old_row-rowid
            it_new_parent_values = lt_new_values
            iv_new_parent_rowid  = ls_new_row-rowid
            iv_action            = ls_foreign_key-on_update
            iv_delete            = abap_false
            iv_depth             = iv_depth + 1 ).
        ENDLOOP.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.

  METHOD foreign_key_parent.
    DATA ls_parent_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lv_name TYPE string.

    es_parent = mo_schema->table( is_foreign_key-table_name ).
    IF es_parent-name IS INITIAL.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |no such table: main.{ is_foreign_key-table_name }|.
    ENDIF.

    et_parent_columns = is_foreign_key-to_columns.
    IF lines( et_parent_columns ) = 0.
      et_parent_columns = es_parent-pk_columns.
    ENDIF.

    IF lines( et_parent_columns ) = 0
        OR lines( et_parent_columns ) <> lines( is_foreign_key-from_columns )
        OR foreign_key_columns_unique(
             is_parent  = es_parent
             it_columns = et_parent_columns ) = abap_false.
      foreign_key_mismatch(
        is_child  = is_child
        is_parent = es_parent ).
    ENDIF.

    LOOP AT et_parent_columns INTO lv_name.
      ls_parent_column = foreign_key_column(
        is_table = es_parent
        iv_name  = lv_name ).
      IF ls_parent_column-name IS INITIAL.
        foreign_key_mismatch(
          is_child  = is_child
          is_parent = es_parent ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD foreign_key_columns_unique.
    DATA ls_index TYPE zcl_sqlite_schema=>ty_index.
    DATA lv_found TYPE abap_bool.
    DATA lv_name TYPE string.

    IF lines( is_parent-pk_columns ) = lines( it_columns )
        AND lines( it_columns ) > 0.
      lv_found = abap_true.
      LOOP AT it_columns INTO lv_name.
        IF foreign_key_name_in_list(
             it_names = is_parent-pk_columns
             iv_name  = lv_name ) = abap_false.
          lv_found = abap_false.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF lv_found = abap_true.
        rv_unique = abap_true.
        RETURN.
      ENDIF.
    ENDIF.

    LOOP AT is_parent-indexes INTO ls_index.
      IF ls_index-is_unique = abap_false
          OR ls_index-partial = abap_true
          OR lines( ls_index-columns ) <> lines( it_columns ).
        CONTINUE.
      ENDIF.
      lv_found = abap_true.
      LOOP AT it_columns INTO lv_name.
        IF foreign_key_index_has_column(
             is_index = ls_index
             iv_name  = lv_name ) = abap_false.
          lv_found = abap_false.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF lv_found = abap_true.
        rv_unique = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD foreign_key_name_in_list.
    DATA lv_name TYPE string.

    LOOP AT it_names INTO lv_name.
      IF to_upper( lv_name ) = to_upper( iv_name ).
        rv_found = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD foreign_key_index_has_column.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_index_column.

    LOOP AT is_index-columns INTO ls_column.
      IF to_upper( ls_column-name ) = to_upper( iv_name ).
        rv_found = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD foreign_key_value.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lo_value TYPE REF TO zcl_sqlite_value.

    ls_column = foreign_key_column(
      is_table = is_table
      iv_name  = iv_name ).
    IF ls_column-name IS INITIAL.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.

    IF ls_column-rowid_alias = abap_true.
      ro_value = zcl_sqlite_value=>integer( iv_rowid ).
      RETURN.
    ENDIF.

    READ TABLE it_values INTO lo_value INDEX ls_column-cid + 1.
    IF sy-subrc <> 0.
      lo_value = zcl_sqlite_value=>null( ).
    ENDIF.
    ro_value = lo_value.
  ENDMETHOD.

  METHOD foreign_key_values.
    DATA lv_name TYPE string.

    LOOP AT it_columns INTO lv_name.
      APPEND foreign_key_value(
        is_table  = is_table
        iv_name   = lv_name
        it_values = it_values
        iv_rowid  = iv_rowid ) TO rt_values.
    ENDLOOP.
  ENDMETHOD.

  METHOD foreign_key_child_row_matches.
    DATA ls_parent_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lo_child TYPE REF TO zcl_sqlite_value.
    DATA lo_parent TYPE REF TO zcl_sqlite_value.
    DATA lv_index TYPE i.
    DATA lv_collation TYPE string.
    DATA lv_child_column TYPE string.
    DATA lv_parent_column TYPE string.

    IF lines( is_foreign_key-from_columns ) <> lines( it_parent_values )
        OR lines( it_parent_columns ) <> lines( it_parent_values ).
      RETURN.
    ENDIF.

    lv_index = 1.
    LOOP AT is_foreign_key-from_columns INTO lv_child_column.
      READ TABLE it_parent_columns INTO lv_parent_column INDEX lv_index.
      READ TABLE it_parent_values INTO lo_parent INDEX lv_index.
      IF sy-subrc <> 0.
        RETURN.
      ENDIF.

      lo_child = foreign_key_value(
        is_table  = is_child
        iv_name   = lv_child_column
        it_values = is_row-values
        iv_rowid  = is_row-rowid ).
      IF lo_child->is_null( ) = abap_true
          OR lo_parent->is_null( ) = abap_true.
        RETURN.
      ENDIF.

      ls_parent_column = foreign_key_column(
        is_table = is_parent
        iv_name  = lv_parent_column ).
      IF ls_parent_column-name IS INITIAL.
        RETURN.
      ENDIF.

      lo_child = zcl_sqlite_expr_eval=>apply_affinity(
        io_value = lo_child
        iv_type  = ls_parent_column-type ).
      lv_collation = ls_parent_column-collation.
      IF zcl_sqlite_expr_eval=>compare_values(
           io_left      = lo_child
           io_right     = lo_parent
           iv_collation = lv_collation ) <> 0.
        RETURN.
      ENDIF.
      lv_index = lv_index + 1.
    ENDLOOP.

    rv_matches = abap_true.
  ENDMETHOD.

  METHOD foreign_key_column.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.

    LOOP AT is_table-columns INTO ls_column.
      IF to_upper( ls_column-name ) = to_upper( iv_name ).
        rs_column = ls_column.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD foreign_key_keys_equal.
    DATA lv_index TYPE i.
    DATA lv_collation TYPE string.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lv_name TYPE string.
    DATA lo_old TYPE REF TO zcl_sqlite_value.
    DATA lo_new TYPE REF TO zcl_sqlite_value.

    IF lines( it_columns ) <> lines( it_old_values )
        OR lines( it_columns ) <> lines( it_new_values ).
      RETURN.
    ENDIF.

    lv_index = 1.
    LOOP AT it_columns INTO lv_name.
      READ TABLE it_old_values INTO lo_old INDEX lv_index.
      READ TABLE it_new_values INTO lo_new INDEX lv_index.
      ls_column = foreign_key_column(
        is_table = is_parent
        iv_name  = lv_name ).
      lv_collation = ls_column-collation.
      IF zcl_sqlite_expr_eval=>compare_values(
           io_left      = lo_old
           io_right     = lo_new
           iv_collation = lv_collation ) <> 0.
        RETURN.
      ENDIF.
      lv_index = lv_index + 1.
    ENDLOOP.

    rv_equal = abap_true.
  ENDMETHOD.

  METHOD apply_foreign_key_child_action.
    DATA lt_child_rows TYPE ty_memory_rows.
    DATA ls_child_row TYPE ty_memory_row.
    DATA lt_matching_rows TYPE ty_memory_rows.

    IF iv_action = 'NO ACTION' OR iv_action = 'RESTRICT'.
      lt_child_rows = read_table_rows( is_child ).
      LOOP AT lt_child_rows INTO ls_child_row.
        IF foreign_key_child_row_matches(
             is_parent         = is_parent
             is_child          = is_child
             is_foreign_key    = is_foreign_key
             it_parent_columns = it_parent_columns
             it_parent_values  = it_parent_values
             is_row            = ls_child_row ) = abap_true.
          foreign_key_error( ).
        ENDIF.
      ENDLOOP.
      RETURN.
    ENDIF.

    lt_child_rows = read_table_rows( is_child ).
    LOOP AT lt_child_rows INTO ls_child_row.
      IF foreign_key_child_row_matches(
           is_parent         = is_parent
           is_child          = is_child
           is_foreign_key    = is_foreign_key
           it_parent_columns = it_parent_columns
           it_parent_values  = it_parent_values
           is_row            = ls_child_row ) = abap_true.
        APPEND ls_child_row TO lt_matching_rows.
      ENDIF.
    ENDLOOP.

    IF lines( lt_matching_rows ) = 0.
      RETURN.
    ENDIF.

    IF iv_action = 'CASCADE' AND iv_delete = abap_true.
      delete_foreign_key_rows(
        is_child = is_child
        it_rows  = lt_matching_rows
        iv_depth = iv_depth ).
    ELSE.
      update_foreign_key_rows(
        is_parent            = is_parent
        is_child             = is_child
        is_foreign_key       = is_foreign_key
        it_parent_columns    = it_parent_columns
        it_parent_values     = it_parent_values
        iv_parent_rowid      = iv_parent_rowid
        it_new_parent_values = it_new_parent_values
        iv_new_parent_rowid  = iv_new_parent_rowid
        iv_action            = iv_action
        iv_depth             = iv_depth ).
    ENDIF.
  ENDMETHOD.

  METHOD update_foreign_key_rows.
    DATA lt_rows TYPE ty_memory_rows.
    DATA ls_row TYPE ty_memory_row.
    DATA lt_old_rows TYPE ty_memory_rows.
    DATA lt_new_rows TYPE ty_memory_rows.
    DATA lt_new_values TYPE zcl_sqlite_record=>ty_values.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA lv_index TYPE i.
    DATA lv_row_index TYPE i.
    DATA lo_context TYPE REF TO zcl_sqlite_row.
    DATA lv_child_column TYPE string.

    lt_rows = read_table_rows( is_child ).
    LOOP AT lt_rows INTO ls_row.
      lv_row_index = sy-tabix.
      IF foreign_key_child_row_matches(
           is_parent         = is_parent
           is_child          = is_child
           is_foreign_key    = is_foreign_key
           it_parent_columns = it_parent_columns
           it_parent_values  = it_parent_values
           is_row            = ls_row ) = abap_false.
        CONTINUE.
      ENDIF.

      APPEND ls_row TO lt_old_rows.
      lt_new_values = ls_row-values.
      lv_index = 1.
      LOOP AT is_foreign_key-from_columns INTO lv_child_column.
        ls_column = foreign_key_column(
          is_table = is_child
          iv_name  = lv_child_column ).
        IF ls_column-name IS INITIAL.
          lv_index = lv_index + 1.
          CONTINUE.
        ENDIF.

        CASE iv_action.
          WHEN 'CASCADE'.
            READ TABLE it_new_parent_values INTO lo_value INDEX lv_index.
            IF sy-subrc <> 0.
              lo_value = zcl_sqlite_value=>null( ).
            ENDIF.
          WHEN 'SET NULL'.
            lo_value = zcl_sqlite_value=>null( ).
          WHEN 'SET DEFAULT'.
            lo_value = zcl_sqlite_value=>null( ).
            IF ls_column-default_expression IS BOUND.
              lo_value = zcl_sqlite_expr_eval=>evaluate( ls_column-default_expression ).
            ENDIF.
          WHEN OTHERS.
            lo_value = zcl_sqlite_value=>null( ).
        ENDCASE.

        IF lo_value->is_null( ) = abap_false.
          lo_value = zcl_sqlite_expr_eval=>apply_affinity(
            io_value = lo_value
            iv_type  = ls_column-type ).
        ENDIF.
        MODIFY lt_new_values FROM lo_value INDEX ls_column-cid + 1.
        lv_index = lv_index + 1.
      ENDLOOP.

      lo_context = row_context(
        is_table      = is_child
        iv_table_name = is_child-name
        it_values     = lt_new_values
        iv_rowid      = ls_row-rowid ).
      check_row(
        is_table   = is_child
        io_context = lo_context ).

      ls_row-values = lt_new_values.
      APPEND ls_row TO lt_new_rows.
      queue_foreign_key_check(
        is_table  = is_child
        it_values = lt_new_values ).
      MODIFY lt_rows FROM ls_row INDEX lv_row_index.
    ENDLOOP.

    IF lines( lt_new_rows ) = 0.
      RETURN.
    ENDIF.

    write_table_rows(
      is_table = is_child
      it_rows  = lt_rows ).

    apply_update_foreign_keys(
      is_table    = is_child
      it_old_rows = lt_old_rows
      it_new_rows = lt_new_rows
      iv_depth    = iv_depth + 1 ).
  ENDMETHOD.

  METHOD delete_foreign_key_rows.
    DATA lt_rows TYPE ty_memory_rows.
    DATA ls_row TYPE ty_memory_row.
    DATA lt_kept TYPE ty_memory_rows.
    DATA lt_deleted TYPE ty_memory_rows.
    DATA lv_delete TYPE abap_bool.
    DATA ls_delete TYPE ty_memory_row.

    lt_rows = read_table_rows( is_child ).
    LOOP AT lt_rows INTO ls_row.
      lv_delete = abap_false.
      LOOP AT it_rows INTO ls_delete.
        IF ls_delete-rowid = ls_row-rowid.
          lv_delete = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF lv_delete = abap_true.
        APPEND ls_row TO lt_deleted.
      ELSE.
        APPEND ls_row TO lt_kept.
      ENDIF.
    ENDLOOP.

    IF lines( lt_deleted ) = 0.
      RETURN.
    ENDIF.

    write_table_rows(
      is_table = is_child
      it_rows  = lt_kept ).

    apply_delete_foreign_keys(
      is_table = is_child
      it_rows  = lt_deleted
      iv_depth = iv_depth + 1 ).
  ENDMETHOD.

  METHOD foreign_key_error.
    RAISE EXCEPTION TYPE zcx_sqlite_error
      EXPORTING
        iv_code    = zcx_sqlite_error=>sqlite_constraint
        iv_message = 'FOREIGN KEY constraint failed'.
  ENDMETHOD.

  METHOD foreign_key_mismatch.
    RAISE EXCEPTION TYPE zcx_sqlite_error
      EXPORTING
        iv_code    = zcx_sqlite_error=>sqlite_constraint
        iv_message = |foreign key mismatch - "{ is_child-name }" referencing "{ is_parent-name }"|.
  ENDMETHOD.

  METHOD row_context.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lo_value  TYPE REF TO zcl_sqlite_value.
    DATA lv_name   TYPE string.

    lv_name = iv_table_name.
    IF lv_name IS INITIAL.
      lv_name = is_table-name.
    ENDIF.

    ro_context = NEW zcl_sqlite_row( ).
    LOOP AT is_table-columns INTO ls_column.
      READ TABLE it_values INTO lo_value INDEX sy-tabix.
      IF sy-subrc <> 0.
        lo_value = zcl_sqlite_value=>null( ).
      ENDIF.
      IF ls_column-rowid_alias = abap_true
          AND lo_value->is_null( ) = abap_true.
        lo_value = zcl_sqlite_value=>integer( iv_rowid ).
      ENDIF.
      ro_context->add_cell(
        iv_name       = ls_column-name
        iv_table_name = lv_name
        io_value      = lo_value
        iv_collation  = ls_column-collation ).
    ENDLOOP.

    IF is_table-without_rowid = abap_false.
      ro_context->add_cell(
        iv_name       = 'rowid'
        iv_table_name = lv_name
        io_value      = zcl_sqlite_value=>integer( iv_rowid ) ).
      ro_context->add_cell(
        iv_name       = '_rowid_'
        iv_table_name = lv_name
        io_value      = zcl_sqlite_value=>integer( iv_rowid ) ).
      ro_context->add_cell(
        iv_name       = 'oid'
        iv_table_name = lv_name
        io_value      = zcl_sqlite_value=>integer( iv_rowid ) ).
    ENDIF.
  ENDMETHOD.

  METHOD check_row.
    DATA ls_check TYPE zcl_sqlite_schema=>ty_check.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.

    LOOP AT is_table-columns INTO ls_column.
      LOOP AT ls_column-checks INTO ls_check.
        lo_value = zcl_sqlite_expr_eval=>evaluate(
          io_expression = ls_check-expression
          io_context    = io_context ).
        IF lo_value->is_null( ) = abap_false
            AND zcl_sqlite_expr_eval=>is_true( lo_value ) = abap_false.
          check_failed( ls_check ).
        ENDIF.
      ENDLOOP.
    ENDLOOP.

    LOOP AT is_table-checks INTO ls_check.
      lo_value = zcl_sqlite_expr_eval=>evaluate(
        io_expression = ls_check-expression
        io_context    = io_context ).
      IF lo_value->is_null( ) = abap_false
          AND zcl_sqlite_expr_eval=>is_true( lo_value ) = abap_false.
        check_failed( ls_check ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD check_failed.
    DATA lv_text TYPE string.

    lv_text = is_check-name.
    IF lv_text IS INITIAL.
      lv_text = is_check-text.
    ENDIF.

    RAISE EXCEPTION TYPE zcx_sqlite_error
      EXPORTING
        iv_code    = zcx_sqlite_error=>sqlite_constraint
        iv_message = |CHECK constraint failed: { lv_text }|.
  ENDMETHOD.

  METHOD rowid_select_name.
    DATA lt_candidates TYPE zcl_sqlite_ast_node=>ty_names.
    DATA lv_candidate TYPE string.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lv_found TYPE abap_bool.

    APPEND 'rowid' TO lt_candidates.
    APPEND '_rowid_' TO lt_candidates.
    APPEND 'oid' TO lt_candidates.

    LOOP AT lt_candidates INTO lv_candidate.
      lv_found = abap_false.
      LOOP AT is_table-columns INTO ls_column.
        IF to_upper( ls_column-name ) = to_upper( lv_candidate ).
          lv_found = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF lv_found = abap_false.
        rv_name = lv_candidate.
        RETURN.
      ENDIF.
    ENDLOOP.

    RAISE EXCEPTION TYPE zcx_sqlite_error
      EXPORTING
        iv_code    = zcx_sqlite_error=>sqlite_error
        iv_message = 'table has no unshadowed rowid alias'.
  ENDMETHOD.

  METHOD build_insert_columns.
    DATA lt_names TYPE zcl_sqlite_ast_node=>ty_names.
    DATA lt_source TYPE ty_source_indexes.
    DATA lt_seen TYPE ty_upper_names.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA ls_insert_column TYPE ty_insert_column.
    DATA lv_name TYPE string.
    DATA lv_upper TYPE string.
    DATA lv_table_index TYPE i.
    DATA lv_source TYPE i.
    DATA lv_name_index TYPE i.

    lt_names = io_statement->get_columns( ).
    IF lines( lt_names ) = 0.
      LOOP AT it_table_columns INTO ls_column.
        ls_insert_column-column = ls_column.
        ls_insert_column-source_index = sy-tabix.
        APPEND ls_insert_column TO rt_columns.
      ENDLOOP.
      RETURN.
    ENDIF.

    LOOP AT it_table_columns INTO ls_column.
      APPEND 0 TO lt_source.
    ENDLOOP.

    LOOP AT lt_names INTO lv_name.
      lv_name_index = sy-tabix.
      lv_upper = to_upper( lv_name ).
      READ TABLE lt_seen TRANSPORTING NO FIELDS
        WITH KEY table_line = lv_upper.
      IF sy-subrc = 0.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = |duplicate column name: { lv_name }|.
      ENDIF.
      APPEND lv_upper TO lt_seen.

      lv_table_index = 0.
      LOOP AT it_table_columns INTO ls_column.
        IF to_upper( ls_column-name ) = lv_upper.
          lv_table_index = sy-tabix.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF lv_table_index = 0.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = |table { io_statement->get_table( ) } has no column named { lv_name }|.
      ENDIF.

      READ TABLE lt_source INTO lv_source INDEX lv_table_index.
      IF lv_source <> 0.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING
            iv_code    = zcx_sqlite_error=>sqlite_error
            iv_message = |duplicate column name: { lv_name }|.
      ENDIF.
      MODIFY lt_source FROM lv_name_index INDEX lv_table_index.
    ENDLOOP.

    LOOP AT it_table_columns INTO ls_column.
      READ TABLE lt_source INTO lv_source INDEX sy-tabix.
      ls_insert_column-column = ls_column.
      ls_insert_column-source_index = lv_source.
      APPEND ls_insert_column TO rt_columns.
    ENDLOOP.
  ENDMETHOD.

  METHOD insert_one.
    build_insert_row(
      EXPORTING
        is_table     = is_table
        it_columns   = it_columns
        it_input     = it_input
        iv_max_rowid = iv_max_rowid
        iv_have_max  = iv_have_max
        iv_seq       = iv_seq
        iv_have_seq  = iv_have_seq
      IMPORTING
        et_values    = et_values
        es_result    = es_result ).

    write_insert_row(
      is_table  = is_table
      it_values = et_values
      iv_rowid  = es_result-rowid ).
  ENDMETHOD.

  METHOD build_insert_row.
    DATA ls_insert_column TYPE ty_insert_column.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA lt_record_values TYPE zcl_sqlite_record=>ty_values.
    DATA lv_source_index TYPE i.
    DATA lv_rowid TYPE int8.
    DATA lv_rowid_set TYPE abap_bool.
    DATA lo_context TYPE REF TO zcl_sqlite_row.

    LOOP AT it_columns INTO ls_insert_column.
      ls_column = ls_insert_column-column.
      lv_source_index = ls_insert_column-source_index.

      IF lv_source_index > 0.
        READ TABLE it_input INTO lo_value INDEX lv_source_index.
        IF sy-subrc <> 0.
          lo_value = zcl_sqlite_value=>null( ).
        ENDIF.
      ELSE.
        lo_value = zcl_sqlite_value=>null( ).
        IF ls_column-rowid_alias = abap_false
            AND ls_column-default_expression IS BOUND.
          lo_value = zcl_sqlite_expr_eval=>evaluate( ls_column-default_expression ).
        ENDIF.
      ENDIF.

      IF ls_column-rowid_alias = abap_true.
        IF lo_value->is_null( ) = abap_false.
          lo_value = zcl_sqlite_expr_eval=>apply_affinity(
            io_value = lo_value
            iv_type  = ls_column-type ).
          IF lo_value->value_type( ) <> zcl_sqlite_value=>c_integer.
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING
                iv_code    = zcx_sqlite_error=>sqlite_mismatch
                iv_message = 'datatype mismatch'.
          ENDIF.
          lv_rowid = lo_value->as_integer( ).
          lv_rowid_set = abap_true.
        ENDIF.
        APPEND zcl_sqlite_value=>null( ) TO lt_record_values.
      ELSE.
        lo_value = zcl_sqlite_expr_eval=>apply_affinity(
          io_value = lo_value
          iv_type  = ls_column-type ).
        IF lo_value->is_null( ) = abap_true
            AND ls_column-notnull = abap_true.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code    = zcx_sqlite_error=>sqlite_constraint
              iv_message = |NOT NULL constraint failed: { is_table-name }.{ ls_column-name }|.
        ENDIF.
        APPEND lo_value TO lt_record_values.
      ENDIF.
    ENDLOOP.

    IF lv_rowid_set = abap_false.
      IF is_table-without_rowid = abap_true.
        IF iv_have_max = abap_true.
          lv_rowid = iv_max_rowid + 1.
        ELSE.
          lv_rowid = 1.
        ENDIF.
      ELSEIF is_table-autoincrement = abap_true
          AND iv_have_seq = abap_true.
        IF iv_have_max = abap_true
            AND iv_max_rowid >= iv_seq.
          IF iv_max_rowid = c_max_rowid.
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING
                iv_code    = zcx_sqlite_error=>sqlite_error
                iv_message = 'rowid overflow'.
          ENDIF.
          lv_rowid = iv_max_rowid + 1.
        ELSE.
          IF iv_seq = c_max_rowid.
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING
                iv_code    = zcx_sqlite_error=>sqlite_error
                iv_message = 'rowid overflow'.
          ENDIF.
          lv_rowid = iv_seq + 1.
        ENDIF.
      ELSEIF iv_have_max = abap_true.
        IF iv_max_rowid = c_max_rowid.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code    = zcx_sqlite_error=>sqlite_error
              iv_message = 'rowid overflow'.
        ENDIF.
        lv_rowid = iv_max_rowid + 1.
      ELSE.
        lv_rowid = 1.
      ENDIF.
    ENDIF.

    lo_context = row_context(
      is_table      = is_table
      iv_table_name = is_table-name
      it_values     = lt_record_values
      iv_rowid      = lv_rowid ).
    check_row(
      is_table   = is_table
      io_context = lo_context ).

    et_values = lt_record_values.
    es_result-rowid = lv_rowid.
    es_result-max_rowid = iv_max_rowid.
    es_result-have_max = iv_have_max.
    IF iv_have_max = abap_false OR lv_rowid > iv_max_rowid.
      es_result-max_rowid = lv_rowid.
      es_result-have_max = abap_true.
    ENDIF.
  ENDMETHOD.

  METHOD ensure_sequence_table.
    DATA ls_table TYPE zcl_sqlite_schema=>ty_table.
    DATA lo_statement TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_create TYPE REF TO zcl_sqlite_ast_create_table.

    ls_table = mo_schema->table( 'sqlite_sequence' ).
    IF ls_table-name IS NOT INITIAL.
      RETURN.
    ENDIF.

    lo_statement = zcl_sqlite_parser=>parse_statement( 'CREATE TABLE sqlite_sequence(name,seq)' ).
    lo_create ?= lo_statement.
    execute_create_table(
      io_statement = lo_create
      iv_sql       = 'CREATE TABLE sqlite_sequence(name,seq)' ).
  ENDMETHOD.

  METHOD read_sequence.
    DATA ls_table TYPE zcl_sqlite_schema=>ty_table.
    DATA lt_rows TYPE ty_memory_rows.
    DATA ls_row TYPE ty_memory_row.
    DATA lo_name TYPE REF TO zcl_sqlite_value.
    DATA lo_seq TYPE REF TO zcl_sqlite_value.

    ev_seq = 0.
    ev_found = abap_false.

    ls_table = mo_schema->table( 'sqlite_sequence' ).
    IF ls_table-name IS INITIAL.
      RETURN.
    ENDIF.

    lt_rows = read_table_rows( ls_table ).
    LOOP AT lt_rows INTO ls_row.
      READ TABLE ls_row-values INTO lo_name INDEX 1.
      READ TABLE ls_row-values INTO lo_seq INDEX 2.
      IF sy-subrc = 0
          AND lo_name->is_null( ) = abap_false
          AND to_upper( lo_name->as_text( ) ) = to_upper( iv_table )
          AND lo_seq->is_null( ) = abap_false.
        ev_seq = lo_seq->as_integer( ).
        ev_found = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD set_sequence.
    IF is_table-autoincrement = abap_false.
      RETURN.
    ENDIF.
    IF cv_have_seq = abap_false OR iv_new_seq > cv_seq.
      cv_seq = iv_new_seq.
      cv_have_seq = abap_true.
      cv_seq_dirty = abap_true.
    ENDIF.
  ENDMETHOD.

  METHOD write_sequence.
    DATA ls_table TYPE zcl_sqlite_schema=>ty_table.
    DATA lt_rows TYPE ty_memory_rows.
    DATA ls_row TYPE ty_memory_row.
    DATA lo_name TYPE REF TO zcl_sqlite_value.
    DATA lv_found TYPE abap_bool.
    DATA lv_max_rowid TYPE int8.
    DATA lv_have_max TYPE abap_bool.

    ls_table = mo_schema->table( 'sqlite_sequence' ).
    IF ls_table-name IS INITIAL.
      ensure_sequence_table( ).
      mo_schema = zcl_sqlite_schema=>read( mo_pager ).
      ls_table = mo_schema->table( 'sqlite_sequence' ).
      IF ls_table-name IS INITIAL.
        RETURN.
      ENDIF.
    ENDIF.

    lt_rows = read_table_rows( ls_table ).
    LOOP AT lt_rows INTO ls_row.
      READ TABLE ls_row-values INTO lo_name INDEX 1.
      IF sy-subrc = 0
          AND lo_name->is_null( ) = abap_false
          AND to_upper( lo_name->as_text( ) ) = to_upper( iv_table ).
        MODIFY ls_row-values FROM zcl_sqlite_value=>integer( iv_seq ) INDEX 2.
        MODIFY lt_rows FROM ls_row INDEX sy-tabix.
        lv_found = abap_true.
        EXIT.
      ENDIF.
    ENDLOOP.

    IF lv_found = abap_false.
      max_memory_rowid(
        EXPORTING it_rows      = lt_rows
        IMPORTING ev_max_rowid = lv_max_rowid
                  ev_have_max  = lv_have_max ).
      CLEAR ls_row.
      IF lv_have_max = abap_true.
        ls_row-rowid = lv_max_rowid + 1.
      ELSE.
        ls_row-rowid = 1.
      ENDIF.
      APPEND zcl_sqlite_value=>text( iv_table ) TO ls_row-values.
      APPEND zcl_sqlite_value=>integer( iv_seq ) TO ls_row-values.
      APPEND ls_row TO lt_rows.
    ENDIF.

    write_table_rows(
      is_table = ls_table
      it_rows  = lt_rows ).
  ENDMETHOD.

  METHOD remove_sequence.
    DATA ls_table TYPE zcl_sqlite_schema=>ty_table.
    DATA lt_rows TYPE ty_memory_rows.
    DATA ls_row TYPE ty_memory_row.
    DATA lo_name TYPE REF TO zcl_sqlite_value.
    DATA lv_found TYPE abap_bool.

    ls_table = mo_schema->table( 'sqlite_sequence' ).
    IF ls_table-name IS INITIAL.
      RETURN.
    ENDIF.

    lt_rows = read_table_rows( ls_table ).
    LOOP AT lt_rows INTO ls_row.
      READ TABLE ls_row-values INTO lo_name INDEX 1.
      IF sy-subrc = 0
          AND lo_name->is_null( ) = abap_false
          AND to_upper( lo_name->as_text( ) ) = to_upper( iv_table ).
        DELETE lt_rows INDEX sy-tabix.
        lv_found = abap_true.
        EXIT.
      ENDIF.
    ENDLOOP.

    IF lv_found = abap_true.
      write_table_rows(
        is_table = ls_table
        it_rows  = lt_rows ).
    ENDIF.
  ENDMETHOD.

  METHOD write_insert_row.
    DATA lo_writer TYPE REF TO zcl_sqlite_btree_writer.
    DATA lv_root_page TYPE i.
    DATA lv_constraint TYPE string.
    DATA lo_error TYPE REF TO zcx_sqlite_error.

    lv_root_page = is_table-rootpage.
    lo_writer = NEW zcl_sqlite_btree_writer(
      io_pager     = mo_pager
      iv_root_page = lv_root_page ).

    lv_constraint = primary_key_constraint_text( is_table ).
    TRY.
        lo_writer->insert_row(
          iv_rowid   = iv_rowid
          iv_payload = zcl_sqlite_record=>encode( it_values ) ).
      CATCH zcx_sqlite_error INTO lo_error.
        IF lo_error->code = zcx_sqlite_error=>sqlite_constraint
            AND lo_error->message = 'table rowid already exists'.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code    = zcx_sqlite_error=>sqlite_constraint
              iv_message = |UNIQUE constraint failed: { lv_constraint }|.
        ENDIF.
        RAISE EXCEPTION lo_error.
    ENDTRY.

    IF iv_update_indexes = abap_true.
      insert_index_entries(
        is_table  = is_table
        it_values = it_values
        iv_rowid  = iv_rowid ).
    ENDIF.
  ENDMETHOD.

  METHOD max_rowid.
    DATA lo_cursor TYPE REF TO zcl_sqlite_cursor.
    DATA lv_root_page TYPE i.

    lv_root_page = is_table-rootpage.
    lo_cursor = NEW zcl_sqlite_cursor(
      io_pager     = mo_pager
      iv_root_page = lv_root_page ).
* the largest rowid is the rightmost leaf cell, no need to walk the tree
    ev_have_max = lo_cursor->last( ).
    IF ev_have_max = abap_false.
      ev_max_rowid = 0.
      RETURN.
    ENDIF.

    ev_max_rowid = lo_cursor->rowid( ).
  ENDMETHOD.

  METHOD read_table_rows.
    DATA lo_cursor TYPE REF TO zcl_sqlite_cursor.
    DATA lo_index_cursor TYPE REF TO zcl_sqlite_index_cursor.
    DATA ls_row TYPE ty_memory_row.
    DATA lv_root_page TYPE i.
    DATA lv_rowid TYPE int8.

    lv_root_page = is_table-rootpage.
    IF is_table-without_rowid = abap_true.
      lo_index_cursor = NEW zcl_sqlite_index_cursor(
        io_pager     = mo_pager
        iv_root_page = lv_root_page ).
      IF lo_index_cursor->first( ) = abap_false.
        RETURN.
      ENDIF.
      DO.
        lv_rowid = lv_rowid + 1.
        ls_row-rowid = lv_rowid.
        ls_row-values = from_storage_values(
          is_table  = is_table
          it_values = lo_index_cursor->values( ) ).
        APPEND ls_row TO rt_rows.
        IF lo_index_cursor->next( ) = abap_false.
          EXIT.
        ENDIF.
      ENDDO.
      RETURN.
    ENDIF.

    lo_cursor = NEW zcl_sqlite_cursor(
      io_pager     = mo_pager
      iv_root_page = lv_root_page ).
    IF lo_cursor->first( ) = abap_false.
      RETURN.
    ENDIF.
    DO.
      ls_row-rowid = lo_cursor->rowid( ).
      ls_row-values = lo_cursor->values( ).
      APPEND ls_row TO rt_rows.
      IF lo_cursor->next( ) = abap_false.
        EXIT.
      ENDIF.
    ENDDO.
  ENDMETHOD.

  METHOD write_table_rows.
    DATA lo_cursor TYPE REF TO zcl_sqlite_cursor.
    DATA lo_writer TYPE REF TO zcl_sqlite_btree_writer.
    TYPES temp1 TYPE STANDARD TABLE OF int8 WITH DEFAULT KEY.
    DATA lt_rowids TYPE temp1.
    DATA lv_rowid TYPE int8.
    DATA ls_row TYPE ty_memory_row.
    DATA lv_root_page TYPE i.

    IF is_table-without_rowid = abap_true.
      write_without_rowid_rows(
        is_table = is_table
        it_rows  = it_rows ).
      RETURN.
    ENDIF.

    lv_root_page = is_table-rootpage.
    lo_cursor = NEW zcl_sqlite_cursor(
      io_pager     = mo_pager
      iv_root_page = lv_root_page ).
    IF lo_cursor->first( ) = abap_true.
      DO.
        APPEND lo_cursor->rowid( ) TO lt_rowids.
        IF lo_cursor->next( ) = abap_false.
          EXIT.
        ENDIF.
      ENDDO.
    ENDIF.

    lo_writer = NEW zcl_sqlite_btree_writer(
      io_pager     = mo_pager
      iv_root_page = lv_root_page ).
    LOOP AT lt_rowids INTO lv_rowid.
      lo_writer->delete_row( lv_rowid ).
    ENDLOOP.
    LOOP AT it_rows INTO ls_row.
      lo_writer->insert_row(
        iv_rowid   = ls_row-rowid
        iv_payload = zcl_sqlite_record=>encode( ls_row-values ) ).
    ENDLOOP.

    rebuild_table_indexes( is_table ).
  ENDMETHOD.

  METHOD write_without_rowid_rows.
    DATA lo_writer TYPE REF TO zcl_sqlite_index_writer.
    DATA ls_row TYPE ty_memory_row.
    DATA lt_stored TYPE zcl_sqlite_record=>ty_values.
    DATA lt_collations TYPE string_table.
    DATA lv_constraint TYPE string.
    DATA lv_root_page TYPE i.

    lv_root_page = is_table-rootpage.
    lo_writer = NEW zcl_sqlite_index_writer(
      io_pager     = mo_pager
      iv_root_page = lv_root_page ).
    lo_writer->clear_tree( ).

    lt_collations = primary_key_collations( is_table ).
    lv_constraint = wr_pk_constraint_text( is_table ).
    LOOP AT it_rows INTO ls_row.
      lt_stored = to_storage_values(
        is_table  = is_table
        it_values = ls_row-values ).
      lo_writer->insert_entry(
        it_values        = lt_stored
        iv_unique        = abap_true
        iv_prefix_length = lines( is_table-pk_columns )
        iv_key_length    = lines( is_table-pk_columns )
        it_collations    = lt_collations
        iv_constraint    = lv_constraint ).
    ENDLOOP.

    rebuild_table_indexes( is_table ).
  ENDMETHOD.

  METHOD primary_key_values.
    DATA lv_name TYPE string.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lo_value TYPE REF TO zcl_sqlite_value.

    LOOP AT is_table-pk_columns INTO lv_name.
      CLEAR lo_value.
      LOOP AT is_table-columns INTO ls_column.
        IF to_upper( ls_column-name ) = to_upper( lv_name ).
          READ TABLE it_values INTO lo_value INDEX ls_column-cid + 1.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF lo_value IS NOT BOUND.
        lo_value = zcl_sqlite_value=>null( ).
      ENDIF.
      APPEND lo_value TO rt_values.
    ENDLOOP.
  ENDMETHOD.

  METHOD primary_key_collations.
    DATA lv_name TYPE string.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lv_collation TYPE string.

    LOOP AT is_table-pk_columns INTO lv_name.
      CLEAR lv_collation.
      LOOP AT is_table-columns INTO ls_column.
        IF to_upper( ls_column-name ) = to_upper( lv_name ).
          lv_collation = ls_column-collation.
          EXIT.
        ENDIF.
      ENDLOOP.
      APPEND lv_collation TO rt_values.
    ENDLOOP.
  ENDMETHOD.

  METHOD wr_pk_constraint_text.
    DATA lv_name TYPE string.

    LOOP AT is_table-pk_columns INTO lv_name.
      IF sy-tabix > 1.
        rv_text = |{ rv_text }, |.
      ENDIF.
      rv_text = |{ rv_text }{ is_table-name }.{ lv_name }|.
    ENDLOOP.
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

  METHOD to_storage_values.
    DATA lv_name TYPE string.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA lv_is_pk TYPE abap_bool.

    rt_values = primary_key_values(
      is_table  = is_table
      it_values = it_values ).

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

      READ TABLE it_values INTO lo_value INDEX sy-tabix.
      IF sy-subrc <> 0.
        lo_value = zcl_sqlite_value=>null( ).
      ENDIF.
      APPEND lo_value TO rt_values.
    ENDLOOP.
  ENDMETHOD.

  METHOD from_storage_values.
    DATA lv_name TYPE string.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA lv_stored_index TYPE i.
    DATA lv_is_pk TYPE abap_bool.

    DO lines( is_table-columns ) TIMES.
      APPEND zcl_sqlite_value=>null( ) TO rt_values.
    ENDDO.

* PRIMARY KEY values come first, in PRIMARY KEY order.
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

* Remaining columns follow in table definition order.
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

  METHOD find_conflicts.
    DATA ls_row TYPE ty_memory_row.
    DATA ls_index TYPE zcl_sqlite_schema=>ty_index.
    DATA ls_conflict TYPE ty_conflict.
    DATA lt_candidate_key TYPE zcl_sqlite_record=>ty_values.
    DATA lt_existing_key TYPE zcl_sqlite_record=>ty_values.
    DATA lt_collations TYPE string_table.
    DATA lo_candidate TYPE REF TO zcl_sqlite_value.
    DATA lo_existing TYPE REF TO zcl_sqlite_value.
    DATA lv_collation TYPE string.
    DATA lv_match TYPE abap_bool.
    DATA lt_candidate_pk TYPE zcl_sqlite_record=>ty_values.
    DATA lt_existing_pk TYPE zcl_sqlite_record=>ty_values.
    DATA lt_pk_collations TYPE string_table.

    IF is_table-without_rowid = abap_true.
      lt_candidate_pk = primary_key_values(
        is_table  = is_table
        it_values = it_values ).
      lt_pk_collations = primary_key_collations( is_table ).
      LOOP AT it_rows INTO ls_row.
        IF iv_ignore_rowid <> 0 AND ls_row-rowid = iv_ignore_rowid.
          CONTINUE.
        ENDIF.
        lt_existing_pk = primary_key_values(
          is_table  = is_table
          it_values = ls_row-values ).
        lv_match = abap_true.
        LOOP AT lt_candidate_pk INTO lo_candidate.
          READ TABLE lt_existing_pk INTO lo_existing INDEX sy-tabix.
          READ TABLE lt_pk_collations INTO lv_collation INDEX sy-tabix.
          IF lo_candidate->is_null( ) = abap_true
              OR lo_existing->is_null( ) = abap_true
              OR zcl_sqlite_expr_eval=>compare_values(
                   io_left      = lo_candidate
                   io_right     = lo_existing
                   iv_collation = lv_collation ) <> 0.
            lv_match = abap_false.
            EXIT.
          ENDIF.
        ENDLOOP.
        IF lv_match = abap_true.
          CLEAR ls_conflict.
          ls_conflict-rowid = ls_row-rowid.
          ls_conflict-is_pk = abap_true.
          ls_conflict-constraint_text = |UNIQUE constraint failed: | &&
            wr_pk_constraint_text( is_table ).
          APPEND ls_conflict TO rt_conflicts.
        ENDIF.
      ENDLOOP.
    ELSE.
      LOOP AT it_rows INTO ls_row.
        IF iv_ignore_rowid <> 0 AND ls_row-rowid = iv_ignore_rowid.
          CONTINUE.
        ENDIF.
        IF ls_row-rowid = iv_rowid.
          CLEAR ls_conflict.
          ls_conflict-rowid = ls_row-rowid.
          ls_conflict-is_rowid = abap_true.
          ls_conflict-constraint_text = |UNIQUE constraint failed: | &&
            primary_key_constraint_text( is_table ).
          APPEND ls_conflict TO rt_conflicts.
        ENDIF.
      ENDLOOP.
    ENDIF.

    LOOP AT is_table-indexes INTO ls_index.
      IF ls_index-is_unique = abap_false OR ls_index-rootpage <= 0.
        CONTINUE.
      ENDIF.
      lt_candidate_key = index_key(
        is_table  = is_table
        is_index  = ls_index
        it_values = it_values
        iv_rowid  = iv_rowid ).
      lt_collations = index_collations(
        is_table = is_table
        is_index = ls_index ).

      LOOP AT it_rows INTO ls_row.
        IF iv_ignore_rowid <> 0 AND ls_row-rowid = iv_ignore_rowid.
          CONTINUE.
        ENDIF.
        lt_existing_key = index_key(
          is_table  = is_table
          is_index  = ls_index
          it_values = ls_row-values
          iv_rowid  = ls_row-rowid ).

        lv_match = abap_true.
        LOOP AT lt_candidate_key INTO lo_candidate.
          IF sy-tabix > lines( ls_index-columns ).
            EXIT.
          ENDIF.
          READ TABLE lt_existing_key INTO lo_existing INDEX sy-tabix.
          IF lo_candidate->is_null( ) = abap_true
              OR lo_existing->is_null( ) = abap_true.
            lv_match = abap_false.
            EXIT.
          ENDIF.
          READ TABLE lt_collations INTO lv_collation INDEX sy-tabix.
          IF zcl_sqlite_expr_eval=>compare_values(
               io_left      = lo_candidate
               io_right     = lo_existing
               iv_collation = lv_collation ) <> 0.
            lv_match = abap_false.
            EXIT.
          ENDIF.
        ENDLOOP.

        IF lv_match = abap_true.
          CLEAR ls_conflict.
          ls_conflict-rowid = ls_row-rowid.
          ls_conflict-index_name = ls_index-name.
          ls_conflict-constraint_text = |UNIQUE constraint failed: | &&
            unique_constraint_text(
              is_table = is_table
              is_index = ls_index ).
          APPEND ls_conflict TO rt_conflicts.
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.

  METHOD target_matches.
    DATA ls_index TYPE zcl_sqlite_schema=>ty_index.
    DATA ls_index_column TYPE zcl_sqlite_schema=>ty_index_column.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lo_target TYPE REF TO zcl_sqlite_ast_indexed_column.
    DATA lv_name TYPE string.
    DATA lv_pk_name TYPE string.
    DATA lv_found TYPE abap_bool.

    IF lines( it_target_columns ) = 0.
      rv_match = abap_true.
      RETURN.
    ENDIF.

    IF is_conflict-is_pk = abap_true.
      IF lines( it_target_columns ) <> lines( is_table-pk_columns ).
        RETURN.
      ENDIF.
      LOOP AT it_target_columns INTO lo_target.
        lv_name = to_upper( lo_target->get_name( ) ).
        lv_found = abap_false.
        LOOP AT is_table-pk_columns INTO lv_pk_name.
          IF to_upper( lv_pk_name ) = to_upper( lv_name ).
            lv_found = abap_true.
            EXIT.
          ENDIF.
        ENDLOOP.
        IF lv_found = abap_false.
          RETURN.
        ENDIF.
      ENDLOOP.
      rv_match = abap_true.
      RETURN.
    ENDIF.

    IF is_conflict-is_rowid = abap_true.
      IF lines( it_target_columns ) <> 1.
        RETURN.
      ENDIF.
      READ TABLE it_target_columns INTO lo_target INDEX 1.
      lv_name = to_upper( lo_target->get_name( ) ).
      IF lv_name = 'ROWID' OR lv_name = '_ROWID_' OR lv_name = 'OID'.
        rv_match = abap_true.
        RETURN.
      ENDIF.
      LOOP AT is_table-columns INTO ls_column.
        IF ls_column-rowid_alias = abap_true
            AND to_upper( ls_column-name ) = lv_name.
          rv_match = abap_true.
          RETURN.
        ENDIF.
      ENDLOOP.
      RETURN.
    ENDIF.

    READ TABLE is_table-indexes INTO ls_index
      WITH KEY name = is_conflict-index_name.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    IF lines( it_target_columns ) <> lines( ls_index-columns ).
      RETURN.
    ENDIF.
    LOOP AT it_target_columns INTO lo_target.
      lv_name = to_upper( lo_target->get_name( ) ).
      lv_found = abap_false.
      LOOP AT ls_index-columns INTO ls_index_column.
        IF to_upper( ls_index_column-name ) = lv_name.
          lv_found = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF lv_found = abap_false.
        RETURN.
      ENDIF.
    ENDLOOP.
    rv_match = abap_true.
  ENDMETHOD.

  METHOD matching_upsert.
    DATA lo_upsert TYPE REF TO zcl_sqlite_ast_upsert.
    DATA ls_conflict TYPE ty_conflict.
    DATA ls_row TYPE ty_memory_row.
    DATA lv_index TYPE i.
    DATA lo_context TYPE REF TO zcl_sqlite_row.
    DATA lo_value TYPE REF TO zcl_sqlite_value.

    LOOP AT it_upserts INTO lo_upsert.
      LOOP AT it_conflicts INTO ls_conflict.
        IF target_matches(
             is_table          = is_table
             is_conflict       = ls_conflict
             it_target_columns = lo_upsert->get_target_columns( ) ) = abap_false.
          CONTINUE.
        ENDIF.
        IF lo_upsert->get_target_where( ) IS BOUND.
          lv_index = find_memory_row(
            it_rows  = it_rows
            iv_rowid = ls_conflict-rowid ).
          IF lv_index = 0.
            CONTINUE.
          ENDIF.
          ls_row = it_rows[ lv_index ].
          lo_context = row_context(
            is_table      = is_table
            iv_table_name = is_table-name
            it_values     = ls_row-values
            iv_rowid      = ls_row-rowid ).
          lo_value = zcl_sqlite_expr_eval=>evaluate(
            io_expression = lo_upsert->get_target_where( )
            io_context    = lo_context ).
          IF zcl_sqlite_expr_eval=>is_true( lo_value ) = abap_false.
            CONTINUE.
          ENDIF.
        ENDIF.
        ro_upsert = lo_upsert.
        RETURN.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.

  METHOD upsert_context.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA lo_value TYPE REF TO zcl_sqlite_value.

    ro_context = row_context(
      is_table      = is_table
      iv_table_name = is_table-name
      it_values     = it_old_values
      iv_rowid      = iv_rowid ).
    LOOP AT is_table-columns INTO ls_column.
      READ TABLE it_excluded INTO lo_value INDEX sy-tabix.
      IF sy-subrc <> 0.
        lo_value = zcl_sqlite_value=>null( ).
      ENDIF.
      ro_context->add_cell(
        iv_name       = ls_column-name
        iv_table_name = 'excluded'
        io_value      = lo_value
        iv_collation  = ls_column-collation
        iv_hidden     = abap_true ).
    ENDLOOP.
  ENDMETHOD.

  METHOD prepare_returning.
    DATA ls_column TYPE zcl_sqlite_schema=>ty_column.
    DATA ls_from_column TYPE zcl_sqlite_join=>ty_column.
    DATA lt_table_columns TYPE ty_from_columns.
    DATA ls_project TYPE zcl_sqlite_project=>ty_column.

    LOOP AT is_table-columns INTO ls_column.
      ls_from_column-name = ls_column-name.
      ls_from_column-table_name = is_table-name.
      ls_from_column-collation = ls_column-collation.
      APPEND ls_from_column TO lt_table_columns.
    ENDLOOP.

    et_columns = project_columns(
      it_result_columns = it_returning
      it_table_columns  = lt_table_columns ).
    LOOP AT et_columns INTO ls_project.
      APPEND ls_project-name TO es_result-columns.
    ENDLOOP.
  ENDMETHOD.

  METHOD add_returning_row.
    DATA lo_context TYPE REF TO zcl_sqlite_row.
    DATA ls_column TYPE zcl_sqlite_project=>ty_column.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA lt_row TYPE ty_row.

    lo_context = row_context(
      is_table      = is_table
      iv_table_name = is_table-name
      it_values     = it_values
      iv_rowid      = iv_rowid ).
    LOOP AT it_columns INTO ls_column.
      lo_value = zcl_sqlite_expr_eval=>evaluate(
        io_expression = ls_column-expression
        io_context    = lo_context ).
      APPEND lo_value TO lt_row.
    ENDLOOP.
    APPEND lt_row TO cs_result-rows.
  ENDMETHOD.

  METHOD add_returning_if_requested.
    IF lines( it_columns ) = 0.
      RETURN.
    ENDIF.
    add_returning_row(
      EXPORTING
        is_table   = is_table
        it_values  = it_values
        iv_rowid   = iv_rowid
        it_columns = it_columns
      CHANGING
        cs_result  = cs_result ).
  ENDMETHOD.

  METHOD max_memory_rowid.
    DATA ls_row TYPE ty_memory_row.

    ev_have_max = abap_false.
    ev_max_rowid = 0.
    LOOP AT it_rows INTO ls_row.
      IF ev_have_max = abap_false OR ls_row-rowid > ev_max_rowid.
        ev_max_rowid = ls_row-rowid.
        ev_have_max = abap_true.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD find_memory_row.
    DATA ls_row TYPE ty_memory_row.

    LOOP AT it_rows INTO ls_row.
      IF ls_row-rowid = iv_rowid.
        rv_index = sy-tabix.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD remove_conflict_rows.
    DATA ls_conflict TYPE ty_conflict.

    LOOP AT it_conflicts INTO ls_conflict.
      DELETE ct_rows WHERE rowid = ls_conflict-rowid.
    ENDLOOP.
  ENDMETHOD.

  METHOD normalized_sql.
    DATA lv_length TYPE i.
    DATA lv_char TYPE string.

    rv_sql = iv_sql.
    lv_length = strlen( rv_sql ).
    WHILE lv_length > 0.
      lv_char = substring(
        val = rv_sql
        off = lv_length - 1
        len = 1 ).
      IF lv_char <> ';' AND lv_char <> ' '.
        EXIT.
      ENDIF.
      lv_length = lv_length - 1.
    ENDWHILE.

    IF lv_length < strlen( rv_sql ).
      rv_sql = substring(
        val = rv_sql
        off = 0
        len = lv_length ).
    ENDIF.
  ENDMETHOD.

  METHOD plan_dump.
    DATA lo_statement TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_select    TYPE REF TO zcl_sqlite_ast_select.
    DATA lo_planner   TYPE REF TO zcl_sqlite_planner.

    check_open( ).
    lo_statement = zcl_sqlite_parser=>parse_statement( iv_sql ).
    IF lo_statement IS NOT INSTANCE OF zcl_sqlite_ast_select.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING iv_message = 'only SELECT statements are supported'.
    ENDIF.
    lo_select ?= lo_statement.

    lo_planner = NEW zcl_sqlite_planner(
      io_schema = mo_schema
      it_from   = lo_select->get_from( )
      io_where  = lo_select->get_where( ) ).
    rv_plan = lo_planner->dump( ).
  ENDMETHOD.

  METHOD resolve_order_terms.
    DATA lo_order_by      TYPE REF TO zcl_sqlite_ast_order_by.
    DATA lo_expression    TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_literal       TYPE REF TO zcl_sqlite_ast_literal.
    DATA lo_name          TYPE REF TO zcl_sqlite_ast_name.
    DATA lo_value         TYPE REF TO zcl_sqlite_value.
    DATA ls_term          TYPE zcl_sqlite_sort=>ty_term.
    DATA ls_project       TYPE zcl_sqlite_project=>ty_column.
    DATA lv_position      TYPE i.
    DATA lv_index         TYPE i.
    DATA lv_hidden        TYPE i.
    DATA lv_collation     TYPE string.
    DATA lv_literal_value TYPE int8.

    rs_result-columns = it_project_columns.
    LOOP AT it_order_by INTO lo_order_by.
      CLEAR ls_term.
      lo_expression = lo_order_by->get_expression( ).
      lv_position = 0.

      IF lo_expression IS INSTANCE OF zcl_sqlite_ast_literal.
        lo_literal ?= lo_expression.
        IF lo_literal->get_kind( ) = 'INTEGER'.
          lo_value = zcl_sqlite_expr_eval=>evaluate( lo_expression ).
          lv_literal_value = zcl_sqlite_expr_eval=>value_to_integer( lo_value ).
          IF lv_literal_value < 1 OR lv_literal_value > iv_visible_count.
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING iv_message = 'ORDER BY term out of range'.
          ENDIF.
          lv_position = lv_literal_value.
        ENDIF.
      ENDIF.

      IF lv_position = 0 AND lo_expression IS INSTANCE OF zcl_sqlite_ast_name.
        lo_name ?= lo_expression.
        IF lo_name->get_kind( ) = zcl_sqlite_ast_name=>c_column.
          lv_index = 1.
          LOOP AT rs_result-columns INTO ls_project.
            IF lv_index > iv_visible_count.
              EXIT.
            ENDIF.
            IF to_upper( ls_project-name ) = to_upper( lo_name->get_text( ) ).
              lv_position = lv_index.
              EXIT.
            ENDIF.
            lv_index = lv_index + 1.
          ENDLOOP.
        ENDIF.
      ENDIF.

      lv_collation = expression_collation(
        io_expression    = lo_expression
        it_table_columns = it_table_columns ).
      IF lv_position = 0.
        lv_hidden = lv_hidden + 1.
        ls_project-expression = lo_expression.
        ls_project-name = |__order_{ lv_hidden }|.
        ls_project-collation = lv_collation.
        APPEND ls_project TO rs_result-columns.
        lv_position = lines( rs_result-columns ).
      ELSE.
        READ TABLE rs_result-columns INTO ls_project INDEX lv_position.
        IF sy-subrc = 0.
          lv_collation = ls_project-collation.
          IF lv_collation IS INITIAL.
            lv_collation = expression_collation(
              io_expression    = ls_project-expression
              it_table_columns = it_table_columns ).
          ENDIF.
        ENDIF.
      ENDIF.

      IF lv_collation IS INITIAL.
        lv_collation = 'BINARY'.
      ENDIF.
      ls_term-position = lv_position.
      ls_term-direction = lo_order_by->get_direction( ).
      IF ls_term-direction IS INITIAL.
        ls_term-direction = 'ASC'.
      ENDIF.
      ls_term-nulls = lo_order_by->get_nulls( ).
      IF ls_term-nulls IS INITIAL.
        IF ls_term-direction = 'DESC'.
          ls_term-nulls = 'LAST'.
        ELSE.
          ls_term-nulls = 'FIRST'.
        ENDIF.
      ENDIF.
      ls_term-collation = lv_collation.
      APPEND ls_term TO rs_result-terms.
    ENDLOOP.
  ENDMETHOD.

  METHOD resolve_group_by.
    DATA lo_expression    TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_literal       TYPE REF TO zcl_sqlite_ast_literal.
    DATA lo_name          TYPE REF TO zcl_sqlite_ast_name.
    DATA lo_value         TYPE REF TO zcl_sqlite_value.
    DATA ls_project       TYPE zcl_sqlite_project=>ty_column.
    DATA lv_position      TYPE i.
    DATA lv_index         TYPE i.
    DATA lv_literal_value TYPE int8.

    LOOP AT it_group_by INTO lo_expression.
      lv_position = 0.

      IF lo_expression IS INSTANCE OF zcl_sqlite_ast_literal.
        lo_literal ?= lo_expression.
        IF lo_literal->get_kind( ) = 'INTEGER'.
          lo_value = zcl_sqlite_expr_eval=>evaluate( lo_expression ).
          lv_literal_value = zcl_sqlite_expr_eval=>value_to_integer( lo_value ).
          IF lv_literal_value < 1 OR lv_literal_value > iv_visible_count.
            RAISE EXCEPTION TYPE zcx_sqlite_error
              EXPORTING iv_message = 'GROUP BY term out of range'.
          ENDIF.
          lv_position = lv_literal_value.
        ENDIF.
      ENDIF.

      IF lv_position = 0 AND lo_expression IS INSTANCE OF zcl_sqlite_ast_name.
        lo_name ?= lo_expression.
        IF lo_name->get_kind( ) = zcl_sqlite_ast_name=>c_column.
          lv_index = 1.
          LOOP AT it_project_columns INTO ls_project.
            IF lv_index > iv_visible_count.
              EXIT.
            ENDIF.
            IF to_upper( ls_project-name ) = to_upper( lo_name->get_text( ) ).
              lv_position = lv_index.
              EXIT.
            ENDIF.
            lv_index = lv_index + 1.
          ENDLOOP.
        ENDIF.
      ENDIF.

      IF lv_position > 0.
        READ TABLE it_project_columns INTO ls_project INDEX lv_position.
        APPEND ls_project-expression TO rt_expressions.
      ELSE.
        APPEND lo_expression TO rt_expressions.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD build_from_list.
    DATA lo_item    TYPE REF TO zcl_sqlite_ast_node.
    DATA ls_right   TYPE ty_from_plan.

    READ TABLE it_from INTO lo_item INDEX 1.
    IF sy-subrc = 0.
      rs_plan = build_from(
        io_item    = lo_item
        io_planner = io_planner
        io_outer   = io_outer ).
    ENDIF.

    LOOP AT it_from INTO lo_item FROM 2.
      ls_right = build_from(
        io_item    = lo_item
        io_planner = io_planner
        io_outer   = io_outer ).
      rs_plan = combine_plans(
        is_left      = rs_plan
        is_right     = ls_right
        iv_join_type = 'CROSS JOIN' ).
    ENDLOOP.
  ENDMETHOD.

  METHOD build_from.
    DATA lo_table_ref    TYPE REF TO zcl_sqlite_ast_table_ref.
    DATA lo_join         TYPE REF TO zcl_sqlite_ast_join.
    DATA lo_subquery_ref TYPE REF TO zcl_sqlite_ast_subquery_ref.

    IF io_item IS INSTANCE OF zcl_sqlite_ast_table_ref.
      lo_table_ref ?= io_item.
      rs_plan = build_table(
        io_table_ref = lo_table_ref
        io_planner   = io_planner
        io_outer     = io_outer ).
    ELSEIF io_item IS INSTANCE OF zcl_sqlite_ast_join.
      lo_join ?= io_item.
      rs_plan = build_join(
        io_join    = lo_join
        io_planner = io_planner
        io_outer   = io_outer ).
    ELSEIF io_item IS INSTANCE OF zcl_sqlite_ast_subquery_ref.
      lo_subquery_ref ?= io_item.
      rs_plan = build_subquery(
        io_subquery_ref = lo_subquery_ref
        io_outer        = io_outer ).
    ELSE.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING iv_message = 'unsupported FROM item'.
    ENDIF.
  ENDMETHOD.

  METHOD build_subquery.
    DATA rs_result  TYPE ty_result.
    DATA ls_column  TYPE zcl_sqlite_join=>ty_column.
    DATA lv_alias   TYPE string.
    DATA lv_name    TYPE string.

    IF is_query_statement( io_subquery_ref->get_statement( ) ) = abap_false.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING iv_message = 'unsupported subquery in FROM'.
    ENDIF.

    rs_result = query_any(
      io_statement = io_subquery_ref->get_statement( )
      io_outer     = io_outer ).
    lv_alias = io_subquery_ref->get_alias( ).

    LOOP AT rs_result-columns INTO lv_name.
      ls_column-name = lv_name.
      ls_column-table_name = lv_alias.
      ls_column-hidden = abap_false.
      APPEND ls_column TO rs_plan-columns.
    ENDLOOP.

    rs_plan-operator = NEW zcl_sqlite_row_source(
      it_columns = rs_plan-columns
      it_rows    = rs_result-rows
      io_outer   = io_outer ).
  ENDMETHOD.

  METHOD build_table.
    DATA ls_table        TYPE zcl_sqlite_schema=>ty_table.
    DATA ls_table_column TYPE zcl_sqlite_schema=>ty_column.
    DATA ls_from_column  TYPE zcl_sqlite_join=>ty_column.
    DATA ls_view         TYPE zcl_sqlite_schema=>ty_view.
    DATA ls_access       TYPE zcl_sqlite_planner=>ty_plan.
    DATA ls_cte          TYPE ty_cte_scope.
    DATA lv_table_name   TYPE string.
    DATA lv_name         TYPE string.
    DATA lv_cte_index    TYPE i.

    lv_name = io_table_ref->get_name( ).
    lv_cte_index = find_cte_index( lv_name ).
    IF lv_cte_index > 0.
      ensure_cte( lv_name ).
      lv_cte_index = find_cte_index( lv_name ).
      READ TABLE mt_cte_scope INTO ls_cte INDEX lv_cte_index.

      lv_table_name = io_table_ref->get_alias( ).
      IF lv_table_name IS INITIAL.
        lv_table_name = ls_cte-name.
      ENDIF.
      LOOP AT ls_cte-columns INTO lv_name.
        ls_from_column-name = lv_name.
        ls_from_column-table_name = lv_table_name.
        ls_from_column-hidden = abap_false.
        APPEND ls_from_column TO rs_plan-columns.
      ENDLOOP.

      rs_plan-operator = NEW zcl_sqlite_row_source(
        it_columns = rs_plan-columns
        it_rows    = ls_cte-rows
        io_outer   = io_outer ).
      RETURN.
    ENDIF.

    lv_name = strip_schema_name( io_table_ref->get_name( ) ).
    ls_table = mo_schema->table( lv_name ).
    IF ls_table-name IS INITIAL.
      ls_view = mo_schema->view( lv_name ).
      IF ls_view-name IS NOT INITIAL.
        rs_plan = build_view(
          io_table_ref = io_table_ref
          is_view      = ls_view
          io_outer     = io_outer ).
        RETURN.
      ENDIF.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING iv_message = |no such table: { io_table_ref->get_name( ) }|.
    ENDIF.

    lv_table_name = io_table_ref->get_alias( ).
    IF lv_table_name IS INITIAL.
      lv_table_name = ls_table-name.
    ENDIF.

    ls_access = io_planner->plan_for(
      iv_table_name = ls_table-name
      iv_alias      = lv_table_name ).

    rs_plan-operator = NEW zcl_sqlite_table_scan(
      io_pager = mo_pager
      is_table = ls_table
      iv_alias = io_table_ref->get_alias( )
      is_plan  = ls_access
      io_outer = io_outer ).

    LOOP AT ls_table-columns INTO ls_table_column.
      ls_from_column-name = ls_table_column-name.
      ls_from_column-table_name = lv_table_name.
      ls_from_column-collation = ls_table_column-collation.
      ls_from_column-hidden = abap_false.
      APPEND ls_from_column TO rs_plan-columns.
    ENDLOOP.
  ENDMETHOD.

  METHOD build_view.
    DATA lo_error        TYPE REF TO zcx_sqlite_error.
    DATA rs_result       TYPE ty_result.
    DATA ls_column       TYPE zcl_sqlite_join=>ty_column.
    DATA lt_view_columns TYPE zcl_sqlite_ast_create_view=>ty_columns.
    DATA lt_base_names   TYPE zcl_sqlite_ast_node=>ty_names.
    DATA lv_view_name    TYPE string.
    DATA lv_alias        TYPE string.
    DATA lv_name         TYPE string.
    DATA lv_base         TYPE string.
    DATA lv_previous     TYPE string.
    DATA lv_occurrence   TYPE i.
    DATA lv_cycle        TYPE abap_bool.

    lv_view_name = is_view-name.
    lv_alias = io_table_ref->get_alias( ).
    IF lv_alias IS INITIAL.
      lv_alias = lv_view_name.
    ENDIF.
    lt_view_columns = is_view-columns.

    LOOP AT mt_view_stack INTO lv_previous.
      IF to_upper( lv_previous ) = to_upper( lv_view_name ).
        lv_cycle = abap_true.
        EXIT.
      ENDIF.
    ENDLOOP.
    IF lv_cycle = abap_true.
      RAISE EXCEPTION TYPE zcx_sqlite_error
        EXPORTING
          iv_code    = zcx_sqlite_error=>sqlite_error
          iv_message = |view { lv_view_name } is circularly defined|.
    ENDIF.

    APPEND lv_view_name TO mt_view_stack.
    TRY.
        IF is_query_statement( is_view-statement ) = abap_false.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING iv_message = |unsupported view definition: { lv_view_name }|.
        ENDIF.
        rs_result = query_any( is_view-statement ).

        IF lines( lt_view_columns ) > 0
            AND lines( lt_view_columns ) <> lines( rs_result-columns ).
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING
              iv_code    = zcx_sqlite_error=>sqlite_error
              iv_message = |expected { lines( lt_view_columns ) } columns for |
                        && |'{ lv_view_name }' but got { lines( rs_result-columns ) }|.
        ENDIF.

        LOOP AT rs_result-columns INTO lv_name.
          IF lines( lt_view_columns ) > 0.
            READ TABLE lt_view_columns INTO lv_base INDEX sy-tabix.
            lv_name = lv_base.
          ELSE.
            lv_base = lv_name.
            lv_occurrence = 0.
            LOOP AT lt_base_names INTO lv_previous.
              IF lv_previous = lv_base.
                lv_occurrence = lv_occurrence + 1.
              ENDIF.
            ENDLOOP.
            APPEND lv_base TO lt_base_names.
            IF lv_occurrence > 0.
              lv_name = |{ lv_base }:{ lv_occurrence }|.
            ENDIF.
          ENDIF.

          ls_column-name = lv_name.
          ls_column-table_name = lv_alias.
          ls_column-hidden = abap_false.
          APPEND ls_column TO rs_plan-columns.
        ENDLOOP.

        rs_plan-operator = NEW zcl_sqlite_row_source(
          it_columns = rs_plan-columns
          it_rows    = rs_result-rows
          io_outer   = io_outer ).
        DELETE mt_view_stack INDEX lines( mt_view_stack ).
      CATCH zcx_sqlite_error INTO lo_error.
        DELETE mt_view_stack INDEX lines( mt_view_stack ).
        RAISE EXCEPTION lo_error.
    ENDTRY.
  ENDMETHOD.

  METHOD build_join.
    DATA ls_left      TYPE ty_from_plan.
    DATA ls_right     TYPE ty_from_plan.
    DATA lt_using     TYPE zcl_sqlite_join=>ty_names.
    DATA lv_join_type TYPE string.

    ls_left = build_from(
      io_item    = io_join->get_left( )
      io_planner = io_planner
      io_outer   = io_outer ).
    ls_right = build_from(
      io_item    = io_join->get_right( )
      io_planner = io_planner
      io_outer   = io_outer ).
    lv_join_type = io_join->get_join_type( ).

    IF io_join->is_natural( ) = abap_true.
      lt_using = natural_columns(
        is_left  = ls_left
        is_right = ls_right ).
    ELSE.
      lt_using = io_join->get_using( ).
    ENDIF.

    rs_plan = combine_plans(
      is_left      = ls_left
      is_right     = ls_right
      iv_join_type = lv_join_type
      io_on        = io_join->get_on( )
      it_using     = lt_using ).
  ENDMETHOD.

  METHOD combine_plans.
    DATA lt_right_columns TYPE ty_from_columns.
    DATA lt_hidden_columns TYPE ty_from_columns.
    DATA ls_right_column  TYPE zcl_sqlite_join=>ty_column.
    DATA lv_name          TYPE string.
    DATA lv_hidden        TYPE abap_bool.

    lt_right_columns = is_right-columns.

    IF lines( it_using ) > 0.
      validate_using(
        is_left  = is_left
        is_right = is_right
        it_using = it_using ).
      LOOP AT lt_right_columns INTO ls_right_column.
        lv_hidden = ls_right_column-hidden.
        LOOP AT it_using INTO lv_name.
          IF to_upper( ls_right_column-name ) = to_upper( lv_name ).
            lv_hidden = abap_true.
            EXIT.
          ENDIF.
        ENDLOOP.
        IF lv_hidden = abap_true.
          ls_right_column-hidden = abap_true.
        ENDIF.
        APPEND ls_right_column TO lt_hidden_columns.
      ENDLOOP.
      lt_right_columns = lt_hidden_columns.
    ENDIF.

    rs_plan-columns = is_left-columns.
    APPEND LINES OF lt_right_columns TO rs_plan-columns.

    rs_plan-operator = NEW zcl_sqlite_join(
      io_left          = is_left-operator
      io_right         = is_right-operator
      iv_join_type     = iv_join_type
      io_on            = io_on
      it_using         = it_using
      it_right_columns = lt_right_columns ).
  ENDMETHOD.

  METHOD natural_columns.
    DATA ls_left      TYPE zcl_sqlite_join=>ty_column.
    DATA ls_right     TYPE zcl_sqlite_join=>ty_column.
    DATA lv_existing  TYPE string.

    LOOP AT is_left-columns INTO ls_left.
      IF ls_left-hidden = abap_true.
        CONTINUE.
      ENDIF.
      LOOP AT is_right-columns INTO ls_right.
        IF ls_right-hidden = abap_true.
          CONTINUE.
        ENDIF.
        IF to_upper( ls_left-name ) <> to_upper( ls_right-name ).
          CONTINUE.
        ENDIF.
        LOOP AT rt_names INTO lv_existing.
          IF to_upper( lv_existing ) = to_upper( ls_left-name ).
            EXIT.
          ENDIF.
        ENDLOOP.
        IF sy-subrc <> 0.
          APPEND ls_left-name TO rt_names.
        ENDIF.
        EXIT.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.

  METHOD validate_using.
    DATA ls_column TYPE zcl_sqlite_join=>ty_column.
    DATA lv_name   TYPE string.
    DATA lv_found  TYPE abap_bool.

    LOOP AT it_using INTO lv_name.
      CLEAR lv_found.
      LOOP AT is_left-columns INTO ls_column.
        IF to_upper( ls_column-name ) = to_upper( lv_name ).
          lv_found = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF lv_found = abap_false.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING iv_message = |cannot join using column { lv_name } - column not present in both tables|.
      ENDIF.

      CLEAR lv_found.
      LOOP AT is_right-columns INTO ls_column.
        IF to_upper( ls_column-name ) = to_upper( lv_name ).
          lv_found = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF lv_found = abap_false.
        RAISE EXCEPTION TYPE zcx_sqlite_error
          EXPORTING iv_message = |cannot join using column { lv_name } - column not present in both tables|.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD project_columns.
    DATA lo_result_column TYPE REF TO zcl_sqlite_ast_result_column.
    DATA lo_name          TYPE REF TO zcl_sqlite_ast_name.
    DATA lo_expression    TYPE REF TO zcl_sqlite_ast_node.
    DATA ls_from_column   TYPE zcl_sqlite_join=>ty_column.
    DATA ls_project_column TYPE zcl_sqlite_project=>ty_column.
    DATA lv_alias         TYPE string.
    DATA lv_qualifier     TYPE string.
    DATA lv_found         TYPE abap_bool.

    LOOP AT it_result_columns INTO lo_result_column.
      lo_expression = lo_result_column->get_expression( ).
      IF is_star( lo_expression ) = abap_true.
        IF lines( it_table_columns ) = 0.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING iv_message = 'star requires a table'.
        ENDIF.
        lv_qualifier = star_qualifier( lo_expression ).
        CLEAR lv_found.
        LOOP AT it_table_columns INTO ls_from_column.
          IF lv_qualifier IS INITIAL.
            IF ls_from_column-hidden = abap_true.
              CONTINUE.
            ENDIF.
          ELSEIF to_upper( ls_from_column-table_name ) <> to_upper( lv_qualifier ).
            CONTINUE.
          ENDIF.
          lv_found = abap_true.
          IF ls_from_column-table_name IS INITIAL.
            ls_project_column-expression = NEW zcl_sqlite_ast_name(
              iv_kind = zcl_sqlite_ast_name=>c_column
              iv_text = ls_from_column-name ).
          ELSE.
            ls_project_column-expression = NEW zcl_sqlite_ast_name(
              iv_kind = zcl_sqlite_ast_name=>c_column
              iv_text = |{ ls_from_column-table_name }.{ ls_from_column-name }| ).
          ENDIF.
          ls_project_column-name = ls_from_column-name.
          ls_project_column-collation = ls_from_column-collation.
          APPEND ls_project_column TO rt_columns.
        ENDLOOP.
        IF lv_qualifier IS NOT INITIAL AND lv_found = abap_false.
          RAISE EXCEPTION TYPE zcx_sqlite_error
            EXPORTING iv_message = |no such table: { lv_qualifier }|.
        ENDIF.
        CONTINUE.
      ENDIF.

      ls_project_column-expression = lo_expression.
      ls_project_column-collation = expression_collation(
        io_expression    = lo_expression
        it_table_columns = it_table_columns ).
      lv_alias = lo_result_column->get_alias( ).
      IF lv_alias IS NOT INITIAL.
        ls_project_column-name = lv_alias.
      ELSEIF lo_expression IS INSTANCE OF zcl_sqlite_ast_name.
        lo_name ?= lo_expression.
        IF lo_name->get_kind( ) = zcl_sqlite_ast_name=>c_column.
          ls_project_column-name = simple_column_name( lo_name->get_text( ) ).
        ELSE.
          ls_project_column-name = lo_expression->dump( ).
        ENDIF.
      ELSE.
        ls_project_column-name = lo_expression->dump( ).
      ENDIF.
      APPEND ls_project_column TO rt_columns.
    ENDLOOP.
  ENDMETHOD.

  METHOD expression_collation.
    DATA lo_name TYPE REF TO zcl_sqlite_ast_name.

    rv_collation = zcl_sqlite_expr_eval=>collation_of_expression( io_expression ).
    IF rv_collation IS NOT INITIAL
        OR io_expression IS NOT INSTANCE OF zcl_sqlite_ast_name.
      RETURN.
    ENDIF.

    lo_name ?= io_expression.
    IF lo_name->get_kind( ) <> zcl_sqlite_ast_name=>c_column.
      RETURN.
    ENDIF.
    rv_collation = from_column_collation(
      it_columns = it_table_columns
      iv_name    = lo_name->get_text( ) ).
  ENDMETHOD.

  METHOD from_column_collation.
    DATA ls_column TYPE zcl_sqlite_join=>ty_column.
    DATA lv_name   TYPE string.
    DATA lv_matches TYPE i.

    LOOP AT it_columns INTO ls_column.
      IF to_upper( ls_column-name ) = to_upper( iv_name )
          OR ( ls_column-table_name IS NOT INITIAL
            AND to_upper( |{ ls_column-table_name }.{ ls_column-name }| ) = to_upper( iv_name ) ).
        IF lv_matches = 0.
          rv_collation = ls_column-collation.
        ENDIF.
        lv_matches = lv_matches + 1.
      ENDIF.
    ENDLOOP.

    IF lv_matches <> 1.
      CLEAR rv_collation.
    ENDIF.
  ENDMETHOD.

  METHOD star_qualifier.
    DATA lo_name   TYPE REF TO zcl_sqlite_ast_name.
    DATA lv_text   TYPE string.
    DATA lv_length TYPE i.

    IF io_expression IS NOT INSTANCE OF zcl_sqlite_ast_name.
      RETURN.
    ENDIF.
    lo_name ?= io_expression.
    IF lo_name->get_kind( ) <> zcl_sqlite_ast_name=>c_column.
      RETURN.
    ENDIF.
    lv_text = lo_name->get_text( ).
    lv_length = strlen( lv_text ).
    IF lv_length >= 2
        AND substring( val = lv_text
                       off = lv_length - 2
                       len = 2 ) = '.*'.
      rv_qualifier = substring( val = lv_text
                                off = 0
                                len = lv_length - 2 ).
    ENDIF.
  ENDMETHOD.

  METHOD is_star.
    DATA lo_name  TYPE REF TO zcl_sqlite_ast_name.
    DATA lv_text  TYPE string.
    DATA lv_length TYPE i.

    IF io_expression IS NOT INSTANCE OF zcl_sqlite_ast_name.
      RETURN.
    ENDIF.
    lo_name ?= io_expression.
    IF lo_name->get_kind( ) = zcl_sqlite_ast_name=>c_star.
      rv_star = abap_true.
      RETURN.
    ENDIF.
    IF lo_name->get_kind( ) = zcl_sqlite_ast_name=>c_column.
      lv_text = lo_name->get_text( ).
      lv_length = strlen( lv_text ).
      IF lv_length >= 2
          AND substring( val = lv_text
                         off = lv_length - 2
                         len = 2 ) = '.*'.
        rv_star = abap_true.
      ENDIF.
    ENDIF.
  ENDMETHOD.

  METHOD simple_column_name.
    DATA lv_index TYPE i.

    rv_name = iv_name.
    lv_index = strlen( iv_name ).
    WHILE lv_index > 0.
      lv_index = lv_index - 1.
      IF substring( val = iv_name
                    off = lv_index
                    len = 1 ) = '.'.
        rv_name = substring( val = iv_name
                             off = lv_index + 1 ).
        RETURN.
      ENDIF.
    ENDWHILE.
  ENDMETHOD.

ENDCLASS.
