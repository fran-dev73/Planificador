namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// API de solo lectura: Correcciones manuales de la previsión.
/// </summary>
page 53054 "PLF API Ajuste Prevision"
{
    Caption = 'Ajustes de previsión';
    EntityCaption = 'Ajustes de previsión';
    EntitySetCaption = 'Ajustes de previsión';
    AboutText = 'Correcciones manuales de la previsión.';
    PageType = API;
    APIPublisher = 'tunel';
    APIGroup = 'planificador';
    APIVersion = 'v1.0';
    EntityName = 'ajustePrevision';
    EntitySetName = 'ajustesPrevision';
    SourceTable = "PLF Ajuste Prevision";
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
                field(noMov; Rec."No. Mov.") { }
                field(eje; Rec.Eje) { }
                field(codigo; Rec.Codigo) { }
                field(desdeFecha; Rec."Desde Fecha") { }
                field(hastaFecha; Rec."Hasta Fecha") { }
                field(aplicaPropia; Rec."Aplica Propia") { }
                field(aplicaDt; Rec."Aplica DT") { }
                field(factor; Rec.Factor) { }
                field(cantidadAnual; Rec."Cantidad Anual") { }
                field(motivo; Rec.Motivo) { }
                field(modificadoEl; Rec.SystemModifiedAt) { Caption = 'Modificado el'; }
            }
        }
    }
}
