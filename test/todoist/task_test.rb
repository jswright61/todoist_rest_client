require "minitest/autorun"
require "todoist_rest_client"
require_relative "../test_helper"

class TaskTest < Minitest::Test
  def description_with(properties)
    "Notes\n```\n~~~begin_yaml~~~\n#{properties.to_yaml}~~~end_yaml~~~\n```\n"
  end

  def test_reads_properties_written_with_symbol_keys
    task = Todoist::Task.from_api({"id" => "1", "content" => "deadman", "description" => description_with({last_run_at: "Sat 11/8 at 16:28"})})
    assert_equal({last_run_at: "Sat 11/8 at 16:28"}, task.jsw_properties)
  end

  def test_reads_properties_with_time_values
    at = Time.utc(2026, 11, 8, 21, 28)
    task = Todoist::Task.from_api({"id" => "1", "content" => "t", "description" => description_with({checked_at: at})})
    assert_equal at, task.jsw_properties[:checked_at]
  end

  def test_properties_round_trip_through_properties_string
    task = Todoist::Task.from_api({"id" => "1", "content" => "t", "description" => description_with({count: 3})})
    again = Todoist::Task.from_api({"id" => "1", "content" => "t", "description" => task.properties_string(task.jsw_properties.merge(count: 4))})
    assert_equal({count: 4}, again.jsw_properties)
  end
end
