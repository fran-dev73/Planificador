namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Cómo trata el plan un producto respecto a fabricar bajo pedido de venta.
/// </summary>
enum 53001 "PLF Accion Bajo Pedido"
{
    Extensible = false;

    value(0; Automatica)
    {
        Caption = 'Automática';
    }

    value(1; Forzada)
    {
        Caption = 'Forzada';
    }

    value(2; Excluida)
    {
        Caption = 'Excluida';
    }
}
