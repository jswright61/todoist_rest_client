class Todoist
  Section = Struct.new(:name, :id, :project_id,
    :added_at, :archived_at, :collapsed, :is_archived, :is_deleted, :section_order, :sync_id, :user_id) do
    extend ApiStruct

    def self.prepare(attrs) = rename(attrs, :order, :section_order)

    alias_method :order, :section_order
  end
end
