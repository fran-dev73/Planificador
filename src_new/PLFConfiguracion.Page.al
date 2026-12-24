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

                field("Semanas Ventana"; Rec."Semanas Ventana") { }
                field("Fecha Pedido Venta"; Rec."Fecha Pedido Venta") { }
                group(MinutosLinea)
                {
                    Caption = 'Minutos que trabaja cada línea, por día de la semana';

                    field("Min. Lunes"; Rec."Min. Lunes") { }
                    field("Min. Martes"; Rec."Min. Martes") { }
                    field("Min. Miercoles"; Rec."Min. Miercoles") { }
                    field("Min. Jueves"; Rec."Min. Jueves") { }
                    field("Min. Viernes"; Rec."Min. Viernes") { }
                    field("Min. Sabado"; Rec."Min. Sabado") { }
                    field("Min. Domingo"; Rec."Min. Domingo") { }
                }
                field("% Capacidad Util"; Rec."% Capacidad Util") { }
                field("Min. Minimos Fabricacion"; Rec."Min. Minimos Fabricacion") { }
                field("Min. Cambio Formato"; Rec."Min. Cambio Formato") { }
                field("Min. Limpieza"; Rec."Min. Limpieza") { }
                field("Permitir Partir Bloque"; Rec."Permitir Partir Bloque") { }
            }
            group(Material)
            {
                Caption = 'Material';
                field("Dias Agrupar Elaboracion"; Rec."Dias Agrupar Elaboracion") { }
                field("Dias Antelacion Elaboracion"; Rec."Dias Antelacion Elaboracion") { }
                field("Semanas Insumos"; Rec."Semanas Insumos") { }
                field("Plantilla Hoja Demanda"; Rec."Plantilla Hoja Demanda") { }
                field("Seccion Hoja Demanda"; Rec."Seccion Hoja Demanda") { }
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

    actions
    {
        area(Navigation)
        {
            action(Lineas)
            {
                Caption = 'Líneas de embotellado';
                ToolTip = 'Abre las líneas de embotellado.';
                Image = MachineCenter;
                RunObject = page "PLF Lineas";
            }
            action(Formatos)
            {
                Caption = 'Formatos';
                ToolTip = 'Abre los formatos con su línea, velocidad y semanas de stock.';
                Image = Setup;
                RunObject = page "PLF Formatos";
            }
            action(SemanasTemporada)
            {
                Caption = 'Semanas de temporada';
                ToolTip = 'Abre qué semanas son de temporada alta y cuáles de baja.';
                Image = Calendar;
                RunObject = page "PLF Semanas Temporada";
            }
        }
        area(Processing)
        {
            action(ImportarConfiguracionInicial)
            {
                Caption = 'Importar configuración inicial';
                ToolTip = 'Carga una configuración exportada con «Exportar configuración inicial» o, tal cual, un fichero de la extensión anterior: la configuración base (ConfiguracionPlanificador.json, de «Descargar configuración base» en su Configuración MPS: configuración, formatos y semanas de temporada) o un Excel de paquete de configuración: PLN-FORMATOS (formatos y, con los atributos de envase, el formato de los productos propios que no tienen), PLN-BAJOPEDIDO (acción bajo pedido) o PLN-STOCKFIJO (directiva, punto y cantidad de pedido).';
                Image = Import;

                trigger OnAction()
                var
                    ConfiguracionInicial: Codeunit "PLF Configuracion Inicial";
                begin
                    ConfiguracionInicial.Importar();
                end;
            }
            action(ExportarConfiguracionInicial)
            {
                Caption = 'Exportar configuración inicial';
                ToolTip = 'Descarga en un fichero toda la configuración y los ajustes del planificador y todo lo de BC que usan sus cálculos: calendarios, almacén, plazos, líneas y su capacidad, proveedores y los parámetros de planificación de productos, fichas de almacén y proveedores de producto. Se vuelve a cargar, aquí o en otra empresa, con «Importar configuración inicial».';
                Image = Export;

                trigger OnAction()
                var
                    ConfiguracionInicial: Codeunit "PLF Configuracion Inicial";
                begin
                    ConfiguracionInicial.Exportar();
                end;
            }
        }
        area(Promoted)
        {
            actionref(Lineas_Promoted; Lineas) { }
            actionref(Formatos_Promoted; Formatos) { }
            actionref(SemanasTemporada_Promoted; SemanasTemporada) { }
            actionref(ImportarConfiguracionInicial_Promoted; ImportarConfiguracionInicial) { }
            actionref(ExportarConfiguracionInicial_Promoted; ExportarConfiguracionInicial) { }
        }
    }

    trigger OnOpenPage()
    begin
        Rec.LeerConfiguracion();
    end;
}
