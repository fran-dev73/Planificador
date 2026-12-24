namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Item;

/// <summary>
/// API de solo lectura: Unidades de medida de cada producto y su equivalencia.
/// </summary>
page 53061 "PLF API Unidad Producto"
{
    Caption = 'Unidades de medida de producto';
    EntityCaption = 'Unidades de medida de producto';
    EntitySetCaption = 'Unidades de medida de producto';
    AboutText = 'Unidades de medida de cada producto y su equivalencia.';
    PageType = API;
    APIPublisher = 'tunel';
    APIGroup = 'planificador';
    APIVersion = 'v1.0';
    EntityName = 'unidadProducto';
    EntitySetName = 'unidadesProducto';
    SourceTable = "Item Unit of Measure";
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
                field(itemNo; Rec."Item No.") { }
                field(code; Rec.Code) { }
                field(qtyPerUnitOfMeasure; Rec."Qty. per Unit of Measure") { }
                field(modificadoEl; Rec.SystemModifiedAt) { Caption = 'Modificado el'; }
            }
        }
    }
}
