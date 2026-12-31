#The MIT License (MIT)
#
#Copyright (c) 2026 rick barrette
#
#Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
#
#The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
#
#THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

require File.expand_path('../test_helper', __dir__)

class LineItemPagesTest < Redmine::IntegrationTest
  include QboLineItemsTestHelper
  fixtures :journals, :journal_details

  def setup
    @issue = Issue.find(1)
  end

  def login(*permissions)
    allow(*permissions)
    reset!
    log_user('jsmith', 'jsmith')
  end

  def test_issue_page_lists_line_items_and_totals
    add_line(@issue, 'Brake pads', 2, 45)
    add_line(@issue, 'Rotor', 1, 120)
    child = Issue.generate!(project_id: 1, parent_issue_id: 1)
    add_line(child, 'Labor', 2, 100)
    login(:view_line_items)
    get '/issues/1'
    assert_response :success
    assert_select 'table.line-items-table tbody tr', 2
    assert_select 'table.line-items-table td', text: 'Brake pads'
    assert_select 'table.line-items-table tfoot', text: /\$210\.00/
    # The whole tree: these lines and the subtasks'
    assert_select 'table.line-items-table tfoot', text: /\$410\.00/
  end

  def test_line_items_are_hidden_without_view_line_items
    add_line(@issue)
    login
    get '/issues/1'
    assert_response :success
    assert_select 'table.line-items-table', 0
  end

  def test_edit_form_needs_a_line_item_permission
    login(:view_line_items)
    get '/issues/1'
    assert_select '.line-items-sheet', 0

    login(:add_line_items)
    get '/issues/1'
    assert_select '.line-items-sheet' do
      # A blank row to start, and a template for more
      assert_select 'tbody tr.line-item', 1
      assert_select 'template[data-nested-form-template]'
      assert_select 'button[data-nested-form-add]'
    end
  end

  def test_billed_and_uneditable_lines_are_locked
    billed = add_line(@issue, 'Billed line', 1, 10, billed: true)
    add_line(@issue)
    login(:delete_line_items)
    get '/issues/1'
    assert_select '.line-items-sheet' do
      assert_select 'tr.line-item.billed .line-item-billed-badge'
      assert_select 'input.line-item-description[disabled]', 2
      # Only the unbilled line can be removed; no adding without "Add line items"
      assert_select 'button.line-item-remove-button', 1
      assert_select 'button[data-nested-form-add]', 0
    end
    assert billed
  end

  def test_no_form_on_closed_issues
    login(:add_line_items, :edit_line_items)
    get '/issues/8'
    assert_response :success
    assert_select '.line-items-sheet', 0
  end

  def test_adding_lines_through_the_issue_form
    login(:view_line_items, :add_line_items)
    patch '/issues/1', params: { issue: { line_items_attributes: {
      '0' => { description: 'Brake pads', quantity: '2', unit_price: '45', item_id: '' },
      '1' => { description: '', quantity: '1', unit_price: '' }
    } } }
    assert_redirected_to '/issues/1'
    assert_equal ['Brake pads'], @issue.reload.line_items.map(&:description)

    get '/issues/1'
    assert_select '.journal-details li', text: /Line item Brake pads: 2 × \$45\.00 added/
  end

  def test_line_items_are_ignored_without_permissions
    login(:view_line_items)
    patch '/issues/1', params: { issue: { notes: 'Parts', line_items_attributes: {
      '0' => { description: 'Brake pads', quantity: '2', unit_price: '45' }
    } } }
    assert_redirected_to '/issues/1'
    assert_empty @issue.reload.line_items
  end

  def test_the_api_follows_the_same_rules
    with_settings rest_api_enabled: '1' do
      line = add_line(@issue)
      allow(:add_line_items)
      put '/issues/1.json', params: { issue: { line_items_attributes: [
        { id: line.id, description: 'Changed', quantity: '9', unit_price: '1' },
        { description: 'Rotor', quantity: '1', unit_price: '120' }
      ] } }, headers: credentials('jsmith')
      assert_response :no_content
      assert_equal ['Brake pads', 'Rotor'], @issue.reload.line_items.order(:id).map(&:description)
    end
  end

  def test_the_api_can_change_just_the_quantity
    with_settings rest_api_enabled: '1' do
      line = add_line(@issue)
      allow(:edit_line_items)
      put '/issues/1.json', params: { issue: { line_items_attributes: [{ id: line.id, quantity: '5' }] } },
                            headers: credentials('jsmith')
      assert_response :no_content
      assert_equal 5, line.reload.quantity
      assert_equal BigDecimal('225'), line.line_total.to_d
    end
  end

  def test_history_of_line_items_is_hidden_without_view_line_items
    journal = Journal.create!(journalized: @issue, user: User.find(2))
    JournalDetail.create!(journal: journal, property: 'line_item', prop_key: '1', value: 'Brake pads: 1 × $45.00')
    login
    get '/issues/1'
    assert_select '.journal-details li', text: /Brake pads/, count: 0
    login(:view_line_items)
    get '/issues/1'
    assert_select '.journal-details li', text: /Line item Brake pads: 1 × \$45\.00 added/
  end

  def test_closing_the_issue_bills_the_lines
    add_line(@issue)
    login(:view_line_items)
    assert_enqueued_with(job: BillLineItemsJob, args: [1]) do
      patch '/issues/1', params: { issue: { status_id: 5 } }
    end
  end

  # Bill Now (redmine_qbo) on an open issue; no employee is needed for line items
  def test_bill_now_bills_the_unbilled_lines
    @issue.update_columns(customer_id: create_customer.id, assigned_to_id: nil)
    Qbo.new(realm_id: '1').save!(validate: false) unless Qbo.exists?
    Role.find(1).add_permission!(:bill_issues)
    line = add_line(@issue)
    login(:view_line_items)
    assert_enqueued_with(job: BillLineItemsJob, args: [1]) { post '/bill/1' }
    assert_redirected_to '/issues/1'
    assert_match 'Jane Customer', flash[:notice]

    line.update_columns(billed: true)
    assert_no_enqueued_jobs(only: BillLineItemsJob) { post '/bill/1' }
    assert_equal I18n.t(:notice_billing_error_no_employee), flash[:error]
  end

  def test_issue_page_marks_billed_lines
    add_line(@issue, 'Billed line', 1, 10, billed: true)
    add_line(@issue)
    login(:view_line_items)
    get '/issues/1'
    assert_select 'table.line-items-table .line-item-billed-badge', 1
  end

  def footer_rows
    css_select('table.line-items-table tfoot tr').map { |row| row.css('td').map { |cell| cell.text.squish } }
  end

  def test_totals_split_billed_and_unbilled
    add_line(@issue, 'Billed line', 1, 10, billed: true)
    add_line(@issue, 'Unbilled line', 1, 90)
    child = Issue.generate!(project_id: 1, parent_issue_id: 1)
    add_line(child, 'Billed labor', 1, 200, billed: true)
    add_line(child, 'Unbilled labor', 1, 25)
    login(:view_line_items)
    get '/issues/1'
    assert_equal [['', 'Billed', 'Unbilled', ''], ['Total', '$10.00', '$90.00', '$100.00'],
                  ["Bug ##{child.id}: #{child.subject}", '$200.00', '$25.00', '$225.00'],
                  ['Running Total', '$210.00', '$115.00', '$325.00']], footer_rows
  end

  def test_totals_are_not_split_when_all_or_none_are_billed
    line = add_line(@issue)
    login(:view_line_items)
    get '/issues/1'
    assert_select 'table.line-items-table tfoot'
    assert_select '.line-items-billed-amount', 0

    line.update_columns(billed: true)
    get '/issues/1'
    assert_select '.line-items-billed-amount', 0
  end

  # The parent has no lines of its own, only its subtask does
  def test_running_total_without_own_lines
    child = Issue.generate!(project_id: 1, parent_issue_id: 1)
    add_line(child, 'Billed labor', 1, 200, billed: true)
    add_line(child, 'Unbilled labor', 1, 25)
    login(:view_line_items)
    get '/issues/1'
    assert_equal ["Bug ##{child.id}: #{child.subject}", 'Running Total'], footer_rows.drop(1).map(&:first)
  end

  # A subtask that's all billed, or not at all, says so when the running total is some of each
  def test_subtasks_say_whether_they_are_billed
    add_line(Issue.generate!(project_id: 1, parent_issue_id: 1), 'Rotor', 1, 200, billed: true)
    add_line(Issue.generate!(project_id: 1, parent_issue_id: 1), 'Fluid', 1, 25)
    login(:view_line_items)
    get '/issues/1'
    assert_equal [['$200.00', '', '$200.00'], ['', '$25.00', '$25.00'], ['$200.00', '$25.00', '$225.00']],
                 footer_rows.drop(1).map { |row| row.drop(1) }
  end

  def test_running_total_lists_each_subtask
    add_line(@issue, 'Brake pads', 1, 10)
    child = Issue.generate!(project_id: 1, parent_issue_id: 1, subject: 'Front Brakes')
    add_line(child, 'Rotor', 2, 100)
    grandchild = Issue.generate!(project_id: 1, parent_issue_id: child.id, subject: 'Bleed Brakes')
    add_line(grandchild, 'Fluid', 1, 25)
    Issue.generate!(project_id: 1, parent_issue_id: 1, subject: 'No line items')
    # Not visible to jsmith: counted, but not named
    hidden = Issue.generate!(project_id: 1, parent_issue_id: 1, subject: 'Secret work', author_id: 1, is_private: true)
    add_line(hidden, 'Hidden part', 1, 5)
    Role.find(1).update!(issues_visibility: 'default')
    login(:view_line_items)
    get '/issues/1'
    rows = css_select('table.line-items-table tfoot tr.line-items-subtask-total').map { |row| row.text.squish }
    assert_equal 3, rows.size
    assert_match(/##{child.id}: Front Brakes \$200\.00/, rows[0])
    assert_match(/##{grandchild.id}: Bleed Brakes \$25\.00/, rows[1])
    assert_equal 'Other issues $5.00', rows[2]
    # The grandchild is indented under its parent
    assert_equal %w[0 1 0], css_select('.line-items-subtask-total').map { |row| row['style'][/\d+/] }
    assert_select 'table.line-items-table tfoot', text: /\$240\.00/
  end

  def test_item_search_needs_add_or_edit
    login(:view_line_items)
    get '/items/autocomplete', params: { q: 'brake' }
    assert_response :forbidden
    login(:edit_line_items)
    get '/items/autocomplete', params: { q: 'brake' }
    assert_response :success
  end

  # ---- activity ----

  def test_activity_shows_line_item_changes
    login(:view_line_items, :add_line_items)
    patch '/issues/1', params: { issue: { line_items_attributes: {
      '0' => { description: 'Brake <pads>', quantity: '2', unit_price: '45' }
    } } }
    journal = @issue.journals.order(:id).last
    ['/activity', '/projects/ecookbook/activity', '/activity?user_id=2', '/users/2'].each do |page|
      get page
      assert_response :success
      assert_select "dt.icon-list a[href='/issues/1#change-#{journal.id}']", { count: 1, text: /#1 line items: / }, page
      assert_select 'dd .description', { text: 'Line item Brake <pads>: 2 × $45.00 added' }, page
    end
    get '/activity'
    assert_select 'input[name=show_line_items][checked]'
    assert_select 'dt.icon-list use[href*=?]', 'icon--list'
    get '/activity.atom', params: { show_line_items: 1 }
    assert_response :success
    assert_includes response.body, '45.00 added'

    login
    ['/activity', '/projects/ecookbook/activity'].each do |page|
      get page
      assert_select 'input[name=show_line_items]', 0
      assert_select 'dt.icon-list', 0
    end
  end
end
