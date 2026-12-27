defmodule JSV.CustomVocabulariesTest do
  alias JSV.Validator
  import JSV.TestHelpers
  import Mox
  use ExUnit.Case, async: true

  setup :verify_on_exit!

  defmodule RejectVocabulary do
    use JSV.Vocabulary, priority: 300

    @impl true
    def init_validators(_) do
      []
    end

    @impl true
    take_keyword :"x-reject", subschema, acc, builder, _ do
      take_sub(:"x-reject", subschema, acc, builder)
    end

    ignore_any_keyword()

    @impl true
    def finalize_validators([]) do
      :ignore
    end

    def finalize_validators(validators) do
      validators
    end

    @impl true
    def validate(data, [{:"x-reject", subschema}], vctx) do
      case Validator.validate_detach(data, :"x-reject", subschema, vctx) do
        {:ok, _, _} -> {:error, Validator.with_error(vctx, :reject, data, [])}
        {:error, _} -> {:ok, data, vctx}
      end
    end

    @impl true
    def format_error(:reject, _, _data) do
      "value must not be valid against the x-reject schema"
    end
  end

  defmodule ListEvalPathVocabulary do
    use JSV.Vocabulary, priority: 300

    @impl true
    def init_validators(_) do
      []
    end

    @impl true
    take_keyword :"x-nested", subschema, acc, builder, _ do
      take_sub(:"x-nested", subschema, acc, builder)
    end

    ignore_any_keyword()

    @impl true
    def finalize_validators([]) do
      :ignore
    end

    def finalize_validators(validators) do
      validators
    end

    @impl true
    def validate(data, [{:"x-nested", subschema}], vctx) do
      case Validator.validate_detach(data, [:"x-nested", :inner], subschema, vctx) do
        {:ok, data, sub_vctx} -> {:ok, data, Validator.merge_tracked(vctx, sub_vctx)}
        {:error, sub_vctx} -> {:error, Validator.with_error(vctx, :nested, data, errors: sub_vctx.errors)}
      end
    end

    @impl true
    def format_error(:nested, %{errors: errors}, _data) do
      %{message: "value must be valid against the x-nested schema", annots: errors}
    end
  end

  defmodule NotInVocabulary do
    use JSV.Vocabulary, priority: 300

    @impl true
    def init_validators(_) do
      []
    end

    @impl true
    take_keyword :"x-not-in", values, acc, builder, _ do
      {[{:"x-not-in", values} | acc], builder}
    end

    ignore_any_keyword()

    @impl true
    def finalize_validators([]) do
      :ignore
    end

    def finalize_validators(validators) do
      validators
    end

    @impl true
    def validate(data, [{:"x-not-in", values}], vctx) do
      Validator.reduce(MapSet.new(values), data, vctx, fn
        value, data, vctx when value == data -> {:error, Validator.with_error(vctx, :"x-not-in", data, [])}
        _, data, vctx -> {:ok, data, vctx}
      end)
    end

    @impl true
    def format_error(:"x-not-in", _, _data) do
      "value is forbidden"
    end
  end

  defmodule ReportErrorsVocabulary do
    use JSV.Vocabulary, priority: 900

    @impl true
    def init_validators(_) do
      []
    end

    @impl true
    take_keyword :"x-report-errors", true, acc, builder, _ do
      {[:report | acc], builder}
    end

    ignore_any_keyword()

    @impl true
    def finalize_validators(validators) do
      validators
    end

    @impl true
    def validate(data, [:report], vctx) do
      send(self(), {:error?, Validator.error?(vctx)})
      {:ok, data, vctx}
    end

    @impl true
    def format_error(_, _, _) do
      "unused"
    end
  end

  defmodule OwnPriorityVocabulary do
    use JSV.Vocabulary

    @impl true
    def priority do
      1000
    end

    @impl true
    def init_validators(_) do
      []
    end

    @impl true
    take_keyword :"x-const", value, acc, builder, _ do
      {[{:"x-const", value} | acc], builder}
    end

    ignore_any_keyword()

    @impl true
    def finalize_validators([]) do
      :ignore
    end

    def finalize_validators(validators) do
      validators
    end

    @impl true
    def validate(data, [{:"x-const", value}], vctx) do
      if data == value do
        {:ok, data, vctx}
      else
        {:error, Validator.with_error(vctx, :"x-const", data, [])}
      end
    end

    @impl true
    def format_error(:"x-const", _, _data) do
      "value is not the constant"
    end
  end

  describe "context errors" do
    # Priority 900 runs after `type` validation
    test "error?/1 tells whether the previous vocabularies added errors" do
      root =
        JSV.build!(%{"type" => "integer", "x-report-errors" => true},
          vocabularies: %{"https://json-schema.org/draft/2020-12/vocab/content" => ReportErrorsVocabulary}
        )

      assert {:ok, 1} = JSV.validate(1, root)
      assert_received {:error?, false}

      assert {:error, _} = JSV.validate("not an integer", root)
      assert_received {:error?, true}
    end
  end

  describe "keywords with subschemas" do
    test "accept data rejected by a subschema with validate_detach/4, in both modes" do
      root =
        JSV.build!(%{"x-reject" => %{"type" => "integer"}},
          vocabularies: %{"https://json-schema.org/draft/2020-12/vocab/content" => RejectVocabulary}
        )

      assert {:ok, "not an integer"} = JSV.validate("not an integer", root)
      assert JSV.valid?("not an integer", root)

      assert {:error, err} = JSV.validate(1, root)
      refute JSV.valid?(1, root)

      assert %{details: [%{errors: [%{kind: :reject, message: "value must not be valid against the x-reject schema"}]}]} =
               JSV.normalize_error(err, keys: :atoms)
    end
  end

  describe "validator helpers" do
    test "validate_detach/4 appends a list of eval path segments in order" do
      root =
        JSV.build!(%{"x-nested" => %{"type" => "integer"}},
          vocabularies: %{"https://json-schema.org/draft/2020-12/vocab/content" => ListEvalPathVocabulary}
        )

      assert {:ok, 1} = JSV.validate(1, root)
      assert {:error, err} = JSV.validate("not an integer", root)

      assert %{details: [%{errors: [%{kind: :nested, details: [%{evaluationPath: "#/x-nested/inner"}]}]}]} =
               JSV.normalize_error(err)
    end

    test "reduce/4 iterates the items of a struct enumerable" do
      root =
        JSV.build!(%{"x-not-in" => ["a", "a", "b"]},
          vocabularies: %{"https://json-schema.org/draft/2020-12/vocab/content" => NotInVocabulary}
        )

      assert {:ok, "c"} = JSV.validate("c", root)
      assert {:error, %JSV.ValidationError{}} = JSV.validate("a", root)
      assert {:error, %JSV.ValidationError{}} = JSV.validate("b", root)
    end
  end

  describe "vocabulary declaration" do
    test "a vocabulary can define its own priority/0 instead of the :priority option" do
      root =
        JSV.build!(%{"x-const" => 1},
          vocabularies: %{"https://json-schema.org/draft/2020-12/vocab/content" => OwnPriorityVocabulary}
        )

      assert {:ok, 1} = JSV.validate(1, root)
      assert {:error, _} = JSV.validate(2, root)
    end

    test "an invalid :priority option fails the compilation" do
      mod = env_mod()

      assert_raise ArgumentError, fn ->
        Code.compile_quoted(
          quote do
            defmodule unquote(mod) do
              use JSV.Vocabulary, priority: "high"
            end
          end
        )
      end
    end
  end

  describe "vocabulary options" do
    test "a vocabulary given with options is enabled for the other vocabularies" do
      root =
        JSV.build!(
          %{"$schema": "https://json-schema.org/draft/2020-12/schema", contains: %{type: :integer}, minContains: 2},
          vocabularies: %{
            "https://json-schema.org/draft/2020-12/vocab/validation" => {JSV.Vocabulary.V202012.Validation, []}
          }
        )

      assert {:error, _} = JSV.validate([1, "a"], root)
      assert {:ok, [1, 2]} = JSV.validate([1, 2], root)
    end
  end

  describe "custom implemenations" do
    test "can be remapped" do
      # We have a schema with the `type` keyword

      # The meta schema https://json-schema.org/draft/2020-12/schema uses
      # https://json-schema.org/draft/2020-12/vocab/validation to validate types.

      schema = %{
        "$schema": "https://json-schema.org/draft/2020-12/schema",
        type: :integer
      }

      # We will define a vocabulary that consumes the `type` keyword but allows
      # numeric strings to be valid.

      custom =
        JSV.Vocabulary
        |> mock_for()
        |> expect(:priority, fn -> 50 end)
        |> expect(:init_validators, fn [some_opt: 123] -> :some_state end)
        # priority is 50 so very high (lower figure is is higher priority) so we
        # will be called with both keywords
        |> expect(:handle_keyword, 2, fn
          {"type", "integer"}, :some_state, builder, _schema -> {:some_new_state, builder}
          {"$schema", _}, _state, _builder, _schema -> :ignore
        end)
        |> expect(:finalize_validators, fn :some_new_state -> :some_final_state end)

      # We should be able to build

      root =
        JSV.build!(schema,
          vocabularies: %{
            "https://json-schema.org/draft/2020-12/vocab/validation" => {custom, [some_opt: 123]}
          }
        )

      # Now the data will be validated according to our implementation that
      # accepts numerical strings.

      expect(custom, :validate, 2, fn data, :some_final_state = _collection, context ->
        case Integer.parse(data) do
          {int, ""} -> {:ok, int, context}
          _ -> {:error, Validator.__with_error__(custom, context, :type, data, cause: :non_numerical)}
        end
      end)

      # With a numerical string everything is fine
      assert {:ok, 1234} = JSV.validate("1234", root)

      # With a non-numerical value we should have an error
      assert {:error, err} = JSV.validate("not numerical", root)

      # And our module should be called to format the error
      expect(custom, :format_error, fn :type = _kind, %{cause: :non_numerical}, "not numerical" ->
        "returned string for error"
      end)

      assert %{
               valid: false,
               details: [
                 %{
                   errors: [%{message: "returned string for error", kind: :type}],
                   valid: false
                 }
               ]
             } = JSV.normalize_error(err, keys: :atoms)
    end

    test "can define their own error levels" do
      custom =
        JSV.Vocabulary
        |> mock_for()
        |> expect(:priority, fn -> 50 end)
        |> expect(:init_validators, fn [] -> :some_state end)
        |> expect(:handle_keyword, 2, fn
          {"type", "integer"}, :some_state, builder, _schema -> {:some_new_state, builder}
          {"$schema", _}, _state, _builder, _schema -> :ignore
        end)
        |> expect(:finalize_validators, fn :some_new_state -> :some_final_state end)

      root =
        JSV.build!(%{"$schema": "https://json-schema.org/draft/2020-12/schema", type: :integer},
          vocabularies: %{"https://json-schema.org/draft/2020-12/vocab/validation" => {custom, []}}
        )

      expect(custom, :validate, fn data, :some_final_state, context ->
        {:error, Validator.__with_error__(custom, context, :type, data, [])}
      end)

      assert {:error, err} = JSV.validate("nope", root)

      expect(custom, :format_error, 3, fn :type, %{}, "nope" ->
        %{message: "custom level", level: 7}
      end)

      assert %{details: [%{errors: [%{message: "custom level"}]}]} = JSV.normalize_error(err, min_error_level: 7)
      assert %{details: []} = JSV.normalize_error(err, min_error_level: 8)
      assert %{details: [%{errors: [%{message: "custom level"}]}]} = JSV.normalize_error(err)
    end

    test "can return error context" do
      custom =
        JSV.Vocabulary
        |> mock_for()
        |> expect(:priority, fn -> 50 end)
        |> expect(:init_validators, fn [] -> :some_state end)
        |> expect(:handle_keyword, 2, fn
          {"type", "integer"}, :some_state, builder, _schema -> {:some_new_state, builder}
          {"$schema", _}, _state, _builder, _schema -> :ignore
        end)
        |> expect(:finalize_validators, fn :some_new_state -> :some_final_state end)

      root =
        JSV.build!(%{"$schema": "https://json-schema.org/draft/2020-12/schema", type: :integer},
          vocabularies: %{"https://json-schema.org/draft/2020-12/vocab/validation" => {custom, []}}
        )

      expect(custom, :validate, fn data, :some_final_state, context ->
        {:error, Validator.__with_error__(custom, context, :type, data, [])}
      end)

      assert {:error, err} = JSV.validate("nope", root)

      expect(custom, :format_error, 2, fn :type, %{}, "nope" ->
        %{message: "with context", ctx: %{expected: :integer}}
      end)

      assert %{details: [%{errors: [%{message: "with context", ctx: %{expected: :integer}}]}]} =
               JSV.normalize_error(err)

      assert %{"details" => [%{"errors" => [%{"message" => "with context", "ctx" => %{"expected" => "integer"}}]}]} =
               JSV.normalize_error(err, keys: :strings)

      expect(custom, :format_error, fn :type, %{}, "nope" ->
        %{message: "with context", ctx: [expected: :integer]}
      end)

      assert_raise RuntimeError, ~r/invalid format_error value for key :ctx/, fn -> JSV.normalize_error(err) end
    end

    test "an error keeps no details when min_error_level drops all of them" do
      custom = mock_for(JSV.Vocabulary)
      root = build_with_type_vocabulary(custom, %{anyOf: [%{type: :integer}]})

      stub(custom, :validate, fn data, [type: _], vctx ->
        {:error, Validator.__with_error__(custom, vctx, :type, data, [])}
      end)

      stub(custom, :format_error, fn :type, _, _ -> %{message: "low level", level: 1} end)

      assert {:error, err} = JSV.validate("nope", root)

      assert %{details: [%{errors: [%{kind: :anyOf, details: [_ | _]}]}]} = JSV.normalize_error(err)

      assert %{details: [%{errors: [%{kind: :anyOf} = any_of]}]} = JSV.normalize_error(err, min_error_level: 5)
      refute Map.has_key?(any_of, :details)
    end

    test "unknown keys returned by format_error are ignored with a warning" do
      custom = mock_for(JSV.Vocabulary)
      root = build_with_type_vocabulary(custom, %{type: :integer})

      stub(custom, :validate, fn data, [type: _], vctx ->
        {:error, Validator.__with_error__(custom, vctx, :type, data, [])}
      end)

      stub(custom, :format_error, fn :type, _, _ -> %{message: "with unknown key", unknown_key: 1} end)

      assert {:error, err} = JSV.validate("nope", root)

      warning =
        ExUnit.CaptureIO.capture_io(:stderr, fn ->
          assert %{details: [%{errors: [%{message: "with unknown key"} = error]}]} = JSV.normalize_error(err)
          refute Map.has_key?(error, :unknown_key)
        end)

      assert warning =~ ":unknown_key"
    end

    test "can return valid annotations of subschemas" do
      custom =
        JSV.Vocabulary
        |> mock_for()
        |> stub(:priority, fn -> 50 end)
        |> stub(:init_validators, fn [] -> [] end)
        |> stub(:handle_keyword, fn
          {"x-sub", raw}, acc, builder, _ -> JSV.Vocabulary.take_sub(:"x-sub", raw, acc, builder)
          _, _, _, _ -> :ignore
        end)
        |> stub(:finalize_validators, fn
          [] -> :ignore
          acc -> acc
        end)

      root =
        JSV.build!(%{"$schema": "https://json-schema.org/draft/2020-12/schema", "x-sub": %{type: :string}},
          vocabularies: %{"https://json-schema.org/draft/2020-12/vocab/validation" => {custom, []}}
        )

      stub(custom, :validate, fn data, [{:"x-sub", sub}], vctx ->
        {:error, Validator.__with_error__(custom, vctx, :sub, data, annot: JSV.ErrorFormatter.valid_annot(sub, vctx))}
      end)

      stub(custom, :format_error, fn :sub, %{annot: annot}, _ -> %{message: "sub was valid", annots: [annot]} end)

      assert {:error, err} = JSV.validate("nope", root)

      assert %{details: [%{errors: [%{details: [%{valid: true, schemaLocation: "#/x-sub"}]}]}]} =
               JSV.normalize_error(err)
    end
  end

  defp build_with_type_vocabulary(custom, schema) do
    custom
    |> stub(:priority, fn -> 50 end)
    |> stub(:init_validators, fn [] -> [] end)
    |> stub(:handle_keyword, fn
      {"type", type}, acc, builder, _ -> {[{:type, type} | acc], builder}
      _, _, _, _ -> :ignore
    end)
    |> stub(:finalize_validators, fn
      [] -> :ignore
      acc -> acc
    end)

    JSV.build!(Map.put(schema, :"$schema", "https://json-schema.org/draft/2020-12/schema"),
      vocabularies: %{"https://json-schema.org/draft/2020-12/vocab/validation" => {custom, []}}
    )
  end
end
