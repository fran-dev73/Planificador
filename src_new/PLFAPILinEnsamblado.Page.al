namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Assembly.Document;

/// <summary>
/// API de solo lectura: Consumos de los pedidos de ensamblado abiertos.
/// </summary>
page 53063 "PLF API Lin Ensamblado"
{
    Caption = 'Líneas de pedidos de ensamblado';
    EntityCaption = 'Líneas de pedidos de ensamblado';
    EntitySetCaption = 'Líneas de pedidos de ensamblado';
    AboutText = 'Consumos de los pedidos de ensamblado abiertos.';
    PageType = API;
    APIPublisher = 'tunel';
    APIGroup = 'planificador';
    APIVersion = 'v1.0';
    EntityName = 'lineaEnsamblado';
    EntitySetName = 'lineasEnsamblado';
    SourceTable = "Assembly Line";
    SourceTableView = where("Document Type" = const(Order));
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
                field(type; Rec.Type) { }
                field(no; Rec."No.") { }
                field(description; Rec.Description) { }
                field(locationCode; Rec."Location Code") { }
                field(dueDate; Rec."Due Date") { }
                field(quantityPer; Rec."Quantity per") { }
                field(quantityBase; Rec."Quantity (Base)") { }
                field(remainingQuantityBase; Rec."Remaining Quantity (Base)") { }
                field(modificadoEl; Rec.SystemModifiedAt) { Caption = 'Modificado el'; }
            }
        }
    }
}
