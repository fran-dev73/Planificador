namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Qué es una fabricación: un pedido de ensamblado, una propuesta de la secuenciación o lo pendiente del plan aún sin día.
/// </summary>
enum 53002 "PLF Tipo Fabricacion"
{
    Extensible = false;

    value(0; Pedido)
    {
        Caption = 'Pedido de ensamblado';
    }

    value(1; Propuesta)
    {
        Caption = 'Propuesta';
    }

    value(2; Pendiente)
    {
        Caption = 'Pendiente del plan';
    }
}
