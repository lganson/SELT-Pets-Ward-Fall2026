# frozen_string_literal: true

# Shared helpers for building and validating inline care tasks submitted on pet and post creation forms.
module InlineCareTaskBuilder
  extend ActiveSupport::Concern

  private

  def collect_inline_task_entries(permitted)
    entries = []
    single_task = permitted[:new_care_task]
    entries << { source: :single, attrs: single_task } if inline_task_submitted?(single_task)

    Array(permitted[:new_care_tasks]).each do |task_attrs|
      next if task_attrs.blank?
      next unless task_attrs.to_h.values.any?(&:present?)

      entries << { source: :list, attrs: task_attrs }
    end
    entries
  end

  def inline_task_submitted?(attrs)
    return false unless attrs.present?

    attrs[:name].present? ||
      attrs[:duration].present? ||
      attrs[:notes].present? ||
      Array(attrs[:days_of_week]).reject(&:blank?).any? ||
      (attrs[:times_per_day].present? && attrs[:times_per_day].to_s != "1")
  end

  def build_care_task_from_attrs(attrs, pet)
    CareTask.new(
      pet: pet,
      name: attrs[:name],
      times_per_day: attrs.key?(:times_per_day) ? attrs[:times_per_day] : 1,
      duration: attrs[:duration].presence,
      notes: attrs[:notes].presence,
      days_of_week: attrs[:days_of_week].presence || []
    )
  end

  def build_submitted_care_task_form(attrs)
    return CareTask.new unless inline_task_submitted?(attrs)

    CareTask.new(
      pet_id: attrs[:pet_id],
      name: attrs[:name],
      times_per_day: attrs[:times_per_day].presence || 1,
      duration: attrs[:duration],
      notes: attrs[:notes],
      days_of_week: attrs[:days_of_week].presence || []
    )
  end

  def friendly_task_persistence_error(error)
    case error
    when ActiveRecord::RecordNotUnique
      "Care task has already been added for this pet"
    when ActiveRecord::RecordInvalid
      error.record&.errors&.full_messages&.to_sentence.presence || "Could not save care tasks"
    else
      "Could not save care tasks"
    end
  end

  def task_error_label(task)
    task.name.present? ? "Care task '#{task.name}'" : "Care task"
  end
end
