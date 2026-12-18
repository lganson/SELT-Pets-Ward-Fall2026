# frozen_string_literal: true

# Issue #19: a post covers a span of days. The columns allow NULL so posts already on
# Heroku still migrate; the Post model requires both dates for new and edited posts.
class AddDateRangeToPosts < ActiveRecord::Migration[7.2]
  def change
    add_column :posts, :start_date, :date
    add_column :posts, :end_date, :date
  end
end
