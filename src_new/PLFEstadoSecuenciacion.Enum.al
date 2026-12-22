namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Resultado de colocar una fabricación en una línea y un día.
/// </summary>
enum 53003 "PLF Estado Secuenciacion"
{
    Extensible = false;

    value(0; Pendiente)
    {
        Caption = 'Pendiente';
    }

    value(1; Colocada)
    {
        Caption = 'Colocada';
    }

    value(2; "Sin linea")
    {
        Caption = 'Sin línea';
    }

    value(3; "Sin velocidad")
    {
        Caption = 'Sin velocidad';
    }

    value(4; "Sin capacidad")
    {
        Caption = 'Sin capacidad';
    }
}
