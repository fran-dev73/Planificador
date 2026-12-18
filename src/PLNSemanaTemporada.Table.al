namespace AntonioNadal.Planificador;

/// <summary>
/// Semanas del año que son de temporada alta (las demás son baja). El MPS usa la temporada para
/// elegir las semanas de seguridad y cobertura del formato.
/// </summary>
table 52002 "PLN Semana Temporada"
{
    Caption = 'Temporada por semana';
    DataClassification = CustomerContent;
    LookupPageId = "PLN Semanas Temporada";
    DrillDownPageId = "PLN Semanas Temporada";

    fields
    {
        field(1; "Semana"; Integer)
        {
            Caption = 'Semana';
            ToolTip = 'Especifica el número de semana ISO. El calendario vale para todos los años.';
            MinValue = 1;
            MaxValue = 53;
        }
        field(2; "Temporada"; Enum "PLN Temporada")
        {
            Caption = 'Temporada';
            ToolTip = 'Especifica si la semana es de temporada alta o baja. Las semanas que no están en la lista son de temporada baja.';
        }
    }

    keys
    {
        key(PK; "Semana")
        {
            Clustered = true;
        }
    }
}
