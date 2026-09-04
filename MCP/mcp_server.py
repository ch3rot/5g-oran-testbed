#!/usr/bin/env python3
# =============================================================================
# mcp_server.py — Servidor MCP (Model Context Protocol) para la xApp de
#                 monitorización de red 5G O-RAN.
# =============================================================================
#
# Expone, mediante el protocolo MCP sobre transporte stdio (JSON-RPC 2.0),
# las métricas de radio que la xApp `network_monitor_xapp.py` publica en el
# Shared Data Layer (SDL / Redis del dbaas del Near-RT RIC).
#
# Desacoplamiento:
#   network_monitor_xapp.py  --(escribe)-->  SDL (namespace "network_monitor")
#   mcp_server.py            --(lee)------->  SDL  -->  cliente/agente por stdio
#
# El servidor NO comparte hilo ni memoria con la xApp: solo realiza lecturas
# atómicas del SDL, de modo que la recolección en tiempo real nunca se bloquea
# por las consultas externas.
#
# Herramientas (tools) expuestas:
#   - get_kpis        : KPIs globales de la celda (nº de UE, estimación media de potencia PUSCH y volumen DL).
#   - get_ue_status   : métricas de un UE concreto identificado por su ue_id.
#
# Uso (dentro del contenedor MCP, conectado a ric_network):
#   python3 /app/mcp_server.py
# y el cliente MCP habla JSON-RPC 2.0 por stdin/stdout (un mensaje por línea).
#
# Prueba rápida manual (sin cliente MCP):
#   printf '%s\n' \
#     '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}' \
#     '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}' \
#     '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"get_kpis","arguments":{}}}' \
#     | python3 /app/mcp_server.py
# =============================================================================

import os
import sys
import json

# Asegura el direccionamiento del dbaas (SDL) aunque el .env no exporte el puerto.
os.environ.setdefault("DBAAS_SERVICE_HOST", os.environ.get("DBAAS_SERVICE_HOST", "10.0.2.12"))
os.environ.setdefault("DBAAS_SERVICE_PORT", os.environ.get("DBAAS_SERVICE_PORT", "6379"))

try:
    from ricsdl.syncstorage import SyncStorage
except Exception:  # la librería del SDL no está disponible
    SyncStorage = None

# Namespace compartido con la xApp (debe coincidir con SDL_NAMESPACE de la xApp).
SDL_NAMESPACE = "network_monitor"
PROTOCOL_VERSION = "2024-11-05"
SERVER_INFO = {"name": "tfm-ran-mcp-server", "version": "1.0"}


# -----------------------------------------------------------------------------
# Acceso al Shared Data Layer
# -----------------------------------------------------------------------------
class SdlReader:
    """Lectura atómica del estado que la xApp publica en el SDL."""

    def __init__(self):
        self._sdl = SyncStorage() if SyncStorage is not None else None

    @property
    def available(self):
        return self._sdl is not None

    def _decode(self, raw):
        if raw is None:
            return None
        if isinstance(raw, (bytes, bytearray)):
            raw = raw.decode()
        return json.loads(raw)

    def get_cell_summary(self):
        data = self._sdl.get(SDL_NAMESPACE, {"cell_summary"})
        return self._decode(data.get("cell_summary"))

    def get_ue(self, ue_id):
        key = "ue:%d" % ue_id
        data = self._sdl.get(SDL_NAMESPACE, {key})
        return self._decode(data.get(key))

    def list_ue_ids(self):
        # find_and_get devuelve {clave_completa: valor} para el prefijo dado.
        found = self._sdl.find_and_get(SDL_NAMESPACE, "ue:")
        ids = []
        for key in found:
            try:
                ids.append(int(key.split("ue:")[1]))
            except (IndexError, ValueError):
                continue
        return sorted(ids)


# -----------------------------------------------------------------------------
# Catálogo de herramientas MCP
# -----------------------------------------------------------------------------
TOOLS = [
    {
        "name": "get_kpis",
        "description": "Devuelve los KPIs globales de la celda: número de UE conectados, "
                       "estimación media de potencia PUSCH recibida en la DU y volumen total de tráfico en descendente.",
        "inputSchema": {"type": "object", "properties": {}},
    },
    {
        "name": "get_ue_status",
        "description": "Devuelve las métricas de un equipo de usuario concreto "
                       "(estimación de potencia PUSCH en la DU, avance temporal, throughput y volumen) por su identificador.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "ue_id": {"type": "integer", "description": "Identificador del UE en la celda."}
            },
            "required": ["ue_id"],
        },
    },
]


# -----------------------------------------------------------------------------
# Lógica de las herramientas
# -----------------------------------------------------------------------------
def tool_get_kpis(reader, arguments):
    summary = reader.get_cell_summary()
    if summary is None:
        return {"aviso": "Aún no hay datos de celda en el SDL. ¿Está la xApp recibiendo indicaciones?"}
    summary = dict(summary)
    summary["ue_ids"] = reader.list_ue_ids()
    return summary


def tool_get_ue_status(reader, arguments):
    if "ue_id" not in arguments:
        raise ValueError("El argumento 'ue_id' es obligatorio.")
    ue_id = int(arguments["ue_id"])
    state = reader.get_ue(ue_id)
    if state is None:
        return {"aviso": "No hay datos para el UE %d en el SDL." % ue_id,
                "ue_ids_disponibles": reader.list_ue_ids()}
    return state


TOOL_IMPL = {
    "get_kpis": tool_get_kpis,
    "get_ue_status": tool_get_ue_status,
}


# -----------------------------------------------------------------------------
# Despachador JSON-RPC 2.0
# -----------------------------------------------------------------------------
def make_result(req_id, result):
    return {"jsonrpc": "2.0", "id": req_id, "result": result}


def make_error(req_id, code, message):
    return {"jsonrpc": "2.0", "id": req_id, "error": {"code": code, "message": message}}


def handle_request(req, reader):
    """Devuelve la respuesta JSON-RPC, o None si es una notificación."""
    method = req.get("method")
    req_id = req.get("id")
    is_notification = "id" not in req

    if method == "initialize":
        return make_result(req_id, {
            "protocolVersion": PROTOCOL_VERSION,
            "capabilities": {"tools": {}},
            "serverInfo": SERVER_INFO,
        })

    if method in ("notifications/initialized", "initialized"):
        return None  # notificación: no se responde

    if method == "ping":
        return make_result(req_id, {})

    if method == "tools/list":
        return make_result(req_id, {"tools": TOOLS})

    if method == "tools/call":
        params = req.get("params", {})
        name = params.get("name")
        arguments = params.get("arguments", {}) or {}
        impl = TOOL_IMPL.get(name)
        if impl is None:
            return make_error(req_id, -32602, "Herramienta desconocida: %s" % name)
        if reader is None or not reader.available:
            payload = {"error": "El SDL no está disponible; no se puede leer el estado."}
            return make_result(req_id, {"content": [{"type": "text",
                               "text": json.dumps(payload, ensure_ascii=False)}],
                               "isError": True})
        try:
            data = impl(reader, arguments)
        except Exception as exc:
            return make_result(req_id, {"content": [{"type": "text",
                               "text": json.dumps({"error": str(exc)}, ensure_ascii=False)}],
                               "isError": True})
        return make_result(req_id, {"content": [{"type": "text",
                           "text": json.dumps(data, ensure_ascii=False, indent=2)}],
                           "isError": False})

    if is_notification:
        return None
    return make_error(req_id, -32601, "Método no soportado: %s" % method)


def main():
    reader = SdlReader()
    out = sys.stdout
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            req = json.loads(line)
        except json.JSONDecodeError:
            out.write(json.dumps(make_error(None, -32700, "JSON inválido")) + "\n")
            out.flush()
            continue
        response = handle_request(req, reader)
        if response is not None:
            out.write(json.dumps(response, ensure_ascii=False) + "\n")
            out.flush()


if __name__ == "__main__":
    main()
