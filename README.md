# DASTA RAG Test Report

Find the stage where a source went missing in a retrieval-augmented generation (RAG) pipeline. This Quarto filter renders a local JSON file as a summary and a list of findings for each test case. Use it in HTML reports in English or German.

[English example report](https://www.dasta-gmbh.de/en/insights/testing-rag-systems/#rag-report) · [Deutscher Beispielbericht](https://www.dasta-gmbh.de/wissen/rag-system-testen/#rag-report)

## Install

In a fresh folder with Quarto 1.8 or later, run

```sh
quarto add DASTA-GmbH/quarto-rag-report@v0.1.0
```

## Render your first report

Save the following as `results.json` beside your Quarto document.

```json
[
  {"id":"T1","findings":[{"Stage":"context","ID":"B3","Reason":"missing required source"}]},
  {"id":"T2","findings":[]}
]
```

Save this as `report.qmd`.

```markdown
---
title: "Purchase order EK-42"
format: html
filters: [rag-report]
---

::: {.rag-report file="results.json" lang="en"}
:::
```

Run `quarto render report.qmd` and open `report.html`. Two cases appear. T1 needs review because the second goods receipt B3 was lost while selecting the context. T2 has no findings. Change the div to `lang="de"` for German labels. Multiple report blocks can refer to different files.

## Input and interpretation

The source is a nonempty JSON array. Use a simple local file name such as `run-01.json` in the same folder as the document. Use letters, digits, underscores, dots or hyphens, with no leading dot. Files are limited to 4 MiB.

- Each case has a unique nonblank string `id` and a `findings` array. Use `[]` for a completed case without findings. Do not treat missing or unrun cases as clear.
- Each finding has a `Stage` of `hits`, `context`, `citations` or `outcome`, a document ID in `ID` and a nonblank `Reason`. Use an empty ID for an outcome mismatch. Keep these fields on one line. The German view translates the standard source checks and preserves custom reason text.
- The report counts cases with findings separately from individual findings. A restricted ID appearing at two stages can yield two findings in one case.
- Use only material suitable for the audience. IDs and reasons appear in the HTML. The filter escapes text, adds local CSS and makes no service calls. It does not evaluate answer text, run retrieval, or enforce permissions.

## Reproduce the six cases

From a checkout of this repository, run `quarto render`. The two standalone HTML reports appear under `_output/examples/`. The checked-in [results](examples/results.json) come from synthetic traces. No Go installation is required to render them.

To regenerate the data with [ragcheck](https://pkg.go.dev/github.com/DASTA-GmbH/ragcheck) and Go 1.22 or later, start in the repository root and run

```sh
cd examples/producer
go test ./...
go run . > ../results.json
cd ../..
quarto render
```

The first Go run may fetch the pinned module. The example uses simulated retrieval results and outcome labels. T1 loses B3 during trimming, T3 misses B4 at retrieval, and T5 exposes the restricted B6 price sheet in the search results.

## Deutsch

Der Bericht zeigt für jeden Fall, an welcher Stelle ein Beleg fehlt oder unzulässig erscheint. Legen Sie die beiden Beispieldateien aus der Kurzanleitung im selben Ordner ab. Setzen Sie `lang="de"` im Berichtsblock und rufen Sie `quarto render report.qmd` auf. Prüfen Sie die Antworttexte zusätzlich von Hand.

[MIT license](LICENSE) · DASTA GmbH
