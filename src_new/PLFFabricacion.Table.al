namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Item;
using Microsoft.Projects.Resources.Resource;

/// <summary>
/// Fabricación del planificador. Guardada, es la propuesta de secuenciación (común a todos los
/// usuarios). Como temporal, es la lista unificada de fabricaciones del cálculo de material:
/// pedidos de ensamblado abiertos, propuestas con día y lo pendiente del plan sin día, con su
/// estado de material.
/// </summary>
table 53006 "PLF Fabricacion"
{
    Caption = 'Fabricación';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "No. Mov."; Integer)
        {
            Caption = 'Nº';
            ToolTip = 'Especifica el número de la fabricación.';
        }
        field(2; Tipo; Enum "PLF Tipo Fabricacion")
        {
            Caption = 'Tipo';
            ToolTip = 'Especifica si es un pedido de ensamblado, una propuesta de la secuenciación o lo pendiente del plan aún sin día.';
        }
        field(3; Origen; Enum "PLF Origen Fabricacion")
        {
            Caption = 'Origen';
            ToolTip = 'Especifica si la fabricación la ha decidido un usuario o el planificador.';
        }
        field(4; "No. Documento"; Code[20])
        {
            Caption = 'Nº pedido de ensamblado';
            ToolTip = 'Especifica el pedido de ensamblado, si la fabricación ya lo es.';
        }
        field(5; "Es Elaboracion"; Boolean)
        {
            Caption = 'Elaboración';
            ToolTip = 'Especifica si la fabricación elabora un granel. Si no, es un embotellado.';
        }
        field(10; "No. Producto"; Code[20])
        {
            Caption = 'Nº producto';
            ToolTip = 'Especifica el producto que se fabrica.';
            TableRelation = Item;
        }
        field(11; "Cantidad Base"; Decimal)
        {
            Caption = 'Cantidad';
            ToolTip = 'Especifica la cantidad que se fabrica, en la unidad base del producto.';
            DecimalPlaces = 0 : 5;
        }
        field(12; Lunes; Date)
        {
            Caption = 'Semana del plan';
            ToolTip = 'Especifica el lunes de la semana del plan de fabricación de donde sale la fabricación.';
        }
        field(13; "Cod. Formato"; Code[20])
        {
            Caption = 'Formato';
            ToolTip = 'Especifica el formato del producto.';
            TableRelation = "PLF Formato";
        }
        field(14; Granel; Code[20])
        {
            Caption = 'Granel';
            ToolTip = 'Especifica el granel que se embotella.';
            TableRelation = Item;
        }
        field(20; Linea; Code[20])
        {
            Caption = 'Línea';
            ToolTip = 'Especifica la línea de embotellado.';
            TableRelation = Resource;
        }
        field(21; Dia; Date)
        {
            Caption = 'Día';
            ToolTip = 'Especifica el día en que se fabrica. Vacío si aún no tiene día.';
        }
        field(22; "Orden Dia"; Integer)
        {
            Caption = 'Orden en el día';
            ToolTip = 'Especifica la posición de la fabricación entre las de su línea y día.';
        }
        field(23; Minutos; Integer)
        {
            Caption = 'Minutos';
            ToolTip = 'Especifica los minutos de línea que ocupa la fabricación.';
        }
        field(24; Estado; Enum "PLF Estado Secuenciacion")
        {
            Caption = 'Estado';
            ToolTip = 'Especifica si la secuenciación ha colocado la fabricación o por qué no.';
        }
        field(30; Puntuacion; Decimal)
        {
            Caption = 'Puntuación';
            ToolTip = 'Especifica la prioridad con que la secuenciación coloca la fabricación: primero las de más puntuación.';
            DecimalPlaces = 0 : 4;
        }
        field(31; "Falta Pedido Venta"; Boolean)
        {
            Caption = 'Falta para pedidos de venta';
            ToolTip = 'Especifica si la fabricación hace falta para servir pedidos de venta.';
        }
        field(32; Deficit; Boolean)
        {
            Caption = 'Sin stock previsto';
            ToolTip = 'Especifica si sin la fabricación el stock previsto del producto queda negativo.';
        }
        field(33; "Semanas Juntas"; Integer)
        {
            Caption = 'Semanas que junta';
            ToolTip = 'Especifica cuántas semanas del plan junta la fabricación.';
        }
        field(40; Fecha; Date)
        {
            Caption = 'Fecha de necesidad';
            ToolTip = 'Especifica la fecha en que la fabricación consume su material: el día, el vencimiento del pedido de ensamblado o el lunes de su semana.';
        }
        field(41; "Orden Cola"; Integer)
        {
            Caption = 'Orden de consumo';
            ToolTip = 'Especifica en qué orden toma material la fabricación dentro de su fecha.';
        }
        field(42; "Estado Material"; Enum "PLF Estado Material")
        {
            Caption = 'Material';
            ToolTip = 'Especifica si hay material para la fabricación, si llega una compra, si falta elaborar granel o si falta material.';
        }
        field(50; "Descripcion Producto"; Text[100])
        {
            Caption = 'Descripción';
            ToolTip = 'Especifica la descripción del producto.';
            FieldClass = FlowField;
            CalcFormula = lookup(Item.Description where("No." = field("No. Producto")));
            Editable = false;
        }
    }

    keys
    {
        key(PK; "No. Mov.")
        {
            Clustered = true;
        }
        key(LineaDia; Linea, Dia, "Orden Dia")
        {
            SumIndexFields = Minutos;
        }
        key(Producto; "No. Producto", Lunes) { }
        key(Cola; Fecha, "Orden Cola", "No. Documento") { }
        key(Prioridad; Puntuacion, "No. Mov.") { }
    }
}
