class Todoist
  Label = Struct.new(
    :name,
    :id,
    :color,
    :is_deleted,
    :is_favorite,
    :order,
    :jsw_ignored_keys
  ) do
    extend ApiStruct

    # The Sync API calls the label's order item_order.
    def self.prepare(attrs) = rename(attrs, :item_order, :order)

    def deleted?
      is_deleted.present?
    end

    def favorite?
      is_favorite.present?
    end
  end
end
