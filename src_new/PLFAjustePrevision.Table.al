namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Item;

/// <summary>
/// Ajuste de la previsión de un producto, una familia o todos, durante unas semanas: un factor que
/// multiplica la base o una cantidad anual que la sustituye (productos nuevos). Puede aplicarse a
/// la venta propia, a la de la distribuidora o a las dos. Manda el eje más concreto.
/// </summary>
table 53004 "PLF Ajuste Prevision"
{
    Caption = 'Ajuste de previsión';
    DataClassification = CustomerContent;
    LookupPageId = "PLF Ajustes Prevision";
    DrillDownPageId = "PLF Ajustes Prevision";

    fields
    {
        field(1; "No. Mov."; Integer)
        {
            Caption = 'Nº';
            ToolTip = 'Especifica el número del ajuste. Si dos ajustes del mismo eje coinciden en una semana, manda el de número mayor.';
            AutoIncrement = true;
            Editable = false;
        }
        field(2; Eje; Enum "PLF Eje Ajuste")
        {
            Caption = 'Se aplica a';
            ToolTip = 'Especifica a qué se aplica el ajuste: un producto, una familia o todos los productos.';

            trigger OnValidate()
            begin
                if Eje <> xRec.Eje then
                    Codigo := '';
            end;
        }
        field(3; Codigo; Code[20])
        {
            Caption = 'Código';
            ToolTip = 'Especifica el producto o la familia ajustada. Vacío si el ajuste es de todos los productos.';
            TableRelation = if (Eje = const(Producto)) Item
            else
            if (Eje = const(Familia)) "Familia Producto";

            trigger OnValidate()
            begin
                if Eje = Eje::Todos then
                    TestField(Codigo, '');
            end;
        }
        field(10; "Desde Fecha"; Date)
        {
            Caption = 'Desde la semana del';
            ToolTip = 'Especifica un día de la primera semana ajustada.';

            trigger OnValidate()
            begin
                ComprobarFechas();
            end;
        }
        field(11; "Hasta Fecha"; Date)
        {
            Caption = 'Hasta la semana del';
            ToolTip = 'Especifica un día de la última semana ajustada. Vacío: sin fin.';

            trigger OnValidate()
            begin
                ComprobarFechas();
            end;
        }
        field(20; "Aplica Propia"; Boolean)
        {
            Caption = 'Ajusta venta propia';
            ToolTip = 'Especifica si el ajuste cambia la previsión de la venta propia.';
            InitValue = true;
        }
        field(21; "Aplica DT"; Boolean)
        {
            Caption = 'Ajusta distribuidora';
            ToolTip = 'Especifica si el ajuste cambia la previsión de la venta de la distribuidora.';
        }
        field(30; Factor; Decimal)
        {
            Caption = 'Multiplicar por';
            ToolTip = 'Especifica por cuánto se multiplica la previsión. Por ejemplo, 1,2 sube un 20 % y 0,8 la baja un 20 %.';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
            InitValue = 1;
        }
        field(31; "Cantidad Anual"; Decimal)
        {
            Caption = 'Cantidad anual';
            ToolTip = 'Especifica una venta anual que sustituye la previsión calculada, repartida por semanas como el resto de productos del grupo. Sirve para productos nuevos sin historia.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(40; Motivo; Text[100])
        {
            Caption = 'Motivo';
            ToolTip = 'Especifica por qué se ajusta la previsión.';
        }
    }

    keys
    {
        key(PK; "No. Mov.")
        {
            Clustered = true;
        }
        key(Eje; Eje, Codigo) { }
    }

    /// <summary>
    /// Busca en este registro (normalmente temporal, con todos los ajustes cargados) el ajuste que
    /// manda en la semana del lunes dado para el producto y el lado (venta propia o distribuidora):
    /// el del eje más concreto (producto, familia, todos) cuya vigencia cubre la semana y, dentro
    /// del mismo eje, el de número mayor. Lo deja en el registro.
    /// </summary>
    procedure BuscarVigente(NoProducto: Code[20]; Familia: Code[20]; Lunes: Date; EsDT: Boolean): Boolean
    begin
        if BuscarEnEje(Eje::Producto, NoProducto, Lunes, EsDT) then
            exit(true);
        if (Familia <> '') and BuscarEnEje(Eje::Familia, Familia, Lunes, EsDT) then
            exit(true);
        exit(BuscarEnEje(Eje::Todos, '', Lunes, EsDT));
    end;

    local procedure ComprobarFechas()
    var
        HastaAntesErr: Label 'La semana hasta no puede ser anterior a la semana desde.';
    begin
        if ("Hasta Fecha" <> 0D) and ("Hasta Fecha" < "Desde Fecha") then
            Error(HastaAntesErr);
    end;

    local procedure BuscarEnEje(EjeBuscado: Enum "PLF Eje Ajuste"; CodigoBuscado: Code[20]; Lunes: Date; EsDT: Boolean): Boolean
    begin
        Reset();
        SetCurrentKey(Eje, Codigo);
        SetRange(Eje, EjeBuscado);
        SetRange(Codigo, CodigoBuscado);
        if EsDT then
            SetRange("Aplica DT", true)
        else
            SetRange("Aplica Propia", true);
        SetFilter("Desde Fecha", '..%1', Lunes + 6);
        SetFilter("Hasta Fecha", '%1|%2..', 0D, Lunes);
        exit(FindLast());
    end;
}
