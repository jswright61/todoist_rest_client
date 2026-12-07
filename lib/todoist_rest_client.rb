require "conveniences"
require "json"
require "yaml"
require "logger"
require "securerandom"
require "date"
require "time"
require "rest_requestor"

require_relative "todoist_rest_client/version"
require_relative "todoist/current_time"
require_relative "todoist/api_struct"
require_relative "todoist/due"
require_relative "todoist/file_attachment"
require_relative "todoist/comment"
require_relative "todoist/label"
require_relative "todoist/section"
require_relative "todoist/project"
require_relative "todoist/task"
require_relative "todoist/sync"
require_relative "todoist/utilities"

class TodoistRestClient
  DAYS = %i[sun mon tue wed thu fri sat].freeze
  BASE = {
    rest: {v1: "https://api.todoist.com/api/v1/", legacy: "https://api.todoist.com/rest/v2/"},
    sync: {v1: "https://api.todoist.com/api/v1/sync", legacy: "https://api.todoist.com/sync/v9/sync"}
  }.freeze
  AUTO_SCHED_LABELS = ["auto_schedule"]

  class << self
    attr_writer :logger

    def logger
      # info, not Logger's default debug: a library shouldn't chatter on stdout (callers
      # running from cron get every line mailed to them).
      @logger ||= Logger.new($stdout, level: :info)
    end
  end

  attr_accessor :jsw_skip_pry, :req, :paged_reqs
  attr_reader :responses, :request_history, :stats_paginated

  # requestor_options go to RestRequestor, for example retry_time_limit: 0 to fail at once
  # and leave retrying to the caller.
  def initialize(bearer_token, **requestor_options)
    @auth = "Bearer #{bearer_token}"
    @responses = []
    @req = RestRequestor.new(**requestor_options)
    @paged_reqs = []
    @request_history = []
    @stats_paginated = []
  end

  def api_compare(path, verb = :get, q_params: {}, j_params: {}, retries: 0, **kwparams)
    r_legacy = api_rest_request(path, verb, q_params:, j_params:, retries:, version: :legacy, **kwparams)
    r_v1 = api_rest_request(path, verb, q_params:, j_params:, retries:, version: :v1, **kwparams)
    {new: r_v1, legacy: r_legacy}
  end

  def paginated_request(path, verb = :get, q_params: {}, j_params: {}, retries: 0, **kwparams)
    q_params[:limit] ||= 200
    results = []
    loop do
      req = api_rest_request(path, verb, q_params:, j_params:, retries:, version: :v1, **kwparams)
      q_params[:cursor] = req["next_cursor"]
      @paged_reqs << req
      self.class.logger.debug { "Path: #{path}, (#{results.count} + #{req["results"].count}), Next Cursor: [#{req["next_cursor"]}]" }
      results += req["results"]
      @stats_paginated << {path:, count: results.count, cursor: req["next_cursor"], last_id: results.last&.dig("id")}
      break if req["next_cursor"].blank?
    end
    results
  end

  def api_rest_request(path, verb = :get, q_params: {}, j_params: {}, retries: 0, version: :v1, **kwparams)
    q_params.each { |k, v| q_params.delete(k) if v.blank? }
    if ["get", :get].include?(verb) && q_params["limit"].nil? && q_params[:limit].nil?
      q_params[:limit] = 200
    end
    req_path = "#{BASE[:rest][version]}#{path}"
    @request_history << {path: req_path, verb:, q_params:, j_params: j_params.merge!(kwparams)}
    resp = req.request(req_path, verb, q_params:, j_params: j_params.merge!(kwparams), auth: @auth)
    responses << resp
    resp
  end

  def add_due_date(item_id, project_id)
    proj_root_name = projects.find { |p| p.id == project_id }&.root_name
    rul = rules.find { |r| r[:name] == proj_root_name }
    due_str = if rul
      next_t_date = (next_task_date(rul) || Todoist.now.hour < 16) ? Todoist.today : Todoist.today + 1
      if rul[:repeat_str].present?
        "#{rul[:repeat_str]} starting #{next_t_date}"
      else
        next_t_date
      end
    else
      (Todoist.now.hour < 16) ? Todoist.today : Todoist.today + 1
    end
    update_task(item_id, due_string: due_str, labels: AUTO_SCHED_LABELS)
  end

  def add_comment(task_id, content)
    api_rest_request(:comments, :post, j_params: {task_id:, content:})
  end

  def close_task(idd = nil, id: nil)
    id ||= idd
    raise ArgumentError, "You must supply id as an unamed argument or as a named argument" if id.nil?
    api_rest_request("tasks/#{id}/close", :post)
    true
  rescue RestRequestor::StandardError
    false
  end

  def comments(project_id: nil, task_id: nil)
    raise ArgumentError, "project_id or task_id must be supplied" if project_id.nil? && task_id.nil?
    path = if project_id.present?
      "comments?project_id=#{project_id}"
    else
      "comments?task_id=#{task_id}"
    end
    api_request(path).map { |c| build_comment(c) }
  end

  def create(item, **kwparams)
    path = item.to_s.pluralize
    required = []
    case item
    when :task
      required += %i[content]
    when :section
      required += %i[name project_id]
    when :comment
      required += %i[task_id content]
      kwparams[:task_id] ||= kwparams.delete(:id)
    when :project_comment
      required += %i[project_id content]
      kwparams[:project_id_id] ||= kwparams.delete(:id)
      path = "comments"
      rtn_obj = Todoist::Comment
    when :label, :project
      required += %i[name]
    else
      raise ArgumentError, "Unable to create item for #{item}"
    end
    unless (required - kwparams.keys).empty?
      raise ArgumentError, "You must supply #{required} to create #{item.to_s.pluralize}"
    end
    api_rtn = api_rest_request(path, :post, j_params: kwparams)
    rtn_obj = (rtn_obj || "Todoist::#{item.to_s.camelcase}".constantize).from_api(api_rtn)
    case item
    when :task
      (@tasks || []) << rtn_obj
    when :project
      (@projects || []) << rtn_obj
    end
    rtn_obj
  end

  def delete_task(idd = nil, id: nil)
    id ||= idd
    raise ArgumentError, "You must supply id as an unamed argument or as a named argument" if id.nil?
    api_rest_request("tasks/#{id}", :delete)
  end

  def edit_rules
    dflts = {days: [0, 1, 2, 3, 4, 5, 6], look_ahead: 35, repeat_str: "every 35 days", global?: false, repeater?: false}
    rules.each do |rule|
      upd = true
      rule[:obj] = dflts.merge(rule[:obj])
      rule[:obj].delete(:repeater?)
      if upd
        update_task(rule[:t_id], description: rule[:obj].to_json)
      end
    end
  end

  def fix_date(tsk)
    mm = tsk.due.date.match(/^(.*T.*)T.*/)
    if mm
      update_task(tsk.id, due_date: mm[1], due_string: tsk.due.string)
    end
  end

  def labels(force: false)
    if !force && defined?(@labels)
      @labels
    else
      @labels = paginated_request("labels").map { |l| Todoist::Label.from_api(l) }
    end
  end

  def load_sample_tasks(filename = nil)
    filename ||= "data/sample_tasks.yml"
    if @loaded&.dig(filename)
      return @loaded[filename]
    end
    @loaded ||= {}
    permitted_classes = [Todoist::Task, Todoist::Due, Symbol, Time, Date]
    @loaded[filename] ||= YAML.load_file(filename, permitted_classes:, aliases: true)
  end

  def next_project_id(root_name, create_proj: true, max_tasks: 299)
    root_name = root_name.to_s.downcase.tr("_", " ")
    if root_name == "inbox"
      return projects.find { |p| p.root_name == "inbox" }&.id
    end
    np_id = project_tasks.find { |pt| pt[:root_name] == root_name && pt[:tasks] < max_tasks }&.dig(:id)
    return np_id if np_id.present? || !create_proj

    next_proj_num = projects.select { |p| p[:root_name] == root_name }.map { |sp| sp.p_num }.max + 1
    root_p = projects.find { |pt| pt[:root_name] == root_name && pt[:p_num] == 1 }
    np = if root_p
      create(:project, name: "#{root_name.titleize} #{next_proj_num}", color: root_p.color)
    else
      create(:project, name: "#{root_name.titleize} #{next_proj_num}")
    end
    projects << np
    np.id
  end

  def next_task_date(options = {})
    if options[:due_str].present?
      if options[:due_str] == "today"
        if Todoist.now.hour > 15
          return (Todoist.today + 1).strftime("%Y-%m-%d")
        else
          return Todoist.today.strftime("%Y-%m-%d")
        end
      else
        return options[:due_str]
      end
    end
    t_per_day = tasks_per_day(options.slice(:days_out, :days, :root_name))
    if options[:min_tasks_per_day].present?
      next_date = t_per_day.find { |t| t[:tasks] < options[:min_tasks_per_day] }&.dig(:date)
      return next_date if next_date.present?
    end
    min_tasks = t_per_day.map { |tpd| tpd[:tasks] }.min
    if options[:max_tasks_per_day].present? && min_tasks >= options[:max_tasks_per_day]
      return nil
    end
    t_per_day.find { |t| t[:tasks] == min_tasks }&.dig(:date)
  end

  def no_due_date(status = nil)
    status ||= self.status
    status[:items].select { |i| i.dig("due", "date").nil? && i.parent_id.nil? }
  end

  def projects(force: false)
    if !force && defined?(@projects)
      @projects
    else
      @projects = paginated_request("projects").map { |p| Todoist::Project.from_api(p) }
    end
  end

  def project_id(search_name)
    search_name = search_name.to_s.downcase
    proj = projects.find { |p| p.name.downcase == search_name } || projects.find { |p| p.root_name == search_name }
    proj&.id
  end

  def project_name(proj_id, force: false)
    proj_id = proj_id.to_s
    projects(force:).find { |p| p.id == proj_id }&.dig(:name)
  end

  def project_root_name(proj_id, force: false)
    proj_id = proj_id.to_s
    projects(force:).find { |p| p.id == proj_id }&.dig(:name_parts, 0)
  end

  def project_rules(project_id: nil, root_name: nil)
    if project_id.nil?
      raise ArgumentError, "You must provide project_id OR root_name" if root_name.nil?
      project_id = projects.find { |p| p.root_name == root_name }&.id
    end
    rul = tasks.find { |t| t.labels.include?("project_rules") && t.project_id == project_id }
    return nil if rul.nil?
    JSON.parse(rul.description)
  end

  def project_tasks
    projects.map do |proj|
      {root_name: proj.root_name, p_num: proj.p_num, id: proj.id, tasks: tasks(:all).count { |tsk| tsk.project_id == proj.id }}
    end
  end

  def recurring_tasks(include_annual: false)
    tasks.select { |t| t.due.is_recurring }
  end

  def reopen_task(idd = nil, id: nil)
    id ||= idd
    raise ArgumentError, "You must supply id as an unamed argument or as a named argument" if id.nil?
    api_rest_request("tasks/#{id}/reopen", :post)
  end

  def rules
    tasks.select { |t| t.labels.include?("project_rules") }.map do |rul|
      JSON.parse(rul.description).deep_symbolize_keys.merge({t_id: rul.id, t_name: rul.content})
    end
  end

  def sections(project_id = nil, force: false)
    if force || !defined?(@sections)
      @sections = paginated_request("sections").map { |s| Todoist::Section.from_api(s) }
    end
    if project_id.nil?
      @sections
    else
      @sections.select { |s| s.project_id == project_id.to_s }
    end
  end

  def single_task(idd = nil, id: nil, raw: false)
    id ||= idd
    raise ArgumentError, "You must supply id as an unamed argument or as a named argument" if id.nil?
    build_task(api_rest_request("tasks/#{id}"))
  end

  def task_comments(task_id, raw: false)
    resp = api_rest_request(:comments, q_params: {task_id:})
    if raw
      resp
    else
      resp["results"].map { |r| Todoist::Comment.from_api(r) }
    end
  end

  def task_from_link(link, raw: false)
    resp = api_rest_request("tasks/#{link.split("-")[-1]}")
    return resp if raw
    build_task(resp)
  end

  def tasks(incl = :dated, subtasks: nil, force: false)
    tsks = if !force && defined?(@tasks)
      case incl
      when :dated then @tasks.select { |t| !t.due.date.nil? }
      when :all then @tasks
      when :undated then @tasks.select { |t| t.due.date.nil? }
      end
    else
      @tasks = paginated_request("tasks/").map { |t| build_task(t) }
      tasks(incl)
    end
    case subtasks
    when nil then tsks
    when true then tsks.select { |t| t.parent_id.present? }
    when false then tsks.select { |t| t.parent_id.blank? }
    end
  end

  def tasks_by(criteria, value, include_subtasks: false)
    case criteria.to_s.downcase
    when "project"
      project = projects.find { |p| p["name"].downcase == value.to_s.downcase }
      return if project.nil?
      selected_tasks = tasks(:dated).select { |t| t["project_id"] == project["id"] }
    when "root_name"
      proj_ids = projects.select { |p| p.root_name == value.to_s.downcase }.map { |sp| sp.id }
      selected_tasks = tasks(:dated).select { |t| proj_ids.include?(t["project_id"]) }
    when "project_id"
      selected_tasks = tasks(:dated).select { |t| t["project_id"] == value.to_s }
    else
      return
    end
    selected_tasks.select! { |t| t["parent_id"].nil? } unless include_subtasks
    selected_tasks
  end

  def tasks_per_day(options = {})
    days_out = options[:days_out] || 35
    days = options[:days] || [*0..6]
    cur_tasks = if options[:root_name].present?
      tasks_by(:root_name, options[:root_name])
    else
      tasks
    end
    tasks_per_day = (1..days_out).map { |num| {date: (Date.today + num).to_s, tasks: [], wday: (Date.today + num).wday} }
    sorted = cur_tasks&.select { |t| t.due.days_until.between?(1, days_out + 1) }
      &.sort_by { |t| t.due.date }
      &.group_by { |t| t.due.date_obj.to_date.to_s }
    tasks_per_day.each { |task_d| task_d[:tasks] += sorted[task_d[:date]] || [] }
    tasks_per_day.map! { |t| {date: t[:date], tasks: t[:tasks].count, wday: t[:wday]} }
    tasks_per_day.select { |t| days.include?(t[:wday]) }
  end

  def test_task(content: nil, due_string: "today")
    content = "#{content || "Test Task"} - #{Date.today.strftime("%A")}"
    create(:task, content:, due_string:)
  end

  def update_comment(comment_id, content)
    api_rest_request("comments/#{comment_id}", :post, j_params: {content:})
  end

  def update_task(task_id, **params)
    raise ArgumentError, "You must provide at least one key / value pair to update a task" if params.empty?
    api_rest_request("tasks/#{task_id}", :post, j_params: params)
  end

  # SYNC METHODS

  def api_sync_request(path = nil, verb = :post, f_hash: {}, commands: [], retries: 0, version: :v1)
    f_hash[:commands] = commands.to_json if commands.present?
    req.request("#{BASE[:sync][version]}#{path}".freeze, verb, f_hash:, auth: @auth)
  end

  def delete_duplicates(content, save_ids: [], incl: :all)
    dups = tasks(incl).select { |t| !save_ids.include?(t.id) && t.content == content }.sort_by { |t| t.added_at }
    commands = dups[1..].map { |d| {type: :item_delete, uuid: SecureRandom.uuid, args: {id: d.id}} }
    responses = []
    while commands.any?
      batch = commands.shift(100)
      responses << api_sync_request(commands: batch)
    end
    responses
  end

  def master
    sync.items.select { |i| i.content.match?(/Master\s*$/) }
  end

  def move_item(item_id, **kwargs)
    api_sync_request(commands: [{type: "item_move", uuid: SecureRandom.uuid, args: {id: item_id}.merge(kwargs)}])
  end

  def multi_move(items, **kwargs)
    resp = []
    while items.any?
      commands = []
      99.times do
        commands << {type: "item_move", uuid: SecureRandom.uuid, args: {id: items.pop}.merge(kwargs)}
      end
      resp << api_sync_request(commands:)
    end
  end

  # The Sync API has no direct way to unset a section; moving the item out of
  # its project and back in is what clears the section assignment.
  def remove_section(item, holding_project_id:)
    api_sync_request(commands: [
      {type: "item_move", uuid: SecureRandom.uuid, args: {id: item.id, project_id: holding_project_id}},
      {type: "item_move", uuid: SecureRandom.uuid, args: {id: item.id, project_id: item.project_id}}
    ])
  end

  def sync(sync_token = "*", force: false, resource_types: nil, version: :v1)
    resource_types = if resource_types.nil?
      %i[filters labels locations projects sync_token stats items comments sections]
    else
      [resource_types].flatten
    end
    if resource_types.include?(:comments)
      resource_types.delete(:comments)
      resource_types << :notes
    end
    if !force && defined?(@sync)
      @sync
    else
      api_sync_request(f_hash: {sync_token:, resource_types: resource_types.to_json}, version:)
    end
  end

  def debug
    binding.pry if !@jsw_skip_pry # standard:disable Lint/Debugger
  end

  # p_rivate

  def build_task(tsk)
    project_name = projects.find { |p| p.id == tsk["project_id"] }&.name
    Todoist::Task.from_api(tsk.merge(project_name:))
  end

  def build_struct(struct, hashed_vals)
    struct.from_api(hashed_vals)
  end

  def build_comment(cmt)
    Todoist::Comment.from_api(cmt)
  end
end
