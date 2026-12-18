namespace AntonioNadal.Planificador;

/// <summary>
/// Cómo se vende una referencia: regular, intermitente, nueva o en declive.
/// </summary>
enum 52008 "PLN Patron Demanda"
{
    Extensible = true;

    value(0; None)
    {
        Caption = ' ';
    }
    value(1; Regular)
    {
        Caption = 'Regular';
    }
    value(2; Intermittent)
    {
        Caption = 'Intermitente';
    }
    value(3; New)
    {
        Caption = 'Nueva';
    }
    value(4; Declining)
    {
        Caption = 'En declive';
    }
}
