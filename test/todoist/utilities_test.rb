require_relative "../test_helper"

class UtilitiesTest < Minitest::Test
  def normalize(str)
    Todoist::Utilities.normalize_due_string(str)
  end

  def test_already_normalized_returns_nil
    assert_nil normalize("ev mon")
  end

  def test_normalizes_every_to_ev
    assert_equal "ev mon", normalize("every mon")
  end

  def test_normalizes_full_day_name
    assert_equal "ev mon", normalize("every monday")
  end

  def test_normalizes_plural_day_name
    assert_equal "ev mon", normalize("every mondays")
  end

  def test_normalizes_weeks_to_days
    assert_equal "ev 14 days", normalize("every 2 weeks")
  end

  def test_leaves_large_week_count_alone
    assert_nil normalize("ev 8 weeks")
  end

  def test_normalizes_month_day_slash_format
    result = normalize("every 6/15")
    assert_equal "ev 15 jun", result
  end

  def test_normalizes_month_first_format
    result = normalize("every june 15")
    assert_equal "ev 15 jun", result
  end

  def test_normalizes_ordinal_suffix
    result = normalize("every 15th jun")
    assert_equal "ev 15 jun", result
  end

  def test_preserves_time
    result = normalize("every monday at 09:00")
    assert_equal "ev mon at 09:00", result
  end

  def test_preserves_ending_date
    result = normalize("every monday ending 2026-12-31")
    assert_equal "ev mon ending 2026-12-31", result
  end

  def test_raises_on_unrecognized_string
    assert_raises(ArgumentError) { normalize("tomorrow") }
  end

  def test_raises_on_empty_string
    assert_raises(ArgumentError) { normalize("") }
  end
end
