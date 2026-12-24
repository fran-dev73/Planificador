namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Semáforo de material de una fabricación, de mejor a peor; «Sin L.M.» va aparte.
/// </summary>
enum 53005 "PLF Estado Material"
{
    Extensible = false;

    value(0; Hay)
    {
        Caption = 'Hay material';
    }

    value(1; Compra)
    {
        Caption = 'Llega compra';
    }

    value(2; Elaborar)
    {
        Caption = 'Falta elaborar';
    }

    value(3; Falta)
    {
        Caption = 'Falta material';
    }

    value(4; "Sin LM")
    {
        Caption = 'Sin L.M.';
    }
    value(5; Posible)
    {
        Caption = 'Posible si se termina el granel';
    }
}
