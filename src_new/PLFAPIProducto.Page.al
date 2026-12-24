namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Item;

/// <summary>
/// API de solo lectura: Productos con clase, formato, stock y reaprovisionamiento.
/// </summary>
page 53059 "PLF API Producto"
{
    Caption = 'Productos';
    EntityCaption = 'Productos';
    EntitySetCaption = 'Productos';
    AboutText = 'Productos con clase, formato, stock y reaprovisionamiento.';
    PageType = API;
    APIPublisher = 'tunel';
    APIGroup = 'planificador';
    APIVersion = 'v1.0';
    EntityName = 'producto';
    EntitySetName = 'productos';
    SourceTable = Item;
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
                field(description; Rec.Description) { }
                field(baseUnitOfMeasure; Rec."Base Unit of Measure") { }
                field(blocked; Rec.Blocked) { }
                field(claseDeArticulo; Rec."Clase de articulo") { }
                field(tipoFamilia; Rec."Tipo Familia") { }
                field(replenishmentSystem; Rec."Replenishment System") { }
                field(vendorNo; Rec."Vendor No.") { }
                field(assemblyBom; Rec."Assembly BOM") { }
                field(inventory; Rec.Inventory) { }
                field(plfStockDt; Rec."PLF Stock DT") { }
                field(plfFechaStockDt; Rec."PLF Fecha Stock DT") { }
                field(plfCodFormato; Rec."PLF Cod. Formato") { }
                field(plfAccionBajoPedido; Rec."PLF Accion Bajo Pedido") { }
                field(plfExcluirPlan; Rec."PLF Excluir Plan") { }
                field(purchasingBlocked; Rec."Purchasing Blocked") { }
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
