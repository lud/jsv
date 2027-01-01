defmodule JSV.NotTest do
  use ExUnit.Case, async: true

  defp locations(schema, data) do
    root = JSV.build!(schema)
    assert {:error, err} = JSV.validate(data, root)

    err
    |> JSV.normalize_error()
    |> Map.fetch!(:details)
    |> Enum.map(fn unit ->
      {unit.instanceLocation, unit.schemaLocation, unit.evaluationPath, Enum.map(unit.errors, & &1.kind)}
    end)
    |> Enum.sort()
  end

  describe "normalized errors with data that the 'not' subschema accepts" do
    test "a keyword validated before 'not' fails too" do
      schema = %{
        "properties" => %{"id" => %{"type" => "integer"}},
        "not" => %{"required" => ["password"]}
      }

      assert [
               {"#", "#", "#", [:properties]},
               {"#", "#/not", "#/not", [:not]},
               {"#/id", "#/properties/id", "#/properties/id", [:type]}
             ] == locations(schema, %{"id" => "1", "password" => "p"})
    end

    test "a keyword validated after 'not' fails too" do
      schema = %{"required" => ["id"], "not" => %{"required" => ["password"]}}

      assert [
               {"#", "#", "#", [:required]},
               {"#", "#/not", "#/not", [:not]}
             ] == locations(schema, %{"password" => "p"})
    end

    test "only the property evaluated by the 'not' subschema alone is unevaluated" do
      schema = %{
        "properties" => %{"id" => %{"type" => "integer"}},
        "not" => %{"properties" => %{"password" => %{"type" => "string"}}},
        "unevaluatedProperties" => false
      }

      assert [
               {"#", "#/not", "#/not", [:not]},
               {"#/password", "#/unevaluatedProperties", "#/unevaluatedProperties", [:boolean_schema]}
             ] == locations(schema, %{"id" => 1, "password" => "p"})
    end
  end
end
