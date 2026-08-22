require_relative "test_helper"

class TodoistClientTest < Minitest::Test
  def test_initialize_requires_token
    assert_raises(ArgumentError) { TodoistClient.new }
  end

  def test_initialize_sets_auth_header
    client = TodoistClient.new("mytoken")
    assert_equal "Bearer mytoken", client.instance_variable_get(:@auth)
  end

  def test_default_logger_is_stdout
    TodoistClient.instance_variable_set(:@logger, nil)
    assert_instance_of Logger, TodoistClient.logger
  end

  def test_custom_logger
    custom = Logger.new(StringIO.new)
    TodoistClient.logger = custom
    assert_equal custom, TodoistClient.logger
  ensure
    TodoistClient.instance_variable_set(:@logger, nil)
  end

  def test_base_urls_defined
    assert TodoistClient::BASE[:rest][:v1].include?("api.todoist.com")
    assert TodoistClient::BASE[:sync][:v1].include?("api.todoist.com")
  end
end
