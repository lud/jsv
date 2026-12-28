# credo:disable-for-this-file Credo.Check.Readability.Specs
defmodule JSV.DialectTest do
  alias JSV.BuildError
  use ExUnit.Case, async: true

  @draft7 "http://json-schema.org/draft-07/schema#"
  @draft2020 "https://json-schema.org/draft/2020-12/schema"

  @draft7_core_meta "http://example.com/meta/draft7-core"
  @no_core_meta "http://example.com/meta/no-core"
  @unknown_vocabulary_meta "http://example.com/meta/unknown-vocabulary"
  @unresolvable_meta "http://example.com/meta/unresolvable"

  @unknown_vocabulary "http://example.com/vocab/unknown"

  # An integer then a string, in the form of each draft.
  @draft7_tuple %{"items" => [%{"type" => "integer"}, %{"type" => "string"}]}
  @draft2020_tuple %{"prefixItems" => [%{"type" => "integer"}, %{"type" => "string"}]}

  defmodule MetaResolver do
    @draft7_core_meta "http://example.com/meta/draft7-core"
    @no_core_meta "http://example.com/meta/no-core"
    @unknown_vocabulary_meta "http://example.com/meta/unknown-vocabulary"

    def resolve(@draft7_core_meta, _) do
      {:ok,
       meta_schema(@draft7_core_meta, [
         "https://json-schema.org/draft-07/--fallback--vocab/core",
         "https://json-schema.org/draft-07/--fallback--vocab/applicator",
         "https://json-schema.org/draft-07/--fallback--vocab/validation"
       ])}
    end

    def resolve(@no_core_meta, _) do
      {:ok,
       meta_schema(@no_core_meta, [
         "https://json-schema.org/draft-07/--fallback--vocab/applicator",
         "https://json-schema.org/draft-07/--fallback--vocab/validation"
       ])}
    end

    def resolve(@unknown_vocabulary_meta, _) do
      {:ok,
       meta_schema(@unknown_vocabulary_meta, [
         "https://json-schema.org/draft/2020-12/vocab/core",
         "http://example.com/vocab/unknown"
       ])}
    end

    def resolve(url, _) do
      {:error, {:not_found, url}}
    end

    defp meta_schema(id, vocabularies) do
      %{"$id" => id, "$vocabulary" => Map.new(vocabularies, &{&1, true})}
    end
  end

  describe ~s(draft-07 schema, "$id": "#foo" on a subschema applied in place) do
    test "under properties, the property is validated with the keywords of the subschema" do
      root =
        JSV.build!(%{
          "$schema" => @draft7,
          "type" => "object",
          "properties" => %{"a" => %{"$id" => "#foo", "type" => "integer"}}
        })

      assert {:ok, _} = JSV.validate(%{"a" => 1}, root)
      assert {:error, _} = JSV.validate(%{"a" => %{}}, root)
    end

    test "under allOf, in a root with an absolute $id, the validation returns and applies the subschema" do
      # When the subschema is mistaken for the root, the validation loops and
      # allocates memory: the test process is killed at 10M words (80 MB).
      Process.flag(:max_heap_size, %{size: 10_000_000, kill: true, error_logger: false})

      root =
        JSV.build!(%{
          "$schema" => @draft7,
          "$id" => "http://example.com/root",
          "allOf" => [%{"$id" => "#foo", "type" => "integer"}]
        })

      assert {:ok, 1} = JSV.validate(1, root)
      assert {:error, _} = JSV.validate("hello", root)
    end

    test "with a sibling $ref to a JSON pointer, the $ref targets the embedded resource" do
      root =
        JSV.build!(%{
          "$schema" => @draft7,
          "$id" => "http://example.com/root",
          "allOf" => [%{"$ref" => "http://example.com/embedded"}],
          "definitions" => %{
            "target" => %{"type" => "string"},
            "embedded" => %{
              "$id" => "http://example.com/embedded",
              "properties" => %{"a" => %{"$id" => "#foo", "$ref" => "#/definitions/target"}},
              "definitions" => %{"target" => %{"type" => "integer"}}
            }
          }
        })

      assert {:ok, _} = JSV.validate(%{"a" => 1}, root)
      assert {:error, _} = JSV.validate(%{"a" => "hello"}, root)
    end
  end

  describe ~s(draft-07 schema, "$id": "#" on a subschema) do
    test "under properties, the property is validated with the keywords of the subschema" do
      root =
        JSV.build!(%{
          "$schema" => @draft7,
          "type" => "object",
          "properties" => %{"a" => %{"$id" => "#", "type" => "integer"}}
        })

      assert {:ok, _} = JSV.validate(%{"a" => 1}, root)
      assert {:error, _} = JSV.validate(%{"a" => %{}}, root)
    end
  end

  describe ~s(draft-07 schema, "$id": "#root" on the root) do
    test "a $ref with a JSON pointer and a $ref to the name both find their target" do
      root =
        JSV.build!(%{
          "$schema" => @draft7,
          "$id" => "#root",
          "type" => "object",
          "properties" => %{
            "count" => %{"$ref" => "#/definitions/count"},
            "child" => %{"$ref" => "#root"}
          },
          "definitions" => %{"count" => %{"type" => "integer"}}
        })

      assert {:ok, _} = JSV.validate(%{"count" => 1, "child" => %{"count" => 2}}, root)
      assert {:error, _} = JSV.validate(%{"count" => "hello"}, root)
      assert {:error, _} = JSV.validate(%{"child" => %{"count" => "hello"}}, root)
    end
  end

  describe "draft-07 schema, additionalItems holding an embedded resource" do
    test "next to a list of items, both items and additionalItems apply" do
      root =
        JSV.build!(%{
          "$schema" => @draft7,
          "items" => [%{"type" => "integer"}],
          "additionalItems" => %{"$id" => "http://example.com/extra", "type" => "string"}
        })

      assert {:ok, _} = JSV.validate([1, "hello"], root)
      assert {:error, _} = JSV.validate(["hello", "hello"], root)
      assert {:error, _} = JSV.validate([1, 2], root)
    end
  end

  describe "draft-07 schema, $anchor and $dynamicAnchor" do
    test "a $ref to a name that only an $anchor gives fails the build" do
      schema = %{
        "$schema" => @draft7,
        "properties" => %{"a" => %{"$ref" => "#foo"}},
        "definitions" => %{"named" => %{"$anchor" => "foo", "type" => "integer"}}
      }

      assert {:error, %BuildError{reason: {:unresolved, {:anchor, :root, "foo"}}}} = JSV.build(schema)
    end

    test "a $ref to a name given by an $anchor and by an $id applies the subschema with the $id" do
      root =
        JSV.build!(%{
          "$schema" => @draft7,
          "properties" => %{"a" => %{"$ref" => "#foo"}},
          "definitions" => %{
            "with_id" => %{"$id" => "#foo", "type" => "integer"},
            "with_anchor" => %{"$anchor" => "foo", "type" => "string"}
          }
        })

      assert {:ok, _} = JSV.validate(%{"a" => 1}, root)
      assert {:error, _} = JSV.validate(%{"a" => "hello"}, root)
    end

    test "a $ref to a name that only a $dynamicAnchor gives fails the build" do
      schema = %{
        "$schema" => @draft7,
        "properties" => %{"a" => %{"$ref" => "#foo"}},
        "definitions" => %{"named" => %{"$dynamicAnchor" => "foo", "type" => "integer"}}
      }

      assert {:error, %BuildError{reason: {:unresolved, {:anchor, :root, "foo"}}}} = JSV.build(schema)
    end
  end

  describe ~s(2020-12 schema, "$id": "#foo" on a subschema) do
    test "is refused with an error that says to use $anchor" do
      schema = %{
        "$schema" => @draft2020,
        "$defs" => %{"named" => %{"$id" => "#foo", "type" => "integer"}}
      }

      assert {:error, %BuildError{reason: {:invalid_id_fragment, "#foo"}} = error} = JSV.build(schema)

      message = Exception.message(error)
      assert message =~ ~s(invalid $id "#foo")
      assert message =~ "must be a URI with no fragment"
      assert message =~ "$anchor"
      assert message =~ ~s("#name")
      assert message =~ "draft-07"
    end
  end

  describe ~s(2020-12 schema, "$id": "#" on a subschema) do
    test "under properties, the property is validated with the keywords of the subschema" do
      root =
        JSV.build!(%{
          "$schema" => @draft2020,
          "type" => "object",
          "properties" => %{"a" => %{"$id" => "#", "type" => "integer"}}
        })

      assert {:ok, _} = JSV.validate(%{"a" => 1}, root)
      assert {:error, _} = JSV.validate(%{"a" => %{}}, root)
    end

    test "reached by a $ref with a JSON pointer, in a root with an absolute $id, is validated with its keywords" do
      root =
        JSV.build!(%{
          "$schema" => @draft2020,
          "$id" => "http://example.com/root",
          "type" => "object",
          "properties" => %{"a" => %{"$ref" => "#/$defs/target"}},
          "$defs" => %{"target" => %{"$id" => "#", "type" => "integer"}}
        })

      assert {:ok, _} = JSV.validate(%{"a" => 1}, root)
      assert {:error, _} = JSV.validate(%{"a" => %{}}, root)
    end
  end

  describe ~s(2020-12 schema, "$id": "#" next to a $dynamicAnchor) do
    test "a $dynamicRef applies the same $dynamicAnchor of an outer resource" do
      root =
        JSV.build!(%{
          "$schema" => @draft2020,
          "$id" => "http://example.com/integers",
          "$ref" => "http://example.com/list",
          "$defs" => %{
            "item" => %{"$dynamicAnchor" => "item", "type" => "integer"},
            "list" => %{
              "$id" => "http://example.com/list",
              "items" => %{"$dynamicRef" => "#item"},
              "$defs" => %{"any" => %{"$id" => "#", "$dynamicAnchor" => "item"}}
            }
          }
        })

      assert {:ok, [1]} = JSV.validate([1], root)
      assert {:error, _} = JSV.validate(["hello"], root)
    end
  end

  describe ~s(2020-12 schema, "$id": "#" on the root) do
    test "a $ref with a JSON pointer finds its target" do
      root =
        JSV.build!(%{
          "$schema" => @draft2020,
          "$id" => "#",
          "properties" => %{"a" => %{"$ref" => "#/$defs/target"}},
          "$defs" => %{"target" => %{"type" => "integer"}}
        })

      assert {:ok, _} = JSV.validate(%{"a" => 1}, root)
      assert {:error, _} = JSV.validate(%{"a" => "hello"}, root)
    end
  end

  describe "the meta-schema that chooses the rules" do
    test ~s(with the draft-07 core vocabulary, "$id": "#foo" names a subschema that a $ref finds) do
      root =
        JSV.build!(
          %{
            "$schema" => @draft7_core_meta,
            "properties" => %{"a" => %{"$ref" => "#foo"}},
            "definitions" => %{"named" => %{"$id" => "#foo", "type" => "integer"}}
          },
          resolver: MetaResolver
        )

      assert {:ok, _} = JSV.validate(%{"a" => 1}, root)
      assert {:error, _} = JSV.validate(%{"a" => "hello"}, root)
    end

    test ~s(with no core vocabulary, "$id": "#foo" is refused) do
      schema = %{
        "$schema" => @no_core_meta,
        "properties" => %{"a" => %{"$id" => "#foo", "type" => "integer"}}
      }

      assert {:error, %BuildError{reason: {:invalid_id_fragment, "#foo"}}} =
               JSV.build(schema, resolver: MetaResolver)
    end
  end

  describe "draft-07 resource embedded in a 2020-12 schema" do
    test "reached by a $ref to its $id, is validated with the draft-07 rules" do
      root =
        JSV.build!(%{
          "$schema" => @draft2020,
          "$ref" => "http://example.com/legacy",
          "$defs" => %{"legacy" => draft7_resource(@draft7_tuple)}
        })

      assert_integer_string_tuple(root)
    end

    test "applied in place, under properties, is validated with the draft-07 rules" do
      root =
        JSV.build!(%{
          "$schema" => @draft2020,
          "properties" => %{"a" => draft7_resource(@draft7_tuple)}
        })

      assert {:ok, _} = JSV.validate(%{"a" => [1, "hello"]}, root)
      assert {:error, _} = JSV.validate(%{"a" => ["hello", 1]}, root)
    end

    test "one of its subschemas reached by a JSON pointer from the root is validated with the draft-07 rules" do
      root =
        JSV.build!(%{
          "$schema" => @draft2020,
          "$ref" => "#/$defs/legacy/definitions/tuple",
          "$defs" => %{"legacy" => draft7_resource(%{"definitions" => %{"tuple" => @draft7_tuple}})}
        })

      assert_integer_string_tuple(root)
    end

    test ~s(a subschema of it with "$id": "#foo" is found by a $ref to #foo inside the resource) do
      root =
        JSV.build!(%{
          "$schema" => @draft2020,
          "$ref" => "http://example.com/legacy",
          "$defs" => %{
            "legacy" =>
              draft7_resource(%{
                "allOf" => [%{"$ref" => "#foo"}],
                "definitions" => %{"named" => Map.put(@draft7_tuple, "$id", "#foo")}
              })
          }
        })

      assert_integer_string_tuple(root)
    end

    test ~s(a subschema of it with "$id": "#foo" reached by a JSON pointer from the root uses its own keywords) do
      root =
        JSV.build!(%{
          "$schema" => @draft2020,
          "$ref" => "#/$defs/legacy/definitions/named",
          "$defs" => %{
            "legacy" =>
              draft7_resource(%{
                "type" => "object",
                "definitions" => %{"named" => %{"$id" => "#foo", "type" => "integer"}}
              })
          }
        })

      assert {:ok, 1} = JSV.validate(1, root)
      assert {:error, _} = JSV.validate(%{}, root)
    end

    test "another resource embedded in it, without $schema, is validated with the draft-07 rules" do
      root =
        JSV.build!(%{
          "$schema" => @draft2020,
          "$ref" => "http://example.com/inner",
          "$defs" => %{
            "legacy" =>
              draft7_resource(%{
                "definitions" => %{"inner" => Map.put(@draft7_tuple, "$id", "http://example.com/inner")}
              })
          }
        })

      assert_integer_string_tuple(root)
    end

    test "a $ref with a JSON pointer next to its $id targets its own definition, not the root's" do
      root =
        JSV.build!(%{
          "$schema" => @draft2020,
          "$id" => "http://example.com/root",
          "$ref" => "http://example.com/legacy",
          "definitions" => %{"Foo" => %{"type" => "integer"}},
          "$defs" => %{
            "legacy" =>
              draft7_resource(%{
                "$ref" => "#/definitions/Foo",
                "definitions" => %{"Foo" => %{"type" => "string"}}
              })
          }
        })

      assert {:ok, "hello"} = JSV.validate("hello", root)
      assert {:error, _} = JSV.validate(1, root)
    end
  end

  describe "draft-07 resource with its own $schema embedded in a draft-07 schema" do
    test "reached by a JSON pointer, a $ref next to its $id targets its own definition, not the root's" do
      root =
        JSV.build!(%{
          "$schema" => @draft7,
          "$id" => "http://example.com/root",
          "allOf" => [%{"$ref" => "#/definitions/legacy"}],
          "definitions" => %{
            "Foo" => %{"type" => "integer"},
            "legacy" =>
              draft7_resource(%{
                "$ref" => "#/definitions/Foo",
                "definitions" => %{"Foo" => %{"type" => "string"}}
              })
          }
        })

      assert {:ok, "hello"} = JSV.validate("hello", root)
      assert {:error, _} = JSV.validate(1, root)
    end
  end

  describe "2020-12 resource embedded in a draft-07 schema" do
    test "reached by a JSON pointer from the root, its prefixItems applies" do
      root =
        JSV.build!(%{
          "$schema" => @draft7,
          "allOf" => [%{"$ref" => "#/definitions/modern"}],
          "definitions" => %{"modern" => draft2020_resource(@draft2020_tuple)}
        })

      assert_integer_string_tuple(root)
    end

    test "reached by a JSON pointer from the root, its $dynamicAnchor overrides the one of the resource it extends" do
      root =
        JSV.build!(%{
          "$schema" => @draft7,
          "allOf" => [%{"$ref" => "#/definitions/strict_tree"}],
          "definitions" => %{
            "strict_tree" => %{
              "$id" => "http://example.com/strict-tree",
              "$schema" => @draft2020,
              "$dynamicAnchor" => "node",
              "$ref" => "http://example.com/tree",
              "unevaluatedProperties" => false
            },
            "tree" => %{
              "$id" => "http://example.com/tree",
              "$schema" => @draft2020,
              "$dynamicAnchor" => "node",
              "properties" => %{"children" => %{"items" => %{"$dynamicRef" => "#node"}}}
            }
          }
        })

      assert {:ok, _} = JSV.validate(%{"children" => [%{"children" => []}]}, root)
      assert {:error, _} = JSV.validate(%{"children" => [%{"typo" => 1}]}, root)
    end

    test "a $ref inside the resource to an $anchor finds the subschema, whose prefixItems applies" do
      root =
        JSV.build!(%{
          "$schema" => @draft7,
          "allOf" => [%{"$ref" => "http://example.com/modern"}],
          "definitions" => %{
            "modern" =>
              draft2020_resource(%{
                "$ref" => "#foo",
                "$defs" => %{"named" => Map.put(@draft2020_tuple, "$anchor", "foo")}
              })
          }
        })

      assert_integer_string_tuple(root)
    end
  end

  describe "the $schema of a subschema" do
    test "with no $id next to it, and a meta-schema that no resolver finds, is ignored" do
      root =
        JSV.build!(
          %{
            "$schema" => @draft2020,
            "$ref" => "#/$defs/tuple",
            "$defs" => %{"tuple" => Map.put(@draft2020_tuple, "$schema", @unresolvable_meta)}
          },
          resolver: MetaResolver
        )

      assert_integer_string_tuple(root)
    end

    test "on an embedded resource that nothing uses, a meta-schema that no resolver finds fails the build" do
      schema = %{
        "$schema" => @draft2020,
        "$defs" => %{"unused" => %{"$id" => "http://example.com/unused", "$schema" => @unresolvable_meta}}
      }

      assert {:error, %BuildError{reason: {:resolver_error, errors}}} = JSV.build(schema, resolver: MetaResolver)
      assert {MetaResolver, {:not_found, @unresolvable_meta}} in errors
    end

    test "on an embedded resource that a $ref uses, a meta-schema with an unknown vocabulary fails the build" do
      schema = %{
        "$schema" => @draft2020,
        "$ref" => "http://example.com/used",
        "$defs" => %{"used" => %{"$id" => "http://example.com/used", "$schema" => @unknown_vocabulary_meta}}
      }

      assert {:error, %BuildError{reason: {:unknown_vocabulary, @unknown_vocabulary}}} =
               JSV.build(schema, resolver: MetaResolver)
    end
  end

  defp draft7_resource(keywords) do
    Map.merge(%{"$id" => "http://example.com/legacy", "$schema" => @draft7}, keywords)
  end

  defp draft2020_resource(keywords) do
    Map.merge(%{"$id" => "http://example.com/modern", "$schema" => @draft2020}, keywords)
  end

  defp assert_integer_string_tuple(root) do
    assert {:ok, _} = JSV.validate([1, "hello"], root)
    assert {:error, _} = JSV.validate(["hello", 1], root)
  end
end
