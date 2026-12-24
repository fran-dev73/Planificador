namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// API de solo lectura: Parámetros del planificador y fecha de los últimos cálculos.
/// </summary>
page 53050 "PLF API Configuracion"
{
    Caption = 'Configuración del planificador';
    EntityCaption = 'Configuración del planificador';
    EntitySetCaption = 'Configuración del planificador';
    AboutText = 'Parámetros del planificador y fecha de los últimos cálculos.';
    PageType = API;
    APIPublisher = 'tunel';
    APIGroup = 'planificador';
    APIVersion = 'v1.0';
    EntityName = 'configuracion';
    EntitySetName = 'configuraciones';
    SourceTable = "PLF Configuracion";
    ODataKeyFields = SystemId;
    DataAccessIntent = ReadOnly;
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Registros)
            {
                field(id; Rec.SystemId) { Caption = 'Id'; }
                field(clavePrimaria; Rec."Clave Primaria") { }
                field(almacen; Rec.Almacen) { }
                field(semanasHorizonte; Rec."Semanas Horizonte") { }
                field(clienteDt; Rec."Cliente DT") { }
                field(recalcularAlCambiar; Rec."Recalcular Al Cambiar") { }
                field(semSeguridadAlta; Rec."Sem. Seguridad Alta") { }
                field(semSeguridadBaja; Rec."Sem. Seguridad Baja") { }
                field(semCoberturaAlta; Rec."Sem. Cobertura Alta") { }
                field(semCoberturaBaja; Rec."Sem. Cobertura Baja") { }
                field(semanasHistoria; Rec."Semanas Historia") { }
                field(amortiguacionTendencia; Rec."Amortiguacion Tendencia") { }
                field(crecimientoMinimo; Rec."Crecimiento Minimo") { }
                field(crecimientoMaximo; Rec."Crecimiento Maximo") { }
                field(pesoPerfilGrupo; Rec."Peso Perfil Grupo") { }
                field(semanasAntesPascua; Rec."Semanas Antes Pascua") { }
                field(semanasDespuesPascua; Rec."Semanas Despues Pascua") { }
                field(semanasVentana; Rec."Semanas Ventana") { }
                field(fechaPedidoVenta; Rec."Fecha Pedido Venta") { }
                field(porcCapacidadUtil; Rec."% Capacidad Util") { }
                field(minMinimosFabricacion; Rec."Min. Minimos Fabricacion") { }
                field(minCambioFormato; Rec."Min. Cambio Formato") { }
                field(minLimpieza; Rec."Min. Limpieza") { }
                field(permitirPartirBloque; Rec."Permitir Partir Bloque") { }
                field(diasAgruparElaboracion; Rec."Dias Agrupar Elaboracion") { }
                field(diasAntelacionElaboracion; Rec."Dias Antelacion Elaboracion") { }
                field(semanasInsumos; Rec."Semanas Insumos") { }
                field(plantillaHojaDemanda; Rec."Plantilla Hoja Demanda") { }
                field(seccionHojaDemanda; Rec."Seccion Hoja Demanda") { }
                field(pesoFaltaPedido; Rec."Peso Falta Pedido") { }
                field(pesoDeficit; Rec."Peso Deficit") { }
                field(pesoAgruparGranel; Rec."Peso Agrupar Granel") { }
                field(pesoEquilibrio; Rec."Peso Equilibrio") { }
                field(pesoLoteGrande; Rec."Peso Lote Grande") { }
                field(pesoDesplazarSemana; Rec."Peso Desplazar Semana") { }
                field(pesoAgregarProducto; Rec."Peso Agregar Producto") { }
                field(penalizacionPartir; Rec."Penalizacion Partir") { }
                field(minPorPunto; Rec."Min. Por Punto") { }
                field(penalizacionNoUrgente; Rec."Penalizacion No Urgente") { }
                field(minLunes; Rec."Min. Lunes") { }
                field(minMartes; Rec."Min. Martes") { }
                field(minMiercoles; Rec."Min. Miercoles") { }
                field(minJueves; Rec."Min. Jueves") { }
                field(minViernes; Rec."Min. Viernes") { }
                field(minSabado; Rec."Min. Sabado") { }
                field(minDomingo; Rec."Min. Domingo") { }
                field(previsionCalculadaEl; Rec."Prevision Calculada El") { }
                field(planCalculadoEl; Rec."Plan Calculado El") { }
                field(planDesactualizado; Rec."Plan Desactualizado") { }
                field(modificadoEl; Rec.SystemModifiedAt) { Caption = 'Modificado el'; }
            }
        }
    }
}
