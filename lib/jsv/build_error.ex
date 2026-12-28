defmodule JSV.BuildError do
  @moduledoc """
  A simple wrapper for errors returned from `JSV.build/2`.
  """

  alias JSV.ErrorFormatter

  @inspect_limit 20
  @enforce_keys [:reason, :action, :build_path]
  defexception @enforce_keys

  @doc """
  Wraps the given term as the `reason` in a `#{inspect(__MODULE__)}` struct.

  The `action` should be a `{module, function, [arg1, arg2, ..., argN]}` tuple or
  a mfa tuple whenever possible.
  """

  @spec of(term, term, build_path :: nil | String.t()) :: Exception.t()
  def of(reason, action, build_path \\ nil) do
    %__MODULE__{reason: reason, action: action, build_path: build_path}
  end

  @impl true
  def message(%{action: {m, f, a}} = e) when is_atom(m) and is_atom(f) and (is_list(a) or is_integer(a)) do
    "could not build JSON schema at #{e.build_path} " <>
      "with #{Exception.format_mfa(m, f, a)}, " <> "#{format_reason(e.reason, {m, f, a})}"
  end

  def message(e) do
    "could not build JSON schema at #{e.build_path}, " <> "#{format_reason(e.reason, e.action)}"
  end

  defp format_reason({:invalid_ns_merge, ns, relative}, {JSV.Ref, _, _}) when is_binary(relative) do
    "cannot resolve the relative reference #{inspect(relative)} against base #{inspect(ns)}"
  end

  defp format_reason({:invalid_id_fragment, id}, _) do
    "invalid $id #{inspect(id)}, an $id must be a URI with no fragment or, in draft-07 only, " <>
      "just a fragment such as \"#name\". Later drafts use $anchor to name a subschema"
  end

  defp format_reason({:invalid_id, id}, _) do
    "invalid $id, expected a string, got: #{inspect(id)}"
  end

  defp format_reason({:invalid_ref, ref}, _) do
    "invalid reference, expected a string, got: #{inspect(ref)}"
  end

  defp format_reason({:invalid_anchor, keyword, anchor}, _) do
    "invalid #{keyword}, expected a string, got: #{inspect(anchor)}"
  end

  defp format_reason(:mixed_casts, _) do
    "using both jsv-cast and x-jsv-cast on the same schema is not supported"
  end

  defp format_reason({:invalid_sub_schema, path, "Elixir." <> module}, _) do
    "module #{module} at #{format_path(path)} does not exist or does not export json_schema/0"
  end

  defp format_reason({:invalid_sub_schema, path, value}, _) do
    "invalid schema at #{format_path(path)}, expected a map, a boolean or a schema module, " <>
      "got: #{inspect(value, pretty: true, limit: @inspect_limit)}"
  end

  defp format_reason(reason, _action) do
    inspect(reason, pretty: true, limit: @inspect_limit)
  end

  defp format_path(path) when is_binary(path) do
    path
  end

  # The path of a value targeted by a $ref is a list of segments.
  defp format_path(docpath) when is_list(docpath) do
    ErrorFormatter.format_schema_path(:lists.reverse(docpath, [:root]))
  end
end
