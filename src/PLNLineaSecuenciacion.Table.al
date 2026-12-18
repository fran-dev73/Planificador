namespace AntonioNadal.Planificador;

using Microsoft.Inventory.Item;

/// <summary>
/// Propuesta de secuenciación de un usuario: en qué línea y día se fabrica cada producto pendiente
/// del MPS, o por qué no ha cabido. Al aplicarla se crean los pedidos de ensamblado.
/// </summary>
table 52004 "PLN Linea Secuenciacion"
{
    Caption = 'Línea propuesta secuenciación';
    DataClassification = CustomerContent;
    LookupPageId = "PLN Propuesta Secuenciacion";
    DrillDownPageId = "PLN Propuesta Secuenciacion";

    fields
    {
        field(1; "No. Mov."; Integer)
        {
            Caption = 'Nº mov.';
            ToolTip = 'Especifica el número de la línea.';
            AutoIncrement = true;
        }
        field(2; "Id. Usuario"; Code[50])
        {
            Caption = 'Id. usuario';
            ToolTip = 'Especifica el usuario que generó la propuesta.';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(3; "Estado"; Enum "PLN Estado Lin. Secuenciacion")
        {
            Caption = 'Estado';
            ToolTip = 'Especifica si la fabricación está colocada o por qué no cabe.';
        }
        field(10; "No. Producto"; Code[20])
        {
            Caption = 'Nº producto';
            ToolTip = 'Especifica el producto que se fabrica.';
            TableRelation = Item;
        }
        field(11; "Cod. Formato"; Code[20])
        {
            Caption = 'Cód. formato';
            ToolTip = 'Especifica el formato del producto.';
            TableRelation = "PLN Formato";
        }
        field(12; "Granel"; Code[20])
        {
            Caption = 'Granel';
            ToolTip = 'Especifica el granel que se embotella.';
            TableRelation = Item;
        }
        field(13; "Cantidad"; Decimal)
        {
            Caption = 'Cantidad';
            ToolTip = 'Especifica la cantidad a fabricar en unidades base: la suma de las propuestas pendientes del producto en la ventana.';
            DecimalPlaces = 0 : 2;
        }
        field(14; "Semana Propuesta"; Date)
        {
            Caption = 'Semana propuesta';
            ToolTip = 'Especifica el lunes de la primera semana en que la propuesta necesitaba la fabricación.';
        }
        field(15; "No. Propuestas"; Integer)
        {
            Caption = 'Nº propuestas';
            ToolTip = 'Especifica cuántas propuestas semanales se juntan en esta fabricación.';
        }
        field(16; "Falta Pedido"; Boolean)
        {
            Caption = 'Falta de pedidos de venta';
            ToolTip = 'Especifica si el producto tiene pedidos de venta con fecha que el stock no cubre.';
        }
        field(17; "Deficit Semana"; Boolean)
        {
            Caption = 'Déficit de semana';
            ToolTip = 'Especifica si alguna de las semanas tiene stock proyectado negativo.';
        }
        field(18; "Prioridad"; Decimal)
        {
            Caption = 'Prioridad';
            ToolTip = 'Especifica la prioridad con la que el motor colocó la fabricación. Se colocan primero las de mayor prioridad.';
            DecimalPlaces = 0 : 2;
        }
        field(19; "Orden Prioridad"; Decimal)
        {
            Caption = 'Orden de prioridad';
            ToolTip = 'Especifica la prioridad cambiada de signo, para recorrer de mayor a menor manteniendo el orden de entrada en los empates.';
            DecimalPlaces = 0 : 2;
        }
        field(20; "Botellas Hora"; Decimal)
        {
            Caption = 'Botellas por hora';
            ToolTip = 'Especifica la velocidad del formato.';
            DecimalPlaces = 0 : 2;
        }
        field(21; "Linea Formato"; Code[20])
        {
            Caption = 'Línea del formato';
            ToolTip = 'Especifica la línea donde se puede fabricar el formato.';
        }
        field(30; "Linea"; Code[20])
        {
            Caption = 'Línea';
            ToolTip = 'Especifica la línea donde se coloca la fabricación.';
        }
        field(31; "Dia"; Date)
        {
            Caption = 'Día';
            ToolTip = 'Especifica el día en que se coloca la fabricación.';
        }
        field(32; "Orden Dia"; Integer)
        {
            Caption = 'Orden en el día';
            ToolTip = 'Especifica la posición de la fabricación entre las de su línea y día en esta propuesta.';
            MinValue = 0;
        }
        field(33; "Minutos"; Integer)
        {
            Caption = 'Minutos';
            ToolTip = 'Especifica los minutos de línea que ocupa: la cantidad entre la velocidad, con un mínimo de 30.';
        }
        field(34; "Desplazada"; Boolean)
        {
            Caption = 'Desplazada';
            ToolTip = 'Especifica si se fabrica en una semana posterior a la que pedía la propuesta.';
        }
        field(35; "Agregada"; Boolean)
        {
            Caption = 'Agregada';
            ToolTip = 'Especifica si junta propuestas de varias semanas.';
        }
        field(36; "Bloque Partido"; Boolean)
        {
            Caption = 'Bloque partido';
            ToolTip = 'Especifica si entra en un día de línea que ya tenía otro formato, con su cambio y limpieza.';
        }
    }

    keys
    {
        key(PK; "No. Mov.")
        {
            Clustered = true;
        }
        key(UserDayLine; "Id. Usuario", "Dia", "Linea", "Orden Dia")
        {
        }
        key(Priority; "Orden Prioridad", "No. Mov.")
        {
        }
    }
}
