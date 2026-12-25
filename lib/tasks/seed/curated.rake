CURATED_LISTS = {
  "vpah"  => { slug: "vpah",                    name: "Ville ou Pays d'art et d'histoire" },
  "pbvf"  => { slug: "plus_beaux_villages",     name: "Plus Beaux Villages de France" },
  "pcc"   => { slug: "petites_cites_caractere", name: "Petite Cité de Caractère" },
  "gsf"   => { slug: "grand_site_de_france",    name: "Grand Site de France" },
  "parcs" => { slug: "parc_naturel",            name: "Parc naturel" }
}.freeze

namespace :seed do
  desc "Importe une liste manuelle : bin/rails 'seed:curated[pbvf]' (lit data/curated/pbvf.csv)"
  task :curated, [:list] => :environment do |_, args|
    list = args[:list]
    config = CURATED_LISTS.fetch(list) { abort "Liste inconnue. Choix possibles : #{CURATED_LISTS.keys.join(', ')}" }
    abort "Fichier data/curated/#{list}.csv introuvable" unless File.exist?(SeedHelpers::CURATED.join("#{list}.csv"))

    cat = SeedHelpers.category(config[:slug], config[:name])
    PlaceCategory.where(category: cat).delete_all   # on repart de la version à jour du CSV
    ok = 0
    errors = []

    SeedHelpers.csv("#{list}.csv", dir: SeedHelpers::CURATED) do |r|
      name = r["nom"].to_s.strip
      next if name.empty?
      dep = SeedHelpers.normalize_department(r["departement"])
      insee = SeedHelpers.resolve_insee(r["insee"]) if r["insee"].present?
      insee ||= SeedHelpers.insee_from_name(r["commune"].presence || name, dep)

      unless insee
        errors << "#{name} (commune « #{r['commune'].presence || name} », dép. #{dep})"
        next
      end

      place = if r["type"].to_s.strip.downcase == "lieu"
                lat, lng = SeedHelpers.parse_coords("#{r['lat']}, #{r['lng']}")
                SeedHelpers.point_place!(source: "curated_#{list}", source_id: "#{dep}-#{name.parameterize}",
                                         name: name, insee: insee, lat: lat, lng: lng)
              else
                SeedHelpers.commune_place!(insee)
              end

      place.update!(description: r["description"]) if r["description"].present? && place.description.blank?
      place.add_category!(cat)
      ok += 1
    end

    puts "✓ #{config[:name]} : #{ok} lieux"
    if errors.any?
      puts "⚠️  #{errors.size} lignes non trouvées : corrige le nom de la commune ou remplis la colonne insee"
      errors.each { |e| puts "   - #{e}" }
    end
  end

  desc "Importe toutes les listes manuelles présentes dans data/curated/"
  task curated_all: :environment do
    CURATED_LISTS.each_key do |list|
      next unless File.exist?(SeedHelpers::CURATED.join("#{list}.csv"))
      Rake::Task["seed:curated"].reenable
      Rake::Task["seed:curated"].invoke(list)
    end
  end

  desc "Spécialités gastronomiques (data/curated/specialites.csv)"
  task specialites: :environment do
    file = "specialites.csv"
    unless File.exist?(SeedHelpers::CURATED.join(file))
      puts "… #{file} absent, étape ignorée"
      next
    end
    Specialty.delete_all
    ok = 0
    SeedHelpers.csv(file, dir: SeedHelpers::CURATED) do |r|
      dep = Department.find_by(code: SeedHelpers.normalize_department(r["departement"]))
      unless dep && r["nom"].present?
        puts "   ⚠️ ignorée : #{r.to_h.values.compact.join(' / ')}"
        next
      end
      Specialty.create!(department: dep, name: r["nom"].strip, kind: r["type"], label: r["label"], description: r["description"])
      ok += 1
    end
    puts "✓ #{ok} spécialités"
  end

  desc "Fêtes de villages (data/curated/fetes.csv)"
  task fetes: :environment do
    file = "fetes.csv"
    unless File.exist?(SeedHelpers::CURATED.join(file))
      puts "… #{file} absent, étape ignorée"
      next
    end
    ok = 0
    SeedHelpers.csv(file, dir: SeedHelpers::CURATED) do |r|
      dep = Department.find_by(code: SeedHelpers.normalize_department(r["departement"]))
      unless dep && r["nom"].present?
        puts "   ⚠️ ignorée : #{r.to_h.values.compact.join(' / ')}"
        next
      end
      festival = Festival.find_or_initialize_by(source_id: [dep.code, r["commune"], r["nom"]].join("-").parameterize)
      festival.update!(department: dep, name: r["nom"].strip, commune_name: r["commune"],
                       commune_insee: SeedHelpers.insee_from_name(r["commune"].to_s, dep.code),
                       month: r["mois"].presence&.to_i, period: r["periode"], url: r["url"])
      ok += 1
    end
    puts "✓ #{ok} fêtes"
  end
end
