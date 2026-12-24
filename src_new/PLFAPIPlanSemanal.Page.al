namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// API de solo lectura: Plan por producto y semana, con la regla que decidió la propuesta.
/// </summary>
page 53056 "PLF API Plan Semanal"
{
    Caption = 'Plan de fabricación';
    EntityCaption = 'Plan de fabricación';
    EntitySetCaption = 'Plan de fabricación';
    AboutText = 'Plan por producto y semana, con la regla que decidió la propuesta.';
    PageType = API;
    APIPublisher = 'tunel';
    APIGroup = 'planificador';
    APIVersion = 'v1.0';
    EntityName = 'planSemanal';
    EntitySetName = 'planesSemanales';
    SourceTable = "PLF Plan Semanal";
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
                field(temporada; Rec.Temporada) { }
                field(politica; Rec.Politica) { }
                field(prevision; Rec.Prevision) { }
                field(existenciasInicio; Rec."Existencias Inicio") { }
                field(imputada; Rec.Imputada) { }
                field(imputadaPosterior; Rec."Imputada Posterior") { }
                field(propuesta; Rec.Propuesta) { }
                field(efectiva; Rec.Efectiva) { }
                field(existenciasFinal; Rec."Existencias Final") { }
                field(propuestaCancelada; Rec."Propuesta Cancelada") { }
                field(detallePropuesta; Rec."Detalle Propuesta") { }
                field(modificadoEl; Rec.SystemModifiedAt) { Caption = 'Modificado el'; }
            }
        }
    }
}
