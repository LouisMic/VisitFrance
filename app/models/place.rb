# app/models/place.rb
class Place < ApplicationRecord
  belongs_to :owner_household, class_name: "Household", optional: true
  has_many :place_categories, dependent: :destroy
  has_many :categories, through: :place_categories
  has_many :place_departments, dependent: :destroy
  has_many :departments, through: :place_departments
  has_many :monuments, dependent: :nullify

  def add_category!(category)
    categories << category unless categories.include?(category)
  end
end
