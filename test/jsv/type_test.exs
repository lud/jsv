defmodule JSV.TypeTest do
  use ExUnit.Case, async: true

  describe "a list of types" do
    test "casts a float with a zero fractional part when integer matches" do
      root = JSV.build!(%{type: [:integer, :string]})

      assert {:ok, 1} = JSV.validate(1.0, root)
      assert {:ok, "a"} = JSV.validate("a", root)
      assert {:error, %JSV.ValidationError{}} = JSV.validate(1.5, root)
    end
  end
end
