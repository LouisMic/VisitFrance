class Department < ApplicationRecord
  has_many :place_departments
  has_many :places, through: :place_departments
  has_many :specialties
end
