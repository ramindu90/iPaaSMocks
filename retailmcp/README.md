# RetailMCP (WSO2 Cloud – Integration Platform / Devant)

The Nordvik Studio MCP server (Streamable HTTP, `/mcp` on port 8084, 10 tools:
getMember, getOrders, getReturns, searchProducts, getPartnerRecords, placeOrder,
startReturn, listAllOrders, getAllReturns, updateReturnStatus).
Deploy with integration type **MCP Service** so it lists under the Developer
Portal's *MCP Servers* section.

Self-contained: the tools call the mock logic in-process (`logic.bal`,
`types.bal`, `data_mappings.bal` copied from the k8s demo's
`use_cases/retail/mock_retail_backend`), so there is no separate REST component.
In-memory data resets on restart / scale-to-zero (disable scale-to-zero: a cold
start can exceed the Agent Manager gateway timeout on the first tools/call).

Nordvik Studio is a fictional Scandinavian fashion brand — orders and returns only,
no return period in days. Demo data: `sam@gmail.com` — "The t-shirt from order
1042 is the wrong colour, return it" → startReturn NV-1042 TS-ORG-BLK WRONG_ITEM →
RET-2001, collected by SwiftParcel Logistics; "Do you have the Linen Shirt in white,
size M?" → searchProducts "linen white" M → placeOrder SH-LIN-WHT M. Linen Shirt on
NV-0988 is already returned (a second return is refused); Pam's NV-1063 is not Sam's
receipt. Rules: see the k8s demo's `use_cases/retail/mock_retail_backend/openapi-specs.md`.

Consumed by WSO2 Agent Manager as an MCP proxy upstream — runbook:
GitHub `ramindu90/amp-python-agents`, folder `retail/` (README).

Local run: `bal run`, then

```bash
curl -s -X POST localhost:8084/mcp -H 'content-type: application/json' \
  -H 'accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/list"}'
```
