# Servidor MCP — Monitorización de red 5G O-RAN

Servidor **MCP (Model Context Protocol)** que expone, por transporte **stdio**
(JSON-RPC 2.0), las métricas de radio que la xApp `network_monitor_xapp.py`
publica en el **Shared Data Layer (SDL)** del Near-RT RIC (el Redis del `dbaas`).

```
network_monitor_xapp.py  --escribe-->  SDL (namespace "network_monitor")
mcp_server.py            --lee------->  SDL  -->  cliente / agente (stdio)
```

El servidor solo hace **lecturas atómicas** del SDL: no comparte hilo ni memoria
con la xApp, de modo que la recolección en tiempo real nunca se bloquea por las
consultas externas.

## Herramientas expuestas

| Herramienta      | Argumentos        | Devuelve                                              |
|------------------|-------------------|------------------------------------------------------|
| `get_kpis`       | —                 | KPIs de celda: nº de UE, estimación media de potencia PUSCH, volumen DL, IDs  |
| `get_ue_status`  | `ue_id` (entero)  | Métricas del UE: estimación de potencia PUSCH, avance temporal, throughput…   |

## Construir y levantar el contenedor

El contenedor se une a la red del RIC (`ric_network`). Primero levanta el stack
del RIC (`shared/ric`) para que existan la red y el `dbaas`, y luego:

```bash
cd MainProject/MCP
docker compose build
docker compose up -d
```

> **Red:** el `docker-compose.yml` usa la red externa `ric_ric_network` (nombre
> por defecto cuando el RIC se levanta desde `shared/ric`). Comprueba el nombre
> real con `docker network ls` y ajústalo si difiere.

## Probar (con cualquiera de los 3 escenarios)

1. Levanta el escenario (1, 2 o 3) y la xApp `network_monitor_xapp.py`. En cuanto
   reciba indicaciones, empezará a publicar el estado en el SDL.
2. Lanza el servidor MCP por stdio y envíale peticiones JSON-RPC. Prueba rápida
   sin cliente MCP:

```bash
docker exec -i mcp_server bash -lc 'printf "%s\n" \
  "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"initialize\",\"params\":{}}" \
  "{\"jsonrpc\":\"2.0\",\"id\":2,\"method\":\"tools/list\",\"params\":{}}" \
  "{\"jsonrpc\":\"2.0\",\"id\":3,\"method\":\"tools/call\",\"params\":{\"name\":\"get_kpis\",\"arguments\":{}}}" \
  "{\"jsonrpc\":\"2.0\",\"id\":4,\"method\":\"tools/call\",\"params\":{\"name\":\"get_ue_status\",\"arguments\":{\"ue_id\":0}}}" \
  | python /app/mcp_server.py'
```

3. Para integrarlo en un cliente MCP real, configúralo como servidor de comando:
   `docker exec -i mcp_server python /app/mcp_server.py`.

## Notas

- El `namespace` del SDL (`network_monitor`) y el formato de claves (`cell_summary`,
  `ue:<id>`) deben coincidir con los de la xApp.
- Transporte **stdio** por diseño; HTTP y mitigaciones de *prompt injection* quedan
  como trabajo futuro.
