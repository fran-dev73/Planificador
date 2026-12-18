namespace AntonioNadal.Planificador;

/// <summary>
/// Con qué periodo se mide la cuota DT: el último año (móvil) o toda la historia de la referencia
/// (existencia).
/// </summary>
enum 52011 "PLN Ventana Cuota DT"
{
    Extensible = true;

    value(0; Moving)
    {
        Caption = 'Móvil';
    }
    value(1; Existence)
    {
        Caption = 'Existencia';
    }
}
