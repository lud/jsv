# credo:disable-for-this-file Credo.Check.Readability.LargeNumbers
# credo:disable-for-this-file Credo.Check.Readability.StringSigils

defmodule JSV.Generated.Draft202012.DecimalValues.RefTest do
  alias JSV.Test.JsonSchemaSuite
  use ExUnit.Case, async: true

  @moduledoc """
  Test generated from deps/json_schema_test_suite/validation/tests/ref.json
  """

  describe "Recursive references between schemas" do
    setup do
      json_schema = %{"$ref" => "http://localhost:1234/tree"}

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "https://json-schema.org/draft/2020-12/schema",
          external_schemas: %{
            "http://localhost:1234/node" => %{
              "description" => "node",
              "type" => "object",
              "properties" => %{
                "subtree" => %{"$ref" => "tree"},
                "value" => %{"type" => "number"}
              }
            },
            "http://localhost:1234/tree" => %{
              "description" => "tree of nodes",
              "type" => "object",
              "properties" => %{
                "meta" => %{"type" => "string"},
                "nodes" => %{"type" => "array", "items" => %{"$ref" => "node"}}
              }
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "valid tree", x do
      data = %{
        "meta" => "root",
        "nodes" => [
          %{
            "subtree" => %{
              "meta" => "child",
              "nodes" => [
                %{"value" => Decimal.new("1.1", JsonSchemaSuite.decimal_opts())},
                %{"value" => Decimal.new("1.2", JsonSchemaSuite.decimal_opts())}
              ]
            },
            "value" => 1
          },
          %{
            "subtree" => %{
              "meta" => "child",
              "nodes" => [
                %{"value" => Decimal.new("2.1", JsonSchemaSuite.decimal_opts())},
                %{"value" => Decimal.new("2.2", JsonSchemaSuite.decimal_opts())}
              ]
            },
            "value" => 2
          }
        ]
      }

      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "invalid tree", x do
      data = %{
        "meta" => "root",
        "nodes" => [
          %{
            "subtree" => %{
              "meta" => "child",
              "nodes" => [
                %{"value" => "string is invalid"},
                %{"value" => Decimal.new("1.2", JsonSchemaSuite.decimal_opts())}
              ]
            },
            "value" => 1
          },
          %{
            "subtree" => %{
              "meta" => "child",
              "nodes" => [
                %{"value" => Decimal.new("2.1", JsonSchemaSuite.decimal_opts())},
                %{"value" => Decimal.new("2.2", JsonSchemaSuite.decimal_opts())}
              ]
            },
            "value" => 2
          }
        ]
      }

      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end
end
