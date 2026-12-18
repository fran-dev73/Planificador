namespace AntonioNadal.Planificador;

/// <summary>
/// Forma semanal de un padrino (una referencia parecida con historia) copiada en una referencia
/// nueva, para repartir su previsión manual por semanas.
/// </summary>
table 52015 "PLN Forma Padrino"
{
    Caption = 'Forma del padrino';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "No. Producto"; Code[20])
        {
            Caption = 'Nº producto';
            ToolTip = 'Especifica la referencia nueva que usa la forma.';
            TableRelation = "PLN Prevision Manual";
        }
        field(2; Clave; Code[5])
        {
            Caption = 'Clave';
            ToolTip = 'Especifica la clave del perfil: wN es la semana N y pK la semana a K semanas de la de Semana Santa.';
        }
        field(10; Peso; Decimal)
        {
            Caption = 'Peso';
            ToolTip = 'Especifica el peso de la clave en la forma.';
            DecimalPlaces = 0 : 10;
        }
    }

    keys
    {
        key(PK; "No. Producto", Clave)
        {
            Clustered = true;
        }
    }
}
