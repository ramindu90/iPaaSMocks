# RetailMCP (WSO2 Cloud – Integration Platform / Devant)

The Nordvik Studio MCP server (Streamable HTTP, `/mcp` on port 8084, 10 tools:
getMember, getOrders, getReturns, searchProducts, getPartnerRecords, placeOrder,
startReturn, listAllOrders, getAllReturns, updateReturnStatus).
Deploy with integration type **MCP Service** so it lists under the Developer
Portal's *MCP Servers* section.

Self-contained: the tools call the mock logic in-process (`logic.bal`,
`types.bal`, `data_mappings.bal` copied from the k8s demo's
`use_cases/retail/mock_retail_backend`), so there is no separate REST component.
Stateless: the seeded data is read-only. placeOrder returns a random order
number (NV-1234), startReturn accepts ANY order number in the NV- + 4 digits
format (e.g. NV-4675) and returns a random RET-1234 id, updateReturnStatus
accepts any RET- + 4 digits id; nothing is stored, so getOrders / getReturns
always show the seed data. (Still disable scale-to-zero: a cold start can exceed
the Agent Manager gateway timeout on the first tools/call.)

Nordvik Studio is a fictional Scandinavian fashion brand — orders and returns only,
no return period in days. Demo data: `sam@gmail.com` — "The t-shirt from order
1042 is the wrong colour, return it" → startReturn NV-1042 TS-ORG-BLK WRONG_ITEM →
RET-<random 4 digits>; "Do you have the Linen Shirt in white,
size M?" → searchProducts "linen white" M → placeOrder SH-LIN-WHT M. "Return order
NV-4675" works for any NV-#### number; "order 4675" or "ABC-1" is refused. Rules: see the k8s demo's `use_cases/retail/mock_retail_backend/openapi-specs.md`.

Consumed by WSO2 Agent Manager as an MCP proxy upstream — runbook:
GitHub `ramindu90/amp-python-agents`, folder `retail/` (README).

Local run: `bal run`, then

```bash
curl -s -X POST localhost:8084/mcp -H 'content-type: application/json' \
  -H 'accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/list"}'
```
