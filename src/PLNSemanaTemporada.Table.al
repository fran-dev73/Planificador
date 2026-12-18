namespace ProyectoVictor.MPS;

table 52002 "PVR Semana Temporada"
{
    Caption = 'Temporada por semana';
    DataClassification = CustomerContent;
    LookupPageId = "PVR Semanas Temporada";
    DrillDownPageId = "PVR Semanas Temporada";

    fields
    {
        field(1; "Week No."; Integer)
        {
            Caption = 'Semana';
            ToolTip = 'Especifica el número de semana ISO. El calendario vale para todos los años.';
            MinValue = 1;
            MaxValue = 53;
        }
        field(2; Season; Enum "PVR Temporada")
        {
            Caption = 'Temporada';
            ToolTip = 'Especifica si la semana es de temporada alta o baja. Las semanas que no están en la lista son de temporada baja.';
        }
    }

    keys
    {
        key(PK; "Week No.")
        {
            Clustered = true;
        }
    }
}
