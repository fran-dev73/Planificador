namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Acceso completo al planificador de fábrica.
/// </summary>
permissionset 53000 "PLF Planificador"
{
    Caption = 'Planificador de fábrica';
    Assignable = true;
    Permissions =
        tabledata "PLF Configuracion" = RIMD,
        tabledata "PLF Formato" = RIMD,
        tabledata "PLF Semana Temporada" = RIMD,
        tabledata "PLF Prevision Semanal" = RIMD,
        tabledata "PLF Ajuste Prevision" = RIMD,
        tabledata "PLF Plan Semanal" = RIMD,
        tabledata "PLF Fabricacion" = RIMD,
        tabledata "PLF Hueco Linea" = RIMD,
        tabledata "PLF Necesidad Material" = RIMD,
        tabledata "PLF Consumo Material" = RIMD,
        tabledata "PLF Correspondencia DT" = RIMD,
        tabledata "PLF Salida DT" = RIMD,
        table "PLF Configuracion" = X,
        table "PLF Formato" = X,
        table "PLF Semana Temporada" = X,
        table "PLF Prevision Semanal" = X,
        table "PLF Ajuste Prevision" = X,
        table "PLF Plan Semanal" = X,
        table "PLF Fabricacion" = X,
        table "PLF Hueco Linea" = X,
        table "PLF Necesidad Material" = X,
        table "PLF Consumo Material" = X,
        table "PLF Correspondencia DT" = X,
        table "PLF Salida DT" = X,
        codeunit "PLF Calendario" = X,
        codeunit "PLF Motor Prevision" = X,
        codeunit "PLF Calculo Plan" = X,
        codeunit "PLF Secuenciador" = X,
        codeunit "PLF Gestion Secuenciacion" = X,
        codeunit "PLF Calculo Material" = X,
        codeunit "PLF Vista Plan" = X,
        codeunit "PLF Vista Tablero" = X,
        codeunit "PLF Vista Graneles" = X,
        codeunit "PLF Vista Insumos" = X,
        codeunit "PLF Vista Comun" = X,
        page "PLF Configuracion" = X,
        page "PLF Formatos" = X,
        page "PLF Semanas Temporada" = X,
        page "PLF Previsiones Semanales" = X,
        page "PLF Ajustes Prevision" = X,
        page "PLF Planificador" = X,
        page "PLF Detalle Material" = X,
        page "PLF Correspondencias DT" = X,
        page "PLF Planificador RC" = X,
        query "PLF Ventas Producto" = X;
}
