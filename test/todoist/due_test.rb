require_relative "../test_helper"

class DueTest < Minitest::Test
  def test_initialize_with_nil
    due = Todoist::Due.from_api(nil)
    assert_nil due.date
    assert_nil due.date_obj
    assert due.blank?
    refute due.present?
  end

  def test_initialize_with_empty_hash
    due = Todoist::Due.from_api({})
    assert_nil due.date
    assert due.blank?
  end

  def test_initialize_with_date_string
    due = Todoist::Due.from_api({"date" => "2025-06-15", "is_recurring" => false, "string" => "Jun 15"})
    assert_equal "2025-06-15", due.date
    assert_instance_of Date, due.date_obj
    assert_equal Date.new(2025, 6, 15), due.date_obj
    refute due.blank?
    assert due.present?
  end

  def test_initialize_with_datetime_string
    due = Todoist::Due.from_api({"date" => "2025-06-15T09:00:00Z", "is_recurring" => false, "string" => "Jun 15 9am"})
    assert_equal "2025-06-15T09:00:00Z", due.date
    assert_respond_to due.date_obj, :hour
  end

  def test_recurring_predicate
    due = Todoist::Due.from_api({"date" => "2025-06-15", "is_recurring" => true, "string" => "every day"})
    assert due.recurring?
  end

  def test_not_recurring
    due = Todoist::Due.from_api({"date" => "2025-06-15", "is_recurring" => false, "string" => "Jun 15"})
    refute due.recurring?
  end

  def test_days_until
    future = (Todoist.today + 5).strftime("%Y-%m-%d")
    due = Todoist::Due.from_api({"date" => future, "is_recurring" => false, "string" => "future"})
    assert_equal 5, due.days_until
  end

  def test_orig_date_str_preserved
    due = Todoist::Due.from_api({"date" => "2025-06-15", "is_recurring" => false, "string" => "Jun 15"})
    assert_equal "2025-06-15", due.orig_date_str
  end
end
