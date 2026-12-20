# credo:disable-for-this-file Credo.Check.Readability.LargeNumbers
# credo:disable-for-this-file Credo.Check.Readability.StringSigils

defmodule JSV.Generated.Draft202012.BinaryKeys.VocabularyTest do
  alias JSV.Test.JsonSchemaSuite
  use ExUnit.Case, async: true

  @moduledoc """
  Test generated from deps/json_schema_test_suite/validation/tests/vocabulary.json
  """

  describe "schema that uses custom metaschema with no validation vocabulary" do
    setup do
      json_schema = %{
        "$schema" => "http://localhost:1234/draft2020-12/metaschema-no-validation.json",
        "properties" => %{
          "badProperty" => false,
          "numberProperty" => %{"minimum" => 10}
        }
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "https://json-schema.org/draft/2020-12/schema",
          external_schemas: %{
            "http://localhost:1234/draft2020-12/metaschema-no-validation.json" => %{
              "$schema" => "https://json-schema.org/draft/2020-12/schema",
              "$id" => "http://localhost:1234/draft2020-12/metaschema-no-validation.json",
              "$dynamicAnchor" => "meta",
              "$vocabulary" => %{
                "https://json-schema.org/draft/2020-12/vocab/applicator" => true,
                "https://json-schema.org/draft/2020-12/vocab/core" => true
              },
              "allOf" => [
                %{"$ref" => "https://json-schema.org/draft/2020-12/meta/applicator"},
                %{"$ref" => "https://json-schema.org/draft/2020-12/meta/core"}
              ]
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "applicator vocabulary still works", x do
      data = %{"badProperty" => "this property should not exist"}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "no validation: valid number", x do
      data = %{"numberProperty" => 20}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "no validation: invalid number, but it still validates", x do
      data = %{"numberProperty" => 1}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "ignore unrecognized optional vocabulary (dynamic anchor)" do
    setup do
      json_schema = %{
        "$schema" => "http://localhost:1234/draft2020-12/metaschema-optional-vocabulary.json",
        "type" => "number"
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "https://json-schema.org/draft/2020-12/schema",
          external_schemas: %{
            "http://localhost:1234/draft2020-12/metaschema-optional-vocabulary.json" => %{
              "$schema" => "https://json-schema.org/draft/2020-12/schema",
              "$id" => "http://localhost:1234/draft2020-12/metaschema-optional-vocabulary.json",
              "$dynamicAnchor" => "meta",
              "$vocabulary" => %{
                "http://localhost:1234/draft/2020-12/vocab/custom" => false,
                "https://json-schema.org/draft/2020-12/vocab/core" => true,
                "https://json-schema.org/draft/2020-12/vocab/validation" => true
              },
              "allOf" => [
                %{"$ref" => "https://json-schema.org/draft/2020-12/meta/validation"},
                %{"$ref" => "https://json-schema.org/draft/2020-12/meta/core"}
              ]
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "string value", x do
      data = "foobar"
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "number value", x do
      data = 20
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end

  describe "$schema after $defs still applies to $defs" do
    setup do
      json_schema = %{
        "$schema" => "http://localhost:1234/draft2020-12/metaschema-no-validation.json",
        "$defs" => %{
          "obj" => %{
            "properties" => %{
              "badProperty" => false,
              "numberProperty" => %{"minimum" => 10}
            }
          }
        },
        "$ref" => "#/$defs/obj"
      }

      schema =
        JsonSchemaSuite.build_schema(json_schema,
          default_meta: "https://json-schema.org/draft/2020-12/schema",
          external_schemas: %{
            "http://localhost:1234/draft2020-12/metaschema-no-validation.json" => %{
              "$schema" => "https://json-schema.org/draft/2020-12/schema",
              "$id" => "http://localhost:1234/draft2020-12/metaschema-no-validation.json",
              "$dynamicAnchor" => "meta",
              "$vocabulary" => %{
                "https://json-schema.org/draft/2020-12/vocab/applicator" => true,
                "https://json-schema.org/draft/2020-12/vocab/core" => true
              },
              "allOf" => [
                %{"$ref" => "https://json-schema.org/draft/2020-12/meta/applicator"},
                %{"$ref" => "https://json-schema.org/draft/2020-12/meta/core"}
              ]
            }
          }
        )

      {:ok, json_schema: json_schema, schema: schema}
    end

    test "applicator vocabulary still works", x do
      data = %{"badProperty" => "this property should not exist"}
      expected_valid = false
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end

    test "no validation: invalid number, but it still validates", x do
      data = %{"numberProperty" => 1}
      expected_valid = true
      JsonSchemaSuite.run_test(x.json_schema, x.schema, data, expected_valid, print_errors: false)
    end
  end
end
