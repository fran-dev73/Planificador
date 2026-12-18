namespace AntonioNadal.Planificador;

using Microsoft.Inventory.Item;

/// <summary>
/// Ajuste del planificador: un factor sobre la previsión de AND y/o DT, para una
/// referencia, familia, formato o todo, durante un rango de semanas ISO. Manda el
/// eje más concreto (referencia, familia, formato, global) y, si se solapan dos
/// del mismo eje, el más reciente.
/// </summary>
table 52013 "PLN Ajuste Prevision"
{
    Caption = 'Ajuste de previsión';
    DataClassification = CustomerContent;
    LookupPageId = "PLN Ajustes Prevision";
    DrillDownPageId = "PLN Ajustes Prevision";

    fields
    {
        field(1; "No. Mov."; Integer)
        {
            Caption = 'Nº mov.';
            ToolTip = 'Especifica el número del ajuste. Entre dos ajustes solapados del mismo eje manda el de número mayor.';
            AutoIncrement = true;
            Editable = false;
        }
        field(2; Eje; Enum "PLN Eje Ajuste Prevision")
        {
            Caption = 'Eje';
            ToolTip = 'Especifica a qué se aplica el ajuste: una referencia, una familia, un formato o todo.';

            trigger OnValidate()
            begin
                if Eje <> Eje::Item then
                    "No. Producto" := '';
                if Eje <> Eje::Family then
                    Familia := '';
                if Eje <> Eje::Format then
                    "Cod. Formato" := '';
            end;
        }
        field(3; "No. Producto"; Code[20])
        {
            Caption = 'Nº producto';
            ToolTip = 'Especifica la referencia ajustada cuando el eje es referencia.';
            TableRelation = Item;
        }
        field(4; Familia; Code[20])
        {
            Caption = 'Familia';
            ToolTip = 'Especifica el tipo de familia ajustado cuando el eje es familia.';
        }
        field(5; "Cod. Formato"; Code[20])
        {
            Caption = 'Cód. formato';
            ToolTip = 'Especifica el formato ajustado cuando el eje es formato.';
            TableRelation = "PLN Formato";
        }
        field(10; "Aplica AND"; Boolean)
        {
            Caption = 'Ajusta AND';
            ToolTip = 'Especifica si el ajuste se aplica a la previsión de AND.';
        }
        field(11; "Factor AND"; Decimal)
        {
            Caption = 'Factor AND';
            ToolTip = 'Especifica por cuánto se multiplica la previsión de AND.';
            DecimalPlaces = 0 : 4;

            trigger OnValidate()
            begin
                ValidateFactor("Factor AND");
            end;
        }
        field(12; "Aplica DT"; Boolean)
        {
            Caption = 'Ajusta DT';
            ToolTip = 'Especifica si el ajuste se aplica a la previsión de DT.';
        }
        field(13; "Factor DT"; Decimal)
        {
            Caption = 'Factor DT';
            ToolTip = 'Especifica por cuánto se multiplica la previsión de DT.';
            DecimalPlaces = 0 : 4;

            trigger OnValidate()
            begin
                ValidateFactor("Factor DT");
            end;
        }
        field(20; "Desde Año"; Integer)
        {
            Caption = 'Desde año';
            ToolTip = 'Especifica el año ISO de la primera semana ajustada.';
        }
        field(21; "Desde Semana"; Integer)
        {
            Caption = 'Desde semana';
            ToolTip = 'Especifica la primera semana ISO ajustada.';
            MinValue = 1;
            MaxValue = 53;
        }
        field(22; "Hasta Año"; Integer)
        {
            Caption = 'Hasta año';
            ToolTip = 'Especifica el año ISO de la última semana ajustada.';
        }
        field(23; "Hasta Semana"; Integer)
        {
            Caption = 'Hasta semana';
            ToolTip = 'Especifica la última semana ISO ajustada.';
            MinValue = 1;
            MaxValue = 53;
        }
        field(30; Activo; Boolean)
        {
            Caption = 'Activo';
            ToolTip = 'Especifica si el ajuste está en uso. Un ajuste anulado se conserva como histórico.';
            InitValue = true;
        }
        field(31; Motivo; Text[250])
        {
            Caption = 'Motivo';
            ToolTip = 'Especifica por qué se ajusta.';
        }
        field(40; "Creado Por"; Code[50])
        {
            Caption = 'Creado por';
            ToolTip = 'Especifica el usuario que creó el ajuste.';
            Editable = false;
        }
        field(41; "Creado El"; DateTime)
        {
            Caption = 'Creado el';
            ToolTip = 'Especifica cuándo se creó el ajuste.';
            Editable = false;
        }
    }

    keys
    {
        key(PK; "No. Mov.")
        {
            Clustered = true;
        }
    }

    trigger OnInsert()
    begin
        "Creado Por" := CopyStr(UserId(), 1, MaxStrLen("Creado Por"));
        "Creado El" := CurrentDateTime();
    end;

    var
        FactorRangoErr: Label 'El factor tiene que ser mayor que 0 y no pasar de %1.', Comment = '%1 = factor máximo';

    local procedure ValidateFactor(Factor: Decimal)
    var
        ConfigPrevision: Record "PLN Config. Prevision";
    begin
        if not ConfigPrevision.Get() then
            ConfigPrevision.Init();
        if (Factor <= 0) or (Factor > ConfigPrevision."Ajuste Factor Max") then
            Error(FactorRangoErr, ConfigPrevision."Ajuste Factor Max");
    end;

    /// <summary>
    /// Clave año·100 + semana de la primera semana del ajuste.
    /// </summary>
    procedure DesdeClave(): Integer
    begin
        exit("Desde Año" * 100 + "Desde Semana");
    end;

    /// <summary>
    /// Clave año·100 + semana de la última semana del ajuste.
    /// </summary>
    procedure HastaClave(): Integer
    begin
        exit("Hasta Año" * 100 + "Hasta Semana");
    end;
}
