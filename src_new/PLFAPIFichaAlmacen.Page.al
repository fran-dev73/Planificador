namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Location;

/// <summary>
/// API de solo lectura: Reaprovisionamiento por almacén.
/// </summary>
page 53060 "PLF API Ficha Almacen"
{
    Caption = 'Fichas de almacén';
    EntityCaption = 'Fichas de almacén';
    EntitySetCaption = 'Fichas de almacén';
    AboutText = 'Reaprovisionamiento por almacén.';
    PageType = API;
    APIPublisher = 'tunel';
    APIGroup = 'planificador';
    APIVersion = 'v1.0';
    EntityName = 'fichaAlmacen';
    EntitySetName = 'fichasAlmacen';
    SourceTable = "Stockkeeping Unit";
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
                field(locationCode; Rec."Location Code") { }
                field(variantCode; Rec."Variant Code") { }
                field(reorderingPolicy; Rec."Reordering Policy") { }
                field(reorderPoint; Rec."Reorder Point") { }
                field(reorderQuantity; Rec."Reorder Quantity") { }
                field(maximumInventory; Rec."Maximum Inventory") { }
                field(safetyStockQuantity; Rec."Safety Stock Quantity") { }
                field(minimumOrderQuantity; Rec."Minimum Order Quantity") { }
                field(orderMultiple; Rec."Order Multiple") { }
                field(leadTimeCalculation; Rec."Lead Time Calculation") { }
                field(modificadoEl; Rec.SystemModifiedAt) { Caption = 'Modificado el'; }
            }
        }
    }
}
