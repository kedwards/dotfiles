return {
  init_options = {
    showSuggestionsAsSnippets = true,
    html = { options = { ["bem.enabled"] = true, ["bem.modifier"] = "--" } },
    jsx = {
      options = {
        ["bem.enabled"] = true,
        ["jsx.enabled"] = true,
        ["output.selfClosingStyle"] = "xhtml",
      },
    },
  },
}
