namespace AntonioNadal.Planificador;

using Microsoft.Inventory.Item;

/// <summary>
/// Historia de ventas (salidas) por producto y semana, de AND y de DT. Es la base de la previsión.
/// AND se calcula de los movimientos de BC; DT se importa del Excel de la distribuidora.
/// </summary>
table 52007 "PLN Salida Semanal"
{
    Caption = 'Salida semanal';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "No. Producto"; Code[20])
        {
            Caption = 'Nº producto';
            ToolTip = 'Especifica el producto de AND.';
            TableRelation = Item;
        }
        field(2; Anio; Integer)
        {
            Caption = 'Año';
            ToolTip = 'Especifica el año ISO de la semana.';
        }
        field(3; Semana; Integer)
        {
            Caption = 'Semana';
            ToolTip = 'Especifica la semana ISO (de lunes a domingo), como en el plan y la previsión.';
        }
        field(10; "Cantidad AND"; Decimal)
        {
            Caption = 'Salidas AND';
            ToolTip = 'Especifica las unidades que salieron por AND: ventas menos devoluciones, sin las ventas a la distribuidora.';
            DecimalPlaces = 0 : 5;
        }
        field(11; "Cantidad DT"; Decimal)
        {
            Caption = 'Salidas DT';
            ToolTip = 'Especifica las unidades que vendió la distribuidora, según su histórico importado.';
            DecimalPlaces = 0 : 5;
        }
        field(20; "Descripcion Producto"; Text[100])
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
        key(PK; "No. Producto", Anio, Semana)
        {
            Clustered = true;
        }
        key(Semana; Anio, Semana)
        {
        }
    }
}
