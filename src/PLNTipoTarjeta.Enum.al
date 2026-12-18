namespace AntonioNadal.Planificador;

/// <summary>
/// Qué es una tarjeta del tablero: pedido de ensamblado, propuesta de secuenciación o necesidad del
/// MPS sin día.
/// </summary>
enum 52014 "PLN Tipo Tarjeta"
{
    Extensible = true;

    value(0; AssemblyOrder)
    {
        Caption = 'Pedido de ensamblado';
    }
    value(1; Proposal)
    {
        Caption = 'Propuesta de secuenciación';
    }
    value(2; Need)
    {
        Caption = 'Necesidad MPS';
    }
}
