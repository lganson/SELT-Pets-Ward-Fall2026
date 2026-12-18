# frozen_string_literal: true

# CareTask represents a recurring routine configured for a pet (req 8c, 8d).
# Each care task belongs to a specific pet, is unique per pet, and can be attached to posts.
class CareTask < ApplicationRecord
  VALID_DAYS = %w[Mon Tue Wed Thu Fri Sat Sun].freeze

  belongs_to :pet
  has_many :post_care_tasks, dependent: :destroy
  has_many :posts, through: :post_care_tasks
  # Issue #40: the times a booked sitter recorded doing this task.
  has_many :task_executions, dependent: :destroy

  alias_attribute :duration_minutes, :duration
  alias_attribute :recurrences_per_day, :times_per_day

  before_validation :strip_name
  # Issue #50: the photo field makes the post form multipart, and browsers send textarea line breaks as CRLF there:
  # https://html.spec.whatwg.org/multipage/form-control-infrastructure.html#multipart-form-data
  before_validation :normalize_note_line_endings

  validates :name, presence: true,
                   uniqueness: {
                     scope: :pet_id,
                     case_sensitive: false,
                     message: "has already been added for this pet"
                   }
  validates :times_per_day, presence: true,
                            numericality: {
                              only_integer: true,
                              greater_than_or_equal_to: 1,
                              message: "must be at least 1",
                              allow_nil: true
                            }
  validates :duration, numericality: {
                         only_integer: true,
                         greater_than: 0,
                         message: "must be greater than 0"
                       }, allow_nil: true
  validate :validate_days_of_week

  def days_of_week=(values)
    parsed = Array(values).compact.map(&:to_s).reject(&:blank?).uniq
    write_attribute(:days_of_week, parsed)
  end

  def days_of_week
    read_attribute(:days_of_week) || []
  end

  def daily?
    days_of_week.blank? || days_of_week.size >= 7
  end

  def times_per_week
    per_day = times_per_day.to_i
    if daily?
      per_day * 7
    else
      days_of_week.size * per_day
    end
  end

  def schedule_summary
    per_day = times_per_day.to_i
    if daily?
      "x #{per_day}/day"
    else
      "x #{times_per_week}/week on #{days_of_week.join(', ')}"
    end
  end

  def summary
    if duration.present? && duration.positive?
      "#{name} #{schedule_summary}, #{duration} min"
    else
      "#{name} #{schedule_summary}"
    end
  end

  def display_with_details
    details = summary
    details += " (for #{pet.name})" if pet.present?
    details += " - #{notes}" if notes.present?
    details
  end

  private

  # "\r\n" to "\n", so notes read the same however the form was sent.
  def normalize_note_line_endings
    self.notes = notes.gsub("\r\n", "\n") if notes
  end

  def strip_name
    self.name = name&.strip
  end

  def validate_days_of_week
    return if days_of_week.blank?

    invalid = days_of_week - VALID_DAYS
    return if invalid.empty?

    errors.add(:days_of_week, "contains invalid days: #{invalid.join(', ')}")
  end
end
