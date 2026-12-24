namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// API de solo lectura: Venta semanal importada de la distribuidora.
/// </summary>
page 53058 "PLF API Salida DT"
{
    Caption = 'Ventas de la distribuidora';
    EntityCaption = 'Ventas de la distribuidora';
    EntitySetCaption = 'Ventas de la distribuidora';
    AboutText = 'Venta semanal importada de la distribuidora.';
    PageType = API;
    APIPublisher = 'tunel';
    APIGroup = 'planificador';
    APIVersion = 'v1.0';
    EntityName = 'salidaDistribuidora';
    EntitySetName = 'salidasDistribuidora';
    SourceTable = "PLF Salida DT";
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
                field(noProducto; Rec."No. Producto") { }
                field(lunes; Rec.Lunes) { }
                field(cantidad; Rec.Cantidad) { }
                field(modificadoEl; Rec.SystemModifiedAt) { Caption = 'Modificado el'; }
            }
        }
    }
}
