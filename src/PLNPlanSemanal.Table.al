namespace ProyectoVictor.MPS;

using Microsoft.Inventory.Item;

table 52003 "PVR Plan Semanal"
{
    Caption = 'Plan semanal MPS';
    DataClassification = CustomerContent;
    LookupPageId = "PVR Plan Semanal";
    DrillDownPageId = "PVR Plan Semanal";

    fields
    {
        field(1; "Item No."; Code[20])
        {
            Caption = 'Nº producto';
            ToolTip = 'Especifica el producto planificado.';
            TableRelation = Item;
        }
        field(2; Year; Integer)
        {
            Caption = 'Año';
            ToolTip = 'Especifica el año ISO de la semana.';
        }
        field(3; "Week No."; Integer)
        {
            Caption = 'Semana';
            ToolTip = 'Especifica el número de semana ISO.';
        }
        field(4; "Week Start Date"; Date)
        {
            Caption = 'Lunes de la semana';
            ToolTip = 'Especifica el lunes de la semana.';
        }
        field(10; Forecast; Decimal)
        {
            Caption = 'Previsión';
            ToolTip = 'Especifica la previsión de la semana en unidades base. Si la semana no tiene previsión, se usa la misma semana de hasta tres años antes.';
            DecimalPlaces = 0 : 2;
        }
        field(11; Season; Enum "PVR Temporada")
        {
            Caption = 'Temporada';
            ToolTip = 'Especifica la temporada de la semana, que decide las semanas de seguridad y cobertura.';
        }
        field(12; "Has Imputed Production"; Boolean)
        {
            Caption = 'Tiene FI';
            ToolTip = 'Especifica si la semana tiene pedidos de ensamblado abiertos (fabricación imputada).';
        }
        field(13; "Imputed Qty."; Decimal)
        {
            Caption = 'Fabricación imputada';
            ToolTip = 'Especifica la cantidad pendiente, en unidades base, de los pedidos de ensamblado abiertos que empiezan en la semana.';
            DecimalPlaces = 0 : 2;
        }
        field(14; "Imputed Cancels Previous"; Boolean)
        {
            Caption = 'FI cancela anteriores';
            ToolTip = 'Especifica si al menos un pedido de ensamblado de la semana cancela las propuestas de las semanas anteriores.';
        }
        field(15; "Proposal Cancelled"; Boolean)
        {
            Caption = 'Propuesta cancelada';
            ToolTip = 'Especifica si el planificador canceló la propuesta de la semana. No se vuelve a proponer hasta que se restaure.';
        }
        field(20; "Proposed Qty."; Decimal)
        {
            Caption = 'Fabricación propuesta';
            ToolTip = 'Especifica la fabricación propuesta por el MPS para la semana, en unidades base.';
            DecimalPlaces = 0 : 2;
        }
        field(21; "Effective Qty."; Decimal)
        {
            Caption = 'Fabricación efectiva';
            ToolTip = 'Especifica la fabricación con la que se proyecta el stock: la imputada si la semana tiene pedidos de ensamblado; si no, la propuesta.';
            DecimalPlaces = 0 : 2;
        }
        field(22; "Projected Start Stock"; Decimal)
        {
            Caption = 'Stock proyectado inicio';
            ToolTip = 'Especifica el stock proyectado al inicio de la semana, en unidades base.';
            DecimalPlaces = 0 : 2;
        }
        field(23; "Make-to-Order"; Boolean)
        {
            Caption = 'Bajo pedido';
            ToolTip = 'Especifica si en este cálculo se aplicó al producto la política de bajo pedido.';
        }
        field(24; "Fixed Stock"; Boolean)
        {
            Caption = 'Stock fijo';
            ToolTip = 'Especifica si en este cálculo se aplicó al producto la política de stock fijo.';
        }
        field(25; Purchased; Boolean)
        {
            Caption = 'Se compra';
            ToolTip = 'Especifica si el producto se compra, por lo que no se propone fabricarlo.';
        }
        field(26; "Minimum Lot"; Decimal)
        {
            Caption = 'Lote mínimo';
            ToolTip = 'Especifica el lote mínimo aplicado: la previsión anual entre las fabricaciones anuales del formato.';
            DecimalPlaces = 0 : 2;
        }
        field(30; "Last Calculated"; DateTime)
        {
            Caption = 'Calculado el';
            ToolTip = 'Especifica cuándo se calculó la semana por última vez.';
        }
    }

    keys
    {
        key(PK; "Item No.", Year, "Week No.")
        {
            Clustered = true;
        }
        key(WeekStart; "Week Start Date")
        {
        }
    }

    procedure WeekKey(): Integer
    begin
        exit(Year * 100 + "Week No.");
    end;
}
