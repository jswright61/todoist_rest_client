class Todoist
  Task = Struct.new(
    :id,
    :project_name,
    :project_id,
    :content,
    :added_at,
    :added_by_uid,
    :assigned_by_uid,
    :checked,
    :child_order,
    :completed_at,
    :day_order,
    :deadline,
    :description,
    :due,
    :duration,
    :is_collapsed,
    :is_deleted,
    :labels,
    :note_count,
    :parent_id,
    :priority,
    :responsible_uid,
    :section_id,
    :updated_at,
    :user_id,
    :jsw_properties,
    :jsw_ignored_keys,
    keyword_init: true
  ) do
    include StructCleanup

    def initialize(*arg_hashes)
      args = arg_hashes.first
      get_properties(args)
      fields_to_date_time(args, %w[added_at updated_at])
      ignore_undefined_keys(args)
      due_to_struct(args)
      super
    end

    def due_to_struct(args)
      args["due"] = Due[args["due"]]
    end

    def to_h
      self.due = due.to_h
      super
    end

    def url
      "https://todoist.com/showTask?id=#{id}"
    end

    def get_properties(args)
      args[:jsw_properties] = {}
      if (jsw_properties_match = args["description"].match(/(.*)```\s*~~~begin_yaml~~~\s*(.*)\s*~~~end_yaml~~~\s*```(.*)/m))
        @desc = [jsw_properties_match[1], jsw_properties_match[3]]
        # properties_string writes jsw_properties with symbol keys (and values like Time),
        # so reading them back needs those classes permitted.
        args[:jsw_properties] = YAML.safe_load(jsw_properties_match[2], permitted_classes: [Symbol, Time, Date], aliases: true)
        if args[:jsw_properties].is_a?(Hash)
          args[:jsw_properties].deep_symbolize_keys!
        end
      end
    end

    def properties_string(properties = nil)
      properties ||= jsw_properties
      <<~HEREDOC
        #{@desc&.dig(0)}
        ```
        ~~~begin_yaml~~~
        #{properties.to_yaml}~~~end_yaml~~~
        ```
        #{@desc&.dig(1)}
      HEREDOC
    end
  end
end
