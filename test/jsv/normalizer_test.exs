defmodule JSV.NormalizerTest do
  alias JSV.Resolver.Internal
  alias JSV.Schema
  use ExUnit.Case, async: true

  doctest JSV.Normalizer

  describe "normalize warnings" do
    test "invalid stacktrace option" do
      assert_raise ArgumentError, ~r/invalid value for option :stacktrace/, fn ->
        Schema.normalize(%{}, stacktrace: :nope)
      end

      assert_raise ArgumentError, ~r/invalid value for option :stacktrace/, fn ->
        Schema.normalize_collect(%{}, stacktrace: [:nope])
      end
    end

    test "warnings can be returned" do
      assert {%{"anyOf" => ["Elixir.NotASchema.A", "not_a_module", true]},
              [%{key: :unresolved_module, module: NotASchema.A}]} =
               Schema.normalize(%{anyOf: [NotASchema.A, :not_a_module, true]}, warnings: :return)

      assert {%{"properties" => %{"a" => "Elixir.NotASchema.A", "b" => "Elixir.NotASchema.B"}},
              [%{key: :unresolved_module}, %{key: :unresolved_module}]} =
               Schema.normalize_collect(%{properties: %{a: NotASchema.A, b: NotASchema.B}}, warnings: :return)
    end
  end

  describe "normalize" do
    test "remove all atoms from map" do
      # handles maps with atom keys
      assert %{"hello" => "world"} == Schema.normalize(%{hello: "world"})

      # handles maps with numeric keys
      assert %{"1" => "one", "-0.0" => "zero"} == Schema.normalize(%{1 => "one", -0.0 => "zero"})

      # handles maps with atom values
      assert %{"hello" => "world"} == Schema.normalize(%{hello: :world})

      # keeps booleans and nil as values but not keys
      assert %{"true" => true} == Schema.normalize(%{true: true})
      assert %{"false" => false} == Schema.normalize(%{false: false})
      assert %{"nil" => nil} == Schema.normalize(%{nil: nil})

      # keeps basic types
      assert %{"i" => 1, "f" => 2.3, "l" => [4]} == Schema.normalize(%{i: 1, f: 2.3, l: [4]})
    end

    test "removes all atoms and nil values from Schema struct" do
      # handles structs with a special treatment for the schema struct, it removes
      # all nil values.

      assert %{"title" => "stuff"} == Schema.normalize(%Schema{title: "stuff"})

      assert %{"anyOf" => [%{"properties" => %{"foo" => 1}}]} ==
               Schema.normalize(%Schema{anyOf: [%Schema{properties: %{foo: 1}}]})
    end

    defmodule MyStruct do
      defstruct a: nil, b: nil
    end

    test "calls the normalizer for other structs" do
      defimpl JSV.Normalizer.Normalize, for: MyStruct do
        @impl true
        def normalize(s) do
          send(self(), {:called_protocol, s.a})
          %{"some_other_key" => s.a, "b" => s.b}
        end
      end

      # It will be called on the struct
      assert %{"some_other_key" => "hello", "b" => nil} == Schema.normalize(%MyStruct{a: "hello"})
      assert_receive {:called_protocol, "hello"}

      # It will be called on both structs, and should be called on the parent
      # struct first, despite being postwalk
      assert %{"some_other_key" => "parent", "b" => %{"some_other_key" => "child", "b" => nil}} ==
               Schema.normalize(%MyStruct{a: "parent", b: %MyStruct{a: "child"}})

      assert "parent" ==
               (receive do
                  {:called_protocol, who} -> who
                end)

      assert "child" ==
               (receive do
                  {:called_protocol, who} -> who
                end)
    end

    test "incompatible values: tuple keys" do
      assert_raise ArgumentError, fn ->
        Schema.normalize(%{{:a, :b} => "value"})
      end
    end

    test "incompatible values: tuple values" do
      assert_raise ArgumentError, fn ->
        Schema.normalize(%{key: {:a, :b}})
      end
    end

    test "incompatible values: pid keys" do
      assert_raise ArgumentError, fn ->
        Schema.normalize(%{self() => "value"})
      end
    end

    test "incompatible values: pid values" do
      assert_raise ArgumentError, fn ->
        Schema.normalize(%{key: self()})
      end
    end

    test "incompatible values: ref keys" do
      assert_raise ArgumentError, fn ->
        Schema.normalize(%{make_ref() => "value"})
      end
    end

    test "incompatible values: ref values" do
      assert_raise ArgumentError, fn ->
        Schema.normalize(%{key: make_ref()})
      end
    end

    test "converts modules that export json_schema/0 to refs" do
      defmodule ExportsSchema do
        @spec json_schema :: no_return()
        def json_schema do
          raise "will not be called"
        end
      end

      assert %{"$ref" => Internal.module_to_uri(ExportsSchema)} == Schema.normalize(ExportsSchema)
    end

    test "converts Elixir modules that do not export json_schema/0 to string" do
      # This is enforced because we expect the atom to be a valid module
      defmodule DoesNotExportSchema do
      end

      assert {"Elixir.JSV.NormalizerTest.DoesNotExportSchema",
              [%{key: :unresolved_module, module: DoesNotExportSchema}]} =
               Schema.normalize(DoesNotExportSchema, warnings: :return)
    end

    test "converts Erlang modules that do not export json_schema/0 to string" do
      # This is not an Elixir module, so we cannot know if it's a custom type, format, etc.
      defmodule unquote(:test_schema_module_to_ref) do
      end

      # So it's just stringified
      assert "test_schema_module_to_ref" == Schema.normalize(:test_schema_module_to_ref)
    end

    test "converts Erlang modules that export json_schema/0 to $ref" do
      # This is not an Elixir module, so we cannot know if it's a custom type, format, etc.
      defmodule unquote(:test_schema_module_to_ref_with_schema) do
        @spec json_schema :: no_return()
        def json_schema do
          raise "will not be called"
        end
      end

      # Since we can find the function it's a $ref
      assert %{"$ref" => Internal.module_to_uri(:test_schema_module_to_ref_with_schema)} ==
               Schema.normalize(:test_schema_module_to_ref_with_schema)
    end

    defmodule NormalizeTo do
      defstruct [:value]
    end

    defimpl JSV.Normalizer.Normalize, for: NormalizeTo do
      def normalize(%{value: value}) do
        value
      end
    end

    test "can replace struct with non-map values" do
      assert "hello" = Schema.normalize(%NormalizeTo{value: "hello"})
      assert [1, 2, "hello"] = Schema.normalize(%NormalizeTo{value: [1, 2, :hello]})

      assert %{"some_key" => "some_val"} =
               Schema.normalize(%NormalizeTo{
                 value: %{some_key: %NormalizeTo{value: :some_val}}
               })

      # It is not supported to use struct as keys (yet?) because maps are not
      # re-normalized when the traverse function operates on a {:struct, _, _}
      # tuple. When the normalizer implementation for a struct returns a map,
      # the keys must be correctly encoded.
      assert_raise ArgumentError, ~r"invalid key", fn ->
        Schema.normalize(%{%NormalizeTo{value: :some_key} => %NormalizeTo{value: :some_val}})
      end

      assert [1, 2, %{"k" => [%{"k2" => "sub"}]}] =
               Schema.normalize([
                 %NormalizeTo{value: 1},
                 %NormalizeTo{value: 2},
                 %NormalizeTo{
                   value: %{
                     k: %NormalizeTo{
                       value: [
                         %NormalizeTo{
                           value: %{
                             k2: %NormalizeTo{value: :sub}
                           }
                         }
                       ]
                     }
                   }
                 }
               ])

      # Tuples are not supported by the Schema normalizer but the general
      # normalizer does accept them
      assert_raise ArgumentError, ~r"invalid value in JSON data", fn ->
        Schema.normalize(%NormalizeTo{value: {1, 2, :hello}})
      end

      # Returning a struct is invalid
      assert_raise ArgumentError, ~r"continuation function does not accept structs", fn ->
        Schema.normalize(%NormalizeTo{value: %MyStruct{}})
      end
    end
  end

  defmodule SchemaMod do
    @spec json_schema :: map
    def json_schema do
      %{type: :string}
    end
  end

  describe "schema normalization, atoms in data" do
    test "a schema module under enum becomes its string, no $ref" do
      assert {%{"enum" => ["Elixir.JSV.NormalizerTest.SchemaMod"]}, []} ==
               Schema.normalize(%{enum: [SchemaMod]}, warnings: :return)
    end

    test "an Elixir-prefixed atom that is not a module under enum becomes its string, no warning" do
      assert {%{"enum" => ["Elixir.NotASchema.InEnum"]}, []} ==
               Schema.normalize(%{enum: [NotASchema.InEnum]}, warnings: :return)
    end

    @tag :tmp_dir
    test "a schema module not loaded yet under enum becomes its string and is not loaded", %{tmp_dir: tmp_dir} do
      module = unloaded_schema_module(tmp_dir)
      refute :code.is_loaded(module)

      assert {%{"enum" => [Atom.to_string(module)]}, []} ==
               Schema.normalize(%{enum: [module]}, warnings: :return)

      refute :code.is_loaded(module)
    end

    test "data nested under data becomes strings, no $ref" do
      assert {%{"default" => %{"properties" => %{"a" => "Elixir.JSV.NormalizerTest.SchemaMod"}}}, []} ==
               Schema.normalize(%{default: %{properties: %{a: SchemaMod}}}, warnings: :return)
    end

    test "a schema module under enum in a JSV.Schema struct becomes its string, no $ref" do
      assert {%{"enum" => ["Elixir.JSV.NormalizerTest.SchemaMod"]}, []} ==
               Schema.normalize(%Schema{enum: [SchemaMod]}, warnings: :return)
    end
  end

  describe "schema normalization, atoms in schema positions keep their behaviour" do
    test "properties named like data keywords become $ref" do
      ref = %{"$ref" => Internal.module_to_uri(SchemaMod)}

      assert {%{"properties" => %{"enum" => ^ref, "type" => ^ref}}, []} =
               Schema.normalize(%{properties: %{enum: SchemaMod, type: SchemaMod}}, warnings: :return)
    end

    test "a data keyword with a value of another type becomes a $ref" do
      assert {%{"required" => %{"$ref" => Internal.module_to_uri(SchemaMod)}}, []} ==
               Schema.normalize(%{required: SchemaMod}, warnings: :return)
    end
  end

  describe "generic normalization with a context" do
    defp record_atom_context(atom, context, acc) do
      {Atom.to_string(atom), [{atom, context} | acc]}
    end

    test "with :context and :descend, the callback receives the context descend returned" do
      descend = fn context, key, _value -> [to_string(key) | context] end

      assert {%{"a" => %{"b" => ["x"]}, "c" => "y"}, acc} =
               JSV.Normalizer.normalize(%{a: %{b: [:x]}, c: :y}, [],
                 on_general_atom: &record_atom_context/3,
                 context: ["root"],
                 descend: descend
               )

      assert [x: ["b", "a", "root"], y: ["c", "root"]] == Enum.sort(acc)
    end

    test "with :context and no :descend, the callback receives the initial context at every depth" do
      assert {%{"a" => "x", "b" => %{"c" => ["y", %{"d" => "z"}]}}, acc} =
               JSV.Normalizer.normalize(%{a: :x, b: %{c: [:y, %{d: :z}]}}, [],
                 on_general_atom: &record_atom_context/3,
                 context: :initial
               )

      assert [x: :initial, y: :initial, z: :initial] == Enum.sort(acc)
    end

    test "without :context and :descend, the callback receives nil" do
      assert {%{"a" => "x", "b" => %{"c" => ["y"]}}, acc} =
               JSV.Normalizer.normalize(%{a: :x, b: %{c: [:y]}}, [], on_general_atom: &record_atom_context/3)

      assert [x: nil, y: nil] == Enum.sort(acc)
    end
  end

  # Returns a module exporting json_schema/0 that can be loaded from the code
  # path but is not loaded.
  defp unloaded_schema_module(tmp_dir) do
    module = Module.concat(__MODULE__, "Unloaded#{System.unique_integer([:positive])}")

    [{^module, beam}] =
      Code.compile_quoted(
        quote do
          defmodule unquote(module) do
            def json_schema do
              %{type: :string}
            end
          end
        end
      )

    true = :code.soft_purge(module)
    true = :code.delete(module)
    true = :code.soft_purge(module)
    File.write!(Path.join(tmp_dir, "#{module}.beam"), beam)
    true = Code.prepend_path(tmp_dir)
    on_exit(fn -> Code.delete_path(tmp_dir) end)
    module
  end
end

defmodule JSV.NormalizerTest.IOTest do
  alias JSV.Schema
  use ExUnit.Case, async: false

  describe "normalize warnings" do
    test "unresolved modules are emitted by default" do
      stderr =
        ExUnit.CaptureIO.capture_io(:stderr, fn ->
          assert %{"anyOf" => ["Elixir.NotASchema.A"]} == Schema.normalize(%{anyOf: [NotASchema.A]})
          assert %{"anyOf" => ["Elixir.NotASchema.B"]} == Schema.normalize_collect(%{anyOf: [NotASchema.B]})
        end)

      assert stderr =~ "NotASchema.A"
      assert stderr =~ "NotASchema.B"
    end

    test "warnings are emitted with the given stacktrace" do
      stacktrace = [{SomeCaller, :__MODULE__, 0, [file: ~c"lib/some_caller.ex", line: 123]}]

      stderr =
        ExUnit.CaptureIO.capture_io(:stderr, fn ->
          Schema.normalize(%{anyOf: [NotASchema.A]}, stacktrace: stacktrace)
        end)

      assert stderr =~ "NotASchema.A"
      assert stderr =~ "lib/some_caller.ex:123"

      stderr =
        ExUnit.CaptureIO.capture_io(:stderr, fn ->
          Schema.normalize_collect(%{anyOf: [NotASchema.B]}, stacktrace: stacktrace)
        end)

      assert stderr =~ "NotASchema.B"
      assert stderr =~ "lib/some_caller.ex:123"
    end

    test "unresolved modules can be silenced" do
      stderr =
        ExUnit.CaptureIO.capture_io(:stderr, fn ->
          Schema.normalize(%{anyOf: [NotASchema.A]}, warnings: :silence)
          Schema.normalize_collect(%{anyOf: [NotASchema.B]}, warnings: {:silence, [unresolved_module: NotASchema.B]})
        end)

      assert "" == stderr
    end
  end
end
