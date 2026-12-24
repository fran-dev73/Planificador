namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Location;
using Microsoft.Inventory.Requisition;
using Microsoft.Sales.Customer;

/// <summary>
/// Configuración del planificador de fábrica (un único registro). Lo que BC ya tiene (calendario,
/// capacidad de las líneas, plazos y parámetros de reposición) no se configura aquí.
/// </summary>
table 53000 "PLF Configuracion"
{
    Caption = 'Configuración del planificador de fábrica';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Clave Primaria"; Code[10])
        {
            Caption = 'Clave primaria';
            ToolTip = 'Especifica la clave del único registro de configuración.';
        }
        field(10; Almacen; Code[10])
        {
            Caption = 'Almacén';
            ToolTip = 'Especifica el almacén de la planta: el stock, los pedidos de venta, las compras y los pedidos de ensamblado que cuentan son los de este almacén.';
            TableRelation = Location;
        }
        field(11; "Semanas Horizonte"; Integer)
        {
            Caption = 'Semanas a planificar';
            ToolTip = 'Especifica cuántas semanas hacia delante se calculan la previsión y el plan. Con 0, las semanas del año ISO en curso.';
            MinValue = 0;
            MaxValue = 104;
        }
        field(12; "Cliente DT"; Code[20])
        {
            Caption = 'Cliente distribuidora';
            ToolTip = 'Especifica el cliente con que se factura a la distribuidora. Sus ventas no cuentan como venta propia: la venta de la distribuidora sale de su Excel de salidas. Sus referencias de producto (tipo cliente) son el código de cada producto en la distribuidora; un producto está de alta en ella si tiene una referencia vigente (sin fecha final pasada).';
            TableRelation = Customer;
        }
        field(13; "Recalcular Al Cambiar"; Boolean)
        {
            Caption = 'Recalcular al cambiar un pedido de ensamblado';
            ToolTip = 'Especifica si, al crear, cambiar o borrar un pedido de ensamblado del almacén, se recalcula al momento el plan de ese producto. Si no, el plan queda marcado como desactualizado hasta que se recalcule.';
        }
        field(20; "Sem. Seguridad Alta"; Decimal)
        {
            Caption = 'Stock de seguridad en temporada alta (semanas)';
            ToolTip = 'Especifica cuántas semanas de venta se quieren siempre en stock en temporada alta, para los formatos que no tienen su propio valor. Si el stock previsto baja de ahí, se propone fabricar.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(21; "Sem. Seguridad Baja"; Decimal)
        {
            Caption = 'Stock de seguridad en temporada baja (semanas)';
            ToolTip = 'Especifica cuántas semanas de venta se quieren siempre en stock en temporada baja, para los formatos que no tienen su propio valor. Si el stock previsto baja de ahí, se propone fabricar.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(22; "Sem. Cobertura Alta"; Decimal)
        {
            Caption = 'Fabricar para (semanas) en temporada alta';
            ToolTip = 'Especifica para cuántas semanas de venta se fabrica cada vez en temporada alta, para los formatos que no tienen su propio valor.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(23; "Sem. Cobertura Baja"; Decimal)
        {
            Caption = 'Fabricar para (semanas) en temporada baja';
            ToolTip = 'Especifica para cuántas semanas de venta se fabrica cada vez en temporada baja, para los formatos que no tienen su propio valor.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(30; "Semanas Historia"; Integer)
        {
            Caption = 'Semanas de historia';
            ToolTip = 'Especifica cuántas semanas de ventas pasadas lee la previsión. El valor por defecto es 156 (tres años).';
            MinValue = 52;
            InitValue = 156;
        }
        field(31; "Amortiguacion Tendencia"; Decimal)
        {
            Caption = 'Amortiguación de la tendencia';
            ToolTip = 'Especifica qué parte del crecimiento o la caída de las ventas se traslada a la previsión. Con 1 se traslada entera; con 0 no se tiene en cuenta. El valor por defecto es 0,5.';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
            MaxValue = 1;
            InitValue = 0.5;
        }
        field(32; "Crecimiento Minimo"; Decimal)
        {
            Caption = 'Crecimiento mínimo';
            ToolTip = 'Especifica el factor de tendencia más bajo que se aplica. Con 0,5 la previsión no baja de la mitad de lo vendido el último año. El valor por defecto es 0,5.';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
            InitValue = 0.5;
        }
        field(33; "Crecimiento Maximo"; Decimal)
        {
            Caption = 'Crecimiento máximo';
            ToolTip = 'Especifica el factor de tendencia más alto que se aplica. Con 2 la previsión no pasa del doble de lo vendido el último año. El valor por defecto es 2.';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
            InitValue = 2;
        }
        field(34; "Peso Perfil Grupo"; Decimal)
        {
            Caption = 'Peso del perfil del grupo';
            ToolTip = 'Especifica cuánto se mezcla el reparto por semanas del producto con el de su grupo, para suavizar productos con poca venta. El valor por defecto es 0,05.';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
            MaxValue = 1;
            InitValue = 0.05;
        }
        field(35; "Semanas Antes Pascua"; Integer)
        {
            Caption = 'Semanas antes de Pascua';
            ToolTip = 'Especifica cuántas semanas antes de la de Pascua se tratan como semanas de Pascua, que cambian de fecha cada año. El valor por defecto es 2.';
            MinValue = 0;
            InitValue = 2;
        }
        field(36; "Semanas Despues Pascua"; Integer)
        {
            Caption = 'Semanas después de Pascua';
            ToolTip = 'Especifica cuántas semanas después de la de Pascua se tratan como semanas de Pascua, que cambian de fecha cada año. El valor por defecto es 1.';
            MinValue = 0;
            InitValue = 1;
        }
        field(41; "Semanas Ventana"; Integer)
        {
            Caption = 'Semanas que se ordenan';
            ToolTip = 'Especifica cuántas semanas reparte en días y líneas la propuesta de secuenciación, empezando por la semana del siguiente día laborable. El valor por defecto es 3.';
            MinValue = 1;
            MaxValue = 13;
            InitValue = 3;
        }
        field(42; "% Capacidad Util"; Decimal)
        {
            Caption = '% de la capacidad que se fabrica';
            ToolTip = 'Especifica qué parte de la capacidad de la línea se llena con fabricaciones. El resto queda libre para paradas e imprevistos. El valor por defecto es 90.';
            DecimalPlaces = 0 : 2;
            MinValue = 1;
            MaxValue = 100;
            InitValue = 90;
        }
        field(43; "Min. Minimos Fabricacion"; Integer)
        {
            Caption = 'Minutos mínimos por fabricación';
            ToolTip = 'Especifica los minutos que ocupa como mínimo una fabricación, aunque sea pequeña. El valor por defecto es 30.';
            MinValue = 0;
            InitValue = 30;
        }
        field(44; "Min. Cambio Formato"; Integer)
        {
            Caption = 'Minutos de cambio de formato';
            ToolTip = 'Especifica los minutos que se pierden al pasar una línea a otro formato dentro del mismo día. El valor por defecto es 120.';
            MinValue = 0;
            InitValue = 120;
        }
        field(45; "Min. Limpieza"; Integer)
        {
            Caption = 'Minutos de limpieza';
            ToolTip = 'Especifica los minutos que se pierden al cambiar de granel en una línea dentro del mismo día. El valor por defecto es 30.';
            MinValue = 0;
            InitValue = 30;
        }
        field(46; "Permitir Partir Bloque"; Boolean)
        {
            Caption = 'Permitir partir un bloque de formato';
            ToolTip = 'Especifica si una fabricación puede meterse en un día de la línea entre fabricaciones de otro formato, pagando un cambio de formato más.';
            InitValue = true;
        }
        field(47; "Dias Agrupar Elaboracion"; Integer)
        {
            Caption = 'Días que se juntan en una elaboración';
            ToolTip = 'Especifica cuántos días de necesidad de un granel se juntan en una misma elaboración, contados desde el primero. El valor por defecto es 7.';
            MinValue = 0;
            MaxValue = 90;
            InitValue = 7;
        }
        field(48; "Dias Antelacion Elaboracion"; Integer)
        {
            Caption = 'Días de antelación de una elaboración';
            ToolTip = 'Especifica cuántos días antes de necesitarlo hay que empezar a elaborar un granel que no tiene plazo de entrega (Lead Time Calculation) en su ficha de almacén ni en su ficha. El valor por defecto es 1.';
            MinValue = 0;
            InitValue = 1;
        }
        field(40; "Semanas Insumos"; Integer)
        {
            Caption = 'Semanas del cálculo de insumos';
            ToolTip = 'Especifica cuántas semanas desde la actual trata la pestaña Insumos (necesidades y propuesta de compra). Cuantas menos semanas, más rápido es el cálculo. Con 0, todas las semanas a planificar.';
            MinValue = 0;
            MaxValue = 104;
        }
        field(49; "Plantilla Hoja Demanda"; Code[10])
        {
            Caption = 'Plantilla de la hoja de demanda';
            ToolTip = 'Especifica la plantilla de hoja de demanda donde el planificador deja la propuesta de compra de insumos. Desde la hoja, «Realizar mensajes de acción» crea los pedidos de compra.';
            TableRelation = "Req. Wksh. Template" where(Type = const("Req."), Recurring = const(false));

            trigger OnValidate()
            begin
                if "Plantilla Hoja Demanda" <> xRec."Plantilla Hoja Demanda" then
                    "Seccion Hoja Demanda" := '';
            end;
        }
        field(39; "Seccion Hoja Demanda"; Code[10])
        {
            Caption = 'Sección de la hoja de demanda';
            ToolTip = 'Especifica la sección de la hoja de demanda donde el planificador deja la propuesta de compra. Cada propuesta sustituye lo que haya en la sección: use una sección solo para el planificador.';
            TableRelation = "Requisition Wksh. Name".Name where("Worksheet Template Name" = field("Plantilla Hoja Demanda"));
        }
        field(50; "Peso Falta Pedido"; Decimal)
        {
            Caption = 'Prioridad si falta para pedidos de venta';
            ToolTip = 'Especifica cuánto adelanta una fabricación que hace falta para servir pedidos de venta. El valor por defecto es 100.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 100;
        }
        field(51; "Peso Deficit"; Decimal)
        {
            Caption = 'Prioridad si el stock previsto queda negativo';
            ToolTip = 'Especifica cuánto adelanta una fabricación de un producto que se quedaría sin stock. El valor por defecto es 80.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 80;
        }
        field(52; "Peso Agrupar Granel"; Decimal)
        {
            Caption = 'Preferencia por juntar el mismo granel';
            ToolTip = 'Especifica cuánto se prefiere poner en la misma línea y día fabricaciones del mismo granel, para ahorrar limpiezas. El valor por defecto es 30.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 30;
        }
        field(53; "Peso Equilibrio"; Decimal)
        {
            Caption = 'Preferencia por repartir la carga';
            ToolTip = 'Especifica cuánto se evita llenar un día mientras otros quedan vacíos. El valor por defecto es 20.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 20;
        }
        field(54; "Peso Lote Grande"; Decimal)
        {
            Caption = 'Prioridad de las fabricaciones grandes';
            ToolTip = 'Especifica cuánto adelanta una fabricación por su cantidad. El valor por defecto es 10.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 10;
        }
        field(55; "Peso Desplazar Semana"; Decimal)
        {
            Caption = 'Penalización por cambiar de semana';
            ToolTip = 'Especifica cuánto se evita fabricar en otra semana que la que pide el plan. El valor por defecto es 15.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 15;
        }
        field(56; "Peso Agregar Producto"; Decimal)
        {
            Caption = 'Prioridad por juntar semanas';
            ToolTip = 'Especifica cuánto adelanta una fabricación que junta lo de varias semanas del plan. El valor por defecto es 25.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 25;
        }
        field(57; "Penalizacion Partir"; Decimal)
        {
            Caption = 'Penalización por partir un bloque';
            ToolTip = 'Especifica cuánto se evita meter una fabricación entre otras de otro formato. El valor por defecto es 50.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 50;
        }
        field(58; "Min. Por Punto"; Decimal)
        {
            Caption = 'Minutos por punto de penalización';
            ToolTip = 'Especifica cuántos minutos perdidos en cambios equivalen a un punto de penalización. El valor por defecto es 10.';
            DecimalPlaces = 0 : 2;
            MinValue = 1;
            InitValue = 10;
        }
        field(59; "Penalizacion No Urgente"; Decimal)
        {
            Caption = 'Penalización por partir sin urgencia';
            ToolTip = 'Especifica cuánto se evita partir un bloque por una fabricación que no hace falta para pedidos de venta ni para evitar quedarse sin stock. El valor por defecto es 30.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 30;
        }
        field(60; "Min. Lunes"; Integer)
        {
            Caption = 'Minutos de línea los lunes';
            ToolTip = 'Especifica los minutos que trabaja cada línea de embotellado los lunes laborables, antes de aplicar el % de la capacidad que se fabrica. Con 0, ese día no se fabrica salvo que el calendario lo marque como laborable para esa fecha: entonces cuenta la media de lunes a viernes. El valor por defecto es 480.';
            MinValue = 0;
            MaxValue = 1440;
            InitValue = 480;
        }
        field(61; "Min. Martes"; Integer)
        {
            Caption = 'Minutos de línea los martes';
            ToolTip = 'Especifica los minutos que trabaja cada línea de embotellado los martes laborables, antes de aplicar el % de la capacidad que se fabrica. Con 0, ese día no se fabrica salvo que el calendario lo marque como laborable para esa fecha: entonces cuenta la media de lunes a viernes. El valor por defecto es 480.';
            MinValue = 0;
            MaxValue = 1440;
            InitValue = 480;
        }
        field(62; "Min. Miercoles"; Integer)
        {
            Caption = 'Minutos de línea los miércoles';
            ToolTip = 'Especifica los minutos que trabaja cada línea de embotellado los miércoles laborables, antes de aplicar el % de la capacidad que se fabrica. Con 0, ese día no se fabrica salvo que el calendario lo marque como laborable para esa fecha: entonces cuenta la media de lunes a viernes. El valor por defecto es 480.';
            MinValue = 0;
            MaxValue = 1440;
            InitValue = 480;
        }
        field(63; "Min. Jueves"; Integer)
        {
            Caption = 'Minutos de línea los jueves';
            ToolTip = 'Especifica los minutos que trabaja cada línea de embotellado los jueves laborables, antes de aplicar el % de la capacidad que se fabrica. Con 0, ese día no se fabrica salvo que el calendario lo marque como laborable para esa fecha: entonces cuenta la media de lunes a viernes. El valor por defecto es 480.';
            MinValue = 0;
            MaxValue = 1440;
            InitValue = 480;
        }
        field(64; "Min. Viernes"; Integer)
        {
            Caption = 'Minutos de línea los viernes';
            ToolTip = 'Especifica los minutos que trabaja cada línea de embotellado los viernes laborables, antes de aplicar el % de la capacidad que se fabrica. Con 0, ese día no se fabrica salvo que el calendario lo marque como laborable para esa fecha: entonces cuenta la media de lunes a viernes. El valor por defecto es 480.';
            MinValue = 0;
            MaxValue = 1440;
            InitValue = 480;
        }
        field(65; "Min. Sabado"; Integer)
        {
            Caption = 'Minutos de línea los sábados';
            ToolTip = 'Especifica los minutos que trabaja cada línea de embotellado los sábados laborables, antes de aplicar el % de la capacidad que se fabrica. Con 0, ese día no se fabrica salvo que el calendario lo marque como laborable para esa fecha: entonces cuenta la media de lunes a viernes. El valor por defecto es 0.';
            MinValue = 0;
            MaxValue = 1440;
            InitValue = 0;
        }
        field(66; "Min. Domingo"; Integer)
        {
            Caption = 'Minutos de línea los domingos';
            ToolTip = 'Especifica los minutos que trabaja cada línea de embotellado los domingos laborables, antes de aplicar el % de la capacidad que se fabrica. Con 0, ese día no se fabrica salvo que el calendario lo marque como laborable para esa fecha: entonces cuenta la media de lunes a viernes. El valor por defecto es 0.';
            MinValue = 0;
            MaxValue = 1440;
            InitValue = 0;
        }
        field(67; "Fecha Pedido Venta"; Enum "PLF Fecha Pedido Venta")
        {
            Caption = 'Fecha que manda en los pedidos de venta';
            ToolTip = 'Especifica qué fecha de la línea de venta marca para cuándo tiene que estar fabricado lo que falta para servirla. Lo que hace falta para pedidos se coloca primero, por esa fecha. Si la línea no la tiene, se usa su fecha de envío. El valor por defecto es la fecha de envío.';
        }
        field(90; "Prevision Calculada El"; DateTime)
        {
            Caption = 'Previsión calculada el';
            ToolTip = 'Especifica cuándo se calculó la previsión por última vez.';
            Editable = false;
        }
        field(91; "Plan Calculado El"; DateTime)
        {
            Caption = 'Plan calculado el';
            ToolTip = 'Especifica cuándo se calculó el plan de fabricación por última vez.';
            Editable = false;
        }
        field(92; "Plan Desactualizado"; Boolean)
        {
            Caption = 'Plan desactualizado';
            ToolTip = 'Especifica si se ha cambiado un pedido de ensamblado después del último cálculo del plan sin recalcularlo.';
            Editable = false;
        }
    }

    keys
    {
        key(PK; "Clave Primaria")
        {
            Clustered = true;
        }
    }

    /// <summary>
    /// Lee la configuración; si aún no existe, la crea con los valores por defecto.
    /// </summary>
    procedure LeerConfiguracion()
    begin
        if Get() then
            exit;
        Init();
        Insert();
    end;

    /// <summary>
    /// Minutos de línea de un día de la semana (1 = lunes … 7 = domingo).
    /// </summary>
    procedure MinutosDiaSemana(DiaSemana: Integer): Integer
    begin
        case DiaSemana of
            1:
                exit("Min. Lunes");
            2:
                exit("Min. Martes");
            3:
                exit("Min. Miercoles");
            4:
                exit("Min. Jueves");
            5:
                exit("Min. Viernes");
            6:
                exit("Min. Sabado");
            7:
                exit("Min. Domingo");
        end;
    end;

    /// <summary>
    /// Media de los minutos de lunes a viernes, redondeada: la jornada de un día que no se suele
    /// trabajar y se abre.
    /// </summary>
    procedure MinutosMediaLunesViernes(): Integer
    begin
        exit(Round(("Min. Lunes" + "Min. Martes" + "Min. Miercoles" + "Min. Jueves" + "Min. Viernes") / 5, 1));
    end;
}
