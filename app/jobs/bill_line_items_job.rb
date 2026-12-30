#The MIT License (MIT)
#
#Copyright (c) 2026 rick barrette
#
#Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
#
#The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
#
#THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

class BillLineItemsJob < ActiveJob::Base
  queue_as :default
  retry_on StandardError, wait: 5.minutes, attempts: 5

  # Creates an estimate for a line items attached to an issue, and then marking those entries as billed in Redmine.
  # Triggered when an issue is closed, or by Bill Now while it's still open (partial billing).
  # Takes an issue id (jobs queued by older versions pass the Issue itself, which still works)
  def perform(issue_or_id)
    issue = issue_or_id.is_a?(Issue) ? issue_or_id : Issue.find_by(id: issue_or_id)
    return unless issue&.customer

    log "Starting billing for issue ##{issue.id}"
    RedmineQbo::BillingLock.with(issue, 'line items') do
      unbilled_entries = issue.line_items.where(billed: [false, nil]).to_a
      return if unbilled_entries.blank?

      create_estimate(issue, unbilled_entries)

      # Only mark billed AFTER successful QBO creation, and only the lines on the estimate: one added to the
      # issue meanwhile is left for the next billing
      LineItem.where(id: unbilled_entries.map(&:id)).update_all(billed: true)
    end

    log "Completed billing of for issue ##{issue.id}"
    Qbo.update_time_stamp
  rescue => e
    log "Billing failed for issue ##{issue&.id || issue_or_id} - #{e.message}"
    raise e
  end

  private

  # Creates the QuickBooks estimate with redmine_qbo's estimate writer, which writes every estimate: a first line
  # saying where the lines came from, then the unbilled line items. Its QuickBooks custom fields get what other
  # plugins give for the work order through redmine_qbo's issue values hook (e.g. redmine_qbo_vehicles: VIN
  # and mileage).
  def create_estimate(issue, unbilled_entries)
    log "Creating estimate in QBO for #{issue.customer.name} from issue ##{issue.id}"
    memo = "Added from: #{issue.tracker} ##{issue.id}: #{issue.subject}"
    # As on redmine_qbo's time activities
    memo += " (Partial @ #{issue.done_ratio}%)" unless issue.closed?

    lines = [{ description: memo }]
    unbilled_entries.each do |entry|
      lines << {
        item_id: entry.item_id,
        description: entry.description,
        quantity: entry.quantity,
        rate: entry.unit_price,
        # Taxable unless the item says otherwise (or the line has no item)
        taxable: entry.item.nil? || entry.item.taxable != false
      }
    end

    # { field_id => { issue_id => value } } -> { field_id => value } for this issue
    custom_fields = RedmineQboBilling::IssueValues.values_for([issue])
                                                  .transform_values { |by_issue| by_issue[issue.id.to_s] }
                                                  .reject { |_, value| value.blank? }
    estimate = RedmineQboBilling::EstimateWriter.create_estimate(customer: issue.customer, lines: lines, private_note: memo,
                                                                  custom_fields: custom_fields,
                                                                  request_id: request_id(issue, unbilled_entries))
    log "Created estimate ##{estimate.doc_number}"
    skip_follow_up(estimate)
  end

  # The work is already being done, so there's no answer to chase: on a long job the estimate stays pending until the
  # invoice. The estimate is in QuickBooks by now, so a failure here never fails the billing.
  def skip_follow_up(estimate)
    follow_ups = RedmineQboBilling::EstimateFollowUps
    # Older versions of redmine_qbo can't skip one
    follow_ups.skip(estimate.id) if follow_ups.respond_to?(:skip)
  rescue StandardError => e
    log "Could not take estimate ##{estimate.doc_number} off the follow-ups: #{e.message}"
  end

  # Repeated by a retry of the same unchanged lines on the same day, so an estimate whose answer was lost isn't made
  # twice. Lines edited since (e.g. set back to unbilled) get a new one.
  def request_id(issue, entries)
    RedmineQbo::RequestId.options('line items', Date.today, issue.id, issue.customer_id,
                                  entries.sort_by(&:id).map { |e| [e.id, e.quantity, e.unit_price, e.updated_at.to_i] })
  end

  def log(msg)
    Rails.logger.info "[BillLineItemsJob] #{msg}"
  end
end