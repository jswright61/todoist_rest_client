class Todoist
  FileAttachment = Struct.new(:file_name, :file_size, :file_type, :file_url, :resource_type, :upload_state,
    :image, :image_height, :image_width) do
    extend ApiStruct
  end
end
