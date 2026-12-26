defmodule JSV.FormatValidationTest do
  alias JSV
  alias JSV.ValidationError
  use ExUnit.Case, async: true

  @external_schemas %{
    "http://localhost:1234/draft2020-12/format-assertion-true.json" => %{
      "$id" => "http://localhost:1234/draft2020-12/format-assertion-true.json",
      "$schema" => "https://json-schema.org/draft/2020-12/schema",
      "$vocabulary" => %{
        "https://json-schema.org/draft/2020-12/vocab/core" => true,
        "https://json-schema.org/draft/2020-12/vocab/format-assertion" => true
      },
      "$dynamicAnchor" => "meta",
      "allOf" => [
        %{"$ref" => "https://json-schema.org/draft/2020-12/meta/core"},
        %{"$ref" => "https://json-schema.org/draft/2020-12/meta/format-assertion"}
      ]
    }
  }

  defp build_schema(json_schema, opts \\ []) do
    JSV.build(json_schema, [resolver: {JSV.Test.TestResolver, external_schemas: @external_schemas}] ++ opts)
  end

  defp raw_for_format(format) do
    %{
      "$schema" => "https://json-schema.org/draft/2020-12/schema",
      "format" => format
    }
  end

  defp format_schema(format) do
    raw = raw_for_format(format)
    assert {:ok, schema} = build_schema(raw, formats: true)
    schema
  end

  @bad_ipv4 "not an ipv4"

  describe "build-time opt-in format validation" do
    # The default meta schema uses format-annotation and thus does not validate
    # formats
    setup do
      json_schema = %{
        "$schema" => "https://json-schema.org/draft/2020-12/schema",
        "format" => "ipv4"
      }

      {:ok, json_schema: json_schema}
    end

    test "opt-in at validation time", ctx do
      assert {:ok, schema} = build_schema(ctx.json_schema)
      assert {:ok, @bad_ipv4} = JSV.validate(@bad_ipv4, schema)
    end

    test "validation can be enabled in build", ctx do
      # Note that passing `true` is the same as passing a list with a single
      # item, the default formats module
      assert {:ok, schema} = build_schema(ctx.json_schema, formats: true)
      assert {:error, %ValidationError{errors: [_]}} = JSV.validate(@bad_ipv4, schema)
    end

    test "this format only applies to strings", ctx do
      # So passing an integer should be ok
      assert {:ok, schema} = build_schema(ctx.json_schema, formats: true)
      assert {:ok, 1234} = JSV.validate(1234, schema)
    end
  end

  describe "build-time opt-out format validation" do
    # Here we use a custom schema that uses format-assertion by default
    setup do
      json_schema =
        %{
          "$schema" => "http://localhost:1234/draft2020-12/format-assertion-true.json",
          "format" => "ipv4"
        }

      metaroot = JSV.build!(%{"$ref" => "https://json-schema.org/draft/2020-12/schema"})
      JSV.validate(json_schema, metaroot)
      {:ok, json_schema: json_schema}
    end

    test "default validation", ctx do
      assert {:ok, schema} = build_schema(ctx.json_schema)
      assert {:error, %ValidationError{errors: [_]}} = JSV.validate(@bad_ipv4, schema)
    end

    test "validation can be disabled in build", ctx do
      assert {:ok, schema} = build_schema(ctx.json_schema, formats: false)
      assert {:ok, @bad_ipv4} = JSV.validate(@bad_ipv4, schema)
    end
  end

  describe "keeping casted value from formats" do
    setup do
      json_schema =
        %{
          "$schema" => "http://localhost:1234/draft2020-12/format-assertion-true.json",
          "format" => "date"
        }

      {:ok, json_schema: json_schema}
    end

    test "does not keep casted value by default when formats are enabled", ctx do
      assert {:ok, schema} = build_schema(ctx.json_schema, formats: true)
      data = "2020-01-01"
      assert {:ok, "2020-01-01"} = JSV.validate(data, schema)
    end

    test "opt-in to keep casted value when formats are enabled", ctx do
      assert {:ok, schema} = build_schema(ctx.json_schema, formats: true)
      data = "2020-01-01"
      assert {:ok, ~D[2020-01-01]} = JSV.validate(data, schema, cast_formats: true)
    end

    # tests with formats: false at the build level

    test "cast_formats:false has no effect if formats is false", ctx do
      assert {:ok, schema} = build_schema(ctx.json_schema, formats: false)
      data = "2020-01-01"
      assert {:ok, "2020-01-01"} = JSV.validate(data, schema)
    end

    test "cast_formats:true has no effect if formats is false", ctx do
      assert {:ok, schema} = build_schema(ctx.json_schema, formats: false)
      data = "2020-01-01"
      assert {:ok, "2020-01-01"} = JSV.validate(data, schema)
    end
  end

  describe "custom formats module" do
    defmodule CustomFormat do
      @behaviour JSV.FormatValidator

      @impl true
      def supported_formats do
        ["beam-language", "date", "int8"]
      end

      @impl true
      def applies_to_type?("int8", data) do
        is_integer(data)
      end

      @impl true
      def applies_to_type?(_, data) do
        is_binary(data)
      end

      @impl true
      def validate_cast("beam-language", data) do
        if data in ["Elixir", "Erlang", "Gleam", "LFE"] do
          {:ok, data}
        else
          {:error, :non_beam_language}
        end
      end

      def validate_cast("date", anything) do
        {:ok, anything}
      end

      def validate_cast("int8", n) when is_integer(n) do
        if n >= -128 and n <= 127 do
          {:ok, n}
        else
          {:error, :invalid_8bit_signed_integer}
        end
      end
    end

    test "passing a custom module" do
      # This will only support our formats
      formats = [CustomFormat]

      # We can validate the supported formats
      assert {:ok, schema} = build_schema(raw_for_format("beam-language"), formats: formats)
      assert {:ok, "LFE"} = JSV.validate("LFE", schema)

      # but it does not support ipv4 format
      assert {:error, %JSV.BuildError{reason: {:unsupported_format, "ipv4"}}} =
               build_schema(raw_for_format("ipv4"), formats: formats)
    end

    test "adding a custom module over default one" do
      # Now if we ADD the module to the default we can support both formats
      formats = [CustomFormat | JSV.default_format_validator_modules()]

      # We can validate the supported formats
      assert {:ok, schema} = build_schema(raw_for_format("beam-language"), formats: formats)
      assert {:ok, "LFE"} = JSV.validate("LFE", schema)

      # and it does support ipv4 format
      assert {:ok, schema} = build_schema(raw_for_format("ipv4"), formats: formats)
      assert {:ok, "127.0.0.1"} = JSV.validate("127.0.0.1", schema)

      # and we were able to override default implementations
      assert {:ok, schema} = build_schema(raw_for_format("date"), formats: formats)
      assert {:ok, "a long time ago"} = JSV.validate("a long time ago", schema)
    end

    test "format for integer type" do
      formats = [CustomFormat | JSV.default_format_validator_modules()]

      # If a format will only validate integers, then a string should not be
      # validated.

      # int8 is a signed 8-bit integer so -128..127
      assert {:ok, schema} = build_schema(raw_for_format("int8"), formats: formats)
      assert {:ok, "some string"} = JSV.validate("some string", schema)
      assert {:ok, 1} = JSV.validate(1, schema)

      assert {
               :error,
               %JSV.ValidationError{
                 errors: [
                   %JSV.Validator.Error{
                     kind: :format,
                     data: 200,
                     args: [format: "int8", reason: "\"invalid_8bit_signed_integer\""]
                   }
                 ]
               }
             } = JSV.validate(200, schema)

      # Format has less priority than validation, so Decimal integers should be
      # casted and pass the is_integer(n) guard.
      #
      # Supporting Decimal integers must be done in the format implementation.
      # So here ther is no cast as the schema only defines the format.
      #
      # Valid values are valid:
      assert {:ok, %Decimal{}} = JSV.validate(Decimal.new("1.0"), schema)
      # Invalid values too
      assert {:ok, %Decimal{}} = JSV.validate(Decimal.new("200.0"), schema)

      # If we use a schema with a type it will be correctly casted and validated
      raw_schema_with_type = %{type: :integer, format: "int8"}
      assert {:ok, schema_with_type} = build_schema(raw_schema_with_type, formats: formats)
      # Then integers are cast and the format is validated. Actually we are not
      # testing the format implementation here, but rather that the Format
      # vocabulary has less priority than Validation and is applied later.
      assert {:ok, 1} = JSV.validate(Decimal.new("1.0"), schema_with_type)
      # So we sould have the same error as before with a bare integer
      assert {
               :error,
               %JSV.ValidationError{
                 errors: [
                   %JSV.Validator.Error{
                     kind: :format,
                     data: 200,
                     args: [format: "int8", reason: "\"invalid_8bit_signed_integer\""]
                   }
                 ]
               }
             } = JSV.validate(Decimal.new("200.0"), schema_with_type)
    end
  end

  describe "common formats -" do
    defp run_cases(format, valids, invalids) do
      schema = format_schema(format)

      Enum.each(valids, fn value ->
        case JSV.validate(value, schema) do
          {:ok, ^value} ->
            :ok

          {:error, %ValidationError{}} ->
            flunk("""
            Expected value #{inspect(value)} to be valid against format #{inspect(format)}.
            """)
        end
      end)

      Enum.each(invalids, fn value ->
        case JSV.validate(value, schema) do
          {:ok, ^value} ->
            flunk("""
            Expected value #{inspect(value)} to not be valid against format #{inspect(format)}.
            """)

          {:error, %ValidationError{}} ->
            :ok
        end
      end)
    end

    test "date-time" do
      run_cases(
        "date-time",
        [
          # Complete date-time in UTC
          "2024-12-14T23:10:00Z",
          # Date-time with timezone offset
          "2024-12-14T18:10:00-05:00",
          # Date-time with positive timezone offset
          "2024-12-14T23:10:00+01:00",
          # Date-time including milliseconds in UTC
          "2024-12-14T23:10:00.500Z",
          # Lowercase "t" and "z"
          "2024-12-14t23:10:00z",

          # Incorrect milliseconds precision (too many digits)
          # But Elixir parser will accept it
          "2024-12-14T23:10:00.5000Z"
        ],
        [
          # Invalid month (13)
          "2024-13-14T23:10:00Z",
          # Invalid day (32)
          "2024-12-32T23:10:00Z",
          # Invalid hour (24)
          "2024-12-14T24:00:00Z",
          # Invalid minute (60)
          "2024-12-14T23:60:00Z",
          # Invalid second (60)
          "2024-12-14T23:10:60Z",
          # Missing timezone designator or offset
          "2024-12-14T23:10:00",
          # Invalid timezone offset hour (25)
          "2024-12-14T23:10:00+25:00",
          # Invalid timezone offset minute (61)
          "2024-12-14T23:10:00+01:61",
          # Space instead of 'T' between date and time
          "2024-12-14 23:10:00Z",
          # Comma as decimal separator for milliseconds, rejected by RFC 3339
          "2024-12-14T23:10:00,500Z",
          # Signed year
          "-0001-06-19T08:30:06Z",
          "+2024-12-14T23:10:00Z",
          # Five digits year
          "12024-12-14T23:10:00Z",
          # Incomplete timezone offset
          "2024-12-14T23:10:00+01",
          # Timezone offset without the colon separator
          "2024-12-14T23:10:00+0130"
        ]
      )
    end

    test "time" do
      run_cases(
        "time",
        # Valid time strings
        [
          # Time with UTC designator
          "23:10:00Z",
          # Time with positive timezone offset
          "23:10:00+01:00",
          # Time with negative timezone offset
          "23:10:00-05:00",
          # Time including milliseconds
          "23:10:00.500Z",
          # Lowercase UTC designator
          "23:10:00z",
          # Incorrect milliseconds precision (too many digits) but Elixir parser will accept it
          "23:10:00.5000Z"
        ],

        # Invalid time strings
        [
          # Invalid hour (24)
          "24:00:00Z",
          # Invalid minute (60)
          "23:60:00Z",
          # Invalid second (60)
          "23:10:60Z",
          # Missing seconds
          "23:10Z",
          # Missing timezone designator or offset
          "23:10:00",
          # Comma as decimal separator for milliseconds, rejected by RFC 3339
          "23:10:00,500Z",
          # Incomplete timezone offset, Elixir accepts it because it discards the time offset in Time
          "23:10:00+01",
          # Timezone offset without the colon separator
          "23:10:00+0130",
          # Invalid timezone offset hour (25)
          "23:10:00+25:00",
          # Invalid timezone offset minute (61)
          "23:10:00+01:61",
          # Space before UTC designator
          "23:10:00 Z",
          # Leading time designator
          "T23:10:00Z",
          "t23:10:00Z"
        ]
      )
    end

    test "date" do
      run_cases(
        "date",
        # Valid date strings
        [
          # Complete date with year, month, day
          "2024-12-14",
          # Leap year date
          "2024-02-29"
        ],

        # Invalid date strings
        [
          # Year and month only, unsupported by Elixir
          "2024-12",
          # Year only, unsupported by Elixir
          "2024",
          # Week date, unsupported by Elixir
          "2024-W50",
          # Week date with specific day, unsupported by Elixir
          "2024-W50-6",

          # Generic
          # Invalid month (13)
          "2024-13-14",
          # Invalid day (32)
          "2024-12-32",
          # Non-existent date in February
          "2024-02-30",
          # Invalid month (00)
          "2024-00-10",
          # Invalid day (00)
          "2024-12-00",
          # Incorrect separator (slash instead of dash)
          "2024/12/14",
          # Invalid week number (55)
          "2024-W55",
          # Invalid day in week (8)
          "2024-W50-8",
          # Invalid format with trailing 'T'
          "2024-12-14T",
          # Invalid format with trailing 'Z'
          "2024-12-14Z"
        ]
      )
    end

    @tag skip: not Code.ensure_loaded?(Duration)
    test "duration" do
      run_cases(
        "duration",
        # Valid duration strings
        [
          # 1 year, 2 months, 10 days, 2 hours, 30 minutes
          "P1Y2M10DT2H30M",
          # 3 years
          "P3Y",
          # 4 weeks
          "P4W",
          # 1 year, 2 months
          "P1Y2M",
          # 5 hours, 30 minutes
          "PT5H30M",
          # 10 seconds
          "PT10S",

          # Minute value (60) out of the usual range, but the ABNF accepts any
          # amount
          "P1Y2M3DT4H60M",
          # Hour value (24), same
          "P1Y2M3DT24H"
        ],

        # Invalid duration strings
        [
          # Half a year, the ABNF has no fractional components
          "P0.5Y",
          # Missing duration components
          "P",
          # Missing time components
          "PT",

          # Time components must be prefixed with 'T'
          "P1Y2M3D4H",
          # Fractional days not directly allowed (should be PT84H)
          "P1Y2M3.5D",
          # Fractional seconds are not allowed either, though Elixir accepts them
          "P1Y2M3DT4H5M6.7S",
          "PT10.0000000000001S",

          # Negative durations are not allowed, though Elixir accepts them
          "P-1Y",

          # Missing 'P' at the start
          "1Y2M3D"
        ]
      )
    end

    # idn-email is not supported
    test "email" do
      from_block = fn block ->
        block
        |> String.trim()
        |> String.split("\n")
      end

      valid_emails =
        from_block.(~S"""
        email@example.com
        firstname.lastname@example.com
        email@subdomain.example.com
        firstname+lastname@example.com
        email@123.123.123.123
        "email"@example.com
        1234567890@example.com
        email@example-one.com
        _______@example.com
        email@example.name
        email@example.museum
        email@example.co.jp
        firstname-lastname@example.com
        """)

      invalid_emails =
        from_block.(~S"""
        plainaddress
        #@%^%#$@#$@#.com
        @example.com
        Joe Smith <email@example.com>
        email.example.com
        email@example@example.com
        .email@example.com
        email.@example.com
        email..email@example.com
        あいうえお@example.com
        email@example.com (Joe Smith)
        email@-example.com
        email@example..com
        Abc..123@example.com
        ”(),:;<>[\]@example.com
        just”not”right@example.com
        this\ is"really"not\allowed@example.com
        """)

      run_cases("email", valid_emails, invalid_emails)
    end

    # idn-hostname is not supported
    test "hostname" do
      run_cases(
        "hostname",
        # valids
        [
          "g.co",
          "google.com",
          "pref.stuff-info.com",
          "pref.stuff.com",
          "stuff-info.com",
          "stuff.com.au",
          "stuff.x.x.co",
          "stuff.x.x.c",
          "stuff123.com",
          "stuff.42",
          "www.google.com"
        ],
        # invalids
        [
          ".",
          "aaa..bbb",
          "a. .b",
          ".com",
          "-stuff.com",
          ".com",
          "pref.stuff-.com",
          "stuff-.com",
          "stuff,com",
          "stuff.com/users",
          "sub.-stuff.com",
          "xn--",
          "xn---",
          Enum.map_join([63, 63, 63, 62], ".", &String.duplicate("a", &1))
        ]
      )
    end

    test "ipv4" do
      run_cases(
        "ipv4",
        # Valid IPv4 addresses
        [
          # Standard IPv4 address
          "192.168.1.1",
          # IPv4 address with zero in octets
          "10.0.0.0",
          # Maximum value for an IPv4 address
          "255.255.255.255",
          # Private network address
          "172.16.254.1",
          # Address representing "any" host
          "0.0.0.0",
          # Loopback address
          "127.0.0.1"
        ],

        # Invalid IPv4 addresses
        [
          # Values above 255 are invalid
          "256.256.256.256",
          # Missing one octet
          "192.168.1",
          # Extra octet
          "192.168.1.1.1",
          # Leading zero in octet
          "192.168.01.1",
          # Negative value in octet
          "192.168.1.-1",
          # CIDR notation not valid as a plain address
          "192.168.1.1/24",
          # Single octet above valid range
          "192.168.1.256",
          # Non-numeric characters
          "abc.def.ghi.jkl",
          # Trailing space
          "192.168.1.1 ",
          # Leading dot
          ".192.168.1.1"
        ]
      )
    end

    test "ipv6" do
      run_cases(
        "ipv6",
        # Valid IPv6 addresses
        [
          # Standard full IPv6 address
          "2001:0db8:85a3:0000:0000:8a2e:0370:7334",
          # Compressed zeros
          "2001:db8:85a3::8a2e:370:7334",
          # Loopback address
          "::1",
          # Link-local address
          "fe80::",
          # IPv4-mapped IPv6 address
          "::ffff:192.168.1.1",
          # Compressed zeros with trailing components
          "2001:db8::2:1",
          # Loopback in expanded form
          "0:0:0:0:0:0:0:1",
          # Mixed notation
          "2001:0db8:0000:0042:0000:8a2e:0370:7334"
        ],

        # Invalid IPv6 addresses
        [
          # Excessive value in segment
          "2001:db8:85a3:0:0:8a2e:37023:7334",
          # Double "::"
          "2001:db8:85a3::8a2e::7334",
          # Invalid character 'g'
          "2001:dg8:85a3::8a2e:370:7334",
          # Too many segments
          "2001:db8:85a3:0000:0000:8a2e:0370:7334:1234",
          # Too few segments
          "2001:db8:85a3",
          # Multiple compressed sections
          "1::2::3",
          # Leading colon without compression
          ":2001:db8::1",
          # Trailing colon without compression
          "2001:db8::1:",
          # More than one "::"
          "2001:0db8::85a3::8a2e:0370:7334",
          # Mixing IPv4 in non-mapped address
          "2001:db8:85a3::8a2e:370:7334:192.168.1.1"
        ]
      )
    end

    test "uuid" do
      run_cases(
        "uuid",
        # Valid UUIDs
        [
          # Standard UUID version 4
          "123e4567-e89b-12d3-a456-426614174000",
          # UUID version 1
          "550e8400-e29b-11d4-a716-446655440000",
          # Nil UUID
          "00000000-0000-0000-0000-000000000000",
          # Random UUID
          "f47ac10b-58cc-4372-a567-0e02b2c3d479",
          # UUID version 1 with timestamp
          "9a2a704c-1c7d-11ec-b52c-0242ac130003"
        ],

        # Invalid UUIDs
        [
          # Missing one character
          "123e4567-e89b-12d3-a456-42661417400",
          # One extra character
          "123e4567-e89b-12d3-a456-4266141740000",
          # Invalid character 'g'
          "g47ac10b-58cc-4372-a567-0e02b2c3d479",
          # Missing hyphens
          "123e4567e89b12d3a456426614174000",
          # Invalid character 'z'
          "123e4567-e89b-12d3-a456-42661417400z",
          # Extra hyphen
          "123e4567-e89b-12d3-a456-4266-14174000",
          # Trailing hyphen
          "123e4567-e89b-12d3-a456-42661417400-",
          # Leading hyphen
          "-123e4567-e89b-12d3-a456-426614174000",
          # Trailing space
          "123e4567-e89b-12d3-a456-426614174000 ",
          # Leading space
          " 123e4567-e89b-12d3-a456-426614174000"
        ]
      )
    end

    test "unknown" do
      run_cases("unknown", ["anything", "", "xn--"], [])
    end

    test "uri" do
      run_cases(
        "uri",
        # valids
        [
          "http://example.com",
          "https://example.com"
        ],
        # invalids
        [
          # Control characters
          ~S"http://www.example.com/\x07test",
          # Invalid percent-encoding
          ~S"http://www.example.com/%ZZtest",
          # Invalid syntax with port
          ~S"http://www.example.com:80:80/test",
          # Disallowed characters
          ~S"http://www.example.com/<>test",
          # Unbalanced brackets for IPv6
          ~S"http://[2001:db8::1/test"
        ]
      )
    end

    test "uri-reference" do
      run_cases(
        "uri-reference",
        # valids
        [
          "http://example.com",
          "https://example.com",
          "//example.com",
          "/some/path",
          "/some/path?k=v&ks%5B%5D=vv",
          # this will be a path
          "example.com"
        ],
        # invalids
        [
          # Unencoded square brackets
          "/some/path?k=v&ks[]=vv",
          # Control character in fragment
          ~S"http://www.example.com/path#\x07section",
          # Invalid percent-encoding in query
          ~S"http://www.example.com/path?query=%ZZ",
          # Disallowed characters in fragment
          ~S"http://www.example.com/path#<>section",
          # Disallowed characters in query
          ~S"http://www.example.com/path?query=<value>",
          # Unbalanced brackets in IPv6 address with fragment
          ~S"http://[2001:db8::1/path#section"
        ]
      )
    end

    test "iri" do
      run_cases(
        "iri",
        # valids
        [
          "https://en.wiktionary.org/wiki/Ῥόδος",
          "http://héhé.com"
        ],
        # invalids

        [
          # Unescaped spaces
          ~S"http://www.example.com/some path/",
          # Control characters
          ~S"http://www.example.com/\x07test",
          # Invalid percent-encoding
          ~S"http://www.example.com/%ZZtest",
          # Invalid syntax with port
          ~S"http://www.example.com:80:80/test",
          # Disallowed characters
          ~S"http://www.example.com/<>test",
          # Unbalanced brackets for IPv6
          ~S"http://[2001:db8::1/test"
        ]
      )
    end

    test "iri-reference" do
      run_cases(
        "iri-reference",
        # valids
        [
          "http://héhé.com",
          "//héhé.com"
        ],
        # invalids
        [
          # Control character in fragment
          ~S"http://www.example.com/path#\x07section",
          # Invalid percent-encoding in query
          ~S"http://www.example.com/path?query=%ZZ",
          # Disallowed characters in fragment
          ~S"http://www.example.com/path#<>section",
          # Disallowed characters in query
          ~S"http://www.example.com/path?query=<value>",
          # Unbalanced brackets in IPv6 address with fragment
          ~S"http://[2001:db8::1/path#section"
        ]
      )
    end

    test "uri-template" do
      run_cases(
        "uri-template",
        # Valid URI templates
        [
          # Simple variable substitution
          "http://example.com/{id}",
          # Variable within path
          "http://example.com/{id}/details",
          # Query parameter expansion
          "http://example.com/search{?query,lang}",
          # Reserved expansion
          "http://example.com/{+path}",
          # Fragment expansion
          "http://example.com/{#fragment}",
          # Label expansion with dot-prefix
          "http://example.com/{.extension}",
          # Path segment expansion
          "http://example.com/{/segments*}",
          # Path-style expansion
          "http://example.com{/id*}",
          # Path-style parameter expansion
          "http://example.com/{;params*}",
          # Form-style query expansion
          "http://example.com{?list*}",
          # Form-style query continuation
          "http://example.com{&additional*}"
        ],

        # Invalid URI templates
        [
          # Missing closing brace
          "http://example.com/{id",
          # Missing opening brace
          "http://example.com/id}",
          # Space within variable name
          "http://example.com/{id name}",
          # Colon with no value or modifier
          "http://example.com/{id:}",
          # Non-numeric modifier
          "http://example.com/{id:abc}",
          # Reserved expansion without variable
          "http://example.com/{+}",
          # Fragment expansion without variable
          "http://example.com/{#}",
          # Path segment expansion without variable
          "http://example.com/{/}",
          # Path-style parameter expansion without variable
          "http://example.com/{;}",
          # Form-style query expansion without variable
          "http://example.com{?}",
          # Form-style query continuation without variable
          "http://example.com{&}",
          # Invalid prefix operator
          "http://example.com/{-prefix|}",
          # Invalid character in variable
          "http://example.com/{id/:name}",
          # Trailing comma in variable list
          "http://example.com/{id,}",
          # Double comma in variable list
          "http://example.com/{id,,name}"
        ]
      )
    end

    test "json-pointer" do
      run_cases(
        "json-pointer",
        # Valid JSON Pointers
        [
          # The whole document
          "",
          # Pointer to a member named "foo"
          "/foo",
          # Pointer to the first element of the array in "foo"
          "/foo/0",
          # Pointer to the root object's property named ""
          "/",
          # Pointer to the property named "a/b"
          "/a~1b",
          # Pointer to the property named "c%d"
          "/c%d",
          # Pointer to the property named "e^f"
          "/e^f",
          # Pointer to the property named "g|h"
          "/g|h",
          # Pointer to the property named "i\\j"
          "/i\\j",
          # Pointer to the property named "k\"l"
          "/k\"l",
          # Pointer to the property named " "
          "/ ",
          # Pointer to the property named "m~n"
          "/m~0n",
          # Nested object/property access
          "/foo/bar",
          # Deeply nested object/property access
          "/foo/bar/baz",
          # Array access followed by object access
          "/0/foo",
          # Complex nested and indexed access
          "/foo/0/bar/1"
        ],

        # Invalid JSON Pointers
        [
          # Incomplete escape sequence
          "/~",
          # Invalid escape sequence
          "/~2",
          # Missing leading slash
          "foo",
          # Invalid escape character
          "/foo/~x",
          # Invalid escape sequence
          "/foo/bar~0~3",
          # Incomplete escape sequence
          "/foo/~1~",
          # Incomplete escape after valid escape
          "/foo/bar~0~",
          # Invalid escape sequence
          "/foo/~bar",
          # Incomplete escape sequence in path
          "/foo/bar~"
        ]
      )
    end

    test "relative-json-pointer" do
      run_cases(
        "relative-json-pointer",
        # Valid Relative JSON Pointers
        [
          # Points to the current value
          "0",
          # Points to the parent of the current value
          "1",
          # Points to the first element of the array two levels up
          "2/0",
          # Points to the "foo" property of the parent
          "1/foo",
          # Points to the current value as a URI fragment
          "0#",
          # Complex navigation two levels up and into a nested object
          "2/0/foo",
          # Points to "baz" inside "bar" of the parent
          "1/bar/baz",
          # Complex navigation three levels up and into a nested path
          "3/1/foo/bar",
          # Points to "bar" inside "foo" at the current level
          "0/foo/bar",
          # Points to the first element of "foo" three levels up
          "3/foo/0"
        ],

        # Invalid Relative JSON Pointers
        [
          # Negative value not allowed
          "-1",
          # Missing numeric prefix
          "foo",
          # Incomplete escape sequence
          "1/foo~",
          # Incomplete escape sequence
          "2/0/foo~",
          # Missing slash after level
          "3foo",
          # Leading slash not allowed
          "/2/foo",
          # Non-numeric level
          "a1/foo",
          # Incomplete escape sequence
          "2/foo~0~",
          # Invalid escape character
          "2/0/~foo"
        ]
      )
    end

    test "regex" do
      run_cases(
        "regex",
        # Valid ECMA-262 / Elixir regex strings
        [
          # Matches one or more digits
          ~S/\d+/,
          # Matches "hello" at the start and end (exact match)
          ~S/^hello$/,
          # Matches a valid identifier (alphanumeric with underscores, starting with a letter or underscore)
          ~S/^[a-zA-Z_][a-zA-Z0-9_]*$/,
          # Matches one or more whitespace characters
          ~S/\s+/,
          # Matches either "foo" or "bar"
          ~S/(foo|bar)/,
          # Matches a simple email pattern
          ~S/^\w+@[a-zA-Z_]+?\.[a-zA-Z]{2,3}$/,
          # Matches a URL
          ~S"\b(?:https?|ftp)://\S+\b",
          # Matches "stuff" case-insensitively
          ~S/(?i)stuff/,
          # Matches a string that does not contain "foo" or "bar"
          ~S/\A(?!.*\b(?:foo|bar)\b).*\Z/,
          # Matches non-greedy anything enclosed in brackets
          ~S/\[.*?\]/,
          # ECMA-262 long Unicode property names (same translation as pattern)
          ~S/^\p{Letter}+$/,
          ~S/\p{General_Category=Number}/,
          ~S/\p{gc=Uppercase_Letter}/
        ],

        # Invalid Elixir regex strings
        [
          # Unmatched opening parenthesis
          ~S/(/,
          # Unmatched opening square bracket
          ~S/[a-z/,
          # Lone backslash
          <<?\\>>,
          # Unmatched opening parenthesis in group
          ~S/(foo|bar/,
          # Unmatched closing parenthesis
          ~S/foo)/,
          # Unmatched opening bracket in character class
          ~S/[0-9/,
          # Quantifier without preceding token
          ~S/{3}/,
          # Quantifier without preceding token
          ~S/*foo/,
          # Unmatched non-capturing group
          ~S/(?:foo|bar/,
          # Incorrect range in quantifier
          ~S/[a-zA-Z]{2,1}/,
          # Unmatched parenthesis
          ~S/(abc/,
          # Unmatched bracket
          ~S/[a-zA-Z/,
          # Misplaced modifier
          ~S/(?x foo/,
          # Unmatched parenthesis
          ~S/(foo|bar))/,
          # Invalid group type
          ~S/(?foo)/,
          # Quantifier without preceding token
          ~S/*/,
          # Invalid quantifier usage
          ~S/(**)/
        ]
      )
    end

    test "regex format accepts the same ECMA property escapes as pattern" do
      pattern = ~S/^\p{Letter}+$/

      # pattern builds (and thus validates the regex at build time)
      assert %JSV.Root{} = JSV.build!(%{"pattern" => pattern})

      format_root = JSV.build!(%{"format" => "regex"}, formats: true)
      assert {:ok, %Regex{}} = JSV.validate(pattern, format_root, cast_formats: true)
    end

    test "regex format refuses the patterns the ECMA regex translation refuses" do
      root = JSV.build!(%{"format" => "regex"}, formats: true)
      assert {:error, %JSV.ValidationError{}} = JSV.validate("(*UCP)a", root)
      assert {:ok, ~S"^\u0041$"} = JSV.validate(~S"^\u0041$", root)
    end
  end

  describe "validating the regex format with formats: true" do
    test "a valid regex of exactly 8192 bytes is valid" do
      regex = String.duplicate("a", 8192)
      assert {:ok, ^regex} = JSV.validate(regex, regex_format_root())
    end

    test "a valid regex of 8193 bytes is a format error saying the regex is too long" do
      regex = String.duplicate("a", 8193)
      assert {:ok, %Regex{}} = JSV.Helpers.RegexExt.compile_ecma_regex(regex)

      assert {:error, %ValidationError{} = err} = JSV.validate(regex, regex_format_root())
      assert %{details: [%{errors: [%{kind: :format, message: message}]}]} = JSV.normalize_error(err)
      assert message =~ "too long"
    end

    test "the size is counted in bytes, not characters" do
      regex = String.duplicate("é", 4097)
      assert 8194 == byte_size(regex)
      assert 4097 == String.length(regex)

      assert {:error, %ValidationError{} = err} = JSV.validate(regex, regex_format_root())
      assert %{details: [%{errors: [%{kind: :format}]}]} = JSV.normalize_error(err)
    end

    test "a 1 MB regex is a format error returned in under 100 ms" do
      regex = String.duplicate(~S"\S", 500_000)
      root = regex_format_root()

      {micros, result} = :timer.tc(fn -> JSV.validate(regex, root) end)

      assert {:error, %ValidationError{} = err} = result
      assert %{details: [%{errors: [%{kind: :format}]}]} = JSV.normalize_error(err)
      assert micros < 100_000
    end
  end

  describe "building a pattern" do
    test "a pattern of 9000 bytes builds and validates the same string" do
      pattern = String.duplicate("a", 9000)
      assert {:ok, root} = JSV.build(%{"pattern" => pattern})
      assert {:ok, ^pattern} = JSV.validate(pattern, root)
    end
  end

  defp regex_format_root do
    JSV.build!(%{"format" => "regex"}, formats: true)
  end
end
