# Parts on work orders

Parts and other extras that come up during a job, and weren't on the estimate, are added to the work order as **line items**. When the work order is closed, they're sent to QuickBooks as a new estimate, ready to go on the invoice.

## Adding line items

1. Edit the work order.
2. In the **Line Items** section, add a row for each part or service: pick the product/service, then fill in the description, quantity and unit price.
3. Save. The running total is shown as you go.

Line items added, changed or removed later show in the work order's history. They're also on the **Activity** page as **Line items**, with who did it and when. If you don't see them there, tick **Line items** on the right and click **Apply**. Line items entered while creating a work order aren't listed.

## When the work order is closed

The line items that haven't been billed yet become a new QuickBooks estimate for the customer:

* Its first line reads *Added from: Install #116: …*, naming the work order.
* Custom fields such as the VIN and mileage are filled in from the work order.
* It isn't flagged **Follow up**, since the customer already agreed to the work.
* The line items are marked **Billed**. A billed line item can't be changed or removed.

Line items added later and closed again make another estimate, so nothing is billed twice.

## Billing before the work order is closed

**Bill Now** on the work order bills what's on it so far: its time, and the line items that aren't marked **Billed** yet. The estimate's first line ends with how far along the job is, e.g. *(Partial @ 40%)*.

Those line items are marked **Billed**. Closing the work order later only sends the ones added since.

When only some of the line items on a work order and its subtasks are billed, the totals have two more columns: how much is **Billed** and how much is still **Unbilled**.

When subtasks have line items, each subtask is listed above the running total with what it adds. Subtasks you don't have access to are added up as **Other issues**.

## Getting them on the invoice

On the invoice, use [Import time & estimates](doc:qbo/invoices#importing-time-and-estimates) and tick the estimate.

Once it's on an invoice, the estimate is locked like any billed estimate.
