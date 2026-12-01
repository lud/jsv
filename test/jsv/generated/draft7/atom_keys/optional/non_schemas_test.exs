# credo:disable-for-this-file Credo.Check.Readability.LargeNumbers
# credo:disable-for-this-file Credo.Check.Readability.StringSigils

defmodule JSV.Generated.Draft7.AtomKeys.Optional.NonSchemasTest do
  alias JSV.Test.JsonSchemaSuite
  use ExUnit.Case, async: true

  @moduledoc """
  Test generated from deps/json_schema_test_suite/validation/tests/optional/non-schemas.json
  """

  describe "$id inside an enum is not a real identifier ($id/definitions)" do
    setup do
      json_schema = %{
        definitions: %{
          id_in_enum: %JSV.Schema{
            enum: [
              %JSV.Schema{
                "$id": "https://localhost:1234/id/my_identifier.json",
                type: "null"
              }
            ]
          },
          real_id_in_schema: %JSV.Schema{
            "$id": "https://localhost:1234/id/my_identifier.json",
            type: "string"
          },
          zzz_id_in_const: %{
            const: %JSV.Schema{
              "$id": "https://localhost:1234/id/my_identifier.json",
              type: "null"
            }
          }
        },
        anyOf: [
          %JSV.Schema{"$ref": "#/definitions/id_in_enum"},
          %JSV.Schema{"$ref": "https://localhost:1234/id/my_identifier.json"}
        ]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "exact match to enum, and type matches", x do
      data = %{"$id" => "https://localhost:1234/id/my_identifier.json", "type" => "null"}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "match $ref to id", x do
      data = "a string to match #/definitions/id_in_enum"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "no match on enum or $ref to id", x do
      data = 1
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "anchor inside an enum is not a real identifier ($id)" do
    setup do
      json_schema = %{
        definitions: %{
          anchor_in_enum: %JSV.Schema{
            enum: [%JSV.Schema{"$id": "#my_anchor", type: "null"}]
          },
          real_identifier_in_schema: %JSV.Schema{"$id": "#my_anchor", type: "string"},
          zzz_anchor_in_const: %{
            const: %JSV.Schema{"$id": "#my_anchor", type: "null"}
          }
        },
        anyOf: [
          %JSV.Schema{"$ref": "#/definitions/anchor_in_enum"},
          %JSV.Schema{"$ref": "#my_anchor"}
        ]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "exact match to enum, and type matches", x do
      data = %{"$id" => "#my_anchor", "type" => "null"}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "implementations that strip $id may match either definition", x do
      data = %{"type" => "null"}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "match $ref to $id", x do
      data = "a string to match #/definitions/anchor_in_enum"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "no match on enum or $ref to $id", x do
      data = 1
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end
end
