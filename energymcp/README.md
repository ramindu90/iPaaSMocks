# EnergyMCP (WSO2 Cloud – Integration Platform / Devant)

The Solara Energía MCP server (Streamable HTTP, `/mcp` on port 8084, 14 tools:
getAccount, getBills, getReadings, getRefunds, listTariffs, getOutages,
getPartnerOrders, submitMeterReading, changeTariff, requestRefund,
listAllAccounts, getAllRefunds, updateContractStatus, updateRefund).
Deploy with integration type **MCP Service** so it lists under the Developer
Portal's *MCP Servers* section.

Self-contained: the tools call the mock logic in-process (`logic.bal`,
`types.bal`, `data_mappings.bal` copied from the k8s demo's
`use_cases/energy/mock_energy_backend`), so there is no separate REST component.
In-memory data resets on restart / scale-to-zero.

Consumed by WSO2 Agent Manager as an MCP proxy upstream — runbook:
GitHub `ramindu90/amp-energy-agent` (README, Part A).

Local run: `bal run`, then

```bash
curl -s -X POST localhost:8084/mcp -H 'content-type: application/json' \
  -H 'accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/list"}'
```
