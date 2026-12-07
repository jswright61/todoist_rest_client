# TodoistRestClient

A Ruby client for the [Todoist API](https://developer.todoist.com/rest/v2/). Wraps the REST v1 and Sync v9 APIs with rich domain objects for tasks, projects, labels, sections, and comments.

## Installation

In your Gemfile:

```ruby
gem "todoist_rest_client"
```

```
gem install todoist_rest_client
```

## Setup

```ruby
require "todoist_rest_client"

td = TodoistRestClient.new(ENV["TODOIST_TOKEN"])
```

The token is required. Retrieve it from [Todoist integrations settings](https://app.todoist.com/app/settings/integrations/developer).

Any other keyword arguments go to the underlying [RestRequestor](https://github.com/jswright61/rest_requestor). For example, to fail at once instead of retrying transient failures, and leave retrying to the caller:

```ruby
td = TodoistRestClient.new(ENV["TODOIST_TOKEN"], retry_time_limit: 0)
```

### Logger

Defaults to stdout. Override before or after initialization:

```ruby
TodoistRestClient.logger = Logger.new("log/todoist.log")
```

### Time zone

All due dates and timestamps are interpreted in UTC; there is no timezone override.

## Basic usage

### Tasks

```ruby
# Fetch all tasks (cached after first call)
td.tasks        # => dated tasks only
td.tasks(:all)  # => all tasks
td.tasks(:undated)

# Force refresh
td.tasks(:all, force: true)

# Single task by ID
td.single_task("abc123")

# Create a task
td.create(:task, content: "Buy oat milk", due_string: "tomorrow", priority: 3)

# Update a task
td.update_task("abc123", due_string: "next monday", priority: 4)

# Close (complete) a task
td.close_task("abc123")

# Delete a task
td.delete_task("abc123")
```

### Task objects

Tasks are `Todoist::Task` structs with typed fields:

```ruby
task = td.single_task("abc123")

task.content        # => "Buy oat milk"
task.project_id     # => "987654"
task.project_name   # => "Inbox"
task.priority       # => 3
task.labels         # => ["errands"]
task.parent_id      # => nil
task.due.date       # => "2025-06-16"
task.due.string     # => "every mon"
task.due.recurring? # => true
task.due.days_until # => 3
task.url            # => "https://todoist.com/showTask?id=abc123"
```

Tasks also support embedded YAML properties in the description (fenced with `~~~begin_yaml~~~` / `~~~end_yaml~~~`):

```ruby
task.jsw_properties  # => { priority: :high, source: "email" }
```

To build a struct from a raw API hash yourself, use `from_api`. It doesn't modify the hash, and it ignores fields the struct doesn't define, listing them in `jsw_ignored_keys`, so a field Todoist adds later won't raise:

```ruby
Todoist::Task.from_api({"id" => "abc123", "content" => "Buy oat milk", "new_field" => 1})
Todoist::Task.new(id: "abc123", content: "Buy oat milk") # plain keywords, no API reshaping
```

### Projects

```ruby
td.projects           # => [Todoist::Project, ...]

proj = td.projects.first
proj.name             # => "Ruby 2"
proj.root_name        # => "ruby"   (name without trailing number)
proj.p_num            # => 2
proj.id               # => "2250577852"
proj.inbox?           # => false
proj.archived?        # => false

# Look up by name or root name
td.project_id("Ruby")         # => "2250577852"
td.project_id("ruby")         # => same
td.project_name("2250577852") # => "Ruby 2"
```

### Scheduling helpers

```ruby
# Next available date across all projects
td.next_task_date

# Next available date within a root project name
td.next_task_date(root_name: "ruby", days: [1, 2, 4])  # Mon/Tue/Thu only

# Tasks-per-day breakdown for the next N days
td.tasks_per_day(days_out: 14, root_name: "tech")
# => [{date: "2025-06-17", tasks: 3, wday: 2}, ...]

# Add a due date based on project scheduling rules
td.add_due_date(task_id, project_id)

# Find a project with capacity, creating a new numbered project if all are full
td.next_project_id("ruby")
```

### Labels

```ruby
td.labels  # => [Todoist::Label, ...]

label = td.labels.first
label.name      # => "auto_schedule"
label.favorite? # => false
```

### Sections

```ruby
td.sections                    # all sections
td.sections("2250577852")      # sections for a specific project
```

### Comments

```ruby
td.task_comments("abc123")  # => [Todoist::Comment, ...]
td.add_comment("abc123", "Picked up at Trader Joe's")
td.update_comment("cmt456", "Updated note")
```

### Project rules

Project scheduling rules are stored as JSON in a task description with the label `project_rules`. Retrieve them with:

```ruby
td.project_rules(root_name: "ruby")
# => { "days" => [1, 2, 4], "look_ahead" => 28, ... }

td.rules
# => all rule tasks as an array of symbolized hashes, each with :t_id and :t_name
```

## Sync API

The Sync v9 client is available for bulk operations. Most day-to-day work uses the REST client above; reach for Sync when you need to batch commands or access sync-only fields.

```ruby
# Full sync (all resource types)
resp = td.sync
resp.items     # => [Todoist::Task, ...]
resp.projects  # => [Todoist::Project, ...]

# Targeted sync
resp = td.sync(resource_types: [:items, :projects])

# Bulk move items
td.move_item("abc123", project_id: "2250577852")

# Delete duplicates by content
td.delete_duplicates("Buy oat milk")
```

## Due date normalization

`Todoist::Utilities.normalize_due_string` normalizes recurring due strings to a canonical format:

```ruby
Todoist::Utilities.normalize_due_string("every monday")  # => "ev mon"
Todoist::Utilities.normalize_due_string("every 2 weeks") # => "ev 14 days"
Todoist::Utilities.normalize_due_string("every june 15") # => "ev 15 jun"
```

Returns `nil` if the string is already normalized. Raises `ArgumentError` if the string isn't a recognized recurrence pattern.

## Console

A Pry console with `$td` pre-loaded:

```
TODOIST_TOKEN=your_token bin/console
```

## Development

```
bundle exec rake test   # run the test suite
bundle exec standardrb  # lint
```
