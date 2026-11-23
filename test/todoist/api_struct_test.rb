require_relative "../test_helper"

class ApiStructTest < Minitest::Test
  def test_does_not_modify_the_callers_hash
    raw = {"id" => "1", "name" => "Work", "item_order" => 4, "added_later" => true}
    copy = Marshal.load(Marshal.dump(raw))
    Todoist::Label.from_api(raw)
    assert_equal copy, raw
  end

  def test_unknown_keys_are_ignored_and_listed
    label = Todoist::Label.from_api({"id" => "1", "name" => "Work", "added_later" => true})
    assert_equal [:added_later], label.jsw_ignored_keys
  end

  def test_unknown_keys_dont_raise_on_structs_without_jsw_ignored_keys
    section = Todoist::Section.from_api({"id" => "1", "name" => "S", "updated_at" => "2026-01-01T00:00:00Z"})
    assert_equal "S", section.name
    attachment = Todoist::FileAttachment.from_api({"file_name" => "a.png", "added_later" => 1})
    assert_equal "a.png", attachment.file_name
  end

  def test_from_api_accepts_symbol_keys_and_nil
    assert_equal "Work", Todoist::Label.from_api({name: "Work"}).name
    assert_nil Todoist::FileAttachment.from_api(nil).file_name
  end

  def test_structs_take_plain_keywords
    task = Todoist::Task.new(id: "1", content: "x")
    assert_equal ["1", "x"], [task.id, task.content]
  end

  def test_label_renames_item_order_to_order
    assert_equal 4, Todoist::Label.from_api({"id" => "1", "item_order" => 4}).order
    assert_equal 2, Todoist::Label.from_api({"id" => "1", "order" => 2}).order
  end

  def test_section_renames_order_to_section_order
    assert_equal 3, Todoist::Section.from_api({"id" => "1", "order" => 3}).order
  end

  def test_project_splits_numbered_names
    parts = ["Ruby", "Ruby 2", "Ruby 12", "Inbox"].map do |name|
      project = Todoist::Project.from_api({"id" => "1", "name" => name})
      [project.root_name, project.p_num]
    end
    assert_equal [["ruby", 1], ["ruby", 2], ["ruby", 12], ["inbox", 1]], parts
  end

  def test_project_parses_times
    project = Todoist::Project.from_api({"id" => "1", "name" => "P", "created_at" => "2026-11-01T12:00:00Z"})
    assert_equal Time.utc(2026, 11, 1, 12), project.created_at
  end

  def test_task_builds_due_and_parses_times
    task = Todoist::Task.from_api({"id" => "1", "added_at" => "2026-11-01T12:00:00Z",
                                   "due" => {"date" => "2026-11-24", "string" => "ev day", "is_recurring" => true}})
    assert_equal Time.utc(2026, 11, 1, 12), task.added_at
    assert_instance_of Todoist::Due, task.due
    assert_equal Date.new(2026, 11, 24), task.due.date_obj
    assert_equal({}, task.jsw_properties)
  end

  def test_task_without_due_gets_a_blank_due
    assert Todoist::Task.from_api({"id" => "1"}).due.blank?
  end

  def test_comment_wraps_either_attachment_key
    rest = Todoist::Comment.from_api({"id" => "1", "file_attachment" => {"file_name" => "a.png"}})
    sync = Todoist::Comment.from_api({"id" => "1", "attachment" => {"file_name" => "b.png"}})
    assert_equal ["a.png", "b.png"], [rest.file_attachment.file_name, sync.file_attachment.file_name]
    assert_equal [], sync.jsw_ignored_keys
  end

  def test_comment_knows_whether_it_has_an_attachment
    with = Todoist::Comment.from_api({"id" => "1", "file_attachment" => {"file_name" => "a.png"}})
    without = Todoist::Comment.from_api({"id" => "1"})
    null_attachment = Todoist::Comment.from_api({"id" => "1", "file_attachment" => nil})
    built_bare = Todoist::Comment.new(id: "1")
    assert_equal [true, false, false, false], [with, without, null_attachment, built_bare].map(&:file_attachment?)
    assert_equal [true, false], [with, without].map(&:attachment?)
  end

  def test_due_keeps_the_original_date_string
    assert_equal "2026-11-24T09:00:00Z", Todoist::Due.from_api({"date" => "2026-11-24T09:00:00Z"}).orig_date_str
  end

  def test_tasks_survive_a_yaml_round_trip
    task = Todoist::Task.from_api({"id" => "1", "content" => "x", "due" => {"date" => "2026-11-24"}})
    loaded = YAML.load(task.to_yaml, permitted_classes: [Todoist::Task, Todoist::Due, Symbol, Time, Date], aliases: true)
    assert_equal ["1", "x", Date.new(2026, 11, 24)], [loaded.id, loaded.content, loaded.due.date_obj]
  end
end
