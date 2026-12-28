defmodule JSV.Vocabulary.V7.Core do
  alias JSV.Ref
  alias JSV.Resolver
  alias JSV.Vocabulary.V202012.Core, as: Fallback
  use JSV.Vocabulary, priority: 100

  @moduledoc """
  Implementation of the core vocabulary with draft 7 sepecifiticies.
  """

  @impl true
  defdelegate init_validators(opts), to: Fallback

  @impl true
  take_keyword :"$ref", raw_ref, _acc, builder, raw_schema do
    ref_relative_to_ns =
      case {Resolver.starts_resource?(raw_schema), builder} do
        {true, %{parent_ns: parent}} when parent != nil and not is_map_key(raw_schema, "$schema") ->
          # $ref and $id are siblings inside a nested resource. We know it is
          # nested because it has a parent_ns, :root when the enclosing document
          # has no $id.
          #
          # In this case, $id does not change the base URI used to resolve $ref.
          # The $ref resolves against the enclosing namespace instead.
          parent

        {_, %{ns: current_ns}} ->
          # The top-level schema, or a resource with its own $schema, resolves
          # its $ref against its own $id. Any other subschema resolves it against
          # the resource that contains it.
          current_ns
      end

    ref = unwrap_ok(Ref.parse(raw_ref, ref_relative_to_ns))
    {ref, builder} = Fallback.maybe_swap_ref(ref, builder)
    Fallback.put_ref(ref, :"$ref", [], builder)
  end

  consume_keyword :definitions
  ignore_keyword(:"$dynamicRef")
  ignore_keyword(:"$dynamicAnchor")

  # $ref overrides any other keyword in Draft7
  def handle_keyword(_kw_tuple, acc, builder, raw_schema) when is_map_key(raw_schema, "$ref") do
    {acc, builder}
  end

  defdelegate handle_keyword(kw_tuple, acc, builder, raw_schema), to: Fallback

  @impl true
  defdelegate finalize_validators(acc), to: Fallback

  @impl true
  defdelegate validate(data, vds, vctx), to: Fallback
end
