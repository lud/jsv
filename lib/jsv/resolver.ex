defmodule JSV.Resolver do
  alias JSV.Helpers.EnumExt
  alias JSV.Key
  alias JSV.Ref
  alias JSV.RNS
  alias JSV.Schema

  @draft7_core_vocabulary "https://json-schema.org/draft-07/--fallback--vocab/core"

  @moduledoc """
  A behaviour describing the implementation of a [guides/build/custom resolver.
  Resolves remote resources when building a JSON schema.
  """

  defmodule Resolved do
    @moduledoc """
    Metadata gathered from a remote schema or a sub-schema.
    """

    # TODO(Draft7-removal) drop parent_ns once we do not support draft-7
    @enforce_keys [:raw, :meta, :vocabularies, :ns, :parent_ns, :rev_path]
    defstruct @enforce_keys

    @type t :: %__MODULE__{
            raw: JSV.normal_schema(),
            meta: binary,
            vocabularies: term,
            ns: binary,
            parent_ns: binary
          }
  end

  defmodule Descriptor do
    @enforce_keys [:raw, :meta, :aliases, :ns, :parent_ns, :rev_path]
    defstruct @enforce_keys
    @moduledoc false
  end

  @doc """
  Receives an URI and the options passed in the resolver tuple to `JSV.build/2`
  and returns a result tuple for a raw JSON schema map.

  Returning boolean schemas from resolvers is not supported. You may wrap the
  boolean value in a `$defs` or any other pointer as a workaround.

  Schemas will be normalized using `JSV.Schema.normalize/1`. If the resolver
  returns schema that are already in JSON-decoded form (like a response body
  from an HTTP call) without atoms, module names or structs, the resolver
  implementation can return `{:normal, map}` instead to skip the normalization.
  """
  @callback resolve(uri :: String.t(), opts :: term) :: {:ok, map} | {:normal, map} | {:error, term}

  @derive {Inspect, Application.compile_env(:jsv, :resolver_inspect_derive, except: [:fetch_cache])}
  defstruct chain: [],
            default_meta: nil,
            # fetch_cache is a local cache for the resolver instance. Actual
            # caching of remote resources should be done in each resolver
            # implementation.
            fetch_cache: %{},
            resolved: %{},
            warnings: []

  @opaque t :: %__MODULE__{}
  @type resolvable :: Key.ns() | Key.pointer() | Ref.t()

  # Whether the $id of a schema starts a new schema resource. A fragment-only
  # $id does not: it leaves the schema in the resource that contains it. Nor does
  # a value that is not a string, as found in a map of properties or in free data
  # under an unknown keyword.
  @doc false
  @spec starts_resource?(term) :: boolean
  def starts_resource?(%{"$id" => "#" <> _}) do
    false
  end

  def starts_resource?(%{"$id" => id}) when is_binary(id) do
    true
  end

  def starts_resource?(_) do
    false
  end

  @doc """
  Returns a new resolver, with the given behaviour implementations, and a
  default meta-schema URL to use with schemas that do not declare a `$schema`
  property.
  """
  @spec chain_of([{module, term}], binary) :: t
  def chain_of([_ | _] = resolvers, default_meta) do
    %__MODULE__{chain: resolvers, default_meta: default_meta}
  end

  @doc false
  @spec put_cached(t, binary | :root, JSV.normal_schema()) :: {:ok, t} | {:error, {:key_exists, term}}
  def put_cached(%__MODULE__{} = rsv, ext_id, raw_schema)
      when is_map(raw_schema) and (is_binary(ext_id) or :root == ext_id) do
    case rsv.fetch_cache do
      %{^ext_id => _} -> {:error, {:key_exists, ext_id}}
      fetch_cache -> {:ok, %{rsv | fetch_cache: Map.put(fetch_cache, ext_id, raw_schema)}}
    end
  end

  @doc false
  @spec take_warnings(t) :: {[JSV.Warnings.warning()], t}
  def take_warnings(%__MODULE__{warnings: warnings} = rsv) do
    {:lists.reverse(warnings), %{rsv | warnings: []}}
  end

  @doc """
  Fetches the remote resource into the internal resolver cache and returns a new
  resolver with that updated cache.
  """
  @spec resolve(t, resolvable) :: {:ok, t} | {:error, term}
  def resolve(rsv, resolvable) do
    case check_resolved(rsv, resolvable) do
      :unresolved -> do_resolve(rsv, resolvable)
      :already_resolved -> {:ok, rsv}
    end
  end

  defp do_resolve(rsv, resolvable) do
    with {:ok, raw_schema, rsv} <- ensure_fetched(rsv, resolvable),
         {:ok, identified_schemas, rsv} <- scan_schema(rsv, raw_schema, external_id(resolvable)),
         {:ok, cache_entries} <- create_cache_entries(identified_schemas) do
      insert_cache_entries(rsv, cache_entries)
    else
      {:error, _} = err -> err
    end
  end

  defp external_id(:root) do
    :root
  end

  defp external_id(ns) when is_binary(ns) do
    ns
  end

  defp external_id(%Ref{ns: ns}) do
    ns
  end

  # Fetches the meta-schema and returns the draft whose scanning rules apply to
  # the resources that use it, as told by its core vocabulary.
  defp resolve_meta(rsv, meta) do
    with {:ok, rsv} <- ensure_meta_resolved(rsv, meta),
         {:ok, vocabularies} <- fetch_vocabulary(rsv, meta) do
      case vocabularies do
        %{@draft7_core_vocabulary => _} -> {:ok, :draft7, rsv}
        _ -> {:ok, :draft2020, rsv}
      end
    end
  end

  defp ensure_meta_resolved(rsv, meta) do
    with :unresolved <- check_resolved(rsv, {:meta, meta}),
         {:ok, raw_schema, rsv} <- ensure_fetched(rsv, meta),
         {:ok, cache_entry} <- create_meta_entry(raw_schema, meta) do
      insert_cache_entries(rsv, [{{:meta, meta}, cache_entry}])
    else
      :already_resolved -> {:ok, rsv}
      {:error, _} = err -> err
    end
  end

  defp check_resolved(rsv, id) when is_binary(id) or :root == id do
    case rsv do
      %{resolved: %{^id => _}} -> :already_resolved
      _ -> :unresolved
    end
  end

  defp check_resolved(rsv, {:meta, id}) when is_binary(id) do
    case rsv do
      %{resolved: %{{:meta, ^id} => _}} -> :already_resolved
      _ -> :unresolved
    end
  end

  defp check_resolved(rsv, %Ref{ns: ns}) do
    check_resolved(rsv, ns)
  end

  # Extract all $ids and anchors. We receive the top schema.
  #
  # Each schema resource is scanned with the rules of its own meta-schema. The
  # `scope` carries what a subschema inherits from the resource containing it.
  #
  # The top schema differs from a subschema in three ways: it is a resource even
  # without an `$id`, it is addressable both by its `$id` and by the external id
  # it was fetched with, and it has no parent namespace.
  defp scan_schema(rsv, top_schema, external_id) when not is_nil(external_id) do
    # If no metaschema is defined we use the default draft as a fallback. We
    # normalize it because many schemas use
    # "http://json-schema.org/draft-07/schema#" with a trailing "#".
    meta = normalize_meta(Map.get(top_schema, "$schema", rsv.default_meta))

    with {:ok, draft, rsv} <- resolve_meta(rsv, meta),
         {:ok, id, id_anchor} <- split_id(Map.get(top_schema, "$id"), draft),
         {:ok, anchor_names, dynamic_anchor} <- extract_anchors(top_schema, draft, id_anchor) do
      # For self references that target "#" or "#some/path" in the document, when
      # the document does not have an id, we will force it (the external id).
      ns = id || external_id
      nss = [id, external_id] |> Enum.reject(&is_nil/1) |> Enum.uniq()

      descriptor = %Descriptor{
        raw: top_schema,
        meta: meta,
        # The schema is findable by its $id and/or external id, plus its anchors.
        aliases: nss ++ anchor_keys(nss, anchor_names, dynamic_anchor),
        ns: ns,
        parent_ns: nil,
        rev_path: [external_id]
      }

      scope = %{ns: ns, nss: nss, meta: meta, draft: draft}

      with {:ok, {descriptors, rsv}} <- scan_schema_pairs(top_schema, scope, [ns], {[descriptor], rsv}) do
        {:ok, descriptors, rsv}
      end
    end
  end

  # Splits an `$id` into its base URI (used as a namespace) and an optional
  # anchor carried by a plain-name fragment.
  #
  # JSON Schema draft 7 lets `$id` be a bare plain-name fragment ("#foo") to
  # define a location-independent identifier, _i.e._ an anchor (the spec requires
  # such an id to begin with "#"). Later drafts moved that to `$anchor` and
  # forbid non-empty fragments in `$id`.
  #
  # - no fragment              id is the base URI
  # - empty fragment ("#")     trimmed
  # - bare plain-name fragment an anchor in draft 7, invalid in later drafts
  # - fragment + base URI      invalid (several ids would share one namespace)
  # - JSON pointer fragment    invalid
  defp split_id(empty, _draft) when empty in [nil, "#"] do
    {:ok, nil, nil}
  end

  defp split_id("#/" <> _ = id, _draft) do
    {:error, {:invalid_id_fragment, id}}
  end

  defp split_id("#" <> anchor, :draft7) do
    {:ok, nil, anchor}
  end

  defp split_id("#" <> _ = id, :draft2020) do
    {:error, {:invalid_id_fragment, id}}
  end

  defp split_id(id, _draft) when is_binary(id) do
    case URI.parse(id) do
      %{fragment: nil} -> {:ok, id, nil}
      %{fragment: ""} = uri -> {:ok, URI.to_string(%{uri | fragment: nil}), nil}
      _ -> {:error, {:invalid_id_fragment, id}}
    end
  end

  defp split_id(id, _draft) do
    {:error, {:invalid_id, id}}
  end

  # Returns the names that a schema defines, according to its draft. Only draft 7
  # has names given by the $id.
  defp extract_anchors(_schema, :draft7, id_anchor) do
    {:ok, List.wrap(id_anchor), nil}
  end

  defp extract_anchors(schema, :draft2020, nil) do
    anchor = Map.get(schema, "$anchor")
    dynamic_anchor = Map.get(schema, "$dynamicAnchor")

    with :ok <- validate_anchor(anchor, "$anchor"),
         :ok <- validate_anchor(dynamic_anchor, "$dynamicAnchor") do
      {:ok, List.wrap(anchor), dynamic_anchor}
    end
  end

  # Builds the resolution keys for the anchors a schema defines: regular anchors
  # (from `$anchor` or a plain-name `$id` fragment) and a `$dynamicAnchor`, each
  # addressable in every namespace the schema is known under. A dynamic anchor
  # is also addressable as a regular anchor.
  defp anchor_keys(nss, anchor_names, dynamic_anchor) do
    anchors =
      for new_ns <- nss, a <- anchor_names do
        Key.for_anchor(new_ns, a)
      end

    dynamic_anchors =
      case dynamic_anchor do
        nil -> []
        da -> Enum.flat_map(nss, &[Key.for_dynamic_anchor(&1, da), Key.for_anchor(&1, da)])
      end

    anchors ++ dynamic_anchors
  end

  # Skip descriptor if schema has no identifier ($id/$anchor)
  defp cons_descriptor(%Descriptor{aliases: []}, acc) do
    acc
  end

  defp cons_descriptor(descriptor, acc) do
    [descriptor | acc]
  end

  defp scan_subschema(raw_schema, scope, path, acc) when is_map(raw_schema) do
    with {:ok, id_aliases, sub_scope, {descriptors, rsv}} <- enter_resource(raw_schema, scope, acc),
         {:ok, _id, id_anchor} <- split_id(Map.get(raw_schema, "$id"), sub_scope.draft),
         {:ok, anchor_names, dynamic_anchor} <- extract_anchors(raw_schema, sub_scope.draft, id_anchor) do
      descriptor = %Descriptor{
        raw: raw_schema,
        meta: sub_scope.meta,
        aliases: id_aliases ++ anchor_keys(sub_scope.nss, anchor_names, dynamic_anchor),
        ns: sub_scope.ns,
        parent_ns: scope.ns,
        rev_path: path
      }

      scan_schema_pairs(raw_schema, sub_scope, path, {cons_descriptor(descriptor, descriptors), rsv})
    end
  end

  defp scan_subschema(scalar, _scope, _path, acc)
       when is_binary(scalar)
       when is_atom(scalar)
       when is_number(scalar) do
    {:ok, acc}
  end

  defp scan_subschema(list, scope, path, acc) when is_list(list) do
    list
    |> Enum.with_index()
    |> EnumExt.reduce_ok(acc, fn {item, index}, acc ->
      scan_subschema(item, scope, [index | path], acc)
    end)
  end

  # A new resource discards the current namespaces, as the sibling or nested
  # anchors will now only relate to its id, and its own $schema applies.
  # Otherwise the subschema belongs to the current resource.
  defp enter_resource(raw_schema, scope, {descriptors, rsv} = acc) do
    with true <- starts_resource?(raw_schema),
         {:ok, full_id} <- merge_id(scope.ns, raw_schema["$id"]) do
      meta = normalize_meta(Map.get(raw_schema, "$schema", scope.meta))

      with {:ok, draft, rsv} <- resolve_meta(rsv, meta) do
        {:ok, [full_id], %{ns: full_id, nss: [full_id], meta: meta, draft: draft}, {descriptors, rsv}}
      end
    else
      _ -> {:ok, [], scope, acc}
    end
  end

  defp validate_anchor(anchor, keyword) do
    case anchor do
      nil -> :ok
      anchor when is_binary(anchor) -> :ok
      other -> {:error, {:invalid_anchor, keyword, other}}
    end
  end

  defp scan_schema_pairs(schema, scope, path, acc) do
    EnumExt.reduce_ok(schema, acc, fn {k, v}, acc ->
      case Schema.descend_context(:schema, k, v) do
        :schema -> scan_subschema(v, scope, [k | path], acc)
        :schema_map -> scan_generic_map(v, scope, [k | path], acc)
        :data -> {:ok, acc}
      end
    end)
  end

  defp scan_generic_map(map, scope, path, acc) do
    EnumExt.reduce_ok(map, acc, fn {name, subschema}, acc ->
      scan_subschema(subschema, scope, [name | path], acc)
    end)
  end

  defp create_cache_entries(identified_schemas) do
    {:ok, Enum.flat_map(identified_schemas, &to_cache_entries/1)}
  end

  defp to_cache_entries(descriptor) do
    %Descriptor{aliases: aliases, meta: meta, raw: raw, ns: ns, parent_ns: parent_ns, rev_path: rev_path} = descriptor

    resolved =
      %Resolved{meta: meta, raw: raw, ns: ns, parent_ns: parent_ns, vocabularies: nil, rev_path: rev_path}

    case aliases do
      [single] -> [{single, resolved}]
      [first | aliases] -> [{first, resolved} | Enum.map(aliases, &{&1, {:alias_of, first}})]
    end
  end

  defp insert_cache_entries(rsv, entries) do
    %__MODULE__{resolved: cache} = rsv

    cache_result =
      EnumExt.reduce_ok(entries, cache, fn {k, resolved}, cache ->
        case cache do
          %{^k => existing} ->
            # Allow a duplicate resolution that is the exact same value as the
            # preexisting copy. This allows a root schema with an $id to reference
            # itself with an external id such as `jsv:module:MODULE`.
            check_duplicated_cache_entry(k, resolved, existing, cache)

          _ ->
            {:ok, Map.put(cache, k, resolved)}
        end
      end)

    with {:ok, cache} <- cache_result do
      {:ok, %{rsv | resolved: cache}}
    end
  end

  defp check_duplicated_cache_entry(k, resolved, existing, cache) do
    case {resolved, existing} do
      {%Resolved{raw: same}, %Resolved{raw: same}} -> {:ok, cache}
      _ -> {:error, {:duplicate_resolution, k}}
    end
  end

  defp create_meta_entry(raw_schema, ext_id) when not is_struct(raw_schema) do
    case fetch_vocabulary_from_raw(raw_schema, ext_id) do
      {:ok, vocabulary} ->
        # Meta entries are only identified by they external URL so the :ns and
        # :raw value should not be used anywhere. We will just put :__meta__ in
        # here so it's easier to debug.
        resolved = %Resolved{
          vocabularies: vocabulary,
          meta: nil,
          ns: :__meta__,
          parent_ns: nil,
          raw: :__meta__,
          rev_path: [ext_id]
        }

        {:ok, resolved}

      :error ->
        {:error, {:undefined_vocabulary, ext_id}}
    end
  end

  defp fetch_vocabulary_from_raw(raw_schema, ext_id) do
    case Map.fetch(raw_schema, "$vocabulary") do
      {:ok, vocab} when is_map(vocab) -> {:ok, vocab}
      :error -> vocabulary_fallback(ext_id)
    end
  end

  defp vocabulary_fallback("http://json-schema.org/draft-07/schema") do
    vocab = %{
      "https://json-schema.org/draft-07/--fallback--vocab/core" => true,
      "https://json-schema.org/draft-07/--fallback--vocab/validation" => true,
      "https://json-schema.org/draft-07/--fallback--vocab/applicator" => true,
      "https://json-schema.org/draft-07/--fallback--vocab/content" => true,
      "https://json-schema.org/draft-07/--fallback--vocab/format-annotation" => true,
      "https://json-schema.org/draft-07/--fallback--vocab/meta-data" => true

      # We do not declare format assertion to have the same behaviour as 2020-12
      # "https://json-schema.org/draft-07/--fallback--vocab/format-assertion" => true,
    }

    {:ok, vocab}
  end

  defp vocabulary_fallback(_) do
    :error
  end

  defp ensure_fetched(rsv, fetchable) do
    with :unfetched <- check_fetched(rsv, fetchable),
         {:ok, ext_id, raw_schema, warnings} <- fetch_raw_schema(rsv, fetchable),
         {:ok, rsv} <- put_cached(rsv, ext_id, raw_schema) do
      {:ok, raw_schema, %{rsv | warnings: :lists.reverse(warnings, rsv.warnings)}}
    else
      {:already_fetched, raw_schema} -> {:ok, raw_schema, rsv}
      {:error, _} = err -> err
    end
  end

  defp check_fetched(rsv, %Ref{ns: ns}) do
    check_fetched(rsv, ns)
  end

  defp check_fetched(rsv, id) when is_binary(id) when :root == id do
    case rsv do
      %{fetch_cache: %{^id => fetched}} -> {:already_fetched, fetched}
      _ -> :unfetched
    end
  end

  @spec fetch_raw_schema(t, binary | Ref.t()) ::
          {:ok, binary, JSV.normal_schema(), [JSV.Warnings.warning()]} | {:error, term}
  defp fetch_raw_schema(rsv, url) when is_binary(url) do
    call_chain(rsv.chain, url)
  end

  defp fetch_raw_schema(rsv, %Ref{ns: ns}) do
    fetch_raw_schema(rsv, ns)
  end

  defp call_chain(chain, url) do
    call_chain(chain, url, _err_acc = [])
  end

  defp call_chain([{module, opts} | chain], url, err_acc) do
    case module.resolve(url, opts) do
      {:ok, resolved} when is_map(resolved) ->
        {normal, warnings} = normalize_resolved(resolved)
        {:ok, url, normal, warnings}

      {:normal, resolved} when is_map(resolved) ->
        {:ok, url, resolved, []}

      {:error, reason} ->
        call_chain(chain, url, [{module, reason} | err_acc])

      other ->
        raise "invalid return from #{inspect(module)}.resolve/2, expected {:ok, map} or {:error, reason}, got: #{inspect(other)}"
    end
  end

  defp call_chain([], _url, err_acc) do
    {:error, {:resolver_error, :lists.reverse(err_acc)}}
  end

  defp normalize_resolved(map) when is_map(map) do
    JSV.Schema.normalize(map, warnings: :return)
  end

  defp merge_id(parent, child) do
    RNS.derive(parent, child)
  end

  # Removes the fragment from the given URL.
  defp normalize_meta(meta) when is_binary(meta) do
    case URI.parse(meta) do
      %{fragment: nil} -> meta
      uri -> URI.to_string(%{uri | fragment: nil})
    end
  end

  defp normalize_meta(other) do
    raise ArgumentError, "expected $schema to be a string, got: #{inspect(other)}"
  end

  @doc """
  Returns the $vocabulary property of a schema identified by its namespace.

  The schema must have been resolved previously as a meta-schema (_i.e._ found
  in an $schema property of a resolved schema).
  """
  @spec fetch_vocabulary(t, binary) :: {:ok, %{optional(binary) => boolean}} | {:error, term}
  def fetch_vocabulary(rsv, meta) do
    case fetch_resolved(rsv, {:meta, meta}) do
      {:ok, %Resolved{vocabularies: vocabularies}} -> {:ok, vocabularies}
      {:error, _} = err -> err
    end
  end

  @doc """
  Returns the raw schema identified by the given key if was previously resolved.
  """
  @spec fetch_resolved(t(), resolvable | {:meta, resolvable}) ::
          {:ok, Resolved.t() | {:alias_of, Key.t()}} | {:error, term}
  def fetch_resolved(rsv, {:pointer, _, _} = pointer) do
    fetch_pointer(rsv.resolved, pointer)
  end

  def fetch_resolved(rsv, key) do
    fetch_local(rsv.resolved, key)
  end

  defp fetch_pointer(cache, {:pointer, ns, docpath}) do
    with {:ok, %Resolved{raw: raw, ns: ns, parent_ns: parent_ns, rev_path: rev_path}} <-
           fetch_local(cache, ns, :dealias),
         {:ok, [sub | _] = parent_chain} <- fetch_docpath(raw, docpath),
         :ok <- check_pointed_schema(sub, docpath),
         {:ok, ns, parent_ns} <- derive_docpath_ns(parent_chain, ns, parent_ns),
         # The pointed schema uses the meta-schema of the innermost resource
         # containing it.
         {:ok, %Resolved{meta: meta}} <- fetch_local(cache, ns, :dealias) do
      {:ok,
       %Resolved{
         raw: sub,
         meta: meta,
         vocabularies: nil,
         ns: ns,
         parent_ns: parent_ns,
         rev_path: :lists.reverse(docpath, rev_path)
       }}
    else
      {:error, _} = err -> err
    end
  end

  # A JSON pointer can target any value in a schema document, but only actual
  # schemas (maps and booleans) can be resolved as schemas.
  defp check_pointed_schema(sub, _docpath) when is_map(sub) when is_boolean(sub) do
    :ok
  end

  defp check_pointed_schema(sub, docpath) do
    {:error, {:invalid_sub_schema, docpath, sub}}
  end

  defp fetch_local(cache, key, aliases \\ nil) do
    case Map.fetch(cache, key) do
      {:ok, {:alias_of, key}} when aliases == :dealias -> fetch_local(cache, key)
      {:ok, {:alias_of, key}} -> {:ok, {:alias_of, key}}
      {:ok, cached} -> {:ok, cached}
      :error -> {:error, {:unresolved, key}}
    end
  end

  defp fetch_docpath(raw_schema, docpath) do
    case do_fetch_docpath(raw_schema, docpath, []) do
      {:ok, sub} -> {:ok, sub}
      {:error, reason} -> {:error, {:invalid_docpath, docpath, raw_schema, reason}}
    end
  end

  # When fetching a docpath we will create a list of all parents up to the
  # fetched subschema. The top parent is the last item in the list, the fetched
  # subschema is the head.
  #
  # TODO(Draft7-removal) This is to support Draft 7 to define the correct NS for
  # the subschema. We can remove that list building once Draft 7 is not
  # supported anymore.
  defp do_fetch_docpath(list, [h | t], parents) when is_list(list) and is_integer(h) do
    case Enum.fetch(list, h) do
      {:ok, item} -> do_fetch_docpath(item, t, [list | parents])
      :error -> {:error, {:pointer_error, h, list}}
    end
  end

  defp do_fetch_docpath(list, [h | t], parents) when is_list(list) and is_binary(h) do
    case Integer.parse(h) do
      {n, ""} when n >= 0 ->
        case Enum.fetch(list, n) do
          {:ok, item} -> do_fetch_docpath(item, t, [list | parents])
          :error -> {:error, {:pointer_error, h, list}}
        end

      _ ->
        {:error, {:pointer_error, h, list}}
    end
  end

  defp do_fetch_docpath(raw_schema, [h | t], parents) when is_map(raw_schema) and is_binary(h) do
    case Map.fetch(raw_schema, h) do
      {:ok, sub} -> do_fetch_docpath(sub, t, [raw_schema | parents])
      :error -> {:error, {:pointer_error, h, raw_schema}}
    end
  end

  defp do_fetch_docpath(raw_schema, [], parents) do
    {:ok, [raw_schema | parents]}
  end

  # TODO(Draft7-removal) remove derive_docpath_ns/3, this is only to support Draft7 where we
  # must keep the parent_ns around in a %Resolved{}
  defp derive_docpath_ns([schema | [_ | _] = tail], parent_ns, parent_parent_ns) do
    if starts_resource?(schema) do
      # Recursion first to go back to the top schema of the docpath
      with {:ok, parent_ns, _parent_parent_ns} <- derive_docpath_ns(tail, parent_ns, parent_parent_ns),
           {:ok, new_ns} <- RNS.derive(parent_ns, Map.fetch!(schema, "$id")) do
        {:ok, new_ns, parent_ns}
      end
    else
      derive_docpath_ns(tail, parent_ns, parent_parent_ns)
    end
  end

  defp derive_docpath_ns([_single], ns, parent_ns) do
    # Do not derive from the last schema in the list, as `ns, parent_ns` represent that schema itself
    {:ok, ns, parent_ns}
  end
end
