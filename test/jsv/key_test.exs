defmodule JSV.KeyTest do
  alias JSV.Key
  use ExUnit.Case, async: true

  defp format(key) do
    key |> Key.to_iodata() |> IO.chardata_to_string()
  end

  describe "to_iodata/1" do
    test "a namespace is the URL itself" do
      assert "http://example.com/schema" == format("http://example.com/schema")
    end

    test "the root namespace is an empty URL" do
      assert "" == format(:root)
    end

    test "a pointer is a JSON pointer in the URL fragment" do
      assert "http://example.com/schema#/$defs/user/items/0" ==
               format({:pointer, "http://example.com/schema", ["$defs", "user", "items", 0]})
    end

    test "a pointer in the root namespace has only the fragment" do
      assert "#/$defs/user" == format({:pointer, :root, ["$defs", "user"]})
    end

    test "slashes and tildes in pointer segments are escaped" do
      assert "http://example.com/schema#/properties/a~1b~0c" ==
               format({:pointer, "http://example.com/schema", ["properties", "a/b~c"]})
    end

    test "an anchor is the URL fragment" do
      assert "http://example.com/schema#user" == format({:anchor, "http://example.com/schema", "user"})
      assert "#user" == format({:anchor, :root, "user"})
    end

    test "a dynamic anchor is the URL fragment" do
      assert "http://example.com/schema#meta" == format({:dynamic_anchor, "http://example.com/schema", "meta"})
      assert "#meta" == format({:dynamic_anchor, :root, "meta"})
    end
  end
end
