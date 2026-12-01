# credo:disable-for-this-file Credo.Check.Readability.LargeNumbers
# credo:disable-for-this-file Credo.Check.Readability.StringSigils

defmodule JSV.Generated.Draft202012.AtomKeys.Optional.NonSchemasTest do
  alias JSV.Test.JsonSchemaSuite
  use ExUnit.Case, async: true

  @moduledoc """
  Test generated from deps/json_schema_test_suite/validation/tests/optional/non-schemas.json
  """

  describe "$id inside an enum is not a real identifier ($id/$defs)" do
    setup do
      json_schema = %JSV.Schema{
        "$defs": %{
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
          %JSV.Schema{"$ref": "#/$defs/id_in_enum"},
          %JSV.Schema{"$ref": "https://localhost:1234/id/my_identifier.json"}
        ]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "exact match to enum, and type matches", x do
      data = %{"$id" => "https://localhost:1234/id/my_identifier.json", "type" => "null"}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "match $ref to $id", x do
      data = "a string to match #/$defs/id_in_enum"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "no match on enum or $ref to $id", x do
      data = 1
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "anchor inside an enum is not a real identifier ($anchor)" do
    setup do
      json_schema = %JSV.Schema{
        "$defs": %{
          anchor_in_enum: %JSV.Schema{
            enum: [%JSV.Schema{"$anchor": "my_anchor", type: "null"}]
          },
          real_identifier_in_schema: %JSV.Schema{
            "$anchor": "my_anchor",
            type: "string"
          },
          zzz_anchor_in_const: %{
            const: %JSV.Schema{"$anchor": "my_anchor", type: "null"}
          }
        },
        anyOf: [
          %JSV.Schema{"$ref": "#/$defs/anchor_in_enum"},
          %JSV.Schema{"$ref": "#my_anchor"}
        ]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "exact match to enum, and type matches", x do
      data = %{"$anchor" => "my_anchor", "type" => "null"}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "implementations that strip $anchor may match either definition", x do
      data = %{"type" => "null"}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "match $ref to $anchor", x do
      data = "a string to match #/$defs/anchor_in_enum"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "no match on enum or $ref to $anchor", x do
      data = 1
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "reference of a root arbitrary keyword" do
    setup do
      json_schema = %{
        properties: %{bar: %JSV.Schema{"$ref": "#/unknown-keyword"}},
        "unknown-keyword": %JSV.Schema{type: "integer"}
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "match", x do
      data = %{"bar" => 3}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "mismatch", x do
      data = %{"bar" => true}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "reference of a root arbitrary keyword with encoded ref" do
    setup do
      json_schema = %{
        properties: %{bar: %JSV.Schema{"$ref": "#/unknown~1keyword"}},
        "unknown/keyword": %JSV.Schema{type: "integer"}
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "match", x do
      data = %{"bar" => 3}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "mismatch", x do
      data = %{"bar" => true}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "reference of an arbitrary keyword of a sub-schema" do
    setup do
      json_schema = %JSV.Schema{
        properties: %{
          bar: %JSV.Schema{"$ref": "#/properties/foo/unknown-keyword"},
          foo: %{"unknown-keyword": %JSV.Schema{type: "integer"}}
        }
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "match", x do
      data = %{"bar" => 3}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "mismatch", x do
      data = %{"bar" => true}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "reference internals of known non-applicator" do
    setup do
      json_schema = %JSV.Schema{"$ref": "#/examples/0", examples: [%JSV.Schema{type: "string"}]}
      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "match", x do
      data = "a string"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "mismatch", x do
      data = 42
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "reference of an arbitrary keyword of a sub-schema with encoded ref" do
    setup do
      json_schema = %JSV.Schema{
        properties: %{
          bar: %JSV.Schema{"$ref": "#/properties/foo/unknown~1keyword"},
          foo: %{"unknown/keyword": %JSV.Schema{type: "integer"}}
        }
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "match", x do
      data = %{"bar" => 3}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "mismatch", x do
      data = %{"bar" => true}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end
end
