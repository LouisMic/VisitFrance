require_relative "../../seed_helpers"

MH_COLS = {
  ref:        "Reference",
  title:      "Titre_editorial_de_la_notice",
  denom:      "Denomination_de_l_edifice",
  commune:    "Commune_forme_editoriale",
  insee:      "COG_Insee_lors_de_la_protection",
  protection: %w[Typologie_de_la_protection Date_et_typologie_de_la_protection]
}

namespace :seed do
  namespace :mh do
    desc "Étape 1 : importe les monuments CLASSÉS dans la table monuments"
    task import: :environment do
      rows = {}
      unresolved = 0

      SeedHelpers.csv("mh.csv") do |r|
        protection = MH_COLS[:protection].filter_map { |col| r[col].presence }.join(" ; ")
        next unless protection.match?(/class/i) # couvre aussi « classé partiellement »

        insee = SeedHelpers.resolve_insee(r[MH_COLS[:insee]])
        unresolved += 1 if insee.nil?
        name = r[MH_COLS[:title]].presence ||
               [r[MH_COLS[:denom]], r[MH_COLS[:commune]]].compact_blank.join(" — ")

        # Une clé par référence Mérimée : évite les doublons dans un même lot d'insertion
        rows[r[MH_COLS[:ref]]] = { merimee_ref: r[MH_COLS[:ref]], name: name,
                                   commune_insee: insee, protection: protection }
      end

      rows.values.each_slice(1000) { |slice| Monument.upsert_all(slice, unique_by: :merimee_ref) }
      puts "✓ #{rows.size} monuments classés importés (#{unresolved} sans commune retrouvée)"
    end

    desc "Étape 2 : rattache les monuments aux villes (règle des 3, sauf ville déjà présente)"
    task consolidate: :environment do
      cat = SeedHelpers.category("monuments_historiques", "Monuments historiques classés")
      created = enriched = skipped = 0

      Monument.where.not(commune_insee: nil).group(:commune_insee).count.each do |insee, count|
        place = Place.find_by(source: "commune", source_id: insee)

        if place
          enriched += 1
        elsif count >= 3
          place = SeedHelpers.commune_place!(insee) or next
          created += 1
        else
          skipped += 1
          next
        end

        place.add_category!(cat)
        Monument.where(commune_insee: insee).update_all(place_id: place.id)
        Place.reset_counters(place.id, :monuments)
      end

      puts "✓ #{created} villes créées, #{enriched} villes existantes enrichies, #{skipped} communes ignorées (< 3 monuments)"
    end
  end
end
