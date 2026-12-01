# credo:disable-for-this-file Credo.Check.Readability.LargeNumbers
# credo:disable-for-this-file Credo.Check.Readability.StringSigils

defmodule JSV.Generated.Draft7.AtomKeys.RefLegacyTest do
  alias JSV.Test.JsonSchemaSuite
  use ExUnit.Case, async: true

  @moduledoc """
  Test generated from deps/json_schema_test_suite/validation/tests/ref-legacy.json
  """

  describe "relative pointer ref to array" do
    setup do
      json_schema = %JSV.Schema{
        items: [%JSV.Schema{type: "integer"}, %JSV.Schema{"$ref": "#/items/0"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "match array", x do
      data = [1, 2]
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "mismatch array", x do
      data = [1, "foo"]
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "escaped pointer ref" do
    setup do
      json_schema = %{
        definitions: %{
          "percent%field": %JSV.Schema{type: "integer"},
          "slash/field": %JSV.Schema{type: "integer"},
          "tilde~field": %JSV.Schema{type: "integer"}
        },
        properties: %{
          percent: %JSV.Schema{"$ref": "#/definitions/percent%25field"},
          slash: %JSV.Schema{"$ref": "#/definitions/slash~1field"},
          tilde: %JSV.Schema{"$ref": "#/definitions/tilde~0field"}
        }
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "slash invalid", x do
      data = %{"slash" => "aoeu"}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "tilde invalid", x do
      data = %{"tilde" => "aoeu"}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "percent invalid", x do
      data = %{"percent" => "aoeu"}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "slash valid", x do
      data = %{"slash" => 123}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "tilde valid", x do
      data = %{"tilde" => 123}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "percent valid", x do
      data = %{"percent" => 123}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "nested refs" do
    setup do
      json_schema = %{
        definitions: %{
          a: %JSV.Schema{type: "integer"},
          b: %JSV.Schema{"$ref": "#/definitions/a"},
          c: %JSV.Schema{"$ref": "#/definitions/b"}
        },
        properties: %{foo: %JSV.Schema{"$ref": "#/definitions/c"}}
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "nested ref valid", x do
      data = %{"foo" => 5}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "nested ref invalid", x do
      data = %{"foo" => "a"}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "ref overrides any sibling keywords" do
    setup do
      json_schema = %{
        definitions: %{reffed: %JSV.Schema{type: "array"}},
        properties: %{foo: %JSV.Schema{"$ref": "#/definitions/reffed", maxItems: 2}}
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "ref valid", x do
      data = %{"foo" => []}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "ref valid, maxItems ignored", x do
      data = %{"foo" => [1, 2, 3]}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "ref invalid", x do
      data = %{"foo" => "string"}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "property named $ref, containing an actual $ref" do
    setup do
      json_schema = %{
        definitions: %{"is-string": %JSV.Schema{type: "string"}},
        properties: %JSV.Schema{
          "$ref": %JSV.Schema{"$ref": "#/definitions/is-string"}
        }
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "property named $ref valid", x do
      data = %{"$ref" => "a"}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "property named $ref invalid", x do
      data = %{"$ref" => 2}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "naive replacement of $ref with its destination is not correct" do
    setup do
      json_schema = %{
        definitions: %{a_string: %JSV.Schema{type: "string"}},
        enum: [%JSV.Schema{"$ref": "#/definitions/a_string"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "do not evaluate the $ref inside the enum, matching any string", x do
      data = "this is a string"
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "do not evaluate the $ref inside the enum, definition exact match", x do
      data = %{"type" => "string"}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "match the enum exactly", x do
      data = %{"$ref" => "#/definitions/a_string"}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$ref to boolean schema true" do
    setup do
      json_schema = %{
        definitions: %{bool: true},
        allOf: [%JSV.Schema{"$ref": "#/definitions/bool"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "any value is valid", x do
      data = "foo"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$ref to boolean schema false" do
    setup do
      json_schema = %{
        definitions: %{bool: false},
        allOf: [%JSV.Schema{"$ref": "#/definitions/bool"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "any value is invalid", x do
      data = "foo"
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "refs with quote" do
    setup do
      json_schema = %{
        definitions: %{"foo\"bar": %JSV.Schema{type: "number"}},
        properties: %{"foo\"bar": %JSV.Schema{"$ref": "#/definitions/foo%22bar"}}
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "object with numbers is valid", x do
      data = %{"foo\"bar" => 1}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "object with strings is invalid", x do
      data = %{"foo\"bar" => "1"}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "empty tokens in $ref json-pointer" do
    setup do
      json_schema = %{
        definitions: %{"": %{definitions: %{"": %JSV.Schema{type: "number"}}}},
        properties: %{foo: %JSV.Schema{"$ref": "#/definitions//definitions/"}}
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "number is valid", x do
      data = %{"foo" => 1}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "non-number is invalid", x do
      data = %{"foo" => "a"}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "fragment within remote ref" do
    setup do
      json_schema = %JSV.Schema{
        "$ref": "http://localhost:1234/subSchemas.json#/definitions/integer"
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "http://json-schema.org/draft-07/schema",
          external_schemas: %{
            "http://localhost:1234/subSchemas.json" => %{
              "definitions" => %{"integer" => %{"type" => "integer"}}
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "remote fragment valid", x do
      data = 1
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "remote fragment invalid", x do
      data = "a"
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "ref within remote ref" do
    setup do
      json_schema = %JSV.Schema{
        "$ref": "http://localhost:1234/subSchemas.json#/definitions/refToInteger"
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "http://json-schema.org/draft-07/schema",
          external_schemas: %{
            "http://localhost:1234/subSchemas.json" => %{
              "definitions" => %{
                "integer" => %{"type" => "integer"},
                "refToInteger" => %{"$ref" => "#/definitions/integer"}
              }
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "ref within ref valid", x do
      data = 1
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "ref within ref invalid", x do
      data = "a"
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "root ref in remote ref" do
    setup do
      json_schema = %JSV.Schema{
        type: "object",
        properties: %{
          name: %JSV.Schema{
            "$ref": "http://localhost:1234/name.json#/definitions/orNull"
          }
        }
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "http://json-schema.org/draft-07/schema",
          external_schemas: %{
            "http://localhost:1234/name.json" => %{
              "definitions" => %{
                "orNull" => %{"anyOf" => [%{"type" => "null"}, %{"$ref" => "#"}]}
              },
              "type" => "string"
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "string is valid", x do
      data = %{"name" => "foo"}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "null is valid", x do
      data = %{"name" => nil}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "object is invalid", x do
      data = %{"name" => %{"name" => nil}}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "remote ref with ref to definitions" do
    setup do
      json_schema = %JSV.Schema{
        allOf: [%JSV.Schema{"$ref": "http://localhost:1234/ref-and-definitions.json"}]
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "http://json-schema.org/draft-07/schema",
          external_schemas: %{
            "http://localhost:1234/ref-and-definitions.json" => %{
              "definitions" => %{
                "inner" => %{"properties" => %{"bar" => %{"type" => "string"}}}
              },
              "allOf" => [%{"$ref" => "#/definitions/inner"}]
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "invalid", x do
      data = %{"bar" => 1}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "valid", x do
      data = %{"bar" => "a"}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end
end
