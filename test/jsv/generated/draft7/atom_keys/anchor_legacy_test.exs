# credo:disable-for-this-file Credo.Check.Readability.LargeNumbers
# credo:disable-for-this-file Credo.Check.Readability.StringSigils

defmodule JSV.Generated.Draft7.AtomKeys.AnchorLegacyTest do
  alias JSV.Test.JsonSchemaSuite
  use ExUnit.Case, async: true

  @moduledoc """
  Test generated from deps/json_schema_test_suite/validation/tests/anchor-legacy.json
  """

  describe "Location-independent identifier" do
    setup do
      json_schema = %{
        definitions: %{A: %JSV.Schema{"$id": "#foo", type: "integer"}},
        allOf: [%JSV.Schema{"$ref": "#foo"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "match", x do
      data = 1
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "mismatch", x do
      data = "a"
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "Location-independent identifier with base URI change in subschema" do
    setup do
      json_schema = %{
        "$id": "http://localhost:1234/root",
        definitions: %{
          A: %{
            "$id": "nested.json",
            definitions: %{B: %JSV.Schema{"$id": "#foo", type: "integer"}}
          }
        },
        allOf: [%JSV.Schema{"$ref": "http://localhost:1234/nested.json#foo"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "match", x do
      data = 1
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "mismatch", x do
      data = "a"
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "Reference an anchor with a non-relative URI" do
    setup do
      json_schema = %{
        "$id": "https://example.com/schema-with-anchor",
        definitions: %{A: %JSV.Schema{"$id": "#foo", type: "integer"}},
        allOf: [%JSV.Schema{"$ref": "https://example.com/schema-with-anchor#foo"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "match", x do
      data = 1
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "mismatch", x do
      data = "a"
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "URN base URI with URN and anchor ref" do
    setup do
      json_schema = %{
        "$id": "urn:uuid:deadbeef-1234-ff00-00ff-4321feebdaed",
        definitions: %{bar: %JSV.Schema{"$id": "#something", type: "string"}},
        properties: %{
          foo: %JSV.Schema{
            "$ref": "urn:uuid:deadbeef-1234-ff00-00ff-4321feebdaed#something"
          }
        }
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "a string is valid", x do
      data = %{"foo" => "bar"}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "a non-string is invalid", x do
      data = %{"foo" => 12}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "anchor within remote ref" do
    setup do
      json_schema = %JSV.Schema{
        "$ref": "http://localhost:1234/locationIndependentIdentifier.json#foo"
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "http://json-schema.org/draft-07/schema",
          external_schemas: %{
            "http://localhost:1234/locationIndependentIdentifier.json" => %{
              "definitions" => %{
                "A" => %{"$id" => "#foo", "type" => "integer"},
                "refToInteger" => %{"$ref" => "#foo"}
              }
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "remote anchor valid", x do
      data = 1
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "remote anchor invalid", x do
      data = "a"
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "Location-independent identifier in remote ref" do
    setup do
      json_schema = %JSV.Schema{
        "$ref": "http://localhost:1234/locationIndependentIdentifier.json#/definitions/refToInteger"
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "http://json-schema.org/draft-07/schema",
          external_schemas: %{
            "http://localhost:1234/locationIndependentIdentifier.json" => %{
              "definitions" => %{
                "A" => %{"$id" => "#foo", "type" => "integer"},
                "refToInteger" => %{"$ref" => "#foo"}
              }
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "integer is valid", x do
      data = 1
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "string is invalid", x do
      data = "foo"
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$ref to $ref finds detached $anchor" do
    setup do
      json_schema = %JSV.Schema{"$ref": "http://localhost:1234/detached-ref.json#/definitions/foo"}

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "http://json-schema.org/draft-07/schema",
          external_schemas: %{
            "http://localhost:1234/detached-ref.json" => %{
              "definitions" => %{
                "detached" => %{"$id" => "#detached", "type" => "integer"},
                "foo" => %{"$ref" => "#detached"}
              }
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "number is valid", x do
      data = 1
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "non-number is invalid", x do
      data = "a"
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end
end
