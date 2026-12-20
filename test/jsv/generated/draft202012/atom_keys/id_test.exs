# credo:disable-for-this-file Credo.Check.Readability.LargeNumbers
# credo:disable-for-this-file Credo.Check.Readability.StringSigils

defmodule JSV.Generated.Draft202012.AtomKeys.IdTest do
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
          default_meta: "https://json-schema.org/draft/2020-12/schema",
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

  describe "base URI change - change folder" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://localhost:1234/scope_change_defs1.json",
        "$defs": %{
          baz: %JSV.Schema{
            "$id": "baseUriChangeFolder/",
            type: "array",
            items: %JSV.Schema{"$ref": "folderInteger.json"}
          }
        },
        type: "object",
        properties: %{list: %JSV.Schema{"$ref": "baseUriChangeFolder/"}}
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "https://json-schema.org/draft/2020-12/schema",
          external_schemas: %{
            "http://localhost:1234/baseUriChangeFolder/folderInteger.json" => %{
              "type" => "integer"
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "number is valid", x do
      data = %{"list" => [1]}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "string is invalid", x do
      data = %{"list" => ["a"]}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "base URI change - change folder in subschema" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://localhost:1234/scope_change_defs2.json",
        "$defs": %{
          baz: %JSV.Schema{
            "$id": "baseUriChangeFolderInSubschema/",
            "$defs": %{
              bar: %JSV.Schema{
                type: "array",
                items: %JSV.Schema{"$ref": "folderInteger.json"}
              }
            }
          }
        },
        type: "object",
        properties: %{
          list: %JSV.Schema{"$ref": "baseUriChangeFolderInSubschema/#/$defs/bar"}
        }
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "https://json-schema.org/draft/2020-12/schema",
          external_schemas: %{
            "http://localhost:1234/baseUriChangeFolderInSubschema/folderInteger.json" => %{
              "type" => "integer"
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "number is valid", x do
      data = %{"list" => [1]}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "string is invalid", x do
      data = %{"list" => ["a"]}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "refs with relative uris and defs" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://example.com/schema-relative-uri-defs1.json",
        "$ref": "schema-relative-uri-defs2.json",
        properties: %{
          foo: %JSV.Schema{
            "$id": "schema-relative-uri-defs2.json",
            "$defs": %{
              inner: %JSV.Schema{properties: %{bar: %JSV.Schema{type: "string"}}}
            },
            "$ref": "#/$defs/inner"
          }
        }
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "invalid on inner field", x do
      data = %{"bar" => "a", "foo" => %{"bar" => 1}}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "invalid on outer field", x do
      data = %{"bar" => 1, "foo" => %{"bar" => "a"}}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "valid on both fields", x do
      data = %{"bar" => "a", "foo" => %{"bar" => "a"}}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "relative refs with absolute uris and defs" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://example.com/schema-refs-absolute-uris-defs1.json",
        "$ref": "schema-refs-absolute-uris-defs2.json",
        properties: %{
          foo: %JSV.Schema{
            "$id": "http://example.com/schema-refs-absolute-uris-defs2.json",
            "$defs": %{
              inner: %JSV.Schema{properties: %{bar: %JSV.Schema{type: "string"}}}
            },
            "$ref": "#/$defs/inner"
          }
        }
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "invalid on inner field", x do
      data = %{"bar" => "a", "foo" => %{"bar" => 1}}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "invalid on outer field", x do
      data = %{"bar" => 1, "foo" => %{"bar" => "a"}}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "valid on both fields", x do
      data = %{"bar" => "a", "foo" => %{"bar" => "a"}}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$id must be resolved against nearest parent, not just immediate parent" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://example.com/a.json",
        "$defs": %{
          x: %JSV.Schema{
            "$id": "http://example.com/b/c.json",
            not: %JSV.Schema{
              "$defs": %{y: %JSV.Schema{"$id": "d.json", type: "number"}}
            }
          }
        },
        allOf: [%JSV.Schema{"$ref": "http://example.com/b/d.json"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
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

  describe "order of evaluation: $id and $ref" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "https://example.com/ref-and-id1/base.json",
        "$defs": %{
          bigint: %JSV.Schema{
            "$id": "int.json",
            "$comment": "canonical uri: https://example.com/ref-and-id1/int.json",
            maximum: 10
          },
          smallint: %JSV.Schema{
            "$id": "/ref-and-id1-int.json",
            "$comment": "canonical uri: https://example.com/ref-and-id1-int.json",
            maximum: 2
          }
        },
        "$ref": "int.json",
        "$comment": "$id must be evaluated before $ref to get the proper $ref destination"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "data is valid against first definition", x do
      data = 5
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "data is invalid against first definition", x do
      data = 50
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "order of evaluation: $id and $anchor and $ref" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "https://example.com/ref-and-id2/base.json",
        "$defs": %{
          bigint: %JSV.Schema{
            "$anchor": "bigint",
            "$comment":
              "canonical uri: https://example.com/ref-and-id2/base.json#/$defs/bigint; another valid uri for this location: https://example.com/ref-and-id2/base.json#bigint",
            maximum: 10
          },
          smallint: %JSV.Schema{
            "$id": "/ref-and-id2/",
            "$anchor": "bigint",
            "$comment":
              "canonical uri: https://example.com/ref-and-id2/#/$defs/smallint; another valid uri for this location: https://example.com/ref-and-id2/#bigint",
            maximum: 2
          }
        },
        "$ref": "#bigint",
        "$comment": "$id must be evaluated before $ref to get the proper $ref destination"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "data is valid against first definition", x do
      data = 5
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "data is invalid against first definition", x do
      data = 50
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "order of evaluation: $id and $ref on nested schema" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "https://example.com/ref-and-id3/base.json",
        "$defs": %{
          bar: %JSV.Schema{
            "$id": "nested/bar.json",
            type: "number",
            "$comment": "canonical uri: https://example.com/ref-and-id3/nested/bar.json"
          },
          foo: %JSV.Schema{
            "$id": "nested/foo.json",
            "$ref": "./bar.json",
            "$comment": "canonical uri: https://example.com/ref-and-id3/nested/foo.json"
          }
        },
        "$ref": "nested/foo.json",
        "$comment": "$id must be evaluated before $ref to get the proper $ref destination"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "data is valid against nested sibling", x do
      data = 5
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "data is invalid against nested sibling", x do
      data = "a"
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

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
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

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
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

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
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

  describe "simple URN base URI with JSON pointer" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "urn:uuid:deadbeef-1234-00ff-ff00-4321feebdaed",
        "$defs": %{bar: %JSV.Schema{type: "string"}},
        properties: %{foo: %JSV.Schema{"$ref": "#/$defs/bar"}},
        "$comment": "URIs do not have to have HTTP(s) schemes"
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

  describe "URN base URI with NSS" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "urn:example:1/406/47452/2",
        "$defs": %{bar: %JSV.Schema{type: "string"}},
        properties: %{foo: %JSV.Schema{"$ref": "#/$defs/bar"}},
        "$comment": "RFC 8141 §2.2"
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

  describe "URN base URI with r-component" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "urn:example:foo-bar-baz-qux?+CCResolve:cc=uk",
        "$defs": %{bar: %JSV.Schema{type: "string"}},
        properties: %{foo: %JSV.Schema{"$ref": "#/$defs/bar"}},
        "$comment": "RFC 8141 §2.3.1"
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

  describe "URN base URI with q-component" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "urn:example:weather?=op=map&lat=39.56&lon=-104.85&datetime=1969-07-21T02:56:15Z",
        "$defs": %{bar: %JSV.Schema{type: "string"}},
        properties: %{foo: %JSV.Schema{"$ref": "#/$defs/bar"}},
        "$comment": "RFC 8141 §2.3.2"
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

  describe "URN base URI with URN and JSON pointer ref" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "urn:uuid:deadbeef-1234-0000-0000-4321feebdaed",
        "$defs": %{bar: %JSV.Schema{type: "string"}},
        properties: %{
          foo: %JSV.Schema{
            "$ref": "urn:uuid:deadbeef-1234-0000-0000-4321feebdaed#/$defs/bar"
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

  describe "ref with absolute-path-reference" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://example.com/ref/absref.json",
        "$defs": %{
          a: %JSV.Schema{
            "$id": "http://example.com/ref/absref/foobar.json",
            type: "number"
          },
          b: %JSV.Schema{
            "$id": "http://example.com/absref/foobar.json",
            type: "string"
          }
        },
        "$ref": "/absref/foobar.json"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "a string is valid", x do
      data = "foo"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "an integer is invalid", x do
      data = 12
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$id with file URI still resolves pointers - *nix" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "file:///folder/file.json",
        "$defs": %{foo: %JSV.Schema{type: "number"}},
        "$ref": "#/$defs/foo"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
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

  describe "$id with file URI still resolves pointers - windows" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "file:///c:/folder/file.json",
        "$defs": %{foo: %JSV.Schema{type: "number"}},
        "$ref": "#/$defs/foo"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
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

  describe "URN ref with nested pointer ref" do
    setup do
      json_schema = %JSV.Schema{
        "$defs": %{
          foo: %JSV.Schema{
            "$id": "urn:uuid:deadbeef-4321-ffff-ffff-1234feebdaed",
            "$defs": %{bar: %JSV.Schema{type: "string"}},
            "$ref": "#/$defs/bar"
          }
        },
        "$ref": "urn:uuid:deadbeef-4321-ffff-ffff-1234feebdaed"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "a string is valid", x do
      data = "bar"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "a non-string is invalid", x do
      data = 12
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
          default_meta: "https://json-schema.org/draft/2020-12/schema",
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

  describe "remote HTTP ref with different $id" do
    setup do
      json_schema = %JSV.Schema{"$ref": "http://localhost:1234/different-id-ref-string.json"}

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "https://json-schema.org/draft/2020-12/schema",
          external_schemas: %{
            "http://localhost:1234/different-id-ref-string.json" => %{
              "$id" => "http://localhost:1234/real-id-ref-string.json",
              "$defs" => %{"bar" => %{"type" => "string"}},
              "$ref" => "#/$defs/bar"
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "number is invalid", x do
      data = 1
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "string is valid", x do
      data = "foo"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "remote HTTP ref with different URN $id" do
    setup do
      json_schema = %JSV.Schema{"$ref": "http://localhost:1234/urn-ref-string.json"}

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "https://json-schema.org/draft/2020-12/schema",
          external_schemas: %{
            "http://localhost:1234/urn-ref-string.json" => %{
              "$id" => "urn:uuid:feebdaed-ffff-0000-2020-1200deadbeef",
              "$defs" => %{"bar" => %{"type" => "string"}},
              "$ref" => "#/$defs/bar"
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "number is invalid", x do
      data = 1
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "string is valid", x do
      data = "foo"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "remote HTTP ref with nested absolute ref" do
    setup do
      json_schema = %JSV.Schema{"$ref": "http://localhost:1234/nested-absolute-ref-to-string.json"}

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "https://json-schema.org/draft/2020-12/schema",
          external_schemas: %{
            "http://localhost:1234/nested-absolute-ref-to-string.json" => %{
              "$defs" => %{
                "bar" => %{
                  "$id" => "http://localhost:1234/the-nested-id.json",
                  "type" => "string"
                }
              },
              "$ref" => "http://localhost:1234/the-nested-id.json"
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "number is invalid", x do
      data = 1
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "string is valid", x do
      data = "foo"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$ref with a parent directory segment" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://example.com/a/b/c.json",
        "$defs": %{
          target: %JSV.Schema{"$id": "http://example.com/a/d.json", type: "string"}
        },
        "$ref": "../d.json"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "a string is valid", x do
      data = "foo"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "a non-string is invalid", x do
      data = 1
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$ref with two parent directory segments" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://example.com/a/b/c.json",
        "$defs": %{
          target: %JSV.Schema{"$id": "http://example.com/d.json", type: "string"}
        },
        "$ref": "../../d.json"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "a string is valid", x do
      data = "foo"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "a non-string is invalid", x do
      data = 1
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$ref ending in a parent directory segment" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://example.com/a/b/c.json",
        "$defs": %{
          target: %JSV.Schema{"$id": "http://example.com/a/b/", type: "string"}
        },
        "$ref": "x/.."
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "a string is valid", x do
      data = "foo"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "a non-string is invalid", x do
      data = 1
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$ref ending in a current directory segment" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://example.com/a.json",
        "$defs": %{
          target: %JSV.Schema{"$id": "http://example.com/x/", type: "string"}
        },
        "$ref": "x/."
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "a string is valid", x do
      data = "foo"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "a non-string is invalid", x do
      data = 1
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$ref with only a query" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://example.com/a.json?x",
        "$defs": %{
          target: %JSV.Schema{"$id": "http://example.com/a.json?y", type: "string"}
        },
        "$ref": "?y"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "a string is valid", x do
      data = "foo"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "a non-string is invalid", x do
      data = 1
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$ref with a network-path reference" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://example.com/a.json",
        "$defs": %{
          target: %JSV.Schema{
            "$id": "http://other.example.com/b.json",
            type: "string"
          }
        },
        "$ref": "//other.example.com/b.json"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "a string is valid", x do
      data = "foo"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "a non-string is invalid", x do
      data = 1
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$ref against a base URI with an authority and an empty path" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://example.com",
        "$defs": %{
          target: %JSV.Schema{"$id": "http://example.com/foo.json", type: "string"}
        },
        "$ref": "foo.json"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "a string is valid", x do
      data = "foo"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "a non-string is invalid", x do
      data = 1
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end
end
