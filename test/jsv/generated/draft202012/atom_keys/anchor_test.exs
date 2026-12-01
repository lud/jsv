# credo:disable-for-this-file Credo.Check.Readability.LargeNumbers
# credo:disable-for-this-file Credo.Check.Readability.StringSigils

defmodule JSV.Generated.Draft202012.AtomKeys.AnchorTest do
  alias JSV.Test.JsonSchemaSuite
  use ExUnit.Case, async: true

  @moduledoc """
  Test generated from deps/json_schema_test_suite/validation/tests/anchor.json
  """

  describe "Location-independent identifier" do
    setup do
      json_schema = %JSV.Schema{
        "$defs": %{A: %JSV.Schema{"$anchor": "foo", type: "integer"}},
        "$ref": "#foo"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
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

  describe "Location-independent identifier with absolute URI" do
    setup do
      json_schema = %JSV.Schema{
        "$defs": %{
          A: %JSV.Schema{
            "$id": "http://localhost:1234/bar",
            "$anchor": "foo",
            type: "integer"
          }
        },
        "$ref": "http://localhost:1234/bar#foo"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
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
      json_schema = %JSV.Schema{
        "$id": "http://localhost:1234/root",
        "$defs": %{
          A: %JSV.Schema{
            "$id": "nested.json",
            "$defs": %{B: %JSV.Schema{"$anchor": "foo", type: "integer"}}
          }
        },
        "$ref": "http://localhost:1234/nested.json#foo"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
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

  describe "same $anchor with different base uri" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://localhost:1234/foobar",
        "$defs": %{
          A: %JSV.Schema{
            "$id": "child1",
            allOf: [
              %JSV.Schema{"$id": "child2", "$anchor": "my_anchor", type: "number"},
              %JSV.Schema{"$anchor": "my_anchor", type: "string"}
            ]
          }
        },
        "$ref": "child1#my_anchor"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "$ref resolves to /$defs/A/allOf/1", x do
      data = "a"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "$ref does not resolve to /$defs/A/allOf/0", x do
      data = 1
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "Reference an anchor with a non-relative URI" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "https://example.com/schema-with-anchor",
        "$defs": %{A: %JSV.Schema{"$anchor": "foo", type: "integer"}},
        allOf: [%JSV.Schema{"$ref": "https://example.com/schema-with-anchor#foo"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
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
      json_schema = %JSV.Schema{
        "$id": "urn:uuid:deadbeef-1234-ff00-00ff-4321feebdaed",
        "$defs": %{bar: %JSV.Schema{"$anchor": "something", type: "string"}},
        properties: %{
          foo: %JSV.Schema{
            "$ref": "urn:uuid:deadbeef-1234-ff00-00ff-4321feebdaed#something"
          }
        }
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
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
          default_meta: "https://json-schema.org/draft/2020-12/schema",
          external_schemas: %{
            "http://localhost:1234/locationIndependentIdentifier.json" => %{
              "$defs" => %{
                "A" => %{"$anchor" => "foo", "type" => "integer"},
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
        "$ref": "http://localhost:1234/locationIndependentIdentifier.json#/$defs/refToInteger"
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "https://json-schema.org/draft/2020-12/schema",
          external_schemas: %{
            "http://localhost:1234/locationIndependentIdentifier.json" => %{
              "$defs" => %{
                "A" => %{"$anchor" => "foo", "type" => "integer"},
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
      json_schema = %JSV.Schema{"$ref": "http://localhost:1234/detached-ref.json#/$defs/foo"}

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "https://json-schema.org/draft/2020-12/schema",
          external_schemas: %{
            "http://localhost:1234/detached-ref.json" => %{
              "$defs" => %{
                "detached" => %{"$anchor" => "detached", "type" => "integer"},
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
