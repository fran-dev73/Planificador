namespace AntonioNadal.Planificador;

/// <summary>
/// De dónde sale la cuota DT de una referencia: de su historia, fijada a mano, por estar de baja un
/// lado o sin dato.
/// </summary>
enum 52010 "PLN Origen Cuota DT"
{
    Extensible = true;

    value(0; NoData)
    {
        Caption = 'Sin dato';
    }
    value(1; Series)
    {
        Caption = 'Serie';
    }
    value(2; Override)
    {
        Caption = 'Fijada';
    }
    value(3; InactiveSide)
    {
        Caption = 'Lado de baja';
    }
}
