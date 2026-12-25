class DepartmentsController < ApplicationController
  def index
    @departments = Department.order(:code)
    @progress = Progress.new(current_profile).by_department
    @map_data = @departments.to_h { |d| [d.code, { name: d.name, ratio: @progress[d.id] }] }
  end

  def show
    @department = Department.find_by!(code: params[:code])
    @progress = Progress.new(current_profile)
    @ratio = @progress.by_department[@department.id]
    @places = @department.places.visible_to(current_household).includes(:categories).order(:name)
    @statuses = @progress.statuses_for(@places.map(&:id))
    @markers = @places.select(&:lat).map do |p|
      { id: p.id, name: p.name, lat: p.lat.to_f, lng: p.lng.to_f,
        status: @progress.status(@statuses[p.id]), url: place_path(p) }
    end
  end
end
