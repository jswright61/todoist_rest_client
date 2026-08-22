class Todoist
  Sync = Struct.new(
    :elapsed,
    :resource_types,
    :stats,
    :sync_token,
    :items,
    :projects,
    :labels,
    :filters,
    :collaborator_states,
    :collaborators,
    :completed_info,
    :day_orders,
    :day_orders_timestamp,
    :due_exceptions,
    :full_sync,
    :incomplete_item_ids,
    :incomplete_project_ids,
    :live_notifications,
    :live_notifications_last_read_id,
    :locations,
    :comments,
    :project_notes,
    :reminders,
    :sections,
    :temp_id_mapping,
    :tooltips,
    :user,
    :user_plan_limits,
    :user_settings,
    :view_options,
    keyword_init: true
  ) do
    def version
      :v9
    end

    alias_method :tasks, :items

    def insp
      res = {}
      members.each do |mbr|
        val = send(mbr)
        val = ":count: #{val.count}" if val.is_a?(Array)
        res[mbr] = val
      end
      res
    end
  end
end
