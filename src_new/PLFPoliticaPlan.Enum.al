namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Regla que decide la propuesta del plan de un producto.
/// </summary>
enum 53007 "PLF Politica Plan"
{
    Extensible = false;

    value(0; Cobertura)
    {
        Caption = 'Cobertura';
    }

    value(1; "Stock fijo")
    {
        Caption = 'Stock fijo';
    }

    value(2; "Bajo pedido")
    {
        Caption = 'Bajo pedido';
    }

    value(3; Compra)
    {
        Caption = 'Se compra';
    }
}
