class SpecialtiesController < ApplicationController
  def index
    @department  = Department.find_by!(code: params[:department_code])
    @specialties = @department.specialties.order(:kind, :name)
  end
end
