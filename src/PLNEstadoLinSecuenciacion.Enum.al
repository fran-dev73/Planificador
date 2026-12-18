namespace AntonioNadal.Planificador;

/// <summary>
/// Resultado de cada línea de la propuesta de secuenciación: colocada o el motivo por el que no
/// cabe.
/// </summary>
enum 52002 "PLN Estado Lin. Secuenciacion"
{
    Extensible = true;

    value(0; Placed)
    {
        Caption = 'Colocada';
    }
    value(1; "No Compatible Line")
    {
        Caption = 'Formato sin línea';
    }
    value(2; "No Speed")
    {
        Caption = 'Formato sin velocidad';
    }
    value(3; "No Capacity")
    {
        Caption = 'Sin hueco con capacidad';
    }
}
