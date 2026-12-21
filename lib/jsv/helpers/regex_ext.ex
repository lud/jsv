defmodule JSV.Helpers.RegexExt do
  @moduledoc ~S"""
  Helpers to compile and run ECMA-262 regular expressions with Erlang's regex
  engine.

  JSON Schema `pattern`, `patternProperties` and the `regex` format use the
  ECMA-262 dialect with the `u` flag. JSV compiles those patterns with `:re`
  (PCRE2) through `compile_ecma_regex/1`, which first rewrites the parts PCRE2
  reads differently with `translate_ecma_regex/1`:

  * `\uXXXX` and `\u{X...}` escapes, including surrogate pairs written as two
    `\u` escapes, become the code point they denote.
  * `\s` and `\S` match the ECMA-262 WhiteSpace and LineTerminator characters,
    and `\v` matches U+000B.
  * `.` matches any code point except `\n`, `\r`, U+2028 and U+2029.
  * `[]` matches nothing and `[^]` matches any code point. A `[` inside a
    character class is a literal character.
  * A backreference to a group that has not captured yet, or that belongs to
    another alternative, matches the empty string. Inside a repeated group, a
    backreference sees the capture of the latest iteration that set it.
  * Long General_Category names (`\p{Letter}`, `\p{gc=Decimal_Number}`), the
    aliases `digit`, `punct`, `cntrl` and `Combining_Mark`, and the `Assigned`
    property become the names PCRE2 understands.

  The compiled regex keeps `\d`, `\w` and `\b` ASCII-only, as in ECMA-262, and
  `$` matches only at the very end of the subject.

  ### Refused patterns

  Some patterns would change how JSV runs them, or would be read differently by
  JSV and PCRE2. JSV refuses them: `translate_ecma_regex/1` raises an
  `ArgumentError` and `compile_ecma_regex/1` returns an error. A schema using
  such a pattern in `pattern` or `patternProperties` fails to build, and the
  `regex` format reports it as invalid. The refused patterns are those holding:

  * an unescaped `]` outside a character class;
  * a PCRE2 verb or start-of-pattern option such as `(*UCP)` or
    `(*LIMIT_MATCH=10)`, a callout `(?C...)` or an inline comment `(?#...)`;
  * an inline option group that sets or unsets the `a` options or `x`, or that
    resets options with `^`, such as `(?-aD)` or `(?^)`;
  * more than 255 capturing groups;
  * a malformed `\u` escape or a lone surrogate escape;
  * invalid UTF-8.

  Other PCRE2 syntax, such as `(?i)` or `\A`, compiles with its PCRE2 meaning.

  ### Matching

  `bounded_match?/2` runs a regex compiled with `compile_bounded_regex/1` under
  two limits, which protect validation from patterns that run away on crafted
  data:

  * A backtracking budget proportional to the subject size. It stops patterns
    that backtrack catastrophically, such as `^(a+)+$`.
  * A memory budget of 64 MiB per match. PCRE2 keeps a backtracking frame for
    each level of depth, and a frame grows with the number of capturing groups,
    so `compile_bounded_regex/1` turns the budget into a depth limit for each
    pattern.

  When a match exhausts either limit, the engine could not tell whether the
  subject matches. `bounded_match?/2` then throws
  `{JSV.Helpers.RegexExt, :budget_exhausted}`, and the `pattern` and
  `patternProperties` keywords report an `:indeterminate_pattern` validation
  error.

  A pattern that keeps a backtracking point for each repetition of a group uses
  one level of depth per repetition, so long subjects reach the limit. For
  instance, `^([a-z]+,)*[a-z]+$` is indeterminate on subjects over about 280 KB,
  and `^(a|b)*$` on subjects over about 70 KB. A repeated character class such
  as `^[ab]*$` matches subjects of any size.

  The memory budget applies to each match: account for it in the number of
  validations your application runs at once.
  """

  @doc ~S"""
  Rewrites an ECMA-262 regular expression into a pattern for Erlang's `:re`
  engine.

  The result keeps the meaning the pattern has in ECMA-262 with the `u` flag,
  as described in the module documentation. Use `compile_ecma_regex/1` to get a
  compiled regex directly.

      iex> JSV.Helpers.RegexExt.translate_ecma_regex("^\\p{Letter}+$")
      "^\\p{L}+$"

  Escapes and constructs that PCRE2 reads differently are rewritten, and the
  rest of the pattern is copied as is.

      iex> JSV.Helpers.RegexExt.translate_ecma_regex("^\\u0041.$")
      "^\\x{41}[^\\n\\r\\x{2028}\\x{2029}]$"

      iex> JSV.Helpers.RegexExt.translate_ecma_regex("^\\p{Script=Latin}+$")
      "^\\p{Script=Latin}+$"

  Raises an `ArgumentError` for a pattern JSV refuses (see "Refused patterns" in
  the module documentation).

      iex> JSV.Helpers.RegexExt.translate_ecma_regex("a]")
      ** (ArgumentError) unsupported regular expression: unescaped ] outside of a character class
  """
  @spec translate_ecma_regex(binary) :: binary
  def translate_ecma_regex(ecma_regex) when is_binary(ecma_regex) do
    {translated, _groups} = translate_counting_groups(ecma_regex)
    translated
  end

  defp translate_counting_groups(ecma_regex) do
    if not String.valid?(ecma_regex) do
      refuse("the pattern is not valid UTF-8")
    end

    parse_translate(ecma_regex, <<>>, %{in_class?: false, groups: 0})
  end

  # PCRE2 10.43+ (OTP 28) can make \d, \w and \b ASCII-only while the "u" option keeps
  # Unicode semantics for everything else. Older PCRE versions don't know these options.
  # "u" is [:unicode, :ucp]. In ECMA-262 `$` does not match before a trailing newline.
  @compile_opts [:unicode, :ucp, :dollar_endonly]

  @ascii_classes (case Regex.compile("(?aD)(?aW)", "u") do
                    {:ok, _} -> "(?aD)(?aW)"
                    {:error, _} -> ""
                  end)

  @doc ~S"""
  Compiles an ECMA-262 regular expression into a `Regex`.

  The pattern is rewritten with `translate_ecma_regex/1`, then compiled with
  Unicode semantics. As in ECMA-262, `\d`, `\w` and `\b` only match ASCII
  characters, while `.`, `\s` and property escapes such as `\p{L}` match Unicode
  code points.

      iex> {:ok, re} = JSV.Helpers.RegexExt.compile_ecma_regex("^\\d+$")
      iex> {Regex.match?(re, "42"), Regex.match?(re, "٤٢")}
      {true, false}

  Returns `{:error, reason}` for a pattern JSV refuses (see "Refused patterns" in
  the module documentation), with the refusal message as `reason`. For a pattern
  PCRE2 rejects, `reason` is the error returned by `Regex.compile/2`. Its offset
  counts bytes in the compiled source, which is the translated pattern preceded
  on OTP 28+ by the 10-byte `(?aD)(?aW)` prefix.

      iex> JSV.Helpers.RegexExt.compile_ecma_regex("(*UCP)\\d")
      {:error, "unsupported regular expression: PCRE2 verbs and pattern options are not supported"}

  The ASCII-only `\d`, `\w` and `\b` need OTP 28 or later (PCRE2 10.43). On
  older versions they match Unicode characters too.
  """
  @spec compile_ecma_regex(binary) :: {:ok, Regex.t()} | {:error, term}
  def compile_ecma_regex(ecma_regex) when is_binary(ecma_regex) do
    with {:ok, {regex, _depth_limit}} <- compile_bounded_regex(ecma_regex) do
      {:ok, regex}
    end
  end

  @memory_budget 64 * 1024 * 1024

  @doc ~S"""
  Compiles an ECMA-262 regular expression like `compile_ecma_regex/1`, and
  returns it with the depth limit that `bounded_match?/2` applies to it.

  The depth limit depends on the number of capturing groups in the pattern, so
  that a match stays within the memory budget described in "Matching" in the
  module documentation.

      iex> {:ok, {regex, depth_limit}} = JSV.Helpers.RegexExt.compile_bounded_regex("^(a|b)+$")
      iex> {Regex.match?(regex, "abba"), depth_limit}
      {true, 139810}

  Returns the same errors as `compile_ecma_regex/1`.
  """
  @spec compile_bounded_regex(binary) :: {:ok, {Regex.t(), pos_integer}} | {:error, term}
  def compile_bounded_regex(ecma_regex) when is_binary(ecma_regex) do
    {translated, groups} = translate_counting_groups(ecma_regex)

    with {:ok, regex} <- Regex.compile(@ascii_classes <> translated, @compile_opts) do
      {:ok, {regex, div(@memory_budget, 3 * (128 + 16 * (groups + 1)))}}
    end
  rescue
    e in ArgumentError -> {:error, e.message}
  end

  # Backtracking budget for a match. Legitimate matches consume roughly 3
  # steps per subject byte, so the per-byte factor leaves a wide margin while
  # keeping the budget linear in the subject size. Pathological patterns such
  # as ^(a+)+$ need an exponential number of steps and exhaust the budget
  # immediately. The cap is PCRE2's default MATCH_LIMIT.
  @base_match_limit 10_000
  @match_limit_per_byte 50
  @max_match_limit 10_000_000

  @doc ~S"""
  Returns whether a regex compiled with `compile_bounded_regex/1` matches
  `subject`, like `Regex.match?/2`, within the limits described in "Matching" in
  the module documentation.

  `compiled` is the `{regex, depth_limit}` tuple that `compile_bounded_regex/1`
  returns.

      iex> {:ok, compiled} = JSV.Helpers.RegexExt.compile_bounded_regex("^[a-z]+-\\d+$")
      iex> JSV.Helpers.RegexExt.bounded_match?(compiled, "abc-123")
      true

  Throws `{JSV.Helpers.RegexExt, :budget_exhausted}` when the match exhausts
  either limit: the engine could not tell whether the subject matches.

      iex> {:ok, compiled} = JSV.Helpers.RegexExt.compile_bounded_regex("^(a+)+$")
      iex> catch_throw(JSV.Helpers.RegexExt.bounded_match?(compiled, String.duplicate("a", 3000) <> "!"))
      {JSV.Helpers.RegexExt, :budget_exhausted}
  """
  @spec bounded_match?({Regex.t(), pos_integer}, binary) :: boolean
  def bounded_match?({%Regex{re_pattern: re_pattern}, depth_limit}, subject) when is_binary(subject) do
    limit = min(@max_match_limit, @base_match_limit + @match_limit_per_byte * byte_size(subject))

    opts = [{:match_limit, limit}, {:match_limit_recursion, depth_limit}, {:capture, :none}, :report_errors]

    case :re.run(subject, re_pattern, opts) do
      :match -> true
      :nomatch -> false
      {:error, reason} when reason in [:match_limit, :match_limit_recursion] -> throw({__MODULE__, :budget_exhausted})
    end
  end

  # ECMA-262 WhiteSpace and LineTerminator, and their complement.
  @ecma_space "\\x{9}-\\x{D}\\x{20}\\x{A0}\\x{1680}\\x{2000}-\\x{200A}\\x{2028}\\x{2029}\\x{202F}\\x{205F}\\x{3000}\\x{FEFF}"
  @ecma_not_space "\\x{0}-\\x{8}\\x{E}-\\x{1F}\\x{21}-\\x{9F}\\x{A1}-\\x{167F}\\x{1681}-\\x{1FFF}\\x{200B}-\\x{2027}\\x{202A}-\\x{202E}\\x{2030}-\\x{205E}\\x{2060}-\\x{2FFF}\\x{3001}-\\x{FEFE}\\x{FF00}-\\x{10FFFF}"

  defp parse_translate(<<?\\, p, ?{, rest::binary>>, acc, st) when p in [?p, ?P] do
    case take_until(rest, ?}, <<>>) do
      {:none, rest} ->
        {<<acc::binary, ?\\, p, ?{, rest::binary>>, st.groups}

      {class, <<?}, rest::binary>>} ->
        parse_translate(rest, <<acc::binary, translate_property(p, class)::binary>>, st)
    end
  end

  # Quoted text is literal for PCRE2, and the walk does not interpret it.
  defp parse_translate(<<?\\, ?Q, rest::binary>>, acc, st) do
    case :binary.split(rest, "\\E") do
      [quoted, rest] -> parse_translate(rest, <<acc::binary, "\\Q", quoted::binary, "\\E">>, st)
      [quoted] -> {<<acc::binary, "\\Q", quoted::binary>>, st.groups}
    end
  end

  defp parse_translate(<<?\\, ?u, rest::binary>>, acc, st) do
    {codepoint, rest} = take_unicode_escape(rest)
    parse_translate(rest, <<acc::binary, hex_escape(codepoint)::binary>>, st)
  end

  defp parse_translate(<<?\\, ?s, rest::binary>>, acc, %{in_class?: in_class?} = st) do
    parse_translate(rest, <<acc::binary, class_items(@ecma_space, in_class?)::binary>>, st)
  end

  defp parse_translate(<<?\\, ?S, rest::binary>>, acc, %{in_class?: in_class?} = st) do
    parse_translate(rest, <<acc::binary, class_items(@ecma_not_space, in_class?)::binary>>, st)
  end

  defp parse_translate(<<?\\, ?v, rest::binary>>, acc, st) do
    parse_translate(rest, <<acc::binary, hex_escape(0x0B)::binary>>, st)
  end

  # In ECMA-262 a backreference to a group that has not captured matches the empty string.
  defp parse_translate(<<?\\, d, _::binary>> = pattern, acc, %{in_class?: false} = st) when d in ?1..?9 do
    <<?\\, rest::binary>> = pattern
    {number, rest} = take_digits(rest, <<>>)
    parse_translate(rest, <<acc::binary, "(?(", number::binary, ")\\g{", number::binary, "})">>, st)
  end

  defp parse_translate(<<?\\, ?k, ?<, rest::binary>>, acc, %{in_class?: false} = st) do
    case take_until(rest, ?>, <<>>) do
      {:none, _} ->
        refuse("unterminated group name in \\k<")

      {name, <<?>, rest::binary>>} ->
        parse_translate(rest, <<acc::binary, "(?(<", name::binary, ">)\\k<", name::binary, ">)">>, st)
    end
  end

  defp parse_translate(<<?\\, ?c, c::utf8, rest::binary>>, acc, st) do
    parse_translate(rest, <<acc::binary, ?\\, ?c, c::utf8>>, st)
  end

  defp parse_translate(<<?\\, c::utf8, rest::binary>>, acc, st) do
    parse_translate(rest, <<acc::binary, ?\\, c::utf8>>, st)
  end

  defp parse_translate(<<?[, ?^, ?], rest::binary>>, acc, %{in_class?: false} = st) do
    parse_translate(rest, <<acc::binary, "[\\x{0}-\\x{10FFFF}]">>, st)
  end

  defp parse_translate(<<?[, ?], rest::binary>>, acc, %{in_class?: false} = st) do
    parse_translate(rest, <<acc::binary, "[^\\x{0}-\\x{10FFFF}]">>, st)
  end

  # PCRE2 reads "[:", "[." and "[=" as the start of a POSIX class or collating element.
  defp parse_translate(<<?[, c, rest::binary>>, acc, %{in_class?: false} = st) when c in [?:, ?., ?=] do
    parse_translate(rest, <<acc::binary, ?[, ?\\, c>>, %{st | in_class?: true})
  end

  defp parse_translate(<<?[, rest::binary>>, acc, %{in_class?: false} = st) do
    parse_translate(rest, <<acc::binary, ?[>>, %{st | in_class?: true})
  end

  defp parse_translate(<<?[, rest::binary>>, acc, %{in_class?: true} = st) do
    parse_translate(rest, <<acc::binary, ?\\, ?[>>, st)
  end

  defp parse_translate(<<?], rest::binary>>, acc, %{in_class?: true} = st) do
    parse_translate(rest, <<acc::binary, ?]>>, %{st | in_class?: false})
  end

  defp parse_translate(<<?], _::binary>>, _acc, %{in_class?: false}) do
    refuse("unescaped ] outside of a character class")
  end

  defp parse_translate(<<?., rest::binary>>, acc, %{in_class?: false} = st) do
    parse_translate(rest, <<acc::binary, "[^\\n\\r\\x{2028}\\x{2029}]">>, st)
  end

  defp parse_translate(<<?(, ?*, _::binary>>, _acc, %{in_class?: false}) do
    refuse("PCRE2 verbs and pattern options are not supported")
  end

  defp parse_translate(<<?(, ?\?, rest::binary>>, acc, %{in_class?: false} = st) do
    parse_translate(rest, <<acc::binary, ?(, ?\?>>, check_group_syntax(rest, st))
  end

  defp parse_translate(<<?(, rest::binary>>, acc, %{in_class?: false} = st) do
    parse_translate(rest, <<acc::binary, ?(>>, count_group(st))
  end

  defp parse_translate(<<c::utf8, rest::binary>>, acc, st) do
    parse_translate(rest, <<acc::binary, c::utf8>>, st)
  end

  defp parse_translate(<<>>, acc, st) do
    {acc, st.groups}
  end

  @spec refuse(binary) :: no_return()
  defp refuse(reason) do
    raise ArgumentError, "unsupported regular expression: " <> reason
  end

  @max_groups 255

  defp count_group(%{groups: groups} = st) when groups < @max_groups do
    %{st | groups: groups + 1}
  end

  defp count_group(_) do
    refuse("more than #{@max_groups} capturing groups")
  end

  # `rest` is the pattern after "(?". Returns the state after the group opening.
  defp check_group_syntax(<<?#, _::binary>>, _st) do
    refuse("inline comments are not supported")
  end

  defp check_group_syntax(<<?C, _::binary>>, _st) do
    refuse("callouts are not supported")
  end

  defp check_group_syntax(<<?<, c, _::binary>>, st) when c not in [?=, ?!] do
    count_group(st)
  end

  defp check_group_syntax(<<?P, ?<, _::binary>>, st) do
    count_group(st)
  end

  defp check_group_syntax(<<?', _::binary>>, st) do
    count_group(st)
  end

  defp check_group_syntax(rest, st) do
    {options, rest} = take_option_chars(rest, <<>>)

    case rest do
      <<end_char, _::binary>> when end_char in [?), ?:] ->
        if String.contains?(options, ["^", "a", "x"]) do
          refuse("inline options \"#{options}\" are not supported")
        end

      _ ->
        :ok
    end

    st
  end

  defp take_option_chars(<<c, rest::binary>>, acc) when c in ?a..?z or c in ?A..?Z or c in [?^, ?-] do
    take_option_chars(rest, <<acc::binary, c>>)
  end

  defp take_option_chars(rest, acc) do
    {acc, rest}
  end

  defp take_digits(<<d, rest::binary>>, acc) when d in ?0..?9 do
    take_digits(rest, <<acc::binary, d>>)
  end

  defp take_digits(rest, acc) do
    {acc, rest}
  end

  defp hex_escape(codepoint) do
    "\\x{" <> Integer.to_string(codepoint, 16) <> "}"
  end

  # Returns the code point denoted by the escape after "\u", with a surrogate pair
  # read as one code point.
  defp take_unicode_escape(<<?{, rest::binary>>) do
    with {digits, <<?}, rest::binary>>} <- take_until(rest, ?}, <<>>),
         codepoint when codepoint in 0..0x10FFFF and codepoint not in 0xD800..0xDFFF <- parse_hex(digits) do
      {codepoint, rest}
    else
      _ -> refuse("invalid \\u{...} escape")
    end
  end

  defp take_unicode_escape(<<digits::binary-size(4), rest::binary>>) do
    case parse_hex(digits) do
      high when high in 0xD800..0xDBFF -> take_low_surrogate(high, rest)
      codepoint when codepoint in 0..0xD7FF or codepoint in 0xE000..0xFFFF -> {codepoint, rest}
      _ -> refuse("invalid \\u escape")
    end
  end

  defp take_unicode_escape(_) do
    refuse("invalid \\u escape")
  end

  defp take_low_surrogate(high, <<?\\, ?u, digits::binary-size(4), rest::binary>>) do
    case parse_hex(digits) do
      low when low in 0xDC00..0xDFFF -> {0x10000 + (high - 0xD800) * 0x400 + (low - 0xDC00), rest}
      _ -> refuse("lone surrogate in \\u escape")
    end
  end

  defp take_low_surrogate(_, _) do
    refuse("lone surrogate in \\u escape")
  end

  defp parse_hex(<<>>) do
    :error
  end

  defp parse_hex(digits) do
    if hex_digits?(digits) do
      String.to_integer(digits, 16)
    else
      :error
    end
  end

  defp hex_digits?(<<c, rest::binary>>) when c in ?0..?9 or c in ?a..?f or c in ?A..?F do
    hex_digits?(rest)
  end

  defp hex_digits?(<<>>) do
    true
  end

  defp hex_digits?(_) do
    false
  end

  defp class_items(items, true) do
    items
  end

  defp class_items(items, false) do
    "[" <> items <> "]"
  end

  defp take_until(<<c::utf8, rest::binary>>, c, acc) do
    {acc, <<c, rest::binary>>}
  end

  defp take_until(<<char::utf8, rest::binary>>, c, acc) do
    take_until(rest, c, <<acc::binary, char::utf8>>)
  end

  defp take_until(<<>>, _, acc) do
    {:none, acc}
  end

  defp translate_property(p, "gc=" <> class) do
    <<?\\, p, ?{, translate_class(class)::binary, ?}>>
  end

  defp translate_property(p, "General_Category=" <> class) do
    <<?\\, p, ?{, translate_class(class)::binary, ?}>>
  end

  defp translate_property(?p, "Assigned") do
    "\\P{Cn}"
  end

  defp translate_property(?P, "Assigned") do
    "\\p{Cn}"
  end

  defp translate_property(p, class) do
    <<?\\, p, ?{, translate_class(class)::binary, ?}>>
  end

  defp translate_class(class)

  genecal_categories = [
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
    {"Unassigned", "Cn"},
    {"digit", "Nd"},
    {"punct", "P"},
    {"cntrl", "Cc"},
    {"Combining_Mark", "M"}
  ]

  Enum.each(genecal_categories, fn {long, short} ->
    defp translate_class(unquote(long)) do
      unquote(short)
    end
  end)

  defp translate_class(class) do
    class
  end
end
