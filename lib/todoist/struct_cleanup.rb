class Todoist
  module StructCleanup
    def fields_to_date_time(args, dt_fields)
      dt_fields.each do |fld|
        if args[fld].present?
          begin
            text_value = args.delete(fld)
            args[fld.to_sym] = Time.parse(text_value).utc
          rescue ArgumentError
            args[fld.to_sym] = text_value
          end
        end
      end
    end

    def ignore_undefined_keys(args)
      args[:jsw_ignored_keys] = []
      args.keys.each do |k|
        if !respond_to?(k)
          args.delete(k)
          args[:jsw_ignored_keys] << k
        end
      end
    end

    def replace_keys(args, replacements)
      replacements.each do |old_key, new_key|
        if args.key?(old_key)
          args[new_key.to_sym] = args.delete(old_key)
        elsif args.key?(old_key.to_s)
          args[new_key.to_sym] = args.delete(old_key.to_s)
        elsif args.key?(old_key.to_sym)
          args[new_key.to_sym] = args.delete(old_key.to_sym)
        end
      end
    end

    def properties_to_desc
      self.description = "```~~~begin_yaml~~~\n#{jsw_properties.to_yaml}~~~end_yaml~~~```"
    end
  end
end
