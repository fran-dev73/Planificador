namespace AntonioNadal.Planificador;

using Microsoft.Inventory.Item;

/// <summary>
/// Previsión de demanda por producto y semana: el cálculo (espejo y motor), el ajuste del
/// planificador y la «Previsión total», que es la cifra que usa el MPS.
/// </summary>
table 52009 "PLN Prevision Semanal"
{
    Caption = 'Previsión semanal';
    DataClassification = CustomerContent;
    LookupPageId = "PLN Previsiones Semanales";
    DrillDownPageId = "PLN Previsiones Semanales";

    fields
    {
        field(1; "No. Producto"; Code[20])
        {
            Caption = 'Nº producto';
            ToolTip = 'Especifica el producto.';
            TableRelation = Item;
        }
        field(2; Anio; Integer)
        {
            Caption = 'Año';
            ToolTip = 'Especifica el año ISO.';
        }
        field(3; Semana; Integer)
        {
            Caption = 'Semana';
            ToolTip = 'Especifica la semana ISO.';
        }
        field(4; "Lunes Semana"; Date)
        {
            Caption = 'Lunes de la semana';
            ToolTip = 'Especifica el lunes de la semana ISO.';
        }
        field(10; "Espejo AND"; Decimal)
        {
            Caption = 'Espejo AND';
            ToolTip = 'Especifica lo que salió por AND en la misma semana del año anterior.';
            DecimalPlaces = 0 : 2;
        }
        field(11; "Espejo DT"; Decimal)
        {
            Caption = 'Espejo DT';
            ToolTip = 'Especifica lo que vendió la distribuidora en la misma semana del año anterior.';
            DecimalPlaces = 0 : 2;
        }
        field(12; "Metodo Espejo AND"; Enum "PLN Metodo Celda Prevision")
        {
            Caption = 'Método espejo AND';
            ToolTip = 'Especifica cómo se obtuvo el espejo de AND.';
        }
        field(13; "Metodo Espejo DT"; Enum "PLN Metodo Celda Prevision")
        {
            Caption = 'Método espejo DT';
            ToolTip = 'Especifica cómo se obtuvo el espejo de DT.';
        }
        field(14; "Espejo Calculado El"; DateTime)
        {
            Caption = 'Espejo calculado el';
            ToolTip = 'Especifica cuándo se calculó el espejo de la semana.';
        }
        field(20; "Base AND"; Decimal)
        {
            Caption = 'Base motor AND';
            ToolTip = 'Especifica la previsión de AND del método de la referencia (motor, espejo o previsión manual).';
            DecimalPlaces = 0 : 2;
        }
        field(21; "Base DT"; Decimal)
        {
            Caption = 'Base motor DT';
            ToolTip = 'Especifica la previsión de DT del método de la referencia (motor, espejo o previsión manual).';
            DecimalPlaces = 0 : 2;
        }
        field(22; "Metodo Base AND"; Enum "PLN Metodo Celda Prevision")
        {
            Caption = 'Método base AND';
            ToolTip = 'Especifica cómo se obtuvo la base de AND.';
        }
        field(23; "Metodo Base DT"; Enum "PLN Metodo Celda Prevision")
        {
            Caption = 'Método base DT';
            ToolTip = 'Especifica cómo se obtuvo la base de DT.';
        }
        field(24; "Tiene Base"; Boolean)
        {
            Caption = 'Tiene base del motor';
            ToolTip = 'Especifica si el motor ha calculado la semana. Sin base la previsión es 0.';
        }
        field(25; "Base Calculada El"; DateTime)
        {
            Caption = 'Base calculada el';
            ToolTip = 'Especifica cuándo calculó el motor la semana.';
        }
        field(30; "Factor AND"; Decimal)
        {
            Caption = 'Factor ajuste AND';
            ToolTip = 'Especifica el factor del ajuste del planificador que se aplica a AND. Con 0 no hay ajuste.';
            DecimalPlaces = 0 : 4;
        }
        field(31; "Factor DT"; Decimal)
        {
            Caption = 'Factor ajuste DT';
            ToolTip = 'Especifica el factor del ajuste del planificador que se aplica a DT. Con 0 no hay ajuste.';
            DecimalPlaces = 0 : 4;
        }
        field(32; "Ajuste AND"; Integer)
        {
            Caption = 'Nº ajuste AND';
            ToolTip = 'Especifica el ajuste que manda en AND.';
            TableRelation = "PLN Ajuste Prevision";
        }
        field(33; "Ajuste DT"; Integer)
        {
            Caption = 'Nº ajuste DT';
            ToolTip = 'Especifica el ajuste que manda en DT.';
            TableRelation = "PLN Ajuste Prevision";
        }
        field(41; "Final AND"; Decimal)
        {
            Caption = 'Previsión AND';
            ToolTip = 'Especifica la previsión de AND: la base del motor por el factor de ajuste.';
            DecimalPlaces = 0 : 2;
        }
        field(42; "Final DT"; Decimal)
        {
            Caption = 'Previsión DT';
            ToolTip = 'Especifica la previsión de DT: la base del motor por el factor de ajuste.';
            DecimalPlaces = 0 : 2;
        }
        field(43; "Final Total"; Decimal)
        {
            Caption = 'Previsión total';
            ToolTip = 'Especifica la previsión total (AND + DT) que lee el MPS.';
            DecimalPlaces = 0 : 2;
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
        key(PK; "No. Producto", Anio, Semana)
        {
            Clustered = true;
        }
        key(Semana; Anio, Semana)
        {
        }
    }
}
