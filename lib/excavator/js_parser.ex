defmodule ExCavator.JsParser do
  @moduledoc false

  @spec parse(String.t()) :: {:ok, map()} | {:error, term()}
  def parse(js_code) do
    case IgniterJs.Parsers.Javascript.Parser.ast_to_estree(js_code) do
      {:ok, :ast_to_estree, estree} when is_map(estree) ->
        {:ok, estree}

      error ->
        {:error, {:js_parse_error, error}}
    end
  end
end
