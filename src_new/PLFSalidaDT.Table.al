namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Item;

/// <summary>
/// Venta de la distribuidora al mercado por producto y semana, importada de su Excel. La venta
/// propia no se guarda: se lee de los movimientos de producto de BC.
/// </summary>
table 53011 "PLF Salida DT"
{
    Caption = 'Venta de la distribuidora';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "No. Producto"; Code[20])
        {
            Caption = 'Nº producto';
            ToolTip = 'Especifica el producto.';
            TableRelation = Item;
        }
        field(2; Lunes; Date)
        {
            Caption = 'Semana del';
            ToolTip = 'Especifica el lunes de la semana.';
        }
        field(10; Cantidad; Decimal)
        {
            Caption = 'Cantidad';
            ToolTip = 'Especifica las unidades que vendió la distribuidora esa semana, según su Excel.';
            DecimalPlaces = 0 : 5;
        }
    }

    keys
    {
        key(PK; "No. Producto", Lunes)
        {
            Clustered = true;
            SumIndexFields = Cantidad;
        }
    }

    /// <summary>
    /// Suma la cantidad a la venta de la distribuidora del producto en la semana del lunes dado.
    /// </summary>
    procedure Sumar(NoProducto: Code[20]; LunesSemana: Date; CantidadSumar: Decimal)
    begin
        if CantidadSumar = 0 then
            exit;
        if Get(NoProducto, LunesSemana) then begin
            Cantidad += CantidadSumar;
            Modify();
        end else begin
            Init();
            "No. Producto" := NoProducto;
            Lunes := LunesSemana;
            Cantidad := CantidadSumar;
            Insert();
        end;
    end;
}
