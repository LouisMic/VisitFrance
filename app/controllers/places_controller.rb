class PlacesController < ApplicationController
  def show
    @place = Place.visible_to(current_household).find(params[:id])
    progress = Progress.new(current_profile)
    statuses = progress.statuses_for([@place.id])[@place.id]
    @status = progress.status(statuses)
    # Profil individuel : formulaire modifiable. Profil famille : lecture seule.
    @own = current_profile.family? ? nil : (statuses&.dig(current_profile.id) || PlaceStatus.new)
  end

  def new
    @categories = Category.order(:name)
  end

  def create
    data = params.require(:place).permit(:name, :description, :category_id, :new_category, :commune, :department_code, :global)
    department = Department.find_by!(code: data[:department_code])
    commune = Place.geocode_commune(data[:commune], department.code)

    if commune.nil? || data[:name].blank?
      @categories = Category.order(:name)
      flash.now[:alert] = "Commune introuvable dans ce département (ou nom manquant)."
      render :new, status: :unprocessable_entity
      return
    end

    global = Current.user.admin? && data[:global] == "1"
    place = Place.create!(
      name: data[:name], description: data[:description].presence,
      commune_insee: commune["code"],
      lng: commune.dig("centre", "coordinates", 0), lat: commune.dig("centre", "coordinates", 1),
      counts_in_progress: true, source: "manual", source_id: SecureRandom.uuid,
      owner_household: global ? nil : current_household
    )
    place.departments << department

    category = if data[:new_category].present?
                 Category.find_or_create_by!(slug: data[:new_category].parameterize(separator: "_")) do |c|
                   c.name = data[:new_category].strip
                   c.counts_in_progress = true
                 end
               elsif data[:category_id].present?
                 Category.find(data[:category_id])
               end
    place.categories << category if category

    redirect_to department_path(department), notice: "« #{place.name} » ajouté."
  end
end
