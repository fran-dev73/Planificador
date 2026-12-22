namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Location;
using Microsoft.Projects.Resources.Resource;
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
            ToolTip = 'Especifica el cliente con que se factura a la distribuidora. Sus ventas no cuentan como venta propia: la venta de la distribuidora sale de su Excel de salidas.';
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
        field(40; "Grupo Recursos Lineas"; Code[20])
        {
            Caption = 'Grupo de recursos de las líneas';
            ToolTip = 'Especifica el grupo de recursos cuyas máquinas son las líneas de embotellado. La capacidad de cada línea y día es la capacidad del recurso; el código del recurso no puede tener más de 3 caracteres.';
            TableRelation = "Resource Group";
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
}
