defmodule ExCavatorTest do
  use ExUnit.Case

  describe "extract_all/1" do
    test "extracts variable declarations from script tags" do
      html = ~S[<html><script>var apiKey = "secret_key_890";</script></html>]

      assert {:ok, [%{name: "apiKey", value: "secret_key_890", source: :variable_declaration}]} =
               ExCavator.extract_all(html)
    end

    test "extracts window assignments" do
      html = ~S"""
      <html><script>
        window.__INITIAL_STATE__ = {"user_id": 123, "name": "Alice"};
      </script></html>
      """

      assert {:ok, [%{name: "window.__INITIAL_STATE__", value: value, source: :assignment}]} =
               ExCavator.extract_all(html)

      assert value == %{"user_id" => 123, "name" => "Alice"}
    end

    test "extracts JSON.parse pattern" do
      html = ~S|<html><script>const data = JSON.parse('{"items":[1,2,3]}');</script></html>|

      assert {:ok, [%{name: "data", value: %{"items" => [1, 2, 3]}}]} =
               ExCavator.extract_all(html)
    end

    test "extracts from multiple script tags" do
      html = ~S"""
      <html>
        <script>var a = 1;</script>
        <script>var b = "two";</script>
        <script src="external.js"></script>
      </html>
      """

      assert {:ok, results} = ExCavator.extract_all(html)
      assert length(results) == 2
      names = Enum.map(results, & &1.name)
      assert "a" in names
      assert "b" in names
    end

    test "skips script tags with src attribute" do
      html = ~S[<html><script src="app.js">var x = 1;</script></html>]
      assert {:ok, []} = ExCavator.extract_all(html)
    end

    test "handles nested objects and arrays" do
      html = ~S"""
      <html><script>
        var config = {
          api: {
            url: "https://example.com",
            timeout: 5000
          },
          features: ["auth", "billing"],
          enabled: true,
          count: null
        };
      </script></html>
      """

      assert {:ok, [%{name: "config", value: value}]} = ExCavator.extract_all(html)

      assert value == %{
               "api" => %{"url" => "https://example.com", "timeout" => 5000},
               "features" => ["auth", "billing"],
               "enabled" => true,
               "count" => nil
             }
    end

    test "handles multiple declarations in one statement" do
      html = ~S[<html><script>var x = 1, y = 2;</script></html>]

      assert {:ok, results} = ExCavator.extract_all(html)
      assert length(results) == 2
    end
  end

  describe "extract/2" do
    test "finds variable by exact name" do
      html = ~S[<html><script>var apiKey = "secret";</script></html>]
      assert {:ok, "secret"} = ExCavator.extract(html, "apiKey")
    end

    test "finds window assignment by full path" do
      html = ~S[<html><script>window.__STATE__ = {"ok": true};</script></html>]
      assert {:ok, %{"ok" => true}} = ExCavator.extract(html, "window.__STATE__")
    end

    test "finds window assignment by short name" do
      html = ~S[<html><script>window.__STATE__ = {"ok": true};</script></html>]
      assert {:ok, %{"ok" => true}} = ExCavator.extract(html, "__STATE__")
    end

    test "returns error when not found" do
      html = ~S[<html><script>var x = 1;</script></html>]
      assert {:error, :not_found} = ExCavator.extract(html, "missing")
    end

    test "returns last assignment for duplicate names" do
      html = ~S"""
      <html><script>
        var x = 1;
        x = 2;
      </script></html>
      """

      assert {:ok, 2} = ExCavator.extract(html, "x")
    end
  end

  describe "extract_from_js/1" do
    test "parses JS directly without HTML" do
      js = ~S[const token = "abc-xyz";]

      assert {:ok, [%{name: "token", value: "abc-xyz"}]} =
               ExCavator.extract_from_js(js)
    end

    test "handles let and const" do
      js = ~S"""
      let a = 1;
      const b = "two";
      """

      assert {:ok, results} = ExCavator.extract_from_js(js)
      assert length(results) == 2
    end
  end

  describe "real-world hydration patterns" do
    test "Next.js __NEXT_DATA__" do
      html = ~S"""
      <html>
        <script id="__NEXT_DATA__" type="application/json">{"props":{"pageProps":{"user":"alice"}}}</script>
        <script>
          window.__NEXT_DATA__ = {"props": {"pageProps": {"user": "alice"}}};
        </script>
      </html>
      """

      assert {:ok, value} = ExCavator.extract(html, "__NEXT_DATA__")
      assert value["props"]["pageProps"]["user"] == "alice"
    end

    test "negative numbers" do
      js = "var offset = -42;"
      assert {:ok, [%{value: -42}]} = ExCavator.extract_from_js(js)
    end

    test "template literal" do
      js = "var msg = `hello world`;"
      assert {:ok, [%{value: "hello world"}]} = ExCavator.extract_from_js(js)
    end

    test "boolean and null values" do
      js = "var a = true; var b = false; var c = null;"
      assert {:ok, results} = ExCavator.extract_from_js(js)
      values = Enum.map(results, & &1.value)
      assert values == [true, false, nil]
    end

    test "computed member expression with string key" do
      js = ~S|window["myKey"] = 42;|
      assert {:ok, [%{name: "window.myKey", value: 42}]} = ExCavator.extract_from_js(js)
    end

    test "skips unevaluable expressions" do
      js = "var x = someFunction();"
      assert {:ok, []} = ExCavator.extract_from_js(js)
    end

    test "skips var without init" do
      js = "var x;"
      assert {:ok, []} = ExCavator.extract_from_js(js)
    end

    test "skips invalid JSON.parse argument" do
      js = ~S|var x = JSON.parse('not json');|
      assert {:ok, []} = ExCavator.extract_from_js(js)
    end

    test "skips non-assignment operators" do
      js = "var x = 1; x += 2;"
      assert {:ok, [%{name: "x", value: 1}]} = ExCavator.extract_from_js(js)
    end

    test "handles nested member assignment" do
      js = ~S|window.app.config = {"debug": true};|

      assert {:ok, [%{name: "window.app.config", value: %{"debug" => true}}]} =
               ExCavator.extract_from_js(js)
    end

    test "handles object with numeric keys" do
      js = ~S|var x = {0: "zero", 1: "one"};|

      assert {:ok, [%{value: %{"0" => "zero", "1" => "one"}}]} =
               ExCavator.extract_from_js(js)
    end

    test "handles object with string keys" do
      js = ~S|var x = {"foo-bar": 1};|
      assert {:ok, [%{value: %{"foo-bar" => 1}}]} = ExCavator.extract_from_js(js)
    end

    test "skips unary minus on non-number" do
      js = ~S|var x = -"foo";|
      assert {:ok, []} = ExCavator.extract_from_js(js)
    end

    test "JSON.parse with unicode encoded values" do
      js = ~S|var x = JSON.parse('{"name":"\u00e9l\u00e8ve","city":"Montr\u00e9al"}');|
      assert {:ok, [%{name: "x", value: value}]} = ExCavator.extract_from_js(js)
      assert value == %{"name" => "\u00e9l\u00e8ve", "city" => "Montr\u00e9al"}
    end

    test "JSON.parse with nested unicode data" do
      js = ~S|var data = JSON.parse('{"users":[{"name":"caf\u00e9"},{"name":"\u00fcber"}]}');|
      assert {:ok, [%{value: %{"users" => users}}]} = ExCavator.extract_from_js(js)
      assert [%{"name" => "caf\u00e9"}, %{"name" => "\u00fcber"}] = users
    end

    test "handles empty HTML" do
      assert {:ok, []} = ExCavator.extract_all("<html></html>")
    end

    test "handles unparseable JS gracefully in HTML" do
      html = ~S[<html><script>this is not {{ valid JS at all</script></html>]
      assert {:ok, []} = ExCavator.extract_all(html)
    end

    test "matches deep dotted path by suffix" do
      js = ~S|window.app.deeply.nested = 42;|

      assert {:ok, results} = ExCavator.extract_from_js(js)
      assert [%{name: "window.app.deeply.nested"}] = results

      html = ~S[<html><script>window.app.deeply.nested = 42;</script></html>]
      assert {:ok, 42} = ExCavator.extract(html, "nested")
    end
  end
end
