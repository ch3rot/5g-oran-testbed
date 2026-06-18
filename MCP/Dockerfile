# =============================================================================
# Imagen del servidor MCP de monitorización de red 5G O-RAN.
# Contenedor independiente que se une a la red del RIC (ric_network) y lee el
# estado que la xApp publica en el Shared Data Layer (Redis del dbaas).
# =============================================================================
# Python 3.8: misma versión que la imagen de xApps del RIC, donde ricsdl/hiredis
# están probados. (En Python 3.12 falla la build de hiredis 2.0.0, que ricsdl
# fija y que usa el módulo `imp`, eliminado en 3.12.)
FROM python:3.8-slim

WORKDIR /app

# gcc por si hiredis tuviera que compilarse desde sdist.
RUN apt-get update \
    && apt-get install -y --no-install-recommends gcc \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY mcp_server.py .

# El servidor MCP habla JSON-RPC 2.0 por stdio: el cliente lo lanza con
#   docker exec -i mcp_server python /app/mcp_server.py
# El contenedor permanece vivo a la espera de esa invocación.
CMD ["sleep", "infinity"]
