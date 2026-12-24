namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Assembly.Document;

/// <summary>
/// API de solo lectura: Pedidos de ensamblado abiertos.
/// </summary>
page 53062 "PLF API Ped Ensamblado"
{
    Caption = 'Pedidos de ensamblado';
    EntityCaption = 'Pedidos de ensamblado';
    EntitySetCaption = 'Pedidos de ensamblado';
    AboutText = 'Pedidos de ensamblado abiertos.';
    PageType = API;
    APIPublisher = 'tunel';
    APIGroup = 'planificador';
    APIVersion = 'v1.0';
    EntityName = 'pedidoEnsamblado';
    EntitySetName = 'pedidosEnsamblado';
    SourceTable = "Assembly Header";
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
                field(no; Rec."No.") { }
                field(itemNo; Rec."Item No.") { }
                field(description; Rec.Description) { }
                field(locationCode; Rec."Location Code") { }
                field(startingDate; Rec."Starting Date") { }
                field(dueDate; Rec."Due Date") { }
                field(quantityBase; Rec."Quantity (Base)") { }
                field(remainingQuantityBase; Rec."Remaining Quantity (Base)") { }
                field(status; Rec.Status) { }
                field(lineaFabricacion; Rec."Linea Fabricacion") { }
                field(tipoDocumento; Rec."Tipo documento") { }
                field(plfOrdenDia; Rec."PLF Orden Dia") { }
                field(plfOrigen; Rec."PLF Origen") { }
                field(plfSemanaPlan; Rec."PLF Semana Plan") { }
                field(plfSinDia; Rec."PLF Sin Dia") { }
                field(modificadoEl; Rec.SystemModifiedAt) { Caption = 'Modificado el'; }
            }
        }
    }
}
