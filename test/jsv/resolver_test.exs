# credo:disable-for-this-file Credo.Check.Readability.Specs
defmodule JSV.ResolverTest do
  alias JSV.Ref
  alias JSV.Schema
  use ExUnit.Case, async: true

  defmodule ResolverRejectsFragments do
    alias JSV.Codec
    alias JSV.Resolver.Embedded

    def resolve(uri, _) do
      case URI.parse(uri) do
        %{fragment: nil} ->
          do_resolve(uri)

        %{fragment: frag} ->
          flunk("""
          resolver was called with fragment: #{inspect(frag)}

          URI
          #{uri}
          """)
      end
    end

    embedded = Embedded.embedded_normalized_ids()

    defp do_resolve(url) do
      case url do
        "jsv://test/local" ->
          {:ok, local()}

        "jsv://test/meta-format-assertion" ->
          {:ok, meta_format_assertion()}

        known when known in unquote(embedded) ->
          Embedded.resolve(known, [])

        _ ->
          flunk("unresolved: #{inspect(url)}")
      end
    end

    defp local do
      %{"$defs" => %{"string" => %{"type" => "string"}}, "type" => "integer"}
    end

    defp meta_format_assertion do
      Codec.decode!("""
      {
          "$id": "http://localhost:1234/draft2020-12/format-assertion-true.json",
          "$schema": "https://json-schema.org/draft/2020-12/schema",
          "$vocabulary": {
              "https://json-schema.org/draft/2020-12/vocab/core": true,
              "https://json-schema.org/draft/2020-12/vocab/format-assertion": true
          },
          "$dynamicAnchor": "meta",
          "allOf": [
              { "$ref": "https://json-schema.org/draft/2020-12/meta/core" },
              { "$ref": "https://json-schema.org/draft/2020-12/meta/format-assertion" }
          ]
      }
      """)
    end
  end

  defmodule StubResolver do
    def resolve("jsv://test/no-vocabulary", _) do
      {:ok, %{"$id" => "jsv://test/no-vocabulary"}}
    end

    def resolve("jsv://test/aliased", _) do
      {:ok, %{"$id" => "jsv://test/real-id", "$defs" => %{"int" => %{"type" => "integer"}}}}
    end

    def resolve(url, _) do
      {:error, {:not_found, url}}
    end
  end

  describe "meta schema selection" do
    test "default_meta/0 is the meta schema used when :default_meta is not set" do
      schema = %{"type" => "integer"}
      assert JSV.build!(schema) == JSV.build!(schema, default_meta: JSV.default_meta())
    end

    test "resolver_chain/1 adds only the default resolvers that are missing" do
      assert [{SomeResolver, []}, {JSV.Resolver.Internal, []}, {JSV.Resolver.Embedded, []}] =
               JSV.resolver_chain([SomeResolver, JSV.Resolver.Internal])

      assert [{JSV.Resolver.Internal, []}, {JSV.Resolver.Embedded, []}] =
               JSV.resolver_chain([JSV.Resolver.Internal, JSV.Resolver.Embedded])
    end
  end

  describe "fragments are removed when resolver is called" do
    test "in meta schema" do
      # adding a fragment here should not have any effect
      raw_schema = %Schema{"$schema": "https://json-schema.org/draft/2020-12/schema#", type: :integer}
      assert {:ok, _} = JSV.build(raw_schema, resolver: ResolverRejectsFragments)
    end

    test "in refs" do
      raw_schema = %JSV.Schema{
        properties: %{
          a_string: %{"$ref": "jsv://test/local#/$defs/string"},
          an_int: %{"$ref": "jsv://test/local#"}
        }
      }

      assert {:ok, root} = JSV.build(raw_schema, resolver: ResolverRejectsFragments)
      assert {:ok, _} = JSV.validate(%{"a_string" => "hello", "an_int" => 123}, root)
    end

    test "meta schema as ref" do
      # Nothing special but this test was used to fill the embedded resolver by
      # failing on URLs whe should have embedded.
      raw_schema = %Schema{
        oneOf: [
          %{"$ref": "https://json-schema.org/draft/2020-12/schema#"},
          %{"$ref": "http://json-schema.org/draft-07/schema#"}
        ]
      }

      assert {:ok, _} = JSV.build(raw_schema, resolver: ResolverRejectsFragments)
    end

    test "meta schema as ref with format-assertion" do
      raw_schema = %Schema{
        "$schema": "jsv://test/meta-format-assertion",
        oneOf: [
          %{"$ref": "https://json-schema.org/draft/2020-12/schema#"},
          %{"$ref": "http://json-schema.org/draft-07/schema#"},
          %{"$ref": "jsv://test/meta-format-assertion#"}
        ]
      }

      assert {:ok, _} = JSV.build(raw_schema, resolver: ResolverRejectsFragments)
    end
  end

  describe "fragments in $id" do
    test "an empty fragment in $id is stripped, pointer self references still resolve (draft 7)" do
      raw = %{
        "$schema" => "http://json-schema.org/draft-07/schema#",
        "$id" => "https://example.test/empty-fragment#",
        "definitions" => %{"pos" => %{"type" => "integer", "minimum" => 0}},
        "properties" => %{"n" => %{"$ref" => "#/definitions/pos"}}
      }

      assert {:ok, root} = JSV.build(raw)
      assert {:ok, %{"n" => 3}} = JSV.validate(%{"n" => 3}, root)
      assert {:error, _} = JSV.validate(%{"n" => -1}, root)
    end

    test "an empty fragment in $id is stripped, root self references still resolve (draft 7)" do
      raw = %{
        "$schema" => "http://json-schema.org/draft-07/schema#",
        "$id" => "https://example.test/empty-fragment-root#",
        "type" => "object",
        "additionalProperties" => %{"$ref" => "#"}
      }

      assert {:ok, root} = JSV.build(raw)
      assert {:ok, _} = JSV.validate(%{"a" => %{"b" => %{}}}, root)
      assert {:error, _} = JSV.validate(%{"a" => 1}, root)
    end

    test "an empty fragment in $id is stripped (draft 2020-12)" do
      raw = %{
        "$schema" => "https://json-schema.org/draft/2020-12/schema",
        "$id" => "https://example.test/empty-fragment-2020#",
        "$defs" => %{"pos" => %{"type" => "integer", "minimum" => 0}},
        "properties" => %{"n" => %{"$ref" => "#/$defs/pos"}}
      }

      assert {:ok, root} = JSV.build(raw)
      assert {:ok, %{"n" => 3}} = JSV.validate(%{"n" => 3}, root)
      assert {:error, _} = JSV.validate(%{"n" => -1}, root)
    end

    test "a JSON pointer fragment in $id is rejected with an explicit error" do
      raw = %{
        "$schema" => "http://json-schema.org/draft-07/schema#",
        "$id" => "https://example.test/with-fragment#/section",
        "type" => "integer"
      }

      assert {:error, %JSV.BuildError{} = err} = JSV.build(raw)
      assert Exception.message(err) =~ "must be a URI with no fragment or a bare plain-name anchor"
      assert Exception.message(err) =~ "https://example.test/with-fragment#/section"
    end

    test "a plain-name fragment combined with a base URI in $id is rejected" do
      # A bare "#section" is a valid anchor, but "base#section" would make every
      # such id collapse onto the same base namespace, so it is rejected.
      raw = %{
        "$schema" => "http://json-schema.org/draft-07/schema#",
        "$id" => "https://example.test/with-anchor#section",
        "type" => "integer"
      }

      assert {:error, %JSV.BuildError{} = err} = JSV.build(raw)
      assert Exception.message(err) =~ "must be a URI with no fragment or a bare plain-name anchor"
    end

    test "a bare plain-name fragment $id anchor is reachable through a $ref to the base URI + anchor (draft 7)" do
      raw = %{
        "$schema" => "http://json-schema.org/draft-07/schema#",
        "$id" => "https://example.test/root",
        "allOf" => [%{"$ref" => "https://example.test/root#section"}],
        "definitions" => %{"A" => %{"$id" => "#section", "type" => "integer"}}
      }

      assert {:ok, root} = JSV.build(raw)
      assert {:ok, 1} = JSV.validate(1, root)
      assert {:error, _} = JSV.validate("nope", root)
    end

    test "a bare plain-name fragment $id anchor works on draft 2020-12 too" do
      # 2020-12 normally uses $anchor, but no official test forbids the draft-7
      # "#name" form, so we accept it across drafts for a single code path.
      raw = %{
        "$schema" => "https://json-schema.org/draft/2020-12/schema",
        "$id" => "https://example.test/root-2020",
        "allOf" => [%{"$ref" => "https://example.test/root-2020#section"}],
        "$defs" => %{"A" => %{"$id" => "#section", "type" => "integer"}}
      }

      assert {:ok, root} = JSV.build(raw)
      assert {:ok, 1} = JSV.validate(1, root)
      assert {:error, _} = JSV.validate("nope", root)
    end
  end

  describe "$id and $anchor inside examples are treated as literals" do
    test "duplicate $id values inside examples do not cause an error" do
      schema = %{
        "examples" => [
          %{"$id" => "foo", "name" => "Alice"},
          %{"$id" => "foo", "name" => "Bob"}
        ],
        "type" => "object"
      }

      assert {:ok, _} = JSV.build(schema)
    end

    test "duplicate $anchor values inside examples do not cause an error" do
      schema = %{
        "examples" => [
          %{"$anchor" => "my-anchor", "name" => "Alice"},
          %{"$anchor" => "my-anchor", "name" => "Bob"}
        ],
        "type" => "object"
      }

      assert {:ok, _} = JSV.build(schema)
    end

    test "$id in examples does not conflict with the schema's own $id" do
      schema = %{
        "$id" => "https://example.com/my-schema",
        "examples" => [%{"$id" => "https://example.com/my-schema", "name" => "Alice"}],
        "type" => "object"
      }

      assert {:ok, _} = JSV.build(schema)
    end

    test "$anchor in examples does not conflict with the schema's own $anchor" do
      schema = %{
        "$anchor" => "my-anchor",
        "examples" => [
          %{"$anchor" => "my-anchor", "name" => "Alice"},
          %{"$anchor" => "my-anchor", "name" => "Bob"}
        ],
        "type" => "object"
      }

      assert {:ok, _} = JSV.build(schema)
    end

    test "$ref into examples via JSON pointer still resolves correctly" do
      schema = %{
        "examples" => [%{"type" => "string"}],
        "properties" => %{"value" => %{"$ref" => "#/examples/0"}},
        "type" => "object"
      }

      assert {:ok, root} = JSV.build(schema)
      assert {:ok, _} = JSV.validate(%{"value" => "hello"}, root)
      assert {:error, _} = JSV.validate(%{"value" => 123}, root)
    end
  end

  describe "$id and $anchor in $defs/definitions/properties named 'examples'" do
    test "$defs entry named 'examples' with $id is resolvable via build_key" do
      schema = %{
        "$defs" => %{
          "examples" => %{
            "$id" => "https://example.com/from-defs",
            "type" => "string"
          }
        },
        "type" => "object",
        "examples" => [%{"$id" => "https://example.com/from-defs"}]
      }

      assert {:ok, ctx} = JSV.build_init([])
      assert {:ok, :root, _, ctx} = JSV.build_add(ctx, schema)
      assert {:ok, key, ctx} = JSV.build_key(ctx, Ref.parse!("#/$defs/examples", :root))
      assert {:ok, root} = JSV.to_root(ctx, :root)
      assert {:ok, _} = JSV.validate("hello", root, key: key)
      assert {:error, _} = JSV.validate(123, root, key: key)
    end

    test "definitions entry named 'examples' with $id is resolvable via build_key" do
      schema = %{
        "definitions" => %{
          "examples" => %{
            "$id" => "https://example.com/from-definitions",
            "type" => "integer"
          }
        },
        "type" => "object",
        "examples" => [%{"$id" => "https://example.com/from-definitions"}]
      }

      assert {:ok, ctx} = JSV.build_init([])
      assert {:ok, :root, _, ctx} = JSV.build_add(ctx, schema)
      assert {:ok, key, ctx} = JSV.build_key(ctx, Ref.parse!("#/definitions/examples", :root))
      assert {:ok, root} = JSV.to_root(ctx, :root)
      assert {:ok, _} = JSV.validate(42, root, key: key)
      assert {:error, _} = JSV.validate("hello", root, key: key)
    end

    test "properties entry named 'examples' with $id is resolvable via build_key" do
      schema = %{
        "properties" => %{
          "examples" => %{
            "$id" => "https://example.com/from-properties",
            "type" => "array"
          }
        },
        "type" => "object",
        "examples" => [
          %{"examples" => ["foo"]}
        ]
      }

      assert {:ok, ctx} = JSV.build_init([])
      assert {:ok, :root, _, ctx} = JSV.build_add(ctx, schema)
      assert {:ok, key, ctx} = JSV.build_key(ctx, Ref.parse!("#/properties/examples", :root))
      assert {:ok, root} = JSV.to_root(ctx, :root)
      assert {:ok, _} = JSV.validate([], root, key: key)
      assert {:error, _} = JSV.validate("hello", root, key: key)
    end

    test "$defs entry named 'examples' with $anchor is resolvable via build_key" do
      schema = %{
        "$defs" => %{
          "examples" => %{
            "$anchor" => "my-def-anchor",
            "type" => "boolean"
          }
        },
        "examples" => [%{"$anchor" => "my-def-anchor"}]
      }

      assert {:ok, ctx} = JSV.build_init([])
      assert {:ok, :root, _, ctx} = JSV.build_add(ctx, schema)
      assert {:ok, key, ctx} = JSV.build_key(ctx, Ref.parse!("#my-def-anchor", :root))
      assert {:ok, root} = JSV.to_root(ctx, :root)
      assert {:ok, _} = JSV.validate(true, root, key: key)
      assert {:error, _} = JSV.validate("hello", root, key: key)
    end
  end

  describe "$defs and properties with keys literally named '$id' or '$anchor'" do
    test "property schema named '$id' builds and validates correctly" do
      schema = %{
        "$id" => "foo",
        "properties" => %{
          "$id" => %{"type" => "string"},
          "$anchor" => %{"type" => "integer"}
        },
        "type" => "object",
        "examples" => [
          %{"$id" => "foo"}
        ]
      }

      assert {:ok, root} = JSV.build(schema)
      assert {:ok, _} = JSV.validate(%{"$id" => "hello", "$anchor" => 42}, root)
      assert {:error, _} = JSV.validate(%{"$id" => 123}, root)
      assert {:error, _} = JSV.validate(%{"$anchor" => "not-an-int"}, root)
    end

    test "$defs entry named '$id' builds without error" do
      schema = %{
        "$defs" => %{
          "$id" => %{"type" => "string"},
          "$anchor" => %{"type" => "integer"}
        }
      }

      assert {:ok, _} = JSV.build(schema)
    end
  end

  describe "anchor duplicate detection" do
    test ~s(same subschema with both $id => "#foo" and $anchor => "foo" fails with a duplicate) do
      # Both $id => "#foo" (converted to anchor "foo") and $anchor => "foo"
      # register the same {:anchor, :root, "foo"} key, causing a duplicate.
      #
      # This test fixes the behaviour as undesirable schema structure, though
      # technically the duplicates resolve to the same thing and would be parsed
      # the same (an :anchor tuple).

      document = %{
        "$defs" => %{
          "myschema" => %{"$id" => "#foo", "$anchor" => "foo", "type" => "integer"}
        },
        "type" => "object"
      }

      assert {:error, %JSV.BuildError{reason: {:duplicate_resolution, {:anchor, :root, "foo"}}}} =
               JSV.build(document)
    end

    test "two subschemas registering the same anchor name fail with a duplicate" do
      # One uses $id => "#foo" (converted to anchor "foo"), the other $anchor => "foo".
      # Both land on {:anchor, :root, "foo"} with different raw schemas.
      document = %{
        "$defs" => %{
          "with_id" => %{"$id" => "#foo", "type" => "integer"},
          "with_anchor" => %{"$anchor" => "foo", "type" => "string"}
        },
        "type" => "object"
      }

      assert {:error, %JSV.BuildError{reason: {:duplicate_resolution, {:anchor, :root, "foo"}}}} =
               JSV.build(document)
    end
  end

  describe "numeric string keys in JSON pointer paths" do
    test "resolves numeric string key in $defs map" do
      schema = %{"$ref" => "#/$defs/1", "$defs" => %{"1" => %{"type" => "object"}}}
      assert {:ok, root} = JSV.build(schema)
      assert {:ok, _} = JSV.validate(%{}, root)
      assert {:error, _} = JSV.validate(42, root)
    end

    test "resolves zero string key in $defs map" do
      schema = %{"$ref" => "#/$defs/0", "$defs" => %{"0" => %{"type" => "string"}}}
      assert {:ok, root} = JSV.build(schema)
      assert {:ok, _} = JSV.validate("hello", root)
      assert {:error, _} = JSV.validate(42, root)
    end

    test "resolves numeric string key with leading zeros in $defs map" do
      schema = %{"$ref" => "#/$defs/01", "$defs" => %{"01" => %{"type" => "string"}}}
      assert {:ok, root} = JSV.build(schema)
      assert {:ok, _} = JSV.validate("hello", root)
      assert {:error, _} = JSV.validate(42, root)
    end

    test "error when integer-looking key is absent from map" do
      schema = %{"$ref" => "#/$defs/1", "$defs" => %{"2" => %{"type" => "object"}}}
      assert {:error, %JSV.BuildError{reason: {:invalid_docpath, ["$defs", "1"], _, _}}} = JSV.build(schema)
    end

    test "error when list index is out of bounds" do
      # pointer 1 but allOf has only one item
      schema = %{"$ref" => "#/allOf/1", "allOf" => [%{"type" => "string"}]}
      assert {:error, %JSV.BuildError{reason: {:invalid_docpath, ["allOf", "1"], _, _}}} = JSV.build(schema)
    end

    test "error when list is empty" do
      schema = %{"$ref" => "#/allOf/0", "allOf" => []}
      assert {:error, %JSV.BuildError{reason: {:invalid_docpath, ["allOf", "0"], _, _}}} = JSV.build(schema)
    end

    test "error when list segment does not parse as an integer" do
      schema = %{"$ref" => "#/allOf/0foo", "allOf" => [%{"type" => "string"}]}
      assert {:error, %JSV.BuildError{reason: {:invalid_docpath, ["allOf", "0foo"], _, _}}} = JSV.build(schema)
    end

    test "integer index on list is not confused with string key on nested map" do
      # anyOf/0  -> list index 0 -> %{"0" => %{"type" => "string"}}  (the whole map)
      # anyOf/0/0 -> then map key "0" -> %{"type" => "string"}
      schema = %{
        "$ref" => "#/anyOf/0/0",
        "anyOf" => [%{"0" => %{"type" => "string"}}]
      }

      assert {:ok, root} = JSV.build(schema)
      assert {:ok, _} = JSV.validate("hello", root)
      assert {:error, _} = JSV.validate(42, root)
    end
  end

  describe "meta schema errors" do
    test "a meta schema that cannot be fetched fails the build" do
      assert {:error, %JSV.BuildError{reason: {:resolver_error, _}}} =
               JSV.build(%{"$schema" => "jsv://test/unknown"}, resolver: StubResolver)
    end

    test "a meta schema without $vocabulary fails the build" do
      assert {:error, %JSV.BuildError{reason: {:undefined_vocabulary, "jsv://test/no-vocabulary"}}} =
               JSV.build(%{"$schema" => "jsv://test/no-vocabulary"}, resolver: StubResolver)
    end

    test "a $schema that is not a string raises" do
      assert_raise ArgumentError, fn -> JSV.build(%{"$schema" => nil}) end
      assert_raise ArgumentError, fn -> JSV.build(%{"$schema" => 123}) end
    end

    test "fetching the vocabulary of a meta schema that was not resolved returns an error" do
      resolver = JSV.Resolver.chain_of([{JSV.Resolver.Embedded, []}], JSV.default_meta())

      assert {:error, {:unresolved, {:meta, "jsv://test/unknown"}}} =
               JSV.Resolver.fetch_vocabulary(resolver, "jsv://test/unknown")
    end
  end

  describe "embedded meta schemas" do
    test "the format-assertion meta schema validates schemas" do
      root = JSV.build!(%{"$ref" => "https://json-schema.org/draft/2020-12/meta/format-assertion"})

      assert {:ok, _} = JSV.validate(%{"format" => "date"}, root)
      assert {:error, _} = JSV.validate(%{"format" => 1}, root)
    end
  end

  describe "reference resolution" do
    test "a reference to an undefined anchor fails the build" do
      assert {:error, %JSV.BuildError{reason: {:unresolved, {:anchor, :root, "nope"}}}} =
               JSV.build(%{"$ref" => "#nope"})
    end

    test "a pointer resolves in a document fetched from a URL other than its $id" do
      root = JSV.build!(%{"$ref" => "jsv://test/aliased#/$defs/int"}, resolver: StubResolver)

      assert {:ok, _} = JSV.validate(1, root)
      assert {:error, _} = JSV.validate("hello", root)
    end
  end

  describe "integer segments in pointer references" do
    setup do
      ctx = JSV.build_init!()

      {_, _, ctx} =
        JSV.build_add!(ctx, %{"$id" => "jsv://test/list", "$defs" => %{"list" => [%{"type" => "string"}]}})

      %{ctx: ctx}
    end

    test "an integer segment targets a list item", %{ctx: ctx} do
      assert {key, ctx} = JSV.build_key!(ctx, Ref.pointer!(["$defs", "list", 0], "jsv://test/list"))
      root = JSV.to_root!(ctx, key)

      assert {:ok, _} = JSV.validate("hello", root)
      assert {:error, _} = JSV.validate(1, root)
    end

    test "an out of range integer segment fails the build", %{ctx: ctx} do
      assert {:error, %JSV.BuildError{reason: {:invalid_docpath, ["$defs", "list", 5], _, {:pointer_error, 5, _}}}} =
               JSV.build_key(ctx, Ref.pointer!(["$defs", "list", 5], "jsv://test/list"))
    end
  end
end
