class Todoist
  Comment = Struct.new(
    :id,
    :content,
    :item_id,
    :project_id,
    :file_attachment,
    :is_deleted,
    :posted_at,
    :posted_uid,
    :reactions,
    :uids_to_notify,
    :jsw_ignored_keys,
    keyword_init: true
  ) do
    include StructCleanup

    def initialize(*arg_hashes)
      args = arg_hashes.first
      fields_to_date_time(args, %w[posted_at])
      ignore_undefined_keys(args)
      super
    end

    alias_method :task_id, :item_id

    def file_attachment?
      file_attachment.blank?
    end

    def deleted?
      is_deleted.present?
    end

    alias_method :attachment?, :file_attachment?
  end
end
