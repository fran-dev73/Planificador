namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Qué fecha de la línea de venta marca para cuándo tiene que estar fabricado lo que falta.
/// </summary>
enum 53013 "PLF Fecha Pedido Venta"
{
    Extensible = false;

    value(0; Envio)
    {
        Caption = 'Fecha de envío';
    }
    value(1; EntregaSolicitada)
    {
        Caption = 'Fecha de entrega solicitada';
    }
    value(2; EntregaPrometida)
    {
        Caption = 'Fecha de entrega prometida';
    }
    value(3; EntregaPlanificada)
    {
        Caption = 'Fecha de entrega planificada';
    }
}
