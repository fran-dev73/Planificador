namespace ProyectoVictor.MPS;

using Microsoft.Inventory.Item;

tableextension 52000 "PVR Producto MPS" extends Item
{
    fields
    {
        field(52000; "PVR Include in MPS"; Boolean)
        {
            Caption = 'Incluir en MPS';
            ToolTip = 'Especifica si el producto entra en el cálculo de la propuesta del MPS.';
            DataClassification = CustomerContent;
        }
        field(52001; "PVR Format Code"; Code[20])
        {
            Caption = 'Cód. formato';
            ToolTip = 'Especifica el formato del producto, que da las semanas de seguridad y cobertura, las fabricaciones anuales y el límite de bajo pedido.';
            DataClassification = CustomerContent;
            TableRelation = "PVR Formato";
        }
        field(52002; "PVR Accion Bajo Pedido"; Enum "PVR Accion Bajo Pedido")
        {
            Caption = 'Acción bajo pedido';
            ToolTip = 'Especifica si el producto se fuerza a bajo pedido, se excluye o lo decide la previsión anual frente al límite del formato.';
            DataClassification = CustomerContent;
        }
        field(52003; "PVR Fixed Stock"; Boolean)
        {
            Caption = 'Stock fijo';
            ToolTip = 'Especifica si el producto se repone con la política de stock fijo en lugar del cálculo por cobertura.';
            DataClassification = CustomerContent;
        }
        field(52004; "PVR Fixed Stock Min. Pallets"; Decimal)
        {
            Caption = 'Stock fijo mínimo (palets)';
            ToolTip = 'Especifica el stock mínimo en palets. Si el stock de la semana baja de él, se propone la fabricación fija.';
            DataClassification = CustomerContent;
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(52005; "PVR Fixed Stock Prod. Pallets"; Decimal)
        {
            Caption = 'Stock fijo fabricación (palets)';
            ToolTip = 'Especifica cuántos palets se proponen fabricar cuando el stock baja del mínimo.';
            DataClassification = CustomerContent;
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
    }
}
