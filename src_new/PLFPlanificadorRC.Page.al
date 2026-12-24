namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Item.Catalog;

/// <summary>
/// Área de trabajo del planificador de fábrica: abre el planificador (Plan, Tablero, Graneles e
/// Insumos) y, debajo, consultar y configurar. Va con el perfil «PLF PLANIFICADOR FABRICA».
/// </summary>
page 53008 "PLF Planificador RC"
{
    Caption = 'Planificador de fábrica';
    PageType = RoleCenter;
    ApplicationArea = All;

    actions
    {
        area(Embedding)
        {
            action(PlanificadorEmb)
            {
                Caption = 'Planificador de fábrica';
                ToolTip = 'Abre el plan de fabricación, el tablero de secuenciación, los graneles y los insumos.';
                RunObject = page "PLF Planificador";
            }
            action(PrevisionesEmb)
            {
                Caption = 'Previsiones semanales';
                ToolTip = 'Abre la previsión por producto y semana.';
                RunObject = page "PLF Previsiones Semanales";
            }
            action(PedidosEnsambladoEmb)
            {
                Caption = 'Pedidos de ensamblado';
                ToolTip = 'Abre los pedidos de ensamblado.';
                RunObject = page "Assembly Orders";
            }
        }
        area(Sections)
        {
            group(Consultar)
            {
                Caption = 'Consultar';

                action(AjustesPrevision)
                {
                    Caption = 'Ajustes de previsión';
                    ToolTip = 'Abre los ajustes que suben o bajan la previsión de un producto o una familia, o dan la cantidad anual de un producto nuevo.';
                    RunObject = page "PLF Ajustes Prevision";
                }
                action(CorrespondenciasDT)
                {
                    Caption = 'Productos en la distribuidora';
                    ToolTip = 'Abre las referencias de producto de tipo cliente: las del cliente distribuidora de la configuración son el código de cada producto en la distribuidora y, si está de baja, su fecha final.';
                    RunObject = page "Item Reference Entries";
                    RunPageView = where("Reference Type" = const(Customer));
                }
            }
            group(Configurar)
            {
                Caption = 'Configurar';

                action(Configuracion)
                {
                    Caption = 'Configuración';
                    ToolTip = 'Abre la configuración del planificador de fábrica.';
                    RunObject = page "PLF Configuracion";
                }
                action(Lineas)
                {
                    Caption = 'Líneas de embotellado';
                    ToolTip = 'Abre las líneas de embotellado.';
                    RunObject = page "PLF Lineas";
                }
                action(Formatos)
                {
                    Caption = 'Formatos';
                    ToolTip = 'Abre los formatos con su línea, velocidad y semanas de stock.';
                    RunObject = page "PLF Formatos";
                }
                action(SemanasTemporada)
                {
                    Caption = 'Semanas de temporada';
                    ToolTip = 'Abre qué semanas son de temporada alta y cuáles de baja.';
                    RunObject = page "PLF Semanas Temporada";
                }
                action(Productos)
                {
                    Caption = 'Productos';
                    ToolTip = 'Abre la lista de productos para revisar su formato y su acción bajo pedido.';
                    RunObject = page "Item List";
                }
                action(PoliticaCompra)
                {
                    Caption = 'Política de compra de insumos';
                    ToolTip = 'Abre los insumos con su directiva de reaprovisionamiento, punto y cantidad de pedido, máximo, stock de seguridad, mínimo, múltiplo y plazo: lo que usa la pestaña Insumos para proponer compras.';
                    RunObject = page "PLF Politica Compra";
                }
            }
        }
        area(Processing)
        {
            action(AbrirPlanificador)
            {
                Caption = 'Abrir planificador';
                ToolTip = 'Abre el plan de fabricación, el tablero de secuenciación, los graneles y los insumos.';
                Image = Planning;
                RunObject = page "PLF Planificador";
            }
            action(RecalcularPrevision)
            {
                Caption = '1. Recalcular previsión';
                ToolTip = 'Lee las ventas de BC y de la distribuidora y calcula la previsión de cada producto con los ajustes vigentes. Pregunta antes de sustituir la previsión.';
                Image = Forecast;
                RunObject = codeunit "PLF Motor Prevision";
            }
            action(RecalcularPlan)
            {
                Caption = '2. Recalcular plan';
                ToolTip = 'Recalcula el plan de fabricación de todos los productos con la previsión, el stock, los pedidos de venta y los pedidos de ensamblado de hoy.';
                Image = Calculate;
                RunObject = codeunit "PLF Calculo Plan";
            }
        }
    }
}
