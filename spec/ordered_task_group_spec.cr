require "./spec_helper"

describe OrderedTaskGroup::OrderedTaskGroup do
  it "yields results in submission order" do
    group = OrderedTaskGroup::OrderedTaskGroup(Int32).new

    group.spawn do
      sleep 2.milliseconds
      1
    end

    group.spawn do
      2
    end

    results = [] of Int32
    group.each { |v| results << v }

    results.should eq([1, 2])
  end

  it "supports blocking index access" do
    group = OrderedTaskGroup::OrderedTaskGroup(Int32).new

    idx = group.spawn do
      sleep 1.millisecond
      123
    end

    group[idx].should eq(123)
  end

  it "supports non-blocking []?" do
    group = OrderedTaskGroup::OrderedTaskGroup(Int32).new

    idx = group.spawn do
      sleep 2.milliseconds
      123
    end

    group[idx]?.should be_nil
    group[idx].should eq(123)
  end

  it "wait aggregates failures" do
    group = OrderedTaskGroup::OrderedTaskGroup(Int32).new

    group.spawn do
      raise "boom"
    end

    group.spawn do
      raise "bang"
    end

    Fiber.yield

    ex = expect_raises(OrderedTaskGroup::AggregateError) do
      group.wait
    end

    ex.errors.size.should eq(2)
  end
end
