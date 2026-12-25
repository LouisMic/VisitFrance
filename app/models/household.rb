class Household < ApplicationRecord
  has_many :users
  has_many :profiles, dependent: :destroy
  has_many :places, foreign_key: :owner_household_id
end
