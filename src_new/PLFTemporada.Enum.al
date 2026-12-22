namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Temporada de una semana del año: da las semanas de seguridad y de cobertura del plan.
/// </summary>
enum 53000 "PLF Temporada"
{
    Extensible = false;

    value(0; Baja)
    {
        Caption = 'Baja';
    }

    value(1; Alta)
    {
        Caption = 'Alta';
    }
}
