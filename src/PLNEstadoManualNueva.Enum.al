namespace AntonioNadal.Planificador;

/// <summary>
/// Si una referencia nueva tiene previsión manual o, sin ella, la calcula el motor.
/// </summary>
enum 52012 "PLN Estado Manual Nueva"
{
    Extensible = true;

    value(0; None)
    {
        Caption = ' ';
    }
    value(1; WithManual)
    {
        Caption = 'Con previsión manual';
    }
    value(2; Guessed)
    {
        Caption = 'Sin decidir (motor)';
    }
}
