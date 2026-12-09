defmodule CredoExt.Check.Readability.DoKeywordFunctionsLineConsistency do
  @moduledoc false
  #  d68364992b6c0ed927963ed78a1e5975
  use Credo.Check,
    id: "EX31001",
    category: :readability,
    base_priority: :high,
    tags: [:style],
    param_defaults: [],
    explanations: [
      check: """
      Ensures that if one function starting with `do:` keyword definition within the module spans multiple lines
      (i.e., `do:` on a new line), all keyword-style function definitions in that module must also put `do:` on a new line.

      https://github.com/rrrene/credo/blob/master/CHANGELOG.md#add-ids-to-checks,
      Checks are sorted by IDs, considering naming convention, the `ID` of this custom check is `EX31001`, where:
      - `EX` - standing for elixir
      - `3` - standing for category `readability`
      - `1` - standing for `Custom Credo Checks`, considering docs: `The second digit is always 0 for Credo's standard checks`
      - `001` - standing for a unique identifier (max 999 checks per `category` as per docs)

      ## Usage

      Add the needed custom check into to your `.credo.exs` file:

        ```elixir
      %{
        configs: [
          %{
            checks: %{
              enabled: [
                ..., # Other checks
                {CredoExt.Check.Readability.DoKeywordFunctionsLineConsistency, []}
              ]
            }
          }
        ]
      }
      ```

      ## Examples of different function definitions and how are they treated

      ```elixir
      defmodule SampleModule do
        #do on same line
        def get_type(%{type: type}), do: type |> Map.get(:coding) |> hd() |> Map.get(:code)

        #do on same line
        def get_type(%{
          type: type,
          value: value
        }), do: type |> Map.get(:coding) |> hd() |> Map.get(:code)

        #do on next line
        def get_type(%{
          type: :ok,
        }),
          do:  %{coding: [%{code: :ok}]} |> Map.get(:coding) |> hd() |> Map.get(:code)

        #do on same line
        def get_type(%{
          type: :ok_1,
        }), do:
           %{coding: [%{code: :ok_1}]} |> Map.get(:coding) |> hd() |> Map.get(:code)

        #do on same line
        def get_type(%{
          type: :ok_2,
        }), do: %{coding: [%{code: :ok_2}]}
          |> Map.get(:coding)
          |> hd()
          |> Map.get(:code)

        #do on same line
        def get_type(%{
          type: :ok_3,
        }), do: :ok_3

        #ignored because is a full body function
        def get_type(%{
          type: :ok_3,
        }) do
          :ok_3
        end

        # do on same line
        defp get_type(nil, nil), do: nil

        # do on same line
        defp get_type(%{
          item: "item"
        }, nil), do: nil

        # do on same line
        defp get_type(
          %{
            item: "item",
            item2: "item2"
          },
          %{another: "another"}
        ), do: nil

        # do on next line
        defp get_type(%{type: :test}, :ok),
          do: :ok

        # do on next line
        defp get_type(%{
          type: :test,
          value: :error
        }, :ok),
          do: :ok

        # ignored because it is a full body function
        defp get_type(%{
          type: :test,
          value: :error2
        }, :ok) do
          :ok
        end

        # ignored because it is a full body function
        defp get_type(%{
          type: :test,
          value: :error3
        }, :ok) do
          :ok
          |> to_string()
          |> IO.inspect(label: "---- ok ----", limit: :infinity)
        end

        # do on next line
        defp get_type(nil, :ok),
          do: :ok

        # do on next line
        defp get_type(nil, :err),
          do: :err
              |> to_string()
              |> IO.inspect(label: "---- io ----", limit: :infinity)
      end
      ```
      """,
      params: []
    ]

  alias Credo.SourceFile

  @doc """
  Runs the check on a source file using the supplied check parameters.

  ## Parameters

  - `source_file` - the source file to check.
  - `params` - the configured Credo check parameters.

  ## Examples

      iex> run(Credo.SourceFile.parse("defmodule Sample do; def ok, do: :ok; end", "sample.ex"), [])
      []
  """
  @impl Credo.Check
  @spec run(SourceFile.t(), Keyword.t()) :: [Credo.Issue.t()]
  def run(%SourceFile{} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)
    source = SourceFile.source(source_file)
    source_lines = source |> String.split("\n") |> List.to_tuple()

    case Code.string_to_quoted(source, columns: true, emit_warnings: false, literal_encoder: &encode_literal/2) do
      {:ok, ast} ->
        ast
        |> extract_function_definitions(source_lines)
        |> Enum.group_by(fn {module, _line_no, _format} -> module end)
        |> Enum.flat_map(fn {_module, functions} -> map_inconsistent_issues(functions, issue_meta) end)
        |> Enum.sort_by(& &1.line_no)

      {:error, _error} ->
        []
    end
  end

  defp encode_literal(literal, meta), do: {:ok, {:__block__, meta, [literal]}}

  defp extract_function_definitions(ast, source_lines) do
    {_ast, {_modules, functions}} =
      Macro.traverse(ast, {[], []}, &enter_node(&1, &2, source_lines), &leave_node/2)

    functions
  end

  defp enter_node({:defmodule, meta, _args} = node, {modules, functions}, _source_lines) do
    {node, {[{meta[:line], meta[:column]} | modules], functions}}
  end

  defp enter_node(
         {access, meta, [_head, [{{:__block__, keyword_meta, [:do]}, _body}]]} = node,
         {modules, functions},
         source_lines
       )
       when access in [:def, :defp] do
    if keyword_meta[:format] == :keyword do
      line = elem(source_lines, keyword_meta[:line] - 1)
      prefix = String.slice(line, 0, keyword_meta[:column] - 1)
      format = if String.trim(prefix) == "", do: :next_line, else: :same_line
      {node, {modules, [{modules, meta[:line], format} | functions]}}
    else
      {node, {modules, functions}}
    end
  end

  defp enter_node(node, acc, _source_lines), do: {node, acc}

  defp leave_node({:defmodule, _meta, _args} = node, {[_module | modules], functions}) do
    {node, {modules, functions}}
  end

  defp leave_node(node, acc), do: {node, acc}

  defp map_inconsistent_issues(functions, issue_meta) do
    formats = MapSet.new(functions, fn {_module, _line_no, format} -> format end)

    if MapSet.size(formats) > 1 do
      Enum.map(functions, fn {_module, line_no, _format} ->
        format_issue(
          issue_meta,
          message:
            "Inconsistent formatting: if one keyword-style function puts `do:` on a new line, " <>
              "all keyword-style functions in that module must put `do:` on a new line.",
          line_no: line_no
        )
      end)
    else
      []
    end
  end
end
