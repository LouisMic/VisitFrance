class ProfilesController < ApplicationController
  def switch
    session[:profile_id] = current_household.profiles.find(params[:id]).id
    redirect_back fallback_location: root_path
  end
end
