namespace AntonioNadal.Planificador;

/// <summary>
/// Quién creó el pedido de ensamblado: el planificador o una persona a mano.
/// </summary>
enum 52013 "PLN Origen Fabricacion"
{
    Extensible = true;

    value(0; Manual)
    {
        Caption = 'Forzada (manual)';
    }
    value(1; Planner)
    {
        Caption = 'Planificador';
    }
}
