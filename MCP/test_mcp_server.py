#!/usr/bin/env python3

import json
import unittest

import mcp_server


class FakeReader:
    available = True

    def get_cell_summary(self):
        return {"connected_ues": 2, "total_dl_volume_mb": 12.5}

    def get_ue(self, ue_id):
        if ue_id != 7:
            return None
        return {
            "ue_id": 7,
            "pusch_power_dbm": None,
            "timing_advance_us": 10.417,
            "dl_throughput_kbps": 0.0,
        }

    def list_ue_ids(self):
        return [2, 7]


class McpServerTest(unittest.TestCase):
    def setUp(self):
        self.reader = FakeReader()

    def call(self, request):
        return mcp_server.handle_request(request, self.reader)

    def test_initialize_and_tool_discovery(self):
        initialized = self.call({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}})
        self.assertEqual(initialized["result"]["protocolVersion"], mcp_server.PROTOCOL_VERSION)
        listed = self.call({"jsonrpc": "2.0", "id": 2, "method": "tools/list", "params": {}})
        self.assertEqual([tool["name"] for tool in listed["result"]["tools"]], ["get_kpis", "get_ue_status"])

    def test_get_kpis_reads_current_sdl_view(self):
        response = self.call({
            "jsonrpc": "2.0", "id": 3, "method": "tools/call",
            "params": {"name": "get_kpis", "arguments": {}},
        })
        payload = json.loads(response["result"]["content"][0]["text"])
        self.assertFalse(response["result"]["isError"])
        self.assertEqual(payload["connected_ues"], 2)
        self.assertEqual(payload["ue_ids"], [2, 7])

    def test_get_ue_status_preserves_zero_and_null(self):
        response = self.call({
            "jsonrpc": "2.0", "id": 4, "method": "tools/call",
            "params": {"name": "get_ue_status", "arguments": {"ue_id": 7}},
        })
        payload = json.loads(response["result"]["content"][0]["text"])
        self.assertIsNone(payload["pusch_power_dbm"])
        self.assertEqual(payload["dl_throughput_kbps"], 0.0)
        self.assertEqual(payload["timing_advance_us"], 10.417)

    def test_invalid_calls_return_protocol_errors(self):
        unknown = self.call({"jsonrpc": "2.0", "id": 5, "method": "tools/call", "params": {"name": "missing"}})
        self.assertEqual(unknown["error"]["code"], -32602)
        missing_argument = self.call({
            "jsonrpc": "2.0", "id": 6, "method": "tools/call",
            "params": {"name": "get_ue_status", "arguments": {}},
        })
        self.assertTrue(missing_argument["result"]["isError"])


if __name__ == "__main__":
    unittest.main()
