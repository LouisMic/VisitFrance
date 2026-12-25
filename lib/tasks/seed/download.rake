require_relative "../../seed_helpers"

DATASETS = {
  "mh.csv"      => "immeubles-proteges-au-titre-des-monuments-historiques-2",
  "musees.csv"  => "musees-de-france-base-museofile",
  "jardins.csv" => "liste-des-jardins-remarquables"
}

namespace :seed do
  desc "Télécharge les jeux de données via l'API data.gouv.fr"
  task download: :environment do
    FileUtils.mkdir_p(SeedHelpers::RAW)

    DATASETS.each do |file, slug|
      # 1. On récupère la fiche du jeu de données (au format JSON)
      meta = JSON.parse(URI.open("https://www.data.gouv.fr/api/1/datasets/#{slug}/").read)

      # 2. On garde les fichiers CSV et on prend le plus récent
      csvs = meta["resources"].select { |r| r["format"].to_s.downcase == "csv" }
      if csvs.empty?
        formats = meta["resources"].map { |r| r["format"] }.uniq.join(", ")
        puts "⚠️  #{file} : aucun CSV dans ce jeu de données (formats disponibles : #{formats})"
        next
      end
      resource = csvs.max_by { |r| r["last_modified"].to_s }
      puts "↓ #{file} ← « #{resource['title']} » (#{csvs.size} CSV disponible(s))"

      # 3. On télécharge, et on vérifie qu'on n'a pas reçu une page web
      content = URI.open(resource["url"]).read
      if content.lstrip.downcase.start_with?("<!doctype html", "<html")
        puts "⚠️  #{file} : page HTML reçue au lieu d'un CSV (#{resource['url']})"
        next
      end

      File.binwrite(SeedHelpers::RAW.join(file), content)
      puts "   ✓ #{(content.bytesize / 1024.0 / 1024).round(1)} Mo"
    rescue OpenURI::HTTPError => e
      puts "⚠️  #{file} : #{e.message} (identifiant « #{slug} » introuvable sur data.gouv.fr ?)"
    end
  end


  desc "Affiche les colonnes et la 1re ligne des CSV. Sans argument : tous les fichiers de data/raw/"
  task :inspect, [:file] => :environment do |_, args|
    files = args[:file] ? [args[:file]] : Dir[SeedHelpers::RAW.join("*.csv")].map { File.basename(_1) }

    abort "Aucun CSV dans data/raw/ : lance d'abord bin/rails seed:download" if files.empty?

    files.each do |file|
      unless File.exist?(SeedHelpers::RAW.join(file))
        puts "⚠️  #{file} introuvable dans data/raw/"
        next
      end
      puts "\n===== #{file} ====="
      SeedHelpers.csv(file) { |row| pp row.to_h; break }
    end
  end
end
