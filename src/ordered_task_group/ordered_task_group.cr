module OrderedTaskGroup
  class OrderedTaskGroup(T)
    include Indexable(T)
    include Iterable(T)

    {% if flag?(:execution_context) %}
      @execution_context : Fiber::ExecutionContext
    {% end %}

    private record TaskResult(T), value : T?, error : Exception?

    private record TaskEntry(T), channel : Channel(TaskResult(T)), result : Atomic(Pointer(Void))

    @mutex = Mutex.new
    @tasks = [] of TaskEntry(T)

    @remaining = Atomic(Int32).new(0)
    @wait_channel = Channel(Nil).new(1)
    @wait_emitted = Atomic(Bool).new(false)

    {% if flag?(:execution_context) %}
      def initialize(@execution_context : Fiber::ExecutionContext = Fiber::ExecutionContext.default)
      end
    {% else %}
      def initialize
      end
    {% end %}

    def size : Int32
      @mutex.synchronize { @tasks.size }
    end

    def add(n : Int32 = 1) : Nil
      raise ArgumentError.new("n must be >= 0") if n < 0
      return if n == 0
      @remaining.add(n)
      nil
    end

    def done : Nil
      new_value = @remaining.sub(1)
      raise ArgumentError.new("done called too many times") if new_value < 0

      if new_value == 0 && @wait_emitted.compare_and_set(false, true)
        @wait_channel.send(nil)
      end

      nil
    end

    def spawn(&block : -> T) : Int32
      channel = Channel(TaskResult(T)).new(1)
      result_ptr = Atomic(Pointer(Void)).new(Pointer(Void).null)

      index = @mutex.synchronize do
        idx = @tasks.size
        @tasks << TaskEntry(T).new(channel, result_ptr)
        idx
      end

      add

      # Capture block as proc to avoid macro scoping issues
      task_proc = block

      do_spawn do
        begin
          result = TaskResult(T).new(task_proc.call, nil)
        rescue ex
          result = TaskResult(T).new(nil, ex)
        ensure
          result_ptr.set(Box.box(result))
          channel.send(result)
          done
        end
        nil
      end

      index
    end

    def unsafe_fetch(index : Int) : T
      task = @mutex.synchronize { @tasks[index.to_i]? }
      raise IndexError.new unless task

      result = task_result(task)
      raise result.error.not_nil! if result.error
      result.value.not_nil!
    end

    def []?(index : Int) : T?
      task = @mutex.synchronize { @tasks[index.to_i]? }
      return nil unless task

      ptr = task.result.get
      return nil if ptr.null?

      result = Box(TaskResult(T)).unbox(ptr)

      raise result.error.not_nil! if result.error
      result.value
    end

    def each(&block : T ->) : Nil
      local_tasks = @mutex.synchronize { @tasks.dup }
      local_tasks.each do |task|
        result = task_result(task)
        raise result.error.not_nil! if result.error
        yield result.value.not_nil!
      end
      nil
    end

    def wait : Nil
      # Always scan tasks for errors, even if already complete.
      if @remaining.get != 0
        @wait_channel.receive
      end

      errors = [] of Exception
      local_tasks = @mutex.synchronize { @tasks.dup }
      local_tasks.each do |task|
        result = task_result(task)
        errors << result.error.not_nil! if result.error
      end

      raise AggregateError.new(errors) unless errors.empty?
      nil
    end

    private def task_result(task : TaskEntry(T)) : TaskResult(T)
      ptr = task.result.get
      if !ptr.null?
        Box(TaskResult(T)).unbox(ptr)
      else
        result = task.channel.receive
        task.result.set(Box.box(result))
        result
      end
    end

    private def do_spawn(&block)
      task_proc = block
      {% if flag?(:execution_context) %}
        @execution_context.spawn { task_proc.call }
      {% else %}
        ::spawn { task_proc.call }
      {% end %}
    end
  end
end
