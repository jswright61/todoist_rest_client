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
    :jsw_ignored_keys
  ) do
    extend ApiStruct

    # The REST API calls the attachment file_attachment; the Sync API calls it attachment.
    def self.prepare(attrs)
      parse_times(attrs, :posted_at)
      attrs[:file_attachment] = FileAttachment.from_api(attrs.delete(:file_attachment) || attrs.delete(:attachment))
      attrs
    end

    alias_method :task_id, :item_id

    def file_attachment?
      file_attachment.present?
    end

    def deleted?
      is_deleted.present?
    end

    alias_method :attachment?, :file_attachment?
  end
end
