#The MIT License (MIT)
#
#Copyright (c) 2026 rick barrette
#
#Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
#
#The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
#
#THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

# An update to an issue that added, changed or removed line items, as an event on the activity page (Line items).
# It reads the issue's history (Redmine's journals); Redmine's own activity shows only updates with a note or a new
# status. Not a subclass of Journal: they'd share their event options.
class LineItemJournal < ApplicationRecord
  self.table_name = 'journals'

  belongs_to :issue, foreign_key: :journalized_id
  belongs_to :user
  has_many :line_item_details, -> { where(property: 'line_item').order(:id) },
           class_name: 'JournalDetail', foreign_key: :journal_id

  include Redmine::Acts::Event unless respond_to?(:acts_as_event)
  # Grouped with the issue's other events of the day, as Redmine does. The icon is one of Redmine's own.
  acts_as_event title: :activity_title, description: :activity_description, datetime: :created_on, author: :user,
                group: :issue, type: 'list',
                url: ->(j) { { controller: 'issues', action: 'show', id: j.journalized_id, anchor: "change-#{j.id}" } }

  def self.visible_to?(user)
    user.allowed_to?(:view_line_items, nil, global: true)
  end

  # What Redmine::Activity::Fetcher reads for a project's activity page. No permission here: View line items counts
  # in any project (see visible_to? and ActivityFetcherPatch).
  def self.activity_provider_options
    { 'line_items' => { permission: nil } }
  end

  # The updates user may see from..to, or with last_by_project each project's latest: [[project id, time], ...]
  def self.find_events(_event_type, user, from, to, options)
    return [] unless visible_to?(user)

    journals = Journal.visible(user, options)
                      .where(journalized_type: 'Issue')
                      .where(id: JournalDetail.where(property: 'line_item').select(:journal_id))
    journals = journals.where(user_id: options[:author].id) if options[:author]
    journals = journals.where('journals.created_on >= ?', from) if from
    journals = journals.where('journals.created_on <= ?', to) if to
    return journals.group('projects.id').maximum('journals.created_on').to_a if options[:last_by_project]

    scope = where(id: journals.select(:id)).preload(:user, :line_item_details, issue: %i[project tracker]).order(id: :desc)
    scope = scope.limit(options[:limit]) if options[:limit]
    scope.to_a
  end

  delegate :project, to: :issue

  def readonly?
    true
  end

  def activity_title
    I18n.t(:label_activity_line_items, issue: "#{issue.tracker} ##{issue.id}", subject: issue.subject)
  end

  # Each change on its own line, in the words of the issue's history. Plain text: the page escapes and shortens it.
  def activity_description
    label = I18n.t(:label_line_item)
    line_item_details.map do |detail|
      key = if detail.old_value.blank? then :text_journal_added
            else detail.value.blank? ? :text_journal_deleted : :text_journal_changed
            end
      I18n.t(key, label: label, old: detail.old_value, new: detail.value, value: detail.value)
    end.join("\n")
  end
end
