class GroupMembership < ApplicationRecord
  belongs_to :group_profile,  class_name: "Profile"
  belongs_to :member_profile, class_name: "Profile"
end
