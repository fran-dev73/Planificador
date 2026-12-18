namespace AntonioNadal.Planificador;

using Microsoft.Inventory.BOM;
using Microsoft.Inventory.Item;
using System.Text;

/// <summary>
/// Tipos de botella y de caja. Cada formato es una pareja botella + caja, y el formato de un
/// producto propio sale de los atributos de los componentes de su L.M.
/// </summary>
table 52018 "PLN Atributo Envase"
{
    Caption = 'Atributo de envase';
    DataClassification = CustomerContent;
    LookupPageId = "PLN Atributos Envase";
    DrillDownPageId = "PLN Atributos Envase";

    fields
    {
        field(1; Codigo; Code[20])
        {
            Caption = 'Código';
            ToolTip = 'Especifica el código del atributo de envase.';
            NotBlank = true;
        }
        field(2; Descripcion; Text[100])
        {
            Caption = 'Descripción';
            ToolTip = 'Especifica la descripción del atributo, por ejemplo Bordelesa 75 cl o Caja 6 botellas.';
        }
        field(3; Tipo; Enum "PLN Tipo Envase")
        {
            Caption = 'Tipo';
            ToolTip = 'Especifica si el atributo es de botella o de caja.';
        }
    }

    keys
    {
        key(PK; Tipo, Codigo)
        {
            Clustered = true;
        }
    }

    fieldgroups
    {
        fieldgroup(DropDown; Codigo, Descripcion, Tipo) { }
    }

    var
        SinEnvasesSinAtributoMsg: Label 'Todas las botellas y cajas de las L.M. de ensamblado de los productos propios activos tienen atributo.';

    /// <summary>
    /// Botellas y cajas de las L.M. de ensamblado de los productos propios activos que aún no tienen atributo:
    /// sin él, su producto no casa con ningún formato.
    /// </summary>
    procedure MostrarEnvasesSinAtributo()
    var
        ConfigMPS: Record "PLN Config. MPS";
        Item: Record Item;
        Componente: Record Item;
        BOMComponent: Record "BOM Component";
        SelectionFilterManagement: Codeunit SelectionFilterManagement;
    begin
        ConfigMPS.GetSetup();
        ConfigMPS.TestField("Categoria Botella");
        ConfigMPS.TestField("Categoria Caja");
        Item.SetRange("Clase de articulo", Item."Clase de articulo"::"Prod. Propio");
        Item.SetRange("Estado Producto", Item."Estado Producto"::Activo);
        Item.SetLoadFields("No.");
        BOMComponent.SetRange(Type, BOMComponent.Type::Item);
        BOMComponent.SetLoadFields("No.");
        Componente.SetLoadFields("No.");
        Componente.SetFilter("Item Category Code", '%1|%2', ConfigMPS."Categoria Botella", ConfigMPS."Categoria Caja");
        Componente.SetRange("PLN Atributo Envase", '');
        if Item.FindSet() then
            repeat
                BOMComponent.SetRange("Parent Item No.", Item."No.");
                if BOMComponent.FindSet() then
                    repeat
                        Componente.SetRange("No.", BOMComponent."No.");
                        if Componente.FindFirst() then
                            Componente.Mark(true);
                    until BOMComponent.Next() = 0;
            until Item.Next() = 0;
        Componente.SetRange("No.");
        Componente.MarkedOnly(true);
        if Componente.IsEmpty() then begin
            Message(SinEnvasesSinAtributoMsg);
            exit;
        end;
        Componente.Reset();
        Componente.SetFilter("No.", SelectionFilterManagement.GetSelectionFilterForItem(Componente));
        Page.Run(Page::"Item List", Componente);
    end;
}
