require "net/http"
require "json"
require "erb"
require "nokogiri"

module Wikidata
  class RetryableError < StandardError; end

  module_function

  # Wikimedia exige un User-Agent identifiable : mets ton adresse e-mail
  USER_AGENT =   USER_AGENT = "TourDepartements/0.1 (https://github.com/LouisMic/tour_departements; michaud.louis.lm@gmail.com) Ruby/#{RUBY_VERSION}"
  SPARQL_URL = URI("https://query.wikidata.org/sparql")

  # Extrait SPARQL réutilisable : le titre de l'article Wikipédia en français
  FRWIKI = "OPTIONAL { ?article schema:about ?item ; schema:isPartOf <https://fr.wikipedia.org/> ; schema:name ?frwiki . }"

  # ---------- Appels réseau ----------

  def sparql(query)
    attempts = 0
    begin
      req = Net::HTTP::Post.new(SPARQL_URL, "User-Agent" => USER_AGENT, "Accept" => "application/sparql-results+json")
      req.set_form_data(query: query)
      res = Net::HTTP.start(SPARQL_URL.host, SPARQL_URL.port, use_ssl: true, read_timeout: 120) { |http| http.request(req) }
      raise RetryableError, "HTTP #{res.code}" if res.code == "429" || res.code.start_with?("5")
      raise "Erreur SPARQL #{res.code} : #{res.body.to_s[0, 500]}" unless res.is_a?(Net::HTTPSuccess)
      JSON.parse(res.body)["results"]["bindings"].map { |b| b.transform_values { |v| v["value"] } }
    rescue RetryableError, Net::ReadTimeout, Errno::ECONNRESET => e
      attempts += 1
      raise if attempts > 3
      puts "   … #{e.message}, nouvel essai dans #{10 * attempts} s"
      sleep 10 * attempts
      retry
    end
  end

  def get_json(url, redirects: 3)
    uri = URI(url)
    req = Net::HTTP::Get.new(uri, "User-Agent" => USER_AGENT)
    res = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |http| http.request(req) }
    if res.is_a?(Net::HTTPRedirection) && redirects.positive?
      return get_json(URI.join(url, res["location"]).to_s, redirects: redirects - 1)
    end
    res.is_a?(Net::HTTPSuccess) ? JSON.parse(res.body) : nil
  rescue SocketError, Net::ReadTimeout, JSON::ParserError
    nil
  end

  # ---------- Petits utilitaires ----------

  def qid(uri) = uri.to_s.split("/").last                         # "http://…/entity/Q90" => "Q90"
  def values(list) = list.map { |v| %("#{v}") }.join(" ")         # pour les blocs VALUES { … }

  def label(row)
    l = row["itemLabel"]
    l.present? && !l.match?(/\AQ\d+\z/) ? l : nil                  # sans libellé français, Wikidata renvoie le QID
  end

  def commons_file(image_uri)
    return nil if image_uri.blank?
    URI.decode_www_form_component(image_uri.split("FilePath/").last)
  end

  def commons_url(file, width: 800)
    "https://commons.wikimedia.org/wiki/Special:FilePath/#{ERB::Util.url_encode(file)}?width=#{width}"
  end

  def parse_point(wkt)                                             # "Point(2.35 48.85)" => [48.85, 2.35]
    lng, lat = wkt.to_s.scan(/-?\d+(?:\.\d+)?/).map(&:to_f)
    lat && lng ? [lat, lng] : [nil, nil]
  end

  # Garde la ligne la plus riche quand un même code renvoie plusieurs résultats
  def best(rows)
    rows.max_by { |r| [r["frwiki"] ? 1 : 0, r["image"] ? 1 : 0] }
  end

  # Lie un lieu à Wikidata sans écraser ce qui existe déjà
  def link!(place, qid:, file: nil, frwiki: nil)
    place.wikidata_id ||= qid
    details = place.details.dup
    details["commons_file"] ||= file if file
    details["frwiki"] ||= frwiki if frwiki
    place.details = details
    place.save! if place.changed?
  end

  def link_row!(place, row)
    link!(place, qid: qid(row["item"]), file: commons_file(row["image"]), frwiki: row["frwiki"])
  end

  # ---------- Photos et descriptions ----------

  # { "Fichier.jpg" => "Auteur — CC BY-SA 4.0 — Wikimedia Commons" }, par lots de 50
  def commons_credits(files)
    files.each_slice(50).each_with_object({}) do |slice, out|
      titles = slice.map { |f| "File:#{f}" }.join("|")
      data = get_json("https://commons.wikimedia.org/w/api.php?action=query&format=json&prop=imageinfo" \
                      "&iiprop=extmetadata&titles=#{ERB::Util.url_encode(titles)}") or next
      back = Array(data.dig("query", "normalized")).to_h { |n| [n["to"], n["from"]] }
      (data.dig("query", "pages") || {}).each_value do |page|
        meta = page.dig("imageinfo", 0, "extmetadata") or next
        artist = Nokogiri::HTML.fragment(meta.dig("Artist", "value").to_s).text.squish
        license = meta.dig("LicenseShortName", "value")
        original = (back[page["title"]] || page["title"]).delete_prefix("File:")
        out[original] = [artist.presence, license, "Wikimedia Commons"].compact.join(" — ")
      end
      sleep 0.2
    end
  end

  def wikipedia_summary(title)
    data = get_json("https://fr.wikipedia.org/api/rest_v1/page/summary/#{ERB::Util.url_encode(title.tr(' ', '_'))}")
    data && data["type"] != "disambiguation" ? data["extract"] : nil
  end
end
