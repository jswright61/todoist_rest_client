class Todoist
  Section = Struct.new(:name, :id, :project_id,
    :added_at, :archived_at, :collapsed, :is_archived, :is_deleted, :section_order, :sync_id, :user_id,
    keyword_init: true) do
    def initialize(*arg_hashes)
      arg_hashes.each do |args|
        if args.key?("order")
          args[:section_order] = args.delete("order")
        end
      end
      super
    end

    alias_method :order, :section_order
  end
end
