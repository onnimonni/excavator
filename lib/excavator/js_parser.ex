defmodule ExCavator.JsParser do
  @moduledoc false

  @spec parse(String.t()) :: {:ok, map()} | {:error, term()}
  def parse(js_code) do
    case IgniterJs.Parsers.Javascript.Parser.ast_to_estree(js_code) do
      {:ok, :ast_to_estree, estree} when is_map(estree) ->
        {:ok, estree}

      {:error, :ast_to_estree, reason} ->
        {:error, {:js_parse_error, reason}}

      other ->
        {:error, {:unexpected_parser_result, other}}
    end
  end
end
