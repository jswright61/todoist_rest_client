class Todoist
  # A task description's YAML properties block, with the text before and after it.
  TASK_PROPERTIES_REGEX = /(.*)```\s*~~~begin_yaml~~~\s*(.*)\s*~~~end_yaml~~~\s*```(.*)/m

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
    :jsw_ignored_keys
  ) do
    extend ApiStruct

    def self.prepare(attrs)
      parse_times(attrs, :added_at, :updated_at)
      attrs[:due] = Due.from_api(attrs[:due])
      attrs[:jsw_properties] = parse_properties(attrs[:description])
      attrs
    end

    # The YAML properties block in a description, as a symbol-keyed hash ({} without one).
    # properties_string writes jsw_properties with symbol keys (and values like Time), so
    # reading them back needs those classes permitted.
    def self.parse_properties(description)
      mm = description.to_s.match(TASK_PROPERTIES_REGEX)
      return {} unless mm

      properties = YAML.safe_load(mm[2], permitted_classes: [Symbol, Time, Date], aliases: true)
      properties.is_a?(Hash) ? properties.deep_symbolize_keys : properties
    end

    # Keeps the description's text around its properties block, for properties_string.
    def initialize(**)
      super
      if (mm = description.to_s.match(TASK_PROPERTIES_REGEX))
        @desc = [mm[1], mm[3]]
      end
    end

    def to_h
      self.due = due.to_h
      super
    end

    def url
      "https://todoist.com/showTask?id=#{id}"
    end

    def properties_to_desc
      self.description = "```~~~begin_yaml~~~\n#{jsw_properties.to_yaml}~~~end_yaml~~~```"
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
