defmodule JSV.MixProject do
  use Mix.Project

  @source_url "https://github.com/lud/jsv"
  @version "0.28.3"
  @jsts_ref "b529d5fbf5e200f4723c3a7f895ca1e8aeb07572"

  def project do
    [
      app: :jsv,
      description: "A JSON Schema Validator with complete support for the latest specifications.",
      version: @version,
      elixir: "~> 1.15",
      # no protocol consolidation for the generation of the test suite
      consolidate_protocols: false,
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      source_url: @source_url,
      docs: docs(),
      package: package(),
      modkit: modkit(),
      dialyzer: dialyzer(),
      test_coverage: [tool: ExCoveralls],
      versioning: versioning()
    ]
  end

  def application do
    [
      extra_applications: [:logger, :public_key, :ssl]
    ]
  end

  defp elixirc_paths(:test) do
    ["lib", "test/support"]
  end

  defp elixirc_paths(:dev) do
    ["lib", "dev"]
  end

  defp elixirc_paths(_) do
    ["lib"]
  end

  defp deps do
    [
      # Optional JSON support
      {:jason, "~> 1.0", optional: true},
      {:decimal, "~> 2.0 or ~> 3.0", optional: true},

      # Optional Formats
      {:abnf_parsec, "~> 2.0"},
      {:texture, ">= 1.2.1"},
      {:idna, "~> 6.0 or ~> 7.0 or ~> 8.0"},

      # Dev
      {:eflambe, "~> 0.3", only: :dev},
      # eflambe pulls an old meck that does not compile on recent OTP; override it.
      {:meck, "~> 1.0", only: :dev, override: true},
      {:libdev, ">= 0.0.0", only: [:dev, :test], runtime: false},
      {:readmix, "~> 0.6", only: [:dev, :test], runtime: false},

      # Test
      {:briefly, "~> 0.5.1", only: :test},
      {:patch, "~> 0.16.0", only: :test},
      {:mox, "~> 1.2", only: :test},
      {:excoveralls, "~> 0.18", only: :test},

      # JSON Schema Test Suite
      json_schema_test_suite(),
      {:modkit, "~> 0.10.0", only: [:dev, :test], runtime: false}
    ]
  end

  defp json_schema_test_suite do
    {:json_schema_test_suite,
     git: "https://github.com/json-schema-org/JSON-Schema-Test-Suite.git",
     ref: @jsts_ref,
     only: [:dev, :test],
     compile: false,
     app: false}
  end

  defp docs do
    [
      main: "JSV",
      extra_section: "GUIDES",
      source_ref: "v#{@version}",
      source_url: @source_url,
      extras: doc_extras(),
      groups_for_extras: groups_for_extras(),
      groups_for_modules: groups_for_modules(),
      nest_modules_by_prefix: [JSV.Vocabulary],
      redirects: %{
        "api-changes-v0-9" => "001-api-changes-v0-9"
      }
    ]
  end

  def doc_extras do
    existing_guides = Path.wildcard("guides/**/*.md")

    defined_guides = [
      "CHANGELOG.md",
      # Schemas
      "guides/schemas/defining-schemas.md",
      "guides/schemas/cast-functions.md",
      # Build
      "guides/build/build-basics.md",
      "guides/build/resolvers.md",
      "guides/build/vocabularies.md",
      # Validation
      "guides/validation/validation-basics.md",
      "guides/validation/decimal-support.md",
      # Dev Log
      "guides/dev-log/001.api-changes-v0.9.md",
      "guides/dev-log/002.api-changes-v0.19.md"
    ]

    case existing_guides -- defined_guides do
      [] ->
        :ok
        defined_guides

      missed ->
        IO.warn("""

        unreferenced guides

        #{Enum.map(missed, &[inspect(&1), ",\n"])}


        """)

        defined_guides ++ missed
    end
  end

  defp groups_for_extras do
    [
      Schemas: ~r/guides\/schemas\/.?/,
      Build: ~r/guides\/build\/.?/,
      Validation: ~r/guides\/validation\/.?/,
      "Dev Log": ~r/guides\/dev-log\/.?/
    ]
  end

  defp groups_for_modules do
    [
      "Main API": [JSV],
      "Schema Definition": [JSV.Schema, JSV.Schema.Helpers],
      Build: [JSV.FormatValidator, JSV.BuildError],
      Validation: [JSV.Root, JSV.ValidationError, JSV.ErrorFormatter],
      Resolvers: [JSV.Resolver, JSV.Resolver.Httpc, JSV.Resolver.Embedded, JSV.Resolver.Internal, JSV.Resolver.Local],
      Vocabulary: [JSV.Vocabulary, ~r/^JSV\.Vocabulary\./],
      Utilities: [
        JSV.Normalizer,
        JSV.Normalizer.Normalize,
        JSV.Codec,
        JSV.Helpers.MapExt,
        JSV.Helpers.RegexExt,
        JSV.Helpers.Traverse,
        JSV.Schema.Composer
      ],
      Internal: ~r/.*/
    ]
  end

  defp package do
    [
      licenses: ["Apache-2.0"],
      links: %{
        "Github" => @source_url,
        "Changelog" => "https://github.com/lud/jsv/blob/main/CHANGELOG.md"
      }
    ]
  end

  def cli do
    [
      preferred_envs: [
        dialyzer: :test,
        "coveralls.lcov": :test
      ]
    ]
  end

  defp dialyzer do
    [
      flags: [:unmatched_returns, :error_handling, :unknown, :extra_return],
      list_unused_filters: true,
      plt_add_deps: :app_tree,
      plt_add_apps: [:ex_unit, :inets],
      plt_local_path: "_build/plts"
    ]
  end

  defp modkit do
    [
      mount: [
        {JSV, "lib/jsv"},
        {JSV.DocGen, "dev/doc_gen"},
        {JSV.TestSuiteGenerator, "dev/test_suite_generator"},
        {Mix.Tasks.Jsv, "dev", flavor: :mix_task}
      ]
    ]
  end

  defp versioning do
    [
      before_commit: [
        &readmix/1,
        {:add, "README.md"},
        {:add, "guides"},
        &gen_changelog/2,
        {:add, "CHANGELOG.md"}
      ]
    ]
  end

  def readmix(vsn) do
    rdmx = Readmix.new(vars: %{app_vsn: vsn})
    :ok = Readmix.update_file(rdmx, "README.md")

    :ok =
      Enum.each(Path.wildcard("guides/**/*.md"), fn path ->
        :ok = Readmix.update_file(rdmx, path)
      end)
  end

  defp gen_changelog(vsn, info) do
    args = ["cliff", "--tag", vsn, "--with-tag-message", info.annotation, "-o", "CHANGELOG.md"]

    case System.cmd("git", args, stderr_to_stdout: true) do
      {_, 0} -> IO.puts("Updated CHANGELOG.md with #{vsn}")
      {out, _} -> {:error, "Could not update CHANGELOG.md:\n\n #{out}"}
    end
  end
end
