# Redmine QuickBooks Line Items

A plugin for Redmine that extends the functionality of the [Redmine QuickBooks Online](https://github.com/rickbarrette/redmine_qbo) plugin.

This plugin allows **billable line items** to be attached to a Redmine issue. When the issue is closed, the plugin automatically generates a **QuickBooks Online estimate** containing those line items.

---

## Staff guide

A how-to guide for shop staff is in [doc/](doc/). redmine_qbo's `{{qbo_doc_index}}` wiki macro lists its pages with redmine_qbo's own, and each opens in the project's wiki.

## Requirements

*   **Redmine:** 6.1+
    
*   **Parent Plugin:** [Redmine QuickBooks Online](https://github.com/rickbarrette/redmine_qbo) (must be installed and configured)


---

## Compatibility

| Plugin Version | Redmine Version | Parent Plugin Version |
| --- | --- | --- |
| 2026.3.8+ | 6.1.x | 2026.3.9+ |
| 2026.11.1+ | 7.0.x | 2026.11.2+ (generic QuickBooks custom fields) |
| 2026.12.0+ | 7.0.x | 2026.11.2+ (other plugins can reuse the line item rows) |
| 2026.12.4+ | 7.0.x | 2026.12.36+ (its estimates aren't listed to follow up) |
| 2026.12.3 | 7.0.x | 2026.12.35+ (a retried billing makes one estimate, and the work order stays free meanwhile) |
| 2026.11.0 | 7.0.x | 2026.11.0+ (it holds the product/service list, accounts and estimate writing) |

---

## Features

*   **Billable Line Items:** Attach billable products or services directly to any Redmine issue.
    
*   **Automated Estimate Creation:** Automatically generates a **QuickBooks Online Estimate** when an issue is closed, streamlining the billing workflow.

*   **Partial Billing:** redmine_qbo's **Bill Now** on an open issue bills its line items so far to an estimate. Billed lines are marked and locked, so closing the issue only bills the ones added since. Needs redmine_qbo 2026.12.30+ (the `:qbo_bill_issue` hook).

*   **No Follow-ups:** These estimates stay off redmine_qbo's list of estimates to follow up, however long the job runs. Needs redmine_qbo 2026.12.36+.

*   **Activity:** Line items added, changed or removed on an existing issue show on the overall, project and user activity pages as **Line items**, for users with **View line items** who can see the issue.

*   **Billed vs Unbilled Totals:** When only some of the work is billed, the issue's totals show how much is billed and how much isn't. The running total lists what each subtask adds.
    

### Why Estimates?

Intuit does not currently provide an API for creating **Delayed Charges** in QuickBooks Online.

Because of this limitation, the plugin generates an **Estimate** when an issue is closed. This estimate can later be converted into an invoice within QuickBooks.

The alternative approach would be to modify an invoice directly after it is associated with an issue, which introduces additional complexity and potential synchronization issues.

---

## Screenshots

All names and figures are made up.

<table>
<tr><td width="50%"><img src="Screenshots/issue.png" alt="An issue's line items"><br><sub>An issue's line items</sub></td><td width="50%"><img src="Screenshots/issue_form.png" alt="Adding line items on the issue form"><br><sub>Adding line items on the issue form</sub></td></tr>
<tr><td width="50%"><img src="Screenshots/history.png" alt="Line item changes in the issue's history"><br><sub>Line item changes in the issue's history</sub></td><td width="50%"><img src="Screenshots/estimate.png" alt="The QuickBooks estimate made from the line items when the issue closed"><br><sub>The QuickBooks estimate made from the line items when the issue closed</sub></td></tr>
</table>

## Installation

1.  **Clone the plugin**
    

Navigate to your Redmine plugins directory:

```bash
cd /path/to/redmine/plugins  
git clone https://github.com/rickbarrette/redmine_qbo_lineitems.git  
cd redmine_qbo_lineitems  
  
# Optional: checkout a specific version  
git checkout <tag>
```


2.  **Install dependencies**
    
```bash
bundle install
```

3.  **Migrate your database**
    
```bash
bundle exec rake redmine:plugins:migrate RAILS_ENV=production
```

4.  **Restart Redmine**
    

Restart your application server (Puma, Passenger, etc.) to initialize the plugin hooks.

---

## Configuration

This plugin depends on the **Redmine QuickBooks Online** plugin.

Before using this plugin:

1.  Install and configure the parent plugin.
    
2.  Ensure your **QuickBooks Online** company file is connected.

3.  Sync accounts and items and set the default income account for new items in redmine_qbo's plugin settings

### Upgrading from a version that managed items and accounts

Items and accounts moved to redmine_qbo (2026.11.0). Update redmine_qbo and run the plugin migrations as usual: redmine_qbo finds the existing `items` and `accounts` tables and keeps using them, so no data is moved or lost. The Items and Accounts pages keep their URLs.

---

## Usage

1.  **Configure:** Ensure the parent QuickBooks Online plugin is connected to your company file.
    
2.  **Add Items:** On the issue page, use the new **Line Items** section to add billable products or services.
    
3.  **Generate Estimate:** When the work is complete, change the issue status to a state marked as **closed** in Redmine. The plugin will then trigger the creation of a new estimate in **QuickBooks Online**.
    

---

## Using the line item rows in other plugins

The line item scripts load on every page, so another plugin's form can reuse the rows (adding a row, removing one, a new row after the last one is filled in, and suggestions as you type). Use the same markup as `app/views/line_items/_issue_form.html.erb`: a `data-nested-form` wrapper, `.line-item` rows and a `.line-item-description` field, with an `.item-id-field` in the row for the picked product/service. Rows without a `.line-total` cell are left out of the totals.

| Hook | What it does |
| --- | --- |
| `data-autocomplete-url` on a `.line-item-description` field | Suggests from that URL instead of redmine_qbo's item search (`/items/autocomplete`). It gets `q` and answers with a JSON list of the same fields, plus optional `value` (the text put in the field, when it isn't the description) and `note` (a line shown under the suggestion). |
| `lineitem:select` jQuery event on the field | Fires when a suggestion is picked, with every field of the suggestion, so the form can fill in its own fields. |

redmine_qbo_purchase_requests uses both for its request form.

---

## License

> The MIT License (MIT)
> 
> Copyright (c) 2026 Rick Barrette
> 
> Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
> 
> The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
> 
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
