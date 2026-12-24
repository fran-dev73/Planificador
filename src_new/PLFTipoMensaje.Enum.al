namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Tipo de mensaje que enseña la pantalla del planificador: informativo, hecho o error.
/// </summary>
enum 53011 "PLF Tipo Mensaje"
{
    Extensible = false;

    value(0; Info)
    {
        Caption = 'Información';
    }

    value(1; Ok)
    {
        Caption = 'Hecho';
    }

    value(2; Error)
    {
        Caption = 'Error';
    }
}
