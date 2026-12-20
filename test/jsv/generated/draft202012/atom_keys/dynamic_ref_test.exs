# credo:disable-for-this-file Credo.Check.Readability.LargeNumbers
# credo:disable-for-this-file Credo.Check.Readability.StringSigils

defmodule JSV.Generated.Draft202012.AtomKeys.DynamicRefTest do
  alias JSV.Test.JsonSchemaSuite
  use ExUnit.Case, async: true

  @moduledoc """
  Test generated from deps/json_schema_test_suite/validation/tests/dynamicRef.json
  """

  describe "A $dynamicRef to a $dynamicAnchor in the same schema resource behaves like a normal $ref to an $anchor (2020)" do
    setup do
      json_schema = %JSV.Schema{
        "$defs": %{foo: %JSV.Schema{"$dynamicAnchor": "items", type: "string"}},
        type: "array",
        items: %JSV.Schema{"$dynamicRef": "#items"}
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "An array of strings is valid", x do
      data = ["foo", "bar"]
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "An array containing non-strings is invalid", x do
      data = ["foo", 42]
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "A $dynamicRef resolves to the first $dynamicAnchor still in scope that is encountered when the schema is evaluated (2020)" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "https://test.json-schema.org/typical-dynamic-resolution/root",
        "$defs": %{
          foo: %JSV.Schema{"$dynamicAnchor": "items", type: "string"},
          list: %JSV.Schema{
            "$id": "list",
            "$defs": %JSV.Schema{
              items: %JSV.Schema{
                "$dynamicAnchor": "items",
                "$comment": "This is only needed to satisfy the bookending requirement"
              }
            },
            type: "array",
            items: %JSV.Schema{"$dynamicRef": "#items"}
          }
        },
        "$ref": "list"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "An array of strings is valid", x do
      data = ["foo", "bar"]
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "An array containing non-strings is invalid", x do
      data = ["foo", 42]
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "A $dynamicRef with intermediate scopes that don't include a matching $dynamicAnchor does not affect dynamic scope resolution (2020)" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "https://test.json-schema.org/dynamic-resolution-with-intermediate-scopes/root",
        "$defs": %{
          foo: %JSV.Schema{"$dynamicAnchor": "items", type: "string"},
          "intermediate-scope": %JSV.Schema{
            "$id": "intermediate-scope",
            "$ref": "list"
          },
          list: %JSV.Schema{
            "$id": "list",
            "$defs": %JSV.Schema{
              items: %JSV.Schema{
                "$dynamicAnchor": "items",
                "$comment": "This is only needed to satisfy the bookending requirement"
              }
            },
            type: "array",
            items: %JSV.Schema{"$dynamicRef": "#items"}
          }
        },
        "$ref": "intermediate-scope"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "An array of strings is valid", x do
      data = ["foo", "bar"]
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "An array containing non-strings is invalid", x do
      data = ["foo", 42]
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "An $anchor with the same name as a $dynamicAnchor is not used for dynamic scope resolution (2020)" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "https://test.json-schema.org/dynamic-resolution-ignores-anchors/root",
        "$defs": %{
          foo: %JSV.Schema{"$anchor": "items", type: "string"},
          list: %JSV.Schema{
            "$id": "list",
            "$defs": %JSV.Schema{
              items: %JSV.Schema{
                "$dynamicAnchor": "items",
                "$comment": "This is only needed to satisfy the bookending requirement"
              }
            },
            type: "array",
            items: %JSV.Schema{"$dynamicRef": "#items"}
          }
        },
        "$ref": "list"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "Any array is valid", x do
      data = ["foo", 42]
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "after leaving a dynamic scope, it is not used by a $dynamicRef (2020)" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "https://test.json-schema.org/dynamic-ref-leaving-dynamic-scope/main",
        "$defs": %{
          start: %JSV.Schema{
            "$id": "start",
            "$dynamicRef": "inner_scope#thingy",
            "$comment": "this is the landing spot from $ref"
          },
          thingy: %JSV.Schema{
            "$id": "inner_scope",
            "$dynamicAnchor": "thingy",
            type: "string",
            "$comment": "this is the first stop for the $dynamicRef"
          }
        },
        if: %JSV.Schema{
          "$id": "first_scope",
          "$defs": %{
            thingy: %JSV.Schema{
              "$dynamicAnchor": "thingy",
              type: "number",
              "$comment": "this is first_scope#thingy"
            }
          }
        },
        then: %JSV.Schema{
          "$id": "second_scope",
          "$defs": %{
            thingy: %JSV.Schema{
              "$dynamicAnchor": "thingy",
              type: "null",
              "$comment": "this is second_scope#thingy, the final destination of the $dynamicRef"
            }
          },
          "$ref": "start"
        }
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "string matches /$defs/thingy, but the $dynamicRef does not stop here", x do
      data = "a string"
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "first_scope is not in dynamic scope for the $dynamicRef", x do
      data = 42
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "/then/$defs/thingy is the final stop for the $dynamicRef", x do
      data = nil
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "strict-tree schema, guards against misspelled properties (2020)" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://localhost:1234/strict-tree.json",
        "$dynamicAnchor": "node",
        "$ref": "tree.json",
        unevaluatedProperties: false
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "https://json-schema.org/draft/2020-12/schema",
          external_schemas: %{
            "http://localhost:1234/tree.json" => %{
              "$dynamicAnchor" => "node",
              "description" => "tree schema, extensible",
              "type" => "object",
              "properties" => %{
                "children" => %{
                  "type" => "array",
                  "items" => %{"$dynamicRef" => "#node"}
                },
                "data" => true
              }
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "instance with misspelled field", x do
      data = %{"children" => [%{"daat" => 1}]}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "instance with correct field", x do
      data = %{"children" => [%{"data" => 1}]}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "tests for implementation dynamic anchor and reference link (2020)" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://localhost:1234/strict-extendible.json",
        "$defs": %{
          elements: %JSV.Schema{
            "$dynamicAnchor": "elements",
            properties: %{a: true},
            additionalProperties: false,
            required: ["a"]
          }
        },
        "$ref": "extendible-dynamic-ref.json"
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "https://json-schema.org/draft/2020-12/schema",
          external_schemas: %{
            "http://localhost:1234/extendible-dynamic-ref.json" => %{
              "description" => "extendible array",
              "$defs" => %{"elements" => %{"$dynamicAnchor" => "elements"}},
              "type" => "object",
              "properties" => %{
                "elements" => %{
                  "type" => "array",
                  "items" => %{"$dynamicRef" => "#elements"}
                }
              },
              "additionalProperties" => false,
              "required" => ["elements"]
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "incorrect parent schema", x do
      data = %{"a" => true}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "incorrect extended schema", x do
      data = %{"elements" => [%{"b" => 1}]}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "correct extended schema", x do
      data = %{"elements" => [%{"a" => 1}]}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$ref and $dynamicAnchor are independent of order - $defs first (2020)" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://localhost:1234/strict-extendible-allof-defs-first.json",
        allOf: [
          %JSV.Schema{"$ref": "extendible-dynamic-ref.json"},
          %JSV.Schema{
            "$defs": %{
              elements: %JSV.Schema{
                "$dynamicAnchor": "elements",
                properties: %{a: true},
                additionalProperties: false,
                required: ["a"]
              }
            }
          }
        ]
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "https://json-schema.org/draft/2020-12/schema",
          external_schemas: %{
            "http://localhost:1234/extendible-dynamic-ref.json" => %{
              "description" => "extendible array",
              "$defs" => %{"elements" => %{"$dynamicAnchor" => "elements"}},
              "type" => "object",
              "properties" => %{
                "elements" => %{
                  "type" => "array",
                  "items" => %{"$dynamicRef" => "#elements"}
                }
              },
              "additionalProperties" => false,
              "required" => ["elements"]
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "incorrect parent schema", x do
      data = %{"a" => true}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "incorrect extended schema", x do
      data = %{"elements" => [%{"b" => 1}]}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "correct extended schema", x do
      data = %{"elements" => [%{"a" => 1}]}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$ref and $dynamicAnchor are independent of order - $ref first (2020)" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "http://localhost:1234/strict-extendible-allof-ref-first.json",
        allOf: [
          %JSV.Schema{
            "$defs": %{
              elements: %JSV.Schema{
                "$dynamicAnchor": "elements",
                properties: %{a: true},
                additionalProperties: false,
                required: ["a"]
              }
            }
          },
          %JSV.Schema{"$ref": "extendible-dynamic-ref.json"}
        ]
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "https://json-schema.org/draft/2020-12/schema",
          external_schemas: %{
            "http://localhost:1234/extendible-dynamic-ref.json" => %{
              "description" => "extendible array",
              "$defs" => %{"elements" => %{"$dynamicAnchor" => "elements"}},
              "type" => "object",
              "properties" => %{
                "elements" => %{
                  "type" => "array",
                  "items" => %{"$dynamicRef" => "#elements"}
                }
              },
              "additionalProperties" => false,
              "required" => ["elements"]
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "incorrect parent schema", x do
      data = %{"a" => true}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "incorrect extended schema", x do
      data = %{"elements" => [%{"b" => 1}]}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "correct extended schema", x do
      data = %{"elements" => [%{"a" => 1}]}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$ref to $dynamicRef finds detached $dynamicAnchor (2020)" do
    setup do
      json_schema = %JSV.Schema{"$ref": "http://localhost:1234/detached-dynamicref.json#/$defs/foo"}

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "https://json-schema.org/draft/2020-12/schema",
          external_schemas: %{
            "http://localhost:1234/detached-dynamicref.json" => %{
              "$defs" => %{
                "detached" => %{"$dynamicAnchor" => "detached", "type" => "integer"},
                "foo" => %{"$dynamicRef" => "#detached"}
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

  describe "$dynamicRef skips over intermediate resources - direct reference (2020)" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "https://test.json-schema.org/dynamic-ref-skips-intermediate-resource/main",
        "$defs": %{
          bar: %JSV.Schema{
            "$id": "bar",
            "$defs": %{
              content: %JSV.Schema{"$dynamicAnchor": "content", type: "string"},
              item: %JSV.Schema{
                "$id": "item",
                "$defs": %{
                  defaultContent: %JSV.Schema{
                    "$dynamicAnchor": "content",
                    type: "integer"
                  }
                },
                type: "object",
                properties: %{content: %JSV.Schema{"$dynamicRef": "#content"}}
              }
            },
            type: "array",
            items: %JSV.Schema{"$ref": "item"}
          }
        },
        type: "object",
        properties: %{"bar-item": %JSV.Schema{"$ref": "item"}}
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "integer property passes", x do
      data = %{"bar-item" => %{"content" => 42}}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "string property fails", x do
      data = %{"bar-item" => %{"content" => "value"}}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$dynamicRef avoids the root of each schema, but scopes are still registered (2020)" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "https://test.json-schema.org/dynamic-ref-avoids-root-of-each-schema/base",
        "$defs": %{
          first: %JSV.Schema{
            "$id": "first",
            "$defs": %{
              length: %JSV.Schema{
                "$comment": "unused, because there is no $dynamicAnchor here",
                maxLength: 1
              },
              stuff: %JSV.Schema{"$ref": "second#/$defs/stuff"}
            }
          },
          second: %JSV.Schema{
            "$id": "second",
            "$defs": %{
              length: %JSV.Schema{"$dynamicAnchor": "length", maxLength: 2},
              stuff: %JSV.Schema{"$ref": "third#/$defs/stuff"}
            }
          },
          third: %JSV.Schema{
            "$id": "third",
            "$defs": %{
              length: %JSV.Schema{"$dynamicAnchor": "length", maxLength: 3},
              stuff: %JSV.Schema{"$dynamicRef": "#length"}
            }
          }
        },
        "$ref": "first#/$defs/stuff"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "data is sufficient for schema at second#/$defs/length", x do
      data = "hi"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "data is not sufficient for schema at second#/$defs/length", x do
      data = "hey"
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "A $dynamicRef to an $anchor in the same schema resource behaves like a normal $ref to an $anchor" do
    setup do
      json_schema = %JSV.Schema{
        "$defs": %{foo: %JSV.Schema{"$anchor": "items", type: "string"}},
        type: "array",
        items: %JSV.Schema{"$dynamicRef": "#items"}
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "An array of strings is valid", x do
      data = ["foo", "bar"]
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "An array containing non-strings is invalid", x do
      data = ["foo", 42]
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "A $ref to a $dynamicAnchor in the same schema resource behaves like a normal $ref to an $anchor" do
    setup do
      json_schema = %JSV.Schema{
        "$defs": %{foo: %JSV.Schema{"$dynamicAnchor": "items", type: "string"}},
        type: "array",
        items: %JSV.Schema{"$ref": "#items"}
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "An array of strings is valid", x do
      data = ["foo", "bar"]
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "An array containing non-strings is invalid", x do
      data = ["foo", 42]
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "A $ref to a $dynamicAnchor ignores a $dynamicAnchor of the same name in the dynamic scope" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "https://test.json-schema.org/ref-to-dynamic-anchor-is-static/root",
        "$defs": %{
          inner: %JSV.Schema{"$id": "inner", "$dynamicAnchor": "item", type: "string"},
          outer: %JSV.Schema{"$dynamicAnchor": "item", type: "null"}
        },
        "$ref": "inner#item"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "A string is valid", x do
      data = "a string"
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "Null is invalid", x do
      data = nil
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "A $dynamicRef without anchor in fragment behaves identical to $ref" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "https://test.json-schema.org/dynamicRef-without-anchor/root",
        "$defs": %{
          foo: %JSV.Schema{"$dynamicAnchor": "items", type: "string"},
          list: %JSV.Schema{
            "$id": "list",
            "$defs": %JSV.Schema{
              items: %JSV.Schema{
                "$dynamicAnchor": "items",
                type: "number",
                "$comment": "This is only needed to satisfy the bookending requirement"
              }
            },
            type: "array",
            items: %JSV.Schema{"$dynamicRef": "#/$defs/items"}
          }
        },
        "$ref": "list"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "An array of strings is invalid", x do
      data = ["foo", "bar"]
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "An array of numbers is valid", x do
      data = [24, 42]
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "A $dynamicRef without a matching $dynamicAnchor in the same schema resource behaves like a normal $ref to $anchor" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "https://test.json-schema.org/dynamic-resolution-without-bookend/root",
        "$defs": %{
          foo: %JSV.Schema{"$dynamicAnchor": "items", type: "string"},
          list: %JSV.Schema{
            "$id": "list",
            "$defs": %JSV.Schema{
              items: %JSV.Schema{
                "$anchor": "items",
                "$comment":
                  "This is only needed to give the reference somewhere to resolve to when it behaves like $ref"
              }
            },
            type: "array",
            items: %JSV.Schema{"$dynamicRef": "#items"}
          }
        },
        "$ref": "list"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "Any array is valid", x do
      data = ["foo", 42]
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "A $dynamicRef with a non-matching $dynamicAnchor in the same schema resource behaves like a normal $ref to $anchor" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "https://test.json-schema.org/unmatched-dynamic-anchor/root",
        "$defs": %{
          foo: %JSV.Schema{"$dynamicAnchor": "items", type: "string"},
          list: %JSV.Schema{
            "$id": "list",
            "$defs": %JSV.Schema{
              items: %JSV.Schema{
                "$anchor": "items",
                "$dynamicAnchor": "foo",
                "$comment":
                  "This is only needed to give the reference somewhere to resolve to when it behaves like $ref"
              }
            },
            type: "array",
            items: %JSV.Schema{"$dynamicRef": "#items"}
          }
        },
        "$ref": "list"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "Any array is valid", x do
      data = ["foo", 42]
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "A $dynamicRef that initially resolves to a schema with a matching $dynamicAnchor resolves to the first $dynamicAnchor in the dynamic scope" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "https://test.json-schema.org/relative-dynamic-reference/root",
        "$dynamicAnchor": "meta",
        "$defs": %{
          bar: %JSV.Schema{
            "$id": "bar",
            type: "object",
            properties: %{baz: %JSV.Schema{"$dynamicRef": "extended#meta"}}
          },
          extended: %JSV.Schema{
            "$id": "extended",
            "$dynamicAnchor": "meta",
            type: "object",
            properties: %{bar: %JSV.Schema{"$ref": "bar"}}
          }
        },
        "$ref": "extended",
        type: "object",
        properties: %{foo: %{const: "pass"}}
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "The recursive part is valid against the root", x do
      data = %{"bar" => %{"baz" => %{"foo" => "pass"}}, "foo" => "pass"}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "The recursive part is not valid against the root", x do
      data = %{"bar" => %{"baz" => %{"foo" => "fail"}}, "foo" => "pass"}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "A $dynamicRef that initially resolves to a schema without a matching $dynamicAnchor behaves like a normal $ref to $anchor" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "https://test.json-schema.org/relative-dynamic-reference-without-bookend/root",
        "$dynamicAnchor": "meta",
        "$defs": %{
          bar: %JSV.Schema{
            "$id": "bar",
            type: "object",
            properties: %{baz: %JSV.Schema{"$dynamicRef": "extended#meta"}}
          },
          extended: %JSV.Schema{
            "$id": "extended",
            "$anchor": "meta",
            type: "object",
            properties: %{bar: %JSV.Schema{"$ref": "bar"}}
          }
        },
        "$ref": "extended",
        type: "object",
        properties: %{foo: %{const: "pass"}}
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "The recursive part doesn't need to validate against the root", x do
      data = %{"bar" => %{"baz" => %{"foo" => "fail"}}, "foo" => "pass"}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "multiple dynamic paths to the $dynamicRef keyword (2020)" do
    setup do
      json_schema = %JSV.Schema{
        "$id": "https://test.json-schema.org/dynamic-ref-with-multiple-paths/main",
        "$defs": %{
          genericList: %JSV.Schema{
            "$id": "genericList",
            "$defs": %{
              defaultItemType: %JSV.Schema{
                "$dynamicAnchor": "itemType",
                "$comment": "Only needed to satisfy bookending requirement"
              }
            },
            properties: %{
              list: %JSV.Schema{items: %JSV.Schema{"$dynamicRef": "#itemType"}}
            }
          },
          numberList: %JSV.Schema{
            "$id": "numberList",
            "$defs": %{
              itemType: %JSV.Schema{"$dynamicAnchor": "itemType", type: "number"}
            },
            "$ref": "genericList"
          },
          stringList: %JSV.Schema{
            "$id": "stringList",
            "$defs": %{
              itemType: %JSV.Schema{"$dynamicAnchor": "itemType", type: "string"}
            },
            "$ref": "genericList"
          }
        },
        else: %JSV.Schema{"$ref": "stringList"},
        if: %JSV.Schema{
          properties: %{kindOfList: %{const: "numbers"}},
          required: ["kindOfList"]
        },
        then: %JSV.Schema{"$ref": "numberList"}
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "number list with number values", x do
      data = %{"kindOfList" => "numbers", "list" => [1.1]}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "number list with string values", x do
      data = %{"kindOfList" => "numbers", "list" => ["foo"]}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "string list with number values", x do
      data = %{"kindOfList" => "strings", "list" => [1.1]}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "string list with string values", x do
      data = %{"kindOfList" => "strings", "list" => ["foo"]}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$dynamicRef points to a boolean schema" do
    setup do
      json_schema = %JSV.Schema{
        "$defs": %{false: false, true: true},
        properties: %{
          false: %JSV.Schema{"$dynamicRef": "#/$defs/false"},
          true: %JSV.Schema{"$dynamicRef": "#/$defs/true"}
        }
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "follow $dynamicRef to a true schema", x do
      data = %{"true" => 1}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "follow $dynamicRef to a false schema", x do
      data = %{"false" => 1}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$dynamicRef alongside $ref (2020)" do
    setup do
      json_schema = %JSV.Schema{
        "$defs": %{
          atLeastFive: %JSV.Schema{"$dynamicAnchor": "atLeastFive", minimum: 5},
          integer: %JSV.Schema{type: "integer"}
        },
        "$dynamicRef": "#atLeastFive",
        "$ref": "#/$defs/integer"
      }

      schema = JsonSchemaSuite.build_schema(json_schema, default_meta: "https://json-schema.org/draft/2020-12/schema")
      {:ok, json_schema: json_schema, schema: schema}
    end

    test "a value valid against both is valid", x do
      data = 6
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "a value valid only against $ref is invalid", x do
      data = 1
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end
end
