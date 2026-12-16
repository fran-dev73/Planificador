namespace ProyectoVictor.MPS;

using Microsoft.Inventory.Item;
using Microsoft.Projects.Resources.Resource;

/// <summary>
/// Propuesta de secuenciación de un usuario: una línea por producto, colocada en
/// línea y día o con el motivo por el que no cabe. En temporal es también el
/// grupo con el que trabaja el motor.
/// </summary>
table 52004 "PVR Linea Secuenciacion"
{
    Caption = 'Línea propuesta secuenciación';
    DataClassification = CustomerContent;
    LookupPageId = "PVR Propuesta Secuenciacion";
    DrillDownPageId = "PVR Propuesta Secuenciacion";

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Nº mov.';
            ToolTip = 'Especifica el número de la línea.';
            AutoIncrement = true;
        }
        field(2; "User ID"; Code[50])
        {
            Caption = 'Id. usuario';
            ToolTip = 'Especifica el usuario que generó la propuesta.';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(3; Status; Enum "PVR Estado Lin. Secuenciacion")
        {
            Caption = 'Estado';
            ToolTip = 'Especifica si la fabricación está colocada o por qué no cabe.';
        }
        field(10; "Item No."; Code[20])
        {
            Caption = 'Nº producto';
            ToolTip = 'Especifica el producto que se fabrica.';
            TableRelation = Item;
        }
        field(11; "Format Code"; Code[20])
        {
            Caption = 'Cód. formato';
            ToolTip = 'Especifica el formato del producto.';
            TableRelation = "PVR Formato";
        }
        field(12; "Bulk Item No."; Code[20])
        {
            Caption = 'Granel';
            ToolTip = 'Especifica el granel que se embotella.';
            TableRelation = Item;
        }
        field(13; Quantity; Decimal)
        {
            Caption = 'Cantidad';
            ToolTip = 'Especifica la cantidad a fabricar en unidades base: la suma de las propuestas pendientes del producto en la ventana.';
            DecimalPlaces = 0 : 2;
        }
        field(14; "Origin Week Start Date"; Date)
        {
            Caption = 'Semana propuesta';
            ToolTip = 'Especifica el lunes de la primera semana en que la propuesta necesitaba la fabricación.';
        }
        field(15; "Proposal Count"; Integer)
        {
            Caption = 'Nº propuestas';
            ToolTip = 'Especifica cuántas propuestas semanales se juntan en esta fabricación.';
        }
        field(16; "Sales Shortage"; Boolean)
        {
            Caption = 'Falta de pedido';
            ToolTip = 'Especifica si el producto tiene pedidos de venta con fecha que el stock no cubre.';
        }
        field(17; "Week Deficit"; Boolean)
        {
            Caption = 'Déficit de semana';
            ToolTip = 'Especifica si alguna de las semanas tiene stock proyectado negativo.';
        }
        field(18; Score; Decimal)
        {
            Caption = 'Prioridad';
            ToolTip = 'Especifica la prioridad con la que el motor colocó la fabricación. Se colocan primero las de mayor prioridad.';
            DecimalPlaces = 0 : 2;
        }
        field(19; "Sort Score"; Decimal)
        {
            Caption = 'Orden de prioridad';
            ToolTip = 'Especifica la prioridad cambiada de signo, para recorrer de mayor a menor manteniendo el orden de entrada en los empates.';
            DecimalPlaces = 0 : 2;
        }
        field(20; "Bottles per Hour"; Decimal)
        {
            Caption = 'Botellas por hora';
            ToolTip = 'Especifica la velocidad del formato.';
            DecimalPlaces = 0 : 2;
        }
        field(21; "Compatible Line No."; Code[20])
        {
            Caption = 'Línea del formato';
            ToolTip = 'Especifica la línea donde se puede fabricar el formato.';
            TableRelation = Resource;
        }
        field(30; "Line No."; Code[20])
        {
            Caption = 'Línea';
            ToolTip = 'Especifica la línea donde se coloca la fabricación.';
            TableRelation = Resource where("PVR Production Line" = const(true));
        }
        field(31; "Assigned Date"; Date)
        {
            Caption = 'Día';
            ToolTip = 'Especifica el día en que se coloca la fabricación.';
        }
        field(32; Sequence; Integer)
        {
            Caption = 'Orden en el día';
            ToolTip = 'Especifica la posición de la fabricación entre las de su línea y día en esta propuesta.';
            MinValue = 0;
        }
        field(33; Minutes; Integer)
        {
            Caption = 'Minutos';
            ToolTip = 'Especifica los minutos de línea que ocupa: la cantidad entre la velocidad, con un mínimo de 30.';
        }
        field(34; Displaced; Boolean)
        {
            Caption = 'Desplazada';
            ToolTip = 'Especifica si se fabrica en una semana posterior a la que pedía la propuesta.';
        }
        field(35; Aggregated; Boolean)
        {
            Caption = 'Agregada';
            ToolTip = 'Especifica si junta propuestas de varias semanas.';
        }
        field(36; "Block Split"; Boolean)
        {
            Caption = 'Bloque partido';
            ToolTip = 'Especifica si entra en un día de línea que ya tenía otro formato, con su cambio y limpieza.';
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
        key(UserDayLine; "User ID", "Assigned Date", "Line No.", Sequence)
        {
        }
        key(Priority; "Sort Score", "Entry No.")
        {
        }
    }
}
