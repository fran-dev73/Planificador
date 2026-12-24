namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Pestaña del planificador. En la pantalla se identifica con su nombre en minúsculas (PLF Vista Comun).
/// </summary>
enum 53008 "PLF Vista"
{
    Extensible = false;

    value(0; Plan)
    {
        Caption = 'Plan';
    }

    value(1; Tablero)
    {
        Caption = 'Tablero';
    }

    value(2; Graneles)
    {
        Caption = 'Graneles';
    }

    value(4; Elaboraciones)
    {
        Caption = 'Elaboraciones';
    }
    value(3; Insumos)
    {
        Caption = 'Insumos';
    }
}
