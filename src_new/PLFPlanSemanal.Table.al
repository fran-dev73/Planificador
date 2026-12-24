namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Item;

/// <summary>
/// Plan de fabricación (MPS) por producto y semana: previsión, lo que ya está en pedidos de
/// ensamblado (imputada), lo que propone el plan, lo que cuenta (efectiva) y el stock proyectado.
/// Se guarda para las pantallas y la secuenciación; el cálculo la usa también como temporal.
/// </summary>
table 53005 "PLF Plan Semanal"
{
    Caption = 'Plan semanal';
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
        field(10; Temporada; Enum "PLF Temporada")
        {
            Caption = 'Temporada';
            ToolTip = 'Especifica la temporada de la semana.';
        }
        field(11; Politica; Enum "PLF Politica Plan")
        {
            Caption = 'Regla';
            ToolTip = 'Especifica la regla que decide la propuesta del producto: cobertura, stock fijo, bajo pedido o se compra.';
        }
        field(20; Prevision; Decimal)
        {
            Caption = 'Previsión';
            ToolTip = 'Especifica la venta prevista de la semana.';
            DecimalPlaces = 0 : 2;
        }
        field(21; "Existencias Inicio"; Decimal)
        {
            Caption = 'Stock al empezar';
            ToolTip = 'Especifica el stock previsto al empezar la semana.';
            DecimalPlaces = 0 : 2;
        }
        field(22; Imputada; Decimal)
        {
            Caption = 'En pedidos de ensamblado';
            ToolTip = 'Especifica lo que queda por fabricar de los pedidos de ensamblado abiertos que vencen en la semana.';
            DecimalPlaces = 0 : 2;
        }
        field(23; Propuesta; Decimal)
        {
            Caption = 'Propuesta';
            ToolTip = 'Especifica lo que el plan propone fabricar en la semana.';
            DecimalPlaces = 0 : 2;
        }
        field(24; Efectiva; Decimal)
        {
            Caption = 'Fabricación que cuenta';
            ToolTip = 'Especifica la fabricación con que se calcula el stock: la de los pedidos de ensamblado si la semana los tiene; si no, la propuesta.';
            DecimalPlaces = 0 : 2;
        }
        field(25; "Existencias Final"; Decimal)
        {
            Caption = 'Stock al acabar';
            ToolTip = 'Especifica el stock previsto al acabar la semana: stock al empezar más la fabricación que cuenta menos la previsión.';
            DecimalPlaces = 0 : 2;
        }
        field(26; "Imputada Posterior"; Decimal)
        {
            Caption = 'En pedidos posteriores';
            ToolTip = 'Especifica lo que hay en pedidos de ensamblado creados para esta semana, o una anterior, que vencen más tarde. Cuenta para el stock en la semana de su vencimiento; aquí solo evita proponer dos veces lo mismo.';
            DecimalPlaces = 0 : 2;
        }
        field(30; "Propuesta Cancelada"; Boolean)
        {
            Caption = 'Propuesta cancelada';
            ToolTip = 'Especifica si el planificador ha cancelado la propuesta de la semana. Se respeta al recalcular.';
        }
        field(31; "Detalle Propuesta"; Text[500])
        {
            Caption = 'Por qué esta propuesta';
            ToolTip = 'Especifica la regla y las cantidades que han decidido la propuesta de la semana.';
        }
        field(40; "Descripcion Producto"; Text[100])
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
        key(PK; "No. Producto", Lunes)
        {
            Clustered = true;
        }
        key(Semana; Lunes, "No. Producto") { }
    }
}
