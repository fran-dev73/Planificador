namespace AntonioNadal.Planificador;

/// <summary>
/// Qué cantidades del plan semanal usa el MRP: efectiva (los pedidos de ensamblado abiertos o, si
/// no hay, la propuesta), solo los pedidos abiertos o solo la propuesta.
/// </summary>
enum 52017 "PLN Origen MRP"
{
    Extensible = false;
    Caption = 'Origen de las fabricaciones';

    value(0; Effective)
    {
        Caption = 'Efectiva';
    }
    value(1; Imputed)
    {
        Caption = 'Imputada';
    }
    value(2; Proposal)
    {
        Caption = 'Propuesta';
    }
}
