namespace ProyectoVictor.MPS;

using Microsoft.Foundation.UOM;
using Microsoft.Inventory.Item;
using Microsoft.Manufacturing.Forecast;

table 52000 "PVR Config. MPS"
{
    Caption = 'Configuración MPS';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Clave primaria';
            ToolTip = 'Especifica la clave primaria del registro de configuración.';
        }
        field(10; "Forecast Name"; Code[10])
        {
            Caption = 'Nombre previsión';
            ToolTip = 'Especifica la previsión de producción que lee la propuesta del MPS.';
            TableRelation = "Production Forecast Name";
        }
        field(14; "Component Forecast Name"; Code[10])
        {
            Caption = 'Previsión componentes MPS';
            ToolTip = 'Especifica la previsión donde el MPS escribe la necesidad de componentes de su propuesta. Es la que debe usar la hoja de planificación (Previsión demanda actual en la configuración de inventario) y tiene que ser distinta de la previsión de ventas.';
            TableRelation = "Production Forecast Name";
        }
        field(11; "Horizon Weeks"; Integer)
        {
            Caption = 'Semanas horizonte';
            ToolTip = 'Especifica cuántas semanas abarca la propuesta. Con 0 se usan las semanas del año ISO en curso.';
            MinValue = 0;
            MaxValue = 53;
        }
        field(12; "Stock Location Filter"; Text[250])
        {
            Caption = 'Filtro almacenes stock';
            ToolTip = 'Especifica los almacenes cuyo inventario es el stock inicial de la propuesta. En blanco, todos.';
        }
        field(13; "Pallet Unit of Measure"; Code[10])
        {
            Caption = 'Unidad palet';
            ToolTip = 'Especifica la unidad de medida del producto que convierte los palets del stock fijo en unidades base.';
            TableRelation = "Unit of Measure";
        }
        field(20; "Def. Safety Weeks High"; Decimal)
        {
            Caption = 'Semanas seguridad T. alta (def.)';
            ToolTip = 'Especifica las semanas de seguridad en temporada alta para los formatos que no las indican.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(21; "Def. Coverage Weeks High"; Decimal)
        {
            Caption = 'Semanas cobertura T. alta (def.)';
            ToolTip = 'Especifica las semanas de cobertura en temporada alta para los formatos que no las indican.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(22; "Def. Safety Weeks Low"; Decimal)
        {
            Caption = 'Semanas seguridad T. baja (def.)';
            ToolTip = 'Especifica las semanas de seguridad en temporada baja para los formatos que no las indican.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(23; "Def. Coverage Weeks Low"; Decimal)
        {
            Caption = 'Semanas cobertura T. baja (def.)';
            ToolTip = 'Especifica las semanas de cobertura en temporada baja para los formatos que no las indican.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(30; "Bulk Item Category"; Code[20])
        {
            Caption = 'Categoría granel';
            ToolTip = 'Especifica la categoría de producto de los graneles. El granel de un producto es el primer componente de su L.M. de ensamblado con esta categoría; el secuenciador agrupa por él.';
            TableRelation = "Item Category";
        }
        field(31; "Seq. Window Weeks"; Integer)
        {
            Caption = 'Ventana secuenciación (semanas)';
            ToolTip = 'Especifica cuántas semanas busca hueco el secuenciador, contadas desde la semana del siguiente día laborable.';
            MinValue = 1;
            MaxValue = 13;
            InitValue = 1;
        }
        field(32; "Seq. Capacity Buffer %"; Decimal)
        {
            Caption = '% capacidad útil';
            ToolTip = 'Especifica qué parte de la jornada se considera productiva. Con 0 se usa 90.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            MaxValue = 100;
            InitValue = 90;
        }
        field(33; "Seq. Allow Block Split"; Boolean)
        {
            Caption = 'Permitir partir bloque';
            ToolTip = 'Especifica si el secuenciador puede meter en un día un formato distinto del que ya tiene la línea, pagando el cambio y la limpieza.';
            InitValue = true;
        }
        field(34; "Seq. Format Change Min."; Decimal)
        {
            Caption = 'Cambio de formato (min)';
            ToolTip = 'Especifica los minutos de un cambio de formato dentro del día. Con 0 se usan 120.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 120;
        }
        field(35; "Seq. Cleaning Min."; Decimal)
        {
            Caption = 'Limpieza (min)';
            ToolTip = 'Especifica los minutos de una limpieza por cambio de granel dentro del día. Con 0 se usan 30.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 30;
        }
        field(40; "Seq. Weight Sales Shortage"; Decimal)
        {
            Caption = 'Peso falta de pedido';
            ToolTip = 'Especifica cuánto sube la prioridad de un producto con pedidos de venta en falta.';
            DecimalPlaces = 0 : 2;
            InitValue = 100;
        }
        field(41; "Seq. Weight Week Deficit"; Decimal)
        {
            Caption = 'Peso déficit de semana';
            ToolTip = 'Especifica cuánto sube la prioridad de un producto con stock proyectado negativo.';
            DecimalPlaces = 0 : 2;
            InitValue = 80;
        }
        field(42; "Seq. Weight Same Bulk"; Decimal)
        {
            Caption = 'Peso agrupar granel';
            ToolTip = 'Especifica el premio por colocar un producto en un día de la línea con el mismo granel.';
            DecimalPlaces = 0 : 2;
            InitValue = 30;
        }
        field(43; "Seq. Weight Line Balance"; Decimal)
        {
            Caption = 'Peso equilibrio de líneas';
            ToolTip = 'Especifica cuánto penaliza colocar en un día de línea ya cargado.';
            DecimalPlaces = 0 : 2;
            InitValue = 20;
        }
        field(44; "Seq. Weight Large Lot"; Decimal)
        {
            Caption = 'Peso lote grande';
            ToolTip = 'Especifica cuánto sube la prioridad por cada 10.000 unidades del lote.';
            DecimalPlaces = 0 : 2;
            InitValue = 10;
        }
        field(45; "Seq. Weight Week Shift"; Decimal)
        {
            Caption = 'Peso desplazar semana';
            ToolTip = 'Especifica cuánto penaliza cada semana que se retrasa la fabricación respecto a la propuesta.';
            DecimalPlaces = 0 : 2;
            InitValue = 15;
        }
        field(46; "Seq. Weight Aggregate"; Decimal)
        {
            Caption = 'Peso agregar mismo producto';
            ToolTip = 'Especifica cuánto sube la prioridad por cada propuesta del mismo producto que se junta en una sola fabricación.';
            DecimalPlaces = 0 : 2;
            InitValue = 25;
        }
        field(50; "Seq. Capacity Day 1 Min."; Decimal)
        {
            Caption = 'Capacidad lunes (min)';
            ToolTip = 'Especifica los minutos de jornada del lunes. Un día laborable extra del calendario con 0 minutos toma la media de lunes a viernes.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 480;
        }
        field(51; "Seq. Capacity Day 2 Min."; Decimal)
        {
            Caption = 'Capacidad martes (min)';
            ToolTip = 'Especifica los minutos de jornada del martes. Un día laborable extra del calendario con 0 minutos toma la media de lunes a viernes.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 480;
        }
        field(52; "Seq. Capacity Day 3 Min."; Decimal)
        {
            Caption = 'Capacidad miércoles (min)';
            ToolTip = 'Especifica los minutos de jornada del miércoles. Un día laborable extra del calendario con 0 minutos toma la media de lunes a viernes.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 480;
        }
        field(53; "Seq. Capacity Day 4 Min."; Decimal)
        {
            Caption = 'Capacidad jueves (min)';
            ToolTip = 'Especifica los minutos de jornada del jueves. Un día laborable extra del calendario con 0 minutos toma la media de lunes a viernes.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 480;
        }
        field(54; "Seq. Capacity Day 5 Min."; Decimal)
        {
            Caption = 'Capacidad viernes (min)';
            ToolTip = 'Especifica los minutos de jornada del viernes. Un día laborable extra del calendario con 0 minutos toma la media de lunes a viernes.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 480;
        }
        field(55; "Seq. Capacity Day 6 Min."; Decimal)
        {
            Caption = 'Capacidad sábado (min)';
            ToolTip = 'Especifica los minutos de jornada del sábado. Un día laborable extra del calendario con 0 minutos toma la media de lunes a viernes.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 0;
        }
        field(56; "Seq. Capacity Day 7 Min."; Decimal)
        {
            Caption = 'Capacidad domingo (min)';
            ToolTip = 'Especifica los minutos de jornada del domingo. Un día laborable extra del calendario con 0 minutos toma la media de lunes a viernes.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 0;
        }
    }

    keys
    {
        key(PK; "Primary Key")
        {
            Clustered = true;
        }
    }

    procedure GetSetup()
    begin
        if not Get() then begin
            Init();
            Insert();
        end;
    end;
}
