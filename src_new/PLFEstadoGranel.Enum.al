namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Estado de un granel en un día: cubierto, hay que elaborar, hay que elaborar y el inicio ya ha pasado, o falta aun elaborando.
/// </summary>
enum 53010 "PLF Estado Granel"
{
    Extensible = false;

    value(0; Hay)
    {
        Caption = 'Cubierto';
    }

    value(1; Elaborar)
    {
        Caption = 'Hay que elaborar';
    }

    value(2; Tarde)
    {
        Caption = 'Hay que elaborar y el inicio ya ha pasado';
    }

    value(3; Falta)
    {
        Caption = 'Falta granel';
    }
}
