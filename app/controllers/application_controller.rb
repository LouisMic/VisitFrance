class ApplicationController < ActionController::Base
  include Authentication
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  helper_method :current_household, :current_profile

  private

  def current_household
    Current.user&.household
  end

  def current_profile
    @current_profile ||= current_household&.profiles&.find_by(id: session[:profile_id]) ||
                         current_household&.profiles&.order(:id)&.first
  end
end
