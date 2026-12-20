# credo:disable-for-this-file Credo.Check.Readability.LargeNumbers
# credo:disable-for-this-file Credo.Check.Readability.StringSigils

defmodule JSV.Generated.Draft7.BinaryKeys.IdLegacyTest do
  alias JSV.Test.JsonSchemaSuite
  use ExUnit.Case, async: true

  @moduledoc """
  Test generated from deps/json_schema_test_suite/validation/tests/id-legacy.json
  """

  describe "base URI change - change folder" do
    setup do
      json_schema = %{
        "$id" => "http://localhost:1234/scope_change_defs1.json",
        "definitions" => %{
          "baz" => %{
            "$id" => "baseUriChangeFolder/",
            "type" => "array",
            "items" => %{"$ref" => "folderInteger.json"}
          }
        },
        "type" => "object",
        "properties" => %{"list" => %{"$ref" => "#/definitions/baz"}}
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "http://json-schema.org/draft-07/schema",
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
      json_schema = %{
        "$id" => "http://localhost:1234/scope_change_defs2.json",
        "definitions" => %{
          "baz" => %{
            "$id" => "baseUriChangeFolderInSubschema/",
            "definitions" => %{
              "bar" => %{
                "type" => "array",
                "items" => %{"$ref" => "folderInteger.json"}
              }
            }
          }
        },
        "type" => "object",
        "properties" => %{"list" => %{"$ref" => "#/definitions/baz/definitions/bar"}}
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "http://json-schema.org/draft-07/schema",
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

  describe "$ref prevents a sibling $id from changing the base uri" do
    setup do
      json_schema = %{
        "$id" => "http://localhost:1234/sibling_id/base/",
        "definitions" => %{
          "base_foo" => %{
            "$id" => "foo.json",
            "type" => "number",
            "$comment" => "this canonical uri is http://localhost:1234/sibling_id/base/foo.json"
          },
          "foo" => %{
            "$id" => "http://localhost:1234/sibling_id/foo.json",
            "type" => "string"
          }
        },
        "allOf" => [
          %{
            "$id" => "http://localhost:1234/sibling_id/",
            "$ref" => "foo.json",
            "$comment" =>
              "$ref resolves to http://localhost:1234/sibling_id/base/foo.json, not http://localhost:1234/sibling_id/foo.json"
          }
        ]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "$ref resolves to /definitions/base_foo, data does not validate", x do
      data = "a"
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "$ref resolves to /definitions/base_foo, data validates", x do
      data = 1
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "refs with relative uris and defs" do
    setup do
      json_schema = %{
        "$id" => "http://example.com/schema-relative-uri-defs1.json",
        "properties" => %{
          "foo" => %{
            "$id" => "schema-relative-uri-defs2.json",
            "definitions" => %{
              "inner" => %{"properties" => %{"bar" => %{"type" => "string"}}}
            },
            "allOf" => [%{"$ref" => "#/definitions/inner"}]
          }
        },
        "allOf" => [%{"$ref" => "schema-relative-uri-defs2.json"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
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
      json_schema = %{
        "$id" => "http://example.com/schema-refs-absolute-uris-defs1.json",
        "properties" => %{
          "foo" => %{
            "$id" => "http://example.com/schema-refs-absolute-uris-defs2.json",
            "definitions" => %{
              "inner" => %{"properties" => %{"bar" => %{"type" => "string"}}}
            },
            "allOf" => [%{"$ref" => "#/definitions/inner"}]
          }
        },
        "allOf" => [%{"$ref" => "schema-refs-absolute-uris-defs2.json"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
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
      json_schema = %{
        "$id" => "http://example.com/a.json",
        "definitions" => %{
          "x" => %{
            "$id" => "http://example.com/b/c.json",
            "not" => %{
              "definitions" => %{"y" => %{"$id" => "d.json", "type" => "number"}}
            }
          }
        },
        "allOf" => [%{"$ref" => "http://example.com/b/d.json"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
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

  describe "simple URN base URI with JSON pointer" do
    setup do
      json_schema = %{
        "$id" => "urn:uuid:deadbeef-1234-00ff-ff00-4321feebdaed",
        "definitions" => %{"bar" => %{"type" => "string"}},
        "properties" => %{"foo" => %{"$ref" => "#/definitions/bar"}},
        "$comment" => "URIs do not have to have HTTP(s) schemes"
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

  describe "URN base URI with NSS" do
    setup do
      json_schema = %{
        "$id" => "urn:example:1/406/47452/2",
        "definitions" => %{"bar" => %{"type" => "string"}},
        "properties" => %{"foo" => %{"$ref" => "#/definitions/bar"}},
        "$comment" => "RFC 8141 §2.2"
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

  describe "URN base URI with r-component" do
    setup do
      json_schema = %{
        "$id" => "urn:example:foo-bar-baz-qux?+CCResolve:cc=uk",
        "definitions" => %{"bar" => %{"type" => "string"}},
        "properties" => %{"foo" => %{"$ref" => "#/definitions/bar"}},
        "$comment" => "RFC 8141 §2.3.1"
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

  describe "URN base URI with q-component" do
    setup do
      json_schema = %{
        "$id" => "urn:example:weather?=op=map&lat=39.56&lon=-104.85&datetime=1969-07-21T02:56:15Z",
        "definitions" => %{"bar" => %{"type" => "string"}},
        "properties" => %{"foo" => %{"$ref" => "#/definitions/bar"}},
        "$comment" => "RFC 8141 §2.3.2"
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

  describe "URN base URI with URN and JSON pointer ref" do
    setup do
      json_schema = %{
        "$id" => "urn:uuid:deadbeef-1234-0000-0000-4321feebdaed",
        "definitions" => %{"bar" => %{"type" => "string"}},
        "properties" => %{
          "foo" => %{
            "$ref" => "urn:uuid:deadbeef-1234-0000-0000-4321feebdaed#/definitions/bar"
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

  describe "ref with absolute-path-reference" do
    setup do
      json_schema = %{
        "$id" => "http://example.com/ref/absref.json",
        "definitions" => %{
          "a" => %{
            "$id" => "http://example.com/ref/absref/foobar.json",
            "type" => "number"
          },
          "b" => %{
            "$id" => "http://example.com/absref/foobar.json",
            "type" => "string"
          }
        },
        "allOf" => [%{"$ref" => "/absref/foobar.json"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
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
      json_schema = %{
        "$id" => "file:///folder/file.json",
        "definitions" => %{"foo" => %{"type" => "number"}},
        "allOf" => [%{"$ref" => "#/definitions/foo"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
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
      json_schema = %{
        "$id" => "file:///c:/folder/file.json",
        "definitions" => %{"foo" => %{"type" => "number"}},
        "allOf" => [%{"$ref" => "#/definitions/foo"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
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
      json_schema = %{
        "definitions" => %{
          "foo" => %{
            "$id" => "urn:uuid:deadbeef-4321-ffff-ffff-1234feebdaed",
            "definitions" => %{"bar" => %{"type" => "string"}},
            "allOf" => [%{"$ref" => "#/definitions/bar"}]
          }
        },
        "allOf" => [%{"$ref" => "urn:uuid:deadbeef-4321-ffff-ffff-1234feebdaed"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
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

  describe "remote HTTP ref with different $id" do
    setup do
      json_schema = %{"$ref" => "http://localhost:1234/different-id-ref-string.json"}

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "http://json-schema.org/draft-07/schema",
          external_schemas: %{
            "http://localhost:1234/different-id-ref-string.json" => %{
              "$id" => "http://localhost:1234/real-id-ref-string.json",
              "definitions" => %{"bar" => %{"type" => "string"}},
              "allOf" => [%{"$ref" => "#/definitions/bar"}]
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
      json_schema = %{"$ref" => "http://localhost:1234/urn-ref-string.json"}

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "http://json-schema.org/draft-07/schema",
          external_schemas: %{
            "http://localhost:1234/urn-ref-string.json" => %{
              "$id" => "urn:uuid:feebdaed-ffff-0000-2020-1200deadbeef",
              "definitions" => %{"bar" => %{"type" => "string"}},
              "allOf" => [%{"$ref" => "#/definitions/bar"}]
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
      json_schema = %{"$ref" => "http://localhost:1234/nested-absolute-ref-to-string.json"}

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "http://json-schema.org/draft-07/schema",
          external_schemas: %{
            "http://localhost:1234/nested-absolute-ref-to-string.json" => %{
              "definitions" => %{
                "bar" => %{
                  "$id" => "http://localhost:1234/the-nested-id.json",
                  "type" => "string"
                }
              },
              "allOf" => [%{"$ref" => "http://localhost:1234/the-nested-id.json"}]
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
      json_schema = %{
        "$id" => "http://example.com/a/b/c.json",
        "definitions" => %{
          "target" => %{"$id" => "http://example.com/a/d.json", "type" => "string"}
        },
        "allOf" => [%{"$ref" => "../d.json"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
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
      json_schema = %{
        "$id" => "http://example.com/a/b/c.json",
        "definitions" => %{
          "target" => %{"$id" => "http://example.com/d.json", "type" => "string"}
        },
        "allOf" => [%{"$ref" => "../../d.json"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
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
      json_schema = %{
        "$id" => "http://example.com/a/b/c.json",
        "definitions" => %{
          "target" => %{"$id" => "http://example.com/a/b/", "type" => "string"}
        },
        "allOf" => [%{"$ref" => "x/.."}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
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
      json_schema = %{
        "$id" => "http://example.com/a.json",
        "definitions" => %{
          "target" => %{"$id" => "http://example.com/x/", "type" => "string"}
        },
        "allOf" => [%{"$ref" => "x/."}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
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
      json_schema = %{
        "$id" => "http://example.com/a.json?x",
        "definitions" => %{
          "target" => %{"$id" => "http://example.com/a.json?y", "type" => "string"}
        },
        "allOf" => [%{"$ref" => "?y"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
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
      json_schema = %{
        "$id" => "http://example.com/a.json",
        "definitions" => %{
          "target" => %{
            "$id" => "http://other.example.com/b.json",
            "type" => "string"
          }
        },
        "allOf" => [%{"$ref" => "//other.example.com/b.json"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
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
      json_schema = %{
        "$id" => "http://example.com",
        "definitions" => %{
          "target" => %{"$id" => "http://example.com/foo.json", "type" => "string"}
        },
        "allOf" => [%{"$ref" => "foo.json"}]
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "http://json-schema.org/draft-07/schema")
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
