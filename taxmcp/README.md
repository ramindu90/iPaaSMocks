# TaxMCP (WSO2 Cloud – Integration Platform / Devant)

The Civica Tax Agency MCP server (Streamable HTTP, `/mcp` on port 8084, 14 tools:
getTaxpayer, getReturns, getAssessments, getRefunds, listDeductions, getDeadlines,
getPartnerClients, fileAmendment, requestPaymentPlan, requestRefund,
listAllTaxpayers, getAllRefunds, updateAssessmentStatus, updateRefund).
Deploy with integration type **MCP Service** so it lists under the Developer
Portal's *MCP Servers* section.

Self-contained: the tools call the mock logic in-process (`logic.bal`,
`types.bal`, `data_mappings.bal` copied from the k8s demo's
`use_cases/tax/mock_tax_backend`), so there is no separate REST component.
In-memory data resets on restart / scale-to-zero (disable scale-to-zero: a cold
start can exceed the Agent Manager gateway timeout on the first tools/call).

Demo data: `sam@gmail.com` — "I forgot €2,000 of medical expenses on my 2025
return" → fileAmendment TR-2025-1001 MEDICAL 2000 → €300 refund; correction
AS-2024-0877 €1,200 → requestPaymentPlan. Rules: see the k8s demo's
`use_cases/tax/mock_tax_backend/openapi-specs.md`.

Consumed by WSO2 Agent Manager as an MCP proxy upstream — runbook:
GitHub `ramindu90/amp-python-agents`, folder `tax/` (README).

Local run: `bal run`, then

```bash
curl -s -X POST localhost:8084/mcp -H 'content-type: application/json' \
  -H 'accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/list"}'
```
