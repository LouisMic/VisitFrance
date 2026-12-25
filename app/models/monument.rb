class Monument < ApplicationRecord
  belongs_to :place, optional: true, counter_cache: true
end
