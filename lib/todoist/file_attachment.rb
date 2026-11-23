class Todoist
  FileAttachment = Struct.new(:file_name, :file_size, :file_type, :file_url, :resource_type, :upload_state,
    :image, :image_height, :image_width) do
    extend ApiStruct

    # A comment without an attachment still gets a FileAttachment, with every field blank.
    # Defining empty? makes blank? and present? work on it.
    def empty? = to_h.values.all?(&:blank?)
  end
end
