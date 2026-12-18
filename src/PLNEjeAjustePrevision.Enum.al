namespace AntonioNadal.Planificador;

/// <summary>
/// A qué se aplica un ajuste de previsión: una referencia, una familia, un formato o todo.
/// </summary>
enum 52006 "PLN Eje Ajuste Prevision"
{
    Extensible = true;

    value(0; Item)
    {
        Caption = 'Referencia';
    }
    value(1; Family)
    {
        Caption = 'Familia';
    }
    value(2; Format)
    {
        Caption = 'Formato';
    }
    value(3; Global)
    {
        Caption = 'Global';
    }
}
