namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Sales.Document;

/// <summary>
/// API de solo lectura: Líneas de producto de pedidos de venta.
/// </summary>
page 53066 "PLF API Lin Venta"
{
    Caption = 'Líneas de pedidos de venta';
    EntityCaption = 'Líneas de pedidos de venta';
    EntitySetCaption = 'Líneas de pedidos de venta';
    AboutText = 'Líneas de producto de pedidos de venta.';
    PageType = API;
    APIPublisher = 'tunel';
    APIGroup = 'planificador';
    APIVersion = 'v1.0';
    EntityName = 'lineaVenta';
    EntitySetName = 'lineasVenta';
    SourceTable = "Sales Line";
    SourceTableView = where("Document Type" = const(Order), Type = const(Item));
    ODataKeyFields = SystemId;
    DataAccessIntent = ReadOnly;
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Registros)
            {
                field(id; Rec.SystemId) { Caption = 'Id'; }
                field(documentNo; Rec."Document No.") { }
                field(lineNo; Rec."Line No.") { }
                field(no; Rec."No.") { }
                field(description; Rec.Description) { }
                field(locationCode; Rec."Location Code") { }
                field(sellToCustomerNo; Rec."Sell-to Customer No.") { }
                field(shipmentDate; Rec."Shipment Date") { }
                field(quantityBase; Rec."Quantity (Base)") { }
                field(outstandingQtyBase; Rec."Outstanding Qty. (Base)") { }
                field(modificadoEl; Rec.SystemModifiedAt) { Caption = 'Modificado el'; }
            }
        }
    }
}
