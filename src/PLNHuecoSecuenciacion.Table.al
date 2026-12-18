namespace AntonioNadal.Planificador;

using Microsoft.Inventory.Item;

/// <summary>
/// Capacidad de una línea en un día laborable para el secuenciador: minutos disponibles, minutos ya
/// ocupados y el formato y el granel que lleva.
/// </summary>
table 52005 "PLN Hueco Secuenciacion"
{
    Caption = 'Hueco secuenciación';
    TableType = Temporary;

    fields
    {
        field(1; "No. Hueco"; Integer)
        {
            Caption = 'Nº hueco';
            ToolTip = 'Especifica el orden del hueco: semana, día y línea.';
        }
        field(2; "Dia"; Date)
        {
            Caption = 'Día';
            ToolTip = 'Especifica el día del hueco.';
        }
        field(3; "Linea"; Code[20])
        {
            Caption = 'Línea';
            ToolTip = 'Especifica la línea del hueco.';
        }
        field(4; "Lunes Semana"; Date)
        {
            Caption = 'Lunes de la semana';
            ToolTip = 'Especifica el lunes de la semana del hueco.';
        }
        field(5; "Capacidad Min."; Integer)
        {
            Caption = 'Capacidad (min)';
            ToolTip = 'Especifica los minutos útiles del día en la línea.';
        }
        field(6; "Ocupado Min."; Decimal)
        {
            Caption = 'Ocupado (min)';
            ToolTip = 'Especifica los minutos ya ocupados, contando cambios y limpiezas.';
        }
        field(7; "Formato Bloque"; Code[20])
        {
            Caption = 'Formato del bloque';
            ToolTip = 'Especifica el formato de la primera fabricación del día en la línea.';
        }
        field(8; "Granel Bloque"; Code[20])
        {
            Caption = 'Granel del bloque';
            ToolTip = 'Especifica el granel de la primera fabricación del día en la línea.';
            TableRelation = Item;
        }
        field(9; "No. Fabricaciones"; Integer)
        {
            Caption = 'Nº fabricaciones';
            ToolTip = 'Especifica cuántas fabricaciones de la propuesta hay en el hueco.';
        }
    }

    keys
    {
        key(PK; "No. Hueco")
        {
            Clustered = true;
        }
        key(DayLine; "Dia", "Linea")
        {
        }
    }
}
