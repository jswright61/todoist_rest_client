class Todoist
  class DateParser
    attr_reader :due_parts, :dates

    def initialize(due_str)
      due_str.downcase!
      @due_parts = due_str.match(due_regex)
      return if @due_parts.nil?
      @dates = @due_parts[:dates].split(",").map(&:strip)
    end

    def parse
    end

    def due_regex
      %r{^(?:ev(?:ery)? # string must start with ev or every
        (?<bang>!)?) # optional bang
        \s+(?<dates>.+?) # all valid strings must have some kind of date
        (?:\s+(?:at\s+)? # the keyword at is optional in front of a time
        (?<time>\d{1,2}(?::\d{1,2})?))? # a time is optional and pretty permissive by personal convention should be hh:mm
        (?:\s+starting\s+(?<starting>.+?))? # optional starting date
        (?:\s+ending\s+(?<ending>.+?))? # optional ending date
        $}x
    end
  end
end
