defmodule JSV.ContainsTest do
  use ExUnit.Case, async: true

  defp details(schema, data) do
    root = JSV.build!(schema)
    assert {:error, err} = JSV.validate(data, root)

    err
    |> JSV.normalize_error(sort: :asc)
    |> Map.fetch!(:details)
    |> summarize()
  end

  defp summarize(units) do
    Enum.map(units, fn unit ->
      errors = unit.errors |> Enum.sort_by(& &1.kind) |> Enum.map(&summarize_error/1)
      {unit.instanceLocation, unit.evaluationPath, errors}
    end)
  end

  defp summarize_error(%{details: units} = error) do
    {error.kind, error.message, summarize(units)}
  end

  defp summarize_error(error) do
    {error.kind, error.message}
  end

  describe "normalized errors with a list that fails a keyword validated before 'contains'" do
    test "the list satisfies 'contains'" do
      schema = %{"allOf" => [%{"minItems" => 2}], "contains" => %{"type" => "integer"}}

      assert [
               {"#", "#",
                [
                  {:allOf, "value did not conform to all of the given schemas",
                   [{"#", "#/allOf/0", [{:minItems, "value should have at least 2 items, got 1"}]}]}
                ]}
             ] == details(schema, [1])
    end

    test "fewer items than 'minContains' match 'contains'" do
      schema = %{
        "allOf" => [%{"minItems" => 4}],
        "contains" => %{"type" => "integer"},
        "minContains" => 3
      }

      assert [
               {"#", "#",
                [
                  {:allOf, "value did not conform to all of the given schemas",
                   [{"#", "#/allOf/0", [{:minItems, "value should have at least 4 items, got 3"}]}]},
                  {:minContains, "list contains only 2 item(s) validating the 'contains' schema, 3 are required"}
                ]}
             ] == details(schema, [1, "a", 2])
    end

    test "only the item that does not match 'contains' is unevaluated" do
      schema = %{
        "allOf" => [%{"minItems" => 3}],
        "contains" => %{"type" => "integer"},
        "unevaluatedItems" => false
      }

      assert [
               {"#", "#",
                [
                  {:allOf, "value did not conform to all of the given schemas",
                   [{"#", "#/allOf/0", [{:minItems, "value should have at least 3 items, got 2"}]}]}
                ]},
               {"#/1", "#/unevaluatedItems", [{:boolean_schema, "value was rejected from boolean schema: false"}]}
             ] == details(schema, [1, "a"])
    end
  end
end
