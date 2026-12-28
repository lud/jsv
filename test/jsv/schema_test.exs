# credo:disable-for-this-file Credo.Check.Readability.Specs
defmodule JSV.SchemaTest do
  alias JSV.Schema
  alias JSV.Schema.Composer
  use ExUnit.Case, async: true

  doctest JSV.Schema

  defmodule TestCustomStruct do
    defstruct [:properties, :foo, :required]
  end

  defmodule TestSchemaModule do
    @spec json_schema :: map
    def json_schema do
      %{type: :string}
    end
  end

  defmodule :jsv_test_erlang_style_schema_module do
    @spec json_schema :: map
    def json_schema do
      %{type: :string}
    end
  end

  describe "schema_module?/1" do
    test "returns true for a module that exports json_schema/0" do
      assert Schema.schema_module?(TestSchemaModule)
    end

    test "returns true for a loaded module without the Elixir prefix that exports json_schema/0" do
      assert Schema.schema_module?(:jsv_test_erlang_style_schema_module)
    end

    @tag :tmp_dir
    test "a module without the Elixir prefix is only recognized once loaded", %{tmp_dir: tmp_dir} do
      module = :jsv_test_unloaded_schema_module

      [{^module, binary}] =
        Code.compile_string("""
        defmodule :jsv_test_unloaded_schema_module do
          def json_schema, do: %{type: :string}
        end
        """)

      File.write!(Path.join(tmp_dir, "#{module}.beam"), binary)
      :code.purge(module)
      :code.delete(module)
      Code.prepend_path(tmp_dir)

      on_exit(fn ->
        Code.delete_path(tmp_dir)
        :code.purge(module)
        :code.delete(module)
      end)

      refute Schema.schema_module?(module)
      assert %{"enum" => ["jsv_test_unloaded_schema_module"]} = Schema.normalize(%{enum: [module]})

      Code.ensure_loaded!(module)
      assert Schema.schema_module?(module)
    end

    test "returns false for a module that does not export json_schema/0" do
      refute Schema.schema_module?(TestCustomStruct)
      refute Schema.schema_module?(:lists)
    end

    test "returns false for an atom that is not a module" do
      refute Schema.schema_module?(:some_enum_value)
      refute Schema.schema_module?(Some.Unknown.Module)
    end

    @tag :tmp_dir
    test "a plain atom does not wait for the other files of a compilation", %{tmp_dir: tmp_dir} do
      # Code.ensure_compiled/1 on an atom that is not a module blocks until
      # every other file is compiled or waiting. The schema below must not
      # wait for the slow file.

      schema_file = Path.join(tmp_dir, "schema.ex")
      slow_file = Path.join(tmp_dir, "slow.ex")

      File.write!(schema_file, """
      defmodule JSV.SchemaTest.CompiledWithPlainAtom do
        JSV.Schema.normalize(%{enum: [:jsv_test_plain_enum_value]})
      end
      """)

      File.write!(slow_file, """
      defmodule JSV.SchemaTest.CompiledSlowly do
        Process.sleep(500)
      end
      """)

      test_pid = self()

      assert {:ok, modules, _} =
               Kernel.ParallelCompiler.compile([slow_file, schema_file],
                 return_diagnostics: true,
                 each_file: &send(test_pid, {:compiled, &1})
               )

      Enum.each(modules, fn module ->
        :code.purge(module)
        :code.delete(module)
      end)

      assert_receive {:compiled, first_file}
      assert first_file == schema_file
    end
  end

  describe "merge/2" do
    test "merge accepts nil as base and returns a Schema struct" do
      result = Schema.merge(nil, %{type: :string})
      assert %Schema{type: :string} = result
    end

    test "merge accepts a map as base and keeps it as a map" do
      base = %{foo: "bar"}
      assert %{foo: "bar", type: :string} = result = Schema.merge(base, %{type: :string})
      refute is_struct(result)
    end

    test "merge accepts a Schema struct as base" do
      base = %Schema{description: "test"}
      result = Schema.merge(base, %{type: :string})
      assert %Schema{description: "test", type: :string} = result
    end

    test "merge fails if another struct is passed and doesn't have the keys" do
      base = %TestCustomStruct{foo: "bar"}

      # the struct accept properties

      assert %TestCustomStruct{foo: "bar", properties: %{a: %{type: :integer}}} =
               Schema.merge(base, properties: %{a: %{type: :integer}})

      # the struct does not have a :type key

      assert_raise KeyError, ~r/does not accept key :type/, fn ->
        Schema.merge(base, %{type: :string})
      end
    end

    test "merge does not add unknown keys in a Schema struct" do
      assert_raise KeyError, ~r/does not accept key :foo/, fn ->
        Schema.merge(%Schema{}, %{foo: :bar})
      end
    end

    test "merge accepts a keyword list as base and returns a Schema struct" do
      base = [description: "some description"]
      result = Schema.merge(base, %{type: :string})
      assert %Schema{description: "some description", type: :string} = result
      assert is_struct(result)
    end

    # Same tests but with a defcompose generated helper

    test "compose accepts nil as base and returns a Schema struct" do
      result = Composer.string(nil)
      assert %Schema{type: :string} = result
    end

    test "compose accepts a map as base and keeps it as a map" do
      base = %{foo: "bar"}
      assert %{foo: "bar", type: :string} = result = Composer.string(base)
      refute is_struct(result)
    end

    test "compose accepts a Schema struct as base" do
      base = %Schema{description: "test"}
      result = Composer.string(base)
      assert %Schema{description: "test", type: :string} = result
    end

    test "compose fails if another struct is passed and doesn't have the keys" do
      base = %TestCustomStruct{foo: "bar"}

      # the struct accept properties

      assert %TestCustomStruct{foo: "bar", properties: %{a: %{type: :integer}}} =
               Schema.Composer.properties(base, a: %{type: :integer})

      # the struct does not have a :type key

      assert_raise KeyError, ~r/does not accept key :type/, fn ->
        Composer.string(base)
      end
    end

    test "compose accepts a keyword list as base and returns a Schema struct" do
      base = [description: "some description"]
      result = Composer.string(base)
      assert %Schema{description: "some description", type: :string} = result
      assert is_struct(result)
    end
  end

  describe "new/0,1" do
    test "new/0 returns an empty schema" do
      assert %Schema{type: nil, properties: nil} = Schema.new()
    end

    test "new/1 returns a given schema struct unchanged" do
      schema = Schema.new(type: :string)
      assert schema == Schema.new(schema)
    end
  end

  describe "to_map/1" do
    test "drops the nil values" do
      assert %{type: :string, description: "desc"} ==
               Schema.to_map(Schema.new(type: :string, description: "desc"))
    end
  end

  describe "xcast/1" do
    test "single atom module is stored as a string" do
      assert %{"x-jsv-cast": "Elixir.MyApp.Cast"} = Schema.xcast(MyApp.Cast)
    end

    test "single string module is stored as-is" do
      assert %{"x-jsv-cast": "Elixir.MyApp.Cast"} = Schema.xcast("Elixir.MyApp.Cast")
    end

    test "list with atom module and atom tag normalizes to list of strings" do
      assert %{"x-jsv-cast": [["Elixir.MyApp.Cast", "a_cast_function"]]} =
               Schema.xcast([MyApp.Cast, :a_cast_function])
    end

    test "list with erlang module atom and string tag" do
      assert %{"x-jsv-cast": [["some_erlang_module", "custom_tag"]]} =
               Schema.xcast([:some_erlang_module, "custom_tag"])
    end
  end

  describe "xcast/2" do
    test "appending a second atom module to an atom-created schema" do
      assert %{"x-jsv-cast": ["Elixir.MyApp.Foo", "Elixir.MyApp.Cast"]} =
               %{} |> Schema.xcast(MyApp.Foo) |> Schema.xcast(MyApp.Cast)
    end

    test "appending a list caster to a string base" do
      assert %{"x-jsv-cast": ["Elixir.MyApp.Foo", ["Elixir.MyApp.Cast", "some_function", %{"123" => "foo"}]]} =
               %{} |> Schema.xcast(MyApp.Foo) |> Schema.xcast([MyApp.Cast, "some_function", %{123 => :foo}])
    end

    test "binary key x-jsv-cast is converted to atom key" do
      assert %{"x-jsv-cast": ["Elixir.MyApp.Foo", "Elixir.MyApp.Cast"]} =
               Schema.xcast(%{"x-jsv-cast" => "Elixir.MyApp.Foo"}, MyApp.Cast)
    end

    test "appending to an existing list base" do
      base = %{"x-jsv-cast": ["Elixir.A", "Elixir.B"]}

      assert %{"x-jsv-cast": ["Elixir.A", "Elixir.B", "Elixir.MyApp.C"]} =
               Schema.xcast(base, MyApp.C)
    end

    test "appending a list caster to an existing list base" do
      base = %{"x-jsv-cast": ["Elixir.A"]}

      assert %{"x-jsv-cast": ["Elixir.A", ["Elixir.MyApp.B", "tag"]]} =
               Schema.xcast(base, [MyApp.B, "tag"])
    end

    test "raises on mixed atom and binary x-jsv-cast keys" do
      bad_schema = %{:"x-jsv-cast" => "Elixir.A", "x-jsv-cast" => "Elixir.B"}

      assert_raise ArgumentError, ~r/mixing/, fn ->
        Schema.xcast(bad_schema, MyApp.C)
      end
    end

    test "raises on an x-jsv-cast base that is not a string or a list" do
      assert_raise ArgumentError, fn ->
        Schema.xcast(%{"x-jsv-cast": 123}, MyApp.C)
      end
    end

    test "preserves other schema keys" do
      base = %{type: :object, properties: %{name: %{type: :string}}}
      result = Schema.xcast(base, MyApp.Cast)
      assert %{type: :object, properties: %{name: %{type: :string}}, "x-jsv-cast": "Elixir.MyApp.Cast"} = result
    end

    test "works with JSV.Schema struct as base - single caster" do
      base = %Schema{type: :object, "x-jsv-cast": nil}
      # Since Schema struct always has the key (as nil), xcast/2 sees the nil
      # value. We set it explicitly to confirm behavior matches plain maps
      # without the key by using Map.delete.
      base = Map.delete(base, :"x-jsv-cast")
      result = Schema.xcast(base, MyApp.Cast)
      assert %{type: :object, "x-jsv-cast": "Elixir.MyApp.Cast"} = result
    end

    test "works with JSV.Schema struct that already has x-jsv-cast" do
      base = %Schema{type: :string, "x-jsv-cast": "Elixir.MyApp.Existing"}
      result = Schema.xcast(base, MyApp.Another)
      assert %Schema{type: :string, "x-jsv-cast": ["Elixir.MyApp.Existing", "Elixir.MyApp.Another"]} = result
    end

    test "works with JSV.Schema struct that has x-jsv-cast as list" do
      base = %Schema{type: :string, "x-jsv-cast": ["Elixir.MyApp.First"]}
      result = Schema.xcast(base, MyApp.Second)
      assert %Schema{type: :string, "x-jsv-cast": ["Elixir.MyApp.First", "Elixir.MyApp.Second"]} = result
    end

    test "works with JSV.Schema struct where x-jsv-cast is nil (not set)" do
      # x-jsv-cast is nil in the struct, should be treated as absent
      base = %Schema{type: :object}

      result = Schema.xcast(base, MyApp.Cast)
      assert %Schema{type: :object, "x-jsv-cast": "Elixir.MyApp.Cast"} = result

      result = Schema.xcast(base, [MyApp.Cast, "foo"])
      assert %Schema{type: :object, "x-jsv-cast": [["Elixir.MyApp.Cast", "foo"]]} = result
    end

    test "works with JSV.Schema struct as base - multiple casters" do
      base = %Schema{type: :object}

      result =
        base
        |> Schema.xcast(MyApp.Foo)
        |> Schema.xcast([MyApp.Bar, "tag"])

      assert %{type: :object, "x-jsv-cast": ["Elixir.MyApp.Foo", ["Elixir.MyApp.Bar", "tag"]]} = result
    end
  end

  describe "schema_module?/1" do
    test "common schema atoms are not schema modules" do
      for atom <- [true, false, nil, :string, :integer, :object, :array, :ok, :"date-time", :uuid] do
        refute Schema.schema_module?(atom)
      end
    end
  end

  describe "descend_context/3" do
    @list_data_keywords [:enum, :examples, :required]
    @any_data_keywords [:const, :default, :example]
    @string_data_keywords [
      :format,
      :title,
      :description,
      :"$comment",
      :"$id",
      :"$ref",
      :"$schema",
      :"$anchor",
      :"$dynamicRef",
      :"$dynamicAnchor",
      :pattern,
      :contentEncoding,
      :contentMediaType
    ]
    @string_or_list_data_keywords [:type, :"x-jsv-cast"]
    @name_map_keywords [:properties, :patternProperties, :"$defs", :definitions, :dependentSchemas, :dependencies]

    defp descend_results(context, keys, values) do
      for key <- keys, value <- values do
        {key, value, Schema.descend_context(context, key, value)}
      end
    end

    defp expect_all(keys, values, expected) do
      for key <- keys, value <- values do
        {key, value, expected}
      end
    end

    test "schema context, list data keywords with a list value: data" do
      values = [[:a, "b"], []]

      assert expect_all(@list_data_keywords, values, :data) ==
               descend_results(:schema, @list_data_keywords, values)
    end

    test "schema context, list data keywords with a value that is not a list: schema" do
      values = [SomeModule, %{type: :string}]

      assert expect_all(@list_data_keywords, values, :schema) ==
               descend_results(:schema, @list_data_keywords, values)
    end

    test "schema context, const, default, example with any value: data" do
      values = [SomeModule, %{properties: %{a: SomeModule}}, [SomeModule]]

      assert expect_all(@any_data_keywords, values, :data) ==
               descend_results(:schema, @any_data_keywords, values)
    end

    test "schema context, string data keywords with an atom or a binary value: data" do
      values = [SomeModule, "some string"]

      assert expect_all(@string_data_keywords, values, :data) ==
               descend_results(:schema, @string_data_keywords, values)
    end

    test "schema context, string data keywords with a map value: schema" do
      values = [%{type: :string}]

      assert expect_all(@string_data_keywords, values, :schema) ==
               descend_results(:schema, @string_data_keywords, values)
    end

    test "schema context, type and x-jsv-cast with an atom, a binary or a list value: data" do
      values = [:string, "string", [:string, :null]]

      assert expect_all(@string_or_list_data_keywords, values, :data) ==
               descend_results(:schema, @string_or_list_data_keywords, values)
    end

    test "schema context, type and x-jsv-cast with a map value: schema" do
      values = [%{type: :string}]

      assert expect_all(@string_or_list_data_keywords, values, :schema) ==
               descend_results(:schema, @string_or_list_data_keywords, values)
    end

    test "schema context, dependentRequired with a map value: data" do
      assert :data == Schema.descend_context(:schema, :dependentRequired, %{a: [:b, :c]})
    end

    test "schema context, dependentRequired with a list value: schema" do
      assert :schema == Schema.descend_context(:schema, :dependentRequired, [SomeModule])
    end

    test "schema context, name-map keywords with a map value: schema_map" do
      values = [%{a: SomeModule}]

      assert expect_all(@name_map_keywords, values, :schema_map) ==
               descend_results(:schema, @name_map_keywords, values)
    end

    test "schema context, name-map keywords with a value that is not a map: schema" do
      values = [SomeModule]

      assert expect_all(@name_map_keywords, values, :schema) ==
               descend_results(:schema, @name_map_keywords, values)
    end

    test "schema context, a keyword given as a binary key: same result as the atom key" do
      assert :data == Schema.descend_context(:schema, "enum", [:a])
      assert :schema == Schema.descend_context(:schema, "enum", SomeModule)
      assert :schema_map == Schema.descend_context(:schema, "properties", %{a: SomeModule})
      assert :schema == Schema.descend_context(:schema, "properties", SomeModule)
      assert :data == Schema.descend_context(:schema, "$ref", "#/$defs/a")
      assert :data == Schema.descend_context(:schema, "x-jsv-cast", ["Elixir.SomeModule", "tag"])
      assert :data == Schema.descend_context(:schema, "dependentRequired", %{"a" => ["b"]})
      assert :data == Schema.descend_context(:schema, "default", %{"a" => SomeModule})
    end

    test "schema context, any other key with any value: schema" do
      keys = [:items, :anyOf, :not, :"x-custom", "x-custom"]
      values = [SomeModule, "string", [SomeModule], %{type: :string}]

      assert expect_all(keys, values, :schema) == descend_results(:schema, keys, values)
    end

    test "schema context, a key that is neither an atom nor a binary: schema" do
      keys = [1, {:enum, :properties}]
      values = [[:a], %{a: SomeModule}]

      assert expect_all(keys, values, :schema) == descend_results(:schema, keys, values)
    end

    test "schema_map context, any key: schema" do
      pairs = [
        {:enum, [:a]},
        {:type, :string},
        {:properties, %{a: SomeModule}},
        {"enum", [:a]},
        {:some_property, SomeModule}
      ]

      for {key, value} <- pairs do
        assert {key, :schema} == {key, Schema.descend_context(:schema_map, key, value)}
      end
    end

    test "data context, any key: data" do
      pairs = [
        {:properties, %{a: SomeModule}},
        {"properties", %{a: SomeModule}},
        {:"x-unknown", SomeModule},
        {:items, %{type: :string}}
      ]

      for {key, value} <- pairs do
        assert {key, :data} == {key, Schema.descend_context(:data, key, value)}
      end
    end
  end
end
