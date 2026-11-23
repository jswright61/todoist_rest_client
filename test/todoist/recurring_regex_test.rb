require_relative "../test_helper"
require "minitest/mock"
require "logger"
require "stringio"

class RecurringRegexTest < Minitest::Test
  TODAY = Date.new(2026, 11, 23)

  # Every form Todoist accepts, preferred style or not.
  ACCEPTED = [
    "ev 3 days", "every 3 days", "Every 3 Days", "ev 1 day", "ev! 3 days", "every! 3 days",
    "ev day", "every day", "every hour", "ev 2 hours", "ev 45 minutes", "every 2 weeks",
    "ev 35 days", "ev 6 months", "every year",
    "ev 1", "ev 15", "ev 31", "every 15th", "every 1st", "ev 22nd", "ev 3rd",
    "ev 3 days at 09:00", "ev 15 at 9:00", "ev day 9am", "ev day at 9:30 pm", "ev 15 starting dec 1",
    "ev 3 days ending 2026-12-31", "ev day at 14:30 starting dec 1 ending dec 31"
  ].freeze

  REJECTED = [
    "ev 0", "ev 32", "ev 35", "ev 100", "every 15 jun", "ev mon", "every other day",
    "ev 3 fortnights", "daily", "tomorrow", "", "remind me every 3 days", "ev 3dayz", "every evening",
    "ev 3 days, mon", "ev 35 at 9am"
  ].freeze

  def test_accepts_every_form_todoist_accepts
    ACCEPTED.each { |s| assert Todoist::Due.interval(s), "#{s.inspect} should be accepted" }
  end

  def test_rejects_non_recurrences_and_days_past_31
    REJECTED.each { |s| refute Todoist::Due.interval(s), "#{s.inspect} should be rejected" }
  end

  # Acceptable and preferred style must agree: normalizing an accepted string to the
  # preferred style can't produce something bump no longer understands.
  def test_preferred_style_of_every_accepted_string_is_accepted
    ACCEPTED.each do |s|
      preferred = Todoist::Utilities.normalize_due_string(s) || s.downcase
      assert Todoist::Due.interval(preferred), "#{s.inspect} normalizes to #{preferred.inspect}"
    end
  end

  def test_ordinals_normalize_to_bare_day_of_month
    assert_equal "ev 15", Todoist::Utilities.normalize_due_string("every 15th")
    assert_nil Todoist::Utilities.normalize_due_string("ev 15")
  end

  def test_interval_reads_the_dates_part
    mm = Todoist::Due.interval("every 3 days at 9am ending dec 31")
    assert_equal ["3", "day"], [mm[:num], mm[:unit]]
    assert_equal "15", Todoist::Due.interval("every 15th starting dec 1")[:day_of_month]
  end

  def test_bump_day_of_month_moves_to_its_next_occurrence
    assert_equal "2026-12-15", bump("ev 15", "2026-11-15")
    assert_equal "2026-11-25", bump("every 25th", "2026-10-25")
  end

  def test_bump_day_of_month_is_never_today
    assert_equal "2026-12-23", bump("ev 23", "2026-10-23")
  end

  def test_bump_day_of_month_leaves_a_later_due_date_alone
    assert_nil bump("ev 25", "2026-11-25")
  end

  def test_bump_day_of_month_lands_on_the_last_day_of_a_short_month
    assert_equal "2026-11-30", bump("ev 31", "2026-10-31")
    assert_equal "2027-02-28", bump("ev 30", "2027-01-30", today: Date.new(2027, 1, 31))
  end

  def test_bump_day_of_month_keeps_the_time_of_day
    assert_equal "2026-12-15T09:00:00", bump("ev 15 at 9:00", "2026-11-15T09:00:00Z")
  end

  def test_bump_bare_unit_means_one
    assert_equal "2026-11-24", bump("every day", "2026-11-20")
    assert_equal "2026-11-24", bump("ev 1 day", "2026-11-20")
  end

  def test_bump_still_handles_plural_units
    assert_equal "2026-12-28", bump("ev 35 days", "2026-11-20")
  end

  def test_bump_rejects_day_past_31
    log = StringIO.new
    with_logger(log) { assert_nil bump("ev 35", "2026-11-20") }
    assert_includes log.string, "Cannot parse the string of this due obj: ev 35"
  end

  # private

  def bump(string, date, today: TODAY)
    due = Todoist::Due.from_api({"date" => date, "is_recurring" => true, "string" => string})
    Todoist.stub(:today, today) { due.bump }
  end

  def with_logger(io)
    original = TodoistRestClient.logger
    TodoistRestClient.logger = Logger.new(io)
    yield
  ensure
    TodoistRestClient.logger = original
  end
end
