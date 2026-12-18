namespace AntonioNadal.Planificador;

/// <summary>
/// Si un producto se fabrica bajo pedido (solo lo que piden los pedidos de venta): automático según
/// su previsión anual, siempre o nunca.
/// </summary>
enum 52001 "PLN Accion Bajo Pedido"
{
    Extensible = true;

    value(0; Automatico)
    {
        Caption = 'Automático';
    }
    value(1; Forzado)
    {
        Caption = 'Forzar bajo pedido';
    }
    value(2; Excluido)
    {
        Caption = 'Excluir de bajo pedido';
    }
}
