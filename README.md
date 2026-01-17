# OrderedTaskGroup

A concurrent task orchestration library for Crystal that combines the power of WaitGroups with indexed and ordered result retrieval.

## Overview

`OrderedTaskGroup` provides a way to spawn concurrent tasks and retrieve their results either by index or by iterating through them in submission order, regardless of their completion order. It implements both `Indexable(T)` and `Iterable(T)` interfaces, making it a natural fit for Crystal's collection ecosystem.

Think of it as a WaitGroup that:
- Tracks task results, not just completion
- Maintains submission order for iteration
- Supports random access to specific task results
- Aggregates errors from all failed tasks

## Installation

1. Add the dependency to your `shard.yml`:

   ```yaml
   dependencies:
     ordered_task_group:
       github: Sequins-dev/ordered-task-group
   ```

2. Run `shards install`

## Usage

### Basic Task Spawning and Iteration

```crystal
require "ordered_task_group"

# Create a task group for Int32 results
group = OrderedTaskGroup::OrderedTaskGroup(Int32).new

# Spawn concurrent tasks
group.spawn do
  sleep 2.milliseconds
  1
end

group.spawn do
  # Completes first, but yields second
  2
end

# Iterate results in submission order
group.each do |result|
  puts result  # => 1, then 2
end
```

### Random Access to Task Results

```crystal
group = OrderedTaskGroup::OrderedTaskGroup(String).new

# spawn returns the task index
index = group.spawn do
  sleep 10.milliseconds
  "task result"
end

# Blocking access - waits for the task to complete
result = group[index]
puts result  # => "task result"
```

### Non-Blocking Access

```crystal
group = OrderedTaskGroup::OrderedTaskGroup(Int32).new

idx = group.spawn do
  sleep 100.milliseconds
  42
end

# Non-blocking check - returns nil if not ready
if value = group[idx]?
  puts "Ready: #{value}"
else
  puts "Not ready yet"
end

# Later, blocking access
puts group[idx]  # => 42
```

### Wait for All Tasks

```crystal
group = OrderedTaskGroup::OrderedTaskGroup(Int32).new

10.times do |i|
  group.spawn { expensive_calculation(i) }
end

# Wait for all tasks to complete
group.wait

puts "All tasks completed!"
```

### Error Aggregation

When tasks fail, errors are collected and raised as an `AggregateError`:

```crystal
group = OrderedTaskGroup::OrderedTaskGroup(Int32).new

group.spawn { raise "error 1" }
group.spawn { raise "error 2" }
group.spawn { 123 }  # This one succeeds

begin
  group.wait
rescue ex : OrderedTaskGroup::AggregateError
  puts "#{ex.errors.size} tasks failed"
  ex.errors.each do |error|
    puts "  - #{error.message}"
  end
end
```

Errors are also raised when accessing failed tasks:

```crystal
idx = group.spawn { raise "boom!" }

group[idx]  # Raises the original exception
```

### Manual Task Tracking

For advanced use cases, you can manually track task counts:

```crystal
group = OrderedTaskGroup::OrderedTaskGroup(Int32).new

# Add to the counter
group.add(5)

5.times do
  spawn do
    result = perform_work()
    # Manually signal completion
    group.done
  end
end

group.wait  # Waits for 5 done() calls
```

### Custom Execution Context

```crystal
# Use a specific execution context
context = Fiber::ExecutionContext.new(...)
group = OrderedTaskGroup::OrderedTaskGroup(Int32).new(context)

# All spawned tasks will use this context
group.spawn { 42 }
```

## API Reference

### `OrderedTaskGroup(T)`

#### `#initialize(execution_context : Fiber::ExecutionContext = Fiber::ExecutionContext.default)`

Creates a new task group for results of type `T`.

#### `#spawn(&block : -> T) : Int32`

Spawns a new task and returns its index. The block's return value becomes the task result.

**Returns:** The task index, which can be used with `[]` or `[]?`

#### `#each(&block : T ->) : Nil`

Iterates through all task results in submission order, waiting for each to complete.

#### `#[](index : Int) : T`

Blocking access to a task result. Waits for the task to complete and returns the result, or raises the task's exception if it failed.

**Raises:** `IndexError` if index is out of bounds, or the task's exception if it failed

#### `#[]?(index : Int) : T?`

Non-blocking access to a task result. Returns `nil` if the task hasn't completed yet, the result if it has, or raises the task's exception if it failed.

**Returns:** The task result, or `nil` if not ready

**Raises:** The task's exception if it failed

#### `#wait : Nil`

Waits for all spawned tasks to complete.

**Raises:** `AggregateError` if any tasks failed

#### `#add(n : Int32 = 1) : Nil`

Increments the task counter by `n`. Must be balanced with `n` calls to `#done`.

**Raises:** `ArgumentError` if `n` is negative

#### `#done : Nil`

Decrements the task counter. Signals completion of one task when using manual tracking.

**Raises:** `ArgumentError` if called more times than `#add`

#### `#size : Int32`

Returns the number of spawned tasks.

### `AggregateError`

Exception raised when one or more tasks fail.

#### `#errors : Array(Exception)`

The array of exceptions from failed tasks.

## Use Cases

- **Parallel data processing**: Process items concurrently and collect results in order
- **Web scraping**: Fetch multiple URLs concurrently, process responses in submission order
- **Batch operations**: Execute multiple database queries in parallel, handle results sequentially
- **Pipeline stages**: Fan out work, then collect and process results in a specific order
- **Testing**: Spawn multiple test scenarios and verify results in a predictable order

## Testing

```bash
crystal spec
```

## Development

### Code Formatting

```bash
crystal tool format
```

## Contributing

1. Fork it (https://github.com/Sequins-dev/ordered-task-group/fork)
2. Create your feature branch (`git checkout -b my-new-feature`)
3. Run tests (`crystal spec`)
4. Format code (`crystal tool format`)
5. Commit your changes (`git commit -am 'Add some feature'`)
6. Push to the branch (`git push origin my-new-feature`)
7. Create a new Pull Request

## Contributors

- [Stephen Belanger](https://github.com/qard) - creator and maintainer

## License

MIT License - see LICENSE file for details
