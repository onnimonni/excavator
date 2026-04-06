defmodule ExCavator.Html do
  @moduledoc false

  @spec extract_script_contents(String.t()) :: {:ok, [String.t()]} | {:error, term()}
  def extract_script_contents(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        scripts =
          document
          |> Floki.find("script:not([src])")
          |> Enum.flat_map(fn {_tag, _attrs, children} -> children end)
          |> Enum.filter(&is_binary/1)
          |> Enum.reject(&(String.trim(&1) == ""))

        {:ok, scripts}

      {:error, reason} ->
        {:error, {:html_parse_error, reason}}
    end
  end
end
