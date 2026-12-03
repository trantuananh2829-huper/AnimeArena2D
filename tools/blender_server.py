"""MCP server (stdio) that drives Blender through Tools/blender/mcp_addon.py.

Run:  uv run --with mcp Tools/mcp/blender_server.py
Tools exposed: blender_ping, blender_get_scene_info, blender_execute_code.
"""

import json
import socket

try:
    from mcp.server.mcpserver import MCPServer as _MCPServer
except ImportError:
    from mcp.server.fastmcp import FastMCP as _MCPServer

HOST = '127.0.0.1'
PORT = 9876

mcp = _MCPServer('blender')


def send(msg, timeout=600.0):
    sock = socket.create_connection((HOST, PORT), timeout=15.0)
    try:
        sock.sendall(json.dumps(msg).encode('utf-8'))
        buf = b''
        while True:
            chunk = sock.recv(65536)
            if not chunk:
                break
            buf += chunk
            try:
                return json.loads(buf.decode('utf-8'))
            except (ValueError, UnicodeDecodeError):
                continue
        raise RuntimeError('Blender closed the connection')
    finally:
        sock.close()


@mcp.tool()
def blender_ping() -> str:
    """Check that the Blender MCP addon is running and reachable."""
    return json.dumps(send({'type': 'ping'}))


@mcp.tool()
def blender_get_scene_info() -> str:
    """List the objects in the currently open Blender scene."""
    return json.dumps(send({'type': 'get_scene_info'}))


@mcp.tool()
def blender_execute_code(code: str) -> str:
    """Execute Python (bpy) inside the running Blender and return its result.

    Assign the value you want back to a variable named `result`.
    """
    return json.dumps(send({'type': 'execute_code', 'params': {'code': code}}))


if __name__ == '__main__':
    mcp.run()
