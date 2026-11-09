require_relative "test_helper"

class TodoistRestClientTest < Minitest::Test
  def test_initialize_requires_token
    assert_raises(ArgumentError) { TodoistRestClient.new }
  end

  def test_initialize_sets_auth_header
    client = TodoistRestClient.new("mytoken")
    assert_equal "Bearer mytoken", client.instance_variable_get(:@auth)
  end

  def test_default_logger_is_stdout
    TodoistRestClient.instance_variable_set(:@logger, nil)
    assert_instance_of Logger, TodoistRestClient.logger
  end

  def test_default_logger_skips_debug
    TodoistRestClient.instance_variable_set(:@logger, nil)
    assert_equal Logger::INFO, TodoistRestClient.logger.level
  ensure
    TodoistRestClient.instance_variable_set(:@logger, nil)
  end

  def test_paginated_request_prints_nothing
    client = TodoistRestClient.new("mytoken")
    pages = [{"results" => [{"id" => "1"}], "next_cursor" => "c2"}, {"results" => [{"id" => "2"}], "next_cursor" => nil}]
    client.define_singleton_method(:api_rest_request) { |*_args, **_kwargs| pages.shift }
    TodoistRestClient.instance_variable_set(:@logger, nil)

    results = nil
    assert_output("", "") { results = client.paginated_request("tasks") }
    assert_equal %w[1 2], results.map { |r| r["id"] }
  ensure
    TodoistRestClient.instance_variable_set(:@logger, nil)
  end

  def test_custom_logger
    custom = Logger.new(StringIO.new)
    TodoistRestClient.logger = custom
    assert_equal custom, TodoistRestClient.logger
  ensure
    TodoistRestClient.instance_variable_set(:@logger, nil)
  end

  def test_base_urls_defined
    assert TodoistRestClient::BASE[:rest][:v1].include?("api.todoist.com")
    assert TodoistRestClient::BASE[:sync][:v1].include?("api.todoist.com")
  end
end
