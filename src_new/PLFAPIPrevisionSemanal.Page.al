namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// API de solo lectura: Previsión por producto y semana.
/// </summary>
page 53055 "PLF API Prevision Semanal"
{
    Caption = 'Previsiones semanales';
    EntityCaption = 'Previsiones semanales';
    EntitySetCaption = 'Previsiones semanales';
    AboutText = 'Previsión por producto y semana.';
    PageType = API;
    APIPublisher = 'tunel';
    APIGroup = 'planificador';
    APIVersion = 'v1.0';
    EntityName = 'previsionSemanal';
    EntitySetName = 'previsionesSemanales';
    SourceTable = "PLF Prevision Semanal";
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
                field(basePropia; Rec."Base Propia") { }
                field(baseDt; Rec."Base DT") { }
                field(previsionPropia; Rec."Prevision Propia") { }
                field(previsionDt; Rec."Prevision DT") { }
                field(prevision; Rec.Prevision) { }
                field(tieneAjuste; Rec."Tiene Ajuste") { }
                field(modificadoEl; Rec.SystemModifiedAt) { Caption = 'Modificado el'; }
            }
        }
    }
}
