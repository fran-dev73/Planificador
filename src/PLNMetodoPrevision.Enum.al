namespace AntonioNadal.Planificador;

/// <summary>
/// Método de previsión fijado a mano a una referencia: espejo o motor.
/// </summary>
enum 52003 "PLN Metodo Prevision"
{
    Extensible = true;

    value(0; None)
    {
        Caption = ' ';
    }
    value(1; Mirror)
    {
        Caption = 'Espejo';
    }
    value(2; Engine)
    {
        Caption = 'Motor';
    }
}
