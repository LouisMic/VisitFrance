require "net/http"

class Place < ApplicationRecord
  belongs_to :owner_household, class_name: "Household", optional: true
  has_many :place_categories, dependent: :destroy
  has_many :categories, through: :place_categories
  has_many :place_departments, dependent: :destroy
  has_many :departments, through: :place_departments
  has_many :monuments, dependent: :nullify
  has_many :place_statuses, dependent: :destroy
  scope :visible_to, ->(household) { where(owner_household_id: [nil, household&.id]) }

  def add_category!(category)
    categories << category unless categories.include?(category)
  end

  # Pour l'ajout manuel d'un lieu : trouve une commune par son nom dans un département
  def self.geocode_commune(name, department_code)
    uri = URI("https://geo.api.gouv.fr/communes")
    uri.query = URI.encode_www_form(nom: name, codeDepartement: department_code,
                                    fields: "code,nom,centre", boost: "population", limit: 1)
    JSON.parse(Net::HTTP.get(uri)).first
  rescue StandardError
    nil
  end
end
