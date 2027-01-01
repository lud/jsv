defmodule JSV.UniqueItemsTest do
  use ExUnit.Case, async: true

  defmodule Measure do
    use JSV.Schema

    defschema value: number()
  end

  defmodule Circle do
    use JSV.Schema

    @skip_keys [:kind]
    defschema kind: const("circle"),
              size: integer()
  end

  defmodule Square do
    use JSV.Schema

    @skip_keys [:kind]
    defschema kind: const("square"),
              size: integer()
  end

  defp validate(data, schema \\ %{}) do
    JSV.validate(data, JSV.build!(Map.put(schema, :uniqueItems, true)))
  end

  defp errors(data, schema \\ %{}) do
    assert {:error, err} = validate(data, schema)
    %{details: details} = JSV.normalize_error(err)

    for unit <- details, error <- unit.errors do
      {unit.instanceLocation, error.kind, error.message}
    end
  end

  defp first_two_equal do
    [{"#", :uniqueItems, "value must contain unique items but values at indices 0 and 1 are equal"}]
  end

  describe "uniqueItems with an integer and a float of the same value" do
    test "as items: an error with the indices of each duplicate and of the first equal item" do
      assert [
               {"#", :uniqueItems,
                "value must contain unique items but values at indices 1 and 2 are equal and values at indices 1 and 3 are equal"}
             ] == errors([2, 1, 1.0, 1])
    end

    test "nested in lists: an error" do
      assert first_two_equal() == errors([[1], [1.0]])
    end

    test "nested in objects, several levels down: an error" do
      assert first_two_equal() == errors([%{"a" => [%{"b" => 1}]}, %{"a" => [%{"b" => 1.0}]}])
    end

    test "in objects cast to structs by a schema module: an error" do
      assert first_two_equal() == errors([%{"value" => 1}, %{"value" => 1.0}], %{items: Measure})
    end
  end

  describe "uniqueItems with equal numbers of other forms" do
    test "zero and negative zero: an error" do
      assert first_two_equal() == errors([0, -0.0])
    end

    test "a whole Decimal and a float of the same value: an error" do
      assert first_two_equal() == errors([Decimal.new("1.0"), 1.0])
    end
  end

  describe "uniqueItems with Decimals nested in the items" do
    test "a whole Decimal and an integer of the same value, in lists: an error" do
      assert first_two_equal() == errors([[Decimal.new("1.0")], [1]])
    end

    test "two Decimals that differ by their trailing zeros only, in objects: an error" do
      assert first_two_equal() == errors([%{"a" => Decimal.new("1.5")}, %{"a" => Decimal.new("1.50")}])
    end
  end

  describe "uniqueItems with numbers of different values" do
    test "a float with the integer part of an integer: valid" do
      assert {:ok, [1, 1.5]} == validate([1, 1.5])
    end

    test "a large integer and the nearest float: valid" do
      data = [9_007_199_254_740_993, 9_007_199_254_740_992.0]
      assert {:ok, data} === validate(data)
    end

    test "two fractional Decimals that differ only past the precision of the context: valid" do
      prefix = "1." <> String.duplicate("3", 40)
      a = Decimal.new(prefix <> "1", max_digits: 50)
      b = Decimal.new(prefix <> "2", max_digits: 50)
      data = [a, b, [a], [b]]

      assert {:ok, data} === validate(data)
    end
  end

  describe "uniqueItems with unique items" do
    test "objects cast to structs of two schema modules that hold the same field values: valid" do
      data = [%{"kind" => "circle", "size" => 1}, %{"kind" => "square", "size" => 1}]

      assert {:ok, [%Circle{size: 1}, %Square{size: 1}]} ==
               validate(data, %{items: %{anyOf: [Circle, Square]}})
    end

    test "whole floats and whole Decimals, as items and nested: valid, and returned as given" do
      data = [
        1.0,
        Decimal.new("2.0"),
        [3.0, Decimal.new("4.0")],
        %{"a" => 5.0, "b" => [Decimal.new("6.00")]}
      ]

      assert {:ok, data} === validate(data)
    end
  end
end
