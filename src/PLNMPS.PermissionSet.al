namespace ProyectoVictor.MPS;

permissionset 52000 "PVR MPS"
{
    Caption = 'MPS Proyecto Victor';
    Assignable = true;
    Permissions =
        tabledata "PVR Config. MPS" = RIMD,
        tabledata "PVR Formato" = RIMD,
        tabledata "PVR Semana Temporada" = RIMD,
        tabledata "PVR Plan Semanal" = RIMD,
        tabledata "PVR Linea Secuenciacion" = RIMD,
        tabledata "PVR Hueco Secuenciacion" = RIMD,
        table "PVR Config. MPS" = X,
        table "PVR Formato" = X,
        table "PVR Semana Temporada" = X,
        table "PVR Plan Semanal" = X,
        table "PVR Linea Secuenciacion" = X,
        table "PVR Hueco Secuenciacion" = X,
        codeunit "PVR Calc. Necesidad Produccion" = X,
        codeunit "PVR Gestion Plan MPS" = X,
        codeunit "PVR Prevision Componentes MPS" = X,
        codeunit "PVR Secuenciador" = X,
        codeunit "PVR Gestion Secuenciacion" = X,
        page "PVR Config. MPS" = X,
        page "PVR Formatos" = X,
        page "PVR Semanas Temporada" = X,
        page "PVR Plan Semanal" = X,
        page "PVR Propuesta Secuenciacion" = X;
}
