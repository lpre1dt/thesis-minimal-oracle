CLASS lhc_OracleState DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.

    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested_authorizations FOR OracleState RESULT result.

    METHODS read FOR READ
      IMPORTING keys FOR READ OracleState RESULT result.

    METHODS lock FOR LOCK
      IMPORTING keys FOR LOCK OracleState.

    METHODS GetProcessState FOR READ
      IMPORTING keys FOR FUNCTION OracleState~GetProcessState RESULT result.

ENDCLASS.

CLASS lhc_OracleState IMPLEMENTATION.

  METHOD get_global_authorizations.
  ENDMETHOD.

  METHOD read.
  ENDMETHOD.

  METHOD lock.
  ENDMETHOD.

  METHOD GetProcessState.

    APPEND INITIAL LINE TO result ASSIGNING FIELD-SYMBOL(<fs_result>).

    <fs_result>-%param-ProcessState = abap_true.

  ENDMETHOD.

ENDCLASS.

CLASS lsc_Z_MINIMAL_ORACLE DEFINITION INHERITING FROM cl_abap_behavior_saver.
  PROTECTED SECTION.

    METHODS finalize REDEFINITION.

    METHODS check_before_save REDEFINITION.

    METHODS save REDEFINITION.

    METHODS cleanup REDEFINITION.

    METHODS cleanup_finalize REDEFINITION.

ENDCLASS.

CLASS lsc_Z_MINIMAL_ORACLE IMPLEMENTATION.

  METHOD finalize.
  ENDMETHOD.

  METHOD check_before_save.
  ENDMETHOD.

  METHOD save.
  ENDMETHOD.

  METHOD cleanup.
  ENDMETHOD.

  METHOD cleanup_finalize.
  ENDMETHOD.

ENDCLASS.
