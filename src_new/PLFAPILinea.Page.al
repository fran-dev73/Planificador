namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// API de solo lectura: Líneas de embotellado.
/// </summary>
page 53052 "PLF API Linea"
{
    Caption = 'Líneas de embotellado';
    EntityCaption = 'Líneas de embotellado';
    EntitySetCaption = 'Líneas de embotellado';
    AboutText = 'Líneas de embotellado.';
    PageType = API;
    APIPublisher = 'tunel';
    APIGroup = 'planificador';
    APIVersion = 'v1.0';
    EntityName = 'linea';
    EntitySetName = 'lineas';
    SourceTable = "PLF Linea";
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
                field(codigo; Rec.Codigo) { }
                field(descripcion; Rec.Descripcion) { }
                field(bloqueada; Rec.Bloqueada) { }
                field(modificadoEl; Rec.SystemModifiedAt) { Caption = 'Modificado el'; }
            }
        }
    }
}
