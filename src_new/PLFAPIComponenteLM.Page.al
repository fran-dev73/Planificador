namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.BOM;

/// <summary>
/// API de solo lectura: Listas de materiales de ensamblado.
/// </summary>
page 53064 "PLF API Componente LM"
{
    Caption = 'Componentes de L.M.';
    EntityCaption = 'Componentes de L.M.';
    EntitySetCaption = 'Componentes de L.M.';
    AboutText = 'Listas de materiales de ensamblado.';
    PageType = API;
    APIPublisher = 'tunel';
    APIGroup = 'planificador';
    APIVersion = 'v1.0';
    EntityName = 'componenteListaMateriales';
    EntitySetName = 'componentesListaMateriales';
    SourceTable = "BOM Component";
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
                field(parentItemNo; Rec."Parent Item No.") { }
                field(lineNo; Rec."Line No.") { }
                field(type; Rec.Type) { }
                field(no; Rec."No.") { }
                field(description; Rec.Description) { }
                field(unitOfMeasureCode; Rec."Unit of Measure Code") { }
                field(quantityPer; Rec."Quantity per") { }
                field(modificadoEl; Rec.SystemModifiedAt) { Caption = 'Modificado el'; }
            }
        }
    }
}
