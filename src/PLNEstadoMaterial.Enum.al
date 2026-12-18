namespace AntonioNadal.Planificador;

/// <summary>
/// Semáforo de material de una fabricación, de mejor a peor. Una fabricación toma el peor estado de
/// sus componentes.
/// </summary>
enum 52015 "PLN Estado Material"
{
    Extensible = false;

    value(0; NoBOM)
    {
        Caption = 'Sin lista de materiales';
    }
    value(1; Available)
    {
        Caption = 'Hay material';
    }
    value(2; Incoming)
    {
        Caption = 'Llega compra a tiempo';
    }
    value(3; ToElaborate)
    {
        Caption = 'Falta elaborar granel';
    }
    value(4; Short)
    {
        Caption = 'Falta material';
    }
}
