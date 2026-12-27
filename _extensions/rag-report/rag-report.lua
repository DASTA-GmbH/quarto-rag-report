-- Render only structured findings. Never evaluate data as Markdown or HTML.
local function require_field(ok, message)
  assert(ok, "rag-report: " .. message)
end

local function escape(s)
  return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
           :gsub('"', "&quot;"):gsub("'", "&#39;"))
end

local function array(t)
  -- Pandoc preserves the distinction between an empty array and an object.
  return type(t) == "table" and pandoc.json.encode(t):sub(1, 1) == "["
end

local function text(s)
  return type(s) == "string" and s:find("%S") and not s:find("%c")
end

local function read_cases(name)
  require_field(type(name) == "string" and name:match("^[%w_%-][%w_%-%.]*%.json$"),
                "file must name a .json file beside the document")
  local f = io.open(name, "rb")
  require_field(f, "cannot open " .. name)
  local source = f:read(4194305)
  f:close()
  require_field(source and #source <= 4194304, "expected a nonempty file up to 4 MiB")
  local ok, cases = pcall(pandoc.json.decode, source)
  require_field(ok and array(cases) and #cases > 0, "expected a nonempty JSON array of cases")
  return cases
end

local stages = {
  hits = {"Search results", "Suchtreffer"},
  context = {"Model context", "Modellkontext"},
  citations = {"Citations", "Quellenangaben"},
  outcome = {"Outcome", "Antwortkategorie"}
}

local reasons = {
  ["missing required source"] = "Pflichtbeleg fehlt",
  ["access denied"] = "Kein Leserecht",
  ["not yet available"] = "Am Stichtag noch nicht verfügbar",
  ["unknown source"] = "Unbekannter Beleg",
  ["absent from previous stage"] = "In der vorigen Stufe nicht enthalten",
  ["unexpected citation"] = "Unerwartete Quellenangabe"
}

local function render(cases, lang)
  local de = lang == "de"
  local function tr(en, german) return de and german or en end
  local rows, seen = {}, {}
  local flagged, count = 0, 0
  for i, case in ipairs(cases) do
    local loc = "case " .. i
    require_field(type(case) == "table" and text(case.id), loc .. " needs an id")
    require_field(not seen[case.id], loc .. " repeats an id")
    seen[case.id] = true
    require_field(array(case.findings), loc .. " needs a findings array")
    local issues = {}
    for j, finding in ipairs(case.findings) do
      local where = loc .. ", finding " .. j
      require_field(type(finding) == "table" and stages[finding.Stage], where .. " has an invalid Stage")
      require_field(text(finding.Reason), where .. " needs a Reason")
      require_field(text(finding.ID) or (finding.ID == "" and finding.Stage == "outcome"),
                    where .. " needs an ID (empty only for outcome)")
      local reason = de and reasons[finding.Reason] or finding.Reason
      local id = finding.ID == "" and "" or '<span class="drr-id">' .. escape(finding.ID) .. '</span>'
      issues[j] = '<li><span class="drr-stage">' .. stages[finding.Stage][de and 2 or 1] ..
                  '</span>' .. id .. '<span>' .. escape(reason) .. '</span></li>'
    end
    local alert = #issues > 0
    count = count + #issues
    if alert then flagged = flagged + 1 end
    local status = alert and tr("Review", "Prüfen") or tr("Clear", "Unauffällig")
    local detail = alert and "<ul>" .. table.concat(issues) .. "</ul>" or
                  '<span class="drr-quiet">' .. tr("No findings", "Kein Befund") .. '</span>'
    rows[i] = '<li class="drr-case"><span class="drr-key">' .. escape(case.id) ..
              '</span><span class="drr-tag ' .. (alert and "drr-alert" or "drr-clear") .. '">' ..
              status .. '</span><div class="drr-detail">' .. detail .. '</div></li>'
  end
  local function metric(n, label)
    return '<div><dt>' .. label .. '</dt><dd>' .. n .. '</dd></div>'
  end
  return '<div class="drr" lang="' .. lang .. '"><dl>' ..
    metric(#cases, tr("Test cases", "Testfälle")) ..
    metric(flagged, tr("To review", "Zu prüfen")) ..
    metric(count, tr("Findings", "Befunde")) ..
    '</dl><ol>' .. table.concat(rows) .. '</ol><div class="drr-note">' ..
    tr("These checks cover source IDs and outcome labels. Review the answer text separately.",
       "Die Tests prüfen Belegkennungen und Antwortkategorien. Prüfen Sie den Antworttext separat.") ..
    '</div></div>'
end

function Div(el)
  if not el.classes:includes("rag-report") then return nil end
  require_field(quarto.doc.is_format("html"), "use HTML output")
  require_field(#el.content == 0, "the report div must be empty")
  local lang = el.attributes.lang or "en"
  require_field(lang == "de" or lang == "en", "lang must be de or en")
  local html = render(read_cases(el.attributes.file), lang)
  quarto.doc.add_html_dependency({
    name = "rag-report",
    version = "0.1.0",
    stylesheets = {"rag-report.css"}
  })
  return pandoc.RawBlock("html", html)
end
