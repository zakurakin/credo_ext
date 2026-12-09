defmodule CredoExt.Check.Readability.DoKeywordFunctionsLineConsistencyRegressionTest do
  use Credo.Test.Case

  alias CredoExt.Check.Readability.DoKeywordFunctionsLineConsistency

  setup do
    {:ok, _} = Application.ensure_all_started(:credo)
    :ok
  end

  describe "module-wide consistency" do
    test "reports public and private functions with different names" do
      """
      defmodule Sample do
        def first(:ok), do: :ok
        defp second(:ok),
          do: :ok
      end
      """
      |> to_source_file()
      |> run_check(DoKeywordFunctionsLineConsistency)
      |> assert_issues(fn issues -> assert Enum.sort(Enum.map(issues, & &1.line_no)) == [2, 3] end)
    end

    test "reports functions with different arities" do
      """
      defmodule Sample do
        def value(:ok), do: :ok
        def value(:ok, :other),
          do: :ok
      end
      """
      |> to_source_file()
      |> run_check(DoKeywordFunctionsLineConsistency)
      |> assert_issues(fn issues -> assert length(issues) == 2 end)
    end

    test "reports zero-arity functions with and without parentheses" do
      """
      defmodule Sample do
        def first, do: :ok
        def second(),
          do: :ok
      end
      """
      |> to_source_file()
      |> run_check(DoKeywordFunctionsLineConsistency)
      |> assert_issues(fn issues -> assert length(issues) == 2 end)
    end
  end

  describe "module boundaries" do
    test "allows different styles in sibling modules" do
      """
      defmodule First do
        def value(:ok), do: :ok
      end
      defmodule Second do
        def value(:ok),
          do: :ok
      end
      """
      |> to_source_file()
      |> run_check(DoKeywordFunctionsLineConsistency)
      |> refute_issues()
    end

    test "allows different styles in nested modules" do
      """
      defmodule Parent do
        def value(:ok), do: :ok
        defmodule Child do
          def value(:ok),
            do: :ok
        end
        def other(:ok), do: :ok
      end
      """
      |> to_source_file()
      |> run_check(DoKeywordFunctionsLineConsistency)
      |> refute_issues()
    end

    test "reports only the inconsistent module" do
      """
      defmodule Parent do
        def first(:ok), do: :ok
        defmodule Child do
          def value(:ok), do: :ok
        end
        def second(:ok),
          do: :ok
      end
      """
      |> to_source_file()
      |> run_check(DoKeywordFunctionsLineConsistency)
      |> assert_issues(fn issues ->
        assert Enum.sort(Enum.map(issues, & &1.line_no)) == [2, 6]
      end)
    end
  end

  describe "keyword location" do
    test "ignores do keywords inside argument strings" do
      """
      defmodule Sample do
        def value("a, do: b"),
          do: :ok
        def value(:other), do: :other
      end
      """
      |> to_source_file()
      |> run_check(DoKeywordFunctionsLineConsistency)
      |> assert_issues(fn issues -> assert length(issues) == 2 end)
    end

    test "ignores keyword arguments before the function body" do
      """
      defmodule Sample do
        def value([
          do: :ok
        ]), do: :ok
        def value(:other), do: :other
      end
      """
      |> to_source_file()
      |> run_check(DoKeywordFunctionsLineConsistency)
      |> refute_issues()
    end

    test "ignores do keywords in comments inside the function head" do
      """
      defmodule Sample do
        def value(
          # do: :ignored
          :ok
        ), do: :ok
        def value(:other), do: :other
      end
      """
      |> to_source_file()
      |> run_check(DoKeywordFunctionsLineConsistency)
      |> refute_issues()
    end

    test "compares the keyword with the closing line of a multiline head" do
      """
      defmodule Sample do
        def first(
          :ok
        ), do: :ok
        def second(:ok), do: :ok
      end
      """
      |> to_source_file()
      |> run_check(DoKeywordFunctionsLineConsistency)
      |> refute_issues()
    end

    test "keeps an inline keyword classified inline when its body starts on the next line" do
      """
      defmodule Sample do
        def first(:ok), do:
          :ok
        def second(:ok), do: :ok
      end
      """
      |> to_source_file()
      |> run_check(DoKeywordFunctionsLineConsistency)
      |> refute_issues()
    end

    test "handles multiline guards" do
      """
      defmodule Sample do
        def value(value)
            when is_atom(value), do: value
        def value(value) when is_binary(value),
          do: value
      end
      """
      |> to_source_file()
      |> run_check(DoKeywordFunctionsLineConsistency)
      |> assert_issues(fn issues -> assert length(issues) == 2 end)
    end

    test "ignores block functions with trailing comments" do
      """
      defmodule Sample do
        def first(:ok) do # block body
          [do: :ok]
        end
        def second(:ok), do: :ok
      end
      """
      |> to_source_file()
      |> run_check(DoKeywordFunctionsLineConsistency)
      |> refute_issues()
    end
  end

  describe "CRLF line endings" do
    test "reports mixed formatting" do
      "defmodule Sample do\r\n  def first(:ok), do: :ok\r\n  def second(:ok),\r\n    do: :ok\r\nend\r\n"
      |> to_source_file()
      |> run_check(DoKeywordFunctionsLineConsistency)
      |> assert_issues(fn issues -> assert length(issues) == 2 end)
    end

    test "ignores block functions" do
      "defmodule Sample do\r\n  def first(:ok) do\r\n    [do: :ok]\r\n  end\r\n  def second(:ok), do: :ok\r\nend\r\n"
      |> to_source_file()
      |> run_check(DoKeywordFunctionsLineConsistency)
      |> refute_issues()
    end
  end
end
