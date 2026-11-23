require_relative "lib/todoist_rest_client/version"

Gem::Specification.new do |spec|
  spec.name = "todoist_rest_client"
  spec.version = TodoistRestClient::VERSION
  spec.authors = ["Scott Wright"]
  spec.email = ["scott@wrightzone.com"]

  spec.summary = "A Ruby client for the Todoist API"
  spec.description = "Wraps the Todoist REST v1 and Sync v9 APIs with typed domain objects for tasks, projects, labels, sections, and comments, plus scheduling helpers for spreading tasks across days and numbered projects."
  spec.homepage = "https://codeberg.org/jswright61/todoist_rest_client"
  spec.license = "MIT"

  spec.required_ruby_version = ">= 3.2"

  spec.files = Dir["lib/**/*", "LICENSE"]
  spec.require_paths = ["lib"]

  spec.add_dependency "conveniences", ">= 0.1"
  spec.add_dependency "logger"
  spec.add_dependency "rest_requestor", ">= 0.4"

  spec.add_development_dependency "minitest", "~> 5.0"
  spec.add_development_dependency "standard", "~> 1.0"
  spec.add_development_dependency "rake", "~> 13.0"
  spec.add_development_dependency "pry", "~> 0.14"
end
