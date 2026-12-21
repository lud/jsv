if Code.ensure_loaded?(Readmix.Generator) do
  defmodule JSV.DocGen.Generator do
    use Readmix.Generator

    @moduledoc false

    action :formats, params: []

    abnf_req = "Depends on `:abnf_parsec` (automatically included)"
    texture = "Depends on `:texture` (automatically included)"
    idna = "Depends on `:idna` (automatically included)"

    @formats_specs %{
      "date" => %{
        input: "2020-04-22",
        native: Date,
        notes: [
          "The native `Date` module supports the `YYYY-MM-DD` format only. `2024`, `2024-W50`, `2024-12` will not be valid."
        ]
      },
      "date-time" => %{
        input: "2025-01-02T00:11:23.416689Z",
        native: DateTime,
        notes: [
          "The native `DateTime` module supports the `YYYY-MM-DD` format only for dates. `2024T...`, `2024-W50T...`, `2024-12T...` will not be valid.",
          "Decimal precision is not capped to milliseconds. `2024-12-14T23:10:00.500000001Z` will be valid.",
          ~s[The RFC 3339 §4.3 unknown local offset (`-00:00`) is not supported. `2024-12-14T23:10:00-00:00` will be invalid.],
          ~s[The native `DateTime` module does not support leap seconds. `1998-12-31T23:59:60Z` will be invalid.]
        ]
      },
      "duration" => %{
        input: "P1DT4S",
        support: "Requires Elixir 1.17",
        native: Duration,
        notes: [
          ~s[Durations follow the RFC 3339 Appendix A grammar, which is stricter than `Duration.from_iso8601/1`. Signed and fractional components such as `-P1Y`, `P1DT4,5S` or `PT10.0000000000001S` will be invalid.],
          "Out-of-range values are valid, for instance more than 59 minutes as in `PT90M`."
        ]
      },
      "email" => %{
        input: "hello@json-schema.org",
        support: abnf_req,
        notes: [
          "Support is limited by the implementation of that library.",
          "The `idn-email` format is not supported out-of-the-box."
        ]
      },
      "hostname" => %{
        input: "xn--zca29lwxobi7a",
        support: idna,
        notes: [
          "Host names are ASCII. Internationalized host names are validated in their A-label (punycode) form, as in `xn--zca29lwxobi7a`."
        ]
      },
      "ipv4" => %{
        input: "127.0.0.1",
        native: :inet
      },
      "ipv6" => %{
        input: "::1",
        native: :inet
      },
      "iri" => %{
        input: "https://héhé.com/héhé",
        support: abnf_req
      },
      "iri-reference" => %{
        input: "//héhé",
        support: abnf_req
      },
      "json-pointer" => %{
        input: "/foo/bar/baz",
        support: abnf_req
      },
      "relative-json-pointer" => %{
        input: "0/foo/bar",
        support: abnf_req
      },
      "regex" => %{
        input: "[a-zA-Z0-9]",
        native: Regex,
        custom_output: ~s|Regex.compile!("(?aD)(?aW)[a-zA-Z0-9]", [:unicode, :ucp, :dollar_endonly])|,
        notes: [
          "Compiled with `JSV.Helpers.RegexExt.compile_ecma_regex/1`, the same ECMA-262 translation used by `pattern` and `patternProperties` (for example `\\p{Letter}` or `\\u00E9`). The patterns that `JSV.Helpers.RegexExt` refuses are invalid for this format.",
          "Values over 8192 bytes are invalid for this format.",
          "The cast `Regex` is compiled from the translated source with the `[:unicode, :ucp, :dollar_endonly]` options. On OTP 28+ its source is also prefixed with `(?aD)(?aW)` so `\\d`, `\\w` and `\\b` stay ASCII-only.",
          "The cast `Regex` runs with the default PCRE2 limits of `Regex.match?/2` and `Regex.run/3`. To match it against untrusted subjects, compile the original string with `JSV.Helpers.RegexExt.compile_bounded_regex/1` and run it with `JSV.Helpers.RegexExt.bounded_match?/2`, which bound its backtracking and memory."
        ]
      },
      "time" => %{
        input: "20:20:08.378586Z",
        native: Time,
        notes: [
          "The time offset is required, and is discarded when casting. `23:10:00+05:00` will be cast as `~T[23:10:00]`.",
          "Decimal precision is not capped to milliseconds. `23:10:00.500000001Z` will be valid.",
          ~s[The RFC 3339 §4.3 unknown local offset (`-00:00`) is not supported. `12:34:56-00:00` will be invalid.],
          ~s[The native `Time` module does not support leap seconds. `23:59:60Z` will be invalid.]
        ]
      },
      "unknown" => %{
        input: "anything",
        support: "Native",
        notes: ["No validation or transformation is done."]
      },
      "uri" => %{
        input: "http://example.com",
        native: URI,
        support: abnf_req,
        notes: [
          "Without the optional dependency, the `URI` module is used and a minimum checks on hostname and scheme presence are made.",
          "LDAP URLs with an IPv6 host and `?`-delimited query fields (e.g. `ldap://[2001:db8::7]/c=GB?objectClass?one`) are not supported and will be invalid."
        ]
      },
      "uri-reference" => %{
        input: "/example-path",
        native: URI,
        support: abnf_req,
        notes: [
          "Without the optional dependency, the `URI` module will cast most non url-like strings as a `path`."
        ]
      },
      "uri-template" => %{
        input: "http://example.com/search{?query,lang}",
        support: texture,
        custom_output: "%Texture.UriTemplate{}"
      },
      "uuid" => %{
        input: "bf22824c-c8a4-11ef-9642-0fdaf117eeb9",
        support: "Native"
      }
    }

    defp formats_specs do
      @formats_specs
    end

    @spec formats(term, term) :: {:ok, iodata()}
    def formats(_, _) do
      generated =
        JSV.FormatValidator.Default.supported_formats()
        |> Enum.sort()
        |> Enum.map(&render_format/1)

      {:ok, generated}
    end

    defp render_format(format) do
      schema = JSV.build!(%{format: format}, formats: true)

      spec = Map.fetch!(formats_specs(), format)
      input = Map.fetch!(spec, :input)
      notes = Map.get(spec, :notes, [])
      custom_output = Map.get(spec, :custom_output, nil)

      {support, notes} =
        case spec do
          %{native: module, support: support} ->
            {support, ["The format is implemented with the native `#{inspect(module)}` module." | notes]}

          %{native: module} ->
            {"Native.", ["The format is implemented with the native `#{inspect(module)}` module." | notes]}

          %{support: support} ->
            {support, notes}
        end

      {:ok, casted} = JSV.validate(input, schema, cast_formats: true)

      true = is_binary(support)

      output =
        case {casted, custom_output} do
          {^input, nil} -> "Input value."
          {_, nil} -> "`#{inspect(casted)}`"
          {_, custom} -> "`#{custom}`"
        end

      _wrapped =
        """
        ### #{format}

        * **support**: #{support}
        * **input**: `#{inspect(input)}`
        * **output**: #{output}
        #{Enum.map(notes, &["* ", &1, "\n"])}
        """
    end
  end
end
