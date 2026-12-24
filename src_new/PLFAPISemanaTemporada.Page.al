namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// API de solo lectura: Temporada alta o baja de cada semana del año.
/// </summary>
page 53053 "PLF API Semana Temporada"
{
    Caption = 'Semanas de temporada';
    EntityCaption = 'Semanas de temporada';
    EntitySetCaption = 'Semanas de temporada';
    AboutText = 'Temporada alta o baja de cada semana del año.';
    PageType = API;
    APIPublisher = 'tunel';
    APIGroup = 'planificador';
    APIVersion = 'v1.0';
    EntityName = 'semanaTemporada';
    EntitySetName = 'semanasTemporada';
    SourceTable = "PLF Semana Temporada";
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
                field(semana; Rec.Semana) { }
                field(temporada; Rec.Temporada) { }
                field(modificadoEl; Rec.SystemModifiedAt) { Caption = 'Modificado el'; }
            }
        }
    }
}
