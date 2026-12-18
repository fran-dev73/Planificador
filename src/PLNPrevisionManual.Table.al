namespace AntonioNadal.Planificador;

using Microsoft.Inventory.Item;

/// <summary>
/// Previsión manual de una referencia nueva: cantidad anual de AND y de DT y cómo repartirla por
/// semanas (por temporada o como un padrino). Se usa mientras la referencia no tiene historia y
/// después se mezcla con el motor.
/// </summary>
table 52011 "PLN Prevision Manual"
{
    Caption = 'Previsión manual de nuevas';
    DataClassification = CustomerContent;
    LookupPageId = "PLN Previsiones Manuales";
    DrillDownPageId = "PLN Previsiones Manuales";

    fields
    {
        field(1; "No. Producto"; Code[20])
        {
            Caption = 'Nº producto';
            ToolTip = 'Especifica la referencia nueva.';
            TableRelation = Item;
        }
        field(2; Activa; Boolean)
        {
            Caption = 'Activa';
            ToolTip = 'Especifica si la previsión manual está en uso.';
            InitValue = true;
        }
        field(10; "Cantidad Anual AND"; Decimal)
        {
            Caption = 'Cantidad anual AND';
            ToolTip = 'Especifica las unidades al año que se esperan por AND.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(11; "Cantidad Anual DT"; Decimal)
        {
            Caption = 'Cantidad anual DT';
            ToolTip = 'Especifica las unidades al año que se esperan por DT.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(12; Reparto; Enum "PLN Reparto Prevision Manual")
        {
            Caption = 'Reparto';
            ToolTip = 'Especifica cómo se reparte la cantidad anual en las semanas: por temporada (pesos alta y baja) o con la forma de un padrino.';
        }
        field(13; "Peso Alta"; Decimal)
        {
            Caption = 'Peso temporada alta';
            ToolTip = 'Especifica qué parte del año se vende en temporada alta, frente al peso de la baja.';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
        }
        field(14; "Peso Baja"; Decimal)
        {
            Caption = 'Peso temporada baja';
            ToolTip = 'Especifica qué parte del año se vende en temporada baja, frente al peso de la alta.';
            DecimalPlaces = 0 : 4;
            MinValue = 0;
        }
        field(15; "No. Padrino"; Code[20])
        {
            Caption = 'Nº padrino';
            ToolTip = 'Especifica la referencia cuya forma semanal se copia para repartir la cantidad anual.';
            TableRelation = Item;

            trigger OnValidate()
            begin
                if "No. Padrino" <> xRec."No. Padrino" then
                    ClearForma();
            end;
        }
        field(16; Motivo; Text[250])
        {
            Caption = 'Motivo';
            ToolTip = 'Especifica por qué se espera esta cantidad.';
        }
        field(20; "Forma Fijada El"; DateTime)
        {
            Caption = 'Forma fijada el';
            ToolTip = 'Especifica cuándo se copió la forma del padrino. La forma queda fija aunque el padrino cambie.';
            Editable = false;
        }
        field(21; "Forma Ciclos"; Integer)
        {
            Caption = 'Años completos del padrino';
            ToolTip = 'Especifica cuántos años completos de vida tenía el padrino al fijar su forma.';
            Editable = false;
        }
        field(22; "Forma Tendencia Descontada"; Boolean)
        {
            Caption = 'Tendencia descontada';
            ToolTip = 'Especifica si al fijar la forma se descontó el factor de nivel del padrino.';
            Editable = false;
        }
        field(23; "Forma Factor Nivel"; Decimal)
        {
            Caption = 'Factor de nivel del padrino';
            ToolTip = 'Especifica el factor de nivel del padrino que se descontó al fijar la forma.';
            DecimalPlaces = 0 : 4;
            Editable = false;
        }
        field(30; "Creado Por"; Code[50])
        {
            Caption = 'Creado por';
            ToolTip = 'Especifica el usuario que imputó la previsión.';
            Editable = false;
        }
        field(31; "Creado El"; DateTime)
        {
            Caption = 'Creado el';
            ToolTip = 'Especifica cuándo se imputó la previsión.';
            Editable = false;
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
        key(PK; "No. Producto")
        {
            Clustered = true;
        }
    }

    trigger OnInsert()
    begin
        "Creado Por" := CopyStr(UserId(), 1, MaxStrLen("Creado Por"));
        "Creado El" := CurrentDateTime();
    end;

    trigger OnDelete()
    begin
        ClearForma();
    end;

    /// <summary>
    /// Borra la forma de padrino fijada.
    /// </summary>
    procedure ClearForma()
    var
        FormaPadrino: Record "PLN Forma Padrino";
    begin
        FormaPadrino.SetRange("No. Producto", "No. Producto");
        if not FormaPadrino.IsEmpty() then
            FormaPadrino.DeleteAll();
        "Forma Fijada El" := 0DT;
        "Forma Ciclos" := 0;
        "Forma Tendencia Descontada" := false;
        "Forma Factor Nivel" := 0;
    end;
}
