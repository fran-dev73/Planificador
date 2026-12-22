namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Projects.Resources.Resource;

/// <summary>
/// Hueco de una línea en un día para la secuenciación: capacidad, minutos ocupados y el formato y
/// el granel con que acaba el día, para saber cuánto cuesta meter otra fabricación.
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
            TableRelation = Resource;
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
        field(20; "Ultimo Formato"; Code[20])
        {
            Caption = 'Último formato';
            ToolTip = 'Especifica el formato de la última fabricación del día.';
        }
        field(21; "Ultimo Granel"; Code[20])
        {
            Caption = 'Último granel';
            ToolTip = 'Especifica el granel de la última fabricación del día. Vacío si no se sabe.';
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
