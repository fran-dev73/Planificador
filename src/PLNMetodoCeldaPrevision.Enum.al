namespace AntonioNadal.Planificador;

/// <summary>
/// Cómo se ha obtenido la previsión de una semana concreta (espejo, motor, manual, mezcla...), para
/// saber de dónde sale cada cifra.
/// </summary>
enum 52004 "PLN Metodo Celda Prevision"
{
    Extensible = true;

    value(0; None)
    {
        Caption = ' ';
    }
    value(1; Mirror)
    {
        Caption = 'Espejo';
    }
    value(2; MirrorZeroInactive)
    {
        Caption = 'Espejo (cero por baja)';
    }
    value(3; Engine)
    {
        Caption = 'Motor';
    }
    value(4; EngineZeroInactive)
    {
        Caption = 'Motor (cero por baja)';
    }
    value(5; ManualGodfather)
    {
        Caption = 'Manual (padrino)';
    }
    value(6; ManualSeason)
    {
        Caption = 'Manual (temporada)';
    }
    value(7; GraduationBlend)
    {
        Caption = 'Mezcla de graduación';
    }
    value(8; EngineNewUndecided)
    {
        Caption = 'Motor (nueva sin decidir)';
    }
    value(9; ZeroOutOfUniverse)
    {
        Caption = 'Cero (fuera del universo)';
    }
}
