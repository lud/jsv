# credo:disable-for-this-file Credo.Check.Readability.Specs
defmodule JSV.MalformedSchemaTest do
  alias JSV.BuildError
  import JSV.TestHelpers
  import Mox
  use ExUnit.Case, async: true

  # A malformed but syntactically-parseable schema must yield a structured
  # JSV.BuildError from JSV.build/2, never a raw crash (FunctionClauseError,
  # ArgumentError...). Messages should point at the offending keyword.

  defp assert_build_error(schema, mentions) do
    assert {:error, %BuildError{} = err} = JSV.build(schema)
    message = Exception.message(err)

    for fragment <- List.wrap(mentions) do
      assert message =~ fragment
    end

    err
  end

  # The part of the message that describes the reason. What comes before prints
  # the action, whose arguments can hold the whole resolver with its schemas.
  defp reason_message(err) do
    prefix = String.trim_trailing(Exception.message(%{err | reason: :any}), ":any")
    message = Exception.message(err)

    assert String.starts_with?(message, prefix)
    String.replace_prefix(message, prefix, "")
  end

  test "$ref that is not a string" do
    assert_build_error(%{"$ref" => 123}, "invalid reference, expected a string, got: 123")
  end

  test "$dynamicRef that is not a string" do
    assert_build_error(%{"$dynamicRef" => 123}, "invalid reference, expected a string, got: 123")
  end

  test "$anchor that is not a string" do
    assert_build_error(%{"$anchor" => 123}, "invalid $anchor, expected a string, got: 123")
  end

  test "$dynamicAnchor that is not a string" do
    schema = %{
      "$defs" => %{"a" => %{"$dynamicAnchor" => 123}},
      "$ref" => "#/$defs/a"
    }

    assert_build_error(schema, "invalid $dynamicAnchor, expected a string, got: 123")
  end

  test "root $id that is not a string" do
    assert_build_error(%{"$id" => 123}, "invalid $id, expected a string, got: 123")
  end

  test "nested $id that is not a string" do
    schema = %{
      "$defs" => %{"a" => %{"$id" => 123}},
      "$ref" => "#/$defs/a"
    }

    assert_build_error(schema, "invalid $id, expected a string, got: 123")
  end

  test "$ref pointing to a value that is not a schema" do
    schema = %{
      "$defs" => %{"a" => "not a schema"},
      "$ref" => "#/$defs/a"
    }

    assert_build_error(schema, "not a schema")
  end

  test "$ref pointing to a missing definition" do
    assert_build_error(%{"$ref" => "#/$defs/missing"}, "missing")
  end

  test "pattern refused by the ECMA regex translation" do
    assert {:error, %BuildError{}} = JSV.build(%{"pattern" => "(*UCP)a"})
  end

  test "relative subschema $id without an absolute base" do
    schema = %{"properties" => %{"a" => %{"$id" => "foo.json"}}}

    assert {:error, %BuildError{reason: {:invalid_ns_merge, :root, "foo.json"}}} = JSV.build(schema)
  end

  test "subschema that is not a map or a boolean" do
    schema = %{"properties" => %{"a" => 123}}

    assert {:error, %BuildError{reason: {:invalid_sub_schema, "#/properties/a", 123}} = err} = JSV.build(schema)

    message = reason_message(err)
    assert message =~ "expected"
    assert message =~ "map"
    assert message =~ "boolean"
    assert message =~ "schema module"
    assert message =~ "#/properties/a"
    assert message =~ "123"
  end

  test "meta-schema requiring a vocabulary without implementation" do
    meta = %{
      "$id" => "https://example.com/meta",
      "$vocabulary" => %{
        "https://json-schema.org/draft/2020-12/vocab/core" => true,
        "https://example.com/vocab/unknown" => true
      }
    }

    resolver =
      JSV.Resolver
      |> mock_for()
      |> stub(:resolve, fn
        "https://example.com/meta", _opts -> {:ok, meta}
        _other, _opts -> {:error, :not_found}
      end)

    assert {:error, %BuildError{reason: {:unknown_vocabulary, "https://example.com/vocab/unknown"}}} =
             JSV.build(%{"$schema" => "https://example.com/meta"}, resolver: resolver)
  end

  test "integer keyword given a string" do
    assert {:error, %BuildError{reason: {:invalid_integer, "a"}}} = JSV.build(%{"minLength" => "a"})
  end

  test "number keyword given a string" do
    assert {:error, %BuildError{reason: {:invalid_number, "a"}}} = JSV.build(%{"maximum" => "a"})
  end

  test "multipleOf zero" do
    assert {:error, %BuildError{action: :multipleOf}} = JSV.build(%{"multipleOf" => 0})
  end

  describe "message of the error returned by JSV.build/2 for a module that does not exist" do
    # Warnings are silenced to keep stderr clean, these tests are async.

    test "as the schema of a property" do
      schema = %{properties: %{kind: NotASchema.A}}

      assert {:error, %BuildError{} = err} = JSV.build(schema, warnings: :silence)

      message = reason_message(err)
      assert_unresolved_module(message, "NotASchema.A")
      assert message =~ "#/properties/kind"
    end

    test "as a $defs entry that a $ref points to" do
      schema = %{"$defs": %{kind: NotASchema.A}, "$ref": "#/$defs/kind"}

      assert {:error, %BuildError{} = err} = JSV.build(schema, warnings: :silence)

      message = reason_message(err)
      assert_unresolved_module(message, "NotASchema.A")
      assert message =~ "#/$defs/kind"
    end

    defp assert_unresolved_module(message, name) do
      assert message =~ name
      refute message =~ "Elixir."
      assert message =~ "does not exist"
      assert message =~ "json_schema/0"
    end
  end
end
