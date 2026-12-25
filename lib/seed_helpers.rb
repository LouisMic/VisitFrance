require "open-uri"
require "csv"
require "json"
require "nokogiri"

module SeedHelpers
  module_function

  RAW = Rails.root.join("data/raw")
  CURATED = Rails.root.join("data/curated")

  # ---------- Fichiers ----------

  # Renvoie le fichier le plus récent correspondant au motif (ex. v_commune_2026.csv)
  def latest_raw(pattern)
    Dir[RAW.join(pattern)].max&.then { |path| File.basename(path) }
  end

  def require_raw!(pattern)
    latest_raw(pattern) or abort "❌ #{pattern} manquant dans data/raw/ (page « Code officiel géographique » sur insee.fr)"
  end

  # Lit un CSV en détectant automatiquement le séparateur (; , | ou tabulation)
  def csv(file, dir: RAW, &block)
    path = dir.join(file)
    header = File.open(path, "r:bom|utf-8", &:gets).to_s
    sep = [";", ",", "|", "\t"].max_by { |s| header.count(s) }
    CSV.foreach(path, headers: true, col_sep: sep, encoding: "bom|utf-8", liberal_parsing: true, &block)
  end

  # "1" => "01", "2a" => "2A", "Dordogne" => "24"
  def normalize_department(raw)
    code = raw.to_s.strip.upcase
    return code.rjust(2, "0") if code.match?(/\A\d\z/)
    return code if code.match?(/\A(\d{2,3}|2A|2B)\z/)
    Department.find_by("LOWER(name) = ?", raw.to_s.strip.downcase)&.code || code
  end

  # ---------- Communes ----------

  # Toutes les communes actuelles (~35 000), téléchargées une seule fois
  def communes
    @communes ||= begin
      path = RAW.join("geo_communes.json")
      unless File.exist?(path)
        FileUtils.mkdir_p(RAW)
        url = "https://geo.api.gouv.fr/communes?fields=nom,code,centre,codeDepartement,codesPostaux"
        URI.open(url) { |f| File.write(path, f.read) }
      end
      JSON.parse(File.read(path)).index_by { |c| c["code"] }
    end
  end

  def insee_from_name(name, department_code)
    target = simplify(name)
    communes.values.find { |c| c["codeDepartement"] == department_code && simplify(c["nom"]) == target }&.dig("code")
  end

  # Ancien code INSEE => code plus récent (fusions, communes déléguées, arrondissements de Paris, Lyon, Marseille)
  def insee_redirects
    @insee_redirects ||= begin
      map = {}
      csv(require_raw!("v_mvt_commune_*.csv")) do |r|
        next unless r["TYPECOM_AP"] == "COM" && r["COM_AV"] != r["COM_AP"]
        map[r["COM_AV"]] ||= r["COM_AP"]
      end
      csv(require_raw!("v_commune_*.csv")) do |r|
        map[r["COM"]] = r["COMPARENT"] if r["TYPECOM"] != "COM" && r["COMPARENT"].present?
      end
      map
    end
  end

  # Renvoie le code INSEE ACTUEL, ou nil si on ne le trouve pas
  def resolve_insee(raw)
    code = raw.to_s.split(/[;,|]/).first.to_s.strip   # certains monuments couvrent plusieurs communes
    return nil if code.empty?
    code = code.rjust(5, "0")
    10.times do                                       # on suit les fusions successives
      return code if communes.key?(code)
      code = insee_redirects[code] or return nil
    end
    nil
  end

  def communes_by_postal
    @communes_by_postal ||= communes.values.each_with_object(Hash.new { |h, k| h[k] = [] }) do |c, h|
      Array(c["codesPostaux"]).each { |cp| h[cp] << c }
    end
  end

  # Pour les musées : retrouve la commune à partir du code postal et du nom de la ville
  def insee_from_postal(postal_code, city)
    candidates = communes_by_postal[postal_code.to_s.strip.rjust(5, "0")]
    return nil if candidates.empty?
    target = simplify(city)
    (candidates.find { |c| simplify(c["nom"]) == target } || candidates.first)["code"]
  end

  # Retrouve la commune à partir de coordonnées GPS (recherche inversée)
  def insee_from_coords(lat, lng)
    return nil unless lat && lng
    url = "https://geo.api.gouv.fr/communes?lat=#{lat}&lon=#{lng}&fields=code&format=json"
    JSON.parse(URI.open(url).read).first&.dig("code")
  rescue OpenURI::HTTPError, SocketError
    nil
  end

  def simplify(str)
    I18n.transliterate(str.to_s).downcase.gsub(/\bst\b/, "saint").gsub(/[^a-z]/, "")
  end

  # ---------- Textes et coordonnées ----------

  # Les jardins stockent des listes JSON dans une cellule : "[\"a\",\"b\"]"
  def json_list(value)
    list = JSON.parse(value.to_s)
    list.is_a?(Array) ? list : [list]
  rescue JSON::ParserError
    value.present? ? [value] : []
  end

  def html_to_text(html)
    Nokogiri::HTML.fragment(html.to_s).text.squish
  end

  def parse_coords(value)
    lat, lng = value.to_s.delete("[]()").split(/[,;\s]+/).reject(&:empty?).map(&:to_f)
    valid = lat && lng && lat.between?(-90, 90) && lng.between?(-180, 180) && !(lat.zero? && lng.zero?)
    valid ? [lat, lng] : [nil, nil]
  end

  # ---------- Lieux ----------

  def category(slug, name, counts: true)
    Category.find_or_create_by!(slug: slug) { |c| c.name = name; c.counts_in_progress = counts }
  end

  # LA fiche unique d'une commune (préfecture, Plus Beaux Villages, monuments classés…)
  def commune_place!(raw_insee)
    insee = resolve_insee(raw_insee) or return nil
    c = communes[insee]
    place = Place.find_or_create_by!(source: "commune", source_id: insee) do |p|
      p.name = c["nom"]
      p.commune_insee = insee
      p.lng, p.lat = c.dig("centre", "coordinates")
      p.counts_in_progress = true
    end
    attach_department!(place, c["codeDepartement"])
    place
  end

  # Un lieu ponctuel (musée, jardin…). Sans coordonnées, on prend le centre de la commune.
  def point_place!(source:, source_id:, name:, insee:, lat: nil, lng: nil, **attrs)
    c = insee && communes[insee]
    lng ||= c&.dig("centre", "coordinates", 0)
    lat ||= c&.dig("centre", "coordinates", 1)
    place = Place.find_or_initialize_by(source: source, source_id: source_id)
    place.update!(name: name, commune_insee: insee, lat: lat, lng: lng, counts_in_progress: true, **attrs)
    attach_department!(place, c&.dig("codeDepartement"))
    place
  end

  def attach_department!(place, code)
    dep = code && Department.find_by(code: code) or return
    place.departments << dep unless place.departments.include?(dep)
  end
end
