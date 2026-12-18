namespace AntonioNadal.Planificador;

/// <summary>
/// Tipo de atributo de envase: botella o caja.
/// </summary>
enum 52016 "PLN Tipo Envase"
{
    Extensible = false;
    Caption = 'Tipo de envase';

    value(0; Bottle)
    {
        Caption = 'Botella';
    }
    value(1; Box)
    {
        Caption = 'Caja';
    }
}
