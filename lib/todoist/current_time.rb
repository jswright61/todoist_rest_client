class Todoist
  # Todoist due dates are all interpreted in UTC, regardless of the host
  # machine's local timezone, so "today"/"now" are pinned to UTC here.
  class << self
    def now
      Time.now.utc
    end

    def today
      now.to_date
    end
  end
end
