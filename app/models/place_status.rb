class PlaceStatus < ApplicationRecord
  belongs_to :profile
  belongs_to :place

  enum :status,   { a_faire: 0, fait: 1, a_refaire: 2, pas_interesse: 3 }
  enum :priority, { faible: 1, moyen: 2, eleve: 3 }
  validates :place_id, uniqueness: { scope: :profile_id }

  STATUS_LABELS = {
    "a_faire" => "À faire", "fait" => "Fait", "a_refaire" => "À refaire",
    "pas_interesse" => "Pas intéressé", "a_faire_par_un_membre" => "À faire par au moins un membre"
  }.freeze
  PRIORITY_LABELS  = { "eleve" => "Élevé", "moyen" => "Moyen", "faible" => "Faible" }.freeze
  STATUS_OPTIONS   = %w[a_faire fait a_refaire pas_interesse].map { |s| [STATUS_LABELS[s], s] }.freeze
  PRIORITY_OPTIONS = PRIORITY_LABELS.map { |key, label| [label, key] }.freeze

  # Couleurs des points sur la carte d'un département
  MARKER_STYLES = {
    "a_faire"               => { fill: "#FFFFFF", border: "#1A1A1A" },
    "fait"                  => { fill: "#0C2C84", border: "#FFFFFF" },
    "a_refaire"             => { fill: "#E66100", border: "#FFFFFF" },
    "a_faire_par_un_membre" => { fill: "#41B6C4", border: "#1A1A1A" },
    "pas_interesse"         => { fill: "#BDBDBD", border: "#757575" }
  }.freeze
end
