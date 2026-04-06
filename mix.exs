defmodule ExCavator.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/onnimonni/excavator"

  def project do
    [
      app: :excavator,
      version: @version,
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description: description(),
      package: package(),
      source_url: @source_url,
      test_coverage: [summary: [threshold: 80]]
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp description do
    "Excavate JavaScript variable values from HTML script tags using AST parsing. " <>
      "Supports var/let/const declarations, window.* assignments, JSON.parse() calls, " <>
      "and nested objects/arrays — no regex needed."
  end

  defp package do
    [
      name: "excavator",
      licenses: ["MIT"],
      links: %{"GitHub" => @source_url},
      maintainers: ["Onni Hakala"]
    ]
  end

  defp deps do
    [
      {:floki, "~> 0.37"},
      {:igniter_js, "~> 0.4.6"},
      {:jason, "~> 1.4"},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false}
    ]
  end
end
