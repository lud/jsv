defmodule JSV.Normalizer do
  alias JSV.Helpers.Traverse

  @moduledoc """
  A Normalizer for JSON data structures.
  """

  @type json_decoded_form ::
          %{optional(String.t()) => json_decoded_form}
          | [json_decoded_form]
          | String.t()
          | number()
          | true
          | false
          | nil

  @doc """
  Returns the given term in a JSON-decoded form without general atoms or
  structs.

  See `normalize/3` for details and options.

  ### Examples


      iex> JSV.Normalizer.normalize(%{name: :joe})
      %{"name" => "joe"}

      iex> JSV.Normalizer.normalize(%{"name" => :joe})
      %{"name" => "joe"}

      iex> JSV.Normalizer.normalize(%{"name" => "joe"})
      %{"name" => "joe"}

      iex> JSV.Normalizer.normalize(%{true: false})
      %{"true" => false}

      iex> JSV.Normalizer.normalize(%{specials: [true, false, nil]})
      %{"specials" => [true, false, nil]}

  This function is also used internally to normalize schemas.

      iex> JSV.Normalizer.normalize(%JSV.Schema{title: nil, properties: nil})
      %{}

      iex> JSV.Normalizer.normalize(%JSV.Schema{type: :integer})
      %{"type" => "integer"}

      iex> JSV.Normalizer.normalize(%JSV.Schema{title: :"My Schema"})
      %{"title" => "My Schema"}

  Other structs must implement the `JSV.Normalizer.Normalize` protocol.

      iex> defimpl JSV.Normalizer.Normalize, for: Range do
      iex>   def normalize(range), do: Map.from_struct(range)
      iex> end
      iex> JSV.Normalizer.normalize(1..10)
      %{"first" => 1, "last" => 10, "step" => 1}
  """
  @spec normalize(term, keyword) :: json_decoded_form
  def normalize(term, opts \\ []) do
    {normalized, _acc} = normalize(term, [], opts)
    normalized
  end

  @doc """
  Returns the given term in a JSON-decoded form without general atoms or structs
  with an accumulator.

  ### What is "JSON-decoded" form?

  By that we mean that the returned data could have been returned by
  `JSON.decode!/1`:

  * Only maps, lists, strings, numbers and atoms.
  * Structs must implement the `JSV.Normalizer.Normalize` protocol.
  * `true`, `false` and `nil` will be kept as-is in all places except for map
    keys.
  * `true`, `false` and `nil` as map keys will be converted to string.
  * Other atoms as values will be passed to the `:on_general_atom` callback (see
    options).
  * Map keys must only be atoms, strings or numbers and will be converted to
    strings.

  ### Options

  * `:on_general_atom` - A function `(atom, context, acc) -> {value, acc}`
    called for each atom found as a value, other than `true`, `false` and
    `nil`. It returns the JSON-decoded value replacing the atom, and the new
    accumulator. Defaults to `default_on_general_atom/3`.
  * `:context` - The context of the root value. Defaults to `nil`.
  * `:descend` - A function `(parent_context, key, value) -> context` returning
    the context of a value found under `key` in a map. It receives the key and
    the value as given, before they are normalized. List items keep the context
    of their list. Defaults to returning the parent context.

  The context lets `:on_general_atom` handle an atom according to where it is
  found. `JSV.Schema.normalize/2` uses it to tell schemas from data, with
  `JSV.Schema.descend_context/3`.

  ### Examples

  The callback below collects the atoms it finds in the accumulator.

      iex> on_general_atom = fn atom, _context, acc ->
      ...>   {"found:\#{atom}", [atom|acc]}
      ...> end
      iex> opts = [on_general_atom: on_general_atom]
      iex> acc_in = []
      iex> JSV.Normalizer.normalize(%{an_atom: SomeAtom, a_string: "hello"}, acc_in, opts)
      {%{"an_atom" => "found:Elixir.SomeAtom", "a_string" => "hello"}, [SomeAtom]}

  With a context, the callback here uppercases the atoms found under a `codes`
  key, at any depth below it.

      iex> descend = fn
      ...>   _context, :codes, _value -> :code
      ...>   context, _key, _value -> context
      ...> end
      iex> on_general_atom = fn
      ...>   atom, :code, acc -> {atom |> Atom.to_string() |> String.upcase(), acc}
      ...>   atom, _context, acc -> {Atom.to_string(atom), acc}
      ...> end
      iex> opts = [context: :root, descend: descend, on_general_atom: on_general_atom]
      iex> JSV.Normalizer.normalize(%{name: :joe, codes: [:abc, :def]}, nil, opts)
      {%{"name" => "joe", "codes" => ["ABC", "DEF"]}, nil}
  """
  @spec normalize(term, term, keyword) :: {json_decoded_form, term}
  def normalize(term, acc_in, opts) when is_list(opts) do
    on_general_atom =
      case Keyword.fetch(opts, :on_general_atom) do
        {:ok, f} when is_function(f, 3) -> f
        :error -> &default_on_general_atom/3
      end

    context = Keyword.get(opts, :context)

    descend =
      case Keyword.fetch(opts, :descend) do
        {:ok, f} when is_function(f, 3) -> f
        :error -> fn context, _key, _value -> context end
      end

    Traverse.postwalk(term, acc_in, context, descend, fn
      {:val, v}, _context, acc when is_binary(v) when is_list(v) when is_map(v) when is_number(v) ->
        {v, acc}

      {:val, v}, _context, acc when v in [true, false, nil] ->
        {v, acc}

      {:val, v}, context, acc when is_atom(v) ->
        on_general_atom.(v, context, acc)

      {:val, other}, _context, _acc ->
        raise ArgumentError, "invalid value in JSON data: #{inspect(other)}"

      {:key, k}, _context, acc when is_binary(k) ->
        {k, acc}

      {:key, k}, _context, acc when is_atom(k) ->
        {Atom.to_string(k), acc}

      {:key, k}, _context, acc when is_number(k) ->
        {to_string(k), acc}

      {:key, other}, _context, _acc ->
        raise ArgumentError, "invalid key in JSON data: #{inspect(other)}"

      {:struct, %_{} = struct, cont}, _context, acc ->
        cont.(JSV.Normalizer.Normalize.normalize(struct), acc)
    end)
  end

  @doc """
  Default implementation for the `:on_general_atom` option of `normalize/2` and
  `normalize/3`. Transforms atoms to strings, whatever their context.
  """
  @spec default_on_general_atom(atom, term, term) :: {String.t(), term}
  def default_on_general_atom(atom, _context, acc) do
    {Atom.to_string(atom), acc}
  end
end
