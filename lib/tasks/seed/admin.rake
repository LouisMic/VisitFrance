require_relative "../../seed_helpers"

namespace :seed do
  desc "Départements, préfectures et sous-préfectures (fichiers COG INSEE)"
  task admin: :environment do
    pref = SeedHelpers.category("prefecture", "Préfecture")
    sous = SeedHelpers.category("sous_prefecture", "Sous-préfecture")
    prefectures = {}

    SeedHelpers.csv(SeedHelpers.require_raw!("v_departement_*.csv")) do |r|
      Department.upsert({ code: r["DEP"], name: r["LIBELLE"], region: r["REG"], chef_lieu_insee: r["CHEFLIEU"] },
                        unique_by: :code)
      prefectures[r["DEP"]] = r["CHEFLIEU"]
    end
    puts "✓ #{Department.count} départements"

    prefectures.each_value { |insee| SeedHelpers.commune_place!(insee)&.add_category!(pref) }

    SeedHelpers.csv(SeedHelpers.require_raw!("v_arrondissement_*.csv")) do |r|
      next if r["CHEFLIEU"] == prefectures[r["DEP"]] # la préfecture est aussi chef-lieu de son arrondissement
      SeedHelpers.commune_place!(r["CHEFLIEU"])&.add_category!(sous)
    end
    puts "✓ #{pref.places.count} préfectures, #{sous.places.count} sous-préfectures"
  end
end
