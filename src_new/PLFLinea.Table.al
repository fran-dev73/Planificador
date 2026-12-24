namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Assembly.Document;

/// <summary>
/// Línea de embotellado. BC no tiene esta información, así que se da de alta aquí. Su código es el
/// que se pone en la línea de fabricación del pedido de ensamblado. Los minutos de cada día son
/// comunes a todas las líneas y están en la configuración.
/// </summary>
table 53012 "PLF Linea"
{
    Caption = 'Línea de embotellado';
    DataClassification = CustomerContent;
    LookupPageId = "PLF Lineas";
    DrillDownPageId = "PLF Lineas";

    fields
    {
        field(1; Codigo; Code[20])
        {
            Caption = 'Código';
            ToolTip = 'Especifica el código de la línea. Es el que se pone en la línea de fabricación del pedido de ensamblado, así que no puede ser más largo que ese campo.';
            NotBlank = true;
        }
        field(2; Descripcion; Text[100])
        {
            Caption = 'Descripción';
            ToolTip = 'Especifica la descripción de la línea.';
        }
        field(20; Bloqueada; Boolean)
        {
            Caption = 'Bloqueada';
            ToolTip = 'Especifica si la línea no se usa: no sale en el tablero ni se le asignan fabricaciones.';
        }
    }

    keys
    {
        key(PK; Codigo)
        {
            Clustered = true;
        }
    }

    fieldgroups
    {
        fieldgroup(DropDown; Codigo, Descripcion) { }
    }

    trigger OnInsert()
    begin
        ComprobarLongitudCodigo();
    end;

    trigger OnRename()
    begin
        ComprobarLongitudCodigo();
    end;

    local procedure ComprobarLongitudCodigo()
    var
        CabEnsamblado: Record "Assembly Header";
        CodigoLargoErr: Label 'El código de la línea %1 tiene más de %2 caracteres y no cabe en la línea de fabricación del pedido de ensamblado.', Comment = '%1 = código de la línea, %2 = longitud máxima';
    begin
        if StrLen(Codigo) > MaxStrLen(CabEnsamblado."Linea Fabricacion") then
            Error(CodigoLargoErr, Codigo, MaxStrLen(CabEnsamblado."Linea Fabricacion"));
    end;
}
