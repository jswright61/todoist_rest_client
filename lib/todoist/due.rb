class Todoist
  # The one grammar for a recurring due string, splitting it into its parts:
  #
  #   "every! mon, fri at 9am starting dec 1 ending dec 31"
  #    bang: "!"  dates: "mon, fri"  time: "9am"  start_date: "dec 1"  end_date: "dec 31"
  #
  # It accepts every form Todoist accepts, not just the preferred style: "every" or "ev",
  # any date wording, and times as 09:00, 9:00, 9am or 9:30 pm, with or without "at".
  # Utilities.normalize_due_string rewrites a string to the preferred style; Due.interval
  # decides whether bump can calculate from its dates.
  DUE_REGEX = /
    \A\s*ev(?:ery)?(?<bang>!)?\s+
    (?<dates>.+?)
    (?:\s+(?:at\s+)?(?<time>\d{1,2}(?::\d\d)?\s*[ap]m|\d{1,2}:\d\d))?
    (?:\s+starting\s+(?<start_date>.+?))?
    (?:\s+ending\s+(?<end_date>.+?))?
    \s*\z
  /xi

  # The dates of a recurrence Due#bump can calculate: an interval (singular or plural,
  # with the count optional: "3 days", "day") or a day of the month ("15", "15th").
  #
  # "ev n" with no unit means day n of every month, so only 1-31 match; "ev 35" is almost
  # certainly "ev 35 days" with the unit left off, and is rejected.
  INTERVAL_REGEX = /
    \A(?:
      (?:(?<num>\d+)\s+)?(?<unit>minute|hour|day|week|month|year)s?
    |
      (?<day_of_month>3[01]|[12]\d|[1-9])(?:st|nd|rd|th)?
    )\z
  /xi
  HOURS_PER_UNIT = {"minute" => 1 / 60.0, "hour" => 1.0, "day" => 24.0, "week" => 24.0 * 7, "month" => 24.0 * 30, "year" => 24.0 * 365.25}.freeze

  Due = Struct.new(:date_obj, :date, :lang, :is_recurring, :string, :timezone) do
    extend ApiStruct

    attr_accessor :orig_date_str

    def self.prepare(attrs)
      attrs[:date_obj] = parse_date(attrs[:date])
      attrs
    end

    # The interval or day of month in a due string's dates, as INTERVAL_REGEX MatchData,
    # or nil when bump can't calculate from it.
    def self.interval(string)
      parts = string.to_s.match(DUE_REGEX)
      parts && parts[:dates].match(INTERVAL_REGEX)
    end

    # A UTC Time for a date with a time of day, a Date for one without, nil for none.
    def self.parse_date(date)
      return if date.nil?

      date.to_s.upcase.include?("T") ? Time.parse(date).utc : Date.parse(date)
    end

    # Keeps the date string as Todoist sent it.
    def initialize(**)
      super
      @orig_date_str = date.freeze
    end

    def blank?
      date.blank? && string.blank?
    end

    def bump
      if string.blank?
        TodoistRestClient.logger.error { "You can only bump recurring tasks" }
        return nil
      end
      mm = Due.interval(string)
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

    def time_at_next_qarter_hour(start_time = nil)
      start_time ||= Todoist.now
      minutes = ((start_time.min + 14) / 15) * 15
      top_of_hour = Time.utc(start_time.year, start_time.month, start_time.day, start_time.hour, 0, 0)
      top_of_hour + minutes * 60
    end
  end
end
