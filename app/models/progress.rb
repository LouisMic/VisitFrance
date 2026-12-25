class Progress
  DONE    = %w[fait a_refaire].freeze
  WEIGHTS = { "faible" => 1, "moyen" => 2, "eleve" => 3 }.freeze
  COLORS  = [
    { bg: "#FFFFCC", fg: "#1A1A1A" },   # 0–20 %
    { bg: "#A1DAB4", fg: "#1A1A1A" },   # 20–40 %
    { bg: "#41B6C4", fg: "#1A1A1A" },   # 40–60 %
    { bg: "#225EA8", fg: "#FFFFFF" },   # 60–80 %
    { bg: "#0C2C84", fg: "#FFFFFF" }    # 80–100 %
  ].freeze
  NO_DATA = { bg: "#E0E0E0", fg: "#1A1A1A" }.freeze

  def self.color_for(ratio)
    return NO_DATA if ratio.nil?
    COLORS[[((ratio * 100).round(6) / 20).floor, 4].min]
  end

  attr_reader :profile, :member_ids

  def initialize(profile)
    @profile = profile
    ids = profile.family? ? profile.members.ids : [profile.id]
    @member_ids = ids.presence || [profile.id]
  end

  # { place_id => { profile_id => PlaceStatus } }
  def statuses_for(place_ids)
    PlaceStatus.where(profile_id: member_ids, place_id: place_ids)
               .group_by(&:place_id)
               .transform_values { |list| list.index_by(&:profile_id) }
  end

  # Statut affiché : celui du profil, ou le statut combiné pour un profil famille
  def status(place_statuses)
    list = entries(place_statuses).map(&:first)
    return list.first if list.size == 1
    interested = list - ["pas_interesse"]
    return "pas_interesse" if interested.empty?
    done = interested.count { |s| DONE.include?(s) }
    return "fait" if done == interested.size
    return "a_faire" if done.zero?
    "a_faire_par_un_membre"
  end

  # { department_id => ratio entre 0 et 1, ou nil si aucun lieu compté }
  def by_department
    rows = PlaceDepartment.joins(:place)
                          .where(places: { counts_in_progress: true, owner_household_id: [nil, profile.household_id] })
                          .pluck(:department_id, :place_id)
    statuses = statuses_for(rows.map(&:last).uniq)
    totals = Hash.new { |hash, key| hash[key] = [0.0, 0.0] }

    rows.each do |department_id, place_id|
      result = score(statuses[place_id])
      next if result.nil?               # « Pas intéressé » pour tout le monde : hors calcul
      done, weight = result
      totals[department_id][0] += done * weight
      totals[department_id][1] += weight
    end
    totals.transform_values { |num, den| den.zero? ? nil : num / den }
  end

  private

  # Une paire [statut, priorité] par membre ; sans ligne en base : « à faire », « moyen »
  def entries(place_statuses)
    member_ids.map do |pid|
      s = place_statuses&.dig(pid)
      [s&.status || "a_faire", s&.priority || "moyen"]
    end
  end

  # [part des membres qui l'ont fait, poids moyen] ou nil si le lieu est exclu
  def score(place_statuses)
    interested = entries(place_statuses).reject { |st, _| st == "pas_interesse" }
    return nil if interested.empty?
    done   = interested.count { |st, _| DONE.include?(st) }.to_f / interested.size
    weight = interested.sum { |_, pr| WEIGHTS[pr] }.to_f / interested.size
    [done, weight]
  end
end
