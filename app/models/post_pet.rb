class PostPet < ApplicationRecord
  belongs_to :post
  belongs_to :pet
end
