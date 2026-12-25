class FestivalsController < ApplicationController
  def index
    @department = Department.find_by!(code: params[:department_code])
    @festivals  = @department.festivals.order(:month, :name)
  end
end
