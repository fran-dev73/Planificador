namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Hueco de una línea en un día para la secuenciación: capacidad, minutos ocupados y el formato y
/// el granel del bloque (los de la primera fabricación), para saber cuánto cuesta meter otra.
/// </summary>
table 53007 "PLF Hueco Linea"
{
    Caption = 'Hueco de línea';
    DataClassification = CustomerContent;
    TableType = Temporary;

    fields
    {
        field(1; Linea; Code[20])
        {
            Caption = 'Línea';
            ToolTip = 'Especifica la línea de embotellado.';
            TableRelation = "PLF Linea";
        }
        field(2; Dia; Date)
        {
            Caption = 'Día';
            ToolTip = 'Especifica el día.';
        }
        field(10; Lunes; Date)
        {
            Caption = 'Semana del';
            ToolTip = 'Especifica el lunes de la semana del día.';
        }
        field(11; "Capacidad Min"; Integer)
        {
            Caption = 'Capacidad (min)';
            ToolTip = 'Especifica los minutos que se pueden fabricar en la línea ese día.';
        }
        field(12; "Ocupado Min"; Integer)
        {
            Caption = 'Ocupado (min)';
            ToolTip = 'Especifica los minutos ya ocupados, con los cambios de formato y las limpiezas.';
        }
        field(20; "Formato Bloque"; Code[20])
        {
            Caption = 'Formato del bloque';
            ToolTip = 'Especifica el formato del bloque del día: el de la primera fabricación con formato. Las que tienen otro formato pagan el cambio.';
        }
        field(21; "Granel Bloque"; Code[20])
        {
            Caption = 'Granel del bloque';
            ToolTip = 'Especifica el granel de la fabricación que fijó el formato del bloque. Vacío si no se sabe.';
        }
        field(22; "Num. Fabricaciones"; Integer)
        {
            Caption = 'Fabricaciones';
            ToolTip = 'Especifica cuántas fabricaciones hay en la línea ese día.';
        }
    }

    keys
    {
        key(PK; Linea, Dia)
        {
            Clustered = true;
        }
        key(Dia; Dia, Linea) { }
    }
}
