namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// A qué se aplica un ajuste de previsión: un producto, una familia o todos los productos.
/// </summary>
enum 53006 "PLF Eje Ajuste"
{
    Extensible = false;

    value(0; Producto)
    {
        Caption = 'Producto';
    }

    value(1; Familia)
    {
        Caption = 'Familia';
    }

    value(2; Todos)
    {
        Caption = 'Todos';
    }
}
