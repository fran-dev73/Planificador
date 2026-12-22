namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Assembly.Document;
using Microsoft.Projects.Resources.Resource;

/// <summary>
/// Formato de embotellado: en qué línea se hace y a qué velocidad, y sus semanas de seguridad y
/// de cobertura, fabricaciones al año y límite de bajo pedido. Se asigna a mano en el producto.
/// </summary>
table 53001 "PLF Formato"
{
    Caption = 'Formato';
    DataClassification = CustomerContent;
    LookupPageId = "PLF Formatos";
    DrillDownPageId = "PLF Formatos";

    fields
    {
        field(1; Codigo; Code[20])
        {
            Caption = 'Código';
            ToolTip = 'Especifica el código del formato.';
            NotBlank = true;
        }
        field(2; Descripcion; Text[100])
        {
            Caption = 'Descripción';
            ToolTip = 'Especifica la descripción del formato.';
        }
        field(10; Linea; Code[20])
        {
            Caption = 'Línea';
            ToolTip = 'Especifica la línea de embotellado (recurso de tipo máquina) donde se hace el formato.';
            TableRelation = Resource where(Type = const(Machine));

            trigger OnValidate()
            var
                CabEnsamblado: Record "Assembly Header";
                LineaLargaErr: Label 'El código de la línea %1 tiene más de %2 caracteres y no cabe en la línea de fabricación del pedido de ensamblado.', Comment = '%1 = código del recurso, %2 = longitud máxima';
            begin
                if StrLen(Linea) > MaxStrLen(CabEnsamblado."Linea Fabricacion") then
                    Error(LineaLargaErr, Linea, MaxStrLen(CabEnsamblado."Linea Fabricacion"));
            end;
        }
        field(11; "Botellas Hora"; Decimal)
        {
            Caption = 'Botellas por hora';
            ToolTip = 'Especifica cuántas unidades por hora embotella la línea en este formato. Da los minutos que ocupa cada fabricación.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(20; "Sem. Seguridad Alta"; Decimal)
        {
            Caption = 'Stock de seguridad en temporada alta (semanas)';
            ToolTip = 'Especifica cuántas semanas de venta se quieren siempre en stock en temporada alta. Con 0 se usa el valor de la configuración.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(21; "Sem. Seguridad Baja"; Decimal)
        {
            Caption = 'Stock de seguridad en temporada baja (semanas)';
            ToolTip = 'Especifica cuántas semanas de venta se quieren siempre en stock en temporada baja. Con 0 se usa el valor de la configuración.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(22; "Sem. Cobertura Alta"; Decimal)
        {
            Caption = 'Fabricar para (semanas) en temporada alta';
            ToolTip = 'Especifica para cuántas semanas de venta se fabrica cada vez en temporada alta. Con 0 se usa el valor de la configuración.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(23; "Sem. Cobertura Baja"; Decimal)
        {
            Caption = 'Fabricar para (semanas) en temporada baja';
            ToolTip = 'Especifica para cuántas semanas de venta se fabrica cada vez en temporada baja. Con 0 se usa el valor de la configuración.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(30; "Fabricaciones Anuales"; Integer)
        {
            Caption = 'Fabricaciones al año';
            ToolTip = 'Especifica cuántas veces al año se quiere fabricar un producto del formato. La fabricación mínima es la previsión anual entre este número.';
            MinValue = 0;
        }
        field(31; "Limite Bajo Pedido"; Decimal)
        {
            Caption = 'Límite de bajo pedido';
            ToolTip = 'Especifica la previsión anual por debajo de la cual un producto del formato se fabrica solo bajo pedido de venta, si su acción de bajo pedido es automática.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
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
        fieldgroup(DropDown; Codigo, Descripcion, Linea) { }
    }
}
