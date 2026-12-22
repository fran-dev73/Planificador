namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Temporada de cada semana del año (1–53). Una semana sin registro es de temporada baja.
/// </summary>
table 53002 "PLF Semana Temporada"
{
    Caption = 'Semana de temporada';
    DataClassification = CustomerContent;
    LookupPageId = "PLF Semanas Temporada";
    DrillDownPageId = "PLF Semanas Temporada";

    fields
    {
        field(1; Semana; Integer)
        {
            Caption = 'Semana';
            ToolTip = 'Especifica la semana del año, de lunes a domingo (1 a 53).';
            MinValue = 1;
            MaxValue = 53;
        }
        field(2; Temporada; Enum "PLF Temporada")
        {
            Caption = 'Temporada';
            ToolTip = 'Especifica si la semana es de temporada alta o baja. Da las semanas de seguridad y de cobertura del plan.';
        }
    }

    keys
    {
        key(PK; Semana)
        {
            Clustered = true;
        }
    }
}
