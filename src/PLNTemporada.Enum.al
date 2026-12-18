namespace AntonioNadal.Planificador;

/// <summary>
/// Temporada alta o baja de una semana.
/// </summary>
enum 52000 "PLN Temporada"
{
    Extensible = true;

    value(0; Low)
    {
        Caption = 'Baja';
    }
    value(1; High)
    {
        Caption = 'Alta';
    }
}
