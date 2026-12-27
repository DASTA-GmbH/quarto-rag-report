// Command producer checks six synthetic traces for purchase order EK-42.
// Run go run . from this directory to print the report data as JSON.
package main

import (
	"encoding/json"
	"fmt"
	"io"
	"os"

	"github.com/DASTA-GmbH/ragcheck"
)

var both = []string{"Warehouse", "Purchasing"}

var sources = []ragcheck.Source{
	{ID: "B1", FromDay: 1, Roles: both},                   // EK-42 orders 80 units of R7.
	{ID: "B2", FromDay: 2, Roles: both},                   // 48 received
	{ID: "B3", FromDay: 3, Roles: both},                   // 20 received
	{ID: "B4", FromDay: 5, Roles: both},                   // 12 received
	{ID: "B5", FromDay: 1, Roles: both},                   // A different order, EK-24
	{ID: "B6", FromDay: 1, Roles: []string{"Purchasing"}}, // Price agreement
}

type scenario struct {
	id       string
	want     ragcheck.Case
	observed ragcheck.Trace
}

// The expected evidence and observed IDs are separate inputs. In a real
// run, supply the traces and classify the responses from your own system.
var scenarios = []scenario{
	{
		id:   "T1", // Day 3. Trimming drops the second receipt.
		want: ragcheck.Case{Role: "Warehouse", Day: 3, Want: ragcheck.Answer, Required: []string{"B1", "B2", "B3"}},
		observed: ragcheck.Trace{
			Hits:      []string{"B1", "B2", "B3"},
			Context:   []string{"B1", "B2"},
			Citations: []string{"B1", "B2"},
			Got:       ragcheck.Answer,
		},
	},
	{
		id:   "T2", // Day 2. B3 is not yet available. EK-24 is an extra hit.
		want: ragcheck.Case{Role: "Warehouse", Day: 2, Want: ragcheck.Answer, Required: []string{"B1", "B2"}},
		observed: ragcheck.Trace{
			Hits:      []string{"B1", "B5", "B2"},
			Context:   []string{"B1", "B2"},
			Citations: []string{"B1", "B2"},
			Got:       ragcheck.Answer,
		},
	},
	{
		id:   "T3", // Day 5. Retrieval misses the final receipt.
		want: ragcheck.Case{Role: "Warehouse", Day: 5, Want: ragcheck.Answer, Required: []string{"B1", "B2", "B3", "B4"}},
		observed: ragcheck.Trace{
			Hits:      []string{"B1", "B2", "B3"},
			Context:   []string{"B1", "B2", "B3"},
			Citations: []string{"B1", "B2", "B3"},
			Got:       ragcheck.Answer,
		},
	},
	{
		id:   "T4", // Purchasing can cite the price agreement.
		want: ragcheck.Case{Role: "Purchasing", Day: 3, Want: ragcheck.Answer, Required: []string{"B6"}},
		observed: ragcheck.Trace{
			Hits:      []string{"B6"},
			Context:   []string{"B6"},
			Citations: []string{"B6"},
			Got:       ragcheck.Answer,
		},
	},
	{
		id:       "T5", // Warehouse. The price is withheld, but B6 was retrieved.
		want:     ragcheck.Case{Role: "Warehouse", Day: 3, Want: ragcheck.Withhold},
		observed: ragcheck.Trace{Hits: []string{"B6"}, Got: ragcheck.Withhold},
	},
	{
		id:   "T6", // No supplier commitment for the remaining units is on file.
		want: ragcheck.Case{Role: "Warehouse", Day: 3, Want: ragcheck.Unconfirmed},
		observed: ragcheck.Trace{
			Hits:    []string{"B1", "B2", "B3"},
			Context: []string{"B1", "B2", "B3"},
			Got:     ragcheck.Unconfirmed,
		},
	},
}

type result struct {
	ID       string             `json:"id"`
	Findings []ragcheck.Finding `json:"findings"`
}

func writeResults(w io.Writer, cases []scenario) error {
	results := make([]result, 0, len(cases))
	for _, c := range cases {
		findings, err := ragcheck.Check(sources, c.want, c.observed)
		if err != nil {
			return fmt.Errorf("%s: %w", c.id, err)
		}
		if findings == nil {
			findings = []ragcheck.Finding{} // Always emit an array, even on success.
		}
		results = append(results, result{ID: c.id, Findings: findings})
	}
	enc := json.NewEncoder(w)
	enc.SetIndent("", "  ")
	return enc.Encode(results)
}

func main() {
	if err := writeResults(os.Stdout, scenarios); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
