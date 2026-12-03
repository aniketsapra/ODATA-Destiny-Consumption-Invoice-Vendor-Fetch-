*&---------------------------------------------------------------------*
*& Report ZINVOICMART_VENDOR_FETCH
*&---------------------------------------------------------------------*
*&
*&---------------------------------------------------------------------*
REPORT zinvoicmart_vendor_fetch.

CLASS lcl_fetch_vendor DEFINITION.

  PUBLIC SECTION.
    METHODS : get_http_data,
      deserialize_data,
      save_data,
      set_field_catalog,
      display_alv.

  PRIVATE SECTION.
    DATA: lo_http_client TYPE REF TO if_http_client,
          lv_url         TYPE string,
          lv_json        TYPE string,
          lv_response    TYPE string,
          return_code    TYPE i,
          error_descr    TYPE string.

    DATA: gt_data    TYPE zinvmartvendordt,
          gs_data    TYPE zinvmartvendordt,
          ls_rfcdest TYPE char20.

    DATA: lt_alv TYPE STANDARD TABLE OF zinvmartvendordt,
          lo_alv TYPE REF TO cl_salv_table.

    TYPES: BEGIN OF ty_vendor,
             buyerentityid  TYPE string,
             sellerentityid TYPE string,
             buyerbuid      TYPE string,
             sellerbuid     TYPE string,
             vendorerpid    TYPE string,
             category       TYPE string,
             status         TYPE string,
             buyergst       TYPE string,
             sellergst      TYPE string,
           END OF ty_vendor.

    TYPES: tt_vendor TYPE STANDARD TABLE OF ty_vendor
                     WITH DEFAULT KEY.

    TYPES: BEGIN OF ty_buyer_bu,
             buyerbuid         TYPE string,
             vendordetailslist TYPE tt_vendor,
           END OF ty_buyer_bu.

    TYPES: BEGIN OF ty_response,
             buyerentityid TYPE string,
             buyerbu       TYPE STANDARD TABLE OF ty_buyer_bu
                           WITH DEFAULT KEY,
           END OF ty_response.

    DATA: ls_response TYPE ty_response.

    DATA: lt_out TYPE tt_vendor,
          ls_out TYPE ty_vendor.

ENDCLASS.

CLASS lcl_fetch_vendor IMPLEMENTATION.

  METHOD get_http_data.
    IF sy-sysid = 'S4Q'.
      ls_rfcdest = 'ZINV_VENDOR'.
    ELSEIF sy-sysid = 'S4P'.
      ls_rfcdest = 'ZINV_VENDOR'.
    ENDIF.

    " Create HTTP client using SM59 destination
    CALL METHOD cl_http_client=>create_by_destination
      EXPORTING
        destination = ls_rfcdest  " SM59 name
      IMPORTING
        client      = lo_http_client
      EXCEPTIONS
        OTHERS      = 1.

    IF sy-subrc <> 0.
      WRITE: 'Error creating HTTP client'.
      RETURN.
    ENDIF.

    lo_http_client->request->set_method( 'POST' ).

    " JSON payload
    lv_json = '{ "buyerBuId": "1000003667001", "status":"","vendorErpId":"" }'.
*lv_json = '{ "buyerBuId": "1000003667001" }'.

    " Set body
    lo_http_client->request->set_cdata( lv_json ).

    " Send request
    lo_http_client->send( ).

    " Receive response
    lo_http_client->receive( ).

    lo_http_client->response->get_status( IMPORTING code   = return_code ).
    lo_http_client->response->get_status( IMPORTING reason = error_descr ).

    " Get response
    lv_response = lo_http_client->response->get_cdata( ).
    lo_http_client->close( ).

  ENDMETHOD.

  METHOD deserialize_data.

    IF return_code = 200.
      CLEAR: ls_response, lt_out.

      /ui2/cl_json=>deserialize(
        EXPORTING
          json        = lv_response
          pretty_name = /ui2/cl_json=>pretty_mode-camel_case
        CHANGING
          data        = ls_response
      ).

      "Extract vendorDetailsList
      LOOP AT ls_response-buyerbu INTO DATA(ls_buyer_bu).
        LOOP AT ls_buyer_bu-vendordetailslist INTO ls_out.
          APPEND ls_out TO lt_out.
        ENDLOOP.
      ENDLOOP.
    ELSE.
      WRITE: / 'API Error:', error_descr.
      RETURN.
    ENDIF.

  ENDMETHOD.

  METHOD save_data.
    LOOP AT lt_out INTO ls_out.
      CLEAR gs_data.
      gs_data-buyerentityid  = ls_out-buyerentityid.
      gs_data-sellerentityid = ls_out-sellerentityid.
      gs_data-buyerbuid      = ls_out-buyerbuid.
      gs_data-sellerbuid     = ls_out-sellerbuid.
      gs_data-vendorerpid    = ls_out-vendorerpid.
      CALL FUNCTION 'CONVERSION_EXIT_ALPHA_INPUT'
        EXPORTING
          input  = gs_data-vendorerpid
        IMPORTING
          output = gs_data-vendorerpid.
      gs_data-category       = ls_out-category.
      gs_data-status         = ls_out-status.
      gs_data-sellergst      = ls_out-sellergst.
      gs_data-buyergst       = ls_out-buyergst.

      gs_data-created_on     = sy-datum.
      gs_data-created_at     = sy-uzeit.
      gs_data-created_by     = sy-uname.
      MODIFY zinvmartvendordt FROM gs_data.
      IF sy-subrc = 0.
        APPEND gs_data TO lt_alv.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD set_field_catalog.

    DATA: lo_columns TYPE REF TO cl_salv_columns_table,
          lo_column  TYPE REF TO cl_salv_column_table.

    lo_columns = lo_alv->get_columns( ).

    lo_columns->set_optimize( abap_true ).

    TRY.

        lo_column ?= lo_columns->get_column( 'BUYERENTITYID' ).
        lo_column->set_short_text( 'Buyer Ent' ).
        lo_column->set_medium_text( 'Buyer Entity ID' ).


        lo_column ?= lo_columns->get_column( 'SELLERENTITYID' ).
        lo_column->set_short_text( 'Seller Ent' ).
        lo_column->set_medium_text( 'Seller Entity ID' ).


        lo_column ?= lo_columns->get_column( 'BUYERBUID' ).
        lo_column->set_short_text( 'Buyer BU' ).
        lo_column->set_medium_text( 'Buyer Business Unit' ).

        lo_column ?= lo_columns->get_column( 'SELLERBUID' ).
        lo_column->set_short_text( 'Seller BU' ).
        lo_column->set_medium_text( 'Seller Business Unit' ).

        lo_column ?= lo_columns->get_column( 'VENDORERPID' ).
        lo_column->set_short_text( 'Vendor ERP' ).
        lo_column->set_medium_text( 'Vendor ERP ID' ).

        lo_column ?= lo_columns->get_column( 'CATEGORY' ).
        lo_column->set_short_text( 'Category' ).
        lo_column->set_medium_text( 'Vendor Category' ).

        lo_column ?= lo_columns->get_column( 'STATUS' ).
        lo_column->set_short_text( 'Status' ).
        lo_column->set_medium_text( 'Vendor Status' ).

        lo_column ?= lo_columns->get_column( 'BUYERGST' ).
        lo_column->set_short_text( 'Buyer GST' ).
        lo_column->set_medium_text( 'Buyer GST Number' ).

        lo_column ?= lo_columns->get_column( 'SELLERGST' ).
        lo_column->set_short_text( 'Seller GST' ).
        lo_column->set_medium_text( 'Seller GST Number' ).

        lo_column ?= lo_columns->get_column( 'CREATED_ON' ).
        lo_column->set_short_text( 'Created On' ).
        lo_column->set_medium_text( 'Created Date' ).

        lo_column ?= lo_columns->get_column( 'CREATED_AT' ).
        lo_column->set_short_text( 'Created At' ).
        lo_column->set_medium_text( 'Created Time' ).

        lo_column ?= lo_columns->get_column( 'CREATED_BY' ).
        lo_column->set_short_text( 'Created By' ).
        lo_column->set_medium_text( 'Created User' ).

      CATCH cx_salv_not_found.
        WRITE: / 'ALV column not found'.

    ENDTRY.

  ENDMETHOD.

  METHOD display_alv.
    IF lt_alv IS NOT INITIAL.

      TRY.
          cl_salv_table=>factory(
            IMPORTING
              r_salv_table = lo_alv
            CHANGING
              t_table      = lt_alv
          ).
          lo_alv->get_functions( )->set_all( abap_true ).
          set_field_catalog( ).
*          lo_alv->get_columns( )->set_optimize( abap_true ).
          lo_alv->display( ).

        CATCH cx_salv_msg.
          WRITE: / 'Error displaying ALV'.
      ENDTRY.
    ELSE.
      WRITE: / 'No vendor records saved during API execution'.
    ENDIF.

  ENDMETHOD.

ENDCLASS.

START-OF-SELECTION.
  DATA: lo_vendor TYPE REF TO lcl_fetch_vendor.

  CREATE OBJECT lo_vendor.
  lo_vendor->get_http_data( ).
  lo_vendor->deserialize_data( ).
  lo_vendor->save_data( ).
  lo_vendor->display_alv( ).
