namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Configuración del planificador de fábrica. Lo habitual está arriba; los ajustes finos del
/// cálculo, en «Ajustes avanzados».
/// </summary>
page 53000 "PLF Configuracion"
{
    Caption = 'Configuración del planificador de fábrica';
    PageType = Card;
    SourceTable = "PLF Configuracion";
    ApplicationArea = All;
    UsageCategory = Administration;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';

                field(Almacen; Rec.Almacen) { }
                field("Semanas Horizonte"; Rec."Semanas Horizonte") { }
                field("Recalcular Al Cambiar"; Rec."Recalcular Al Cambiar") { }
            }
            group(Plan)
            {
                Caption = 'Plan de fabricación';

                field("Sem. Seguridad Alta"; Rec."Sem. Seguridad Alta") { }
                field("Sem. Cobertura Alta"; Rec."Sem. Cobertura Alta") { }
                field("Sem. Seguridad Baja"; Rec."Sem. Seguridad Baja") { }
                field("Sem. Cobertura Baja"; Rec."Sem. Cobertura Baja") { }
            }
            group(Prevision)
            {
                Caption = 'Previsión';

                field("Cliente DT"; Rec."Cliente DT") { }
                field("Semanas Historia"; Rec."Semanas Historia") { }
            }
            group(Secuenciacion)
            {
                Caption = 'Secuenciación';

                field("Grupo Recursos Lineas"; Rec."Grupo Recursos Lineas") { }
                field("Semanas Ventana"; Rec."Semanas Ventana") { }
                field("% Capacidad Util"; Rec."% Capacidad Util") { }
                field("Min. Minimos Fabricacion"; Rec."Min. Minimos Fabricacion") { }
                field("Min. Cambio Formato"; Rec."Min. Cambio Formato") { }
                field("Min. Limpieza"; Rec."Min. Limpieza") { }
                field("Permitir Partir Bloque"; Rec."Permitir Partir Bloque") { }
            }
            group(AjustesAvanzados)
            {
                Caption = 'Ajustes avanzados';

                group(AvanzadoPrevision)
                {
                    Caption = 'Previsión';

                    field("Amortiguacion Tendencia"; Rec."Amortiguacion Tendencia") { }
                    field("Crecimiento Minimo"; Rec."Crecimiento Minimo") { }
                    field("Crecimiento Maximo"; Rec."Crecimiento Maximo") { }
                    field("Peso Perfil Grupo"; Rec."Peso Perfil Grupo") { }
                    field("Semanas Antes Pascua"; Rec."Semanas Antes Pascua") { }
                    field("Semanas Despues Pascua"; Rec."Semanas Despues Pascua") { }
                }
                group(AvanzadoSecuenciacion)
                {
                    Caption = 'Secuenciación';

                    field("Peso Falta Pedido"; Rec."Peso Falta Pedido") { }
                    field("Peso Deficit"; Rec."Peso Deficit") { }
                    field("Peso Agrupar Granel"; Rec."Peso Agrupar Granel") { }
                    field("Peso Equilibrio"; Rec."Peso Equilibrio") { }
                    field("Peso Lote Grande"; Rec."Peso Lote Grande") { }
                    field("Peso Desplazar Semana"; Rec."Peso Desplazar Semana") { }
                    field("Peso Agregar Producto"; Rec."Peso Agregar Producto") { }
                    field("Penalizacion Partir"; Rec."Penalizacion Partir") { }
                    field("Min. Por Punto"; Rec."Min. Por Punto") { }
                    field("Penalizacion No Urgente"; Rec."Penalizacion No Urgente") { }
                }
            }
            group(Sistema)
            {
                Caption = 'Últimos cálculos';

                field("Prevision Calculada El"; Rec."Prevision Calculada El") { }
                field("Plan Calculado El"; Rec."Plan Calculado El") { }
                field("Plan Desactualizado"; Rec."Plan Desactualizado") { }
            }
        }
    }

    trigger OnOpenPage()
    begin
        Rec.LeerConfiguracion();
    end;
}
