class Todoist
  RECURRING_REGEX = /ev(?:ery)?\s+(\d+)\s+(minutes|hours|days|weeks|months|years)/i
  HOURS_PER_UNIT = {"minutes" => 1 / 60.0, "hours" => 1.0, "days" => 24.0, "weeks" => 24.0 * 7, "months" => 24.0 * 30, "years" => 24.0 * 365.25}.freeze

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
      hours = mm[1].to_i * HOURS_PER_UNIT.fetch(mm[2].downcase)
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
