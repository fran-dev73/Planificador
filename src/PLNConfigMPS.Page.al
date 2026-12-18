namespace AntonioNadal.Planificador;

/// <summary>
/// Configuración del MPS, la secuenciación y el MRP.
/// </summary>
page 52000 "PLN Config. MPS"
{
    Caption = 'Configuración MPS';
    PageType = Card;
    SourceTable = "PLN Config. MPS";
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

                field("Semanas Horizonte"; Rec."Semanas Horizonte") { }
                field("Anios Fallback Prevision"; Rec."Anios Fallback Prevision") { }
            }
            group(FormatAssignment)
            {
                Caption = 'Asignación de formatos';

                field("Categoria Botella"; Rec."Categoria Botella") { }
                field("Categoria Caja"; Rec."Categoria Caja") { }
                field("Formato Sin Asignar"; Rec."Formato Sin Asignar") { }
            }
            group(MRP)
            {
                Caption = 'MRP';

                field("Almacen MRP"; Rec."Almacen MRP") { }
            }
            group(DefaultPolicy)
            {
                Caption = 'Política por defecto';

                field("Sem. Seguridad Alta Def."; Rec."Sem. Seguridad Alta Def.") { }
                field("Sem. Cobertura Alta Def."; Rec."Sem. Cobertura Alta Def.") { }
                field("Sem. Seguridad Baja Def."; Rec."Sem. Seguridad Baja Def.") { }
                field("Sem. Cobertura Baja Def."; Rec."Sem. Cobertura Baja Def.") { }
            }
            group(Sequencing)
            {
                Caption = 'Secuenciación';

                field("Sec. Semanas Ventana"; Rec."Sec. Semanas Ventana") { }
                field("Sec. % Capacidad Util"; Rec."Sec. % Capacidad Util") { }
                field("Sec. Permitir Partir Bloque"; Rec."Sec. Permitir Partir Bloque") { }
                field("Sec. Min. Cambio Formato"; Rec."Sec. Min. Cambio Formato") { }
                field("Sec. Min. Limpieza"; Rec."Sec. Min. Limpieza") { }
                field("Sec. Min. Minimos Fabricacion"; Rec."Sec. Min. Minimos Fabricacion") { }
            }
            group(SequencingWeights)
            {
                Caption = 'Pesos del secuenciador';

                field("Sec. Peso Falta Pedido"; Rec."Sec. Peso Falta Pedido") { }
                field("Sec. Peso Deficit Semana"; Rec."Sec. Peso Deficit Semana") { }
                field("Sec. Peso Agrupar Granel"; Rec."Sec. Peso Agrupar Granel") { }
                field("Sec. Peso Equilibrio Lineas"; Rec."Sec. Peso Equilibrio Lineas") { }
                field("Sec. Peso Lote Grande"; Rec."Sec. Peso Lote Grande") { }
                field("Sec. Peso Desplazar Semana"; Rec."Sec. Peso Desplazar Semana") { }
                field("Sec. Peso Agregar Producto"; Rec."Sec. Peso Agregar Producto") { }
                field("Sec. Botellas Lote Grande"; Rec."Sec. Botellas Lote Grande") { }
                field("Sec. Penaliz. Partir Bloque"; Rec."Sec. Penaliz. Partir Bloque") { }
                field("Sec. Min. por Punto Partir"; Rec."Sec. Min. por Punto Partir") { }
                field("Sec. Penaliz. Partir No Urg."; Rec."Sec. Penaliz. Partir No Urg.") { }
            }
            group(SequencingCapacity)
            {
                Caption = 'Jornada por día';

                field("Sec. Min. Capacidad Lunes"; Rec."Sec. Min. Capacidad Lunes") { }
                field("Sec. Min. Capacidad Martes"; Rec."Sec. Min. Capacidad Martes") { }
                field("Sec. Min. Capacidad Miercoles"; Rec."Sec. Min. Capacidad Miercoles") { }
                field("Sec. Min. Capacidad Jueves"; Rec."Sec. Min. Capacidad Jueves") { }
                field("Sec. Min. Capacidad Viernes"; Rec."Sec. Min. Capacidad Viernes") { }
                field("Sec. Min. Capacidad Sabado"; Rec."Sec. Min. Capacidad Sabado") { }
                field("Sec. Min. Capacidad Domingo"; Rec."Sec. Min. Capacidad Domingo") { }
            }
        }
    }

    trigger OnOpenPage()
    begin
        Rec.GetSetup();
    end;
}
