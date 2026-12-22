namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Quién decidió un pedido de ensamblado: un usuario (manual) o el planificador.
/// </summary>
enum 53004 "PLF Origen Fabricacion"
{
    Extensible = false;

    value(0; Manual)
    {
        Caption = 'Manual';
    }

    value(1; Planificador)
    {
        Caption = 'Planificador';
    }
}
