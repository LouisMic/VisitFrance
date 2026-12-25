require_relative "../../seed_helpers"

MUSEES_COLS = {
  id: "Identifiant", name: "Nom_officiel", city: "Ville", postal_code: "Code_postal",
  coords: "Coordonnees", atout: "Atout", histoire: "Histoire"
}

JARDINS_COLS = {
  id: "identifiant_deps", name: "nom_du_jardin", insee: "code_commune",
  lat: "latitude", lng: "longitude", description: "description",
  images: "images", credit: "mentions_legales"
}

namespace :seed do
  desc "Musées de France (base Muséofile)"
  task musees: :environment do
    cat = SeedHelpers.category("musee_de_france", "Musée de France")
    c = MUSEES_COLS
    total = from_coords = no_commune = no_dept = 0

    SeedHelpers.csv("musees.csv") do |r|
      total += 1
      lat, lng = SeedHelpers.parse_coords(r[c[:coords]])

      insee = SeedHelpers.insee_from_postal(r[c[:postal_code]], r[c[:city]])
      if insee.nil? && (insee = SeedHelpers.insee_from_coords(lat, lng))
        from_coords += 1
      end
      no_commune += 1 unless insee

      text = SeedHelpers.html_to_text(r[c[:atout]].presence || r[c[:histoire]])
      place = SeedHelpers.point_place!(
        source: "museofile", source_id: r[c[:id]],
        name: r[c[:name]].to_s.upcase_first, insee: insee, lat: lat, lng: lng,
        description: text.truncate(600, separator: " ").presence
      )
      place.add_category!(cat)
      no_dept += 1 if place.departments.empty?
    end

    puts "✓ #{total} musées (#{from_coords} retrouvés par coordonnées, #{no_commune} sans commune, #{no_dept} sans département)"
  end

  desc "Jardins remarquables"
  task jardins: :environment do
    cat = SeedHelpers.category("jardin_remarquable", "Jardin remarquable")
    c = JARDINS_COLS
    total = 0

    SeedHelpers.csv("jardins.csv") do |r|
      total += 1
      lat, lng = SeedHelpers.parse_coords("#{r[c[:lat]]}, #{r[c[:lng]]}")
      text = SeedHelpers.json_list(r[c[:description]]).map { |html| SeedHelpers.html_to_text(html) }.join(" ")

      SeedHelpers.point_place!(
        source: "jardins_remarquables", source_id: r[c[:id]],
        name: r[c[:name]], insee: SeedHelpers.resolve_insee(r[c[:insee]]), lat: lat, lng: lng,
        description: text.truncate(600, separator: " ").presence,
        image_url: SeedHelpers.json_list(r[c[:images]]).first,
        image_credit: SeedHelpers.json_list(r[c[:credit]]).first
      ).add_category!(cat)
    end

    puts "✓ #{total} jardins remarquables"
  end
end
