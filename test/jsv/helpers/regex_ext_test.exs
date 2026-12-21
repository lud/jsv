defmodule JSV.Helpers.RegexExtTest do
  use ExUnit.Case, async: true
  alias JSV.Helpers.RegexExt
  doctest JSV.Helpers.RegexExt

  # ECMA-262 patterns use Unicode property escapes such as `\p{Letter}`. Erlang's
  # regex engine (PCRE2) only accepts the *short* General_Category names (`\p{L}`),
  # so `translate_ecma_regex/1` rewrites the long names (and the `gc=`/
  # `General_Category=` equals-forms) into something PCRE2 can compile, while
  # leaving scripts and binary properties untouched.
  #
  # Full General_Category long -> short table (the closed set we must translate).
  @general_category [
    {"Letter", "L"},
    {"Cased_Letter", "LC"},
    {"Uppercase_Letter", "Lu"},
    {"Lowercase_Letter", "Ll"},
    {"Titlecase_Letter", "Lt"},
    {"Modifier_Letter", "Lm"},
    {"Other_Letter", "Lo"},
    {"Mark", "M"},
    {"Nonspacing_Mark", "Mn"},
    {"Spacing_Mark", "Mc"},
    {"Enclosing_Mark", "Me"},
    {"Number", "N"},
    {"Decimal_Number", "Nd"},
    {"Letter_Number", "Nl"},
    {"Other_Number", "No"},
    {"Punctuation", "P"},
    {"Connector_Punctuation", "Pc"},
    {"Dash_Punctuation", "Pd"},
    {"Open_Punctuation", "Ps"},
    {"Close_Punctuation", "Pe"},
    {"Initial_Punctuation", "Pi"},
    {"Final_Punctuation", "Pf"},
    {"Other_Punctuation", "Po"},
    {"Symbol", "S"},
    {"Math_Symbol", "Sm"},
    {"Currency_Symbol", "Sc"},
    {"Modifier_Symbol", "Sk"},
    {"Other_Symbol", "So"},
    {"Separator", "Z"},
    {"Space_Separator", "Zs"},
    {"Line_Separator", "Zl"},
    {"Paragraph_Separator", "Zp"},
    {"Other", "C"},
    {"Control", "Cc"},
    {"Format", "Cf"},
    {"Surrogate", "Cs"},
    {"Private_Use", "Co"},
    {"Unassigned", "Cn"}
  ]

  # Compiles the translated pattern the same way JSV's `pattern` keyword does,
  # raising if PCRE2 rejects it. The whole point of the translation is that the
  # output is always compilable.
  defp compile!(pattern) do
    pattern
    |> RegexExt.translate_ecma_regex()
    |> Regex.compile!()
  end

  defp ecma!(pattern) do
    assert {:ok, re} = RegexExt.compile_ecma_regex(pattern)
    re
  end

  defp bounded!(pattern) do
    assert {:ok, {%Regex{}, _depth_limit} = compiled} = RegexExt.compile_bounded_regex(pattern)
    compiled
  end

  defp assert_refused(pattern) do
    assert match?({:error, _}, RegexExt.compile_ecma_regex(pattern)), "expected #{inspect(pattern)} to be refused"
  end

  describe "translate_ecma_regex/1 General_Category long names" do
    test "translates the regression case from the test suite" do
      assert RegexExt.translate_ecma_regex("^\\p{Letter}+$") == "^\\p{L}+$"
    end

    test "translates every long General_Category name to its short code" do
      for {long, short} <- @general_category do
        assert RegexExt.translate_ecma_regex("\\p{#{long}}") == "\\p{#{short}}",
               "expected \\p{#{long}} to translate to \\p{#{short}}"
      end
    end

    test "every translated General_Category name compiles under PCRE2" do
      for {long, _short} <- @general_category do
        assert %Regex{} = compile!("\\p{#{long}}"),
               "expected \\p{#{long}} to compile after translation"
      end
    end

    test "translates the negated form \\P{...}" do
      assert RegexExt.translate_ecma_regex("\\P{Letter}") == "\\P{L}"
      assert RegexExt.translate_ecma_regex("\\P{Decimal_Number}") == "\\P{Nd}"
    end

    test "translates multiple occurrences in a single pattern" do
      assert RegexExt.translate_ecma_regex("\\p{Letter}\\p{Number}") == "\\p{L}\\p{N}"
    end

    test "translates names embedded inside a larger pattern" do
      assert RegexExt.translate_ecma_regex("^[\\p{Letter}\\p{Mark}]{1,3}$") == "^[\\p{L}\\p{M}]{1,3}$"
    end
  end

  describe "translate_ecma_regex/1 equals-forms" do
    test "rewrites gc=<long> to a lone short code" do
      assert RegexExt.translate_ecma_regex("\\p{gc=Letter}") == "\\p{L}"
    end

    test "rewrites General_Category=<long> to a lone short code" do
      assert RegexExt.translate_ecma_regex("\\p{General_Category=Letter}") == "\\p{L}"
    end

    test "rewrites the equals-form even when the value is already short" do
      # PCRE2 rejects `\p{gc=L}` despite the value being short, so the equals
      # syntax itself must be removed.
      assert RegexExt.translate_ecma_regex("\\p{gc=L}") == "\\p{L}"
      assert %Regex{} = compile!("\\p{gc=L}")
    end

    test "rewrites the negated equals-form" do
      assert RegexExt.translate_ecma_regex("\\P{General_Category=Uppercase_Letter}") == "\\P{Lu}"
    end
  end

  describe "translate_ecma_regex/1 passthrough" do
    test "leaves short General_Category names unchanged" do
      for {_long, short} <- @general_category do
        pattern = "\\p{#{short}}"
        assert RegexExt.translate_ecma_regex(pattern) == pattern
      end
    end

    test "leaves script names unchanged (PCRE2 already accepts them)" do
      for pattern <- ["\\p{Latin}", "\\p{Latn}", "\\p{Script=Latin}", "\\p{Greek}"] do
        assert RegexExt.translate_ecma_regex(pattern) == pattern
        assert %Regex{} = compile!(pattern)
      end
    end

    test "leaves binary property names unchanged" do
      for pattern <- ["\\p{Alphabetic}", "\\p{Alpha}", "\\p{White_Space}", "\\p{Any}"] do
        assert RegexExt.translate_ecma_regex(pattern) == pattern
        assert %Regex{} = compile!(pattern)
      end
    end

    test "leaves patterns without property escapes unchanged" do
      for pattern <- ["", "^abc$", "[a-z]+\\d{2,4}", "ab\\.cd", "(foo|bar)?"] do
        assert RegexExt.translate_ecma_regex(pattern) == pattern
      end
    end

    test "is idempotent on already-translated patterns" do
      once = RegexExt.translate_ecma_regex("^\\p{Letter}\\p{gc=Number}$")
      assert RegexExt.translate_ecma_regex(once) == once
    end
  end

  describe "translate_ecma_regex/1 produces semantically correct regexes" do
    test "letter category matches letters and rejects digits" do
      re = compile!("^\\p{Letter}+$")
      assert Regex.match?(re, "abcXYZ")
      refute Regex.match?(re, "abc123")
    end

    test "decimal number category matches digits and rejects letters" do
      re = compile!("^\\p{Decimal_Number}+$")
      assert Regex.match?(re, "0123456789")
      refute Regex.match?(re, "12a")
    end

    test "negated letter category matches non-letters" do
      re = compile!("^\\P{Letter}+$")
      assert Regex.match?(re, "1234")
      refute Regex.match?(re, "12a4")
    end

    test "uppercase letter via equals-form matches only uppercase" do
      re = compile!("^\\p{General_Category=Uppercase_Letter}+$")
      assert Regex.match?(re, "ABC")
      refute Regex.match?(re, "ABc")
    end
  end

  describe "translate_ecma_regex/1 malformed property escapes" do
    test "leaves an unclosed property escape untouched" do
      assert RegexExt.translate_ecma_regex("^\\p{Letter") == "^\\p{Letter"
      assert RegexExt.translate_ecma_regex("\\P{gc=L") == "\\P{gc=L"
    end

    test "leaves empty braces untouched" do
      assert RegexExt.translate_ecma_regex("\\p{}") == "\\p{}"
    end

    test "translates a valid escape but leaves a later unclosed one untouched" do
      assert RegexExt.translate_ecma_regex("\\p{Letter}\\p{Number") == "\\p{L}\\p{Number"
    end
  end

  describe "compile_bounded_regex/1" do
    test "returns a regex matching the same subjects as compile_ecma_regex/1" do
      pattern = "^\\d+\\s.$"
      assert {:ok, ecma} = RegexExt.compile_ecma_regex(pattern)
      assert {:ok, {regex, depth_limit}} = RegexExt.compile_bounded_regex(pattern)
      assert %Regex{} = regex
      assert is_integer(depth_limit)

      for subject <- ["12 x", "1\u2028x", "٤٢ x", "12 \n", "12x", "12 x\n", ""] do
        assert Regex.match?(ecma, subject) == Regex.match?(regex, subject),
               "expected the same result as compile_ecma_regex/1 on #{inspect(subject)}"
      end
    end

    test "returns the same error as compile_ecma_regex/1 for a pattern JSV refuses" do
      assert {:error, message} = RegexExt.compile_ecma_regex("a]")
      assert {:error, ^message} = RegexExt.compile_bounded_regex("a]")
    end

    test "returns the same error as compile_ecma_regex/1 for a pattern PCRE2 rejects" do
      assert {:error, reason} = RegexExt.compile_ecma_regex("(a")
      assert {:error, ^reason} = RegexExt.compile_bounded_regex("(a")
    end
  end

  describe "compile_bounded_regex/1, the depth limit follows the capturing group count" do
    test "no capturing group" do
      assert {:ok, {_, 155_344}} = RegexExt.compile_bounded_regex("^a+$")
    end

    test "one plain group" do
      assert {:ok, {_, 139_810}} = RegexExt.compile_bounded_regex("(a)")
    end

    test "255 capturing groups" do
      assert {:ok, {_, 5_295}} = RegexExt.compile_bounded_regex(String.duplicate("(a)", 255))
    end

    test "the count is the one the walk keeps for the 255-group cap" do
      assert {:ok, {_, 139_810}} = RegexExt.compile_bounded_regex("(?<n>a)(?:a)(?=a)(?<=a)")
    end
  end

  describe "bounded_match?/2 with the depth limit of compile_bounded_regex/1" do
    test "throws when the match needs a deeper backtracking than the depth limit" do
      compiled = bounded!("^([a-z]+,)*[a-z]+$")
      subject = String.duplicate("abc,", 100_000) <> "abc"
      assert {RegexExt, :budget_exhausted} == catch_throw(RegexExt.bounded_match?(compiled, subject))
    end

    test "matches the same pattern on a 100 KB list" do
      compiled = bounded!("^([a-z]+,)*[a-z]+$")
      assert RegexExt.bounded_match?(compiled, String.duplicate("abc,", 25_000) <> "abc")
    end

    test "applies the depth stored for 250 groups" do
      # The current code matches this subject within its limits, with 69 MB.
      compiled = bounded!("^(?:" <> String.duplicate("()", 250) <> "a)*$")
      subject = String.duplicate("a", 30)
      assert {RegexExt, :budget_exhausted} == catch_throw(RegexExt.bounded_match?(compiled, subject))
    end
  end

  describe "match?/2" do
    test "behaves like Regex.match?/2 on regular patterns" do
      re = bounded!("^[a-z]+-\\d+$")
      assert RegexExt.bounded_match?(re, "abc-123")
      refute RegexExt.bounded_match?(re, "abc-")
      refute RegexExt.bounded_match?(re, "")
    end

    test "matches unicode subjects" do
      re = bounded!("^\\p{L}+$")
      assert RegexExt.bounded_match?(re, "héllø")
      refute RegexExt.bounded_match?(re, "héllø1")
    end

    test "matches subjects far larger than the base budget" do
      # Alternations create a backtracking point on every character, so this
      # exercises the per-byte scaling of the budget.
      re = bounded!("^(a|b)*$")
      assert RegexExt.bounded_match?(re, String.duplicate("ab", 25_000))
      refute RegexExt.bounded_match?(re, String.duplicate("ab", 25_000) <> "!")
    end

    test "aborts catastrophic backtracking instead of consuming the full PCRE2 budget" do
      # Regex.match?/2 needs ~200ms on this input (PCRE2 default match limit);
      # the size-scaled budget aborts it in well under a millisecond.
      re = bounded!("^(a+)+$")
      subject = String.duplicate("a", 3000) <> "!"

      {us, thrown} = :timer.tc(fn -> catch_throw(RegexExt.bounded_match?(re, subject)) end)
      assert {RegexExt, :budget_exhausted} == thrown

      assert us < 100_000
    end

    test "throws when the budget is exhausted on a matching subject" do
      {regex, _} = re = bounded!("^(?:(a+)+b|a+!)$")
      subject = String.duplicate("a", 20) <> "!"
      assert Regex.match?(regex, subject)
      assert {RegexExt, :budget_exhausted} == catch_throw(RegexExt.bounded_match?(re, subject))
      assert RegexExt.bounded_match?(re, "aaa!")
    end
  end

  describe "translate_ecma_regex/1 property markers without braces" do
    test "leaves a bare \\p / \\P at end of string untouched" do
      assert RegexExt.translate_ecma_regex("\\p") == "\\p"
      assert RegexExt.translate_ecma_regex("\\P") == "\\P"
      assert RegexExt.translate_ecma_regex("x\\p") == "x\\p"
    end

    test "leaves a \\p / \\P not followed by a brace untouched" do
      assert RegexExt.translate_ecma_regex("a\\pb") == "a\\pb"
      assert RegexExt.translate_ecma_regex("a\\Pb") == "a\\Pb"
    end
  end

  describe "compile_ecma_regex/1, then matching a subject" do
    test "an unescaped dot matches the other characters PCRE2 may treat as newlines" do
      re = ecma!("^.$")
      assert Regex.match?(re, "\v")
      assert Regex.match?(re, "\f")
      assert Regex.match?(re, "\u0085")
    end

    test "a quantified unescaped dot stays one atom" do
      re = ecma!("^a.+b$")
      assert Regex.match?(re, "axyb")
      refute Regex.match?(re, "ax\ryb")
      refute Regex.match?(re, "ax\u2028yb")
    end

    test "an unescaped dot matches a code point outside the BMP" do
      re = ecma!("^.$")
      assert Regex.match?(re, "😀")
    end

    test "an escaped dot is a literal dot" do
      re = ecma!(~S"^a\.b$")
      assert Regex.match?(re, "a.b")
      refute Regex.match?(re, "axb")
    end

    test "a dot after an escaped backslash is a wildcard" do
      re = ecma!(~S"^\\.$")
      assert Regex.match?(re, "\\x")
      refute Regex.match?(re, "\\\r")
    end

    test "a dot inside a character class is literal" do
      re = ecma!("^[.]$")
      assert Regex.match?(re, ".")
      refute Regex.match?(re, "x")
    end

    test "a dot in a character class after an escaped ] is literal" do
      re = ecma!(~S"^[\].]$")
      assert Regex.match?(re, ".")
      assert Regex.match?(re, "]")
      refute Regex.match?(re, "x")
    end

    test "a dot after a character class ending with an escaped backslash is a wildcard" do
      re = ecma!(~S"^[\\].$")
      assert Regex.match?(re, "\\x")
      refute Regex.match?(re, "\\\r")
    end

    test "a dot in a character class after a property escape stays literal" do
      re = ecma!(~S"^[\p{Letter}.]+$")
      assert Regex.match?(re, "a.b")
      refute Regex.match?(re, "a\rb")
    end

    test "a dot next to a property escape: both are translated" do
      re = ecma!(~S"^\p{Letter}.$")
      assert Regex.match?(re, "ax")
      refute Regex.match?(re, "a\r")
    end
  end

  describe "compile_ecma_regex/1, then matching a subject: \\u escapes" do
    test "\\uXXXX outside a class" do
      re = ecma!(~S"^\u0041$")
      assert Regex.match?(re, "A")
      refute Regex.match?(re, "B")
    end

    test "\\uXXXX as range ends in a class" do
      re = ecma!(~S"^[\u4e00-\u9fa5]+$")
      assert Regex.match?(re, "中文")
      refute Regex.match?(re, "a")
    end

    test "\\u{...} outside a class" do
      re = ecma!(~S"^\u{1F600}$")
      assert Regex.match?(re, "😀")
      refute Regex.match?(re, "😁")
    end

    test "\\u{...} as range ends in a class" do
      re = ecma!(~S"^[\u{1F600}-\u{1F64F}]$")
      assert Regex.match?(re, "😃")
      refute Regex.match?(re, "a")
    end

    test "a surrogate pair outside a class" do
      re = ecma!(~S"^\uD83D\uDE00$")
      assert Regex.match?(re, "😀")
    end

    test "a surrogate pair as range ends" do
      re = ecma!(~S"^[\uD83D\uDE00-\uD83D\uDE4F]$")
      assert Regex.match?(re, "😃")
      refute Regex.match?(re, "a")
    end

    test "a surrogate pair in a class" do
      re = ecma!(~S"^[\uD83D\uDE00a]$")
      assert Regex.match?(re, "😀")
      assert Regex.match?(re, "a")
      refute Regex.match?(re, "😁")
    end

    test "an escape of a syntax character is that literal character" do
      re = ecma!(~S"^\u002E$")
      assert Regex.match?(re, ".")
      refute Regex.match?(re, "a")

      re = ecma!(~S"^[a\u002Dz]$")
      assert Regex.match?(re, "-")
      refute Regex.match?(re, "b")

      re = ecma!(~S"^[\u005D]$")
      assert Regex.match?(re, "]")

      re = ecma!(~S"^\u0028\u002A$")
      assert Regex.match?(re, "(*")
    end

    test "a lone surrogate is refused" do
      assert_refused(~S"^\uD800$")
    end

    test "malformed escapes are refused, not raised" do
      for pattern <- [
            ~S"^\u12$",
            ~S"^\u$",
            ~S"^\u{}$",
            ~S"^\u{110000}$",
            ~S"^[\uD800]$",
            ~S"^\uD83DA$",
            ~S"^(?<n>a)\k<n$",
            ~S"^\uZZZZ$",
            ~S"^\u00G1$",
            ~S"^\uDC00$",
            ~S"^\uD83D\u0041$"
          ] do
        assert_refused(pattern)
      end
    end

    test "a pattern that is not valid UTF-8 is refused, not raised" do
      assert_refused(<<?^, 0xFF, ?$>>)
    end

    test "an escaped backslash before u" do
      re = ecma!(~S"^\\u0041$")
      assert Regex.match?(re, ~S"\u0041")
      refute Regex.match?(re, "A")
    end
  end

  describe "compile_ecma_regex/1, then matching a subject: \\s and \\S" do
    # ECMA-262 WhiteSpace and LineTerminator code points.
    @ecma_spaces Enum.concat([
                   0x09..0x0D,
                   [0x20, 0xA0, 0x1680],
                   0x2000..0x200A,
                   [0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF]
                 ])

    @space_edges Enum.concat([
                   [0x85, 0x180E, 0x0000],
                   0x08..0x0E,
                   0x1F..0x21,
                   0x9F..0xA1,
                   0x167F..0x1681,
                   0x1FFF..0x200B,
                   0x2027..0x202A,
                   0x202E..0x2030,
                   0x205E..0x2060,
                   0x2FFF..0x3001,
                   0xFEFE..0xFF00,
                   [0x10FFFF]
                 ])

    test "\\s in a class with another member" do
      re = ecma!(~S"^[\sa]$")
      assert Regex.match?(re, "\uFEFF")
      assert Regex.match?(re, "a")
      refute Regex.match?(re, "\u0085")
    end

    test "on U+0085, U+180E and the edges of the ECMA set" do
      space = ecma!(~S"^\s$")
      non_space = ecma!(~S"^\S$")
      class_space = ecma!(~S"^[\s]$")
      negated_non_space = ecma!(~S"^[^\S]$")
      class_non_space = ecma!(~S"^[\S]$")
      negated_space = ecma!(~S"^[^\s]$")
      any = ecma!(~S"^[\s\S]$")

      for cp <- @space_edges do
        subject = <<cp::utf8>>
        expected = cp in @ecma_spaces
        negated = not expected
        label = "U+" <> Integer.to_string(cp, 16)

        assert expected == Regex.match?(space, subject), "\\s on #{label}"
        assert expected == Regex.match?(class_space, subject), "[\\s] on #{label}"
        assert expected == Regex.match?(negated_non_space, subject), "[^\\S] on #{label}"
        assert negated == Regex.match?(non_space, subject), "\\S on #{label}"
        assert negated == Regex.match?(class_non_space, subject), "[\\S] on #{label}"
        assert negated == Regex.match?(negated_space, subject), "[^\\s] on #{label}"
        assert Regex.match?(any, subject), "[\\s\\S] on #{label}"
      end
    end
  end

  describe "compile_ecma_regex/1, then matching a subject: \\v" do
    test "outside a class" do
      re = ecma!(~S"^\v$")
      assert Regex.match?(re, "\u000B")
      refute Regex.match?(re, "\n")
    end

    test "in a class" do
      re = ecma!(~S"^[\v]$")
      assert Regex.match?(re, "\u000B")
      refute Regex.match?(re, "\r")
    end
  end

  describe "compile_ecma_regex/1, then matching a subject: [] and [^]" do
    test "[] never matches" do
      refute Regex.match?(ecma!(~S"^[]$"), "a")
      assert Regex.match?(ecma!(~S"^a[]*b$"), "ab")
    end

    test "[^] matches any code point" do
      re = ecma!(~S"^[^]$")
      assert Regex.match?(re, "\n")
      assert Regex.match?(re, "😀")
      assert Regex.match?(ecma!(~S"^[^]*$"), "a\r\nb")
    end

    test "a . after [^] is outside the class" do
      re = ecma!(~S"^[^].$")
      assert Regex.match?(re, "ab")
      refute Regex.match?(re, "a")
    end

    test "a . after [] is outside the class" do
      re = ecma!(~S"^(?:[].|a)$")
      assert Regex.match?(re, "a")
      refute Regex.match?(re, "]")
      refute Regex.match?(re, "]x")
    end
  end

  describe "compile_ecma_regex/1, then matching a subject: [ and ]" do
    test "a class starting with :" do
      re = ecma!(~S"^[:alpha:]$")
      assert Regex.match?(re, ":")
      assert Regex.match?(re, "a")
      refute Regex.match?(re, "b")
    end

    test "a class starting with . or =" do
      assert Regex.match?(ecma!(~S"^[.a.]$"), ".")
      assert Regex.match?(ecma!(~S"^[=a=]$"), "=")
    end

    test "a [ member" do
      assert Regex.match?(ecma!(~S"^[a[]$"), "[")

      re = ecma!(~S"^[[:alpha:]$")
      assert Regex.match?(re, "[")
      assert Regex.match?(re, "a")
      refute Regex.match?(re, "b")
    end

    test "a lone ] is refused" do
      for pattern <- [~S"^[[:alpha:]]$", ~S"^[^]]$", ~S"^[]a]$", ~S"^a]$"] do
        assert_refused(pattern)
      end
    end

    test "an escaped ] outside a class" do
      assert Regex.match?(ecma!(~S"^a\]$"), "a]")
    end
  end

  describe "compile_ecma_regex/1, then matching a subject: backreferences" do
    test "to a group not reached yet" do
      assert Regex.match?(ecma!(~S"^\1(a)$"), "a")
    end

    test "to a group in another alternative" do
      re = ecma!(~S"^(?:(a)|b)\1$")
      assert Regex.match?(re, "b")
      assert Regex.match?(re, "aa")
      refute Regex.match?(re, "ab")
    end

    test "\\0 is not a backreference" do
      assert Regex.match?(ecma!(~S"^\0$"), "\u0000")
    end

    test "a two-digit backreference" do
      re = ecma!(~S"^(a)(b)(c)(d)(e)(f)(g)(h)(i)(j)\10$")
      assert Regex.match?(re, "abcdefghijj")
      refute Regex.match?(re, "abcdefghija0")
    end

    test "named, to a group not captured" do
      re = ecma!(~S"^(?:(?<n>a)|b)\k<n>$")
      assert Regex.match?(re, "b")
      assert Regex.match?(re, "aa")
      refute Regex.match?(re, "ab")
    end

    test "named, with a non-ASCII group name" do
      re = ecma!(~S"^(?<é>a)\k<é>$")
      assert Regex.match?(re, "aa")
      refute Regex.match?(re, "ab")
    end
  end

  describe "compile_ecma_regex/1, then matching a subject: property aliases" do
    test "\\p{digit}" do
      re = ecma!(~S"^\p{digit}$")
      assert Regex.match?(re, "৪")
      assert Regex.match?(re, "1")
      refute Regex.match?(re, "a")
    end

    test "\\p{punct}" do
      re = ecma!(~S"^\p{punct}$")
      assert Regex.match?(re, "!")
      refute Regex.match?(re, "$")
    end

    test "\\p{cntrl}" do
      re = ecma!(~S"^\p{cntrl}$")
      assert Regex.match?(re, "\u0007")
      refute Regex.match?(re, "a")
    end

    test "\\p{Combining_Mark}" do
      re = ecma!(~S"^\p{Combining_Mark}$")
      assert Regex.match?(re, "\u0301")
      refute Regex.match?(re, "a")
    end

    test "an alias in the gc= form, negated" do
      re = ecma!(~S"^\P{gc=digit}$")
      assert Regex.match?(re, "a")
      refute Regex.match?(re, "1")
    end

    test "\\p{Assigned} and \\P{Assigned}" do
      assigned = ecma!(~S"^\p{Assigned}$")
      assert Regex.match?(assigned, "a")
      refute Regex.match?(assigned, "\u0378")

      unassigned = ecma!(~S"^\P{Assigned}$")
      assert Regex.match?(unassigned, "\u0378")
      refute Regex.match?(unassigned, "a")
    end
  end

  describe "compile_ecma_regex/1, then matching a subject: security" do
    test "a leading verb is refused" do
      assert_refused(~S"(*UCP)^\d$")
    end

    test "a verb inside the pattern is refused" do
      assert_refused(~S"^a(*SKIP)b$")
    end

    test "(* that is not a verb" do
      assert Regex.match?(ecma!(~S"^\(*$"), "((")
      assert Regex.match?(ecma!(~S"^[(*]+$"), "(*")
    end

    test "an unscoped option setting or unsetting a is refused" do
      assert_refused(~S"(?-aD)^\d$")
      assert_refused(~S"(?a)a")
    end

    test "an option reset with ^ is refused" do
      assert_refused(~S"(?^)a")
      assert_refused(~S"(?^i:a)")
    end

    test "a scoped option group touching a is refused" do
      assert_refused(~S"^(?-a:\d)$")
    end

    test "an option group mixing other options with a is refused" do
      assert_refused(~S"(?i-aD)^\d$")
      assert_refused(~S"^(?i-a:\d)$")
    end

    test "extended mode and inline comments are refused" do
      assert_refused(~S"(?x)a")
      assert_refused(~S"(?#c)a")
    end

    test "callouts are refused" do
      assert_refused(~S"(?C1)a")
      assert_refused(~S'^(?C"[")a(*ACCEPT)b$')
      assert_refused(~S"^(?C{[})(?-aD)\d$")
    end

    test "a control escape of [ hides nothing from the checks" do
      assert_refused(~S"^\c[(*ACCEPT)$")
    end

    test "quoted text is literal and hides nothing from the checks" do
      assert Regex.match?(ecma!(~S"^\Q(*]\E$"), "(*]")
      assert_refused(~S"^\Q[\E(*UCP)\d$")
    end

    test "quoted text without \\E is literal up to the end of the pattern" do
      re = ecma!(~S"^\Qa.b$")
      assert Regex.match?(re, "a.b$")
      refute Regex.match?(re, "axb")
    end

    test "a named backreference whose name holds ) is refused" do
      assert_refused(~S"^(?<a>x)\k<a)|(?<b>y>$")
    end

    test "other inline options stay accepted" do
      assert Regex.match?(ecma!(~S"^(?i)abc$"), "ABC")
    end

    test "lookaheads holding a stay accepted" do
      re = ecma!(~S"^(?!admin$)[a-z]+$")
      assert Regex.match?(re, "bob")
      refute Regex.match?(re, "admin")
    end
  end

  describe "compile_ecma_regex/1, then matching a subject: security, capturing groups" do
    test "255 capturing groups compile" do
      ecma!(String.duplicate("(a)", 255))
    end

    test "256 capturing groups are refused" do
      assert_refused(String.duplicate("(a)", 256))
    end

    test "255 groups plus one named group are refused, for each named syntax" do
      for named <- ["(?<n>a)", "(?P<n>a)", "(?'n'a)"] do
        assert_refused(String.duplicate("(a)", 255) <> named)
      end
    end

    test "300 non-capturing groups or lookbehinds compile" do
      for group <- ["(?:a)", "(?<=a)", "(?<!a)"] do
        ecma!(String.duplicate(group, 300))
      end
    end
  end

  describe "translate_ecma_regex/1 with a refused pattern" do
    test "raises an ArgumentError" do
      assert_raise ArgumentError, fn -> RegexExt.translate_ecma_regex("a]") end
      assert_raise ArgumentError, fn -> RegexExt.translate_ecma_regex("(*UCP)a") end
    end
  end
end
