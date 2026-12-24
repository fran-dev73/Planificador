namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Purchases.Document;

/// <summary>
/// API de solo lectura: Líneas de producto de pedidos de compra.
/// </summary>
page 53065 "PLF API Lin Compra"
{
    Caption = 'Líneas de pedidos de compra';
    EntityCaption = 'Líneas de pedidos de compra';
    EntitySetCaption = 'Líneas de pedidos de compra';
    AboutText = 'Líneas de producto de pedidos de compra.';
    PageType = API;
    APIPublisher = 'tunel';
    APIGroup = 'planificador';
    APIVersion = 'v1.0';
    EntityName = 'lineaCompra';
    EntitySetName = 'lineasCompra';
    SourceTable = "Purchase Line";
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
                field(buyFromVendorNo; Rec."Buy-from Vendor No.") { }
                field(expectedReceiptDate; Rec."Expected Receipt Date") { }
                field(quantityBase; Rec."Quantity (Base)") { }
                field(outstandingQtyBase; Rec."Outstanding Qty. (Base)") { }
                field(modificadoEl; Rec.SystemModifiedAt) { Caption = 'Modificado el'; }
            }
        }
    }
}
