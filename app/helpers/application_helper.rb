module ApplicationHelper
  def progress_label(ratio)
    ratio.nil? ? "aucun lieu" : "#{(ratio * 100).round} %"
  end
end
