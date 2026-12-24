namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// API de solo lectura: Formatos con línea, velocidad, semanas de stock y límites.
/// </summary>
page 53051 "PLF API Formato"
{
    Caption = 'Formatos';
    EntityCaption = 'Formatos';
    EntitySetCaption = 'Formatos';
    AboutText = 'Formatos con línea, velocidad, semanas de stock y límites.';
    PageType = API;
    APIPublisher = 'tunel';
    APIGroup = 'planificador';
    APIVersion = 'v1.0';
    EntityName = 'formato';
    EntitySetName = 'formatos';
    SourceTable = "PLF Formato";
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
                field(linea; Rec.Linea) { }
                field(botellasHora; Rec."Botellas Hora") { }
                field(semSeguridadAlta; Rec."Sem. Seguridad Alta") { }
                field(semSeguridadBaja; Rec."Sem. Seguridad Baja") { }
                field(semCoberturaAlta; Rec."Sem. Cobertura Alta") { }
                field(semCoberturaBaja; Rec."Sem. Cobertura Baja") { }
                field(fabricacionesAnuales; Rec."Fabricaciones Anuales") { }
                field(limiteBajoPedido; Rec."Limite Bajo Pedido") { }
                field(modificadoEl; Rec.SystemModifiedAt) { Caption = 'Modificado el'; }
            }
        }
    }
}
