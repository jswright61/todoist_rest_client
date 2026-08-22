class Todoist
  Label = Struct.new(
    :name,
    :id,
    :color,
    :is_deleted,
    :is_favorite,
    :order,
    :jsw_ignored_keys,
    keyword_init: true
  ) do
    include StructCleanup

    def initialize(*arg_hashes)
      args = arg_hashes.first
      ignore_undefined_keys(args)
      replace_keys(args, {item_order: :order})
      super
    end

    def deleted?
      is_deleted.present?
    end

    def favorite?
      is_favorite.present?
    end
  end
end
