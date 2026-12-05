# Parts on work orders

Parts and other extras that come up during a job, and weren't on the estimate, are added to the work order as **line items**. When the work order is closed, they're sent to QuickBooks as a new estimate, ready to go on the invoice.

Any part needed after work begins goes on the work order this way. Sales prices it per [Pricing](sop:Pricing) and orders it with the work order's PO number, `W` + the work order number ([Incidental Parts](sop:Work%20Orders#7.%20Incidental%20Parts)).

## Adding line items

1. Edit the work order.
2. In the **Line Items** section, add a row for each part or service: pick the product/service, then fill in the description, quantity and unit price.
3. Save. The running total is shown as you go.

## When the work order is closed

The line items that haven't been billed yet become a new QuickBooks estimate for the customer:

* Its first line reads *Added from: Install #116: …*, naming the work order.
* Custom fields such as the VIN and mileage are filled in from the work order.
* The line items are marked **Billed**. A billed line item can't be changed or removed.

Line items added later and closed again make another estimate, so nothing is billed twice.

## Getting them on the invoice

On the invoice, use [Import time & estimates](doc:qbo/invoices#importing-time-and-estimates) and tick the estimate. It lands right after the time for the same work order, without the *Added from* line.

Once it's on an invoice, the estimate is locked like any billed estimate.
