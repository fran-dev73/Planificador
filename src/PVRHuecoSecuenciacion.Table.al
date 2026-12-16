namespace ProyectoVictor.MPS;

using Microsoft.Inventory.Item;
using Microsoft.Projects.Resources.Resource;

/// <summary>
/// Hueco de capacidad del secuenciador: una línea en un día laborable, con los
/// minutos útiles, lo ya ocupado y el formato y el granel del bloque.
/// </summary>
table 52005 "PVR Hueco Secuenciacion"
{
    Caption = 'Hueco secuenciación';
    TableType = Temporary;

    fields
    {
        field(1; "Slot No."; Integer)
        {
            Caption = 'Nº hueco';
            ToolTip = 'Especifica el orden del hueco: semana, día y línea.';
        }
        field(2; "Slot Date"; Date)
        {
            Caption = 'Día';
            ToolTip = 'Especifica el día del hueco.';
        }
        field(3; "Line No."; Code[20])
        {
            Caption = 'Línea';
            ToolTip = 'Especifica la línea del hueco.';
            TableRelation = Resource;
        }
        field(4; "Week Start Date"; Date)
        {
            Caption = 'Lunes de la semana';
            ToolTip = 'Especifica el lunes de la semana del hueco.';
        }
        field(5; "Capacity Min."; Integer)
        {
            Caption = 'Capacidad (min)';
            ToolTip = 'Especifica los minutos útiles del día en la línea.';
        }
        field(6; "Used Min."; Decimal)
        {
            Caption = 'Ocupado (min)';
            ToolTip = 'Especifica los minutos ya ocupados, contando cambios y limpiezas.';
        }
        field(7; "Format Code"; Code[20])
        {
            Caption = 'Formato del bloque';
            ToolTip = 'Especifica el formato de la primera fabricación del día en la línea.';
        }
        field(8; "Bulk Item No."; Code[20])
        {
            Caption = 'Granel del bloque';
            ToolTip = 'Especifica el granel de la primera fabricación del día en la línea.';
            TableRelation = Item;
        }
        field(9; "Item Count"; Integer)
        {
            Caption = 'Nº fabricaciones';
            ToolTip = 'Especifica cuántas fabricaciones de la propuesta hay en el hueco.';
        }
    }

    keys
    {
        key(PK; "Slot No.")
        {
            Clustered = true;
        }
        key(DayLine; "Slot Date", "Line No.")
        {
        }
    }
}
