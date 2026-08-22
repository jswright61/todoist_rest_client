class Todoist
  Project =
    Struct.new(
      :id,
      :name,
      :root_name,
      :description,
      :p_num,
      :access,
      :can_assign_tasks,
      :child_order,
      :color,
      :created_at,
      :creator_uid,
      :default_order,
      :inbox_project,
      :is_archived,
      :is_collapsed,
      :is_deleted,
      :is_favorite,
      :is_frozen,
      :is_shared,
      :parent_id,
      :public_access,
      :role,
      :updated_at,
      :view_style,
      :jsw_ignored_keys,
      keyword_init: true
    ) do
      include StructCleanup

      def initialize(*arg_hashes)
        args = arg_hashes.first
        fields_to_date_time(args, %w[created_at updated_at])
        ignore_undefined_keys(args)
        get_root_name(args)
        super
      end

      def get_root_name(args)
        if (m = args["name"].match(/(?<root>.*?)\s*(?<num>\d)*\s*$/))
          args[:root_name] = m[:root].downcase
          args[:p_num] = [m[:num].to_i, 1].max
        else
          args[:root_name] = args["name"]
          args[:p_num] = 1
        end
      end

      def inspect(short_view: true)
        if short_view
          {name: name, id: id, root_name: root_name, p_num: p_num}
        else
          super()
        end
      end

      alias_method :order, :child_order

      def rules(td_client)
        r = td_client.tasks.find { |t| t.project_id == id && t.content == "PROJECT RULES" }
        return if r.nil?
        begin
          JSON.parse(r.description)
        rescue
          nil
        end
      end

      def archived?
        is_archived.present?
      end

      def collapsed
        is_collapsed.present?
      end

      def deleted?
        is_deleted.present?
      end

      def favorite?
        is_favorite.present?
      end

      def frozen?
        is_frozen.present?
      end

      def inbox?
        inbox_project.present?
      end

      def shared?
        is_shared.present?
      end

      def url
        "https://todoist.com/showProject?id=#{id}"
      end
    end
end
