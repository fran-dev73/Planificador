namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Item;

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
            TableRelation = "PLF Linea";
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
        field(34; "Fecha Limite Pedido"; Date)
        {
            Caption = 'Fecha del pedido de venta';
            ToolTip = 'Especifica la fecha del primer pedido de venta que el stock no cubre: la fabricación tiene que estar hecha antes. Vacía si no hace falta para pedidos de venta.';
        }
        field(35; "Hasta Lunes"; Date)
        {
            Caption = 'Hasta la semana del plan';
            ToolTip = 'Especifica el lunes de la última semana del plan que cubre la fabricación. Lo pendiente de las semanas siguientes se propone aparte.';
        }
        field(36; "Colocada a Mano"; Boolean)
        {
            Caption = 'Colocada a mano';
            ToolTip = 'Especifica si un usuario ha puesto la fabricación en su día. El planificador no la mueve para hacer sitio a los pedidos de venta.';
        }
        field(40; Fecha; Date)
        {
            Caption = 'Fecha de necesidad';
            ToolTip = 'Especifica la fecha en que la fabricación consume su material: el día, el vencimiento del pedido de ensamblado o, sin día, el lunes de la semana en que está pendiente.';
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
        field(51; "Regla Plan"; Enum "PLF Politica Plan")
        {
            Caption = 'Regla del plan';
            ToolTip = 'Especifica la regla del plan de fabricación con que se propuso la fabricación en su semana del plan (cobertura, stock fijo, bajo pedido...).';
            FieldClass = FlowField;
            CalcFormula = lookup("PLF Plan Semanal".Politica where("No. Producto" = field("No. Producto"), Lunes = field(Lunes)));
            Editable = false;
        }
        field(52; "Detalle Propuesta Plan"; Text[500])
        {
            Caption = 'Por qué la propone el plan';
            ToolTip = 'Especifica, con sus cifras, por qué el plan de fabricación propuso la fabricación en su semana del plan: previsión, stock, punto de pedido o pedidos de venta.';
            FieldClass = FlowField;
            CalcFormula = lookup("PLF Plan Semanal"."Detalle Propuesta" where("No. Producto" = field("No. Producto"), Lunes = field(Lunes)));
            Editable = false;
        }
        // Detalle de lo que el tablero deja sin colocar (solo en temporal).
        field(60; "Motivo Sin Colocar"; Enum "PLF Motivo Sin Colocar")
        {
            Caption = 'Motivo';
            ToolTip = 'Especifica por qué la fabricación no está en ninguna celda del tablero.';
        }
        field(61; "Detalle Motivo"; Text[250])
        {
            Caption = 'Detalle';
            ToolTip = 'Especifica el motivo con los datos para arreglarlo.';
        }
        field(62; "Linea Formato"; Code[20])
        {
            Caption = 'Línea del formato';
            ToolTip = 'Especifica la línea del formato del producto, en la que se coloca.';
        }
        field(63; "Botellas Hora"; Decimal)
        {
            Caption = 'Botellas por hora';
            ToolTip = 'Especifica la velocidad del formato con la que se calculan los minutos.';
            DecimalPlaces = 0 : 2;
        }
        field(64; "Minutos Mejor Dia"; Integer)
        {
            Caption = 'Minutos del mejor día';
            ToolTip = 'Especifica los minutos útiles del día de la semana con más capacidad: el máximo que puede ocupar una fabricación.';
        }
        field(65; "Minutos Libres"; Integer)
        {
            Caption = 'Más minutos libres en un día';
            ToolTip = 'Especifica los minutos que quedan libres en la línea del formato el día de la semana con más hueco, desde mañana, según el tablero.';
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

    var
        SeparadorClaveTok: Label ':', Locked = true;

    /// <summary>
    /// Si no está hecha antes de la fecha del pedido de venta que la necesita.
    /// </summary>
    procedure NoLlegaAlPedido(): Boolean
    begin
        exit((Dia <> 0D) and ("Fecha Limite Pedido" <> 0D) and (Dia >= "Fecha Limite Pedido"));
    end;

    /// <summary>
    /// Clave de la fabricación en la pantalla: el tipo (nº del enum PLF Tipo Fabricacion) y el nº del
    /// pedido de ensamblado o de la propuesta, separados por dos puntos.
    /// </summary>
    procedure ClaveTarjeta(): Text
    begin
        if Tipo = Tipo::Pedido then
            exit(Format(Tipo.AsInteger()) + SeparadorClaveTok + "No. Documento");
        exit(Format(Tipo.AsInteger()) + SeparadorClaveTok + Format("No. Mov."));
    end;

    /// <summary>
    /// Deja el registro vacío con el tipo y el nº de la clave de ClaveTarjeta: «No. Documento» si es
    /// un pedido de ensamblado, «No. Mov.» si es una propuesta. Falso si la clave no es válida.
    /// </summary>
    procedure LeerClaveTarjeta(Clave: Text): Boolean
    var
        TipoClave: Integer;
        Separador: Integer;
    begin
        Init();
        Separador := Clave.IndexOf(SeparadorClaveTok);
        if Separador < 2 then
            exit(false);
        if not Evaluate(TipoClave, Clave.Substring(1, Separador - 1)) then
            exit(false);
        if not Enum::"PLF Tipo Fabricacion".Ordinals().Contains(TipoClave) then
            exit(false);
        Tipo := Enum::"PLF Tipo Fabricacion".FromInteger(TipoClave);
        case Tipo of
            Tipo::Pedido:
                "No. Documento" := CopyStr(Clave.Substring(Separador + 1), 1, MaxStrLen("No. Documento"));
            Tipo::Propuesta:
                exit(Evaluate("No. Mov.", Clave.Substring(Separador + 1)));
            else
                exit(false);
        end;
        exit(true);
    end;
}
