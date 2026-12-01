# credo:disable-for-this-file Credo.Check.Readability.Specs
defmodule JSV.Test.TestResolver do
  alias JSV.Resolver.Embedded

  @moduledoc false

  def resolve(url, opts) do
    external_schemas = Keyword.get(opts, :external_schemas, %{})

    case Map.fetch(external_schemas, url) do
      {:ok, schema} -> {:ok, schema}
      :error -> resolve_other(url)
    end
  end

  defp resolve_other("http://localhost:1234/" <> _ = url) do
    {:error, {:external_schema_not_found, url}}
  end

  defp resolve_other(url) do
    Embedded.resolve(url, [])
  end
end
