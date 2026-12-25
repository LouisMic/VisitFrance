namespace :seed do
  desc "Lance tout le seeding dans le bon ordre"
  task all: %w[admin musees jardins mh:import curated_all mh:consolidate specialites fetes]
  # Plus tard : vpah, pbvf, pcc s'inséreront AVANT mh:consolidate

  desc "Vide les lieux importés (garde départements et catégories)"
  task reset: :environment do
    [PlaceCategory, PlaceDepartment, Monument, Place].each(&:delete_all)
    puts "✓ Lieux, monuments et liaisons supprimés"
  end
end
