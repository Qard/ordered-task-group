module OrderedTaskGroup
  # Collection of multiple independent errors.
  class AggregateError < Exception
    getter errors : Array(Exception)

    def initialize(@errors : Array(Exception))
      super(build_message(@errors))
    end

    private def build_message(errors : Array(Exception)) : String
      return "Multiple errors" if errors.empty?
      "Multiple errors (#{errors.size}): #{errors[0].message}"
    end
  end
end
