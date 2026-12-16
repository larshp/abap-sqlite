* Evaluates SQL expressions that do not refer to rows or bound parameters.
* The semantics follow SQLite: three-valued logic, dynamic typing, the
* integer-to-real overflow rule and SQLite's text/number coercions.
CLASS zcl_sqlite_expr_eval DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    CLASS-METHODS evaluate
      IMPORTING io_expression   TYPE REF TO zcl_sqlite_ast_node
                io_context      TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS is_true
      IMPORTING io_value       TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(rv_true) TYPE abap_bool
      RAISING   zcx_sqlite_error.

    CLASS-METHODS evaluate_sql
      IMPORTING iv_sql          TYPE string
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS compare_values
      IMPORTING io_left           TYPE REF TO zcl_sqlite_value
                io_right          TYPE REF TO zcl_sqlite_value
                iv_collation      TYPE string DEFAULT 'BINARY'
      RETURNING VALUE(rv_compare) TYPE i
      RAISING   zcx_sqlite_error.

    CLASS-METHODS collation_of_expression
      IMPORTING io_expression       TYPE REF TO zcl_sqlite_ast_node
                io_context          TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(rv_collation) TYPE string
      RAISING   zcx_sqlite_error.

    CLASS-METHODS supported_collation
      IMPORTING iv_name        TYPE string
      RETURNING VALUE(rv_name) TYPE string
      RAISING   zcx_sqlite_error.

    CLASS-METHODS value_to_integer
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(rv_value) TYPE int8
      RAISING   zcx_sqlite_error.

    CLASS-METHODS is_aggregate_function
      IMPORTING iv_name             TYPE string
                iv_count            TYPE i
                iv_star             TYPE abap_bool
      RETURNING VALUE(rv_aggregate) TYPE abap_bool.

    CLASS-METHODS contains_aggregate
      IMPORTING io_expression       TYPE REF TO zcl_sqlite_ast_node
      RETURNING VALUE(rv_aggregate) TYPE abap_bool
      RAISING   zcx_sqlite_error.

    CLASS-METHODS validate_names
      IMPORTING io_expression TYPE REF TO zcl_sqlite_ast_node
                io_context    TYPE REF TO zif_sqlite_eval_context
      RAISING   zcx_sqlite_error.

    CLASS-METHODS value_to_aggregate_number
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS value_to_text
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS apply_affinity
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
                iv_type         TYPE string
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS set_subquery_runner
      IMPORTING io_runner TYPE REF TO zif_sqlite_subquery_runner OPTIONAL.

    CLASS-METHODS get_subquery_runner
      RETURNING VALUE(ro_runner) TYPE REF TO zif_sqlite_subquery_runner.

  PRIVATE SECTION.
    TYPES: BEGIN OF ty_integer_parse,
             value    TYPE int8,
             overflow TYPE abap_bool,
           END OF ty_integer_parse.

    TYPES: BEGIN OF ty_glob_class,
             matched TYPE abap_bool,
             valid   TYPE abap_bool,
             next    TYPE i,
           END OF ty_glob_class.

    TYPES ty_values TYPE STANDARD TABLE OF REF TO zcl_sqlite_value WITH DEFAULT KEY.

    TYPES: BEGIN OF ty_datetime,
             ijd         TYPE int8,
             valid_ijd   TYPE abap_bool,
             raw_seconds TYPE f,
             is_raw      TYPE abap_bool,
             use_subsec  TYPE abap_bool,
             ok          TYPE abap_bool,
           END OF ty_datetime.

    TYPES: BEGIN OF ty_date_parts,
             year        TYPE i,
             month       TYPE i,
             day         TYPE i,
             hour        TYPE i,
             minute      TYPE i,
             second      TYPE i,
             millisecond TYPE i,
           END OF ty_date_parts.

    TYPES: BEGIN OF ty_digit_parse,
             value       TYPE i,
             ok          TYPE abap_bool,
             next_offset TYPE i,
           END OF ty_digit_parse.

    TYPES: BEGIN OF ty_timezone_parse,
             ok          TYPE abap_bool,
             tz          TYPE i,
             next_offset TYPE i,
           END OF ty_timezone_parse.

    TYPES: BEGIN OF ty_printf_spec,
             flags         TYPE string,
             width         TYPE i,
             precision     TYPE i,
             has_precision TYPE abap_bool,
             conversion    TYPE string,
           END OF ty_printf_spec.

    TYPES: BEGIN OF ty_printf_parse,
             spec          TYPE ty_printf_spec,
             next_index    TYPE i,
             next_argument TYPE i,
           END OF ty_printf_parse.

    TYPES: BEGIN OF ty_printf_number,
             value      TYPE i,
             next_index TYPE i,
           END OF ty_printf_number.

    TYPES: BEGIN OF ty_real_digits,
             negative TYPE abap_bool,
             digits   TYPE string,
             exponent TYPE i,
             special  TYPE string,
           END OF ty_real_digits.

    TYPES: BEGIN OF ty_printf_round,
             digits   TYPE string,
             overflow TYPE abap_bool,
           END OF ty_printf_round.

    TYPES: BEGIN OF ty_division,
             quotient  TYPE string,
             remainder TYPE i,
           END OF ty_division.

    CLASS-DATA mo_subquery_runner TYPE REF TO zif_sqlite_subquery_runner.

    CLASS-METHODS evaluate_subquery
      IMPORTING io_subquery     TYPE REF TO zcl_sqlite_ast_subquery
                io_context      TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS evaluate_exists
      IMPORTING io_exists       TYPE REF TO zcl_sqlite_ast_exists
                io_context      TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS execute_subquery
      IMPORTING io_statement     TYPE REF TO zcl_sqlite_ast_node
                io_context       TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(rs_result) TYPE zif_sqlite_subquery_runner=>ty_result
      RAISING   zcx_sqlite_error.

    CLASS-METHODS contains_aggregate_in_function
      IMPORTING io_function         TYPE REF TO zcl_sqlite_ast_function
      RETURNING VALUE(rv_aggregate) TYPE abap_bool
      RAISING   zcx_sqlite_error.

    CLASS-METHODS contains_aggregate_in_case
      IMPORTING io_case             TYPE REF TO zcl_sqlite_ast_case
      RETURNING VALUE(rv_aggregate) TYPE abap_bool
      RAISING   zcx_sqlite_error.

    CLASS-METHODS contains_aggregate_in_in
      IMPORTING io_in               TYPE REF TO zcl_sqlite_ast_in
      RETURNING VALUE(rv_aggregate) TYPE abap_bool
      RAISING   zcx_sqlite_error.

    " ANORMALY: large int8 constant literals lose precision in the transpiler
    CONSTANTS c_max_integer TYPE int8 VALUE '9223372036854775807'.
    CONSTANTS c_min_integer TYPE int8 VALUE -9223372036854775808.
    CONSTANTS c_max_integer_text TYPE string VALUE '9223372036854775807'.
    CONSTANTS c_min_magnitude_text TYPE string VALUE '9223372036854775808'.
    CONSTANTS c_int_boundary TYPE f VALUE '9.223372036854775808E+18'.
    CONSTANTS c_int_min_boundary TYPE f VALUE '-9.223372036854775808E+18'.
    CONSTANTS c_max_real TYPE f VALUE '1.7976931348623157E+308'.
    CONSTANTS c_ten_pow_14 TYPE f VALUE '1.0E+14'.
    CONSTANTS c_half TYPE f VALUE '0.5'.
    CONSTANTS c_ms_per_day TYPE f VALUE '86400000.0'.
    CONSTANTS c_ms_per_second TYPE f VALUE '1000.0'.
    CONSTANTS c_max_raw_jd TYPE f VALUE '5373484.5'.
    CONSTANTS c_subsec_limit TYPE f VALUE '0.999'.
    CONSTANTS c_gregorian_offset TYPE f VALUE '32044.75'.
    CONSTANTS c_gregorian_cycle TYPE f VALUE '36524.25'.
    CONSTANTS c_julian_epoch_offset TYPE f VALUE '122.1'.
    CONSTANTS c_julian_year TYPE f VALUE '365.25'.
    CONSTANTS c_julian_month TYPE f VALUE '30.6001'.
    CONSTANTS c_scaled_limit TYPE int8 VALUE 1000000000000000.
    CONSTANTS c_scaled_limit_16 TYPE int8 VALUE 10000000000000000.
    CONSTANTS c_hex_digits TYPE string VALUE '0123456789abcdef'.
    CONSTANTS c_zero_byte TYPE xstring VALUE '00'.
    CONSTANTS c_max_printf_precision TYPE i VALUE 100.
    CONSTANTS c_max_blob_size TYPE int8 VALUE 100000000.
    CONSTANTS c_max_random_blob_size TYPE int8 VALUE 10000000.
    CONSTANTS c_max_ijd TYPE int8 VALUE 464269060799999.
    CONSTANTS c_unix_epoch_ijd TYPE int8 VALUE 210866760000000.
    CONSTANTS c_unix_epoch_ijd_f TYPE f VALUE '210866760000000.0'.
    CONSTANTS c_truth_null TYPE i VALUE -1.
    CONSTANTS c_truth_false TYPE i VALUE 0.
    CONSTANTS c_truth_true TYPE i VALUE 1.

    CLASS-METHODS evaluate_literal
      IMPORTING io_literal      TYPE REF TO zcl_sqlite_ast_literal
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS evaluate_unary
      IMPORTING io_unary        TYPE REF TO zcl_sqlite_ast_unary
                io_context      TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS evaluate_binary
      IMPORTING io_binary       TYPE REF TO zcl_sqlite_ast_binary
                io_context      TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS evaluate_case
      IMPORTING io_case         TYPE REF TO zcl_sqlite_ast_case
                io_context      TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS evaluate_cast
      IMPORTING io_cast         TYPE REF TO zcl_sqlite_ast_cast
                io_context      TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS evaluate_between
      IMPORTING io_between      TYPE REF TO zcl_sqlite_ast_between
                io_context      TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS evaluate_in
      IMPORTING io_in           TYPE REF TO zcl_sqlite_ast_in
                io_context      TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS evaluate_collate
      IMPORTING io_collate      TYPE REF TO zcl_sqlite_ast_collate
                io_context      TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS evaluate_name
      IMPORTING io_name         TYPE REF TO zcl_sqlite_ast_name
                io_context      TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS evaluate_function
      IMPORTING io_function     TYPE REF TO zcl_sqlite_ast_function
                io_context      TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS evaluate_arguments
      IMPORTING io_function      TYPE REF TO zcl_sqlite_ast_function
                io_context       TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(rt_values) TYPE ty_values
      RAISING   zcx_sqlite_error.

    CLASS-METHODS require_arity
      IMPORTING iv_name  TYPE string
                iv_count TYPE i
                iv_min   TYPE i
                iv_max   TYPE i
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_abs
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_length
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_case
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
                iv_upper        TYPE abap_bool
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_substr
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
                io_start        TYPE REF TO zcl_sqlite_value
                io_length       TYPE REF TO zcl_sqlite_value OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_trim
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
                io_characters   TYPE REF TO zcl_sqlite_value OPTIONAL
                iv_mode         TYPE string
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_replace
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
                io_pattern      TYPE REF TO zcl_sqlite_value
                io_replacement  TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_instr
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
                io_needle       TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_typeof
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_round
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
                io_digits       TYPE REF TO zcl_sqlite_value OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_hex
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_quote
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_minmax
      IMPORTING it_values       TYPE ty_values
                iv_min          TYPE abap_bool
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_random
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_printf
      IMPORTING it_values       TYPE ty_values
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_char
      IMPORTING it_values       TYPE ty_values
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_unicode
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_zeroblob
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_randomblob
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_like
      IMPORTING it_values       TYPE ty_values
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS function_glob
      IMPORTING it_values       TYPE ty_values
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS parse_printf_spec
      IMPORTING iv_format       TYPE string
                it_values       TYPE ty_values
                iv_index        TYPE i
                iv_argument     TYPE i
      RETURNING VALUE(rs_parse) TYPE ty_printf_parse
      RAISING   zcx_sqlite_error.

    CLASS-METHODS printf_parse_number
      IMPORTING iv_text         TYPE string
                iv_index        TYPE i
      RETURNING VALUE(rs_parse) TYPE ty_printf_number.

    CLASS-METHODS printf_value_at
      IMPORTING it_values       TYPE ty_values
                iv_index        TYPE i
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value.

    CLASS-METHODS format_printf_value
      IMPORTING io_value       TYPE REF TO zcl_sqlite_value
                is_spec        TYPE ty_printf_spec
      RETURNING VALUE(rv_text) TYPE string
      RAISING   zcx_sqlite_error.

    CLASS-METHODS printf_format_integer
      IMPORTING io_value       TYPE REF TO zcl_sqlite_value
                is_spec        TYPE ty_printf_spec
      RETURNING VALUE(rv_text) TYPE string
      RAISING   zcx_sqlite_error.

    CLASS-METHODS printf_format_real
      IMPORTING io_value       TYPE REF TO zcl_sqlite_value
                is_spec        TYPE ty_printf_spec
      RETURNING VALUE(rv_text) TYPE string
      RAISING   zcx_sqlite_error.

    CLASS-METHODS printf_format_text
      IMPORTING io_value       TYPE REF TO zcl_sqlite_value
                is_spec        TYPE ty_printf_spec
      RETURNING VALUE(rv_text) TYPE string
      RAISING   zcx_sqlite_error.

    CLASS-METHODS printf_pad
      IMPORTING iv_text        TYPE string
                is_spec        TYPE ty_printf_spec
                iv_numeric     TYPE abap_bool
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS printf_has_flag
      IMPORTING iv_flags      TYPE string
                iv_flag       TYPE string
      RETURNING VALUE(rv_has) TYPE abap_bool.

    CLASS-METHODS printf_unsigned_text
      IMPORTING iv_value       TYPE int8
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS printf_base_text
      IMPORTING iv_value       TYPE int8
                iv_base        TYPE i
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS printf_decimal_divide
      IMPORTING iv_value           TYPE string
                iv_divisor         TYPE i
      RETURNING VALUE(rs_division) TYPE ty_division.

    CLASS-METHODS printf_decimal_subtract
      IMPORTING iv_left        TYPE string
                iv_right       TYPE string
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS printf_decimal_increment
      IMPORTING iv_value       TYPE string
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS printf_decimal_multiply
      IMPORTING iv_value       TYPE string
                iv_multiplier  TYPE i
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS printf_group_digits
      IMPORTING iv_text        TYPE string
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS printf_hex_digit
      IMPORTING iv_value       TYPE i
      RETURNING VALUE(rv_char) TYPE string.

    CLASS-METHODS printf_format_fixed
      IMPORTING iv_value       TYPE f
                iv_precision   TYPE i
                is_spec        TYPE ty_printf_spec
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS printf_format_scientific
      IMPORTING iv_value       TYPE f
                iv_precision   TYPE i
                is_spec        TYPE ty_printf_spec
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS printf_format_general
      IMPORTING iv_value       TYPE f
                iv_precision   TYPE i
                is_spec        TYPE ty_printf_spec
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS printf_round_digits
      IMPORTING iv_digits       TYPE string
                iv_keep         TYPE i
      RETURNING VALUE(rs_round) TYPE ty_printf_round.

    CLASS-METHODS real_to_significant_digits
      IMPORTING iv_value         TYPE f
                iv_digits        TYPE i
      RETURNING VALUE(rs_digits) TYPE ty_real_digits.

    CLASS-METHODS utf8_encode_codepoint
      IMPORTING iv_code        TYPE int8
      RETURNING VALUE(rv_data) TYPE xstring.

    CLASS-METHODS utf8_first_codepoint
      IMPORTING iv_data        TYPE xstring
      RETURNING VALUE(rv_code) TYPE int8.

    CLASS-METHODS byte_xstring
      IMPORTING iv_value       TYPE int8
      RETURNING VALUE(rv_data) TYPE xstring.

    CLASS-METHODS zero_bytes
      IMPORTING iv_count       TYPE i
      RETURNING VALUE(rv_data) TYPE xstring.

    CLASS-METHODS nul_text
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS space_string
      IMPORTING iv_count       TYPE i
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS evaluate_datetime_function
      IMPORTING it_values       TYPE ty_values
                iv_kind         TYPE string
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS evaluate_strftime
      IMPORTING it_values       TYPE ty_values
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS parse_datetime_value
      IMPORTING io_value           TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(rs_datetime) TYPE ty_datetime.

    CLASS-METHODS parse_date_or_time
      IMPORTING iv_text            TYPE string
      RETURNING VALUE(rs_datetime) TYPE ty_datetime.

    CLASS-METHODS parse_date_text
      IMPORTING iv_text            TYPE string
                iv_offset          TYPE i
      RETURNING VALUE(rs_datetime) TYPE ty_datetime.

    CLASS-METHODS parse_time_text
      IMPORTING iv_text            TYPE string
                iv_offset          TYPE i
                iv_has_date        TYPE abap_bool
                iv_year            TYPE i DEFAULT 2000
                iv_month           TYPE i DEFAULT 1
                iv_day             TYPE i DEFAULT 1
      RETURNING VALUE(rs_datetime) TYPE ty_datetime.

    CLASS-METHODS parse_timezone
      IMPORTING iv_text         TYPE string
                iv_offset       TYPE i
      RETURNING VALUE(rs_parse) TYPE ty_timezone_parse.

    CLASS-METHODS apply_modifier
      IMPORTING iv_modifier        TYPE string
                iv_index           TYPE i
                is_datetime        TYPE ty_datetime
      RETURNING VALUE(rs_datetime) TYPE ty_datetime.

    CLASS-METHODS apply_calendar_modifier
      IMPORTING iv_modifier        TYPE string
                is_datetime        TYPE ty_datetime
      RETURNING VALUE(rs_datetime) TYPE ty_datetime.

    CLASS-METHODS apply_unit_modifier
      IMPORTING iv_modifier        TYPE string
                is_datetime        TYPE ty_datetime
      RETURNING VALUE(rs_datetime) TYPE ty_datetime.

    CLASS-METHODS parse_digits
      IMPORTING iv_text         TYPE string
                iv_offset       TYPE i
                iv_count        TYPE i
                iv_min          TYPE i
                iv_max          TYPE i
      RETURNING VALUE(rs_parse) TYPE ty_digit_parse.

    CLASS-METHODS text_char
      IMPORTING iv_text        TYPE string
                iv_offset      TYPE i
      RETURNING VALUE(rv_char) TYPE string.

    CLASS-METHODS is_digit_char
      IMPORTING iv_char         TYPE string
      RETURNING VALUE(rv_digit) TYPE abap_bool.

    CLASS-METHODS make_ijd
      IMPORTING iv_year       TYPE i
                iv_month      TYPE i
                iv_day        TYPE i
                iv_hour       TYPE i
                iv_minute     TYPE i
                iv_second     TYPE f
                iv_tz         TYPE i DEFAULT 0
      RETURNING VALUE(rv_ijd) TYPE int8.

    CLASS-METHODS parts_from_ijd
      IMPORTING iv_ijd          TYPE int8
      RETURNING VALUE(rs_parts) TYPE ty_date_parts.

    CLASS-METHODS days_of_month
      IMPORTING iv_year        TYPE i
                iv_month       TYPE i
      RETURNING VALUE(rv_days) TYPE i.

    CLASS-METHODS valid_ijd
      IMPORTING iv_ijd          TYPE int8
      RETURNING VALUE(rv_valid) TYPE abap_bool.

    CLASS-METHODS days_after_jan01
      IMPORTING iv_ijd         TYPE int8
      RETURNING VALUE(rv_days) TYPE i.

    CLASS-METHODS days_after_monday
      IMPORTING iv_ijd         TYPE int8
      RETURNING VALUE(rv_days) TYPE i.

    CLASS-METHODS days_after_sunday
      IMPORTING iv_ijd         TYPE int8
      RETURNING VALUE(rv_days) TYPE i.

    CLASS-METHODS current_datetime
      RETURNING VALUE(rs_datetime) TYPE ty_datetime.

    CLASS-METHODS format_date_value
      IMPORTING is_datetime    TYPE ty_datetime
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS format_time_value
      IMPORTING is_datetime    TYPE ty_datetime
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS format_datetime_value
      IMPORTING is_datetime    TYPE ty_datetime
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS format_strftime
      IMPORTING iv_format       TYPE string
                is_datetime     TYPE ty_datetime
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value.

    CLASS-METHODS format_year_text
      IMPORTING iv_year        TYPE i
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS pad_integer
      IMPORTING iv_value       TYPE i
                iv_width       TYPE i
                iv_pad         TYPE string DEFAULT '0'
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS format_unix_subsec
      IMPORTING iv_milliseconds TYPE int8
      RETURNING VALUE(rv_text)  TYPE string.

    CLASS-METHODS evaluate_like
      IMPORTING io_like         TYPE REF TO zcl_sqlite_ast_like
                io_context      TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS collation_of
      IMPORTING io_expression       TYPE REF TO zcl_sqlite_ast_node
      RETURNING VALUE(rv_collation) TYPE string
      RAISING   zcx_sqlite_error.

    CLASS-METHODS collation_of_context
      IMPORTING io_expression       TYPE REF TO zcl_sqlite_ast_node
                io_context          TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(rv_collation) TYPE string
      RAISING   zcx_sqlite_error.

    CLASS-METHODS effective_collation
      IMPORTING io_left             TYPE REF TO zcl_sqlite_ast_node
                io_right            TYPE REF TO zcl_sqlite_ast_node
                io_context          TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(rv_collation) TYPE string
      RAISING   zcx_sqlite_error.

    CLASS-METHODS evaluate_logic
      IMPORTING iv_operator     TYPE string
                io_left         TYPE REF TO zcl_sqlite_ast_node
                io_right        TYPE REF TO zcl_sqlite_ast_node
                io_context      TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS evaluate_comparison
      IMPORTING iv_operator     TYPE string
                io_left         TYPE REF TO zcl_sqlite_ast_node
                io_right        TYPE REF TO zcl_sqlite_ast_node
                io_context      TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS evaluate_is
      IMPORTING iv_operator     TYPE string
                io_left         TYPE REF TO zcl_sqlite_ast_node
                io_right        TYPE REF TO zcl_sqlite_ast_node
                io_context      TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS evaluate_arithmetic
      IMPORTING iv_operator     TYPE string
                io_left         TYPE REF TO zcl_sqlite_ast_node
                io_right        TYPE REF TO zcl_sqlite_ast_node
                io_context      TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS evaluate_bitwise
      IMPORTING iv_operator     TYPE string
                io_left         TYPE REF TO zcl_sqlite_ast_node
                io_right        TYPE REF TO zcl_sqlite_ast_node
                io_context      TYPE REF TO zif_sqlite_eval_context OPTIONAL
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS numeric_value
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS truth_value
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(rv_truth) TYPE i
      RAISING   zcx_sqlite_error.

    CLASS-METHODS integer_of
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(rv_value) TYPE int8
      RAISING   zcx_sqlite_error.

    CLASS-METHODS real_of
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(rv_value) TYPE f.

    CLASS-METHODS compare_non_null
      IMPORTING io_left           TYPE REF TO zcl_sqlite_value
                io_right          TYPE REF TO zcl_sqlite_value
                iv_collation      TYPE string DEFAULT 'BINARY'
      RETURNING VALUE(rv_compare) TYPE i
      RAISING   zcx_sqlite_error.

    CLASS-METHODS collated_text
      IMPORTING iv_text        TYPE string
                iv_collation   TYPE string
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS like_match
      IMPORTING iv_text         TYPE string
                iv_pattern      TYPE string
                iv_escape       TYPE string
      RETURNING VALUE(rv_match) TYPE abap_bool.

    CLASS-METHODS glob_match
      IMPORTING iv_text         TYPE string
                iv_pattern      TYPE string
      RETURNING VALUE(rv_match) TYPE abap_bool.

    CLASS-METHODS glob_class_matches
      IMPORTING iv_pattern       TYPE string
                iv_start         TYPE i
                iv_char          TYPE string
      RETURNING VALUE(rs_result) TYPE ty_glob_class.

    CLASS-METHODS compare_int_real
      IMPORTING iv_integer        TYPE int8
                iv_real           TYPE f
      RETURNING VALUE(rv_compare) TYPE i.

    CLASS-METHODS compare_bytes
      IMPORTING iv_left           TYPE xstring
                iv_right          TYPE xstring
      RETURNING VALUE(rv_compare) TYPE i.

    CLASS-METHODS value_rank
      IMPORTING io_value       TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(rv_rank) TYPE i
      RAISING   zcx_sqlite_error.

    CLASS-METHODS cast_value
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
                iv_type         TYPE string
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS cast_to_integer
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS cast_to_real
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS cast_to_text
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS cast_to_blob
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS cast_to_numeric
      IMPORTING io_value        TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value
      RAISING   zcx_sqlite_error.

    CLASS-METHODS text_to_arithmetic
      IMPORTING iv_text         TYPE string
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value.

    CLASS-METHODS text_to_numeric
      IMPORTING iv_text         TYPE string
      RETURNING VALUE(ro_value) TYPE REF TO zcl_sqlite_value.

    CLASS-METHODS text_to_integer
      IMPORTING iv_text         TYPE string
      RETURNING VALUE(rv_value) TYPE int8.

    CLASS-METHODS text_to_real
      IMPORTING iv_text         TYPE string
      RETURNING VALUE(rv_value) TYPE f.

    CLASS-METHODS integer_from_text
      IMPORTING iv_text         TYPE string
      RETURNING VALUE(rs_value) TYPE ty_integer_parse.

    CLASS-METHODS real_from_text
      IMPORTING iv_text         TYPE string
      RETURNING VALUE(rv_value) TYPE f.

    CLASS-METHODS numeric_prefix_end
      IMPORTING iv_text       TYPE string
      RETURNING VALUE(rv_end) TYPE i.

    CLASS-METHODS is_full_numeric_text
      IMPORTING iv_text        TYPE string
      RETURNING VALUE(rv_full) TYPE abap_bool.

    CLASS-METHODS integer_prefix_end
      IMPORTING iv_text       TYPE string
      RETURNING VALUE(rv_end) TYPE i.

    CLASS-METHODS is_integer_text
      IMPORTING iv_text          TYPE string
      RETURNING VALUE(rv_result) TYPE abap_bool.

    CLASS-METHODS is_space_char
      IMPORTING iv_char          TYPE string
      RETURNING VALUE(rv_result) TYPE abap_bool.

    CLASS-METHODS ascii_lower_char
      IMPORTING iv_char        TYPE string
      RETURNING VALUE(rv_char) TYPE string.

    CLASS-METHODS ascii_lower
      IMPORTING iv_text        TYPE string
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS ascii_upper_char
      IMPORTING iv_char        TYPE string
      RETURNING VALUE(rv_char) TYPE string.

    CLASS-METHODS ascii_upper
      IMPORTING iv_text        TYPE string
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS text_char_length
      IMPORTING iv_text          TYPE string
      RETURNING VALUE(rv_length) TYPE i
      RAISING   zcx_sqlite_error.

    CLASS-METHODS text_char_substring
      IMPORTING iv_text        TYPE string
                iv_offset      TYPE i
                iv_length      TYPE i
      RETURNING VALUE(rv_text) TYPE string
      RAISING   zcx_sqlite_error.

    CLASS-METHODS text_contains_char
      IMPORTING iv_text         TYPE string
                iv_char         TYPE string
      RETURNING VALUE(rv_found) TYPE abap_bool
      RAISING   zcx_sqlite_error.

    CLASS-METHODS text_index_of
      IMPORTING iv_text         TYPE string
                iv_needle       TYPE string
      RETURNING VALUE(rv_index) TYPE i
      RAISING   zcx_sqlite_error.

    CLASS-METHODS bytes_index_of
      IMPORTING iv_text         TYPE xstring
                iv_needle       TYPE xstring
      RETURNING VALUE(rv_index) TYPE i.

    CLASS-METHODS data_to_hex
      IMPORTING iv_data        TYPE xstring
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS quote_text
      IMPORTING iv_text        TYPE string
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS round_real
      IMPORTING iv_value        TYPE f
                iv_digits       TYPE i
      RETURNING VALUE(rv_value) TYPE f.

    CLASS-METHODS rtrim_spaces
      IMPORTING iv_text        TYPE string
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS bool_to_int
      IMPORTING iv_value        TYPE abap_bool
      RETURNING VALUE(rv_value) TYPE i.

    CLASS-METHODS blob_as_text
      IMPORTING io_value       TYPE REF TO zcl_sqlite_value
      RETURNING VALUE(rv_text) TYPE string
      RAISING   zcx_sqlite_error.

    CLASS-METHODS integer_to_text
      IMPORTING iv_value       TYPE int8
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS real_to_text
      IMPORTING iv_value       TYPE f
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS real_to_text_precision
      IMPORTING iv_value       TYPE f
                iv_digits      TYPE i
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS strip_trailing_zeros
      IMPORTING iv_text        TYPE string
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS format_real_scientific
      IMPORTING iv_digits      TYPE string
                iv_exp         TYPE i
                iv_sign        TYPE string
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS format_real_fixed
      IMPORTING iv_digits      TYPE string
                iv_exp         TYPE i
                iv_sign        TYPE string
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS zero_string
      IMPORTING iv_count       TYPE i
      RETURNING VALUE(rv_text) TYPE string.

    CLASS-METHODS power_of_ten
      IMPORTING iv_exponent     TYPE i
      RETURNING VALUE(rv_value) TYPE f.

    CLASS-METHODS add_overflow
      IMPORTING iv_left            TYPE int8
                iv_right           TYPE int8
      RETURNING VALUE(rv_overflow) TYPE abap_bool.

    CLASS-METHODS sub_overflow
      IMPORTING iv_left            TYPE int8
                iv_right           TYPE int8
      RETURNING VALUE(rv_overflow) TYPE abap_bool.

    CLASS-METHODS mul_overflow
      IMPORTING iv_left            TYPE int8
                iv_right           TYPE int8
      RETURNING VALUE(rv_overflow) TYPE abap_bool.

    CLASS-METHODS real_to_integer
      IMPORTING iv_value        TYPE f
      RETURNING VALUE(rv_value) TYPE int8.

    CLASS-METHODS integer_divide
      IMPORTING iv_left         TYPE int8
                iv_right        TYPE int8
      RETURNING VALUE(rv_value) TYPE int8.

    CLASS-METHODS integer_modulo
      IMPORTING iv_left         TYPE int8
                iv_right        TYPE int8
      RETURNING VALUE(rv_value) TYPE int8.

    CLASS-METHODS truncate_real
      IMPORTING iv_value        TYPE f
      RETURNING VALUE(rv_value) TYPE f.

    CLASS-METHODS int8_to_bytes
      IMPORTING iv_value       TYPE int8
      RETURNING VALUE(rv_data) TYPE xstring.

    CLASS-METHODS bytes_to_int8
      IMPORTING iv_data         TYPE xstring
      RETURNING VALUE(rv_value) TYPE int8.

    CLASS-METHODS bitwise_not
      IMPORTING iv_value        TYPE int8
      RETURNING VALUE(rv_value) TYPE int8.

    CLASS-METHODS bit_shift_left
      IMPORTING iv_value        TYPE int8
                iv_shift        TYPE int8
      RETURNING VALUE(rv_value) TYPE int8.

    CLASS-METHODS bit_shift_right
      IMPORTING iv_value        TYPE int8
                iv_shift        TYPE int8
      RETURNING VALUE(rv_value) TYPE int8.

    CLASS-METHODS raise_error
      IMPORTING iv_message TYPE string
      RAISING   zcx_sqlite_error.

ENDCLASS.


CLASS zcl_sqlite_expr_eval IMPLEMENTATION.

  METHOD set_subquery_runner.
    mo_subquery_runner = io_runner.
  ENDMETHOD.

  METHOD get_subquery_runner.
    ro_runner = mo_subquery_runner.
  ENDMETHOD.

  METHOD evaluate.
    DATA lo_literal  TYPE REF TO zcl_sqlite_ast_literal.
    DATA lo_unary    TYPE REF TO zcl_sqlite_ast_unary.
    DATA lo_binary   TYPE REF TO zcl_sqlite_ast_binary.
    DATA lo_case     TYPE REF TO zcl_sqlite_ast_case.
    DATA lo_cast     TYPE REF TO zcl_sqlite_ast_cast.
    DATA lo_between  TYPE REF TO zcl_sqlite_ast_between.
    DATA lo_in       TYPE REF TO zcl_sqlite_ast_in.
    DATA lo_collate  TYPE REF TO zcl_sqlite_ast_collate.
    DATA lo_name     TYPE REF TO zcl_sqlite_ast_name.
    DATA lo_function TYPE REF TO zcl_sqlite_ast_function.
    DATA lo_like     TYPE REF TO zcl_sqlite_ast_like.
    DATA lo_subquery TYPE REF TO zcl_sqlite_ast_subquery.
    DATA lo_exists   TYPE REF TO zcl_sqlite_ast_exists.

    IF io_expression IS NOT BOUND.
      raise_error( 'expression is not bound' ).
    ENDIF.

    IF io_expression IS INSTANCE OF zcl_sqlite_ast_literal.
      lo_literal ?= io_expression.
      ro_value = evaluate_literal( lo_literal ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_unary.
      lo_unary ?= io_expression.
      ro_value = evaluate_unary( io_unary   = lo_unary
                                 io_context = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_binary.
      lo_binary ?= io_expression.
      ro_value = evaluate_binary( io_binary  = lo_binary
                                  io_context = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_case.
      lo_case ?= io_expression.
      ro_value = evaluate_case( io_case    = lo_case
                                io_context = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_cast.
      lo_cast ?= io_expression.
      ro_value = evaluate_cast( io_cast    = lo_cast
                                io_context = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_between.
      lo_between ?= io_expression.
      ro_value = evaluate_between( io_between = lo_between
                                   io_context = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_in.
      lo_in ?= io_expression.
      ro_value = evaluate_in( io_in      = lo_in
                              io_context = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_collate.
      lo_collate ?= io_expression.
      ro_value = evaluate_collate( io_collate = lo_collate
                                   io_context = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_name.
      lo_name ?= io_expression.
      ro_value = evaluate_name( io_name    = lo_name
                                io_context = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_function.
      lo_function ?= io_expression.
      ro_value = evaluate_function( io_function = lo_function
                                    io_context  = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_like.
      lo_like ?= io_expression.
      ro_value = evaluate_like( io_like    = lo_like
                                io_context = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_subquery.
      lo_subquery ?= io_expression.
      ro_value = evaluate_subquery( io_subquery = lo_subquery
                                    io_context  = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_exists.
      lo_exists ?= io_expression.
      ro_value = evaluate_exists( io_exists  = lo_exists
                                  io_context = io_context ).
    ELSE.
      raise_error( 'unsupported expression' ).
    ENDIF.
  ENDMETHOD.

  METHOD evaluate_sql.
    DATA lo_statement TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_select    TYPE REF TO zcl_sqlite_ast_select.
    DATA lt_columns   TYPE zcl_sqlite_ast_select=>ty_columns.
    DATA lo_column    TYPE REF TO zcl_sqlite_ast_result_column.

    lo_statement = zcl_sqlite_parser=>parse_statement( iv_sql ).
    IF lo_statement IS NOT INSTANCE OF zcl_sqlite_ast_select.
      raise_error( 'expression evaluation requires a SELECT statement' ).
    ENDIF.

    lo_select ?= lo_statement.
    lt_columns = lo_select->get_columns( ).
    IF lines( lt_columns ) = 0.
      raise_error( 'SELECT statement has no result columns' ).
    ENDIF.

    READ TABLE lt_columns INTO lo_column INDEX 1.
    IF sy-subrc <> 0.
      raise_error( 'SELECT statement has no result columns' ).
    ENDIF.
    ro_value = evaluate( lo_column->get_expression( ) ).
  ENDMETHOD.

  METHOD is_true.
    rv_true = xsdbool( truth_value( io_value ) = c_truth_true ).
  ENDMETHOD.

  METHOD evaluate_literal.
    DATA lv_kind  TYPE string.
    DATA lv_text  TYPE string.
    DATA lv_hex   TYPE string.
    DATA lv_data  TYPE xstring.
    DATA lv_int   TYPE int8.
    DATA ls_parse TYPE ty_integer_parse.
    DATA lv_hour  TYPE string.

    lv_kind = io_literal->get_kind( ).
    lv_text = io_literal->get_value( ).

    CASE lv_kind.
      WHEN 'NULL'.
        ro_value = zcl_sqlite_value=>null( ).
      WHEN 'INTEGER'.
        IF strlen( lv_text ) >= 2
            AND ( substring( val = lv_text
                             len = 2 ) = '0x'
               OR substring( val = lv_text
                             len = 2 ) = '0X' ).
          lv_hex = substring( val = lv_text
                              off = 2 ).
          IF strlen( lv_hex ) > 16.
            raise_error( |hex literal too big: { lv_text }| ).
          ENDIF.
          WHILE strlen( lv_hex ) < 16.
            lv_hex = '0' && lv_hex.
          ENDWHILE.
          lv_data = lv_hex.
          lv_int = lv_data.
          ro_value = zcl_sqlite_value=>integer( lv_int ).
        ELSE.
          ls_parse = integer_from_text( lv_text ).
          IF ls_parse-overflow = abap_true.
            ro_value = zcl_sqlite_value=>real( real_from_text( lv_text ) ).
          ELSE.
            ro_value = zcl_sqlite_value=>integer( ls_parse-value ).
          ENDIF.
        ENDIF.
      WHEN 'REAL'.
        ro_value = zcl_sqlite_value=>real( real_from_text( lv_text ) ).
      WHEN 'STRING'.
        ro_value = zcl_sqlite_value=>text( lv_text ).
      WHEN 'BLOB'.
        lv_data = lv_text.
        ro_value = zcl_sqlite_value=>blob( lv_data ).
      WHEN 'CURRENT_DATE'.
        lv_text = sy-datum.
        CONDENSE lv_text.
        ro_value = zcl_sqlite_value=>text(
          |{ substring( val = lv_text
                        len = 4 ) }-| &&
          |{ substring( val = lv_text
                        off = 4
                        len = 2 ) }-| &&
          |{ substring( val = lv_text
                        off = 6
                        len = 2 ) }| ).
      WHEN 'CURRENT_TIME'.
        lv_text = sy-uzeit.
        CONDENSE lv_text.
        ro_value = zcl_sqlite_value=>text(
          |{ substring( val = lv_text
                        len = 2 ) }:| &&
          |{ substring( val = lv_text
                        off = 2
                        len = 2 ) }:| &&
          |{ substring( val = lv_text
                        off = 4
                        len = 2 ) }| ).
      WHEN 'CURRENT_TIMESTAMP'.
        lv_text = sy-datum.
        CONDENSE lv_text.
        lv_hour = sy-uzeit.
        CONDENSE lv_hour.
        ro_value = zcl_sqlite_value=>text(
          |{ substring( val = lv_text
                        len = 4 ) }-| &&
          |{ substring( val = lv_text
                        off = 4
                        len = 2 ) }-| &&
          |{ substring( val = lv_text
                        off = 6
                        len = 2 ) } | &&
          |{ substring( val = lv_hour
                        len = 2 ) }:| &&
          |{ substring( val = lv_hour
                        off = 2
                        len = 2 ) }:| &&
          |{ substring( val = lv_hour
                        off = 4
                        len = 2 ) }| ).
      WHEN OTHERS.
        raise_error( |unsupported literal { lv_kind }| ).
    ENDCASE.
  ENDMETHOD.

  METHOD evaluate_unary.
    DATA lv_operator TYPE string.
    DATA lo_value    TYPE REF TO zcl_sqlite_value.
    DATA lo_number   TYPE REF TO zcl_sqlite_value.
    DATA lo_literal  TYPE REF TO zcl_sqlite_ast_literal.
    DATA lv_text     TYPE string.
    DATA lv_truth    TYPE i.

    lv_operator = io_unary->get_operator( ).
    lo_value = evaluate(
      io_expression = io_unary->get_operand( )
      io_context    = io_context ).

    CASE lv_operator.
      WHEN '+'.
        ro_value = lo_value.
      WHEN '-'.
        IF io_unary->get_operand( ) IS INSTANCE OF zcl_sqlite_ast_literal.
          lo_literal ?= io_unary->get_operand( ).
          IF lo_literal->get_kind( ) = 'INTEGER'.
            lv_text = lo_literal->get_value( ).
            WHILE strlen( lv_text ) > 1
                AND substring( val = lv_text
                               len = 1 ) = '0'.
              lv_text = substring( val = lv_text
                                   off = 1 ).
            ENDWHILE.
            IF lv_text = '9223372036854775808'.
              ro_value = zcl_sqlite_value=>integer( c_min_integer ).
              RETURN.
            ENDIF.
          ENDIF.
        ENDIF.
        IF lo_value->is_null( ) = abap_true.
          ro_value = zcl_sqlite_value=>null( ).
          RETURN.
        ENDIF.
        lo_number = numeric_value( lo_value ).
        IF lo_number->value_type( ) = zcl_sqlite_value=>c_integer.
          IF lo_number->as_integer( ) = c_min_integer.
            ro_value = zcl_sqlite_value=>real( 0 - real_of( lo_number ) ).
          ELSE.
            ro_value = zcl_sqlite_value=>integer( 0 - lo_number->as_integer( ) ).
          ENDIF.
        ELSE.
          ro_value = zcl_sqlite_value=>real( 0 - lo_number->as_real( ) ).
        ENDIF.
      WHEN '~'.
        IF lo_value->is_null( ) = abap_true.
          ro_value = zcl_sqlite_value=>null( ).
        ELSE.
          ro_value = zcl_sqlite_value=>integer( bitwise_not( integer_of( lo_value ) ) ).
        ENDIF.
      WHEN 'NOT'.
        lv_truth = truth_value( lo_value ).
        CASE lv_truth.
          WHEN c_truth_null.
            ro_value = zcl_sqlite_value=>null( ).
          WHEN c_truth_true.
            ro_value = zcl_sqlite_value=>integer( 0 ).
          WHEN OTHERS.
            ro_value = zcl_sqlite_value=>integer( 1 ).
        ENDCASE.
      WHEN 'ISNULL'.
        IF lo_value->is_null( ) = abap_true.
          ro_value = zcl_sqlite_value=>integer( 1 ).
        ELSE.
          ro_value = zcl_sqlite_value=>integer( 0 ).
        ENDIF.
      WHEN 'NOTNULL'.
        IF lo_value->is_null( ) = abap_true.
          ro_value = zcl_sqlite_value=>integer( 0 ).
        ELSE.
          ro_value = zcl_sqlite_value=>integer( 1 ).
        ENDIF.
      WHEN OTHERS.
        raise_error( |unsupported unary operator { lv_operator }| ).
    ENDCASE.
  ENDMETHOD.

  METHOD evaluate_binary.
    DATA lv_operator TYPE string.

    lv_operator = io_binary->get_operator( ).

    CASE lv_operator.
      WHEN 'OR' OR 'AND'.
        ro_value = evaluate_logic(
          iv_operator = lv_operator
          io_left     = io_binary->get_left( )
          io_right    = io_binary->get_right( )
          io_context  = io_context ).
      WHEN '=' OR '==' OR '!=' OR '<>' OR '<' OR '<=' OR '>' OR '>='.
        ro_value = evaluate_comparison(
          iv_operator = lv_operator
          io_left     = io_binary->get_left( )
          io_right    = io_binary->get_right( )
          io_context  = io_context ).
      WHEN 'IS' OR 'IS NOT'.
        ro_value = evaluate_is(
          iv_operator = lv_operator
          io_left     = io_binary->get_left( )
          io_right    = io_binary->get_right( )
          io_context  = io_context ).
      WHEN '||'.
        ro_value = evaluate_comparison(
          iv_operator = lv_operator
          io_left     = io_binary->get_left( )
          io_right    = io_binary->get_right( )
          io_context  = io_context ).
      WHEN '+' OR '-' OR '*' OR '/' OR '%'.
        ro_value = evaluate_arithmetic(
          iv_operator = lv_operator
          io_left     = io_binary->get_left( )
          io_right    = io_binary->get_right( )
          io_context  = io_context ).
      WHEN '&' OR '|' OR '<<' OR '>>'.
        ro_value = evaluate_bitwise(
          iv_operator = lv_operator
          io_left     = io_binary->get_left( )
          io_right    = io_binary->get_right( )
          io_context  = io_context ).
      WHEN OTHERS.
        raise_error( |unsupported binary operator { lv_operator }| ).
    ENDCASE.
  ENDMETHOD.

  METHOD evaluate_logic.
    DATA lo_left  TYPE REF TO zcl_sqlite_value.
    DATA lo_right TYPE REF TO zcl_sqlite_value.
    DATA lv_left  TYPE int8.
    DATA lv_right TYPE int8.

    lo_left = evaluate( io_expression = io_left
                        io_context    = io_context ).
    lv_left = truth_value( lo_left ).

    IF iv_operator = 'AND'.
      IF lv_left = c_truth_false.
        ro_value = zcl_sqlite_value=>integer( 0 ).
        RETURN.
      ENDIF.
      lo_right = evaluate( io_expression = io_right
                           io_context    = io_context ).
      lv_right = truth_value( lo_right ).
      IF lv_left = c_truth_true.
        IF lv_right = c_truth_null.
          ro_value = zcl_sqlite_value=>null( ).
        ELSE.
          ro_value = zcl_sqlite_value=>integer( lv_right ).
        ENDIF.
      ELSEIF lv_right = c_truth_false.
        ro_value = zcl_sqlite_value=>integer( 0 ).
      ELSE.
        ro_value = zcl_sqlite_value=>null( ).

      ENDIF.
      RETURN.
    ENDIF.

    IF lv_left = c_truth_true.
      ro_value = zcl_sqlite_value=>integer( 1 ).
      RETURN.
    ENDIF.
    lo_right = evaluate( io_expression = io_right
                         io_context    = io_context ).
    lv_right = truth_value( lo_right ).
    IF lv_left = c_truth_false.
      IF lv_right = c_truth_null.
        ro_value = zcl_sqlite_value=>null( ).
      ELSE.
        ro_value = zcl_sqlite_value=>integer( lv_right ).
      ENDIF.
    ELSEIF lv_right = c_truth_true.
      ro_value = zcl_sqlite_value=>integer( 1 ).
    ELSE.
      ro_value = zcl_sqlite_value=>null( ).

    ENDIF.
  ENDMETHOD.

  METHOD evaluate_comparison.
    DATA lo_left  TYPE REF TO zcl_sqlite_value.
    DATA lo_right TYPE REF TO zcl_sqlite_value.
    DATA lv_compare TYPE i.
    DATA lv_collation TYPE string.
    DATA lv_result TYPE int8.

    lo_left = evaluate( io_expression = io_left
                        io_context    = io_context ).
    lo_right = evaluate( io_expression = io_right
                         io_context    = io_context ).

    IF iv_operator = '=' OR iv_operator = '==' OR iv_operator = '!='
        OR iv_operator = '<>' OR iv_operator = '<' OR iv_operator = '<='
        OR iv_operator = '>' OR iv_operator = '>='.
      IF lo_left->is_null( ) = abap_true OR lo_right->is_null( ) = abap_true.
        ro_value = zcl_sqlite_value=>null( ).
        RETURN.
      ENDIF.
      lv_collation = effective_collation(
        io_left    = io_left
        io_right   = io_right
        io_context = io_context ).
      lv_compare = compare_non_null(
        io_left      = lo_left
        io_right     = lo_right
        iv_collation = lv_collation ).
      CASE iv_operator.
        WHEN '=' OR '=='.
          lv_result = bool_to_int( boolc( lv_compare = 0 ) ).
        WHEN '!=' OR '<>'.
          lv_result = bool_to_int( boolc( lv_compare <> 0 ) ).
        WHEN '<'.
          lv_result = bool_to_int( boolc( lv_compare < 0 ) ).
        WHEN '<='.
          lv_result = bool_to_int( boolc( lv_compare <= 0 ) ).
        WHEN '>'.
          lv_result = bool_to_int( boolc( lv_compare > 0 ) ).
        WHEN '>='.
          lv_result = bool_to_int( boolc( lv_compare >= 0 ) ).
      ENDCASE.
      ro_value = zcl_sqlite_value=>integer( lv_result ).
      RETURN.
    ENDIF.

    IF iv_operator = '||'.
      IF lo_left->is_null( ) = abap_true OR lo_right->is_null( ) = abap_true.
        ro_value = zcl_sqlite_value=>null( ).
      ELSE.
        ro_value = zcl_sqlite_value=>text(
          cast_to_text( lo_left )->as_text( ) && cast_to_text( lo_right )->as_text( ) ).
      ENDIF.
      RETURN.
    ENDIF.

    raise_error( |unsupported comparison operator { iv_operator }| ).
  ENDMETHOD.

  METHOD evaluate_is.
    DATA lo_left  TYPE REF TO zcl_sqlite_value.
    DATA lo_right TYPE REF TO zcl_sqlite_value.
    DATA lv_collation TYPE string.
    DATA lv_result TYPE int8.

    lo_left = evaluate( io_expression = io_left
                        io_context    = io_context ).
    lo_right = evaluate( io_expression = io_right
                         io_context    = io_context ).

    IF lo_left->is_null( ) = abap_true AND lo_right->is_null( ) = abap_true.
      lv_result = 1.
    ELSEIF lo_left->is_null( ) = abap_true OR lo_right->is_null( ) = abap_true.
      lv_result = 0.
    ELSE.
      lv_collation = effective_collation(
        io_left    = io_left
        io_right   = io_right
        io_context = io_context ).
      lv_result = bool_to_int( boolc( compare_non_null(
        io_left      = lo_left
        io_right     = lo_right
        iv_collation = lv_collation ) = 0 ) ).
    ENDIF.

    IF iv_operator = 'IS NOT'.
      lv_result = 1 - lv_result.
    ENDIF.
    ro_value = zcl_sqlite_value=>integer( lv_result ).
  ENDMETHOD.

  METHOD evaluate_arithmetic.
    DATA lo_left       TYPE REF TO zcl_sqlite_value.
    DATA lo_right      TYPE REF TO zcl_sqlite_value.
    DATA lo_left_num   TYPE REF TO zcl_sqlite_value.
    DATA lo_right_num  TYPE REF TO zcl_sqlite_value.
    DATA lv_left_int   TYPE int8.
    DATA lv_right_int  TYPE int8.
    DATA lv_left_real  TYPE f.
    DATA lv_right_real TYPE f.
    DATA lv_result     TYPE f.
    DATA lv_int_result TYPE int8.
    DATA lv_real_result TYPE abap_bool.

    lo_left = evaluate( io_expression = io_left
                        io_context    = io_context ).
    lo_right = evaluate( io_expression = io_right
                         io_context    = io_context ).
    IF lo_left->is_null( ) = abap_true OR lo_right->is_null( ) = abap_true.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.

    lo_left_num = numeric_value( lo_left ).
    lo_right_num = numeric_value( lo_right ).
    lv_real_result = xsdbool( lo_left_num->value_type( ) = zcl_sqlite_value=>c_real
                         OR lo_right_num->value_type( ) = zcl_sqlite_value=>c_real ).

    IF lv_real_result = abap_true.
      lv_left_real = real_of( lo_left_num ).
      lv_right_real = real_of( lo_right_num ).
      CASE iv_operator.
        WHEN '+'.
          lv_result = lv_left_real + lv_right_real.
        WHEN '-'.
          lv_result = lv_left_real - lv_right_real.
        WHEN '*'.
          lv_result = lv_left_real * lv_right_real.
        WHEN '/'.
          IF lv_right_real = 0.
            ro_value = zcl_sqlite_value=>null( ).
            RETURN.
          ENDIF.
          lv_result = lv_left_real / lv_right_real.
        WHEN '%'.
          lv_left_int = integer_of( lo_left_num ).
          lv_right_int = integer_of( lo_right_num ).
          IF lv_right_int = 0.
            ro_value = zcl_sqlite_value=>null( ).
            RETURN.
          ENDIF.
          IF lv_left_int = c_min_integer AND lv_right_int = -1.
            lv_int_result = 0.
          ELSE.
            lv_int_result = integer_modulo( iv_left  = lv_left_int
                                            iv_right = lv_right_int ).
          ENDIF.
          ro_value = zcl_sqlite_value=>real( CONV f( lv_int_result ) ).
          RETURN.
        WHEN OTHERS.
          raise_error( |unsupported arithmetic operator { iv_operator }| ).
      ENDCASE.
      IF zcl_sqlite_bytes=>is_nan( lv_result ) = abap_true.
        ro_value = zcl_sqlite_value=>null( ).
      ELSE.
        ro_value = zcl_sqlite_value=>real( lv_result ).
      ENDIF.
      RETURN.
    ENDIF.

    lv_left_int = lo_left_num->as_integer( ).
    lv_right_int = lo_right_num->as_integer( ).

    CASE iv_operator.
      WHEN '+'.
        IF add_overflow( iv_left  = lv_left_int
                         iv_right = lv_right_int ) = abap_true.
          ro_value = zcl_sqlite_value=>real( real_of( lo_left_num ) + real_of( lo_right_num ) ).
        ELSE.
          ro_value = zcl_sqlite_value=>integer( lv_left_int + lv_right_int ).
        ENDIF.
      WHEN '-'.
        IF sub_overflow( iv_left  = lv_left_int
                         iv_right = lv_right_int ) = abap_true.
          ro_value = zcl_sqlite_value=>real( real_of( lo_left_num ) - real_of( lo_right_num ) ).
        ELSE.
          ro_value = zcl_sqlite_value=>integer( lv_left_int - lv_right_int ).
        ENDIF.
      WHEN '*'.
        IF mul_overflow( iv_left  = lv_left_int
                         iv_right = lv_right_int ) = abap_true.
          ro_value = zcl_sqlite_value=>real( real_of( lo_left_num ) * real_of( lo_right_num ) ).
        ELSE.
          ro_value = zcl_sqlite_value=>integer( lv_left_int * lv_right_int ).
        ENDIF.
      WHEN '/'.
        IF lv_right_int = 0.
          ro_value = zcl_sqlite_value=>null( ).
        ELSEIF lv_left_int = c_min_integer AND lv_right_int = -1.
          ro_value = zcl_sqlite_value=>real( real_of( lo_left_num ) / real_of( lo_right_num ) ).
        ELSE.
          ro_value = zcl_sqlite_value=>integer(
            integer_divide( iv_left  = lv_left_int
                            iv_right = lv_right_int ) ).
        ENDIF.
      WHEN '%'.
        IF lv_right_int = 0.
          ro_value = zcl_sqlite_value=>null( ).
        ELSEIF lv_left_int = c_min_integer AND lv_right_int = -1.
          ro_value = zcl_sqlite_value=>integer( 0 ).
        ELSE.
          ro_value = zcl_sqlite_value=>integer(
            integer_modulo( iv_left  = lv_left_int
                            iv_right = lv_right_int ) ).
        ENDIF.
      WHEN OTHERS.
        raise_error( |unsupported arithmetic operator { iv_operator }| ).
    ENDCASE.
  ENDMETHOD.

  METHOD evaluate_bitwise.
    DATA lo_left  TYPE REF TO zcl_sqlite_value.
    DATA lo_right TYPE REF TO zcl_sqlite_value.
    DATA lv_left  TYPE int8.
    DATA lv_right TYPE int8.
    DATA lv_data  TYPE xstring.
    DATA lv_shift TYPE int8.

    lo_left = evaluate( io_expression = io_left
                        io_context    = io_context ).
    lo_right = evaluate( io_expression = io_right
                         io_context    = io_context ).
    IF lo_left->is_null( ) = abap_true OR lo_right->is_null( ) = abap_true.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.

    lv_left = integer_of( lo_left ).
    lv_right = integer_of( lo_right ).

    CASE iv_operator.
      WHEN '&'.
        lv_data = int8_to_bytes( lv_left ) BIT-AND int8_to_bytes( lv_right ).
        ro_value = zcl_sqlite_value=>integer( bytes_to_int8( lv_data ) ).
      WHEN '|'.
        lv_data = int8_to_bytes( lv_left ) BIT-OR int8_to_bytes( lv_right ).
        ro_value = zcl_sqlite_value=>integer( bytes_to_int8( lv_data ) ).
      WHEN '<<'.
        IF lv_right < 0.
          IF lv_right < -64.
            lv_shift = 64.
          ELSE.
            lv_shift = 0 - lv_right.
          ENDIF.
          ro_value = zcl_sqlite_value=>integer( bit_shift_right( iv_value = lv_left
                                                                 iv_shift = lv_shift ) ).
        ELSE.
          ro_value = zcl_sqlite_value=>integer( bit_shift_left( iv_value = lv_left
                                                                iv_shift = lv_right ) ).
        ENDIF.
      WHEN '>>'.
        IF lv_right < 0.
          IF lv_right < -64.
            lv_shift = 64.
          ELSE.
            lv_shift = 0 - lv_right.
          ENDIF.
          ro_value = zcl_sqlite_value=>integer( bit_shift_left( iv_value = lv_left
                                                                iv_shift = lv_shift ) ).
        ELSE.
          ro_value = zcl_sqlite_value=>integer( bit_shift_right( iv_value = lv_left
                                                                 iv_shift = lv_right ) ).
        ENDIF.
      WHEN OTHERS.
        raise_error( |unsupported bitwise operator { iv_operator }| ).
    ENDCASE.
  ENDMETHOD.

  METHOD evaluate_between.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA lo_low   TYPE REF TO zcl_sqlite_value.
    DATA lo_high  TYPE REF TO zcl_sqlite_value.
    DATA lv_collation TYPE string.
    DATA lv_first TYPE i.
    DATA lv_second TYPE i.
    DATA lv_result TYPE int8.

    lo_value = evaluate(
      io_expression = io_between->get_expression( )
      io_context    = io_context ).
    lo_low = evaluate(
      io_expression = io_between->get_low( )
      io_context    = io_context ).

    IF lo_value->is_null( ) = abap_true OR lo_low->is_null( ) = abap_true.
      lv_first = c_truth_null.
    ELSE.
      lv_collation = effective_collation(
        io_left    = io_between->get_expression( )
        io_right   = io_between->get_low( )
        io_context = io_context ).
      lv_first = bool_to_int( boolc( compare_non_null(
        io_left      = lo_value
        io_right     = lo_low
        iv_collation = lv_collation ) >= 0 ) ).
    ENDIF.

    CASE lv_first.
      WHEN c_truth_false.
        lv_result = 0.
      WHEN c_truth_null.
        lv_result = c_truth_null.
      WHEN OTHERS.
        lo_high = evaluate(
          io_expression = io_between->get_high( )
          io_context    = io_context ).
        IF lo_high->is_null( ) = abap_true.
          lv_second = c_truth_null.
        ELSE.
          lv_collation = effective_collation(
            io_left    = io_between->get_expression( )
            io_right   = io_between->get_high( )
            io_context = io_context ).
          lv_second = bool_to_int( boolc( compare_non_null(
            io_left      = lo_value
            io_right     = lo_high
            iv_collation = lv_collation ) <= 0 ) ).
        ENDIF.
        lv_result = lv_second.
    ENDCASE.

    IF io_between->is_negated( ) = abap_true AND lv_result <> c_truth_null.
      lv_result = 1 - lv_result.
    ENDIF.

    IF lv_result = c_truth_null.
      ro_value = zcl_sqlite_value=>null( ).
    ELSE.
      ro_value = zcl_sqlite_value=>integer( lv_result ).
    ENDIF.
  ENDMETHOD.

  METHOD evaluate_subquery.
    DATA rs_result  TYPE zif_sqlite_subquery_runner=>ty_result.
    DATA lt_row     TYPE zcl_sqlite_record=>ty_values.
    DATA lo_value   TYPE REF TO zcl_sqlite_value.
    DATA lv_columns TYPE i.

    rs_result = execute_subquery(
      io_statement = io_subquery->get_statement( )
      io_context   = io_context ).

    lv_columns = lines( rs_result-columns ).
    IF lv_columns <> 1.
      raise_error( |sub-select returns { lv_columns } columns - expected 1| ).
    ENDIF.

    IF lines( rs_result-rows ) = 0.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.

    READ TABLE rs_result-rows INTO lt_row INDEX 1.
    READ TABLE lt_row INTO lo_value INDEX 1.
    IF sy-subrc <> 0 OR lo_value IS NOT BOUND.
      ro_value = zcl_sqlite_value=>null( ).
    ELSE.
      ro_value = lo_value.
    ENDIF.
  ENDMETHOD.

  METHOD evaluate_exists.
    DATA rs_result TYPE zif_sqlite_subquery_runner=>ty_result.

    rs_result = execute_subquery(
      io_statement = io_exists->get_statement( )
      io_context   = io_context ).

    IF lines( rs_result-rows ) > 0.
      ro_value = zcl_sqlite_value=>integer( 1 ).
    ELSE.
      ro_value = zcl_sqlite_value=>integer( 0 ).
    ENDIF.
  ENDMETHOD.

  METHOD execute_subquery.
    IF mo_subquery_runner IS NOT BOUND.
      raise_error( 'subqueries are not available in this context' ).
    ENDIF.

    rs_result = mo_subquery_runner->run(
      io_statement = io_statement
      io_outer     = io_context ).
  ENDMETHOD.

  METHOD evaluate_in.
    DATA lo_value     TYPE REF TO zcl_sqlite_value.
    DATA lo_candidate TYPE REF TO zcl_sqlite_value.
    DATA lo_expression TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_statement TYPE REF TO zcl_sqlite_ast_node.
    DATA lt_values    TYPE zcl_sqlite_ast_node=>ty_nodes.
    DATA lt_row       TYPE zcl_sqlite_record=>ty_values.
    DATA rs_result    TYPE zif_sqlite_subquery_runner=>ty_result.
    DATA lv_collation TYPE string.
    DATA lv_found     TYPE abap_bool.
    DATA lv_saw_null  TYPE abap_bool.
    DATA lv_result    TYPE int8.
    DATA lv_columns   TYPE i.

    lo_value = evaluate(
      io_expression = io_in->get_expression( )
      io_context    = io_context ).
    lv_collation = collation_of_context(
      io_expression = io_in->get_expression( )
      io_context    = io_context ).
    IF lv_collation IS INITIAL.
      lv_collation = 'BINARY'.
    ENDIF.

    lo_statement = io_in->get_select( ).
    IF lo_statement IS BOUND.
      rs_result = execute_subquery(
        io_statement = lo_statement
        io_context   = io_context ).
      lv_columns = lines( rs_result-columns ).
      IF lv_columns <> 1.
        raise_error( |sub-select returns { lv_columns } columns - expected 1| ).
      ENDIF.

      IF lo_value->is_null( ) = abap_false.
        LOOP AT rs_result-rows INTO lt_row.
          READ TABLE lt_row INTO lo_candidate INDEX 1.
          IF sy-subrc <> 0 OR lo_candidate IS NOT BOUND.
            lv_saw_null = abap_true.
            CONTINUE.
          ENDIF.
          IF lo_candidate->is_null( ) = abap_true.
            lv_saw_null = abap_true.
            CONTINUE.
          ENDIF.
          IF compare_non_null(
              io_left      = lo_value
              io_right     = lo_candidate
              iv_collation = lv_collation ) = 0.
            lv_found = abap_true.
            EXIT.
          ENDIF.
        ENDLOOP.
      ELSE.
        lv_saw_null = abap_true.
      ENDIF.
    ELSE.
      lt_values = io_in->get_values( ).

      IF lo_value->is_null( ) = abap_false.
        LOOP AT lt_values INTO lo_expression.
          lo_candidate = evaluate(
            io_expression = lo_expression
            io_context    = io_context ).
          IF lo_candidate->is_null( ) = abap_true.
            lv_saw_null = abap_true.
            CONTINUE.
          ENDIF.
          IF compare_non_null(
              io_left      = lo_value
              io_right     = lo_candidate
              iv_collation = lv_collation ) = 0.
            lv_found = abap_true.
            EXIT.
          ENDIF.
        ENDLOOP.
      ELSE.
        lv_saw_null = abap_true.
      ENDIF.
    ENDIF.

    IF lv_found = abap_true.
      lv_result = 1.
    ELSEIF lv_saw_null = abap_true.
      lv_result = c_truth_null.
    ELSE.
      lv_result = 0.
    ENDIF.

    IF io_in->is_negated( ) = abap_true AND lv_result <> c_truth_null.
      lv_result = 1 - lv_result.
    ENDIF.

    IF lv_result = c_truth_null.
      ro_value = zcl_sqlite_value=>null( ).
    ELSE.
      ro_value = zcl_sqlite_value=>integer( lv_result ).
    ENDIF.
  ENDMETHOD.

  METHOD evaluate_collate.
    supported_collation( io_collate->get_name( ) ).
    ro_value = evaluate(
      io_expression = io_collate->get_expression( )
      io_context    = io_context ).
  ENDMETHOD.

  METHOD evaluate_name.
    CASE io_name->get_kind( ).
      WHEN zcl_sqlite_ast_name=>c_column.
        IF io_context IS BOUND.
          ro_value = io_context->value_of( io_name->get_text( ) ).
        ELSE.
          raise_error( |no such column: { io_name->get_text( ) }| ).
        ENDIF.
      WHEN zcl_sqlite_ast_name=>c_parameter.
        raise_error( |no such parameter: { io_name->get_text( ) }| ).
      WHEN OTHERS.
        raise_error( 'star is not a constant expression' ).
    ENDCASE.
  ENDMETHOD.

  METHOD evaluate_function.
    DATA lv_name      TYPE string.
    DATA lv_display   TYPE string.
    DATA lv_count     TYPE i.
    DATA lt_arguments TYPE zcl_sqlite_ast_node=>ty_nodes.
    DATA lt_values    TYPE ty_values.
    DATA lo_argument  TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_value     TYPE REF TO zcl_sqlite_value.
    DATA lo_other     TYPE REF TO zcl_sqlite_value.

    lv_display = io_function->get_name( ).
    lv_name = to_upper( lv_display ).
    lt_arguments = io_function->get_arguments( ).
    lv_count = lines( lt_arguments ).

    IF is_aggregate_function(
        iv_name  = lv_name
        iv_count = lv_count
        iv_star  = io_function->get_star( ) ) = abap_true.
      IF io_context IS BOUND.
        ro_value = io_context->aggregate( io_function ).
      ELSE.
        raise_error( |misuse of aggregate: { lv_display }()| ).
      ENDIF.
      RETURN.
    ENDIF.

    CASE lv_name.
      WHEN 'ABS'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 1
                       iv_max   = 1 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = function_abs( lt_values[ 1 ] ).
      WHEN 'COALESCE'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 2
                       iv_max   = -1 ).
        LOOP AT lt_arguments INTO lo_argument.
          lo_value = evaluate( io_expression = lo_argument
                               io_context    = io_context ).
          IF lo_value->is_null( ) = abap_false.
            ro_value = lo_value.
            RETURN.
          ENDIF.
        ENDLOOP.
        ro_value = zcl_sqlite_value=>null( ).
      WHEN 'IFNULL'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 2
                       iv_max   = 2 ).
        lo_value = evaluate( io_expression = lt_arguments[ 1 ]
                             io_context    = io_context ).
        IF lo_value->is_null( ) = abap_true.
          lo_value = evaluate( io_expression = lt_arguments[ 2 ]
                               io_context    = io_context ).
        ENDIF.
        ro_value = lo_value.
      WHEN 'NULLIF'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 2
                       iv_max   = 2 ).
        lo_value = evaluate( io_expression = lt_arguments[ 1 ]
                             io_context    = io_context ).
        lo_other = evaluate( io_expression = lt_arguments[ 2 ]
                             io_context    = io_context ).
        IF lo_value->is_null( ) = abap_true.
          ro_value = zcl_sqlite_value=>null( ).
        ELSEIF lo_other->is_null( ) = abap_true.
          ro_value = lo_value.
        ELSEIF compare_non_null( io_left  = lo_value
                                 io_right = lo_other ) = 0.
          ro_value = zcl_sqlite_value=>null( ).
        ELSE.
          ro_value = lo_value.
        ENDIF.
      WHEN 'IIF'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 2
                       iv_max   = -1 ).
        lo_value = evaluate( io_expression = lt_arguments[ 1 ]
                             io_context    = io_context ).
        IF is_true( lo_value ) = abap_true.
          ro_value = evaluate( io_expression = lt_arguments[ 2 ]
                               io_context    = io_context ).
        ELSEIF lv_count = 2.
          ro_value = zcl_sqlite_value=>null( ).
        ELSE.
          ro_value = evaluate( io_expression = lt_arguments[ lv_count ]
                               io_context    = io_context ).
        ENDIF.
      WHEN 'LENGTH'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 1
                       iv_max   = 1 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = function_length( lt_values[ 1 ] ).
      WHEN 'LOWER'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 1
                       iv_max   = 1 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = function_case( io_value = lt_values[ 1 ]
                                  iv_upper = abap_false ).
      WHEN 'UPPER'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 1
                       iv_max   = 1 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = function_case( io_value = lt_values[ 1 ]
                                  iv_upper = abap_true ).
      WHEN 'SUBSTR'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 2
                       iv_max   = 3 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        IF lv_count = 3.
          ro_value = function_substr(
            io_value  = lt_values[ 1 ]
            io_start  = lt_values[ 2 ]
            io_length = lt_values[ 3 ] ).
        ELSE.
          ro_value = function_substr(
            io_value = lt_values[ 1 ]
            io_start = lt_values[ 2 ] ).
        ENDIF.
      WHEN 'TRIM'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 1
                       iv_max   = 2 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        IF lv_count = 2.
          ro_value = function_trim(
            io_value      = lt_values[ 1 ]
            io_characters = lt_values[ 2 ]
            iv_mode       = 'BOTH' ).
        ELSE.
          ro_value = function_trim( io_value = lt_values[ 1 ]
                                    iv_mode  = 'BOTH' ).
        ENDIF.
      WHEN 'LTRIM'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 1
                       iv_max   = 2 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        IF lv_count = 2.
          ro_value = function_trim(
            io_value      = lt_values[ 1 ]
            io_characters = lt_values[ 2 ]
            iv_mode       = 'LEFT' ).
        ELSE.
          ro_value = function_trim( io_value = lt_values[ 1 ]
                                    iv_mode  = 'LEFT' ).
        ENDIF.
      WHEN 'RTRIM'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 1
                       iv_max   = 2 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        IF lv_count = 2.
          ro_value = function_trim(
            io_value      = lt_values[ 1 ]
            io_characters = lt_values[ 2 ]
            iv_mode       = 'RIGHT' ).
        ELSE.
          ro_value = function_trim( io_value = lt_values[ 1 ]
                                    iv_mode  = 'RIGHT' ).
        ENDIF.
      WHEN 'REPLACE'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 3
                       iv_max   = 3 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = function_replace(
          io_value       = lt_values[ 1 ]
          io_pattern     = lt_values[ 2 ]
          io_replacement = lt_values[ 3 ] ).
      WHEN 'INSTR'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 2
                       iv_max   = 2 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = function_instr(
          io_value  = lt_values[ 1 ]
          io_needle = lt_values[ 2 ] ).
      WHEN 'TYPEOF'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 1
                       iv_max   = 1 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = function_typeof( lt_values[ 1 ] ).
      WHEN 'ROUND'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 1
                       iv_max   = 2 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        IF lv_count = 2.
          ro_value = function_round(
            io_value  = lt_values[ 1 ]
            io_digits = lt_values[ 2 ] ).
        ELSE.
          ro_value = function_round( lt_values[ 1 ] ).
        ENDIF.
      WHEN 'HEX'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 1
                       iv_max   = 1 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = function_hex( lt_values[ 1 ] ).
      WHEN 'QUOTE'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 1
                       iv_max   = 1 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = function_quote( lt_values[ 1 ] ).
      WHEN 'MIN'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 1
                       iv_max   = -1 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = function_minmax( it_values = lt_values
                                    iv_min    = abap_true ).
      WHEN 'MAX'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 1
                       iv_max   = -1 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = function_minmax( it_values = lt_values
                                    iv_min    = abap_false ).
      WHEN 'RANDOM'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 0
                       iv_max   = 0 ).
        ro_value = function_random( ).
      WHEN 'PRINTF' OR 'FORMAT'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 0
                       iv_max   = -1 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = function_printf( lt_values ).
      WHEN 'CHAR'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 0
                       iv_max   = -1 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = function_char( lt_values ).
      WHEN 'UNICODE'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 1
                       iv_max   = 1 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = function_unicode( lt_values[ 1 ] ).
      WHEN 'ZEROBLOB'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 1
                       iv_max   = 1 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = function_zeroblob( lt_values[ 1 ] ).
      WHEN 'RANDOMBLOB'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 1
                       iv_max   = 1 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = function_randomblob( lt_values[ 1 ] ).
      WHEN 'LIKE'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 2
                       iv_max   = 3 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = function_like( lt_values ).
      WHEN 'GLOB'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 2
                       iv_max   = 2 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = function_glob( lt_values ).
      WHEN 'DATE' OR 'TIME' OR 'DATETIME' OR 'JULIANDAY' OR 'UNIXEPOCH'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 0
                       iv_max   = -1 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = evaluate_datetime_function(
          it_values = lt_values
          iv_kind   = to_lower( lv_name ) ).
      WHEN 'STRFTIME'.
        require_arity( iv_name  = lv_display
                       iv_count = lv_count
                       iv_min   = 0
                       iv_max   = -1 ).
        lt_values = evaluate_arguments( io_function = io_function
                                        io_context  = io_context ).
        ro_value = evaluate_strftime( lt_values ).
      WHEN OTHERS.
        raise_error( |function { lv_display } is not supported yet| ).
    ENDCASE.
  ENDMETHOD.

  METHOD evaluate_arguments.
    DATA lt_arguments TYPE zcl_sqlite_ast_node=>ty_nodes.
    DATA lo_argument  TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_value     TYPE REF TO zcl_sqlite_value.

    lt_arguments = io_function->get_arguments( ).
    LOOP AT lt_arguments INTO lo_argument.
      lo_value = evaluate( io_expression = lo_argument
                           io_context    = io_context ).
      APPEND lo_value TO rt_values.
    ENDLOOP.
  ENDMETHOD.

  METHOD require_arity.
    IF iv_count < iv_min OR ( iv_max >= 0 AND iv_count > iv_max ).
      raise_error( |wrong number of arguments to function { iv_name }()| ).
    ENDIF.
  ENDMETHOD.

  METHOD function_abs.
    DATA lo_numeric TYPE REF TO zcl_sqlite_value.
    DATA lv_integer TYPE int8.
    DATA lv_real    TYPE f.

    CASE io_value->value_type( ).
      WHEN zcl_sqlite_value=>c_null.
        ro_value = zcl_sqlite_value=>null( ).
      WHEN zcl_sqlite_value=>c_integer.
        lv_integer = io_value->as_integer( ).
        IF lv_integer = c_min_integer.
          raise_error( 'integer overflow' ).
        ENDIF.
        IF lv_integer < 0.
          lv_integer = 0 - lv_integer.
        ENDIF.
        ro_value = zcl_sqlite_value=>integer( lv_integer ).
      WHEN zcl_sqlite_value=>c_real.
        lv_real = io_value->as_real( ).
        IF lv_real < 0.
          lv_real = 0 - lv_real.
        ENDIF.
        ro_value = zcl_sqlite_value=>real( lv_real ).
      WHEN OTHERS.
        lo_numeric = cast_to_numeric( io_value ).
        lv_real = real_of( lo_numeric ).
        IF lv_real < 0.
          lv_real = 0 - lv_real.
        ENDIF.
        ro_value = zcl_sqlite_value=>real( lv_real ).
    ENDCASE.
  ENDMETHOD.

  METHOD function_length.
    DATA lv_text TYPE string.

    CASE io_value->value_type( ).
      WHEN zcl_sqlite_value=>c_null.
        ro_value = zcl_sqlite_value=>null( ).
      WHEN zcl_sqlite_value=>c_blob.
        ro_value = zcl_sqlite_value=>integer( xstrlen( io_value->as_blob( ) ) ).
      WHEN OTHERS.
        lv_text = cast_to_text( io_value )->as_text( ).
        ro_value = zcl_sqlite_value=>integer( text_char_length( lv_text ) ).
    ENDCASE.
  ENDMETHOD.

  METHOD function_case.
    DATA lv_text TYPE string.

    IF io_value->is_null( ) = abap_true.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.

    lv_text = cast_to_text( io_value )->as_text( ).
    IF iv_upper = abap_true.
      ro_value = zcl_sqlite_value=>text( ascii_upper( lv_text ) ).
    ELSE.
      ro_value = zcl_sqlite_value=>text( ascii_lower( lv_text ) ).
    ENDIF.
  ENDMETHOD.

  METHOD function_substr.
    DATA lv_blob       TYPE xstring.
    DATA lv_text       TYPE string.
    DATA lv_count      TYPE i.
    DATA lv_start_arg  TYPE int8.
    DATA lv_length_arg TYPE int8.
    DATA lv_start_zero TYPE int8.
    DATA lv_from         TYPE int8.
    DATA lv_to           TYPE int8.
    DATA lv_from_index   TYPE i.
    DATA lv_to_index     TYPE i.
    DATA lv_slice_length TYPE i.
    DATA lv_slice        TYPE xstring.

    IF io_value->is_null( ) = abap_true OR io_start->is_null( ) = abap_true.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.
    IF io_length IS BOUND AND io_length->is_null( ) = abap_true.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.

    IF io_value->value_type( ) = zcl_sqlite_value=>c_blob.
      lv_blob = io_value->as_blob( ).
      lv_count = xstrlen( lv_blob ).
    ELSE.
      lv_text = cast_to_text( io_value )->as_text( ).
      lv_count = text_char_length( lv_text ).
    ENDIF.

    lv_start_arg = integer_of( io_start ).
    IF lv_start_arg > 0.
      lv_start_zero = lv_start_arg - 1.
    ELSEIF lv_start_arg < 0.
      lv_start_zero = lv_count + lv_start_arg.
    ELSE.
      lv_start_zero = -1.
    ENDIF.

    IF io_length IS BOUND.
      lv_length_arg = integer_of( io_length ).
      IF lv_length_arg >= 0.
        lv_from = lv_start_zero.
        IF lv_from < 0.
          lv_from = 0.
        ENDIF.
        lv_to = lv_start_zero + lv_length_arg.
        IF lv_to > lv_count.
          lv_to = lv_count.
        ELSEIF lv_to < 0.
          lv_to = 0.
        ENDIF.
      ELSE.
        lv_from = lv_start_zero + lv_length_arg.
        IF lv_from < 0.
          lv_from = 0.
        ENDIF.
        lv_to = lv_start_zero.
        IF lv_to < 0.
          lv_to = 0.
        ELSEIF lv_to > lv_count.
          lv_to = lv_count.
        ENDIF.
      ENDIF.
    ELSE.
      lv_from = lv_start_zero.
      IF lv_from < 0.
        lv_from = 0.
      ENDIF.
      lv_to = lv_count.
    ENDIF.

    IF lv_from > lv_count.
      lv_from = lv_count.
    ENDIF.
    IF lv_to < lv_from.
      lv_to = lv_from.
    ENDIF.

    lv_from_index = lv_from.
    lv_to_index = lv_to.

    lv_slice_length = lv_to_index - lv_from_index.

    IF io_value->value_type( ) = zcl_sqlite_value=>c_blob.
      lv_slice = lv_blob+lv_from_index(lv_slice_length).
      ro_value = zcl_sqlite_value=>blob( lv_slice ).
    ELSE.
      ro_value = zcl_sqlite_value=>text( text_char_substring(
        iv_text   = lv_text
        iv_offset = lv_from_index
        iv_length = lv_to_index - lv_from_index ) ).
    ENDIF.
  ENDMETHOD.

  METHOD function_trim.
    DATA lv_text       TYPE string.
    DATA lv_characters TYPE string.
    DATA lv_length     TYPE i.
    DATA lv_start      TYPE i.
    DATA lv_end        TYPE i.
    DATA lv_char       TYPE string.

    IF io_value->is_null( ) = abap_true.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.
    IF io_characters IS BOUND AND io_characters->is_null( ) = abap_true.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.

    lv_text = cast_to_text( io_value )->as_text( ).
    IF io_characters IS BOUND.
      lv_characters = cast_to_text( io_characters )->as_text( ).
    ELSE.
      lv_characters = | |.
    ENDIF.
    IF lv_characters IS INITIAL.
      ro_value = zcl_sqlite_value=>text( lv_text ).
      RETURN.
    ENDIF.

    lv_length = text_char_length( lv_text ).
    lv_start = 0.
    lv_end = lv_length.

    IF iv_mode = 'BOTH' OR iv_mode = 'LEFT'.
      WHILE lv_start < lv_end.
        lv_char = text_char_substring(
          iv_text   = lv_text
          iv_offset = lv_start
          iv_length = 1 ).
        IF text_contains_char( iv_text = lv_characters
                               iv_char = lv_char ) = abap_false.
          EXIT.
        ENDIF.
        lv_start = lv_start + 1.
      ENDWHILE.
    ENDIF.

    IF iv_mode = 'BOTH' OR iv_mode = 'RIGHT'.
      WHILE lv_end > lv_start.
        lv_char = text_char_substring(
          iv_text   = lv_text
          iv_offset = lv_end - 1
          iv_length = 1 ).
        IF text_contains_char( iv_text = lv_characters
                               iv_char = lv_char ) = abap_false.
          EXIT.
        ENDIF.
        lv_end = lv_end - 1.
      ENDWHILE.
    ENDIF.

    ro_value = zcl_sqlite_value=>text( text_char_substring(
      iv_text   = lv_text
      iv_offset = lv_start
      iv_length = lv_end - lv_start ) ).
  ENDMETHOD.

  METHOD function_replace.
    DATA lv_text        TYPE string.
    DATA lv_pattern     TYPE string.
    DATA lv_replacement TYPE string.

    IF io_value->is_null( ) = abap_true
        OR io_pattern->is_null( ) = abap_true
        OR io_replacement->is_null( ) = abap_true.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.

    lv_text = cast_to_text( io_value )->as_text( ).
    lv_pattern = cast_to_text( io_pattern )->as_text( ).
    lv_replacement = cast_to_text( io_replacement )->as_text( ).

    IF lv_pattern IS NOT INITIAL.
      REPLACE ALL OCCURRENCES OF lv_pattern IN lv_text WITH lv_replacement.
    ENDIF.

    ro_value = zcl_sqlite_value=>text( lv_text ).
  ENDMETHOD.

  METHOD function_instr.
    DATA lv_value_is_blob  TYPE abap_bool.
    DATA lv_needle_is_blob TYPE abap_bool.
    DATA lv_index          TYPE int8.
    DATA lv_text           TYPE string.
    DATA lv_needle         TYPE string.

    IF io_value->is_null( ) = abap_true OR io_needle->is_null( ) = abap_true.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.

    lv_value_is_blob = xsdbool( io_value->value_type( ) = zcl_sqlite_value=>c_blob ).
    lv_needle_is_blob = xsdbool( io_needle->value_type( ) = zcl_sqlite_value=>c_blob ).

    IF lv_value_is_blob = abap_true AND lv_needle_is_blob = abap_true.
      lv_index = bytes_index_of(
        iv_text   = io_value->as_blob( )
        iv_needle = io_needle->as_blob( ) ).
      IF lv_index >= 0.
        lv_index = lv_index + 1.
      ELSE.
        lv_index = 0.
      ENDIF.
    ELSEIF lv_value_is_blob = abap_true.
      lv_index = 0.
    ELSE.
      lv_text = cast_to_text( io_value )->as_text( ).
      lv_needle = cast_to_text( io_needle )->as_text( ).
      lv_index = text_index_of( iv_text   = lv_text
                                iv_needle = lv_needle ).
    ENDIF.

    ro_value = zcl_sqlite_value=>integer( lv_index ).
  ENDMETHOD.

  METHOD function_typeof.
    CASE io_value->value_type( ).
      WHEN zcl_sqlite_value=>c_null.
        ro_value = zcl_sqlite_value=>text( 'null' ).
      WHEN zcl_sqlite_value=>c_integer.
        ro_value = zcl_sqlite_value=>text( 'integer' ).
      WHEN zcl_sqlite_value=>c_real.
        ro_value = zcl_sqlite_value=>text( 'real' ).
      WHEN zcl_sqlite_value=>c_text.
        ro_value = zcl_sqlite_value=>text( 'text' ).
      WHEN zcl_sqlite_value=>c_blob.
        ro_value = zcl_sqlite_value=>text( 'blob' ).
      WHEN OTHERS.
        raise_error( 'unknown value type' ).
    ENDCASE.
  ENDMETHOD.

  METHOD function_round.
    DATA lo_numeric TYPE REF TO zcl_sqlite_value.
    DATA lv_value   TYPE f.
    DATA lv_digits  TYPE int8.
    DATA lv_places  TYPE i.

    IF io_value->is_null( ) = abap_true.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.
    IF io_digits IS BOUND AND io_digits->is_null( ) = abap_true.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.

    lo_numeric = cast_to_numeric( io_value ).
    lv_value = real_of( lo_numeric ).

    IF io_digits IS BOUND.
      lv_digits = integer_of( io_digits ).
      IF lv_digits < 0.
        lv_places = 0.
      ELSEIF lv_digits > 30.
        lv_places = 30.
      ELSE.
        lv_places = lv_digits.
      ENDIF.
    ELSE.
      lv_places = 0.
    ENDIF.

    ro_value = zcl_sqlite_value=>real( round_real(
      iv_value  = lv_value
      iv_digits = lv_places ) ).
  ENDMETHOD.

  METHOD function_hex.
    DATA lv_data TYPE xstring.

    CASE io_value->value_type( ).
      WHEN zcl_sqlite_value=>c_null.
        ro_value = zcl_sqlite_value=>text( '' ).
      WHEN zcl_sqlite_value=>c_blob.
        lv_data = io_value->as_blob( ).
        ro_value = zcl_sqlite_value=>text( data_to_hex( lv_data ) ).
      WHEN OTHERS.
        TRY.
            lv_data = zcl_sqlite_utf8=>encode( cast_to_text( io_value )->as_text( ) ).
          CATCH cx_sy_conversion_codepage.
            raise_error( 'text is not valid UTF-8' ).
        ENDTRY.
        ro_value = zcl_sqlite_value=>text( data_to_hex( lv_data ) ).
    ENDCASE.
  ENDMETHOD.

  METHOD function_quote.
    CASE io_value->value_type( ).
      WHEN zcl_sqlite_value=>c_null.
        ro_value = zcl_sqlite_value=>text( 'NULL' ).
      WHEN zcl_sqlite_value=>c_text.
        ro_value = zcl_sqlite_value=>text( quote_text( io_value->as_text( ) ) ).
      WHEN zcl_sqlite_value=>c_blob.
        ro_value = zcl_sqlite_value=>text( |X'{ data_to_hex( io_value->as_blob( ) ) }'| ).
      WHEN OTHERS.
        ro_value = zcl_sqlite_value=>text( cast_to_text( io_value )->as_text( ) ).
    ENDCASE.
  ENDMETHOD.

  METHOD function_minmax.
    DATA lo_value   TYPE REF TO zcl_sqlite_value.
    DATA lv_compare TYPE i.

    IF lines( it_values ) = 0.
      raise_error( 'wrong number of arguments to function min/max()' ).
    ENDIF.

    LOOP AT it_values INTO lo_value.
      IF lo_value->is_null( ) = abap_true.
        ro_value = zcl_sqlite_value=>null( ).
        RETURN.
      ENDIF.
    ENDLOOP.

    ro_value = it_values[ 1 ].
    LOOP AT it_values INTO lo_value FROM 2.
      lv_compare = compare_non_null( io_left  = lo_value
                                     io_right = ro_value ).
      IF iv_min = abap_true AND lv_compare <= 0.
        ro_value = lo_value.
      ELSEIF iv_min = abap_false AND lv_compare > 0.
        ro_value = lo_value.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD function_random.
    DATA lo_random TYPE REF TO cl_abap_random.
    DATA lv_value  TYPE int8.

    " ANORMALY: cl_abap_random_int's default negative range trips an assertion
    " in the transpiler, so use cl_abap_random directly.
    TRY.
        lo_random = cl_abap_random=>create( ).
        lv_value = lo_random->int( ).
      CATCH cx_abap_random.
        raise_error( 'random number generation failed' ).
    ENDTRY.

    ro_value = zcl_sqlite_value=>integer( lv_value ).
  ENDMETHOD.

  METHOD function_printf.
    DATA lv_format   TYPE string.
    DATA lv_result   TYPE string.
    DATA lv_index    TYPE i.
    DATA lv_length   TYPE i.
    DATA lv_char     TYPE string.
    DATA lv_argument TYPE i.
    DATA ls_parse    TYPE ty_printf_parse.
    DATA ls_spec     TYPE ty_printf_spec.
    DATA lo_value    TYPE REF TO zcl_sqlite_value.
    DATA lv_text     TYPE string.

    IF lines( it_values ) = 0.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.
    IF it_values[ 1 ]->is_null( ) = abap_true.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.

    lv_format = cast_to_text( it_values[ 1 ] )->as_text( ).
    lv_length = strlen( lv_format ).
    lv_index = 0.
    lv_argument = 2.

    WHILE lv_index < lv_length.
      lv_char = substring( val = lv_format
                           off = lv_index
                           len = 1 ).
      IF lv_char <> '%'.
        lv_result = lv_result && lv_char.
        lv_index = lv_index + 1.
        CONTINUE.
      ENDIF.

      lv_index = lv_index + 1.
      IF lv_index >= lv_length.
        lv_result = lv_result && '%'.
        EXIT.
      ENDIF.

      ls_parse = parse_printf_spec(
        iv_format   = lv_format
        it_values   = it_values
        iv_index    = lv_index
        iv_argument = lv_argument ).
      lv_index = ls_parse-next_index.
      lv_argument = ls_parse-next_argument.
      ls_spec = ls_parse-spec.

      CASE ls_spec-conversion.
        WHEN '%'.
          lv_text = printf_pad(
            iv_text    = '%'
            is_spec    = ls_spec
            iv_numeric = abap_false ).
        WHEN ''.
          lv_text = ''.
        WHEN OTHERS.
          lo_value = printf_value_at(
            it_values = it_values
            iv_index  = lv_argument ).
          lv_argument = lv_argument + 1.
          lv_text = format_printf_value(
            io_value = lo_value
            is_spec  = ls_spec ).
      ENDCASE.
      lv_result = lv_result && lv_text.
    ENDWHILE.

    ro_value = zcl_sqlite_value=>text( lv_result ).
  ENDMETHOD.

  METHOD parse_printf_spec.
    DATA lv_length    TYPE i.
    DATA lv_char      TYPE string.
    DATA lv_width     TYPE i.
    DATA lv_precision TYPE i.
    DATA lo_value     TYPE REF TO zcl_sqlite_value.
    DATA ls_number    TYPE ty_printf_number.

    rs_parse-next_index = iv_index.
    rs_parse-next_argument = iv_argument.
    lv_length = strlen( iv_format ).

    WHILE rs_parse-next_index < lv_length.
      lv_char = substring( val = iv_format
                           off = rs_parse-next_index
                           len = 1 ).
      IF lv_char = '-' OR lv_char = '+' OR lv_char = | | OR lv_char = '0'
          OR lv_char = '#' OR lv_char = ',' OR lv_char = '!'.
        rs_parse-spec-flags = rs_parse-spec-flags && lv_char.
        rs_parse-next_index = rs_parse-next_index + 1.
      ELSE.
        EXIT.
      ENDIF.
    ENDWHILE.

    IF rs_parse-next_index < lv_length.
      lv_char = substring( val = iv_format
                           off = rs_parse-next_index
                           len = 1 ).
      IF lv_char = '*'.
        rs_parse-next_index = rs_parse-next_index + 1.
        lo_value = printf_value_at(
          it_values = it_values
          iv_index  = rs_parse-next_argument ).
        rs_parse-next_argument = rs_parse-next_argument + 1.
        lv_width = integer_of( lo_value ).
        IF lv_width < 0.
          rs_parse-spec-flags = rs_parse-spec-flags && '-'.
          lv_width = 0 - lv_width.
        ENDIF.
        rs_parse-spec-width = lv_width.
      ELSE.
        ls_number = printf_parse_number(
          iv_text  = iv_format
          iv_index = rs_parse-next_index ).
        rs_parse-spec-width = ls_number-value.
        rs_parse-next_index = ls_number-next_index.
      ENDIF.
    ENDIF.

    IF rs_parse-next_index < lv_length.
      lv_char = substring( val = iv_format
                           off = rs_parse-next_index
                           len = 1 ).
      IF lv_char = '.'.
        rs_parse-spec-has_precision = abap_true.
        rs_parse-next_index = rs_parse-next_index + 1.
        IF rs_parse-next_index < lv_length.
          lv_char = substring( val = iv_format
                               off = rs_parse-next_index
                               len = 1 ).
          IF lv_char = '*'.
            rs_parse-next_index = rs_parse-next_index + 1.
            lo_value = printf_value_at(
              it_values = it_values
              iv_index  = rs_parse-next_argument ).
            rs_parse-next_argument = rs_parse-next_argument + 1.
            lv_precision = integer_of( lo_value ).
            IF lv_precision < 0.
              lv_precision = 1.
            ENDIF.
            rs_parse-spec-precision = lv_precision.
          ELSE.
            ls_number = printf_parse_number(
              iv_text  = iv_format
              iv_index = rs_parse-next_index ).
            rs_parse-spec-precision = ls_number-value.
            rs_parse-next_index = ls_number-next_index.
          ENDIF.
        ENDIF.
      ENDIF.
    ENDIF.

    WHILE rs_parse-next_index < lv_length.
      lv_char = substring( val = iv_format
                           off = rs_parse-next_index
                           len = 1 ).
      IF lv_char = 'l'.
        rs_parse-next_index = rs_parse-next_index + 1.
      ELSE.
        EXIT.
      ENDIF.
    ENDWHILE.

    IF rs_parse-next_index < lv_length.
      lv_char = substring( val = iv_format
                           off = rs_parse-next_index
                           len = 1 ).
      rs_parse-spec-conversion = lv_char.
      rs_parse-next_index = rs_parse-next_index + 1.
    ENDIF.
  ENDMETHOD.

  METHOD printf_parse_number.
    DATA lv_length TYPE i.
    DATA lv_char   TYPE string.

    rs_parse-next_index = iv_index.
    lv_length = strlen( iv_text ).
    WHILE rs_parse-next_index < lv_length.
      lv_char = substring( val = iv_text
                           off = rs_parse-next_index
                           len = 1 ).
      IF lv_char >= '0' AND lv_char <= '9'.
        rs_parse-value = rs_parse-value * 10 + lv_char.
        rs_parse-next_index = rs_parse-next_index + 1.
      ELSE.
        EXIT.
      ENDIF.
    ENDWHILE.
  ENDMETHOD.

  METHOD printf_value_at.
    READ TABLE it_values INTO ro_value INDEX iv_index.
    IF sy-subrc <> 0.
      ro_value = zcl_sqlite_value=>null( ).
    ENDIF.
  ENDMETHOD.

  METHOD format_printf_value.
    CASE is_spec-conversion.
      WHEN 'd' OR 'D' OR 'i' OR 'I' OR 'u' OR 'U'
          OR 'x' OR 'X' OR 'o' OR 'O' OR 'p' OR 'P'.
        rv_text = printf_format_integer(
          io_value = io_value
          is_spec  = is_spec ).
      WHEN 'f' OR 'e' OR 'E' OR 'g' OR 'G'.
        rv_text = printf_format_real(
          io_value = io_value
          is_spec  = is_spec ).
      WHEN 's' OR 'z' OR 'q' OR 'Q' OR 'w' OR 'c'.
        rv_text = printf_format_text(
          io_value = io_value
          is_spec  = is_spec ).
      WHEN OTHERS.
        rv_text = ''.
    ENDCASE.
  ENDMETHOD.

  METHOD printf_has_flag.
    DATA lv_count TYPE i.

    IF iv_flag IS INITIAL.
      RETURN.
    ENDIF.
    FIND iv_flag IN iv_flags MATCH COUNT lv_count.
    rv_has = xsdbool( lv_count > 0 ).
  ENDMETHOD.

  METHOD printf_format_integer.
    DATA lv_conversion TYPE string.
    DATA lv_integer    TYPE int8.
    DATA lv_digits     TYPE string.
    DATA lv_sign       TYPE string.
    DATA lv_prefix     TYPE string.
    DATA lv_text       TYPE string.
    DATA lv_negative   TYPE abap_bool.
    DATA lv_base       TYPE i.
    DATA lv_upper      TYPE abap_bool.
    DATA lv_precision  TYPE i.
    DATA lv_alt        TYPE abap_bool.
    DATA lv_zero       TYPE abap_bool.
    DATA lv_left       TYPE abap_bool.

    lv_conversion = is_spec-conversion.
    lv_integer = integer_of( io_value ).
    lv_precision = is_spec-precision.
    lv_alt = printf_has_flag( iv_flags = is_spec-flags
                              iv_flag  = '#' ).
    lv_zero = printf_has_flag( iv_flags = is_spec-flags
                               iv_flag  = '0' ).
    lv_left = printf_has_flag( iv_flags = is_spec-flags
                               iv_flag  = '-' ).

    CASE lv_conversion.
      WHEN 'd' OR 'D' OR 'i' OR 'I'.
        IF lv_integer < 0.
          lv_negative = abap_true.
          IF lv_integer = c_min_integer.
            lv_digits = c_min_magnitude_text.
          ELSE.
            lv_digits = integer_to_text( 0 - lv_integer ).
          ENDIF.
        ELSE.
          lv_digits = integer_to_text( lv_integer ).
        ENDIF.
        IF is_spec-has_precision = abap_true AND lv_precision > strlen( lv_digits ).
          lv_digits = zero_string( lv_precision - strlen( lv_digits ) ) && lv_digits.
        ENDIF.
        IF printf_has_flag( iv_flags = is_spec-flags
                            iv_flag  = ',' ) = abap_true.
          lv_digits = printf_group_digits( lv_digits ).
        ENDIF.
        IF lv_negative = abap_true.
          lv_sign = '-'.
        ELSEIF printf_has_flag( iv_flags = is_spec-flags
                                iv_flag  = '+' ) = abap_true.
          lv_sign = '+'.
        ELSEIF printf_has_flag( iv_flags = is_spec-flags
                                iv_flag  = | | ) = abap_true.
          lv_sign = | |.
        ENDIF.
        lv_text = lv_sign && lv_digits.
      WHEN 'u' OR 'U'.
        lv_digits = printf_unsigned_text( lv_integer ).
        IF is_spec-has_precision = abap_true AND lv_precision > strlen( lv_digits ).
          lv_digits = zero_string( lv_precision - strlen( lv_digits ) ) && lv_digits.
        ENDIF.
        IF printf_has_flag( iv_flags = is_spec-flags
                            iv_flag  = ',' ) = abap_true.
          lv_digits = printf_group_digits( lv_digits ).
        ENDIF.
        lv_text = lv_digits.
      WHEN 'x' OR 'X' OR 'o' OR 'O' OR 'p' OR 'P'.
        IF lv_conversion = 'o' OR lv_conversion = 'O'.
          lv_base = 8.
        ELSE.
          lv_base = 16.
        ENDIF.
        lv_upper = xsdbool( lv_conversion = 'X'
          OR lv_conversion = 'p' OR lv_conversion = 'P' ).
        lv_digits = printf_base_text(
          iv_value = lv_integer
          iv_base  = lv_base ).
        IF lv_upper = abap_true.
          lv_digits = ascii_upper( lv_digits ).
        ENDIF.
        IF is_spec-has_precision = abap_true AND lv_precision > strlen( lv_digits ).
          lv_digits = zero_string( lv_precision - strlen( lv_digits ) ) && lv_digits.
        ENDIF.
        IF lv_alt = abap_true.
          IF lv_conversion = 'o' OR lv_conversion = 'O'.
            IF lv_digits IS NOT INITIAL AND substring( val = lv_digits
                                                       len = 1 ) <> '0'.
              lv_prefix = '0'.
            ENDIF.
          ELSEIF lv_digits <> '0'.
            IF lv_conversion = 'X'.
              lv_prefix = '0X'.
            ELSE.
              lv_prefix = '0x'.
            ENDIF.
          ENDIF.
        ENDIF.
        IF lv_prefix IS NOT INITIAL AND lv_zero = abap_true AND lv_left = abap_false
            AND is_spec-width > strlen( lv_digits ).
          lv_digits = zero_string( is_spec-width - strlen( lv_digits ) ) && lv_digits.
          rv_text = lv_prefix && lv_digits.
          RETURN.
        ENDIF.
        lv_text = lv_prefix && lv_digits.
      WHEN OTHERS.
        lv_text = ''.
    ENDCASE.

    rv_text = printf_pad(
      iv_text    = lv_text
      is_spec    = is_spec
      iv_numeric = abap_true ).
  ENDMETHOD.

  METHOD printf_format_real.
    DATA lv_conversion TYPE string.
    DATA lv_precision  TYPE i.
    DATA lv_real       TYPE f.
    DATA lv_negative   TYPE abap_bool.
    DATA lv_abs        TYPE f.
    DATA lv_text       TYPE string.
    DATA lv_sign       TYPE string.

    lv_conversion = is_spec-conversion.
    IF is_spec-has_precision = abap_true.
      lv_precision = is_spec-precision.
      IF lv_precision < 0.
        lv_precision = 1.
      ENDIF.
    ELSE.
      lv_precision = 6.
    ENDIF.
    IF lv_precision > c_max_printf_precision.
      lv_precision = c_max_printf_precision.
    ENDIF.

    IF io_value->is_null( ) = abap_true.
      lv_real = 0.
    ELSE.
      lv_real = real_of( cast_to_numeric( io_value ) ).
    ENDIF.
    IF lv_real < 0.
      lv_negative = abap_true.
      lv_abs = 0 - lv_real.
    ELSE.
      lv_abs = lv_real.
    ENDIF.

    IF zcl_sqlite_bytes=>is_nan( lv_real ) = abap_true.
      lv_text = 'NaN'.
    ELSEIF lv_abs > c_max_real.
      IF lv_negative = abap_true.
        lv_text = '-Inf'.
      ELSE.
        lv_text = 'Inf'.
      ENDIF.
    ELSE.
      CASE lv_conversion.
        WHEN 'f'.
          lv_text = printf_format_fixed(
            iv_value     = lv_abs
            iv_precision = lv_precision
            is_spec      = is_spec ).
        WHEN 'e' OR 'E'.
          lv_text = printf_format_scientific(
            iv_value     = lv_abs
            iv_precision = lv_precision
            is_spec      = is_spec ).
        WHEN 'g' OR 'G'.
          lv_text = printf_format_general(
            iv_value     = lv_abs
            iv_precision = lv_precision
            is_spec      = is_spec ).
      ENDCASE.
    ENDIF.

    IF lv_text = 'NaN' OR lv_text = 'Inf' OR lv_text = '-Inf'.
      rv_text = printf_pad(
        iv_text    = lv_text
        is_spec    = is_spec
        iv_numeric = abap_true ).
      RETURN.
    ENDIF.

    IF lv_negative = abap_true.
      lv_sign = '-'.
    ELSEIF printf_has_flag( iv_flags = is_spec-flags
                            iv_flag  = '+' ) = abap_true.
      lv_sign = '+'.
    ELSEIF printf_has_flag( iv_flags = is_spec-flags
                            iv_flag  = | | ) = abap_true.
      lv_sign = | |.
    ENDIF.

    lv_text = lv_sign && lv_text.
    rv_text = printf_pad(
      iv_text    = lv_text
      is_spec    = is_spec
      iv_numeric = abap_true ).
  ENDMETHOD.

  METHOD printf_format_text.
    DATA lv_conversion TYPE string.
    DATA lv_text       TYPE string.
    DATA lv_precision  TYPE i.
    DATA lv_length     TYPE i.

    lv_conversion = is_spec-conversion.
    lv_precision = is_spec-precision.
    IF lv_precision < 0.
      lv_precision = 1.
    ENDIF.

    CASE lv_conversion.
      WHEN 's' OR 'z'.
        IF io_value->is_null( ) = abap_true.
          lv_text = ''.
        ELSE.
          lv_text = cast_to_text( io_value )->as_text( ).
        ENDIF.
        IF is_spec-has_precision = abap_true.
          lv_length = text_char_length( lv_text ).
          IF lv_precision < lv_length.
            lv_text = text_char_substring(
              iv_text   = lv_text
              iv_offset = 0
              iv_length = lv_precision ).
          ENDIF.
        ENDIF.
      WHEN 'q'.
        IF io_value->is_null( ) = abap_true.
          lv_text = '(NULL)'.
        ELSE.
          lv_text = cast_to_text( io_value )->as_text( ).
          REPLACE ALL OCCURRENCES OF '''' IN lv_text WITH ''''''.
        ENDIF.
      WHEN 'Q'.
        IF io_value->is_null( ) = abap_true.
          lv_text = 'NULL'.
        ELSE.
          lv_text = quote_text( cast_to_text( io_value )->as_text( ) ).
        ENDIF.
      WHEN 'w'.
        IF io_value->is_null( ) = abap_true.
          lv_text = '(NULL)'.
        ELSE.
          lv_text = cast_to_text( io_value )->as_text( ).
          REPLACE ALL OCCURRENCES OF '"' IN lv_text WITH '""'.
        ENDIF.
      WHEN 'c'.
        IF io_value->is_null( ) = abap_true.
          lv_text = nul_text( ).
        ELSE.
          lv_text = cast_to_text( io_value )->as_text( ).
          IF lv_text IS INITIAL.
            lv_text = nul_text( ).
          ELSE.
            lv_text = text_char_substring(
              iv_text   = lv_text
              iv_offset = 0
              iv_length = 1 ).
          ENDIF.
        ENDIF.
      WHEN OTHERS.
        lv_text = ''.
    ENDCASE.

    rv_text = printf_pad(
      iv_text    = lv_text
      is_spec    = is_spec
      iv_numeric = abap_false ).
  ENDMETHOD.

  METHOD printf_pad.
    DATA lv_length TYPE i.
    DATA lv_pad    TYPE i.
    DATA lv_prefix TYPE string.
    DATA lv_rest   TYPE string.
    DATA lv_char   TYPE string.

    lv_length = strlen( iv_text ).
    IF is_spec-width <= lv_length.
      rv_text = iv_text.
      RETURN.
    ENDIF.
    lv_pad = is_spec-width - lv_length.

    IF printf_has_flag( iv_flags = is_spec-flags
                        iv_flag  = '-' ) = abap_true.
      rv_text = iv_text && space_string( lv_pad ).
      RETURN.
    ENDIF.

    IF iv_numeric = abap_true
        AND printf_has_flag( iv_flags = is_spec-flags
                             iv_flag  = '0' ) = abap_true.
      lv_prefix = ''.
      lv_rest = iv_text.
      IF iv_text IS NOT INITIAL.
        lv_char = substring( val = iv_text
                             len = 1 ).
        IF lv_char = '-' OR lv_char = '+' OR lv_char = | |.
          lv_prefix = lv_char.
          IF strlen( iv_text ) > 1.
            lv_rest = substring( val = iv_text
                                 off = 1 ).
          ELSE.
            lv_rest = ''.
          ENDIF.
        ELSEIF strlen( iv_text ) >= 2.
          lv_char = substring( val = iv_text
                               len = 2 ).
          IF lv_char = '0x' OR lv_char = '0X'.
            lv_prefix = lv_char.
            lv_rest = substring( val = iv_text
                                 off = 2 ).
          ENDIF.
        ENDIF.
      ENDIF.
      rv_text = lv_prefix && zero_string( lv_pad ) && lv_rest.
      RETURN.
    ENDIF.

    rv_text = space_string( lv_pad ) && iv_text.
  ENDMETHOD.

  METHOD space_string.
    DO iv_count TIMES.
      rv_text = rv_text && | |.
    ENDDO.
  ENDMETHOD.

  METHOD printf_unsigned_text.
    IF iv_value >= 0.
      rv_text = integer_to_text( iv_value ).
    ELSEIF iv_value = c_min_integer.
      rv_text = c_min_magnitude_text.
    ELSE.
      rv_text = printf_decimal_subtract(
        iv_left  = '18446744073709551616'
        iv_right = integer_to_text( 0 - iv_value ) ).
    ENDIF.
  ENDMETHOD.

  METHOD printf_base_text.
    DATA lv_decimal  TYPE string.
    DATA ls_division TYPE ty_division.

    lv_decimal = printf_unsigned_text( iv_value ).
    IF lv_decimal = '0'.
      rv_text = '0'.
      RETURN.
    ENDIF.
    WHILE lv_decimal <> '0' AND lv_decimal IS NOT INITIAL.
      ls_division = printf_decimal_divide(
        iv_value   = lv_decimal
        iv_divisor = iv_base ).
      lv_decimal = ls_division-quotient.
      rv_text = printf_hex_digit( ls_division-remainder ) && rv_text.
    ENDWHILE.
  ENDMETHOD.

  METHOD printf_decimal_divide.
    DATA lv_index    TYPE i.
    DATA lv_current  TYPE i.
    DATA lv_digit    TYPE i.
    DATA lv_char     TYPE string.
    DATA lv_quotient TYPE string.
    DATA lv_started  TYPE abap_bool.

    lv_current = 0.
    DO strlen( iv_value ) TIMES.
      lv_index = sy-index - 1.
      lv_char = substring( val = iv_value
                           off = lv_index
                           len = 1 ).
      lv_digit = lv_char.
      lv_current = lv_current * 10 + lv_digit.
      lv_digit = lv_current DIV iv_divisor.
      lv_current = lv_current MOD iv_divisor.
      IF lv_digit <> 0 OR lv_started = abap_true.
        lv_quotient = lv_quotient && |{ lv_digit }|.
        lv_started = abap_true.
      ENDIF.
    ENDDO.
    IF lv_quotient IS INITIAL.
      lv_quotient = '0'.
    ENDIF.
    rs_division-quotient = lv_quotient.
    rs_division-remainder = lv_current.
  ENDMETHOD.

  METHOD printf_decimal_subtract.
    DATA lv_left_index  TYPE i.
    DATA lv_right_index TYPE i.
    DATA lv_borrow      TYPE i.
    DATA lv_digit       TYPE i.
    DATA lv_sub         TYPE i.
    DATA lv_char        TYPE string.
    DATA lv_result      TYPE string.

    lv_left_index = strlen( iv_left ).
    lv_right_index = strlen( iv_right ).
    WHILE lv_left_index > 0.
      lv_char = substring( val = iv_left
                           off = lv_left_index - 1
                           len = 1 ).
      lv_digit = lv_char.
      lv_digit = lv_digit - lv_borrow.
      IF lv_right_index > 0.
        lv_char = substring( val = iv_right
                             off = lv_right_index - 1
                             len = 1 ).
        lv_sub = lv_char.
        lv_digit = lv_digit - lv_sub.
        lv_right_index = lv_right_index - 1.
      ENDIF.
      IF lv_digit < 0.
        lv_digit = lv_digit + 10.
        lv_borrow = 1.
      ELSE.
        lv_borrow = 0.
      ENDIF.
      lv_result = |{ lv_digit }{ lv_result }|.
      lv_left_index = lv_left_index - 1.
    ENDWHILE.
    WHILE strlen( lv_result ) > 1
        AND substring( val = lv_result
                       len = 1 ) = '0'.
      lv_result = substring( val = lv_result
                             off = 1 ).
    ENDWHILE.
    rv_text = lv_result.
  ENDMETHOD.

  METHOD printf_decimal_increment.
    DATA lv_index  TYPE i.
    DATA lv_digit  TYPE i.
    DATA lv_char   TYPE string.
    DATA lv_carry  TYPE abap_bool.
    DATA lv_prefix TYPE string.
    DATA lv_suffix TYPE string.

    IF iv_value IS INITIAL.
      rv_text = '1'.
      RETURN.
    ENDIF.
    rv_text = iv_value.
    lv_index = strlen( rv_text ).
    lv_carry = abap_true.
    WHILE lv_index > 0 AND lv_carry = abap_true.
      lv_char = substring( val = rv_text
                           off = lv_index - 1
                           len = 1 ).
      lv_digit = lv_char.
      lv_digit = lv_digit + 1.
      IF lv_digit >= 10.
        lv_digit = 0.
        lv_carry = abap_true.
      ELSE.
        lv_carry = abap_false.
      ENDIF.
      IF lv_index > 1.
        lv_prefix = substring( val = rv_text
                               len = lv_index - 1 ).
      ELSE.
        lv_prefix = ''.
      ENDIF.
      IF lv_index < strlen( rv_text ).
        lv_suffix = substring( val = rv_text
                               off = lv_index ).
      ELSE.
        lv_suffix = ''.
      ENDIF.
      rv_text = lv_prefix && |{ lv_digit }| && lv_suffix.
      lv_index = lv_index - 1.
    ENDWHILE.
    IF lv_carry = abap_true.
      rv_text = '1' && rv_text.
    ENDIF.
  ENDMETHOD.

  METHOD printf_decimal_multiply.
    DATA lv_index  TYPE i.
    DATA lv_digit  TYPE i.
    DATA lv_carry  TYPE i.
    DATA lv_char   TYPE string.

    lv_index = strlen( iv_value ).
    WHILE lv_index > 0.
      lv_char = substring( val = iv_value
                           off = lv_index - 1
                           len = 1 ).
      lv_digit = lv_char.
      lv_digit = lv_digit * iv_multiplier + lv_carry.
      lv_carry = lv_digit DIV 10.
      lv_digit = lv_digit MOD 10.
      rv_text = |{ lv_digit }{ rv_text }|.
      lv_index = lv_index - 1.
    ENDWHILE.
    WHILE lv_carry > 0.
      lv_digit = lv_carry MOD 10.
      lv_carry = lv_carry DIV 10.
      rv_text = |{ lv_digit }{ rv_text }|.
    ENDWHILE.
  ENDMETHOD.

  METHOD printf_group_digits.
    DATA lv_length TYPE i.
    DATA lv_index  TYPE i.

    lv_length = strlen( iv_text ).
    DO lv_length TIMES.
      lv_index = sy-index - 1.
      IF lv_index > 0 AND ( lv_length - lv_index ) MOD 3 = 0.
        rv_text = rv_text && ','.
      ENDIF.
      rv_text = rv_text && substring( val = iv_text
                                      off = lv_index
                                      len = 1 ).
    ENDDO.
  ENDMETHOD.

  METHOD printf_hex_digit.
    rv_char = substring( val = c_hex_digits
                         off = iv_value
                         len = 1 ).
  ENDMETHOD.

  METHOD printf_format_fixed.
    DATA ls_digits        TYPE ty_real_digits.
    DATA lv_digits        TYPE string.
    DATA lv_exponent      TYPE i.
    DATA lv_round_index   TYPE i.
    DATA lv_keep          TYPE i.
    DATA lv_head          TYPE string.
    DATA lv_char          TYPE string.
    DATA lv_integer_part  TYPE string.
    DATA lv_fraction      TYPE string.
    DATA lv_position      TYPE i.
    DATA lv_integer_length TYPE i.
    DATA lv_alt           TYPE abap_bool.

    ls_digits = real_to_significant_digits(
      iv_value  = iv_value
      iv_digits = 17 ).
    lv_digits = ls_digits-digits.
    lv_exponent = ls_digits-exponent.
    lv_alt = printf_has_flag( iv_flags = is_spec-flags
                              iv_flag  = '#' ).

    lv_round_index = lv_exponent + iv_precision + 2.
    IF lv_round_index > 0 AND lv_round_index <= strlen( lv_digits ).
      lv_keep = lv_round_index - 1.
      lv_char = substring( val = lv_digits
                           off = lv_round_index - 1
                           len = 1 ).
      IF lv_keep = 0.
        IF lv_char >= '5'.
          lv_head = '1'.
          lv_exponent = 0 - iv_precision.
        ELSE.
          lv_head = ''.
        ENDIF.
      ELSE.
        lv_head = substring( val = lv_digits
                             len = lv_keep ).
        IF lv_char >= '5'.
          lv_head = printf_decimal_increment( lv_head ).
          IF strlen( lv_head ) > lv_keep.
            lv_head = substring( val = lv_head
                                 len = lv_keep ).
            lv_exponent = lv_exponent + 1.
          ENDIF.
        ENDIF.
      ENDIF.
    ELSEIF lv_round_index > strlen( lv_digits ).
      lv_keep = lv_round_index - 1.
      lv_head = lv_digits && zero_string( lv_keep - strlen( lv_digits ) ).
    ELSE.
      lv_head = ''.
    ENDIF.

    lv_digits = lv_head.

    IF lv_exponent >= 0.
      lv_integer_length = lv_exponent + 1.
      IF lv_integer_length <= strlen( lv_digits ).
        lv_integer_part = substring( val = lv_digits
                                     len = lv_integer_length ).
      ELSE.
        lv_integer_part = lv_digits
          && zero_string( lv_integer_length - strlen( lv_digits ) ).
      ENDIF.
    ELSE.
      lv_integer_part = '0'.
    ENDIF.

    IF iv_precision > 0.
      DO iv_precision TIMES.
        lv_position = lv_exponent + sy-index + 1.
        IF lv_position >= 1 AND lv_position <= strlen( lv_digits ).
          lv_fraction = lv_fraction
            && substring( val = lv_digits
                          off = lv_position - 1
                          len = 1 ).
        ELSE.
          lv_fraction = lv_fraction && '0'.
        ENDIF.
      ENDDO.
    ENDIF.

    IF printf_has_flag( iv_flags = is_spec-flags
                        iv_flag  = ',' ) = abap_true.
      lv_integer_part = printf_group_digits( lv_integer_part ).
    ENDIF.

    IF iv_precision > 0.
      rv_text = lv_integer_part && '.' && lv_fraction.
    ELSEIF lv_alt = abap_true.
      rv_text = lv_integer_part && '.'.
    ELSE.
      rv_text = lv_integer_part.
    ENDIF.
  ENDMETHOD.

  METHOD printf_format_scientific.
    DATA ls_digits   TYPE ty_real_digits.
    DATA ls_round    TYPE ty_printf_round.
    DATA lv_digits   TYPE string.
    DATA lv_exponent TYPE i.
    DATA lv_keep     TYPE i.
    DATA lv_fraction TYPE string.
    DATA lv_exp_text TYPE string.
    DATA lv_exp_abs  TYPE int8.
    DATA lv_exp_sign TYPE string.
    DATA lv_alt      TYPE abap_bool.

    lv_keep = iv_precision + 1.
    IF lv_keep > 18.
      lv_keep = 18.
    ENDIF.
    ls_digits = real_to_significant_digits(
      iv_value  = iv_value
      iv_digits = 17 ).
    ls_round = printf_round_digits(
      iv_digits = ls_digits-digits
      iv_keep   = lv_keep ).
    lv_digits = ls_round-digits.
    lv_exponent = ls_digits-exponent.
    IF ls_round-overflow = abap_true.
      lv_exponent = lv_exponent + 1.
    ENDIF.
    WHILE strlen( lv_digits ) < iv_precision + 1.
      lv_digits = lv_digits && '0'.
    ENDWHILE.

    lv_alt = printf_has_flag( iv_flags = is_spec-flags
                              iv_flag  = '#' ).
    IF iv_precision > 0.
      lv_fraction = substring( val = lv_digits
                               off = 1
                               len = iv_precision ).
    ENDIF.

    lv_exp_abs = lv_exponent.
    IF lv_exp_abs < 0.
      lv_exp_abs = 0 - lv_exp_abs.
      lv_exp_sign = '-'.
    ELSE.
      lv_exp_sign = '+'.
    ENDIF.
    lv_exp_text = integer_to_text( lv_exp_abs ).
    WHILE strlen( lv_exp_text ) < 2.
      lv_exp_text = '0' && lv_exp_text.
    ENDWHILE.

    rv_text = substring( val = lv_digits
                         len = 1 ).
    IF iv_precision > 0.
      rv_text = rv_text && '.' && lv_fraction.
    ELSEIF lv_alt = abap_true.
      rv_text = rv_text && '.'.
    ENDIF.
    IF is_spec-conversion = 'E'.
      rv_text = rv_text && 'E' && lv_exp_sign && lv_exp_text.
    ELSE.
      rv_text = rv_text && 'e' && lv_exp_sign && lv_exp_text.
    ENDIF.
  ENDMETHOD.

  METHOD printf_format_general.
    DATA ls_digits        TYPE ty_real_digits.
    DATA ls_round         TYPE ty_printf_round.
    DATA lv_digits        TYPE string.
    DATA lv_exponent      TYPE i.
    DATA lv_precision     TYPE i.
    DATA lv_keep          TYPE i.
    DATA lv_fraction      TYPE string.
    DATA lv_integer_part  TYPE string.
    DATA lv_integer_length TYPE i.
    DATA lv_alt           TYPE abap_bool.
    DATA lv_exp_text      TYPE string.
    DATA lv_exp_abs       TYPE int8.
    DATA lv_exp_sign      TYPE string.

    lv_precision = iv_precision.
    IF lv_precision < 1.
      lv_precision = 1.
    ENDIF.
    lv_alt = printf_has_flag( iv_flags = is_spec-flags
                              iv_flag  = '#' ).
    lv_keep = lv_precision.
    IF lv_keep > 18.
      lv_keep = 18.
    ENDIF.

    ls_digits = real_to_significant_digits(
      iv_value  = iv_value
      iv_digits = 17 ).
    ls_round = printf_round_digits(
      iv_digits = ls_digits-digits
      iv_keep   = lv_keep ).
    lv_digits = ls_round-digits.
    lv_exponent = ls_digits-exponent.
    IF ls_round-overflow = abap_true.
      lv_exponent = lv_exponent + 1.
    ENDIF.
    WHILE strlen( lv_digits ) < lv_precision.
      lv_digits = lv_digits && '0'.
    ENDWHILE.

    IF lv_exponent < -4 OR lv_exponent >= lv_precision.
      IF lv_precision > 1.
        lv_fraction = substring( val = lv_digits
                                 off = 1
                                 len = lv_precision - 1 ).
        IF lv_alt = abap_false.
          lv_fraction = strip_trailing_zeros( lv_fraction ).
        ENDIF.
      ELSE.
        lv_fraction = ''.
      ENDIF.
      lv_exp_abs = lv_exponent.
      IF lv_exp_abs < 0.
        lv_exp_abs = 0 - lv_exp_abs.
        lv_exp_sign = '-'.
      ELSE.
        lv_exp_sign = '+'.
      ENDIF.
      lv_exp_text = integer_to_text( lv_exp_abs ).
      WHILE strlen( lv_exp_text ) < 2.
        lv_exp_text = '0' && lv_exp_text.
      ENDWHILE.
      rv_text = substring( val = lv_digits
                           len = 1 ).
      IF lv_fraction IS NOT INITIAL OR lv_alt = abap_true.
        rv_text = rv_text && '.' && lv_fraction.
      ENDIF.
      IF is_spec-conversion = 'G'.
        rv_text = rv_text && 'E' && lv_exp_sign && lv_exp_text.
      ELSE.
        rv_text = rv_text && 'e' && lv_exp_sign && lv_exp_text.
      ENDIF.
      RETURN.
    ENDIF.

    IF lv_exponent >= 0.
      lv_integer_length = lv_exponent + 1.
      IF lv_integer_length <= strlen( lv_digits ).
        lv_integer_part = substring( val = lv_digits
                                     len = lv_integer_length ).
        IF lv_integer_length < strlen( lv_digits ).
          lv_fraction = substring( val = lv_digits
                                   off = lv_integer_length ).
        ELSE.
          lv_fraction = ''.
        ENDIF.
      ELSE.
        lv_integer_part = lv_digits
          && zero_string( lv_integer_length - strlen( lv_digits ) ).
        lv_fraction = ''.
      ENDIF.
    ELSE.
      lv_integer_part = '0'.
      lv_fraction = zero_string( 0 - lv_exponent - 1 ) && lv_digits.
    ENDIF.

    IF lv_alt = abap_false.
      lv_fraction = strip_trailing_zeros( lv_fraction ).
      IF lv_fraction IS INITIAL.
        rv_text = lv_integer_part.
      ELSE.
        rv_text = lv_integer_part && '.' && lv_fraction.
      ENDIF.
    ELSE.
      rv_text = lv_integer_part && '.' && lv_fraction.
    ENDIF.
  ENDMETHOD.

  METHOD printf_round_digits.
    DATA lv_head TYPE string.
    DATA lv_char TYPE string.

    IF iv_keep <= 0.
      rs_round-digits = ''.
      RETURN.
    ENDIF.
    IF iv_keep >= strlen( iv_digits ).
      rs_round-digits = iv_digits
        && zero_string( iv_keep - strlen( iv_digits ) ).
      RETURN.
    ENDIF.

    lv_head = substring( val = iv_digits
                         len = iv_keep ).
    lv_char = substring( val = iv_digits
                         off = iv_keep
                         len = 1 ).
    IF lv_char >= '5'.
      lv_head = printf_decimal_increment( lv_head ).
      IF strlen( lv_head ) > iv_keep.
        rs_round-digits = substring( val = lv_head
                                     len = iv_keep ).
        rs_round-overflow = abap_true.
        RETURN.
      ENDIF.
    ENDIF.
    rs_round-digits = lv_head.
  ENDMETHOD.

  METHOD real_to_significant_digits.
    DATA lv_abs        TYPE f.
    DATA ls_float      TYPE zcl_sqlite_bytes=>ty_float64.
    DATA lv_mantissa   TYPE int8.
    DATA lv_binary_exp TYPE i.
    DATA lv_k          TYPE i.
    DATA lv_decimal    TYPE string.
    DATA ls_round      TYPE ty_printf_round.

    IF zcl_sqlite_bytes=>is_nan( iv_value ) = abap_true.
      rs_digits-special = 'NaN'.
      RETURN.
    ENDIF.
    IF iv_value = 0.
      rs_digits-digits = zero_string( iv_digits ).
      RETURN.
    ENDIF.
    IF iv_value < 0.
      rs_digits-negative = abap_true.
      lv_abs = 0 - iv_value.
    ELSE.
      lv_abs = iv_value.
    ENDIF.
    IF lv_abs > c_max_real.
      rs_digits-special = 'Inf'.
      RETURN.
    ENDIF.

    ls_float = zcl_sqlite_bytes=>f64_from_f( lv_abs ).
    IF ls_float-exponent = 0.
      lv_mantissa = ls_float-mantissa.
      lv_binary_exp = -1074.
    ELSE.
      lv_mantissa = ls_float-mantissa + 4503599627370496.
      lv_binary_exp = ls_float-exponent - 1023 - 52.
    ENDIF.

    lv_decimal = integer_to_text( lv_mantissa ).
    IF lv_binary_exp >= 0.
      DO lv_binary_exp TIMES.
        lv_decimal = printf_decimal_multiply(
          iv_value      = lv_decimal
          iv_multiplier = 2 ).
      ENDDO.
      rs_digits-exponent = strlen( lv_decimal ) - 1.
    ELSE.
      lv_k = 0 - lv_binary_exp.
      DO lv_k TIMES.
        lv_decimal = printf_decimal_multiply(
          iv_value      = lv_decimal
          iv_multiplier = 5 ).
      ENDDO.
      rs_digits-exponent = strlen( lv_decimal ) - 1 - lv_k.
    ENDIF.

    ls_round = printf_round_digits(
      iv_digits = lv_decimal
      iv_keep   = iv_digits ).
    rs_digits-digits = ls_round-digits.
    IF ls_round-overflow = abap_true.
      rs_digits-exponent = rs_digits-exponent + 1.
    ENDIF.
  ENDMETHOD.

  METHOD function_char.
    DATA lv_data TYPE xstring.
    DATA lv_text TYPE string.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA lv_code TYPE int8.

    LOOP AT it_values INTO lo_value.
      lv_code = integer_of( lo_value ).
      IF lv_code < 0 OR lv_code > 1114111
          OR ( lv_code >= 55296 AND lv_code <= 57343 ).
        lv_code = 65533.
      ENDIF.
      lv_data = lv_data && utf8_encode_codepoint( lv_code ).
    ENDLOOP.
    TRY.
        lv_text = zcl_sqlite_utf8=>decode( lv_data ).
      CATCH cx_sy_conversion_codepage.
        lv_text = ''.
    ENDTRY.
    ro_value = zcl_sqlite_value=>text( lv_text ).
  ENDMETHOD.

  METHOD function_unicode.
    DATA lv_data TYPE xstring.
    DATA lv_code TYPE int8.

    IF io_value->is_null( ) = abap_true.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.
    IF io_value->value_type( ) = zcl_sqlite_value=>c_blob.
      lv_data = io_value->as_blob( ).
    ELSE.
      TRY.
          lv_data = zcl_sqlite_utf8=>encode( cast_to_text( io_value )->as_text( ) ).
        CATCH cx_sy_conversion_codepage.
          lv_data = ''.
      ENDTRY.
    ENDIF.
    IF xstrlen( lv_data ) = 0.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.
    lv_code = utf8_first_codepoint( lv_data ).
    ro_value = zcl_sqlite_value=>integer( lv_code ).
  ENDMETHOD.

  METHOD function_zeroblob.
    DATA lv_count   TYPE int8.
    DATA lv_count_i TYPE i.

    lv_count = integer_of( io_value ).
    IF lv_count < 0.
      lv_count = 0.
    ENDIF.
    IF lv_count > c_max_blob_size.
      raise_error( 'string or blob too big' ).
    ENDIF.
    lv_count_i = lv_count.
    ro_value = zcl_sqlite_value=>blob( zero_bytes( lv_count_i ) ).
  ENDMETHOD.

  METHOD function_randomblob.
    DATA lo_random  TYPE REF TO cl_abap_random.
    DATA lv_count   TYPE int8.
    DATA lv_count_i TYPE i.
    DATA lv_data    TYPE xstring.
    DATA lv_random  TYPE int8.
    DATA lv_bytes   TYPE xstring.
    DATA lv_index   TYPE i.
    DATA lv_byte    TYPE int8.

    lv_count = integer_of( io_value ).
    IF lv_count < 1.
      lv_count = 1.
    ENDIF.
    IF lv_count > c_max_random_blob_size.
      raise_error( 'string or blob too big' ).
    ENDIF.
    lv_count_i = lv_count.
    lv_data = zero_bytes( lv_count_i ).
    TRY.
        lo_random = cl_abap_random=>create( ).
      CATCH cx_abap_random.
        raise_error( 'random number generation failed' ).
    ENDTRY.
    lv_index = 0.
    WHILE lv_index < lv_count_i.
      TRY.
          lv_random = lo_random->int( ).
        CATCH cx_abap_random.
          raise_error( 'random number generation failed' ).
      ENDTRY.
      lv_bytes = int8_to_bytes( lv_random ).
      DO 8 TIMES.
        IF lv_index >= lv_count_i.
          EXIT.
        ENDIF.
        TRY.
            lv_byte = zcl_sqlite_bytes=>read_u8(
              iv_data   = lv_bytes
              iv_offset = sy-index - 1 ).
            lv_data = zcl_sqlite_bytes=>write_u8(
              iv_data   = lv_data
              iv_offset = lv_index
              iv_value  = lv_byte ).
          CATCH cx_sy_range_out_of_bounds cx_sy_conversion_overflow.
            raise_error( 'random blob generation failed' ).
        ENDTRY.
        lv_index = lv_index + 1.
      ENDDO.
    ENDWHILE.
    ro_value = zcl_sqlite_value=>blob( lv_data ).
  ENDMETHOD.

  METHOD function_like.
    DATA lv_pattern TYPE string.
    DATA lv_text    TYPE string.
    DATA lv_escape  TYPE string.
    DATA lv_match   TYPE abap_bool.

    IF it_values[ 1 ]->is_null( ) = abap_true
        OR it_values[ 2 ]->is_null( ) = abap_true.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.
    IF lines( it_values ) = 3.
      IF it_values[ 3 ]->is_null( ) = abap_true.
        ro_value = zcl_sqlite_value=>null( ).
        RETURN.
      ENDIF.
      lv_escape = cast_to_text( it_values[ 3 ] )->as_text( ).
      IF strlen( lv_escape ) <> 1.
        raise_error( 'ESCAPE expression must be a single character' ).
      ENDIF.
    ENDIF.
    lv_pattern = cast_to_text( it_values[ 1 ] )->as_text( ).
    lv_text = cast_to_text( it_values[ 2 ] )->as_text( ).
    lv_match = like_match(
      iv_text    = lv_text
      iv_pattern = lv_pattern
      iv_escape  = lv_escape ).
    ro_value = zcl_sqlite_value=>integer( bool_to_int( lv_match ) ).
  ENDMETHOD.

  METHOD function_glob.
    DATA lv_pattern TYPE string.
    DATA lv_text    TYPE string.
    DATA lv_match   TYPE abap_bool.

    IF it_values[ 1 ]->is_null( ) = abap_true
        OR it_values[ 2 ]->is_null( ) = abap_true.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.
    lv_pattern = cast_to_text( it_values[ 1 ] )->as_text( ).
    lv_text = cast_to_text( it_values[ 2 ] )->as_text( ).
    lv_match = glob_match(
      iv_text    = lv_text
      iv_pattern = lv_pattern ).
    ro_value = zcl_sqlite_value=>integer( bool_to_int( lv_match ) ).
  ENDMETHOD.

  METHOD utf8_encode_codepoint.
    IF iv_code < 128.
      rv_data = byte_xstring( iv_code ).
    ELSEIF iv_code < 2048.
      rv_data = byte_xstring( 192 + iv_code DIV 64 )
        && byte_xstring( 128 + iv_code MOD 64 ).
    ELSEIF iv_code < 65536.
      rv_data = byte_xstring( 224 + iv_code DIV 4096 )
        && byte_xstring( 128 + ( iv_code DIV 64 ) MOD 64 )
        && byte_xstring( 128 + iv_code MOD 64 ).
    ELSE.
      rv_data = byte_xstring( 240 + iv_code DIV 262144 )
        && byte_xstring( 128 + ( iv_code DIV 4096 ) MOD 64 )
        && byte_xstring( 128 + ( iv_code DIV 64 ) MOD 64 )
        && byte_xstring( 128 + iv_code MOD 64 ).
    ENDIF.
  ENDMETHOD.

  METHOD utf8_first_codepoint.
    DATA lv_b1 TYPE int8.
    DATA lv_b2 TYPE int8.
    DATA lv_b3 TYPE int8.
    DATA lv_b4 TYPE int8.

    TRY.
        lv_b1 = zcl_sqlite_bytes=>read_u8(
          iv_data   = iv_data
          iv_offset = 0 ).
        IF lv_b1 < 128.
          rv_code = lv_b1.
        ELSEIF lv_b1 >= 194 AND lv_b1 <= 223 AND xstrlen( iv_data ) >= 2.
          lv_b2 = zcl_sqlite_bytes=>read_u8(
            iv_data   = iv_data
            iv_offset = 1 ).
          IF lv_b2 >= 128 AND lv_b2 <= 191.
            rv_code = ( lv_b1 - 192 ) * 64 + ( lv_b2 - 128 ).
          ELSE.
            rv_code = 65533.
          ENDIF.
        ELSEIF lv_b1 >= 224 AND lv_b1 <= 239 AND xstrlen( iv_data ) >= 3.
          lv_b2 = zcl_sqlite_bytes=>read_u8(
            iv_data   = iv_data
            iv_offset = 1 ).
          lv_b3 = zcl_sqlite_bytes=>read_u8(
            iv_data   = iv_data
            iv_offset = 2 ).
          IF lv_b2 >= 128 AND lv_b2 <= 191
              AND lv_b3 >= 128 AND lv_b3 <= 191.
            rv_code = ( lv_b1 - 224 ) * 4096
              + ( lv_b2 - 128 ) * 64
              + ( lv_b3 - 128 ).
          ELSE.
            rv_code = 65533.
          ENDIF.
        ELSEIF lv_b1 >= 240 AND lv_b1 <= 244 AND xstrlen( iv_data ) >= 4.
          lv_b2 = zcl_sqlite_bytes=>read_u8(
            iv_data   = iv_data
            iv_offset = 1 ).
          lv_b3 = zcl_sqlite_bytes=>read_u8(
            iv_data   = iv_data
            iv_offset = 2 ).
          lv_b4 = zcl_sqlite_bytes=>read_u8(
            iv_data   = iv_data
            iv_offset = 3 ).
          IF lv_b2 >= 128 AND lv_b2 <= 191
              AND lv_b3 >= 128 AND lv_b3 <= 191
              AND lv_b4 >= 128 AND lv_b4 <= 191.
            rv_code = ( lv_b1 - 240 ) * 262144
              + ( lv_b2 - 128 ) * 4096
              + ( lv_b3 - 128 ) * 64
              + ( lv_b4 - 128 ).
          ELSE.
            rv_code = 65533.
          ENDIF.
        ELSE.
          rv_code = 65533.
        ENDIF.
      CATCH cx_sy_range_out_of_bounds.
        rv_code = 65533.
    ENDTRY.
  ENDMETHOD.

  METHOD byte_xstring.
    DATA lv_data TYPE xstring VALUE '00'.

    TRY.
        rv_data = zcl_sqlite_bytes=>write_u8(
          iv_data   = lv_data
          iv_offset = 0
          iv_value  = iv_value ).
      CATCH cx_sy_range_out_of_bounds cx_sy_conversion_overflow.
        rv_data = ''.
    ENDTRY.
  ENDMETHOD.

  METHOD zero_bytes.
    DO iv_count TIMES.
      rv_data = rv_data && c_zero_byte.
    ENDDO.
  ENDMETHOD.

  METHOD nul_text.
    TRY.
        rv_text = zcl_sqlite_utf8=>decode( '00' ).
      CATCH cx_sy_conversion_codepage.
        rv_text = ''.
    ENDTRY.
  ENDMETHOD.

  METHOD evaluate_datetime_function.
    DATA ls_datetime TYPE ty_datetime.
    DATA lo_value    TYPE REF TO zcl_sqlite_value.
    DATA lv_text     TYPE string.
    DATA lv_index    TYPE i.
    DATA lv_ijd_f    TYPE f.

    IF lines( it_values ) = 0.
      ls_datetime = current_datetime( ).
    ELSE.
      ls_datetime = parse_datetime_value( it_values[ 1 ] ).
    ENDIF.

    IF ls_datetime-valid_ijd = abap_false
        AND ls_datetime-is_raw = abap_false.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.

    LOOP AT it_values INTO lo_value FROM 2.
      lv_index = sy-tabix - 1.
      IF lo_value->is_null( ) = abap_true.
        ro_value = zcl_sqlite_value=>null( ).
        RETURN.
      ENDIF.
      lv_text = cast_to_text( lo_value )->as_text( ).
      ls_datetime = apply_modifier(
        iv_modifier = lv_text
        iv_index    = lv_index
        is_datetime = ls_datetime ).
      IF ls_datetime-ok = abap_false.
        ro_value = zcl_sqlite_value=>null( ).
        RETURN.
      ENDIF.
    ENDLOOP.

    IF ls_datetime-valid_ijd = abap_false
        OR valid_ijd( ls_datetime-ijd ) = abap_false.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.

    lv_ijd_f = ls_datetime-ijd.
    CASE iv_kind.
      WHEN 'date'.
        ro_value = zcl_sqlite_value=>text( format_date_value( ls_datetime ) ).
      WHEN 'time'.
        ro_value = zcl_sqlite_value=>text( format_time_value( ls_datetime ) ).
      WHEN 'datetime'.
        ro_value = zcl_sqlite_value=>text( format_datetime_value( ls_datetime ) ).
      WHEN 'julianday'.
        ro_value = zcl_sqlite_value=>real( lv_ijd_f / c_ms_per_day ).
      WHEN 'unixepoch'.
        IF ls_datetime-use_subsec = abap_true.
          ro_value = zcl_sqlite_value=>real( ( lv_ijd_f - c_unix_epoch_ijd_f ) / c_ms_per_second ).
        ELSE.
          ro_value = zcl_sqlite_value=>integer( ls_datetime-ijd DIV 1000 - 210866760000 ).
        ENDIF.
      WHEN OTHERS.
        ro_value = zcl_sqlite_value=>null( ).
    ENDCASE.
  ENDMETHOD.

  METHOD evaluate_strftime.
    DATA ls_datetime TYPE ty_datetime.
    DATA lo_value    TYPE REF TO zcl_sqlite_value.
    DATA lv_format   TYPE string.
    DATA lv_text     TYPE string.
    DATA lv_index    TYPE i.

    IF lines( it_values ) = 0.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.
    IF it_values[ 1 ]->is_null( ) = abap_true.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.
    lv_format = cast_to_text( it_values[ 1 ] )->as_text( ).

    IF lines( it_values ) = 1.
      ls_datetime = current_datetime( ).
    ELSE.
      ls_datetime = parse_datetime_value( it_values[ 2 ] ).
    ENDIF.
    IF ls_datetime-valid_ijd = abap_false
        AND ls_datetime-is_raw = abap_false.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.

    LOOP AT it_values INTO lo_value FROM 3.
      lv_index = sy-tabix.
      IF lo_value->is_null( ) = abap_true.
        ro_value = zcl_sqlite_value=>null( ).
        RETURN.
      ENDIF.
      lv_text = cast_to_text( lo_value )->as_text( ).
      ls_datetime = apply_modifier(
        iv_modifier = lv_text
        iv_index    = lv_index - 1
        is_datetime = ls_datetime ).
      IF ls_datetime-ok = abap_false.
        ro_value = zcl_sqlite_value=>null( ).
        RETURN.
      ENDIF.
    ENDLOOP.

    IF ls_datetime-valid_ijd = abap_false
        OR valid_ijd( ls_datetime-ijd ) = abap_false.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.

    ro_value = format_strftime(
      iv_format   = lv_format
      is_datetime = ls_datetime ).
  ENDMETHOD.

  METHOD parse_datetime_value.
    DATA lv_text TYPE string.
    DATA lv_real TYPE f.
    DATA lv_ms   TYPE f.

    CASE io_value->value_type( ).
      WHEN zcl_sqlite_value=>c_null.
        RETURN.
      WHEN zcl_sqlite_value=>c_integer OR zcl_sqlite_value=>c_real.
        lv_real = real_of( io_value ).
        rs_datetime-is_raw = abap_true.
        rs_datetime-raw_seconds = lv_real.
        IF lv_real >= 0 AND lv_real < c_max_raw_jd.
          lv_ms = lv_real * c_ms_per_day + c_half.
          rs_datetime-ijd = truncate_real( lv_ms ).
          rs_datetime-valid_ijd = valid_ijd( rs_datetime-ijd ).
        ENDIF.
      WHEN zcl_sqlite_value=>c_text.
        lv_text = io_value->as_text( ).
        rs_datetime = parse_date_or_time( lv_text ).
      WHEN OTHERS.
        RETURN.
    ENDCASE.
  ENDMETHOD.

  METHOD parse_date_or_time.
    DATA lv_lower TYPE string.
    DATA lv_real  TYPE f.
    DATA lv_ms    TYPE f.

    rs_datetime = parse_date_text(
      iv_text   = iv_text
      iv_offset = 1 ).
    IF rs_datetime-ok = abap_true.
      RETURN.
    ENDIF.
    CLEAR rs_datetime.
    rs_datetime = parse_time_text(
      iv_text     = iv_text
      iv_offset   = 1
      iv_has_date = abap_false ).
    IF rs_datetime-ok = abap_true.
      RETURN.
    ENDIF.
    CLEAR rs_datetime.

    lv_lower = to_lower( iv_text ).
    CASE lv_lower.
      WHEN 'now'.
        rs_datetime = current_datetime( ).
        RETURN.
      WHEN 'subsec' OR 'subsecond'.
        IF is_full_numeric_text( iv_text ) = abap_false.
          rs_datetime = current_datetime( ).
          rs_datetime-use_subsec = abap_true.
          RETURN.
        ENDIF.
    ENDCASE.

    IF is_full_numeric_text( iv_text ) = abap_true.
      lv_real = real_from_text( iv_text ).
      rs_datetime-is_raw = abap_true.
      rs_datetime-raw_seconds = lv_real.
      IF lv_real >= 0 AND lv_real < c_max_raw_jd.
        lv_ms = lv_real * c_ms_per_day + c_half.
        rs_datetime-ijd = truncate_real( lv_ms ).
        rs_datetime-valid_ijd = valid_ijd( rs_datetime-ijd ).
      ENDIF.
    ENDIF.
  ENDMETHOD.

  METHOD parse_date_text.
    DATA cs_datetime TYPE ty_datetime.
    DATA lv_pos      TYPE i.
    DATA lv_length   TYPE i.
    DATA lv_negative TYPE abap_bool.
    DATA lv_year     TYPE i.
    DATA lv_month    TYPE i.
    DATA lv_day      TYPE i.
    DATA lv_char     TYPE string.
    DATA ls_parse    TYPE ty_digit_parse.

    cs_datetime-ok = abap_false.
    lv_length = strlen( iv_text ).
    lv_pos = iv_offset.
    IF text_char( iv_text   = iv_text
                  iv_offset = lv_pos ) = '-'.
      lv_negative = abap_true.
      lv_pos = lv_pos + 1.
    ENDIF.

    ls_parse = parse_digits(
      iv_text   = iv_text
      iv_offset = lv_pos
      iv_count  = 4
      iv_min    = 0
      iv_max    = 9999 ).
    IF ls_parse-ok = abap_false.
      RETURN.
    ENDIF.
    lv_year = ls_parse-value.
    IF lv_negative = abap_true.
      lv_year = 0 - lv_year.
    ENDIF.
    lv_pos = ls_parse-next_offset.
    IF text_char( iv_text   = iv_text
                  iv_offset = lv_pos ) <> '-'.
      RETURN.
    ENDIF.
    lv_pos = lv_pos + 1.

    ls_parse = parse_digits(
      iv_text   = iv_text
      iv_offset = lv_pos
      iv_count  = 2
      iv_min    = 1
      iv_max    = 12 ).
    IF ls_parse-ok = abap_false.
      RETURN.
    ENDIF.
    lv_month = ls_parse-value.
    lv_pos = ls_parse-next_offset.
    IF text_char( iv_text   = iv_text
                  iv_offset = lv_pos ) <> '-'.
      RETURN.
    ENDIF.
    lv_pos = lv_pos + 1.

    ls_parse = parse_digits(
      iv_text   = iv_text
      iv_offset = lv_pos
      iv_count  = 2
      iv_min    = 1
      iv_max    = 31 ).
    IF ls_parse-ok = abap_false.
      RETURN.
    ENDIF.
    lv_day = ls_parse-value.
    lv_pos = ls_parse-next_offset.

    WHILE lv_pos <= lv_length.
      lv_char = text_char( iv_text   = iv_text
                           iv_offset = lv_pos ).
      IF is_space_char( lv_char ) = abap_true OR lv_char = 'T'.
        lv_pos = lv_pos + 1.
      ELSE.
        EXIT.
      ENDIF.
    ENDWHILE.

    IF lv_pos > lv_length.
      cs_datetime-ijd = make_ijd(
        iv_year   = lv_year
        iv_month  = lv_month
        iv_day    = lv_day
        iv_hour   = 0
        iv_minute = 0
        iv_second = 0 ).
      cs_datetime-valid_ijd = valid_ijd( cs_datetime-ijd ).
      cs_datetime-is_raw = abap_false.
      cs_datetime-ok = cs_datetime-valid_ijd.
      rs_datetime = cs_datetime.
      RETURN.
    ENDIF.

    rs_datetime = parse_time_text(
      iv_text     = iv_text
      iv_offset   = lv_pos
      iv_has_date = abap_true
      iv_year     = lv_year
      iv_month    = lv_month
      iv_day      = lv_day ).
  ENDMETHOD.

  METHOD parse_time_text.
    DATA cs_datetime TYPE ty_datetime.
    DATA lv_pos      TYPE i.
    DATA lv_length   TYPE i.
    DATA lv_hour     TYPE i.
    DATA lv_minute   TYPE i.
    DATA lv_second   TYPE i.
    DATA lv_fraction TYPE f.
    DATA lv_scale    TYPE f.
    DATA lv_digit    TYPE i.
    DATA lv_char     TYPE string.
    DATA lv_tz       TYPE i.
    DATA lv_year     TYPE i.
    DATA lv_month    TYPE i.
    DATA lv_day      TYPE i.
    DATA ls_parse    TYPE ty_digit_parse.
    DATA ls_tz       TYPE ty_timezone_parse.

    cs_datetime-ok = abap_false.
    lv_length = strlen( iv_text ).
    lv_pos = iv_offset.
    ls_parse = parse_digits(
      iv_text   = iv_text
      iv_offset = lv_pos
      iv_count  = 2
      iv_min    = 0
      iv_max    = 24 ).
    IF ls_parse-ok = abap_false.
      RETURN.
    ENDIF.
    lv_hour = ls_parse-value.
    lv_pos = ls_parse-next_offset.
    IF text_char( iv_text   = iv_text
                  iv_offset = lv_pos ) <> ':'.
      RETURN.
    ENDIF.
    lv_pos = lv_pos + 1.

    ls_parse = parse_digits(
      iv_text   = iv_text
      iv_offset = lv_pos
      iv_count  = 2
      iv_min    = 0
      iv_max    = 59 ).
    IF ls_parse-ok = abap_false.
      RETURN.
    ENDIF.
    lv_minute = ls_parse-value.
    lv_pos = ls_parse-next_offset.

    IF text_char( iv_text   = iv_text
                  iv_offset = lv_pos ) = ':'.
      lv_pos = lv_pos + 1.
      ls_parse = parse_digits(
        iv_text   = iv_text
        iv_offset = lv_pos
        iv_count  = 2
        iv_min    = 0
        iv_max    = 59 ).
      IF ls_parse-ok = abap_false.
        RETURN.
      ENDIF.
      lv_second = ls_parse-value.
      lv_pos = ls_parse-next_offset.

      IF text_char( iv_text   = iv_text
                    iv_offset = lv_pos ) = '.'
          AND is_digit_char( text_char(
            iv_text   = iv_text
            iv_offset = lv_pos + 1 ) ) = abap_true.
        lv_pos = lv_pos + 1.
        lv_scale = 1.
        WHILE lv_pos <= lv_length.
          lv_char = text_char( iv_text   = iv_text
                               iv_offset = lv_pos ).
          IF is_digit_char( lv_char ) = abap_false.
            EXIT.
          ENDIF.
          lv_digit = lv_char.
          lv_fraction = lv_fraction * 10 + lv_digit.
          lv_scale = lv_scale * 10.
          lv_pos = lv_pos + 1.
        ENDWHILE.
        IF lv_scale > 0.
          lv_fraction = lv_fraction / lv_scale.
        ENDIF.
        IF lv_fraction > c_subsec_limit.
          lv_fraction = c_subsec_limit.
        ENDIF.
      ENDIF.
    ENDIF.

    IF lv_hour = 24
        AND ( lv_minute <> 0 OR lv_second <> 0 OR lv_fraction <> 0 ).
      RETURN.
    ENDIF.

    ls_tz = parse_timezone(
      iv_text   = iv_text
      iv_offset = lv_pos ).
    IF ls_tz-ok = abap_false.
      RETURN.
    ENDIF.
    lv_tz = ls_tz-tz.

    IF iv_has_date = abap_true.
      lv_year = iv_year.
      lv_month = iv_month.
      lv_day = iv_day.
      IF lv_hour = 24.
        lv_hour = 0.
        lv_day = lv_day + 1.
        IF lv_day > days_of_month(
            iv_year  = lv_year
            iv_month = lv_month ).
          lv_day = 1.
          lv_month = lv_month + 1.
          IF lv_month > 12.
            lv_month = 1.
            lv_year = lv_year + 1.
          ENDIF.
        ENDIF.
      ENDIF.
    ELSE.
      lv_year = 2000.
      lv_month = 1.
      lv_day = 1.
      IF lv_hour = 24.
        lv_hour = 0.
        lv_day = 2.
      ENDIF.
    ENDIF.

    cs_datetime-ijd = make_ijd(
      iv_year   = lv_year
      iv_month  = lv_month
      iv_day    = lv_day
      iv_hour   = lv_hour
      iv_minute = lv_minute
      iv_second = lv_second + lv_fraction
      iv_tz     = lv_tz ).
    cs_datetime-valid_ijd = valid_ijd( cs_datetime-ijd ).
    cs_datetime-is_raw = abap_false.
    cs_datetime-ok = cs_datetime-valid_ijd.
    rs_datetime = cs_datetime.
  ENDMETHOD.

  METHOD parse_timezone.
    DATA lv_pos    TYPE i.
    DATA lv_length TYPE i.
    DATA lv_char   TYPE string.
    DATA lv_sign   TYPE i.
    DATA ls_parse  TYPE ty_digit_parse.

    lv_pos = iv_offset.
    lv_length = strlen( iv_text ).
    WHILE lv_pos <= lv_length.
      lv_char = text_char( iv_text   = iv_text
                           iv_offset = lv_pos ).
      IF is_space_char( lv_char ) = abap_false.
        EXIT.
      ENDIF.
      lv_pos = lv_pos + 1.
    ENDWHILE.

    rs_parse-ok = abap_true.
    rs_parse-next_offset = lv_pos.
    IF lv_pos > lv_length.
      RETURN.
    ENDIF.

    lv_char = text_char( iv_text   = iv_text
                         iv_offset = lv_pos ).
    CASE lv_char.
      WHEN 'Z' OR 'z'.
        lv_pos = lv_pos + 1.
        WHILE lv_pos <= lv_length.
          lv_char = text_char( iv_text   = iv_text
                               iv_offset = lv_pos ).
          IF is_space_char( lv_char ) = abap_false.
            rs_parse-ok = abap_false.
            RETURN.
          ENDIF.
          lv_pos = lv_pos + 1.
        ENDWHILE.
        rs_parse-next_offset = lv_pos.
      WHEN '+' OR '-'.
        IF lv_char = '-'.
          lv_sign = -1.
        ELSE.
          lv_sign = 1.
        ENDIF.
        lv_pos = lv_pos + 1.
        ls_parse = parse_digits(
          iv_text   = iv_text
          iv_offset = lv_pos
          iv_count  = 2
          iv_min    = 0
          iv_max    = 14 ).
        IF ls_parse-ok = abap_false.
          rs_parse-ok = abap_false.
          RETURN.
        ENDIF.
        rs_parse-tz = ls_parse-value * 60.
        lv_pos = ls_parse-next_offset.
        IF text_char( iv_text   = iv_text
                      iv_offset = lv_pos ) <> ':'.
          rs_parse-ok = abap_false.
          RETURN.
        ENDIF.
        lv_pos = lv_pos + 1.
        ls_parse = parse_digits(
          iv_text   = iv_text
          iv_offset = lv_pos
          iv_count  = 2
          iv_min    = 0
          iv_max    = 59 ).
        IF ls_parse-ok = abap_false.
          rs_parse-ok = abap_false.
          RETURN.
        ENDIF.
        rs_parse-tz = ( rs_parse-tz + ls_parse-value ) * lv_sign.
        lv_pos = ls_parse-next_offset.
        WHILE lv_pos <= lv_length.
          lv_char = text_char( iv_text   = iv_text
                               iv_offset = lv_pos ).
          IF is_space_char( lv_char ) = abap_false.
            rs_parse-ok = abap_false.
            RETURN.
          ENDIF.
          lv_pos = lv_pos + 1.
        ENDWHILE.
        rs_parse-next_offset = lv_pos.
      WHEN OTHERS.
        rs_parse-ok = abap_false.
    ENDCASE.
  ENDMETHOD.

  METHOD apply_modifier.
    DATA lv_lower TYPE string.
    DATA lv_char  TYPE string.

    rs_datetime = is_datetime.
    rs_datetime-ok = abap_false.
    lv_lower = to_lower( iv_modifier ).

    IF lv_lower = 'start of day'
        OR lv_lower = 'start of month'
        OR lv_lower = 'start of year'
        OR ( strlen( lv_lower ) >= 8
          AND substring( val = lv_lower
                         len = 7 ) = 'weekday'
          AND is_space_char( text_char( iv_text   = lv_lower
                                        iv_offset = 8 ) ) = abap_true ).
      rs_datetime = apply_calendar_modifier(
        iv_modifier = lv_lower
        is_datetime = rs_datetime ).
      RETURN.
    ENDIF.

    lv_char = text_char( iv_text   = iv_modifier
                         iv_offset = 1 ).
    IF is_digit_char( lv_char ) = abap_true
        OR lv_char = '+' OR lv_char = '-'.
      rs_datetime = apply_unit_modifier(
        iv_modifier = iv_modifier
        is_datetime = rs_datetime ).
      RETURN.
    ENDIF.

    IF lv_lower = 'auto'.
      IF iv_index > 1.
        RETURN.
      ENDIF.
      IF rs_datetime-is_raw = abap_false
          OR rs_datetime-valid_ijd = abap_true.
        rs_datetime-is_raw = abap_false.
        rs_datetime-ok = abap_true.
      ELSEIF rs_datetime-raw_seconds >= -210866760000
          AND rs_datetime-raw_seconds <= 253402300799.
        rs_datetime-ijd = truncate_real( rs_datetime-raw_seconds * 1000 + c_unix_epoch_ijd_f + c_half ).
        rs_datetime-valid_ijd = valid_ijd( rs_datetime-ijd ).
        rs_datetime-is_raw = abap_false.
        rs_datetime-ok = rs_datetime-valid_ijd.
      ELSE.
        rs_datetime-valid_ijd = abap_false.
        rs_datetime-ok = abap_true.
      ENDIF.
      RETURN.
    ENDIF.

    IF lv_lower = 'unixepoch'.
      IF iv_index > 1 OR rs_datetime-is_raw = abap_false.
        RETURN.
      ENDIF.
      IF rs_datetime-raw_seconds >= -210866760000
          AND rs_datetime-raw_seconds <= 253402300799.
        rs_datetime-ijd = truncate_real( rs_datetime-raw_seconds * 1000 + c_unix_epoch_ijd_f + c_half ).
        rs_datetime-valid_ijd = valid_ijd( rs_datetime-ijd ).
        rs_datetime-is_raw = abap_false.
        rs_datetime-ok = rs_datetime-valid_ijd.
      ENDIF.
      RETURN.
    ENDIF.

    IF lv_lower = 'julianday'.
      IF iv_index > 1.
        RETURN.
      ENDIF.
      IF rs_datetime-is_raw = abap_true
          AND rs_datetime-valid_ijd = abap_true.
        rs_datetime-is_raw = abap_false.
        rs_datetime-ok = abap_true.
      ENDIF.
      RETURN.
    ENDIF.

    IF lv_lower = 'utc' OR lv_lower = 'localtime'.
      rs_datetime-ok = abap_true.
      RETURN.
    ENDIF.

    IF lv_lower = 'subsec' OR lv_lower = 'subsecond'.
      rs_datetime-use_subsec = abap_true.
      rs_datetime-ok = abap_true.
    ENDIF.
  ENDMETHOD.

  METHOD apply_calendar_modifier.
    DATA lv_parts   TYPE ty_date_parts.
    DATA lv_text    TYPE string.
    DATA lv_real     TYPE f.
    DATA lv_real_int TYPE f.
    DATA lv_integer  TYPE i.
    DATA lv_current  TYPE i.
    DATA lv_target   TYPE i.

    rs_datetime = is_datetime.
    rs_datetime-ok = abap_false.

    IF iv_modifier = 'start of day'
        OR iv_modifier = 'start of month'
        OR iv_modifier = 'start of year'.
      IF rs_datetime-valid_ijd = abap_false.
        RETURN.
      ENDIF.
      lv_parts = parts_from_ijd( rs_datetime-ijd ).
      lv_parts-hour = 0.
      lv_parts-minute = 0.
      lv_parts-second = 0.
      lv_parts-millisecond = 0.
      IF iv_modifier = 'start of month' OR iv_modifier = 'start of year'.
        lv_parts-day = 1.
      ENDIF.
      IF iv_modifier = 'start of year'.
        lv_parts-month = 1.
      ENDIF.
      rs_datetime-ijd = make_ijd(
        iv_year   = lv_parts-year
        iv_month  = lv_parts-month
        iv_day    = lv_parts-day
        iv_hour   = 0
        iv_minute = 0
        iv_second = 0 ).
      rs_datetime-valid_ijd = valid_ijd( rs_datetime-ijd ).
      rs_datetime-ok = rs_datetime-valid_ijd.
      RETURN.
    ENDIF.

    IF strlen( iv_modifier ) < 8
        OR substring( val = iv_modifier
                      len = 7 ) <> 'weekday'
        OR is_space_char( text_char( iv_text   = iv_modifier
                                     iv_offset = 8 ) ) = abap_false.
      RETURN.
    ENDIF.
    lv_text = substring( val = iv_modifier
                         off = 8 ).
    IF is_full_numeric_text( lv_text ) = abap_false.
      RETURN.
    ENDIF.
    lv_real = real_from_text( lv_text ).
    IF lv_real < -6 OR lv_real > 6.
      RETURN.
    ENDIF.
    lv_integer = truncate_real( lv_real ).
    lv_real_int = lv_integer.
    IF lv_real <> lv_real_int.
      RETURN.
    ENDIF.
    IF rs_datetime-valid_ijd = abap_false.
      RETURN.
    ENDIF.
    lv_current = days_after_sunday( rs_datetime-ijd ).
    IF lv_integer >= 0.
      lv_target = lv_integer.
    ELSE.
      lv_target = 0 - lv_integer.
    ENDIF.
    IF lv_current <> lv_target.
      IF lv_current > lv_target.
        lv_current = lv_current - 7.
      ENDIF.
      rs_datetime-ijd = rs_datetime-ijd
        + ( lv_target - lv_current ) * 86400000.
      IF lv_integer < 0.
        rs_datetime-ijd = rs_datetime-ijd - 7 * 86400000.
      ENDIF.
    ENDIF.
    rs_datetime-valid_ijd = valid_ijd( rs_datetime-ijd ).
    rs_datetime-ok = rs_datetime-valid_ijd.
  ENDMETHOD.

  METHOD apply_unit_modifier.
    DATA lv_real     TYPE f.
    DATA lv_integer  TYPE i.
    DATA lv_fraction TYPE f.
    DATA lv_ms       TYPE f.
    DATA lv_rounder  TYPE f.
    DATA lv_position TYPE i.
    DATA lv_length   TYPE i.
    DATA lv_char     TYPE string.
    DATA lv_unit     TYPE string.
    DATA lv_number   TYPE string.
    DATA lv_factor   TYPE f.
    DATA lv_limit    TYPE f.
    DATA lv_parts    TYPE ty_date_parts.

    rs_datetime = is_datetime.
    rs_datetime-ok = abap_false.

    lv_length = strlen( iv_modifier ).
    lv_position = 1.
    WHILE lv_position <= lv_length.
      lv_char = text_char( iv_text   = iv_modifier
                           iv_offset = lv_position ).
      IF is_space_char( lv_char ) = abap_true OR lv_char = ':'.
        EXIT.
      ENDIF.
      lv_position = lv_position + 1.
    ENDWHILE.
    IF lv_position = 1 OR lv_position > lv_length.
      RETURN.
    ENDIF.
    lv_number = substring( val = iv_modifier
                           len = lv_position - 1 ).
    IF is_full_numeric_text( lv_number ) = abap_false.
      RETURN.
    ENDIF.
    lv_real = real_from_text( lv_number ).

    WHILE lv_position <= lv_length.
      lv_char = text_char( iv_text   = iv_modifier
                           iv_offset = lv_position ).
      IF is_space_char( lv_char ) = abap_false.
        EXIT.
      ENDIF.
      lv_position = lv_position + 1.
    ENDWHILE.
    IF lv_position > lv_length.
      RETURN.
    ENDIF.
    lv_unit = to_lower( substring( val = iv_modifier
                                   off = lv_position - 1 ) ).

    CASE lv_unit.
      WHEN 'second' OR 'seconds'.
        lv_factor = 1.
        lv_limit = '4.6427E+14'.
      WHEN 'minute' OR 'minutes'.
        lv_factor = 60.
        lv_limit = '7.7379E+12'.
      WHEN 'hour' OR 'hours'.
        lv_factor = 3600.
        lv_limit = '1.2897E+11'.
      WHEN 'day' OR 'days'.
        lv_factor = 86400.
        lv_limit = '5373485.0'.
      WHEN 'month' OR 'months'.
        lv_factor = 2592000.
        lv_limit = '176546.0'.
      WHEN 'year' OR 'years'.
        lv_factor = 31536000.
        lv_limit = '14713.0'.
      WHEN OTHERS.
        RETURN.
    ENDCASE.
    IF lv_real <= 0 - lv_limit OR lv_real >= lv_limit.
      RETURN.
    ENDIF.
    IF rs_datetime-valid_ijd = abap_false.
      RETURN.
    ENDIF.

    IF lv_unit = 'month' OR lv_unit = 'months'
        OR lv_unit = 'year' OR lv_unit = 'years'.
      lv_parts = parts_from_ijd( rs_datetime-ijd ).
      lv_integer = truncate_real( lv_real ).
      lv_fraction = lv_real - lv_integer.
      IF lv_unit = 'month' OR lv_unit = 'months'.
        lv_parts-month = lv_parts-month + lv_integer.
        WHILE lv_parts-month > 12.
          lv_parts-month = lv_parts-month - 12.
          lv_parts-year = lv_parts-year + 1.
        ENDWHILE.
        WHILE lv_parts-month < 1.
          lv_parts-month = lv_parts-month + 12.
          lv_parts-year = lv_parts-year - 1.
        ENDWHILE.
      ELSE.
        lv_parts-year = lv_parts-year + lv_integer.
      ENDIF.
      rs_datetime-ijd = make_ijd(
        iv_year   = lv_parts-year
        iv_month  = lv_parts-month
        iv_day    = lv_parts-day
        iv_hour   = lv_parts-hour
        iv_minute = lv_parts-minute
        iv_second = lv_parts-second
          + lv_parts-millisecond / c_ms_per_second ).
      lv_ms = lv_fraction * 1000 * lv_factor.
    ELSE.
      lv_ms = lv_real * 1000 * lv_factor.
    ENDIF.

    IF lv_ms < 0.
      lv_rounder = 0 - c_half.
    ELSE.
      lv_rounder = c_half.
    ENDIF.
    rs_datetime-ijd = rs_datetime-ijd
      + truncate_real( lv_ms + lv_rounder ).

    rs_datetime-valid_ijd = valid_ijd( rs_datetime-ijd ).
    rs_datetime-ok = rs_datetime-valid_ijd.
  ENDMETHOD.


  METHOD parse_digits.
    DATA lv_pos   TYPE i.
    DATA lv_char  TYPE string.
    DATA lv_value TYPE i.

    rs_parse-next_offset = iv_offset.
    IF iv_offset < 1 OR iv_count < 1.
      RETURN.
    ENDIF.
    IF iv_offset + iv_count - 1 > strlen( iv_text ).
      RETURN.
    ENDIF.

    lv_pos = iv_offset.
    DO iv_count TIMES.
      lv_char = text_char( iv_text   = iv_text
                           iv_offset = lv_pos ).
      IF is_digit_char( lv_char ) = abap_false.
        RETURN.
      ENDIF.
      lv_value = lv_value * 10 + lv_char.
      lv_pos = lv_pos + 1.
    ENDDO.

    IF lv_value < iv_min OR lv_value > iv_max.
      RETURN.
    ENDIF.

    rs_parse-value = lv_value.
    rs_parse-ok = abap_true.
    rs_parse-next_offset = lv_pos.
  ENDMETHOD.

  METHOD text_char.
    IF iv_offset < 1 OR iv_offset > strlen( iv_text ).
      RETURN.
    ENDIF.
    rv_char = substring(
      val = iv_text
      off = iv_offset - 1
      len = 1 ).
  ENDMETHOD.

  METHOD is_digit_char.
    rv_digit = xsdbool( iv_char >= '0' AND iv_char <= '9' ).
  ENDMETHOD.

  METHOD make_ijd.
    DATA lv_year   TYPE i.
    DATA lv_month  TYPE i.
    DATA lv_day    TYPE i.
    DATA lv_a      TYPE i.
    DATA lv_b      TYPE i.
    DATA lv_x1     TYPE i.
    DATA lv_x2     TYPE i.
    DATA lv_ms     TYPE f.

    lv_year = iv_year.
    lv_month = iv_month.
    lv_day = iv_day.
    IF lv_month <= 2.
      lv_year = lv_year - 1.
      lv_month = lv_month + 12.
    ENDIF.
    lv_a = ( lv_year + 4800 ) DIV 100.
    lv_b = 38 - lv_a + ( lv_a DIV 4 ).
    lv_x1 = ( 36525 * ( lv_year + 4716 ) ) DIV 100.
    lv_x2 = ( 306001 * ( lv_month + 1 ) ) DIV 10000.

    rv_ijd = ( lv_x1 + lv_x2 + lv_day + lv_b )
      * 86400000 - 131716800000.
    lv_ms = iv_second * 1000 + c_half.
    rv_ijd = rv_ijd
      + iv_hour * 3600000
      + iv_minute * 60000
      + truncate_real( lv_ms ).
    rv_ijd = rv_ijd - iv_tz * 60000.
  ENDMETHOD.

  METHOD parts_from_ijd.
    DATA lv_z      TYPE int8.
    DATA lv_alpha  TYPE i.
    DATA lv_a      TYPE int8.
    DATA lv_b      TYPE int8.
    DATA lv_c      TYPE int8.
    DATA lv_d      TYPE int8.
    DATA lv_e      TYPE int8.
    DATA lv_x1     TYPE int8.
    DATA lv_day_ms TYPE int8.
    DATA lv_zf     TYPE f.
    DATA lv_bf     TYPE f.
    DATA lv_df     TYPE f.
    DATA lv_ef     TYPE f.

    lv_z = ( iv_ijd + 43200000 ) DIV 86400000.
    lv_zf = lv_z.
    lv_alpha = truncate_real( ( lv_zf + c_gregorian_offset ) / c_gregorian_cycle ) - 52.
    lv_a = lv_z + 1 + lv_alpha
      - ( ( lv_alpha + 100 ) DIV 4 ) + 25.
    lv_b = lv_a + 1524.
    lv_bf = lv_b.
    lv_c = truncate_real( ( lv_bf - c_julian_epoch_offset ) / c_julian_year ).
    lv_d = ( 36525 * ( lv_c MOD 32768 ) ) DIV 100.
    lv_df = lv_d.
    lv_e = truncate_real( ( lv_bf - lv_df ) / c_julian_month ).
    lv_ef = lv_e.
    lv_x1 = truncate_real( c_julian_month * lv_ef ).

    rs_parts-day = lv_b - lv_d - lv_x1.
    IF lv_e < 14.
      rs_parts-month = lv_e - 1.
    ELSE.
      rs_parts-month = lv_e - 13.
    ENDIF.
    IF rs_parts-month > 2.
      rs_parts-year = lv_c - 4716.
    ELSE.
      rs_parts-year = lv_c - 4715.
    ENDIF.

    lv_day_ms = ( iv_ijd + 43200000 ) MOD 86400000.
    rs_parts-hour = lv_day_ms DIV 3600000.
    rs_parts-minute = ( lv_day_ms MOD 3600000 ) DIV 60000.
    rs_parts-second = ( lv_day_ms MOD 60000 ) DIV 1000.
    rs_parts-millisecond = lv_day_ms MOD 1000.
  ENDMETHOD.

  METHOD days_of_month.
    CASE iv_month.
      WHEN 2.
        IF iv_year MOD 4 = 0
            AND ( iv_year MOD 100 <> 0 OR iv_year MOD 400 = 0 ).
          rv_days = 29.
        ELSE.
          rv_days = 28.
        ENDIF.
      WHEN 4 OR 6 OR 9 OR 11.
        rv_days = 30.
      WHEN OTHERS.
        rv_days = 31.
    ENDCASE.
  ENDMETHOD.

  METHOD valid_ijd.
    rv_valid = xsdbool( iv_ijd >= 0 AND iv_ijd <= c_max_ijd ).
  ENDMETHOD.

  METHOD days_after_jan01.
    DATA lv_parts TYPE ty_date_parts.
    DATA lv_jan01 TYPE int8.

    lv_parts = parts_from_ijd( iv_ijd ).
    lv_jan01 = make_ijd(
      iv_year   = lv_parts-year
      iv_month  = 1
      iv_day    = 1
      iv_hour   = 0
      iv_minute = 0
      iv_second = 0 ).
    rv_days = ( iv_ijd - lv_jan01 ) DIV 86400000.
  ENDMETHOD.

  METHOD days_after_monday.
    rv_days = ( iv_ijd + 43200000 ) DIV 86400000 MOD 7.
  ENDMETHOD.

  METHOD days_after_sunday.
    rv_days = ( iv_ijd + 129600000 ) DIV 86400000 MOD 7.
  ENDMETHOD.

  METHOD current_datetime.
    DATA lv_date TYPE string.
    DATA lv_time TYPE string.

    lv_date = sy-datum.
    CONDENSE lv_date.
    lv_time = sy-uzeit.
    CONDENSE lv_time.

    rs_datetime-ijd = make_ijd(
      iv_year   = substring( val = lv_date
                             len = 4 )
      iv_month  = substring( val = lv_date
                             off = 4
                             len = 2 )
      iv_day    = substring( val = lv_date
                             off = 6
                             len = 2 )
      iv_hour   = substring( val = lv_time
                             len = 2 )
      iv_minute = substring( val = lv_time
                             off = 2
                             len = 2 )
      iv_second = substring( val = lv_time
                             off = 4
                             len = 2 ) ).
    rs_datetime-valid_ijd = valid_ijd( rs_datetime-ijd ).
    rs_datetime-is_raw = abap_false.
  ENDMETHOD.

  METHOD format_date_value.
    DATA lv_parts TYPE ty_date_parts.

    lv_parts = parts_from_ijd( is_datetime-ijd ).
    rv_text = format_year_text( lv_parts-year )
      && '-' && pad_integer( iv_value  = lv_parts-month
                              iv_width = 2 )
      && '-' && pad_integer( iv_value  = lv_parts-day
                              iv_width = 2 ).
  ENDMETHOD.

  METHOD format_time_value.
    DATA lv_parts TYPE ty_date_parts.

    lv_parts = parts_from_ijd( is_datetime-ijd ).
    rv_text = pad_integer( iv_value = lv_parts-hour
                           iv_width = 2 )
      && ':' && pad_integer( iv_value  = lv_parts-minute
                              iv_width = 2 )
      && ':' && pad_integer( iv_value  = lv_parts-second
                              iv_width = 2 ).
    IF is_datetime-use_subsec = abap_true.
      rv_text = rv_text && '.'
        && pad_integer( iv_value = lv_parts-millisecond
                        iv_width = 3 ).
    ENDIF.
  ENDMETHOD.

  METHOD format_datetime_value.
    rv_text = |{ format_date_value( is_datetime ) } { format_time_value( is_datetime ) }|.
  ENDMETHOD.

  METHOD format_strftime.
    DATA lv_result   TYPE string.
    DATA lv_index    TYPE i.
    DATA lv_length   TYPE i.
    DATA lv_char     TYPE string.
    DATA lv_next     TYPE string.
    DATA lv_parts    TYPE ty_date_parts.
    DATA lv_thursday TYPE int8.
    DATA lv_iso      TYPE ty_date_parts.
    DATA lv_days     TYPE int8.
    DATA lv_year     TYPE i.
    DATA lv_hour     TYPE i.
    DATA lv_ijd_f    TYPE f.

    lv_length = strlen( iv_format ).
    lv_ijd_f = is_datetime-ijd.
    lv_parts = parts_from_ijd( is_datetime-ijd ).
    lv_index = 1.

    WHILE lv_index <= lv_length.
      lv_char = text_char( iv_text   = iv_format
                           iv_offset = lv_index ).
      IF lv_char <> '%'.
        lv_result = lv_result && lv_char.
        lv_index = lv_index + 1.
        CONTINUE.
      ENDIF.

      lv_index = lv_index + 1.
      lv_next = text_char( iv_text   = iv_format
                           iv_offset = lv_index ).
      IF lv_next IS INITIAL.
        ro_value = zcl_sqlite_value=>null( ).
        RETURN.
      ENDIF.

      CASE lv_next.
        WHEN 'd'.
          lv_result = lv_result
            && pad_integer( iv_value = lv_parts-day
                            iv_width = 2 ).
        WHEN 'e'.
          lv_result = lv_result
            && pad_integer( iv_value = lv_parts-day
                            iv_width = 2
                            iv_pad   = ' ' ).
        WHEN 'f'.
          lv_result = lv_result
            && pad_integer( iv_value = lv_parts-second
                            iv_width = 2 )
            && '.' && pad_integer( iv_value  = lv_parts-millisecond
                                    iv_width = 3 ).
        WHEN 'F'.
          lv_result = lv_result
            && format_year_text( lv_parts-year )
            && '-' && pad_integer( iv_value  = lv_parts-month
                                    iv_width = 2 )
            && '-' && pad_integer( iv_value  = lv_parts-day
                                    iv_width = 2 ).
        WHEN 'G' OR 'g'.
          lv_thursday = is_datetime-ijd
            + ( 3 - days_after_monday( is_datetime-ijd ) ) * 86400000.
          lv_iso = parts_from_ijd( lv_thursday ).
          IF lv_next = 'g'.
            lv_year = lv_iso-year.
            IF lv_year < 0.
              lv_year = 0 - lv_year.
            ENDIF.
            lv_result = lv_result
              && pad_integer( iv_value = lv_year MOD 100
                              iv_width = 2 ).
          ELSE.
            lv_result = lv_result
              && format_year_text( lv_iso-year ).
          ENDIF.
        WHEN 'H' OR 'k'.
          IF lv_next = 'H'.
            lv_result = lv_result
              && pad_integer( iv_value = lv_parts-hour
                              iv_width = 2 ).
          ELSE.
            lv_result = lv_result
              && pad_integer( iv_value = lv_parts-hour
                              iv_width = 2
                              iv_pad   = ' ' ).
          ENDIF.
        WHEN 'I' OR 'l'.
          lv_hour = lv_parts-hour.
          IF lv_hour > 12.
            lv_hour = lv_hour - 12.
          ENDIF.
          IF lv_hour = 0.
            lv_hour = 12.
          ENDIF.
          IF lv_next = 'I'.
            lv_result = lv_result
              && pad_integer( iv_value = lv_hour
                              iv_width = 2 ).
          ELSE.
            lv_result = lv_result
              && pad_integer( iv_value = lv_hour
                              iv_width = 2
                              iv_pad   = ' ' ).
          ENDIF.
        WHEN 'j'.
          lv_result = lv_result
            && pad_integer(
              iv_value = days_after_jan01( is_datetime-ijd ) + 1
              iv_width = 3 ).
        WHEN 'J'.
          lv_result = lv_result && real_to_text_precision(
            iv_value  = lv_ijd_f / c_ms_per_day
            iv_digits = 16 ).
        WHEN 'm'.
          lv_result = lv_result
            && pad_integer( iv_value = lv_parts-month
                            iv_width = 2 ).
        WHEN 'M'.
          lv_result = lv_result
            && pad_integer( iv_value = lv_parts-minute
                            iv_width = 2 ).
        WHEN 'p' OR 'P'.
          IF lv_parts-hour >= 12.
            IF lv_next = 'p'.
              lv_result = lv_result && 'PM'.
            ELSE.
              lv_result = lv_result && 'pm'.
            ENDIF.
          ELSEIF lv_next = 'p'.
            lv_result = lv_result && 'AM'.
          ELSE.
            lv_result = lv_result && 'am'.

          ENDIF.
        WHEN 'R'.
          lv_result = lv_result
            && pad_integer( iv_value = lv_parts-hour
                            iv_width = 2 )
            && ':' && pad_integer( iv_value  = lv_parts-minute
                                    iv_width = 2 ).
        WHEN 's'.
          IF is_datetime-use_subsec = abap_true.
            lv_result = lv_result && format_unix_subsec( is_datetime-ijd - c_unix_epoch_ijd ).
          ELSE.
            lv_result = lv_result && integer_to_text( is_datetime-ijd DIV 1000 - 210866760000 ).
          ENDIF.
        WHEN 'S'.
          lv_result = lv_result
            && pad_integer( iv_value = lv_parts-second
                            iv_width = 2 ).
        WHEN 'T'.
          lv_result = lv_result
            && pad_integer( iv_value = lv_parts-hour
                            iv_width = 2 )
            && ':' && pad_integer( iv_value  = lv_parts-minute
                                    iv_width = 2 )
            && ':' && pad_integer( iv_value  = lv_parts-second
                                    iv_width = 2 ).
        WHEN 'u' OR 'w'.
          lv_days = days_after_sunday( is_datetime-ijd ).
          IF lv_next = 'u' AND lv_days = 0.
            lv_days = 7.
          ENDIF.
          lv_result = lv_result && integer_to_text( lv_days ).
        WHEN 'U'.
          lv_result = lv_result
            && pad_integer(
              iv_value = ( days_after_jan01( is_datetime-ijd )
                - days_after_sunday( is_datetime-ijd ) + 7 ) DIV 7
              iv_width = 2 ).
        WHEN 'V'.
          lv_thursday = is_datetime-ijd
            + ( 3 - days_after_monday( is_datetime-ijd ) ) * 86400000.
          lv_result = lv_result
            && pad_integer(
              iv_value = days_after_jan01( lv_thursday ) DIV 7 + 1
              iv_width = 2 ).
        WHEN 'W'.
          lv_result = lv_result
            && pad_integer(
              iv_value = ( days_after_jan01( is_datetime-ijd )
                - days_after_monday( is_datetime-ijd ) + 7 ) DIV 7
              iv_width = 2 ).
        WHEN 'Y'.
          lv_result = lv_result
            && format_year_text( lv_parts-year ).
        WHEN '%'.
          lv_result = lv_result && '%'.
        WHEN OTHERS.
          ro_value = zcl_sqlite_value=>null( ).
          RETURN.
      ENDCASE.

      lv_index = lv_index + 1.
    ENDWHILE.

    ro_value = zcl_sqlite_value=>text( lv_result ).
  ENDMETHOD.

  METHOD format_year_text.
    DATA lv_year TYPE i.

    lv_year = iv_year.
    IF lv_year < 0.
      lv_year = 0 - lv_year.
      rv_text = '-' && pad_integer( iv_value = lv_year
                                    iv_width = 4 ).
    ELSE.
      rv_text = pad_integer( iv_value = lv_year
                             iv_width = 4 ).
    ENDIF.
  ENDMETHOD.

  METHOD pad_integer.
    DATA lv_value TYPE int8.
    DATA lv_pad   TYPE string.

    lv_value = iv_value.
    lv_pad = iv_pad.
    IF lv_pad IS INITIAL.
      lv_pad = | |.
    ENDIF.
    rv_text = integer_to_text( lv_value ).
    WHILE strlen( rv_text ) < iv_width.
      rv_text = lv_pad && rv_text.
    ENDWHILE.
  ENDMETHOD.

  METHOD format_unix_subsec.
    DATA lv_negative TYPE abap_bool.
    DATA lv_value    TYPE int8.
    DATA lv_seconds  TYPE int8.

    lv_value = iv_milliseconds.
    IF lv_value < 0.
      lv_negative = abap_true.
      lv_value = 0 - lv_value.
    ENDIF.
    lv_seconds = lv_value DIV 1000.
    rv_text = integer_to_text( lv_seconds )
      && '.' && pad_integer( iv_value  = lv_value MOD 1000
                              iv_width = 3 ).
    IF lv_negative = abap_true.
      rv_text = '-' && rv_text.
    ENDIF.
  ENDMETHOD.

  METHOD ascii_upper_char.
    IF iv_char >= |a| AND iv_char <= |z|.
      rv_char = to_upper( iv_char ).
    ELSE.
      rv_char = iv_char.
    ENDIF.
  ENDMETHOD.

  METHOD ascii_upper.
    DATA lv_length TYPE i.
    DATA lv_index  TYPE i.
    DATA lv_char   TYPE string.

    lv_length = strlen( iv_text ).
    DO lv_length TIMES.
      lv_index = sy-index - 1.
      lv_char = substring( val = iv_text
                           off = lv_index
                           len = 1 ).
      rv_text = rv_text && ascii_upper_char( lv_char ).
    ENDDO.
  ENDMETHOD.

  METHOD text_char_length.
    DATA lv_data  TYPE xstring.
    DATA lv_index TYPE i.
    DATA lv_byte  TYPE int8.

    TRY.
        lv_data = zcl_sqlite_utf8=>encode( iv_text ).
      CATCH cx_sy_conversion_codepage.
        raise_error( 'text is not valid UTF-8' ).
    ENDTRY.

    DO xstrlen( lv_data ) TIMES.
      lv_index = sy-index - 1.
      TRY.
          lv_byte = zcl_sqlite_bytes=>read_u8(
            iv_data   = lv_data
            iv_offset = lv_index ).
        CATCH cx_sy_range_out_of_bounds.
          EXIT.
      ENDTRY.
      IF lv_byte < 128 OR lv_byte > 191.
        rv_length = rv_length + 1.
      ENDIF.
    ENDDO.
  ENDMETHOD.

  METHOD text_char_substring.
    DATA lv_data       TYPE xstring.
    DATA lv_index      TYPE i.
    DATA lv_byte       TYPE int8.
    DATA lv_char_index TYPE i.
    DATA lv_start_byte TYPE i.
    DATA lv_end_byte   TYPE i.
    DATA lv_slice_length TYPE i.
    DATA lv_slice      TYPE xstring.

    IF iv_offset < 0 OR iv_length <= 0.
      RETURN.
    ENDIF.

    TRY.
        lv_data = zcl_sqlite_utf8=>encode( iv_text ).
      CATCH cx_sy_conversion_codepage.
        raise_error( 'text is not valid UTF-8' ).
    ENDTRY.

    lv_start_byte = -1.
    lv_end_byte = -1.
    DO xstrlen( lv_data ) TIMES.
      lv_index = sy-index - 1.
      TRY.
          lv_byte = zcl_sqlite_bytes=>read_u8(
            iv_data   = lv_data
            iv_offset = lv_index ).
        CATCH cx_sy_range_out_of_bounds.
          EXIT.
      ENDTRY.
      IF lv_byte < 128 OR lv_byte > 191.
        IF lv_char_index = iv_offset AND lv_start_byte < 0.
          lv_start_byte = lv_index.
        ENDIF.
        IF lv_char_index = iv_offset + iv_length.
          lv_end_byte = lv_index.
          EXIT.
        ENDIF.
        lv_char_index = lv_char_index + 1.
      ENDIF.
    ENDDO.

    IF lv_start_byte < 0.
      RETURN.
    ENDIF.
    IF lv_end_byte < 0.
      lv_end_byte = xstrlen( lv_data ).
    ENDIF.
    IF lv_end_byte <= lv_start_byte.
      RETURN.
    ENDIF.

    lv_slice_length = lv_end_byte - lv_start_byte.
    lv_slice = lv_data+lv_start_byte(lv_slice_length).

    TRY.
        rv_text = zcl_sqlite_utf8=>decode( lv_slice ).
      CATCH cx_sy_conversion_codepage.
        raise_error( 'text is not valid UTF-8' ).
    ENDTRY.
  ENDMETHOD.

  METHOD text_contains_char.
    DATA lv_length TYPE i.

    IF iv_char IS INITIAL.
      RETURN.
    ENDIF.

    lv_length = text_char_length( iv_text ).
    DO lv_length TIMES.
      IF text_char_substring(
          iv_text   = iv_text
          iv_offset = sy-index - 1
          iv_length = 1 ) = iv_char.
        rv_found = abap_true.
        RETURN.
      ENDIF.
    ENDDO.
  ENDMETHOD.

  METHOD text_index_of.
    DATA lv_text_data   TYPE xstring.
    DATA lv_needle_data TYPE xstring.
    DATA lv_byte_index  TYPE i.
    DATA lv_prefix_data TYPE xstring.
    DATA lv_prefix      TYPE string.

    IF iv_needle IS INITIAL.
      rv_index = 1.
      RETURN.
    ENDIF.

    TRY.
        lv_text_data = zcl_sqlite_utf8=>encode( iv_text ).
        lv_needle_data = zcl_sqlite_utf8=>encode( iv_needle ).
      CATCH cx_sy_conversion_codepage.
        raise_error( 'text is not valid UTF-8' ).
    ENDTRY.

    lv_byte_index = bytes_index_of(
      iv_text   = lv_text_data
      iv_needle = lv_needle_data ).
    IF lv_byte_index < 0.
      rv_index = 0.
      RETURN.
    ENDIF.

    lv_prefix_data = lv_text_data+0(lv_byte_index).

    TRY.
        lv_prefix = zcl_sqlite_utf8=>decode( lv_prefix_data ).
      CATCH cx_sy_conversion_codepage.
        raise_error( 'text is not valid UTF-8' ).
    ENDTRY.

    rv_index = text_char_length( lv_prefix ) + 1.
  ENDMETHOD.

  METHOD bytes_index_of.
    DATA lv_text_length   TYPE i.
    DATA lv_needle_length TYPE i.
    DATA lv_index         TYPE i.

    lv_text_length = xstrlen( iv_text ).
    lv_needle_length = xstrlen( iv_needle ).

    IF lv_needle_length = 0.
      rv_index = 0.
      RETURN.
    ENDIF.
    IF lv_needle_length > lv_text_length.
      rv_index = -1.
      RETURN.
    ENDIF.

    lv_index = 0.
    WHILE lv_index <= lv_text_length - lv_needle_length.
      IF iv_text+lv_index(lv_needle_length) = iv_needle.
        rv_index = lv_index.
        RETURN.
      ENDIF.
      lv_index = lv_index + 1.
    ENDWHILE.

    rv_index = -1.
  ENDMETHOD.

  METHOD data_to_hex.
    DATA lv_digits TYPE string VALUE '0123456789ABCDEF'.
    DATA lv_index  TYPE i.
    DATA lv_byte   TYPE int8.
    DATA lv_high   TYPE i.
    DATA lv_low    TYPE i.

    DO xstrlen( iv_data ) TIMES.
      lv_index = sy-index - 1.
      TRY.
          lv_byte = zcl_sqlite_bytes=>read_u8(
            iv_data   = iv_data
            iv_offset = lv_index ).
        CATCH cx_sy_range_out_of_bounds.
          EXIT.
      ENDTRY.
      lv_high = lv_byte DIV 16.
      lv_low = lv_byte MOD 16.
      rv_text = rv_text
        && substring( val = lv_digits
                      off = lv_high
                      len = 1 )
        && substring( val = lv_digits
                      off = lv_low
                      len = 1 ).
    ENDDO.
  ENDMETHOD.

  METHOD quote_text.
    rv_text = iv_text.
    REPLACE ALL OCCURRENCES OF '''' IN rv_text WITH ''''''.
    rv_text = |'{ rv_text }'|.
  ENDMETHOD.

  METHOD round_real.
    DATA lv_scale  TYPE f.
    DATA lv_scaled TYPE f.

    lv_scale = power_of_ten( iv_digits ).
    lv_scaled = iv_value * lv_scale.
    IF lv_scaled >= 0.
      lv_scaled = floor( lv_scaled + c_half ).
    ELSE.
      lv_scaled = 0 - floor( 0 - lv_scaled + c_half ).
    ENDIF.
    rv_value = lv_scaled / lv_scale.
  ENDMETHOD.

  METHOD evaluate_like.
    DATA lo_value   TYPE REF TO zcl_sqlite_value.
    DATA lo_pattern TYPE REF TO zcl_sqlite_value.
    DATA lo_escape  TYPE REF TO zcl_sqlite_value.
    DATA lv_text    TYPE string.
    DATA lv_pattern TYPE string.
    DATA lv_escape  TYPE string.
    DATA lv_match   TYPE abap_bool.

    IF io_like->get_operator( ) = 'GLOB'
        AND io_like->get_escape( ) IS BOUND.
      raise_error( 'wrong number of arguments to function GLOB()' ).
    ENDIF.

    lo_value = evaluate(
      io_expression = io_like->get_expression( )
      io_context    = io_context ).
    lo_pattern = evaluate(
      io_expression = io_like->get_pattern( )
      io_context    = io_context ).

    IF io_like->get_escape( ) IS BOUND.
      lo_escape = evaluate(
        io_expression = io_like->get_escape( )
        io_context    = io_context ).
      IF lo_escape->is_null( ) = abap_true.
        ro_value = zcl_sqlite_value=>null( ).
        RETURN.
      ENDIF.
      lv_escape = cast_to_text( lo_escape )->as_text( ).
      IF strlen( lv_escape ) <> 1.
        raise_error( 'ESCAPE expression must be a single character' ).
      ENDIF.
    ENDIF.

    IF lo_value->is_null( ) = abap_true OR lo_pattern->is_null( ) = abap_true.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.

    lv_text = cast_to_text( lo_value )->as_text( ).
    lv_pattern = cast_to_text( lo_pattern )->as_text( ).

    CASE io_like->get_operator( ).
      WHEN 'LIKE'.
        lv_match = like_match(
          iv_text    = lv_text
          iv_pattern = lv_pattern
          iv_escape  = lv_escape ).
      WHEN 'GLOB'.
        lv_match = glob_match( iv_text    = lv_text
                               iv_pattern = lv_pattern ).
      WHEN OTHERS.
        raise_error( |unsupported pattern operator { io_like->get_operator( ) }| ).
    ENDCASE.

    IF io_like->is_negated( ) = abap_true.
      lv_match = xsdbool( lv_match = abap_false ).
    ENDIF.

    ro_value = zcl_sqlite_value=>integer( bool_to_int( lv_match ) ).
  ENDMETHOD.

  METHOD collation_of.
    rv_collation = collation_of_context( io_expression ).
  ENDMETHOD.

  METHOD collation_of_context.
    DATA lo_binary  TYPE REF TO zcl_sqlite_ast_binary.
    DATA lo_unary   TYPE REF TO zcl_sqlite_ast_unary.
    DATA lo_cast    TYPE REF TO zcl_sqlite_ast_cast.
    DATA lo_case    TYPE REF TO zcl_sqlite_ast_case.
    DATA lo_collate TYPE REF TO zcl_sqlite_ast_collate.
    DATA lo_name    TYPE REF TO zcl_sqlite_ast_name.
    DATA lt_whens   TYPE zcl_sqlite_ast_case=>ty_whens.
    DATA ls_when    TYPE zcl_sqlite_ast_case=>ty_when.

    IF io_expression IS NOT BOUND.
      RETURN.
    ENDIF.

    IF io_expression IS INSTANCE OF zcl_sqlite_ast_collate.
      lo_collate ?= io_expression.
      rv_collation = supported_collation( lo_collate->get_name( ) ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_binary.
      lo_binary ?= io_expression.
      IF lo_binary->get_operator( ) = '||'.
        rv_collation = collation_of_context(
          io_expression = lo_binary->get_left( )
          io_context    = io_context ).
        IF rv_collation IS INITIAL.
          rv_collation = collation_of_context(
            io_expression = lo_binary->get_right( )
            io_context    = io_context ).
        ENDIF.
      ENDIF.
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_unary.
      lo_unary ?= io_expression.
      rv_collation = collation_of_context(
        io_expression = lo_unary->get_operand( )
        io_context    = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_cast.
      lo_cast ?= io_expression.
      rv_collation = collation_of_context(
        io_expression = lo_cast->get_expression( )
        io_context    = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_case.
      lo_case ?= io_expression.
      lt_whens = lo_case->get_whens( ).
      LOOP AT lt_whens INTO ls_when.
        rv_collation = collation_of_context(
          io_expression = ls_when-result
          io_context    = io_context ).
        IF rv_collation IS NOT INITIAL.
          RETURN.
        ENDIF.
      ENDLOOP.
      rv_collation = collation_of_context(
        io_expression = lo_case->get_else( )
        io_context    = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_name
        AND io_context IS BOUND.
      lo_name ?= io_expression.
      IF lo_name->get_kind( ) = zcl_sqlite_ast_name=>c_column.
        rv_collation = io_context->collation_of( lo_name->get_text( ) ).
      ENDIF.
    ENDIF.
  ENDMETHOD.

  METHOD effective_collation.
    rv_collation = collation_of_context(
      io_expression = io_left
      io_context    = io_context ).
    IF rv_collation IS INITIAL.
      rv_collation = collation_of_context(
        io_expression = io_right
        io_context    = io_context ).
    ENDIF.
    IF rv_collation IS INITIAL.
      rv_collation = 'BINARY'.
    ENDIF.
  ENDMETHOD.

  METHOD supported_collation.
    CASE iv_name.
      WHEN 'BINARY' OR 'NOCASE' OR 'RTRIM'.
        rv_name = iv_name.
      WHEN OTHERS.
        raise_error( |no such collation sequence: { iv_name }| ).
    ENDCASE.
  ENDMETHOD.

  METHOD collated_text.
    CASE iv_collation.
      WHEN 'NOCASE'.
        rv_text = ascii_lower( iv_text ).
      WHEN 'RTRIM'.
        rv_text = rtrim_spaces( iv_text ).
      WHEN OTHERS.
        rv_text = iv_text.
    ENDCASE.
  ENDMETHOD.

  METHOD like_match.
    DATA lv_text_length    TYPE i.
    DATA lv_pattern_length TYPE i.
    DATA lv_text_index     TYPE i VALUE 1.
    DATA lv_pattern_index  TYPE i VALUE 1.
    DATA lv_star_pattern   TYPE i VALUE 0.
    DATA lv_star_text      TYPE i VALUE 0.
    DATA lv_pattern_char   TYPE string.
    DATA lv_text_char      TYPE string.
    DATA lv_literal_char   TYPE string.

    lv_text_length = strlen( iv_text ).
    lv_pattern_length = strlen( iv_pattern ).

    WHILE lv_text_index <= lv_text_length.
      IF lv_pattern_index > lv_pattern_length.
        IF lv_star_pattern > 0.
          lv_pattern_index = lv_star_pattern.
          lv_star_text = lv_star_text + 1.
          lv_text_index = lv_star_text.
          CONTINUE.
        ELSE.
          rv_match = abap_false.
          RETURN.
        ENDIF.
      ENDIF.

      lv_pattern_char = substring(
        val = iv_pattern
        off = lv_pattern_index - 1
        len = 1 ).

      IF iv_escape IS NOT INITIAL AND lv_pattern_char = iv_escape.
        IF lv_pattern_index < lv_pattern_length.
          lv_literal_char = substring(
            val = iv_pattern
            off = lv_pattern_index
            len = 1 ).
          lv_text_char = substring(
            val = iv_text
            off = lv_text_index - 1
            len = 1 ).
          IF ascii_lower_char( lv_literal_char )
              = ascii_lower_char( lv_text_char ).
            lv_pattern_index = lv_pattern_index + 2.
            lv_text_index = lv_text_index + 1.
            CONTINUE.
          ENDIF.
        ENDIF.
        IF lv_star_pattern > 0.
          lv_pattern_index = lv_star_pattern.
          lv_star_text = lv_star_text + 1.
          lv_text_index = lv_star_text.
          CONTINUE.
        ELSE.
          rv_match = abap_false.
          RETURN.
        ENDIF.
      ELSEIF lv_pattern_char = '%'.
        lv_star_pattern = lv_pattern_index + 1.
        lv_star_text = lv_text_index.
        lv_pattern_index = lv_pattern_index + 1.
        CONTINUE.
      ELSEIF lv_pattern_char = '_'.
        lv_pattern_index = lv_pattern_index + 1.
        lv_text_index = lv_text_index + 1.
        CONTINUE.
      ELSE.
        lv_text_char = substring(
          val = iv_text
          off = lv_text_index - 1
          len = 1 ).
        IF ascii_lower_char( lv_pattern_char )
            = ascii_lower_char( lv_text_char ).
          lv_pattern_index = lv_pattern_index + 1.
          lv_text_index = lv_text_index + 1.
          CONTINUE.
        ENDIF.
        IF lv_star_pattern > 0.
          lv_pattern_index = lv_star_pattern.
          lv_star_text = lv_star_text + 1.
          lv_text_index = lv_star_text.
          CONTINUE.
        ELSE.
          rv_match = abap_false.
          RETURN.
        ENDIF.
      ENDIF.
    ENDWHILE.

    WHILE lv_pattern_index <= lv_pattern_length.
      lv_pattern_char = substring(
        val = iv_pattern
        off = lv_pattern_index - 1
        len = 1 ).
      IF lv_pattern_char = '%'
          AND ( iv_escape IS INITIAL OR lv_pattern_char <> iv_escape ).
        lv_pattern_index = lv_pattern_index + 1.
      ELSE.
        rv_match = abap_false.
        RETURN.
      ENDIF.
    ENDWHILE.

    rv_match = abap_true.
  ENDMETHOD.

  METHOD glob_match.
    DATA lv_text_length    TYPE i.
    DATA lv_pattern_length TYPE i.
    DATA lv_text_index     TYPE i VALUE 1.
    DATA lv_pattern_index  TYPE i VALUE 1.
    DATA lv_star_pattern   TYPE i VALUE 0.
    DATA lv_star_text      TYPE i VALUE 0.
    DATA lv_pattern_char   TYPE string.
    DATA lv_text_char      TYPE string.
    DATA ls_class          TYPE ty_glob_class.

    lv_text_length = strlen( iv_text ).
    lv_pattern_length = strlen( iv_pattern ).

    WHILE lv_text_index <= lv_text_length.
      IF lv_pattern_index > lv_pattern_length.
        IF lv_star_pattern > 0.
          lv_pattern_index = lv_star_pattern.
          lv_star_text = lv_star_text + 1.
          lv_text_index = lv_star_text.
          CONTINUE.
        ELSE.
          rv_match = abap_false.
          RETURN.
        ENDIF.
      ENDIF.

      lv_pattern_char = substring(
        val = iv_pattern
        off = lv_pattern_index - 1
        len = 1 ).

      CASE lv_pattern_char.
        WHEN '*'.
          lv_star_pattern = lv_pattern_index + 1.
          lv_star_text = lv_text_index.
          lv_pattern_index = lv_pattern_index + 1.
        WHEN '?'.
          lv_pattern_index = lv_pattern_index + 1.
          lv_text_index = lv_text_index + 1.
        WHEN '['.
          lv_text_char = substring(
            val = iv_text
            off = lv_text_index - 1
            len = 1 ).
          ls_class = glob_class_matches(
            iv_pattern = iv_pattern
            iv_start   = lv_pattern_index
            iv_char    = lv_text_char ).
          IF ls_class-valid = abap_true AND ls_class-matched = abap_true.
            lv_pattern_index = ls_class-next.
            lv_text_index = lv_text_index + 1.
          ELSEIF lv_star_pattern > 0.
            lv_pattern_index = lv_star_pattern.
            lv_star_text = lv_star_text + 1.
            lv_text_index = lv_star_text.
          ELSE.
            rv_match = abap_false.
            RETURN.
          ENDIF.
        WHEN OTHERS.
          lv_text_char = substring(
            val = iv_text
            off = lv_text_index - 1
            len = 1 ).
          IF lv_pattern_char = lv_text_char.
            lv_pattern_index = lv_pattern_index + 1.
            lv_text_index = lv_text_index + 1.
          ELSEIF lv_star_pattern > 0.
            lv_pattern_index = lv_star_pattern.
            lv_star_text = lv_star_text + 1.
            lv_text_index = lv_star_text.
          ELSE.
            rv_match = abap_false.
            RETURN.
          ENDIF.
      ENDCASE.
    ENDWHILE.

    WHILE lv_pattern_index <= lv_pattern_length.
      lv_pattern_char = substring(
        val = iv_pattern
        off = lv_pattern_index - 1
        len = 1 ).
      IF lv_pattern_char = '*'.
        lv_pattern_index = lv_pattern_index + 1.
      ELSE.
        rv_match = abap_false.
        RETURN.
      ENDIF.
    ENDWHILE.

    rv_match = abap_true.
  ENDMETHOD.

  METHOD glob_class_matches.
    DATA lv_length      TYPE i.
    DATA lv_index       TYPE i.
    DATA lv_char        TYPE string.
    DATA lv_start_char  TYPE string.
    DATA lv_end_char    TYPE string.
    DATA lv_negated     TYPE abap_bool.
    DATA lv_first       TYPE abap_bool.
    DATA lv_matched     TYPE abap_bool.

    rs_result-valid = abap_false.
    rs_result-matched = abap_false.
    rs_result-next = 0.

    lv_length = strlen( iv_pattern ).
    lv_index = iv_start + 1.
    IF lv_index > lv_length.
      RETURN.
    ENDIF.

    lv_char = substring( val = iv_pattern
                         off = lv_index - 1
                         len = 1 ).
    IF lv_char = '^'.
      lv_negated = abap_true.
      lv_index = lv_index + 1.
    ENDIF.

    lv_first = abap_true.
    WHILE lv_index <= lv_length.
      lv_char = substring( val = iv_pattern
                           off = lv_index - 1
                           len = 1 ).

      IF lv_char = ']' AND lv_first = abap_false.
        rs_result-valid = abap_true.
        rs_result-next = lv_index + 1.
        rs_result-matched = xsdbool( lv_matched <> lv_negated ).
        RETURN.
      ENDIF.

      IF lv_char = ']' AND lv_first = abap_true.
        IF iv_char = lv_char.
          lv_matched = abap_true.
        ENDIF.
        lv_first = abap_false.
        lv_index = lv_index + 1.
        CONTINUE.
      ENDIF.

      IF lv_index + 2 <= lv_length
          AND substring( val = iv_pattern
                         off = lv_index
                         len = 1 ) = '-'
          AND substring( val = iv_pattern
                         off = lv_index + 1
                         len = 1 ) <> ']'.
        lv_start_char = lv_char.
        lv_end_char = substring( val = iv_pattern
                                 off = lv_index + 1
                                 len = 1 ).
        IF iv_char >= lv_start_char AND iv_char <= lv_end_char.
          lv_matched = abap_true.
        ENDIF.
        lv_index = lv_index + 3.
      ELSE.
        IF iv_char = lv_char.
          lv_matched = abap_true.
        ENDIF.
        lv_index = lv_index + 1.
      ENDIF.
      lv_first = abap_false.
    ENDWHILE.
  ENDMETHOD.

  METHOD ascii_lower_char.
    IF iv_char >= |A| AND iv_char <= |Z|.
      rv_char = to_lower( iv_char ).
    ELSE.
      rv_char = iv_char.
    ENDIF.
  ENDMETHOD.

  METHOD ascii_lower.
    DATA lv_length TYPE i.
    DATA lv_index  TYPE i.
    DATA lv_char   TYPE string.

    lv_length = strlen( iv_text ).
    DO lv_length TIMES.
      lv_index = sy-index - 1.
      lv_char = substring( val = iv_text
                           off = lv_index
                           len = 1 ).
      rv_text = rv_text && ascii_lower_char( lv_char ).
    ENDDO.
  ENDMETHOD.

  METHOD rtrim_spaces.
    DATA lv_length TYPE i.

    rv_text = iv_text.
    lv_length = strlen( rv_text ).
    WHILE lv_length > 0.
      " ANORMALY: a string does not compare equal to the character literal ' '
      IF substring( val = rv_text
                    off = lv_length - 1
                    len = 1 ) <> | |.
        EXIT.
      ENDIF.
      lv_length = lv_length - 1.
    ENDWHILE.
    IF lv_length < strlen( rv_text ).
      rv_text = substring( val = rv_text
                           len = lv_length ).
    ENDIF.
  ENDMETHOD.

  METHOD evaluate_case.
    DATA lo_base TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_base_value TYPE REF TO zcl_sqlite_value.
    DATA lo_condition TYPE REF TO zcl_sqlite_ast_node.
    DATA lo_result TYPE REF TO zcl_sqlite_value.
    DATA lt_whens TYPE zcl_sqlite_ast_case=>ty_whens.
    DATA ls_when TYPE zcl_sqlite_ast_case=>ty_when.
    DATA lv_collation TYPE string.

    lt_whens = io_case->get_whens( ).
    lo_base = io_case->get_base( ).

    IF lo_base IS BOUND.
      lo_base_value = evaluate(
        io_expression = lo_base
        io_context    = io_context ).
      IF lo_base_value->is_null( ) = abap_false.
        LOOP AT lt_whens INTO ls_when.
          lo_result = evaluate(
            io_expression = ls_when-condition
            io_context    = io_context ).
          IF lo_result->is_null( ) = abap_true.
            CONTINUE.
          ENDIF.
          lv_collation = effective_collation(
            io_left    = lo_base
            io_right   = ls_when-condition
            io_context = io_context ).
          IF compare_non_null(
              io_left      = lo_base_value
              io_right     = lo_result
              iv_collation = lv_collation ) = 0.
            ro_value = evaluate(
              io_expression = ls_when-result
              io_context    = io_context ).
            RETURN.
          ENDIF.
        ENDLOOP.
      ENDIF.
    ELSE.
      LOOP AT lt_whens INTO ls_when.
        lo_result = evaluate(
          io_expression = ls_when-condition
          io_context    = io_context ).
        IF truth_value( lo_result ) = c_truth_true.
          ro_value = evaluate(
            io_expression = ls_when-result
            io_context    = io_context ).
          RETURN.
        ENDIF.
      ENDLOOP.
    ENDIF.

    IF io_case->get_else( ) IS BOUND.
      ro_value = evaluate(
        io_expression = io_case->get_else( )
        io_context    = io_context ).
    ELSE.
      ro_value = zcl_sqlite_value=>null( ).
    ENDIF.
  ENDMETHOD.

  METHOD evaluate_cast.
    DATA lo_value TYPE REF TO zcl_sqlite_value.
    DATA lv_affinity TYPE string.

    lo_value = evaluate(
      io_expression = io_cast->get_expression( )
      io_context    = io_context ).
    IF lo_value->is_null( ) = abap_true.
      ro_value = zcl_sqlite_value=>null( ).
      RETURN.
    ENDIF.

    lv_affinity = zcl_sqlite_schema=>affinity_of( io_cast->get_type( ) ).
    CASE lv_affinity.
      WHEN zcl_sqlite_schema=>c_affinity_integer.
        ro_value = cast_to_integer( lo_value ).
      WHEN zcl_sqlite_schema=>c_affinity_text.
        ro_value = cast_to_text( lo_value ).
      WHEN zcl_sqlite_schema=>c_affinity_blob.
        ro_value = cast_to_blob( lo_value ).
      WHEN zcl_sqlite_schema=>c_affinity_real.
        ro_value = cast_to_real( lo_value ).
      WHEN OTHERS.
        ro_value = cast_to_numeric( lo_value ).
    ENDCASE.
  ENDMETHOD.

  METHOD numeric_value.
    CASE io_value->value_type( ).
      WHEN zcl_sqlite_value=>c_null.
        ro_value = zcl_sqlite_value=>null( ).
      WHEN zcl_sqlite_value=>c_integer OR zcl_sqlite_value=>c_real.
        ro_value = io_value.
      WHEN zcl_sqlite_value=>c_text.
        ro_value = text_to_arithmetic( io_value->as_text( ) ).
      WHEN zcl_sqlite_value=>c_blob.
        ro_value = text_to_arithmetic( blob_as_text( io_value ) ).
      WHEN OTHERS.
        raise_error( 'unknown value type' ).
    ENDCASE.
  ENDMETHOD.

  METHOD truth_value.
    DATA lo_number TYPE REF TO zcl_sqlite_value.
    DATA lv_integer TYPE int8.
    DATA lv_real TYPE f.

    IF io_value->is_null( ) = abap_true.
      rv_truth = c_truth_null.
      RETURN.
    ENDIF.

    lo_number = numeric_value( io_value ).
    IF lo_number->value_type( ) = zcl_sqlite_value=>c_integer.
      lv_integer = lo_number->as_integer( ).
      rv_truth = bool_to_int( boolc( lv_integer <> 0 ) ).
    ELSE.
      lv_real = lo_number->as_real( ).
      rv_truth = bool_to_int( boolc( lv_real <> 0 ) ).
    ENDIF.
  ENDMETHOD.

  METHOD integer_of.
    DATA lo_integer TYPE REF TO zcl_sqlite_value.

    IF io_value->is_null( ) = abap_true.
      rv_value = 0.
      RETURN.
    ENDIF.

    lo_integer = cast_to_integer( io_value ).
    rv_value = lo_integer->as_integer( ).
  ENDMETHOD.

  METHOD compare_values.
    rv_compare = compare_non_null(
      io_left      = io_left
      io_right     = io_right
      iv_collation = iv_collation ).
  ENDMETHOD.

  METHOD collation_of_expression.
    rv_collation = collation_of_context(
      io_expression = io_expression
      io_context    = io_context ).
  ENDMETHOD.

  METHOD value_to_integer.
    rv_value = integer_of( io_value ).
  ENDMETHOD.

  METHOD is_aggregate_function.
    CASE to_upper( iv_name ).
      WHEN 'COUNT' OR 'SUM' OR 'TOTAL' OR 'AVG' OR 'GROUP_CONCAT'.
        rv_aggregate = abap_true.
      WHEN 'MIN' OR 'MAX'.
        rv_aggregate = xsdbool(
          iv_count = 1 AND iv_star = abap_false ).
    ENDCASE.
  ENDMETHOD.

  METHOD validate_names.
    DATA lo_name     TYPE REF TO zcl_sqlite_ast_name.
    DATA lo_function TYPE REF TO zcl_sqlite_ast_function.
    DATA lo_unary    TYPE REF TO zcl_sqlite_ast_unary.
    DATA lo_binary   TYPE REF TO zcl_sqlite_ast_binary.
    DATA lo_case     TYPE REF TO zcl_sqlite_ast_case.
    DATA lo_cast     TYPE REF TO zcl_sqlite_ast_cast.
    DATA lo_between  TYPE REF TO zcl_sqlite_ast_between.
    DATA lo_in       TYPE REF TO zcl_sqlite_ast_in.
    DATA lo_collate  TYPE REF TO zcl_sqlite_ast_collate.
    DATA lo_like     TYPE REF TO zcl_sqlite_ast_like.
    DATA lo_argument TYPE REF TO zcl_sqlite_ast_node.
    DATA ls_when     TYPE zcl_sqlite_ast_case=>ty_when.

    IF io_expression IS NOT BOUND.
      RETURN.
    ENDIF.

    IF io_expression IS INSTANCE OF zcl_sqlite_ast_name.
      lo_name ?= io_expression.
      IF lo_name->get_kind( ) = zcl_sqlite_ast_name=>c_column.
        io_context->value_of( lo_name->get_text( ) ).
      ENDIF.
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_function.
      lo_function ?= io_expression.
      LOOP AT lo_function->get_arguments( ) INTO lo_argument.
        validate_names(
          io_expression = lo_argument
          io_context    = io_context ).
      ENDLOOP.
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_unary.
      lo_unary ?= io_expression.
      validate_names(
        io_expression = lo_unary->get_operand( )
        io_context    = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_binary.
      lo_binary ?= io_expression.
      validate_names(
        io_expression = lo_binary->get_left( )
        io_context    = io_context ).
      validate_names(
        io_expression = lo_binary->get_right( )
        io_context    = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_case.
      lo_case ?= io_expression.
      validate_names(
        io_expression = lo_case->get_base( )
        io_context    = io_context ).
      LOOP AT lo_case->get_whens( ) INTO ls_when.
        validate_names(
          io_expression = ls_when-condition
          io_context    = io_context ).
        validate_names(
          io_expression = ls_when-result
          io_context    = io_context ).
      ENDLOOP.
      validate_names(
        io_expression = lo_case->get_else( )
        io_context    = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_cast.
      lo_cast ?= io_expression.
      validate_names(
        io_expression = lo_cast->get_expression( )
        io_context    = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_between.
      lo_between ?= io_expression.
      validate_names(
        io_expression = lo_between->get_expression( )
        io_context    = io_context ).
      validate_names(
        io_expression = lo_between->get_low( )
        io_context    = io_context ).
      validate_names(
        io_expression = lo_between->get_high( )
        io_context    = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_in.
      lo_in ?= io_expression.
      validate_names(
        io_expression = lo_in->get_expression( )
        io_context    = io_context ).
      LOOP AT lo_in->get_values( ) INTO lo_argument.
        validate_names(
          io_expression = lo_argument
          io_context    = io_context ).
      ENDLOOP.
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_collate.
      lo_collate ?= io_expression.
      validate_names(
        io_expression = lo_collate->get_expression( )
        io_context    = io_context ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_like.
      lo_like ?= io_expression.
      validate_names(
        io_expression = lo_like->get_expression( )
        io_context    = io_context ).
      validate_names(
        io_expression = lo_like->get_pattern( )
        io_context    = io_context ).
      validate_names(
        io_expression = lo_like->get_escape( )
        io_context    = io_context ).
    ENDIF.
  ENDMETHOD.

  METHOD contains_aggregate.
    DATA lo_function   TYPE REF TO zcl_sqlite_ast_function.
    DATA lo_unary      TYPE REF TO zcl_sqlite_ast_unary.
    DATA lo_binary     TYPE REF TO zcl_sqlite_ast_binary.
    DATA lo_case       TYPE REF TO zcl_sqlite_ast_case.
    DATA lo_cast       TYPE REF TO zcl_sqlite_ast_cast.
    DATA lo_between    TYPE REF TO zcl_sqlite_ast_between.
    DATA lo_in         TYPE REF TO zcl_sqlite_ast_in.
    DATA lo_collate    TYPE REF TO zcl_sqlite_ast_collate.
    DATA lo_like       TYPE REF TO zcl_sqlite_ast_like.

    IF io_expression IS NOT BOUND.
      RETURN.
    ENDIF.

    IF io_expression IS INSTANCE OF zcl_sqlite_ast_function.
      lo_function ?= io_expression.
      rv_aggregate = contains_aggregate_in_function( lo_function ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_unary.
      lo_unary ?= io_expression.
      rv_aggregate = contains_aggregate( lo_unary->get_operand( ) ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_binary.
      lo_binary ?= io_expression.
      IF contains_aggregate( lo_binary->get_left( ) ) = abap_true
          OR contains_aggregate( lo_binary->get_right( ) ) = abap_true.
        rv_aggregate = abap_true.
      ENDIF.
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_case.
      lo_case ?= io_expression.
      rv_aggregate = contains_aggregate_in_case( lo_case ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_cast.
      lo_cast ?= io_expression.
      rv_aggregate = contains_aggregate( lo_cast->get_expression( ) ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_between.
      lo_between ?= io_expression.
      IF contains_aggregate( lo_between->get_expression( ) ) = abap_true
          OR contains_aggregate( lo_between->get_low( ) ) = abap_true
          OR contains_aggregate( lo_between->get_high( ) ) = abap_true.
        rv_aggregate = abap_true.
      ENDIF.
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_in.
      lo_in ?= io_expression.
      rv_aggregate = contains_aggregate_in_in( lo_in ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_collate.
      lo_collate ?= io_expression.
      rv_aggregate = contains_aggregate( lo_collate->get_expression( ) ).
    ELSEIF io_expression IS INSTANCE OF zcl_sqlite_ast_like.
      lo_like ?= io_expression.
      IF contains_aggregate( lo_like->get_expression( ) ) = abap_true
          OR contains_aggregate( lo_like->get_pattern( ) ) = abap_true
          OR contains_aggregate( lo_like->get_escape( ) ) = abap_true.
        rv_aggregate = abap_true.
      ENDIF.
    ENDIF.
  ENDMETHOD.

  METHOD contains_aggregate_in_function.
    DATA lo_argument TYPE REF TO zcl_sqlite_ast_node.

    IF is_aggregate_function(
        iv_name  = io_function->get_name( )
        iv_count = lines( io_function->get_arguments( ) )
        iv_star  = io_function->get_star( ) ) = abap_true.
      rv_aggregate = abap_true.
      RETURN.
    ENDIF.

    LOOP AT io_function->get_arguments( ) INTO lo_argument.
      IF contains_aggregate( lo_argument ) = abap_true.
        rv_aggregate = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD contains_aggregate_in_case.
    DATA ls_when TYPE zcl_sqlite_ast_case=>ty_when.

    IF contains_aggregate( io_case->get_base( ) ) = abap_true.
      rv_aggregate = abap_true.
      RETURN.
    ENDIF.

    LOOP AT io_case->get_whens( ) INTO ls_when.
      IF contains_aggregate( ls_when-condition ) = abap_true
          OR contains_aggregate( ls_when-result ) = abap_true.
        rv_aggregate = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.

    rv_aggregate = contains_aggregate( io_case->get_else( ) ).
  ENDMETHOD.

  METHOD contains_aggregate_in_in.
    DATA lo_argument TYPE REF TO zcl_sqlite_ast_node.

    IF contains_aggregate( io_in->get_expression( ) ) = abap_true.
      rv_aggregate = abap_true.
      RETURN.
    ENDIF.

    LOOP AT io_in->get_values( ) INTO lo_argument.
      IF contains_aggregate( lo_argument ) = abap_true.
        rv_aggregate = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD value_to_aggregate_number.
    DATA lv_text    TYPE string.
    DATA lv_end     TYPE i.
    DATA lv_prefix  TYPE string.
    DATA ls_parse   TYPE ty_integer_parse.

    CASE io_value->value_type( ).
      WHEN zcl_sqlite_value=>c_null.
        ro_value = zcl_sqlite_value=>null( ).
      WHEN zcl_sqlite_value=>c_integer OR zcl_sqlite_value=>c_real.
        ro_value = io_value.
      WHEN zcl_sqlite_value=>c_text.
        lv_text = io_value->as_text( ).
        lv_end = numeric_prefix_end( lv_text ).
        IF lv_end = 0.
          ro_value = zcl_sqlite_value=>real( 0 ).
          RETURN.
        ENDIF.
        lv_prefix = substring( val = lv_text
                               len = lv_end ).
        IF is_integer_text( lv_prefix ) = abap_true.
          ls_parse = integer_from_text( lv_prefix ).
          IF ls_parse-overflow = abap_false.
            ro_value = zcl_sqlite_value=>integer( ls_parse-value ).
          ELSE.
            ro_value = zcl_sqlite_value=>real( real_from_text( lv_prefix ) ).
          ENDIF.
        ELSE.
          ro_value = zcl_sqlite_value=>real( real_from_text( lv_prefix ) ).
        ENDIF.
      WHEN zcl_sqlite_value=>c_blob.
        TRY.
            lv_text = zcl_sqlite_utf8=>decode( io_value->as_blob( ) ).
          CATCH cx_sy_conversion_codepage.
            lv_text = ''.
        ENDTRY.
        lv_end = numeric_prefix_end( lv_text ).
        IF lv_end = 0.
          ro_value = zcl_sqlite_value=>real( 0 ).
        ELSE.
          lv_prefix = substring( val = lv_text
                                 len = lv_end ).
          ro_value = zcl_sqlite_value=>real( real_from_text( lv_prefix ) ).
        ENDIF.
      WHEN OTHERS.
        raise_error( 'unknown value type' ).
    ENDCASE.
  ENDMETHOD.

  METHOD value_to_text.
    ro_value = cast_to_text( io_value ).
  ENDMETHOD.

  METHOD real_of.
    CASE io_value->value_type( ).
      WHEN zcl_sqlite_value=>c_integer.
        rv_value = io_value->as_integer( ).
      WHEN zcl_sqlite_value=>c_real.
        rv_value = io_value->as_real( ).
      WHEN OTHERS.
        rv_value = 0.
    ENDCASE.
  ENDMETHOD.

  METHOD compare_non_null.
    DATA lv_left_rank TYPE i.
    DATA lv_right_rank TYPE i.
    DATA lv_left_integer TYPE int8.
    DATA lv_right_integer TYPE int8.
    DATA lv_left_real TYPE f.
    DATA lv_right_real TYPE f.
    DATA lv_left_bytes TYPE xstring.
    DATA lv_right_bytes TYPE xstring.
    DATA lv_left_text TYPE string.
    DATA lv_right_text TYPE string.

    lv_left_rank = value_rank( io_left ).
    lv_right_rank = value_rank( io_right ).
    IF lv_left_rank < lv_right_rank.
      rv_compare = -1.
      RETURN.
    ELSEIF lv_left_rank > lv_right_rank.
      rv_compare = 1.
      RETURN.
    ENDIF.

    CASE lv_left_rank.
      WHEN 0.
        rv_compare = 0.
      WHEN 1.
        IF io_left->value_type( ) = zcl_sqlite_value=>c_integer
            AND io_right->value_type( ) = zcl_sqlite_value=>c_integer.
          lv_left_integer = io_left->as_integer( ).
          lv_right_integer = io_right->as_integer( ).
          IF lv_left_integer < lv_right_integer.
            rv_compare = -1.
          ELSEIF lv_left_integer > lv_right_integer.
            rv_compare = 1.
          ELSE.
            rv_compare = 0.
          ENDIF.
        ELSEIF io_left->value_type( ) = zcl_sqlite_value=>c_integer.
          rv_compare = compare_int_real(
            iv_integer = io_left->as_integer( )
            iv_real    = io_right->as_real( ) ).
        ELSEIF io_right->value_type( ) = zcl_sqlite_value=>c_integer.
          rv_compare = 0 - compare_int_real(
            iv_integer = io_right->as_integer( )
            iv_real    = io_left->as_real( ) ).
        ELSE.
          lv_left_real = io_left->as_real( ).
          lv_right_real = io_right->as_real( ).
          IF lv_left_real < lv_right_real.
            rv_compare = -1.
          ELSEIF lv_left_real > lv_right_real.
            rv_compare = 1.
          ELSE.
            rv_compare = 0.
          ENDIF.
        ENDIF.
      WHEN 2.
        lv_left_text = collated_text(
          iv_text      = io_left->as_text( )
          iv_collation = iv_collation ).
        lv_right_text = collated_text(
          iv_text      = io_right->as_text( )
          iv_collation = iv_collation ).
        TRY.
            lv_left_bytes = zcl_sqlite_utf8=>encode( lv_left_text ).
            lv_right_bytes = zcl_sqlite_utf8=>encode( lv_right_text ).
          CATCH cx_sy_conversion_codepage.
            raise_error( 'text is not valid UTF-8' ).
        ENDTRY.
        rv_compare = compare_bytes( iv_left  = lv_left_bytes
                                    iv_right = lv_right_bytes ).
      WHEN 3.
        rv_compare = compare_bytes(
          iv_left  = io_left->as_blob( )
          iv_right = io_right->as_blob( ) ).
      WHEN OTHERS.
        raise_error( 'unknown value type' ).
    ENDCASE.
  ENDMETHOD.

  METHOD compare_int_real.
    DATA lv_floor_real TYPE f.
    DATA lv_floor_integer TYPE int8.

    IF zcl_sqlite_bytes=>is_nan( iv_real ) = abap_true.
      rv_compare = 1.
      RETURN.
    ENDIF.
    IF iv_real >= c_int_boundary.
      rv_compare = -1.
      RETURN.
    ENDIF.
    IF iv_real < c_int_min_boundary.
      rv_compare = 1.
      RETURN.
    ENDIF.

    lv_floor_real = floor( iv_real ).
    lv_floor_integer = lv_floor_real.
    IF iv_real = lv_floor_real.
      IF iv_integer < lv_floor_integer.
        rv_compare = -1.
      ELSEIF iv_integer > lv_floor_integer.
        rv_compare = 1.
      ELSE.
        rv_compare = 0.
      ENDIF.
    ELSEIF iv_integer <= lv_floor_integer.
      rv_compare = -1.
    ELSE.
      rv_compare = 1.
    ENDIF.
  ENDMETHOD.

  METHOD compare_bytes.
    DATA lv_length TYPE i.
    DATA lv_offset TYPE i.
    DATA lv_left_byte TYPE int8.
    DATA lv_right_byte TYPE int8.

    IF xstrlen( iv_left ) < xstrlen( iv_right ).
      lv_length = xstrlen( iv_left ).
    ELSE.
      lv_length = xstrlen( iv_right ).
    ENDIF.

    DO lv_length TIMES.
      lv_offset = sy-index - 1.
      lv_left_byte = zcl_sqlite_bytes=>read_u8(
        iv_data   = iv_left
        iv_offset = lv_offset ).
      lv_right_byte = zcl_sqlite_bytes=>read_u8(
        iv_data   = iv_right
        iv_offset = lv_offset ).
      IF lv_left_byte < lv_right_byte.
        rv_compare = -1.
        RETURN.
      ELSEIF lv_left_byte > lv_right_byte.
        rv_compare = 1.
        RETURN.
      ENDIF.
    ENDDO.

    IF xstrlen( iv_left ) < xstrlen( iv_right ).
      rv_compare = -1.
    ELSEIF xstrlen( iv_left ) > xstrlen( iv_right ).
      rv_compare = 1.
    ELSE.
      rv_compare = 0.
    ENDIF.
  ENDMETHOD.

  METHOD value_rank.
    CASE io_value->value_type( ).
      WHEN zcl_sqlite_value=>c_null.
        rv_rank = 0.
      WHEN zcl_sqlite_value=>c_integer OR zcl_sqlite_value=>c_real.
        rv_rank = 1.
      WHEN zcl_sqlite_value=>c_text.
        rv_rank = 2.
      WHEN zcl_sqlite_value=>c_blob.
        rv_rank = 3.
      WHEN OTHERS.
        raise_error( 'unknown value type' ).
    ENDCASE.
  ENDMETHOD.

  METHOD apply_affinity.
    DATA lv_affinity TYPE string.
    DATA lv_text TYPE string.
    DATA lv_real TYPE f.
    DATA lv_trunc TYPE f.
    DATA lv_integer TYPE int8.

    IF io_value->is_null( ) = abap_true.
      ro_value = io_value.
      RETURN.
    ENDIF.

    lv_affinity = zcl_sqlite_schema=>affinity_of( iv_type ).
    CASE lv_affinity.
      WHEN zcl_sqlite_schema=>c_affinity_blob.
        ro_value = io_value.
      WHEN zcl_sqlite_schema=>c_affinity_text.
        IF io_value->value_type( ) = zcl_sqlite_value=>c_integer
            OR io_value->value_type( ) = zcl_sqlite_value=>c_real.
          ro_value = cast_to_text( io_value ).
        ELSE.
          ro_value = io_value.
        ENDIF.
      WHEN zcl_sqlite_schema=>c_affinity_real.
        CASE io_value->value_type( ).
          WHEN zcl_sqlite_value=>c_integer.
            ro_value = cast_to_real( io_value ).
          WHEN zcl_sqlite_value=>c_text.
            lv_text = io_value->as_text( ).
            IF is_full_numeric_text( lv_text ) = abap_true.
              ro_value = text_to_numeric( lv_text ).
              IF ro_value->value_type( ) = zcl_sqlite_value=>c_integer.
                ro_value = cast_to_real( ro_value ).
              ENDIF.
            ELSE.
              ro_value = io_value.
            ENDIF.
          WHEN OTHERS.
            ro_value = io_value.
        ENDCASE.
      WHEN zcl_sqlite_schema=>c_affinity_integer
          OR zcl_sqlite_schema=>c_affinity_numeric.
        CASE io_value->value_type( ).
          WHEN zcl_sqlite_value=>c_integer.
            ro_value = io_value.
          WHEN zcl_sqlite_value=>c_real.
            lv_real = io_value->as_real( ).
            IF lv_real >= c_int_min_boundary
                AND lv_real < c_int_boundary
                AND zcl_sqlite_bytes=>is_nan( lv_real ) = abap_false.
              lv_trunc = truncate_real( lv_real ).
              IF lv_real = lv_trunc.
                lv_integer = lv_trunc.
                ro_value = zcl_sqlite_value=>integer( lv_integer ).
                RETURN.
              ENDIF.
            ENDIF.
            ro_value = io_value.
          WHEN zcl_sqlite_value=>c_text.
            lv_text = io_value->as_text( ).
            IF is_full_numeric_text( lv_text ) = abap_true.
              ro_value = text_to_numeric( lv_text ).
            ELSE.
              ro_value = io_value.
            ENDIF.
          WHEN OTHERS.
            ro_value = io_value.
        ENDCASE.
      WHEN OTHERS.
        ro_value = io_value.
    ENDCASE.
  ENDMETHOD.

  METHOD cast_value.
    CASE zcl_sqlite_schema=>affinity_of( iv_type ).
      WHEN zcl_sqlite_schema=>c_affinity_integer.
        ro_value = cast_to_integer( io_value ).
      WHEN zcl_sqlite_schema=>c_affinity_text.
        ro_value = cast_to_text( io_value ).
      WHEN zcl_sqlite_schema=>c_affinity_blob.
        ro_value = cast_to_blob( io_value ).
      WHEN zcl_sqlite_schema=>c_affinity_real.
        ro_value = cast_to_real( io_value ).
      WHEN OTHERS.
        ro_value = cast_to_numeric( io_value ).
    ENDCASE.
  ENDMETHOD.

  METHOD cast_to_integer.
    DATA lv_integer TYPE int8.
    DATA lv_text TYPE string.

    CASE io_value->value_type( ).
      WHEN zcl_sqlite_value=>c_integer.
        ro_value = io_value.
      WHEN zcl_sqlite_value=>c_real.
        ro_value = zcl_sqlite_value=>integer( real_to_integer( io_value->as_real( ) ) ).
      WHEN zcl_sqlite_value=>c_text.
        ro_value = zcl_sqlite_value=>integer( text_to_integer( io_value->as_text( ) ) ).
      WHEN zcl_sqlite_value=>c_blob.
        TRY.
            lv_text = zcl_sqlite_utf8=>decode( io_value->as_blob( ) ).
          CATCH cx_sy_conversion_codepage.
            lv_text = ''.
        ENDTRY.
        lv_integer = text_to_integer( lv_text ).
        ro_value = zcl_sqlite_value=>integer( lv_integer ).
      WHEN OTHERS.
        raise_error( 'unknown value type' ).
    ENDCASE.
  ENDMETHOD.

  METHOD cast_to_real.
    DATA lv_text TYPE string.

    CASE io_value->value_type( ).
      WHEN zcl_sqlite_value=>c_integer.
        ro_value = zcl_sqlite_value=>real( io_value->as_integer( ) ).
      WHEN zcl_sqlite_value=>c_real.
        ro_value = io_value.
      WHEN zcl_sqlite_value=>c_text.
        ro_value = zcl_sqlite_value=>real( text_to_real( io_value->as_text( ) ) ).
      WHEN zcl_sqlite_value=>c_blob.
        TRY.
            lv_text = zcl_sqlite_utf8=>decode( io_value->as_blob( ) ).
          CATCH cx_sy_conversion_codepage.
            lv_text = ''.
        ENDTRY.
        ro_value = zcl_sqlite_value=>real( text_to_real( lv_text ) ).
      WHEN OTHERS.
        raise_error( 'unknown value type' ).
    ENDCASE.
  ENDMETHOD.

  METHOD cast_to_text.
    CASE io_value->value_type( ).
      WHEN zcl_sqlite_value=>c_integer.
        ro_value = zcl_sqlite_value=>text( integer_to_text( io_value->as_integer( ) ) ).
      WHEN zcl_sqlite_value=>c_real.
        ro_value = zcl_sqlite_value=>text( real_to_text( io_value->as_real( ) ) ).
      WHEN zcl_sqlite_value=>c_text.
        ro_value = io_value.
      WHEN zcl_sqlite_value=>c_blob.
        ro_value = zcl_sqlite_value=>text( blob_as_text( io_value ) ).
      WHEN OTHERS.
        raise_error( 'unknown value type' ).
    ENDCASE.
  ENDMETHOD.

  METHOD cast_to_blob.
    DATA lv_text TYPE string.

    CASE io_value->value_type( ).
      WHEN zcl_sqlite_value=>c_blob.
        ro_value = io_value.
      WHEN zcl_sqlite_value=>c_text.
        TRY.
            ro_value = zcl_sqlite_value=>blob( zcl_sqlite_utf8=>encode( io_value->as_text( ) ) ).
          CATCH cx_sy_conversion_codepage.
            raise_error( 'text is not valid UTF-8' ).
        ENDTRY.
      WHEN zcl_sqlite_value=>c_integer.
        lv_text = integer_to_text( io_value->as_integer( ) ).
        TRY.
            ro_value = zcl_sqlite_value=>blob( zcl_sqlite_utf8=>encode( lv_text ) ).
          CATCH cx_sy_conversion_codepage.
            raise_error( 'text is not valid UTF-8' ).
        ENDTRY.
      WHEN zcl_sqlite_value=>c_real.
        lv_text = real_to_text( io_value->as_real( ) ).
        TRY.
            ro_value = zcl_sqlite_value=>blob( zcl_sqlite_utf8=>encode( lv_text ) ).
          CATCH cx_sy_conversion_codepage.
            raise_error( 'text is not valid UTF-8' ).
        ENDTRY.
      WHEN OTHERS.
        raise_error( 'unknown value type' ).
    ENDCASE.
  ENDMETHOD.

  METHOD cast_to_numeric.
    DATA lv_text TYPE string.

    CASE io_value->value_type( ).
      WHEN zcl_sqlite_value=>c_integer OR zcl_sqlite_value=>c_real.
        ro_value = io_value.
      WHEN zcl_sqlite_value=>c_text.
        ro_value = text_to_numeric( io_value->as_text( ) ).
      WHEN zcl_sqlite_value=>c_blob.
        TRY.
            lv_text = zcl_sqlite_utf8=>decode( io_value->as_blob( ) ).
          CATCH cx_sy_conversion_codepage.
            lv_text = ''.
        ENDTRY.
        ro_value = text_to_numeric( lv_text ).
      WHEN OTHERS.
        raise_error( 'unknown value type' ).
    ENDCASE.
  ENDMETHOD.

  METHOD text_to_arithmetic.
    DATA lv_end TYPE i.
    DATA lv_prefix TYPE string.
    DATA ls_parse TYPE ty_integer_parse.

    lv_end = numeric_prefix_end( iv_text ).
    IF lv_end = 0.
      ro_value = zcl_sqlite_value=>integer( 0 ).
      RETURN.
    ENDIF.
    lv_prefix = substring( val = iv_text
                           len = lv_end ).

    IF is_integer_text( lv_prefix ) = abap_true.
      ls_parse = integer_from_text( lv_prefix ).
      IF ls_parse-overflow = abap_false.
        ro_value = zcl_sqlite_value=>integer( ls_parse-value ).
        RETURN.
      ENDIF.
    ENDIF.

    ro_value = zcl_sqlite_value=>real( real_from_text( lv_prefix ) ).
  ENDMETHOD.

  METHOD text_to_numeric.
    DATA lv_end TYPE i.
    DATA lv_prefix TYPE string.
    DATA lv_real TYPE f.
    DATA lv_trunc TYPE f.
    DATA lv_integer TYPE int8.
    DATA ls_parse TYPE ty_integer_parse.

    lv_end = numeric_prefix_end( iv_text ).
    IF lv_end = 0.
      ro_value = zcl_sqlite_value=>integer( 0 ).
      RETURN.
    ENDIF.
    lv_prefix = substring( val = iv_text
                           len = lv_end ).

    IF is_integer_text( lv_prefix ) = abap_true.
      ls_parse = integer_from_text( lv_prefix ).
      IF ls_parse-overflow = abap_false.
        ro_value = zcl_sqlite_value=>integer( ls_parse-value ).
        RETURN.
      ENDIF.
      ro_value = zcl_sqlite_value=>real( real_from_text( lv_prefix ) ).
      RETURN.
    ENDIF.

    lv_real = real_from_text( lv_prefix ).
    IF lv_real >= c_int_min_boundary AND lv_real < c_int_boundary
        AND zcl_sqlite_bytes=>is_nan( lv_real ) = abap_false.
      lv_trunc = truncate_real( lv_real ).
      IF lv_real = lv_trunc.
        lv_integer = lv_trunc.
        ro_value = zcl_sqlite_value=>integer( lv_integer ).
        RETURN.
      ENDIF.
    ENDIF.
    ro_value = zcl_sqlite_value=>real( lv_real ).
  ENDMETHOD.

  METHOD text_to_integer.
    DATA lv_end TYPE i.
    DATA lv_prefix TYPE string.
    DATA ls_parse TYPE ty_integer_parse.

    lv_end = integer_prefix_end( iv_text ).
    IF lv_end = 0.
      rv_value = 0.
      RETURN.
    ENDIF.
    lv_prefix = substring( val = iv_text
                           len = lv_end ).
    ls_parse = integer_from_text( lv_prefix ).
    IF ls_parse-overflow = abap_true.
      IF lv_prefix CA '-'.
        rv_value = c_min_integer.
      ELSE.
        rv_value = c_max_integer.
      ENDIF.
    ELSE.
      rv_value = ls_parse-value.
    ENDIF.
  ENDMETHOD.

  METHOD text_to_real.
    DATA lv_end TYPE i.
    DATA lv_prefix TYPE string.

    lv_end = numeric_prefix_end( iv_text ).
    IF lv_end = 0.
      rv_value = 0.
      RETURN.
    ENDIF.
    lv_prefix = substring( val = iv_text
                           len = lv_end ).
    rv_value = real_from_text( lv_prefix ).
  ENDMETHOD.

  METHOD integer_from_text.
    DATA lv_text TYPE string.
    DATA lv_pos TYPE i.
    DATA lv_length TYPE i.
    DATA lv_char TYPE string.
    DATA lv_digits TYPE string.
    DATA lv_negative TYPE abap_bool.
    DATA lv_signed TYPE string.

    lv_text = iv_text.
    lv_length = strlen( lv_text ).
    lv_pos = 1.

    WHILE lv_pos <= lv_length.
      lv_char = substring( val = lv_text
                           off = lv_pos - 1
                           len = 1 ).
      IF is_space_char( lv_char ) = abap_false.
        EXIT.
      ENDIF.
      lv_pos = lv_pos + 1.
    ENDWHILE.

    IF lv_pos <= lv_length.
      lv_char = substring( val = lv_text
                           off = lv_pos - 1
                           len = 1 ).
      CASE lv_char.
        WHEN '-'.
          lv_negative = abap_true.
          lv_pos = lv_pos + 1.
        WHEN '+'.
          lv_pos = lv_pos + 1.
      ENDCASE.
    ENDIF.

    WHILE lv_pos <= lv_length.
      lv_char = substring( val = lv_text
                           off = lv_pos - 1
                           len = 1 ).
      IF lv_char < '0' OR lv_char > '9'.
        EXIT.
      ENDIF.
      lv_digits = lv_digits && lv_char.
      lv_pos = lv_pos + 1.
    ENDWHILE.

    IF lv_digits IS INITIAL.
      lv_digits = '0'.
    ENDIF.
    WHILE strlen( lv_digits ) > 1
        AND substring( val = lv_digits
                       len = 1 ) = '0'.
      lv_digits = substring( val = lv_digits
                             off = 1 ).
    ENDWHILE.

    IF lv_negative = abap_true.
      IF strlen( lv_digits ) > 19
          OR ( strlen( lv_digits ) = 19 AND lv_digits > c_min_magnitude_text ).
        rs_value-overflow = abap_true.
        RETURN.
      ENDIF.
      lv_signed = '-' && lv_digits.
    ELSE.
      IF strlen( lv_digits ) > 19
          OR ( strlen( lv_digits ) = 19 AND lv_digits > c_max_integer_text ).
        rs_value-overflow = abap_true.
        RETURN.
      ENDIF.
      lv_signed = lv_digits.
    ENDIF.

    rs_value-value = lv_signed.
  ENDMETHOD.

  METHOD real_from_text.
    TRY.
        rv_value = iv_text.
      CATCH cx_sy_conversion_no_number.
        rv_value = 0.
      CATCH cx_sy_conversion_overflow.
        rv_value = c_max_real.
    ENDTRY.
  ENDMETHOD.

  METHOD is_full_numeric_text.
    DATA lv_end TYPE i.
    DATA lv_length TYPE i.
    DATA lv_pos TYPE i.
    DATA lv_char TYPE string.

    lv_end = numeric_prefix_end( iv_text ).
    IF lv_end = 0.
      RETURN.
    ENDIF.

    lv_length = strlen( iv_text ).
    lv_pos = lv_end + 1.
    WHILE lv_pos <= lv_length.
      lv_char = substring(
        val = iv_text
        off = lv_pos - 1
        len = 1 ).
      IF is_space_char( lv_char ) = abap_false.
        RETURN.
      ENDIF.
      lv_pos = lv_pos + 1.
    ENDWHILE.

    rv_full = abap_true.
  ENDMETHOD.

  METHOD numeric_prefix_end.
    DATA lv_text TYPE string.
    DATA lv_pos TYPE i.
    DATA lv_length TYPE i.
    DATA lv_char TYPE string.
    DATA lv_digits TYPE i.
    DATA lv_exponent_start TYPE i.
    DATA lv_exponent_digits TYPE i.

    lv_text = iv_text.
    lv_length = strlen( lv_text ).
    lv_pos = 1.

    WHILE lv_pos <= lv_length.
      lv_char = substring( val = lv_text
                           off = lv_pos - 1
                           len = 1 ).
      IF is_space_char( lv_char ) = abap_false.
        EXIT.
      ENDIF.
      lv_pos = lv_pos + 1.
    ENDWHILE.

    IF lv_pos <= lv_length.
      lv_char = substring( val = lv_text
                           off = lv_pos - 1
                           len = 1 ).
      IF lv_char = '-' OR lv_char = '+'.
        lv_pos = lv_pos + 1.
      ENDIF.
    ENDIF.

    WHILE lv_pos <= lv_length.
      lv_char = substring( val = lv_text
                           off = lv_pos - 1
                           len = 1 ).
      IF lv_char < '0' OR lv_char > '9'.
        EXIT.
      ENDIF.
      lv_digits = lv_digits + 1.
      lv_pos = lv_pos + 1.
    ENDWHILE.

    IF lv_pos <= lv_length.
      lv_char = substring( val = lv_text
                           off = lv_pos - 1
                           len = 1 ).
      IF lv_char = '.'.
        lv_pos = lv_pos + 1.
        WHILE lv_pos <= lv_length.
          lv_char = substring( val = lv_text
                               off = lv_pos - 1
                               len = 1 ).
          IF lv_char < '0' OR lv_char > '9'.
            EXIT.
          ENDIF.
          lv_digits = lv_digits + 1.
          lv_pos = lv_pos + 1.
        ENDWHILE.
      ENDIF.
    ENDIF.

    IF lv_digits = 0.
      rv_end = 0.
      RETURN.
    ENDIF.

    lv_exponent_start = lv_pos.
    IF lv_pos <= lv_length.
      lv_char = substring( val = lv_text
                           off = lv_pos - 1
                           len = 1 ).
      IF lv_char = 'e' OR lv_char = 'E'.
        lv_pos = lv_pos + 1.
        IF lv_pos <= lv_length.
          lv_char = substring( val = lv_text
                               off = lv_pos - 1
                               len = 1 ).
          IF lv_char = '-' OR lv_char = '+'.
            lv_pos = lv_pos + 1.
          ENDIF.
        ENDIF.
        WHILE lv_pos <= lv_length.
          lv_char = substring( val = lv_text
                               off = lv_pos - 1
                               len = 1 ).
          IF lv_char < '0' OR lv_char > '9'.
            EXIT.
          ENDIF.
          lv_exponent_digits = lv_exponent_digits + 1.
          lv_pos = lv_pos + 1.
        ENDWHILE.
        IF lv_exponent_digits = 0.
          lv_pos = lv_exponent_start.
        ENDIF.
      ENDIF.
    ENDIF.

    rv_end = lv_pos - 1.
  ENDMETHOD.

  METHOD integer_prefix_end.
    DATA lv_text TYPE string.
    DATA lv_pos TYPE i.
    DATA lv_length TYPE i.
    DATA lv_char TYPE string.
    DATA lv_digits TYPE i.

    lv_text = iv_text.
    lv_length = strlen( lv_text ).
    lv_pos = 1.

    WHILE lv_pos <= lv_length.
      lv_char = substring( val = lv_text
                           off = lv_pos - 1
                           len = 1 ).
      IF is_space_char( lv_char ) = abap_false.
        EXIT.
      ENDIF.
      lv_pos = lv_pos + 1.
    ENDWHILE.

    IF lv_pos <= lv_length.
      lv_char = substring( val = lv_text
                           off = lv_pos - 1
                           len = 1 ).
      IF lv_char = '-' OR lv_char = '+'.
        lv_pos = lv_pos + 1.
      ENDIF.
    ENDIF.

    WHILE lv_pos <= lv_length.
      lv_char = substring( val = lv_text
                           off = lv_pos - 1
                           len = 1 ).
      IF lv_char < '0' OR lv_char > '9'.
        EXIT.
      ENDIF.
      lv_digits = lv_digits + 1.
      lv_pos = lv_pos + 1.
    ENDWHILE.

    IF lv_digits = 0.
      rv_end = 0.
    ELSE.
      rv_end = lv_pos - 1.
    ENDIF.
  ENDMETHOD.

  METHOD is_integer_text.
    DATA lv_text TYPE string.
    DATA lv_pos TYPE i.
    DATA lv_length TYPE i.
    DATA lv_char TYPE string.

    lv_text = iv_text.
    lv_length = strlen( lv_text ).
    lv_pos = 1.

    WHILE lv_pos <= lv_length.
      lv_char = substring( val = lv_text
                           off = lv_pos - 1
                           len = 1 ).
      IF is_space_char( lv_char ) = abap_false.
        EXIT.
      ENDIF.
      lv_pos = lv_pos + 1.
    ENDWHILE.

    IF lv_pos <= lv_length.
      lv_char = substring( val = lv_text
                           off = lv_pos - 1
                           len = 1 ).
      IF lv_char = '-' OR lv_char = '+'.
        lv_pos = lv_pos + 1.
      ENDIF.
    ENDIF.

    IF lv_pos > lv_length.
      rv_result = abap_false.
      RETURN.
    ENDIF.
    lv_char = substring( val = lv_text
                         off = lv_pos - 1
                         len = 1 ).
    IF lv_char < '0' OR lv_char > '9'.
      rv_result = abap_false.
      RETURN.
    ENDIF.

    WHILE lv_pos <= lv_length.
      lv_char = substring( val = lv_text
                           off = lv_pos - 1
                           len = 1 ).
      IF lv_char >= '0' AND lv_char <= '9'.
        lv_pos = lv_pos + 1.
        CONTINUE.
      ENDIF.
      EXIT.
    ENDWHILE.

    WHILE lv_pos <= lv_length.
      lv_char = substring( val = lv_text
                           off = lv_pos - 1
                           len = 1 ).
      IF is_space_char( lv_char ) = abap_false.
        rv_result = abap_false.
        RETURN.
      ENDIF.
      lv_pos = lv_pos + 1.
    ENDWHILE.

    rv_result = abap_true.
  ENDMETHOD.

  METHOD is_space_char.
    rv_result = xsdbool(
      iv_char = | |
      OR iv_char = cl_abap_char_utilities=>horizontal_tab
      OR iv_char = cl_abap_char_utilities=>vertical_tab
      OR iv_char = cl_abap_char_utilities=>newline
      OR iv_char = cl_abap_char_utilities=>form_feed
      OR iv_char = substring( val = cl_abap_char_utilities=>cr_lf
                              len = 1 ) ).
  ENDMETHOD.

  METHOD bool_to_int.
    IF iv_value = abap_true.
      rv_value = 1.
    ELSE.
      rv_value = 0.
    ENDIF.
  ENDMETHOD.

  METHOD blob_as_text.
    TRY.
        rv_text = zcl_sqlite_utf8=>decode( io_value->as_blob( ) ).
      CATCH cx_sy_conversion_codepage.
        raise_error( 'blob is not valid UTF-8 text' ).
    ENDTRY.
  ENDMETHOD.

  METHOD integer_to_text.
    rv_text = |{ iv_value }|.
  ENDMETHOD.

  METHOD real_to_text.
    rv_text = real_to_text_precision(
      iv_value  = iv_value
      iv_digits = 15 ).
  ENDMETHOD.

  METHOD real_to_text_precision.
    DATA lv_negative TYPE abap_bool.
    DATA lv_abs TYPE f.
    DATA lv_work TYPE f.
    DATA lv_exp TYPE i.
    DATA lv_scale_exp TYPE i.
    DATA lv_scaled_real TYPE f.
    DATA lv_scaled TYPE int8.
    DATA lv_digits TYPE string.
    DATA lv_sign TYPE string.

    IF zcl_sqlite_bytes=>is_nan( iv_value ) = abap_true.
      rv_text = 'NULL'.
      RETURN.
    ENDIF.
    IF iv_value = 0.
      rv_text = '0.0'.
      RETURN.
    ENDIF.

    IF iv_value < 0.
      lv_negative = abap_true.
      lv_abs = 0 - iv_value.
    ELSE.
      lv_abs = iv_value.
    ENDIF.

    IF lv_abs > c_max_real.
      IF lv_negative = abap_true.
        rv_text = '-Inf'.
      ELSE.
        rv_text = 'Inf'.
      ENDIF.
      RETURN.
    ENDIF.

    lv_work = lv_abs.
    lv_exp = 0.
    WHILE lv_work >= 10.
      lv_work = lv_work / 10.
      lv_exp = lv_exp + 1.
    ENDWHILE.
    WHILE lv_work < 1.
      lv_work = lv_work * 10.
      lv_exp = lv_exp - 1.
    ENDWHILE.

    lv_scale_exp = iv_digits - 1 - lv_exp.
    IF lv_scale_exp >= -300 AND lv_scale_exp <= 300.
      lv_scaled_real = lv_abs * power_of_ten( lv_scale_exp ).
    ELSE.
      lv_scaled_real = lv_work * c_ten_pow_14.
    ENDIF.

    lv_scaled = floor( lv_scaled_real + c_half ).
    IF iv_digits = 16.
      IF lv_scaled >= c_scaled_limit_16.
        lv_scaled = lv_scaled DIV 10.
        lv_exp = lv_exp + 1.
      ENDIF.
    ELSEIF lv_scaled >= c_scaled_limit.
      lv_scaled = lv_scaled DIV 10.
      lv_exp = lv_exp + 1.
    ENDIF.

    lv_digits = integer_to_text( lv_scaled ).
    WHILE strlen( lv_digits ) < iv_digits.
      lv_digits = '0' && lv_digits.
    ENDWHILE.

    IF lv_negative = abap_true.
      lv_sign = '-'.
    ENDIF.

    IF lv_exp < -4 OR lv_exp >= iv_digits.
      rv_text = format_real_scientific(
        iv_digits = lv_digits
        iv_exp    = lv_exp
        iv_sign   = lv_sign ).
    ELSE.
      rv_text = format_real_fixed(
        iv_digits = lv_digits
        iv_exp    = lv_exp
        iv_sign   = lv_sign ).
    ENDIF.
  ENDMETHOD.

  METHOD strip_trailing_zeros.
    DATA lv_length TYPE i.
    DATA lv_last TYPE string.

    lv_length = strlen( iv_text ).
    WHILE lv_length > 0.
      lv_last = substring( val = iv_text
                           off = lv_length - 1
                           len = 1 ).
      IF lv_last <> '0'.
        EXIT.
      ENDIF.
      lv_length = lv_length - 1.
    ENDWHILE.
    rv_text = substring( val = iv_text
                         len = lv_length ).
  ENDMETHOD.

  METHOD format_real_scientific.
    DATA lv_fraction TYPE string.
    DATA lv_exp_text TYPE string.
    DATA lv_exp_abs TYPE int8.
    DATA lv_exp_sign TYPE string.

    lv_fraction = strip_trailing_zeros( substring( val = iv_digits
                                                   off = 1 ) ).
    IF lv_fraction IS INITIAL.
      lv_fraction = '0'.
    ENDIF.

    lv_exp_abs = iv_exp.
    IF lv_exp_abs < 0.
      lv_exp_abs = 0 - lv_exp_abs.
      lv_exp_sign = '-'.
    ELSE.
      lv_exp_sign = '+'.
    ENDIF.
    lv_exp_text = integer_to_text( lv_exp_abs ).
    WHILE strlen( lv_exp_text ) < 2.
      lv_exp_text = '0' && lv_exp_text.
    ENDWHILE.

    rv_text = |{ iv_sign }{ substring( val = iv_digits
                                       len = 1 ) }.{ lv_fraction }e{ lv_exp_sign }{ lv_exp_text }|.
  ENDMETHOD.

  METHOD format_real_fixed.
    DATA lv_fraction TYPE string.
    DATA lv_integer_part TYPE string.
    DATA lv_pos TYPE i.
    DATA lv_zeros TYPE i.

    IF iv_exp >= 0.
      lv_pos = iv_exp + 1.
      lv_integer_part = substring( val = iv_digits
                                   len = lv_pos ).
      IF lv_pos < strlen( iv_digits ).
        lv_fraction = strip_trailing_zeros( substring( val = iv_digits
                                                       off = lv_pos ) ).
        IF lv_fraction IS NOT INITIAL.
          rv_text = iv_sign && lv_integer_part && '.' && lv_fraction.
          RETURN.
        ENDIF.
      ENDIF.
      rv_text = iv_sign && lv_integer_part && '.0'.
      RETURN.
    ENDIF.

    lv_zeros = 0 - iv_exp - 1.
    lv_fraction = strip_trailing_zeros( zero_string( lv_zeros ) && iv_digits ).
    IF lv_fraction IS INITIAL.
      lv_fraction = '0'.
    ENDIF.
    rv_text = iv_sign && '0.' && lv_fraction.
  ENDMETHOD.

  METHOD zero_string.
    DO iv_count TIMES.
      rv_text = rv_text && '0'.
    ENDDO.
  ENDMETHOD.

  METHOD power_of_ten.
    DATA lv_count TYPE i.

    rv_value = 1.
    IF iv_exponent >= 0.
      DO iv_exponent TIMES.
        rv_value = rv_value * 10.
      ENDDO.
    ELSE.
      lv_count = 0 - iv_exponent.
      DO lv_count TIMES.
        rv_value = rv_value / 10.
      ENDDO.
    ENDIF.
  ENDMETHOD.

  METHOD add_overflow.
    IF iv_left > 0 AND iv_right > 0
        AND iv_left > c_max_integer - iv_right.
      rv_overflow = abap_true.
    ELSEIF iv_left < 0 AND iv_right < 0
        AND iv_left < c_min_integer - iv_right.
      rv_overflow = abap_true.
    ENDIF.
  ENDMETHOD.

  METHOD sub_overflow.
    IF iv_right > 0 AND iv_left < c_min_integer + iv_right.
      rv_overflow = abap_true.
    ELSEIF iv_right < 0 AND iv_left > c_max_integer + iv_right.
      rv_overflow = abap_true.
    ENDIF.
  ENDMETHOD.

  METHOD mul_overflow.
    IF iv_left = 0 OR iv_right = 0.
      RETURN.
    ENDIF.
    IF iv_right = -1.
      rv_overflow = xsdbool( iv_left = c_min_integer ).
      RETURN.
    ENDIF.
    IF iv_right > 0.
      IF iv_left > integer_divide( iv_left  = c_max_integer
                                   iv_right = iv_right )
          OR iv_left < integer_divide( iv_left  = c_min_integer
                                       iv_right = iv_right ).
        rv_overflow = abap_true.
      ENDIF.
    ELSEIF iv_left > integer_divide( iv_left  = c_min_integer
                                     iv_right = iv_right )
          OR iv_left < integer_divide( iv_left  = c_max_integer
                                       iv_right = iv_right ).
      rv_overflow = abap_true.

    ENDIF.
  ENDMETHOD.

  METHOD real_to_integer.
    IF zcl_sqlite_bytes=>is_nan( iv_value ) = abap_true.
      rv_value = 0.
    ELSEIF iv_value >= c_int_boundary.
      rv_value = c_max_integer.
    ELSEIF iv_value < c_int_min_boundary.
      rv_value = c_min_integer.
    ELSE.
      rv_value = truncate_real( iv_value ).
    ENDIF.
  ENDMETHOD.

  METHOD integer_divide.
    DATA lv_remainder TYPE int8.

    IF iv_left = 0.
      rv_value = 0.
      RETURN.
    ENDIF.

    rv_value = iv_left DIV iv_right.
    lv_remainder = iv_left MOD iv_right.
    IF lv_remainder <> 0 AND iv_left < 0.
      IF iv_right > 0.
        rv_value = rv_value + 1.
      ELSE.
        rv_value = rv_value - 1.
      ENDIF.
    ENDIF.
  ENDMETHOD.

  METHOD integer_modulo.
    rv_value = iv_left MOD iv_right.
    IF iv_left < 0 AND rv_value <> 0.
      IF iv_right < 0.
        rv_value = rv_value + iv_right.
      ELSE.
        rv_value = rv_value - iv_right.
      ENDIF.
    ENDIF.
  ENDMETHOD.

  METHOD truncate_real.
    IF iv_value >= 0.
      rv_value = floor( iv_value ).
    ELSE.
      rv_value = 0 - floor( 0 - iv_value ).
    ENDIF.
  ENDMETHOD.

  METHOD int8_to_bytes.
    DATA lv_field TYPE x LENGTH 8.

    lv_field = iv_value.
    rv_data = lv_field.
  ENDMETHOD.

  METHOD bytes_to_int8.
    rv_value = iv_data.
  ENDMETHOD.

  METHOD bitwise_not.
    DATA lv_data TYPE xstring.

    lv_data = int8_to_bytes( iv_value ).
    lv_data = BIT-NOT lv_data.
    rv_value = bytes_to_int8( lv_data ).
  ENDMETHOD.

  METHOD bit_shift_left.
    DATA lv_data TYPE xstring.
    DATA lv_out TYPE xstring.
    DATA lv_index TYPE i.
    DATA lv_byte TYPE int8.
    DATA lv_next TYPE int8.
    DATA lv_carry TYPE int8.

    IF iv_shift <= 0.
      rv_value = iv_value.
      RETURN.
    ENDIF.
    IF iv_shift >= 64.
      rv_value = 0.
      RETURN.
    ENDIF.

    lv_data = int8_to_bytes( iv_value ).
    DO iv_shift TIMES.
      lv_out = '0000000000000000'.
      lv_carry = 0.
      DO 8 TIMES.
        lv_index = 8 - sy-index.
        lv_byte = zcl_sqlite_bytes=>read_u8( iv_data   = lv_data
                                             iv_offset = lv_index ).
        lv_next = lv_byte * 2 + lv_carry.
        lv_carry = lv_next DIV 256.
        lv_next = lv_next MOD 256.
        lv_out = zcl_sqlite_bytes=>write_u8(
          iv_data   = lv_out
          iv_offset = lv_index
          iv_value  = lv_next ).
      ENDDO.
      lv_data = lv_out.
    ENDDO.
    rv_value = bytes_to_int8( lv_data ).
  ENDMETHOD.

  METHOD bit_shift_right.
    DATA lv_data TYPE xstring.
    DATA lv_out TYPE xstring.
    DATA lv_index TYPE i.
    DATA lv_byte TYPE int8.
    DATA lv_next TYPE int8.
    DATA lv_carry TYPE int8.
    DATA lv_sign TYPE int8.

    IF iv_shift <= 0.
      rv_value = iv_value.
      RETURN.
    ENDIF.
    IF iv_shift >= 64.
      IF iv_value < 0.
        rv_value = -1.
      ELSE.
        rv_value = 0.
      ENDIF.
      RETURN.
    ENDIF.

    lv_data = int8_to_bytes( iv_value ).
    lv_byte = zcl_sqlite_bytes=>read_u8( iv_data   = lv_data
                                         iv_offset = 0 ).
    IF lv_byte >= 128.
      lv_sign = 1.
    ENDIF.

    DO iv_shift TIMES.
      lv_out = '0000000000000000'.
      lv_carry = lv_sign.
      DO 8 TIMES.
        lv_index = sy-index - 1.
        lv_byte = zcl_sqlite_bytes=>read_u8( iv_data   = lv_data
                                             iv_offset = lv_index ).
        lv_next = lv_byte DIV 2 + lv_carry * 128.
        lv_carry = lv_byte MOD 2.
        lv_out = zcl_sqlite_bytes=>write_u8(
          iv_data   = lv_out
          iv_offset = lv_index
          iv_value  = lv_next ).
      ENDDO.
      lv_data = lv_out.
    ENDDO.
    rv_value = bytes_to_int8( lv_data ).
  ENDMETHOD.

  METHOD raise_error.
    RAISE EXCEPTION TYPE zcx_sqlite_error
      EXPORTING
        iv_code    = zcx_sqlite_error=>sqlite_error
        iv_message = iv_message.
  ENDMETHOD.

ENDCLASS.
