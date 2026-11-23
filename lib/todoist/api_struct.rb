class Todoist
  # Builds a Struct from a hash returned by the Todoist API. Extend a Struct with it and
  # call `.from_api(hash)`:
  #
  #   Label = Struct.new(:id, :name) { extend ApiStruct }
  #   Label.from_api({"id" => "1", "name" => "work"})
  #
  # The caller's hash is never modified. Keys are symbolized, the struct's `prepare` hook
  # reshapes them (renames, parsed times, nested structs), and any key that isn't a
  # member is dropped and listed in `jsw_ignored_keys` (when the struct has that member)
  # rather than raising, so a field Todoist adds later can't break the client.
  module ApiStruct
    def from_api(hash)
      attrs = prepare(hash.to_h.transform_keys(&:to_sym))
      known, ignored = attrs.partition { |key, _| members.include?(key) }.map(&:to_h)
      known[:jsw_ignored_keys] = ignored.keys if members.include?(:jsw_ignored_keys)
      new(**known)
    end

    # Override to reshape the symbolized API hash before it's filtered to members.
    def prepare(attrs) = attrs

    # Replaces each present, non-blank value of `keys` with a UTC Time, leaving a value
    # that won't parse as it was.
    def parse_times(attrs, *keys)
      keys.each do |key|
        next if attrs[key].blank?

        attrs[key] = begin
          Time.parse(attrs[key]).utc
        rescue ArgumentError
          attrs[key]
        end
      end
      attrs
    end

    # Moves the value at `from` to `to`, when `from` is present.
    def rename(attrs, from, to)
      attrs[to] = attrs.delete(from) if attrs.key?(from)
      attrs
    end
  end
end
