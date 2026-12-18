namespace AntonioNadal.Planificador;

/// <summary>
/// Cómo se reparte por semanas la previsión manual de una referencia nueva: por temporada o como un
/// padrino.
/// </summary>
enum 52007 "PLN Reparto Prevision Manual"
{
    Extensible = true;

    value(0; Season)
    {
        Caption = 'Temporada';
    }
    value(1; Godfather)
    {
        Caption = 'Padrino';
    }
}
