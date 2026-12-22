defmodule JSV.ErrorFormatTest do
  alias JSV
  alias JSV.Codec
  alias JSV.ErrorFormatter
  alias JSV.Schema
  use ExUnit.Case, async: true

  defp build_schema!(json_schema, opts \\ []) do
    {:ok, schema} = JSV.build(json_schema, [resolver: JSV.Test.TestResolver] ++ opts)
    schema
  end

  defp valid_message(exception) do
    case Exception.message(exception) do
      "got " <> _ = bad_msg ->
        ["got " <> _, rest] = String.split(bad_msg, "with message ")

        flunk("""
        Exception could not produce a message:

        #{rest}
        """)

      v ->
        v
    end
  end

  defmacrop assert_match_error(err, pattern) do
    as_string = Macro.to_string(pattern)

    quote do
      try do
        matcher = &match?(unquote(pattern), &1)
        err = unquote(err)

        deep_match_error(err, matcher)

        raise """
        could not find matching error

        PATTERN
        #{unquote(as_string)}

        ERRORS
        #{inspect(err, pretty: true)}
        """
      catch
        :throw, {:found_error, e} -> e
      end
    end
  end

  defp deep_match_error(map, matcher) when is_map(map) do
    if matcher.(map) do
      throw({:found_error, map})
    else
      Enum.each(map, fn {_, v} -> deep_match_error(v, matcher) end)
    end
  end

  defp deep_match_error(list, matcher) when is_list(list) do
    Enum.each(list, &deep_match_error(&1, matcher))
  end

  defp deep_match_error({_, v}, matcher) do
    deep_match_error(v, matcher)
  end

  defp deep_match_error(_, _matcher) do
    :nope
  end

  # defp prune_error(term) do
  #   case term do
  #     %JSV.Validator.ValidationContext{} -> "__CONTEXT__"
  #     %s{} = struct -> Map.put(prune_error(Map.from_struct(struct)), :__struct__, s)
  #     map when is_map(map) -> Map.new(map, fn {k, v} -> {prune_error(k), prune_error(v)} end)
  #     list when is_list(list) -> Enum.map(list, &prune_error/1)
  #     tuple when is_tuple(tuple) -> tuple |> Tuple.to_list() |> prune_error() |> List.to_tuple()
  #     atom when is_atom(atom) -> atom
  #     binary when is_binary(binary) -> binary
  #     number when is_number(number) -> number
  #   end
  # end

  @error_output_schema JSV.error_schema()

  defp assert_output_schema(formatted_error) do
    {:ok, output_schema} = JSV.build(@error_output_schema, resolver: JSV.Test.TestResolver)
    raw = Schema.normalize(formatted_error)

    case JSV.validate(raw, output_schema) do
      {:ok, _} ->
        true

      {:error, ve} ->
        flunk("""
        Error output did not validate output schema:

        # DATA
        #{inspect(raw, pretty: true)}

        # ERRORS
        #{inspect(JSV.normalize_error(ve), pretty: true)}
        """)
    end
  end

  test "sample example from json-schema.org blog" do
    schema =
      build_schema!(
        Codec.decode!(~S"""
        {
          "$id": "https://example.com/polygon",
          "$schema": "https://json-schema.org/draft/2020-12/schema",
          "$defs": {
            "point": {
              "$id": "pointSchema",
              "type": "object",
              "properties": {
                "x": { "type": "number" },
                "y": { "type": "number" }
              },
              "additionalProperties": false,
              "required": [ "x", "y" ]
            }
          },
          "type": "array",
          "items": { "$ref": "#/$defs/point" },
          "prefixItems": [
          {"type": "number"}
          ],
          "minItems": 3
        }
        """)
      )

    invalid_data = [
      %{
        "x" => 2.5,
        "y" => 1.3
      },
      %{
        "x" => 1,
        "z" => 6.7
      }
    ]

    assert {:error, validation_error} = JSV.validate(invalid_data, schema)
    formatted_error = JSV.normalize_error(validation_error, keys: :atoms)
    assert_output_schema(formatted_error)
    assert valid_message(validation_error) =~ "at:"
  end

  test "error formatting for none of anyOf" do
    schema =
      build_schema!(
        Codec.decode!(~S"""
        {
          "$id": "https://example.com/anyOfExample",
          "$schema": "https://json-schema.org/draft/2020-12/schema",
          "$defs": {
            "some-def": {
              "maxProperties": 0
            }
          },
          "properties": {
            "a": {
              "properties": {
                "b": {
                  "$ref": "#/$defs/some-def",
                  "required": ["foo"],
                  "properties": {
                    "foo": {
                      "anyOf": [
                        {"type": "number"},
                        {
                          "properties": {"bar": {"type": "number"}},
                          "required": ["bar"]
                        }
                      ]
                    }
                  }
                }
              }
            }
          }
        }
        """)
      )

    invalid_data = %{"a" => %{"b" => %{"foo" => %{"bar" => "baz"}}}}

    assert {:error, validation_error} = JSV.validate(invalid_data, schema)
    formatted_error = JSV.normalize_error(validation_error, keys: :atoms)

    assert_output_schema(formatted_error)
    assert valid_message(validation_error) =~ "at:"

    assert_match_error(formatted_error, %{
      schemaLocation: "https://example.com/anyOfExample#/properties/a/properties/b/properties/foo/anyOf/0"
    })

    assert_match_error(formatted_error, %{
      schemaLocation:
        "https://example.com/anyOfExample#/properties/a/properties/b/properties/foo/anyOf/1/properties/bar"
    })
  end

  test "error formatting for not all of allOf" do
    schema =
      build_schema!(
        Codec.decode!(~S"""
        {
          "$id": "https://example.com/allOfExample",
          "$schema": "https://json-schema.org/draft/2020-12/schema",
          "properties": {
            "foo": {
              "allOf": [
                {
                  "properties": {"bar": {"type": "number"}},
                  "required": ["bar"]
                },
                {
                  "properties": {"baz": {"type": "number"}},
                  "required": ["baz"]
                },
                {
                  "properties": {"qux": {"type": "number"}},
                  "required": ["qux"]
                }
              ]
            }
          },
          "required": ["foo"]
        }
        """)
      )

    invalid_data = %{"foo" => %{"bar" => 1, "baz" => "a string"}}

    assert {:error, validation_error} = JSV.validate(invalid_data, schema)
    formatted_error = JSV.normalize_error(validation_error, keys: :atoms)

    assert_output_schema(formatted_error)
    assert valid_message(validation_error) =~ "at:"

    assert_match_error(formatted_error, %{
      schemaLocation: "https://example.com/allOfExample#/properties/foo/allOf/1/properties/baz"
    })

    assert_match_error(formatted_error, %{
      schemaLocation: "https://example.com/allOfExample#/properties/foo/allOf/2",
      errors: [
        %{message: "property 'qux' is required", kind: :required}
      ]
    })
  end

  test "error formatting for more than one of oneOf" do
    schema =
      build_schema!(
        Codec.decode!(~S"""
        {
          "$id": "https://example.com/oneOfExample",
          "$schema": "https://json-schema.org/draft/2020-12/schema",
          "properties": {
            "foo": {
              "oneOf": [
                {
                  "properties": {"bar": {"type": "number"}},
                  "required": ["bar"]
                },
                {
                  "properties": {"baz": {"type": "number"}},
                  "required": ["baz"]
                },
                {
                  "properties": {"qux": {"type": "number"}},
                  "required": ["qux"]
                }
              ]
            }
          },
          "required": ["foo"]
        }
        """)
      )

    # validates only schemas of index 0 and 2, not 1
    invalid_data = %{"foo" => %{"bar" => 1, "qux" => 1}}

    assert {:error, validation_error} = JSV.validate(invalid_data, schema)
    formatted_error = JSV.normalize_error(validation_error, keys: :atoms)
    assert_output_schema(formatted_error)
    assert valid_message(validation_error) =~ "at:"

    assert_match_error(formatted_error, %{
      valid: true,
      schemaLocation: "https://example.com/oneOfExample#/properties/foo/oneOf/0"
    })

    assert_match_error(formatted_error, %{
      valid: true,
      schemaLocation: "https://example.com/oneOfExample#/properties/foo/oneOf/2"
    })
  end

  test "error formatting for none of oneOf" do
    schema =
      build_schema!(
        Codec.decode!(~S"""
        {
          "$id": "https://example.com/oneOfExample",
          "$schema": "https://json-schema.org/draft/2020-12/schema",
          "properties": {
            "foo": {
              "oneOf": [
                {
                  "properties": {"bar": {"type": "number"}},
                  "required": ["bar"]
                },
                {
                  "properties": {"baz": {"type": "number"}},
                  "required": ["baz"]
                },
                {
                  "properties": {"qux": {"type": "number"}},
                  "required": ["qux"]
                }
              ]
            }
          },
          "required": ["foo"]
        }
        """)
      )

    # validates only schemas of index 0 and 2, not 1
    invalid_data = %{"foo" => %{"other" => "nope"}}

    assert {:error, validation_error} = JSV.validate(invalid_data, schema)
    formatted_error = JSV.normalize_error(validation_error, keys: :atoms)
    assert_output_schema(formatted_error)
    assert valid_message(validation_error) =~ "at:"

    assert_match_error(formatted_error, %{
      schemaLocation: "https://example.com/oneOfExample#/properties/foo/oneOf/0"
    })

    assert_match_error(formatted_error, %{
      schemaLocation: "https://example.com/oneOfExample#/properties/foo/oneOf/1"
    })

    assert_match_error(formatted_error, %{
      schemaLocation: "https://example.com/oneOfExample#/properties/foo/oneOf/2"
    })
  end

  test "error formatting for if / else" do
    schema =
      build_schema!(
        Codec.decode!(~S"""
        {
          "$schema": "https://json-schema.org/draft/2020-12/schema",
          "type": "object",
          "properties": {
            "age": {
              "type": "integer",
              "minimum": 0
            }
          },
          "required": ["age"],

          "if": {
            "properties": {
              "age": { "minimum": 18 }
            },
            "required": ["age"]
          },
          "then": {
            "required": ["driverLicense"],
            "properties": {
              "driverLicense": {
                "type": "string"
              }
            }
          },
          "else": {
            "properties": {
              "guardianName": {
                "type": "string"
              }
            },
            "required": ["guardianName"]
          }
        }
        """)
      )

    # validates the 'if' but not the 'then'

    invalid_data = %{"age" => 25}
    assert {:error, validation_error} = JSV.validate(invalid_data, schema)
    formatted_error = JSV.normalize_error(validation_error, keys: :atoms)
    assert_output_schema(formatted_error)
    assert valid_message(validation_error) =~ "at:"

    assert_match_error(formatted_error, %{
      schemaLocation: "#/then",
      errors: [
        %{
          message: "property 'driverLicense' is required",
          kind: :required
        }
      ]
    })

    # does not validate 'if' nor 'else'

    invalid_data = %{"age" => 12, "guardianName" => 123}
    assert {:error, validation_error} = JSV.validate(invalid_data, schema)
    formatted_error = JSV.normalize_error(validation_error, keys: :atoms)
    assert_output_schema(formatted_error)
    assert valid_message(validation_error) =~ "at:"
    assert_match_error(formatted_error, %{schemaLocation: "#/if/properties/age"})
    assert_match_error(formatted_error, %{schemaLocation: "#/else/properties/guardianName"})
  end

  describe "error formatting for boolean schemas" do
    # When a subschema is `false` we want a custom message naming the rejected
    # property or item. The keyword gives its formatter to the boolean schema
    # when building, so the boolean schema error carries that message and is
    # the cause. The keyword error on the parent only points at it.

    defp assert_boolean_schema_pair(err, opts) do
      assert %JSV.ValidationError{errors: [parent, child]} = err
      assert %JSV.Validator.Error{kind: :boolean_schema, args: child_args} = child
      assert %JSV.Validator.Error{args: parent_args} = parent
      assert opts[:args] == child_args
      assert ErrorFormatter.level_intermediary() == parent_args[:level]

      assert %{
               valid: false,
               details: [
                 %{
                   errors: [%{message: message, kind: :boolean_schema} = keyword_error],
                   valid: false,
                   schemaLocation: schema_location,
                   evaluationPath: eval_path,
                   instanceLocation: instance_location
                 },
                 %{
                   errors: [%{kind: kind}],
                   valid: false,
                   schemaLocation: "#",
                   evaluationPath: "#",
                   instanceLocation: "#"
                 }
               ]
             } = JSV.normalize_error(err, keys: :atoms)

      assert opts[:schema_location] == schema_location
      assert opts[:schema_location] == eval_path
      assert opts[:instance_location] == instance_location
      assert opts[:kind] == kind
      assert opts[:message] == message
      assert opts[:ctx] == keyword_error[:ctx]

      assert %{details: [%{instanceLocation: ^instance_location, errors: [%{message: ^message}]}]} =
               JSV.normalize_error(err, keys: :atoms, min_error_level: ErrorFormatter.level_cause())
    end

    test "additionalProperties: false" do
      root = JSV.build!(%{properties: %{a: %{type: :integer}}, additionalProperties: false})

      assert {:ok, %{"a" => 1}} = JSV.validate(%{"a" => 1}, root)
      assert {:error, err} = JSV.validate(%{"a" => 1, "b" => 2}, root)

      assert_boolean_schema_pair(err,
        args: [key: "b", keyword: :additionalProperties],
        schema_location: "#/additionalProperties",
        instance_location: "#/b",
        kind: :additionalProperties,
        message: "additional properties are not allowed but found property 'b'",
        ctx: %{property: "b"}
      )
    end

    test "properties with a false schema" do
      root = JSV.build!(%{properties: %{a: false}})

      assert {:ok, %{"b" => 1}} = JSV.validate(%{"b" => 1}, root)
      assert {:error, err} = JSV.validate(%{"a" => 1}, root)

      assert_boolean_schema_pair(err,
        args: [key: "a", keyword: :properties],
        schema_location: "#/properties/a",
        instance_location: "#/a",
        kind: :properties,
        message: "property 'a' is not allowed",
        ctx: %{property: "a"}
      )
    end

    test "patternProperties with a false schema" do
      root = JSV.build!(%{patternProperties: %{"^f": false}})

      assert {:ok, %{"bar" => 1}} = JSV.validate(%{"bar" => 1}, root)
      assert {:error, err} = JSV.validate(%{"foo" => 1}, root)

      assert_boolean_schema_pair(err,
        args: [key: "foo", keyword: :patternProperties, pattern: "^f"],
        schema_location: "#/patternProperties/^f",
        instance_location: "#/foo",
        kind: :patternProperties,
        message: "properties matching /^f/ are not allowed but found property 'foo'",
        ctx: %{property: "foo", pattern: "^f"}
      )
    end

    test "propertyNames: false" do
      root = JSV.build!(%{propertyNames: false})

      assert {:ok, %{}} = JSV.validate(%{}, root)
      assert {:error, err} = JSV.validate(%{"a" => 1}, root)

      assert_boolean_schema_pair(err,
        args: [key: "a", keyword: :propertyNames],
        schema_location: "#/propertyNames",
        instance_location: "#/a",
        kind: :propertyNames,
        message: "properties are not allowed but found property 'a'",
        ctx: %{property: "a"}
      )
    end

    test "items: false" do
      root = JSV.build!(%{prefixItems: [%{}], items: false})

      assert {:ok, [1]} = JSV.validate([1], root)
      assert {:error, err} = JSV.validate([1, 2], root)

      assert_boolean_schema_pair(err,
        args: [key: 1, keyword: :items],
        schema_location: "#/items",
        instance_location: "#/1",
        kind: :items,
        message: "items are not allowed but found item at index 1"
      )
    end

    test "prefixItems with a false schema" do
      root = JSV.build!(%{prefixItems: [%{}, false]})

      assert {:ok, [1]} = JSV.validate([1], root)
      assert {:error, err} = JSV.validate([1, 2], root)

      assert_boolean_schema_pair(err,
        args: [key: 1, keyword: :prefixItems],
        schema_location: "#/prefixItems/1",
        instance_location: "#/1",
        kind: :prefixItems,
        message: "item at index 1 is not allowed"
      )
    end

    test "additionalItems: false" do
      root =
        build_schema!(%{"$schema": "http://json-schema.org/draft-07/schema#", items: [%{}], additionalItems: false})

      assert {:ok, [1]} = JSV.validate([1], root)
      assert {:error, err} = JSV.validate([1, 2], root)

      assert_boolean_schema_pair(err,
        args: [key: 1, keyword: :additionalItems],
        schema_location: "#/additionalItems",
        instance_location: "#/1",
        kind: :additionalItems,
        message: "additional items are not allowed but found item at index 1"
      )
    end
  end

  test "error formatting for propertyNames" do
    # The rejected key must be identifiable: the errors of the propertyNames
    # subschema point at the key with their instanceLocation, and the parent
    # error names it. The evaluationPath also gets its 'propertyNames' segment.

    root = JSV.build!(%{properties: %{tags: %{propertyNames: %{maxLength: 3}}}})

    assert {:ok, _} = JSV.validate(%{"tags" => %{"ok" => 1}}, root)
    assert {:error, err} = JSV.validate(%{"tags" => %{"toolong" => 1, "ok" => 2}}, root)

    formatted_error = JSV.normalize_error(err, keys: :atoms)
    assert_output_schema(formatted_error)

    assert %{
             valid: false,
             details: [
               %{
                 errors: [%{kind: :maxLength, message: "value length must be at most 3 but is 7"}],
                 valid: false,
                 instanceLocation: "#/tags/toolong",
                 evaluationPath: "#/properties/tags/propertyNames",
                 schemaLocation: "#/properties/tags/propertyNames"
               },
               %{
                 errors: [%{kind: :propertyNames, message: property_names_message}],
                 valid: false,
                 instanceLocation: "#/tags",
                 evaluationPath: "#/properties/tags",
                 schemaLocation: "#/properties/tags"
               },
               %{
                 errors: [%{kind: :properties}],
                 valid: false,
                 instanceLocation: "#",
                 evaluationPath: "#",
                 schemaLocation: "#"
               }
             ]
           } = formatted_error

    assert "property name 'toolong' did not conform to the propertyNames schema" == property_names_message
  end

  test "pattern errors report the pattern of the schema" do
    root = JSV.build!(%{"pattern" => "^\\p{Letter}+$"})

    assert {:error, %JSV.ValidationError{errors: [%{kind: :pattern, args: [pattern: "^\\p{Letter}+$"]}]} = err} =
             JSV.validate("123", root)

    assert %{details: [%{errors: [%{kind: :pattern, message: "value does not conform to pattern /^\\p{Letter}+$/"}]}]} =
             JSV.normalize_error(err)
  end

  describe "error context" do
    test "required and additionalProperties expose the property names" do
      root =
        JSV.build!(%{
          type: :object,
          properties: %{a: %{type: :string}, b: %{type: :string}},
          required: [:a, :b],
          additionalProperties: false
        })

      assert {:error, err} = JSV.validate(%{"c" => 1}, root)

      formatted_error = JSV.normalize_error(err, min_error_level: JSV.ErrorFormatter.level_cause())
      assert_output_schema(formatted_error)

      assert %{
               details: [
                 %{instanceLocation: "#/c", errors: [%{kind: :boolean_schema, ctx: %{property: "c"}}]},
                 %{instanceLocation: "#", errors: [%{kind: :required, ctx: %{missing: ["a", "b"]}}]}
               ]
             } = formatted_error

      assert %{
               "details" => [
                 %{"errors" => [%{"kind" => "boolean_schema", "ctx" => %{"property" => "c"}}]},
                 %{"errors" => [%{"kind" => "required", "ctx" => %{"missing" => ["a", "b"]}}]}
               ]
             } = JSV.normalize_error(err, keys: :strings, min_error_level: JSV.ErrorFormatter.level_cause())
    end

    test "property names are given as-is" do
      root = JSV.build!(%{required: ["it's", "a, b"]})

      assert {:error, err} = JSV.validate(%{}, root)

      assert %{details: [%{errors: [%{kind: :required, ctx: %{missing: ["it's", "a, b"]}}]}]} =
               JSV.normalize_error(err)
    end

    test "dependentRequired exposes the parent and missing properties" do
      root = JSV.build!(%{dependentRequired: %{a: ["b", "c"]}})

      assert {:error, err} = JSV.validate(%{"a" => 1, "b" => 2}, root)

      formatted_error = JSV.normalize_error(err)
      assert_output_schema(formatted_error)

      assert %{details: [%{errors: [%{kind: :dependentRequired, ctx: %{parent: "a", missing: ["c"]}}]}]} =
               formatted_error
    end
  end

  test "error formatting for dependentSchemas" do
    # The evaluationPath and the schemaLocation carry the keyword and the parent
    # property name.

    root = JSV.build!(%{dependentSchemas: %{a: %{required: ["b"]}}})

    assert {:ok, _} = JSV.validate(%{"a" => 1, "b" => 2}, root)
    assert {:error, err} = JSV.validate(%{"a" => 1}, root)

    assert %{
             valid: false,
             details: [
               %{
                 errors: [%{kind: :required, message: "property 'b' is required"}],
                 valid: false,
                 instanceLocation: "#",
                 evaluationPath: "#/dependentSchemas/a",
                 schemaLocation: "#/dependentSchemas/a"
               }
             ]
           } = JSV.normalize_error(err, keys: :atoms)
  end

  test "error formatting for draft 7 dependencies" do
    root =
      build_schema!(%{"$schema": "http://json-schema.org/draft-07/schema#", dependencies: %{a: %{required: ["b"]}}})

    assert {:ok, _} = JSV.validate(%{"a" => 1, "b" => 2}, root)
    assert {:error, err} = JSV.validate(%{"a" => 1}, root)

    assert %{
             details: [
               %{
                 errors: [%{kind: :required}],
                 evaluationPath: "#/dependencies/a",
                 schemaLocation: "#/dependencies/a"
               }
             ]
           } = JSV.normalize_error(err, keys: :atoms)
  end

  test "error formatting for draft 7 items as a list" do
    root =
      build_schema!(%{
        "$schema": "http://json-schema.org/draft-07/schema#",
        items: [%{type: "integer"}, %{type: "string"}]
      })

    assert {:ok, _} = JSV.validate([1, "a"], root)
    assert {:error, err} = JSV.validate(["a", 1], root)

    assert %{
             details: [
               %{evaluationPath: "#", schemaLocation: "#"},
               %{
                 errors: [%{kind: :type, message: "value is not of type integer"}],
                 instanceLocation: "#/0",
                 evaluationPath: "#/items/0",
                 schemaLocation: "#/items/0"
               },
               %{
                 errors: [%{kind: :type, message: "value is not of type string"}],
                 instanceLocation: "#/1",
                 evaluationPath: "#/items/1",
                 schemaLocation: "#/items/1"
               }
             ]
           } = JSV.normalize_error(err, keys: :atoms, sort: :asc)
  end

  test "dynamic anchor schema location" do
    # In case of a dynamic ref/anchor, the schema location on the error should
    # be correct and tell which anchor was used

    schema = %{
      "$schema" => "https://json-schema.org/draft/2020-12/schema",
      "$id" => "https://some-id/somepath",
      "$ref" => "list",
      "$defs" => %{
        "foo" => %{"$dynamicAnchor" => "items", "type" => "integer"},
        "list" => %{
          "$id" => "list",
          "$defs" => %{
            "items" => %{
              "$dynamicAnchor" => "items",
              "$comment" => "This is only needed to satisfy the bookending requirement"
            }
          },
          "type" => "array",
          "items" => %{"$dynamicRef" => "#items"}
        }
      }
    }

    root = JSV.build!(schema)

    data = [123, "not an integer"]

    assert {:error, err} = JSV.validate(data, root)
    formatted_error = JSV.normalize_error(err, keys: :atoms)

    # The schema location should be in the correct anchor definition
    assert_match_error(formatted_error, %{schemaLocation: "https://some-id/somepath#/$defs/foo"})
  end

  test "schema location on referenced schema" do
    defmodule OtherResolver do
      @behaviour JSV.Resolver

      @impl true
      def resolve("other:hello", _) do
        {:ok, %{"properties" => %{"b" => %{"type" => "integer"}}}}
      end

      def resolve(_, _) do
        {:error, :unknown}
      end
    end

    schema = %{"properties" => %{"a" => %{"$ref" => "other:hello"}}}
    root = JSV.build!(schema, resolver: OtherResolver)
    data = %{"a" => %{"b" => "not an integer"}}
    assert {:error, err} = JSV.validate(data, root)
    formatted_error = JSV.normalize_error(err, keys: :atoms)
    # The schema location should be in the correct anchor definition
    assert_match_error(formatted_error, %{
      errors: [%{message: "value is not of type integer", kind: :type}],
      valid: false,
      schemaLocation: "other:hello#/properties/b",
      evaluationPath: "#/properties/a/$ref/properties/b",
      instanceLocation: "#/a/b"
    })
  end

  test "inner reference should not have relative id before '#'" do
    schema = %{
      "$id" => "https://some/base",
      "$ref" => "extended",
      "$defs" => %{
        "foo" => %{
          "$id" => "extended",
          "type" => "integer"
        }
      }
    }

    root = JSV.build!(schema)
    data = "not an integer"
    assert {:error, err} = JSV.validate(data, root)
    formatted_error = JSV.normalize_error(err, keys: :atoms)
    # The schema location should not be https://some/extended...

    assert_match_error(formatted_error, %{schemaLocation: "https://some/base#/$defs/foo"})
  end

  test "inner reference from dynamic anchor should not have relative id before '#'" do
    schema = %JSV.Schema{
      "$id": "https://test/base",
      "$dynamicAnchor": "meta",
      "$ref": "extended",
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
      type: "object",
      properties: %{foo: %{const: "pass"}}
    }

    root = JSV.build!(schema)
    data = "not an integer"
    assert {:error, err} = JSV.validate(data, root)
    formatted_error = JSV.normalize_error(err, keys: :atoms)

    # schema locations should not be https://test/extended

    assert_match_error(formatted_error, %{
      errors: [%{kind: :type}],
      schemaLocation: "https://test/base#",
      evaluationPath: "#",
      instanceLocation: "#"
    })

    assert_match_error(formatted_error, %{
      errors: [%{kind: :type}],
      schemaLocation: "https://test/base#/$defs/extended",
      evaluationPath: "#/$ref",
      instanceLocation: "#"
    })
  end

  test "locations are json-pointer encoded" do
    schema = %{
      "some" => %{
        "type" => "object",
        "properties" => %{
          "nested/~with/special" => %{"type" => "integer"}
        }
      },
      "$ref" => "#/some"
    }

    invalid = %{"nested/~with/special" => "not an int"}
    root = JSV.build!(schema)
    assert {:error, err} = JSV.validate(invalid, root)

    assert %{
             valid: false,
             details: [
               %{
                 errors: [
                   %{
                     kind: :type,
                     message: "value is not of type integer"
                   }
                 ],
                 valid: false,
                 instanceLocation: "#/nested~1~0with~1special",
                 schemaLocation: "#/some/properties/nested~1~0with~1special",
                 evaluationPath: "#/$ref/properties/nested~1~0with~1special"
               },
               %{
                 errors: [
                   %{
                     kind: :properties,
                     message: "property 'nested/~with/special' did not conform to the property schema"
                   }
                 ],
                 valid: false,
                 instanceLocation: "#",
                 schemaLocation: "#/some",
                 evaluationPath: "#/$ref"
               }
             ]
           } =
             JSV.normalize_error(err, keys: :atoms)
  end

  test "normalize_error/2 accepts the error list or the validation context" do
    root = JSV.build!(%{"type" => "integer"})
    {:error, %JSV.ValidationError{errors: errors} = err} = JSV.validate("x", root)
    {:error, vctx} = JSV.validation_entrypoint(root, "x", %{cast: false, cast_formats: false})

    assert JSV.normalize_error(errors) == JSV.normalize_error(err)
    assert JSV.normalize_error(vctx) == JSV.normalize_error(err)
  end
end
