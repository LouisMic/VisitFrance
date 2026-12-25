class PlaceDepartment < ApplicationRecord
  belongs_to :place
  belongs_to :department
end
