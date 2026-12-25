class Profile < ApplicationRecord
  belongs_to :household
  has_many :place_statuses, dependent: :destroy
  has_many :group_memberships, foreign_key: :group_profile_id, dependent: :destroy
  has_many :members, through: :group_memberships, source: :member_profile
  has_many :memberships_as_member, class_name: "GroupMembership", foreign_key: :member_profile_id, dependent: :destroy

  enum :kind, { individual: 0, family: 1 }   # pas « group » : ce mot est réservé par ActiveRecord
  validates :name, presence: true
end
