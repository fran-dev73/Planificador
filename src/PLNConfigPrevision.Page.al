namespace AntonioNadal.Planificador;

/// <summary>
/// Configuración de la previsión de demanda.
/// </summary>
page 52006 "PLN Config. Prevision"
{
    Caption = 'Configuración previsión';
    PageType = Card;
    SourceTable = "PLN Config. Prevision";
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

                field("Metodo Defecto"; Rec."Metodo Defecto") { }
                field("Semanas Objetivo"; Rec."Semanas Objetivo") { }
                field("Cliente DT"; Rec."Cliente DT") { }
                field("Años Historico Salidas"; Rec."Años Historico Salidas") { }
                field("Filtro Clase Articulo"; Rec."Filtro Clase Articulo") { }
            }
            group(Engine)
            {
                Caption = 'Motor';

                field("Phi Amortiguacion"; Rec."Phi Amortiguacion") { }
                field("Crecimiento Min"; Rec."Crecimiento Min") { }
                field("Crecimiento Max"; Rec."Crecimiento Max") { }
                field("Pesos Perfil"; Rec."Pesos Perfil") { }
                field("Componer Tendencia"; Rec."Componer Tendencia") { }
                field("Ancla Movil"; Rec."Ancla Movil") { }
                field("Tendencia Ventana Movil"; Rec."Tendencia Ventana Movil") { }
                field("Perfil Ventana Movil"; Rec."Perfil Ventana Movil") { }
                field("Respetar Ceros Propios"; Rec."Respetar Ceros Propios") { }
                field("Peso Perfil Grupo"; Rec."Peso Perfil Grupo") { }
                field("Nivel Anualiza Max"; Rec."Nivel Anualiza Max") { }
                field("Semanas Antes Pascua"; Rec."Semanas Antes Pascua") { }
                field("Semanas Despues Pascua"; Rec."Semanas Despues Pascua") { }
            }
            group(Share)
            {
                Caption = 'Cuota DT';

                field("Ventana Cuota DT"; Rec."Ventana Cuota DT") { }
                field("Aviso Cuota DT Pt"; Rec."Aviso Cuota DT Pt") { }
                field("Cuota Baja A Cero"; Rec."Cuota Baja A Cero") { }
            }
            group(Classification)
            {
                Caption = 'Clasificación';

                field("Umbral Frecuencia Regular"; Rec."Umbral Frecuencia Regular") { }
                field("Min Semanas Subserie"; Rec."Min Semanas Subserie") { }
                field("Min Semanas Historia"; Rec."Min Semanas Historia") { }
                field("Semanas Nueva"; Rec."Semanas Nueva") { }
                field("Umbral Declive"; Rec."Umbral Declive") { }
                field("Corte A"; Rec."Corte A") { }
                field("Corte B"; Rec."Corte B") { }
                field("Corte C"; Rec."Corte C") { }
                field("Meses Clase E"; Rec."Meses Clase E") { }
                field("Umbral CV Rojo"; Rec."Umbral CV Rojo") { }
            }
            group(NewItems)
            {
                Caption = 'Referencias nuevas';

                field("Meses Nueva"; Rec."Meses Nueva") { }
                field("Semanas Mezcla Graduacion"; Rec."Semanas Mezcla Graduacion") { }
                field("Semanas Aviso Graduacion"; Rec."Semanas Aviso Graduacion") { }
                field("Padrino Min Claves"; Rec."Padrino Min Claves") { }
                field("Padrino Max Pico"; Rec."Padrino Max Pico") { }
                field("Padrino Min Ciclos"; Rec."Padrino Min Ciclos") { }
            }
            group(Adjustments)
            {
                Caption = 'Ajustes';

                field("Ajuste Factor Max"; Rec."Ajuste Factor Max") { }
                field("Ajuste Vigencia Max"; Rec."Ajuste Vigencia Max") { }
                field("Ajuste Aviso Porcentaje"; Rec."Ajuste Aviso Porcentaje") { }
            }
            group(Status)
            {
                Caption = 'Estado';

                field("Espejo Calculado El"; Rec."Espejo Calculado El") { }
                field("Motor Calculado El"; Rec."Motor Calculado El") { }
                field("Ajustes Aplicados El"; Rec."Ajustes Aplicados El") { }
            }
        }
    }

    trigger OnOpenPage()
    begin
        Rec.Reset();
        if not Rec.Get() then begin
            Rec.Init();
            Rec.Insert();
        end;
    end;
}
