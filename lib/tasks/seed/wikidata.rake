VPAH_LABELS = ["Ville d'art et d'histoire", "ville d'art et d'histoire",
               "Pays d'art et d'histoire",  "pays d'art et d'histoire"].flat_map { |l| [l, l.tr("'", "’")] }

namespace :wikidata do
  # ============ Communes et musées : liaison, photo, article ============

  desc "Communes : identifiant Wikidata, photo, article Wikipédia"
  task communes: :environment do
    places = Place.where(source: "commune").index_by(&:source_id)
    found = 0
    places.keys.each_slice(200) do |codes|
      rows = Wikidata.sparql(<<~SPARQL)
        SELECT ?item ?insee ?image ?frwiki WHERE {
          VALUES ?insee { #{Wikidata.values(codes)} }
          ?item wdt:P374 ?insee .
          FILTER NOT EXISTS { ?item wdt:P576 [] }   # exclut les anciennes communes dissoutes
          OPTIONAL { ?item wdt:P18 ?image }
          #{Wikidata::FRWIKI}
        }
      SPARQL
      rows.group_by { |r| r["insee"] }.each do |insee, group|
        Wikidata.link_row!(places[insee], Wikidata.best(group))
        found += 1
      end
      print "."
      sleep 1
    end
    puts "\n✓ #{found}/#{places.size} communes liées à Wikidata"
  end

  desc "Musées : identifiant Wikidata, photo, article Wikipédia"
  task musees: :environment do
    places = Place.where(source: "museofile").index_by(&:source_id)
    found = 0
    places.keys.each_slice(200) do |ids|
      rows = Wikidata.sparql(<<~SPARQL)
        SELECT ?item ?museofile ?image ?frwiki WHERE {
          VALUES ?museofile { #{Wikidata.values(ids)} }
          ?item wdt:P539 ?museofile .
          OPTIONAL { ?item wdt:P18 ?image }
          #{Wikidata::FRWIKI}
        }
      SPARQL
      rows.group_by { |r| r["museofile"] }.each do |id, group|
        Wikidata.link_row!(places[id], Wikidata.best(group))
        found += 1
      end
      print "."
      sleep 1
    end
    puts "\n✓ #{found}/#{places.size} musées liés à Wikidata"
  end

  # ============ Monuments isolés notables ============

  namespace :monuments do
    desc "Récupère notoriété, coordonnées, photo et article de chaque monument classé"
    task fetch: :environment do
      refs = Monument.pluck(:merimee_ref)
      found = communes = 0
      refs.each_slice(300) do |slice|
        rows = Wikidata.sparql(<<~SPARQL)
          SELECT ?item ?itemLabel ?ref ?sitelinks ?coord ?image ?frwiki ?itemInsee WHERE {
            VALUES ?ref { #{Wikidata.values(slice)} }
            ?item wdt:P380 ?ref ; wikibase:sitelinks ?sitelinks .
            OPTIONAL { ?item wdt:P374 ?itemInsee }   # la fiche Wikidata est une commune
            OPTIONAL { ?item wdt:P625 ?coord }
            OPTIONAL { ?item wdt:P18 ?image }
            #{Wikidata::FRWIKI}
            SERVICE wikibase:label { bd:serviceParam wikibase:language "fr". }
          }
        SPARQL
        rows.group_by { |r| r["ref"] }.each do |ref, group|
          row = group.max_by { |r| r["sitelinks"].to_i }
          is_commune = row["itemInsee"].present?
          communes += 1 if is_commune
          lat, lng = Wikidata.parse_point(row["coord"])
          Monument.where(merimee_ref: ref).update_all(
            wikidata_id: Wikidata.qid(row["item"]),
            sitelinks: is_commune ? nil : row["sitelinks"].to_i,   # notoriété non pertinente pour une commune
            wikidata_label: Wikidata.label(row), lat: lat, lng: lng,
            commons_file: Wikidata.commons_file(row["image"]), frwiki: row["frwiki"]
          )
          found += 1
        end
        print "."
        sleep 1
      end
      puts "\n✓ #{found}/#{refs.size} monuments liés à Wikidata (#{communes} fiches-communes sans notoriété retenue)"
    end

    desc "Aperçu pour choisir le seuil : bin/rails wikidata:monuments:preview MIN_SITELINKS=10"
    task preview: :environment do
      isolated = Monument.where(place_id: nil).where.not(sitelinks: nil)
      puts "Monuments isolés liés à Wikidata : #{isolated.count}\n\n"
      [3, 5, 8, 10, 15, 20, 30].each do |t|
        puts "  ≥ #{t.to_s.rjust(2)} langues : #{isolated.where('sitelinks >= ?', t).count.to_s.rjust(5)} monuments"
      end

      threshold = ENV.fetch("MIN_SITELINKS", 10).to_i
      show = ->(m) { puts "  #{m.sitelinks.to_s.rjust(3)} · #{m.wikidata_label || m.name} (#{m.commune_insee})" }
      puts "\nLes plus justes au seuil #{threshold} :"
      isolated.where("sitelinks >= ?", threshold).order(:sitelinks).limit(15).each(&show)
      puts "\nJuste en dessous (seraient exclus) :"
      isolated.where("sitelinks < ?", threshold).order(sitelinks: :desc).limit(15).each(&show)
      puts "\nLes plus connus :"
      isolated.order(sitelinks: :desc).limit(10).each(&show)
    end

    desc "Transforme en lieux les monuments isolés au-dessus du seuil"
    task promote: :environment do
      threshold = ENV.fetch("MIN_SITELINKS", 10).to_i
      cat = SeedHelpers.category("monuments_historiques", "Monuments historiques classés")
      created = 0
      Monument.where(place_id: nil).where("sitelinks >= ?", threshold).find_each do |m|
        place = Place.find_by(wikidata_id: m.wikidata_id) ||
                SeedHelpers.point_place!(source: "merimee", source_id: m.merimee_ref,
                                         name: m.wikidata_label || m.name, insee: m.commune_insee,
                                         lat: m.lat, lng: m.lng, wikidata_id: m.wikidata_id)
        Wikidata.link!(place, qid: m.wikidata_id, file: m.commons_file, frwiki: m.frwiki)
        place.add_category!(cat)
        m.update!(place: place)
        created += 1
      end
      puts "✓ #{created} monuments isolés promus en lieux (seuil : #{threshold} langues)"
    end

    desc "Annule la promotion sous un nouveau seuil : bin/rails wikidata:monuments:demote MIN_SITELINKS=15"
    task demote: :environment do
      threshold = ENV.fetch("MIN_SITELINKS", 10).to_i
      places = Place.where(source: "merimee").joins(:monuments).where("monuments.sitelinks < ?", threshold).distinct
      count = places.count
      places.find_each(&:destroy)
      puts "✓ #{count} lieux retirés"
    end
  end

  # ============ UNESCO ============

  desc "Sites UNESCO en France, découpés par composante"
  task unesco: :environment do
    cat = SeedHelpers.category("unesco", "Patrimoine mondial UNESCO")
        Place.where(source: "unesco").destroy_all                 # supprime les lieux UNESCO créés par cette tâche
    PlaceCategory.where(category: cat).delete_all             # retire le label UNESCO des autres lieux
    rows = Wikidata.sparql(<<~SPARQL)
      SELECT ?item ?itemLabel ?whs ?isWhs ?coord ?image ?frwiki ?insee WHERE {
        ?item wdt:P757 ?whs ; wdt:P17 wd:Q142 .
        OPTIONAL { ?item wdt:P31 wd:Q9259 . BIND(true AS ?isWhs) }   # l'élément « bien » lui-même
        OPTIONAL { ?item wdt:P625 ?coord }
        OPTIONAL { ?item wdt:P18 ?image }
        OPTIONAL { ?item wdt:P374 ?insee }
        #{Wikidata::FRWIKI}
        SERVICE wikibase:label { bd:serviceParam wikibase:language "fr,en". }
      }
    SPARQL
    items = rows.group_by { |r| r["item"] }.map { |_, g| Wikidata.best(g) }

    placed = skipped = 0
    unplaced = []
    # "868-012" => "868" ; "1321rev-003" => "1321" ; "1133ter" => "1133"
    groups = items.group_by { |r| r["whs"].split("-").first.sub(/(bis|ter|quater|rev)\z/i, "") }

    groups.each_value do |group|
      parent  = group.find { |r| r["isWhs"] } || group.find { |r| !r["whs"].include?("-") } || group.first
      members = group - [parent]
      members = [parent] if members.empty?   # bien d'un seul tenant
      bien = Wikidata.label(parent) || parent["whs"]

      members.each_with_index do |row, i|
        qid = Wikidata.qid(row["item"])
        place = Place.find_by(wikidata_id: qid)
        place ||= SeedHelpers.commune_place!(row["insee"]) if row["insee"]
        unless place
          lat, lng = Wikidata.parse_point(row["coord"])
          insee = SeedHelpers.insee_from_coords(lat, lng)
          if insee.nil?                         # pas de coordonnées, ou hors département (Nouvelle-Calédonie…)
            skipped += 1
            unplaced << (Wikidata.label(row) || qid)
            next
          end
          place = SeedHelpers.point_place!(source: "unesco", source_id: qid, name: Wikidata.label(row) || bien,
                                           insee: insee, lat: lat, lng: lng, wikidata_id: qid)
          sleep 0.1
        end

        Wikidata.link_row!(place, row)
        place.add_category!(cat)
        extra = { "unesco_id" => row["whs"], "unesco_bien" => bien }
        extra["unesco_composante"] = "#{i + 1}/#{members.size}" if members.size > 1
        place.update!(details: place.details.merge(extra))
        placed += 1
      end
    end

    puts "✓ #{groups.size} biens UNESCO, #{placed} lieux placés, #{skipped} non placés"
    puts "  Non placés : #{unplaced.first(20).join(', ')}" if unplaced.any?
  end

  desc "Compléments UNESCO saisis à la main (data/curated/unesco_manual.yml)"
  task unesco_manual: :environment do
    cat = SeedHelpers.category("unesco", "Patrimoine mondial UNESCO")
    YAML.load_file(Rails.root.join("data/curated/unesco_manual.yml")).each do |e|
      insee = SeedHelpers.insee_from_name(e["commune"], e["departement"])
      unless insee
        puts "⚠️  Commune introuvable : #{e['commune']} (#{e['departement']})"
        next
      end

      place = if e["existing_place"]
                Place.joins(:departments).where(departments: { code: e["departement"] }).find_by(name: e["existing_place"])
              end
      place ||= if e["commune_place"]
                  SeedHelpers.commune_place!(insee)
                else
                  SeedHelpers.point_place!(source: "unesco_manual", source_id: e["name"].parameterize,
                                           name: e["name"], insee: insee)
                end

      place.add_category!(cat)
      place.update!(details: place.details.merge("unesco_bien" => e["bien"]))
      puts "✓ #{place.name} ← #{e['bien']}"
    end
  end

  desc "Liste les biens UNESCO et leur nombre de lieux, pour vérification"
  task unesco_report: :environment do
    Place.where("details->>'unesco_bien' IS NOT NULL")
         .group(Arel.sql("details->>'unesco_bien'")).count
         .sort_by { |bien, _| bien.to_s }
         .each { |bien, n| puts "#{n.to_s.rjust(3)}  #{bien}" }
  end

  # ============ Villes et Pays d'art et d'histoire ============

  desc "Villes et Pays d'art et d'histoire (via Wikidata)"
  task vpah: :environment do
    cat = SeedHelpers.category("vpah", "Ville ou Pays d'art et d'histoire")
    labels = VPAH_LABELS.map { |l| %("#{l}"@fr) }.join(" ")
    rows = Wikidata.sparql(<<~SPARQL)
      SELECT ?item ?itemLabel ?insee ?coord ?image ?frwiki WHERE {
        VALUES ?dlabel { #{labels} }
        ?designation rdfs:label ?dlabel .
        { ?item wdt:P1435 ?designation } UNION { ?item wdt:P166 ?designation }
        FILTER NOT EXISTS { ?item wdt:P576 [] }
        OPTIONAL { ?item wdt:P374 ?insee }
        OPTIONAL { ?item wdt:P625 ?coord }
        OPTIONAL { ?item wdt:P18 ?image }
        #{Wikidata::FRWIKI}
        SERVICE wikibase:label { bd:serviceParam wikibase:language "fr". }
      }
    SPARQL

    if rows.empty?
      puts "⚠️  Aucun résultat : le label n'est pas modélisé ainsi dans Wikidata. On passera par une liste manuelle."
      next
    end

    villes = pays = skipped = 0
    rows.group_by { |r| r["item"] }.each_value do |group|
      row = Wikidata.best(group)
      if row["insee"] && (place = SeedHelpers.commune_place!(row["insee"]))
        villes += 1
      else
        lat, lng = Wikidata.parse_point(row["coord"])
        insee = SeedHelpers.insee_from_coords(lat, lng)
        if insee.nil?
          skipped += 1
          next
        end
        qid = Wikidata.qid(row["item"])
        place = SeedHelpers.point_place!(source: "vpah_pays", source_id: qid, name: Wikidata.label(row) || qid,
                                         insee: insee, lat: lat, lng: lng, wikidata_id: qid)
        pays += 1
        sleep 0.1
      end
      Wikidata.link_row!(place, row)
      place.add_category!(cat)
    end
    puts "✓ #{villes} villes, #{pays} pays (#{skipped} sans localisation). Attendu : environ 200 au total."
  end

  # ============ Photos et descriptions ============

  desc "Remplit photos (avec crédits) et descriptions manquantes"
  task media: :environment do
    todo = Place.where(image_url: nil).where("details->>'commons_file' IS NOT NULL")
    files = todo.pluck(Arel.sql("details->>'commons_file'")).uniq
    puts "Crédits photo : #{files.size} fichiers à interroger…"
    credits = Wikidata.commons_credits(files)
    photos = 0
    todo.find_each do |p|
      file = p.details["commons_file"]
      p.update!(image_url: Wikidata.commons_url(file), image_credit: credits[file] || "Wikimedia Commons")
      photos += 1
    end

    descriptions = 0
    Place.where(description: [nil, ""]).where("details->>'frwiki' IS NOT NULL").find_each do |p|
      extract = Wikidata.wikipedia_summary(p.details["frwiki"])
      next if extract.blank?
      p.update!(description: extract.truncate(600, separator: " "))
      descriptions += 1
      sleep 0.05
    end
    puts "✓ #{photos} photos et #{descriptions} descriptions ajoutées"
  end

  desc "Lot Wikidata complet (seuil par défaut : 10 langues)"
    task all: %w[monuments:fetch monuments:promote unesco unesco_manual vpah seed:mh:consolidate communes musees media]
end
