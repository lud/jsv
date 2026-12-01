# credo:disable-for-this-file Credo.Check.Readability.LargeNumbers
# credo:disable-for-this-file Credo.Check.Readability.StringSigils

defmodule JSV.Generated.Draft7.AtomKeys.IdTest do
  alias JSV.Test.JsonSchemaSuite
  use ExUnit.Case, async: true

  @moduledoc """
  Test generated from deps/json_schema_test_suite/validation/tests/id.json
  """

  describe "base URI change" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://localhost:1234/",
        items: %JSV.Schema{
          "$id": "baseUriChange/",
          items: %JSV.Schema{"$ref": "folderInteger.json"}
        }
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "http://json-schema.org/draft-07/schema",
          external_schemas: %{
            "http://localhost:1234/baseUriChange/folderInteger.json" => %{
              "type" => "integer"
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "base URI change ref valid", x do
      data = [[1]]
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "base URI change ref invalid", x do
      data = [["a"]]
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "simple URN base URI with $ref via the URN" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "urn:uuid:deadbeef-1234-ffff-ffff-4321feebdaed",
        properties: %{
          foo: %JSV.Schema{"$ref": "urn:uuid:deadbeef-1234-ffff-ffff-4321feebdaed"}
        },
        "$comment": "URIs do not have to have HTTP(s) schemes",
        minimum: 30
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "valid under the URN IDed schema", x do
      data = %{"foo" => 37}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "invalid under the URN IDed schema", x do
      data = %{"foo" => 12}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "simple tag URI base URI with $ref via the tag URI" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "tag:foo.example,2025:bar/baz",
        properties: %{foo: %JSV.Schema{"$ref": "tag:foo.example,2025:bar/baz"}},
        "$comment": "URIs do not have to have HTTP(s) schemes",
        minimum: 30
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "valid under the tag URI IDed schema", x do
      data = %{"foo" => 37}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "invalid under the tag URI IDed schema", x do
      data = %{"foo" => 12}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "simple base URI using an arbitrary URI scheme with $ref to that URI" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "foo:bar/baz",
        properties: %{foo: %JSV.Schema{"$ref": "foo:bar/baz"}},
        "$comment": "URIs do not have to have HTTP(s) schemes",
        minimum: 30
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "valid under the arbitrary scheme IDed schema", x do
      data = %{"foo" => 37}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "invalid under the arbitrary scheme IDed schema", x do
      data = %{"foo" => 12}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "retrieved nested refs resolve relative to their URI not $id" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://localhost:1234/some-id",
        properties: %{name: %JSV.Schema{"$ref": "nested/foo-ref-string.json"}}
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "http://json-schema.org/draft-07/schema",
          external_schemas: %{
            "http://localhost:1234/nested/foo-ref-string.json" => %{
              "type" => "object",
              "properties" => %{"foo" => %{"$ref" => "string.json"}}
            },
            "http://localhost:1234/nested/string.json" => %{"type" => "string"}
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "number is invalid", x do
      data = %{"name" => %{"foo" => 1}}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "string is valid", x do
      data = %{"name" => %{"foo" => "a"}}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end
end
