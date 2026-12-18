namespace AntonioNadal.Planificador;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.Item;

/// <summary>
/// Área de trabajo del planificador: menú con el MPS, la secuenciación, el tablero, la previsión,
/// el MRP y su configuración. Va con el perfil «PLN PLANIFICADOR MPS».
/// </summary>
page 52005 "PLN Planificador RC"
{
    Caption = 'Planificador MPS';
    PageType = RoleCenter;
    ApplicationArea = All;

    actions
    {
        area(Embedding)
        {
            action(ProductionBoardEmb)
            {
                Caption = 'Tablero de fabricación';
                ToolTip = 'Abre el tablero visual de fabricaciones por línea y día.';
                RunObject = page "PLN Tablero Fabricacion";
            }
            action(WeeklyPlanEmb)
            {
                Caption = 'Plan semanal MPS';
                ToolTip = 'Abre la propuesta semanal de fabricación por producto.';
                RunObject = page "PLN Plan Semanal";
            }
            action(SequencingProposalEmb)
            {
                Caption = 'Propuesta de secuenciación';
                ToolTip = 'Abre la propuesta de secuenciación por línea y día.';
                RunObject = page "PLN Propuesta Secuenciacion";
            }
            action(AssemblyOrdersEmb)
            {
                Caption = 'Pedidos de ensamblado';
                ToolTip = 'Abre los pedidos de ensamblado (FI) abiertos.';
                RunObject = page "Assembly Orders";
            }
            action(ItemsEmb)
            {
                Caption = 'Productos';
                ToolTip = 'Abre la lista de productos.';
                RunObject = page "Item List";
            }
        }
        area(Sections)
        {
            group(Planning)
            {
                Caption = 'Planificación';

                action(ProductionBoard)
                {
                    Caption = 'Tablero de fabricación';
                    ToolTip = 'Abre el tablero visual de fabricaciones por línea y día.';
                    RunObject = page "PLN Tablero Fabricacion";
                }
                action(MaterialAvailability)
                {
                    Caption = 'Disponibilidad de material';
                    ToolTip = 'Abre la cola de consumo de material de los pedidos de ensamblado de elaboración y embotellado, con su semáforo.';
                    RunObject = page "PLN Disponibilidad Material";
                }

                action(WeeklyPlan)
                {
                    Caption = 'Plan semanal MPS';
                    ToolTip = 'Abre la propuesta semanal de fabricación por producto.';
                    RunObject = page "PLN Plan Semanal";
                }
                action(SequencingProposal)
                {
                    Caption = 'Propuesta de secuenciación';
                    ToolTip = 'Abre la propuesta de secuenciación por línea y día.';
                    RunObject = page "PLN Propuesta Secuenciacion";
                }
                action(AssemblyOrders)
                {
                    Caption = 'Pedidos de ensamblado';
                    ToolTip = 'Abre los pedidos de ensamblado (FI) abiertos.';
                    RunObject = page "Assembly Orders";
                }
                action(MaterialNeeds)
                {
                    Caption = 'Necesidades de material';
                    ToolTip = 'Abre el MRP: las necesidades de material por componente y semana que salen del plan semanal.';
                    RunObject = page "PLN Necesidades Material";
                }
            }
            group(Forecast)
            {
                Caption = 'Previsión';

                action(WeeklyForecast)
                {
                    Caption = 'Previsión semanal';
                    ToolTip = 'Abre la previsión por producto y semana: espejo, motor, ajuste y previsión total que lee el MPS.';
                    RunObject = page "PLN Previsiones Semanales";
                }
                action(DemandClassification)
                {
                    Caption = 'Clasificación de la demanda';
                    ToolTip = 'Abre la clase ABCDE, el patrón y las métricas de cada referencia, y permite fijar su método y su cuota DT.';
                    RunObject = page "PLN Clasificaciones Demanda";
                }
                action(ForecastAdjustments)
                {
                    Caption = 'Ajustes de previsión';
                    ToolTip = 'Abre los ajustes del planificador sobre la previsión.';
                    RunObject = page "PLN Ajustes Prevision";
                }
                action(ManualForecasts)
                {
                    Caption = 'Previsión manual de nuevas';
                    ToolTip = 'Abre la previsión manual de las referencias nuevas.';
                    RunObject = page "PLN Previsiones Manuales";
                }
                action(DTCorrespondence)
                {
                    Caption = 'Correspondencias DT';
                    ToolTip = 'Abre el código y el estado de cada producto en la distribuidora.';
                    RunObject = page "PLN Correspondencias DT";
                }
            }
            group(Setup)
            {
                Caption = 'Configuración';

                action(MPSSetup)
                {
                    Caption = 'Configuración MPS';
                    ToolTip = 'Abre la configuración del MPS y del secuenciador.';
                    RunObject = page "PLN Config. MPS";
                }
                action(ForecastSetup)
                {
                    Caption = 'Configuración previsión';
                    ToolTip = 'Abre los parámetros de la previsión de demanda.';
                    RunObject = page "PLN Config. Prevision";
                }
                action(Formats)
                {
                    Caption = 'Formatos';
                    ToolTip = 'Abre los formatos de envasado con su política de seguridad, cobertura y velocidad.';
                    RunObject = page "PLN Formatos";
                }
                action(PackagingAttributes)
                {
                    Caption = 'Atributos de envase';
                    ToolTip = 'Abre los atributos de botella y caja con los que se asigna el formato de los productos propios.';
                    RunObject = page "PLN Atributos Envase";
                }
                action(SeasonWeeks)
                {
                    Caption = 'Temporadas por semana';
                    ToolTip = 'Abre la temporada asignada a cada semana del año.';
                    RunObject = page "PLN Semanas Temporada";
                }
                action(Items)
                {
                    Caption = 'Productos';
                    ToolTip = 'Abre la lista de productos para revisar sus datos del MPS.';
                    RunObject = page "Item List";
                }
            }
        }
        area(Processing)
        {
            action(RecalculateMPS)
            {
                Caption = 'Recalcular MPS';
                ToolTip = 'Recalcula la propuesta de todos los productos del MPS.';
                Image = Calculate;
                RunObject = codeunit "PLN Gestion Plan MPS";
            }
            action(RecalculateForecast)
            {
                Caption = 'Recalcular previsión';
                ToolTip = 'Calcula las salidas de AND, el motor y los ajustes de la previsión que lee el MPS.';
                Image = Forecast;
                RunObject = codeunit "PLN Gestion Prevision";
            }
        }
    }
}
