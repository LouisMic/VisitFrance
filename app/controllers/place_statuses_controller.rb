class PlaceStatusesController < ApplicationController
  def update
    place = Place.visible_to(current_household).find(params[:place_id])
    unless current_profile.family?
      status = PlaceStatus.find_or_initialize_by(profile: current_profile, place: place)
      status.update!(params.require(:place_status).permit(:status, :priority))
    end
    redirect_to place_path(place), status: :see_other
  end
end
