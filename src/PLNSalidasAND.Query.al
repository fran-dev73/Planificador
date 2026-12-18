namespace AntonioNadal.Planificador;

using Microsoft.Inventory.Ledger;

/// <summary>
/// Ventas y devoluciones por producto, día y cliente; con esto se calculan las salidas semanales de
/// AND.
/// </summary>
query 52000 "PLN Salidas AND"
{
    Caption = 'Salidas AND';
    QueryType = Normal;
    OrderBy = ascending(Item_No, Posting_Date);

    elements
    {
        dataitem(ItemLedgerEntry; "Item Ledger Entry")
        {
            DataItemTableFilter = "Entry Type" = const(Sale);

            column(Item_No; "Item No.")
            {
            }
            column(Posting_Date; "Posting Date")
            {
            }
            filter(Source_No; "Source No.")
            {
            }
            column(Quantity; Quantity)
            {
                Method = Sum;
            }
        }
    }
}
