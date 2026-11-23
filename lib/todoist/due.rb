class Todoist
  # The recurrences Due#bump understands. It accepts every form Todoist accepts, not just
  # the preferred style: "every" or "ev", "every!", singular or plural units, a bare unit
  # ("every day"), and ordinals ("every 15th"). Utilities.normalize_due_string rewrites
  # these to the preferred style ("ev 3 days", "ev day", "ev 15").
  #
  # "ev n" with no unit means day n of every month, so only 1-31 match; "ev 35" is almost
  # certainly "ev 35 days" with the unit left off, and is rejected.
  RECURRING_REGEX = /
    \A\s*ev(?:ery)?!?\s+
    (?:
      (?:(?<num>\d+)\s+)?(?<unit>minute|hour|day|week|month|year)s?\b  # ev 3 days, ev day
    |
      (?<day_of_month>3[01]|[12]\d|[1-9])(?:st|nd|rd|th)?\b            # ev 15, every 15th
    )
    (?:\s+(?:at\b|starting\b|ending\b|\d{1,2}(?::\d\d)?\s*[ap]m\b|\d{1,2}:\d\d\b).*)?  # time and date-range clauses
    \s*\z
  /xi
  HOURS_PER_UNIT = {"minute" => 1 / 60.0, "hour" => 1.0, "day" => 24.0, "week" => 24.0 * 7, "month" => 24.0 * 30, "year" => 24.0 * 365.25}.freeze

  Due = Struct.new(:date_obj, :date, :lang, :is_recurring, :string, :timezone, keyword_init: true) do
    attr_accessor :orig_date_str

    def initialize(*arg_hashes)
      if arg_hashes.is_a?(Array)
        arg_hash = arg_hashes.first
      end
      if arg_hash.nil?
        super()
        return
      end
      @orig_date_str = arg_hash&.dig("date").freeze
      arg_hash[:date_obj] = if arg_hash&.dig("date").nil?
        nil
      elsif arg_hash&.dig("date")&.to_s&.upcase&.include?("T")
        Time.parse(arg_hash["date"]).utc
      else
        Date.parse(arg_hash["date"])
      end
      super(arg_hash)
    end

    def blank?
      date.blank? && string.blank?
    end

    def bump
      if string.blank?
        TodoistRestClient.logger.error { "You can only bump recurring tasks" }
        return nil
      end
      mm = string.match(RECURRING_REGEX)
      unless mm
        TodoistRestClient.logger.error { "Cannot parse the string of this due obj: #{string}" }
        return nil
      end
      return bump_to_day_of_month(mm[:day_of_month].to_i) if mm[:day_of_month]

      hours = (mm[:num] || 1).to_i * HOURS_PER_UNIT.fetch(mm[:unit].downcase)
      if date_obj.is_a?(Date) && hours % 24 == 0
        days = (hours / 24).to_i
        date_today = Todoist.today
        if date_today + days > date_obj
          self.date_obj = date_today + days
          date_obj.to_s
        end
      else
        bumped = time_at_next_qarter_hour + hours * 3600
        if bumped > date_obj
          self.date_obj = Time.utc(bumped.year, bumped.month, bumped.day, bumped.hour, bumped.min)
          date_obj.strftime("%Y-%m-%dT%H:%M:%S")
        end
      end
    end

    # Moves the due date to the next `day` of a month after today, keeping any time of day.
    def bump_to_day_of_month(day)
      target = next_day_of_month(day)
      if date_obj.is_a?(Date)
        if target > date_obj
          self.date_obj = target
          date_obj.to_s
        end
      else
        bumped = Time.utc(target.year, target.month, target.day, date_obj.hour, date_obj.min)
        if bumped > date_obj
          self.date_obj = bumped
          date_obj.strftime("%Y-%m-%dT%H:%M:%S")
        end
      end
    end

    # The first date after `after` that falls on `day` of its month. A day past the end of
    # a short month lands on that month's last day, as Todoist does with "ev 31".
    def next_day_of_month(day, after = Todoist.today)
      [after, after.next_month].each do |month|
        last = Date.new(month.year, month.month, -1).day
        candidate = Date.new(month.year, month.month, [day, last].min)
        return candidate if candidate > after
      end
    end

    def days_until
      (Date.parse(date) - Todoist.today).to_i
    end

    def present?
      !blank?
    end

    def recurring?
      is_recurring.present?
    end

    def parse_due
      regex = /^(?:ev(?:ery)?(?<bang>!)?)\s+(?<dates>.+?)(?:\s+(?:at\s+)?(?<time>\d{1,2}(?::\d{1,2})?))?(?:\s+starting\s+(?<starting>.+?))?(?:\s+ending\s+(?<ending>.+?))?$/i
      date_parts = string.match(regex)
      date_parts[:dates].split(/,\s/)
    end

    def time_at_next_qarter_hour(start_time = nil)
      start_time ||= Todoist.now
      minutes = ((start_time.min + 14) / 15) * 15
      top_of_hour = Time.utc(start_time.year, start_time.month, start_time.day, start_time.hour, 0, 0)
      top_of_hour + minutes * 60
    end
  end
end
