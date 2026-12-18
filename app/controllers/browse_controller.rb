# frozen_string_literal: true

# Issue #27: Browse open care requests
class BrowseController < ApplicationController
  PAGE_SIZE = 20

  before_action :require_login
  def index
    @query = params[:q].to_s.strip
    @filters = filter_params.to_h.symbolize_keys
    @active_filters = @filters.values.any?(&:present?)
    # Issue #35: PostPolicy::Scope keeps friends-only posts for the owner's friends.
    # Issue #46: Post.search filters open posts by keyword.
    # Issue #47: Post.filter_by filters open posts by service, place, date overlap, and max price.
    # with_attached_image eager-loads the Active Storage image so cards don't query per post:
    # https://guides.rubyonrails.org/active_storage_overview.html#n-1-queries
    # https://github.com/varvet/pundit#scopes
    @page = [ params[:page].to_i, 1 ].max
    base_scope = policy_scope(Post.open.search(@query).filter_by(@filters))
    @total_count = base_scope.count
    @posts = base_scope
             .includes(pets: { photo_attachment: :blob })
             .with_attached_image
             .limit(PAGE_SIZE)
             .offset((@page - 1) * PAGE_SIZE)
    @next_page = (@page * PAGE_SIZE < @total_count) ? @page + 1 : nil
    return unless turbo_frame_request_id == "browse_page_#{@page}"

    render partial: "browse/page"
  end

  private

  def filter_params
    params.permit(:service_type, :place, :start_date, :end_date, :max_price)
  end
end
