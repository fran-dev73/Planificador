namespace AntonioNadal.Planificador;

using Microsoft.Inventory.Item;

/// <summary>
/// Plan semanal del MPS: por producto y semana, la previsión, los pedidos de ensamblado abiertos,
/// el stock proyectado y lo que propone fabricar. Lo rellena Gestión plan MPS.
/// </summary>
table 52003 "PLN Plan Semanal"
{
    Caption = 'Plan semanal MPS';
    DataClassification = CustomerContent;
    LookupPageId = "PLN Plan Semanal";
    DrillDownPageId = "PLN Plan Semanal";

    fields
    {
        field(1; "No. Producto"; Code[20])
        {
            Caption = 'Nº producto';
            ToolTip = 'Especifica el producto planificado.';
            TableRelation = Item;
        }
        field(2; "Anio"; Integer)
        {
            Caption = 'Año';
            ToolTip = 'Especifica el año ISO de la semana.';
        }
        field(3; "Semana"; Integer)
        {
            Caption = 'Semana';
            ToolTip = 'Especifica el número de semana ISO.';
        }
        field(4; "Lunes Semana"; Date)
        {
            Caption = 'Lunes de la semana';
            ToolTip = 'Especifica el lunes de la semana.';
        }
        field(10; "Prevision"; Decimal)
        {
            Caption = 'Previsión';
            ToolTip = 'Especifica la previsión de la semana en unidades base. Si la semana no tiene previsión, se usa la misma semana de hasta tres años antes.';
            DecimalPlaces = 0 : 2;
        }
        field(11; "Temporada"; Enum "PLN Temporada")
        {
            Caption = 'Temporada';
            ToolTip = 'Especifica la temporada de la semana, que decide las semanas de seguridad y cobertura.';
        }
        field(12; "Tiene FI"; Boolean)
        {
            Caption = 'Tiene FI';
            ToolTip = 'Especifica si la semana tiene pedidos de ensamblado abiertos (fabricación imputada).';
        }
        field(13; "Fab. Imputada"; Decimal)
        {
            Caption = 'Fabricación imputada';
            ToolTip = 'Especifica la cantidad pendiente, en unidades base, de los pedidos de ensamblado abiertos que empiezan en la semana.';
            DecimalPlaces = 0 : 2;
        }
        field(14; "FI Cancela Anteriores"; Boolean)
        {
            Caption = 'FI cancela anteriores';
            ToolTip = 'Especifica si al menos un pedido de ensamblado de la semana cancela las propuestas de las semanas anteriores.';
        }
        field(15; "Propuesta Cancelada"; Boolean)
        {
            Caption = 'Propuesta cancelada';
            ToolTip = 'Especifica si el planificador canceló la propuesta de la semana. No se vuelve a proponer hasta que se restaure.';
        }
        field(20; "Fab. Propuesta"; Decimal)
        {
            Caption = 'Fabricación propuesta';
            ToolTip = 'Especifica la fabricación propuesta por el MPS para la semana, en unidades base.';
            DecimalPlaces = 0 : 2;
        }
        field(21; "Fab. Efectiva"; Decimal)
        {
            Caption = 'Fabricación efectiva';
            ToolTip = 'Especifica la fabricación con la que se proyecta el stock: la imputada si la semana tiene pedidos de ensamblado; si no, la propuesta.';
            DecimalPlaces = 0 : 2;
        }
        field(22; "Stock Proyectado Inicio"; Decimal)
        {
            Caption = 'Stock proyectado inicio';
            ToolTip = 'Especifica el stock proyectado al inicio de la semana, en unidades base.';
            DecimalPlaces = 0 : 2;
        }
        field(23; "Bajo Pedido"; Boolean)
        {
            Caption = 'Bajo pedido';
            ToolTip = 'Especifica si en este cálculo se aplicó al producto la política de bajo pedido.';
        }
        field(24; "Stock Fijo"; Boolean)
        {
            Caption = 'Stock fijo';
            ToolTip = 'Especifica si en este cálculo se aplicó al producto la política de stock fijo.';
        }
        field(25; "Se Compra"; Boolean)
        {
            Caption = 'Se compra';
            ToolTip = 'Especifica si el producto se compra, por lo que no se propone fabricarlo.';
        }
        field(26; "Lote Minimo"; Decimal)
        {
            Caption = 'Lote mínimo';
            ToolTip = 'Especifica el lote mínimo aplicado: la previsión anual entre las fabricaciones anuales del formato.';
            DecimalPlaces = 0 : 2;
        }
        field(30; "Calculado El"; DateTime)
        {
            Caption = 'Calculado el';
            ToolTip = 'Especifica cuándo se calculó la semana por última vez.';
        }
    }

    keys
    {
        key(PK; "No. Producto", "Anio", "Semana")
        {
            Clustered = true;
        }
        key(WeekStart; "Lunes Semana")
        {
        }
    }

    procedure WeekKey(): Integer
    begin
        exit("Anio" * 100 + "Semana");
    end;
}
