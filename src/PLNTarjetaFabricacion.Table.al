namespace AntonioNadal.Planificador;

using Microsoft.Inventory.Item;

/// <summary>
/// Una tarjeta del tablero de fabricación: un pedido de ensamblado, una propuesta de secuenciación
/// o una necesidad del MPS que aún no tiene día. Solo en memoria.
/// </summary>
table 52016 "PLN Tarjeta Fabricacion"
{
    Caption = 'Tarjeta de fabricación';
    TableType = Temporary;
    DataClassification = CustomerContent;

    fields
    {
        field(1; Clave; Text[60])
        {
            Caption = 'Clave';
            ToolTip = 'Especifica la clave de la tarjeta: tipo y documento de origen.';
        }
        field(2; Tipo; Enum "PLN Tipo Tarjeta")
        {
            Caption = 'Tipo';
            ToolTip = 'Especifica si es un pedido de ensamblado, una propuesta de secuenciación o una necesidad del MPS.';
        }
        field(3; Origen; Enum "PLN Origen Fabricacion")
        {
            Caption = 'Origen';
            ToolTip = 'Especifica si la fabricación es forzada por un usuario o viene del planificador.';
        }
        field(4; "No. Documento"; Code[20])
        {
            Caption = 'Nº documento';
            ToolTip = 'Especifica el pedido de ensamblado, si lo hay.';
        }
        field(5; "No. Mov. Origen"; Integer)
        {
            Caption = 'Nº mov. origen';
            ToolTip = 'Especifica la línea de la propuesta de secuenciación, si lo es.';
        }
        field(10; "No. Producto"; Code[20])
        {
            Caption = 'Nº producto';
            ToolTip = 'Especifica el producto que se fabrica.';
            TableRelation = Item;
        }
        field(11; Descripcion; Text[100])
        {
            Caption = 'Descripción';
            ToolTip = 'Especifica la descripción del producto.';
        }
        field(12; Cantidad; Decimal)
        {
            Caption = 'Cantidad';
            ToolTip = 'Especifica las unidades (base) que se fabrican.';
            DecimalPlaces = 0 : 5;
        }
        field(13; Minutos; Integer)
        {
            Caption = 'Minutos';
            ToolTip = 'Especifica los minutos de línea que ocupa la fabricación.';
        }
        field(20; Linea; Code[20])
        {
            Caption = 'Línea';
            ToolTip = 'Especifica la línea de embotellado de su formato.';
        }
        field(21; Dia; Date)
        {
            Caption = 'Día';
            ToolTip = 'Especifica el día de fabricación. En blanco, la fabricación está pendiente de día.';
        }
        field(22; "Orden Dia"; Integer)
        {
            Caption = 'Orden en el día';
            ToolTip = 'Especifica la posición entre las fabricaciones de su línea y día.';
        }
        field(23; "Semana Necesidad"; Date)
        {
            Caption = 'Semana de necesidad';
            ToolTip = 'Especifica el lunes de la semana en que el MPS necesita la fabricación.';
        }
        field(30; "Cod. Formato"; Code[20])
        {
            Caption = 'Formato';
            ToolTip = 'Especifica el formato del producto.';
        }
        field(31; Granel; Code[20])
        {
            Caption = 'Granel';
            ToolTip = 'Especifica el granel que se embotella.';
        }
        field(32; Embotellado; Boolean)
        {
            Caption = 'Embotellado';
            ToolTip = 'Especifica si el pedido de ensamblado es de embotellado. Si no, es de elaboración de granel, que consume antes que los embotellados del mismo día.';
        }
        field(40; Material; Enum "PLN Estado Material")
        {
            Caption = 'Material';
            ToolTip = 'Especifica el semáforo de material: hay material, llega compra a tiempo, falta elaborar granel o falta material.';
        }
        field(41; "Fabricable A Fecha"; Decimal)
        {
            Caption = 'Fabricable a fecha';
            ToolTip = 'Especifica cuánto se puede fabricar con el material que le queda a la fabricación cuando le llega su turno.';
            DecimalPlaces = 0 : 0;
        }
        field(42; "Fabricable Con Recep."; Decimal)
        {
            Caption = 'Fabricable con recepciones';
            ToolTip = 'Especifica cuánto se puede fabricar contando además las compras que llegan a tiempo.';
            DecimalPlaces = 0 : 0;
        }
        field(43; "Componente Bloquea"; Code[20])
        {
            Caption = 'Componente que bloquea';
            ToolTip = 'Especifica el componente con peor estado de la fabricación.';
            TableRelation = Item;
        }
    }

    keys
    {
        key(PK; Clave)
        {
            Clustered = true;
        }
        key(Celda; Linea, Dia, Tipo, "Orden Dia")
        {
        }
        key(Consumo; Dia, Embotellado, "Orden Dia")
        {
        }
    }
}
