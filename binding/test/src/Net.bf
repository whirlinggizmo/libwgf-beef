// The network check, run against libwgf's test server (wgf-echo) by tools/net_test.py, which
// starts it and runs the Headless build with `--echo PORT HASH`: a WebSocket and a WebTransport
// session to it, each echoed, then ended by its "close" (WebSocket 4000 "bye", WebTransport 7
// "bye"), the WebTransport session's round trip read on the way (wgf_webtransport_get_stat). The
// frames are stepped here (wgf_app_start, a headless build's), as a status changes and traffic
// arrives at a frame's start.

using System;
using Wgf;
using static Wgf.Api;

namespace WgfTest;

static class Net
{
	static String sWsUrl = new .() ~ delete _;
	static String sWtUrl = new .() ~ delete _;
	static String sHash = new .() ~ delete _;
	static wgf_websocket_t sWs;
	static wgf_webtransport_t sWt;
	static bool sWsSent, sWsEcho, sWsClosing;
	static bool sWtSent, sWtDatagram, sWtMessage;
	static int32 sWsCode, sWtCode;
	static double sWtRtt = WGF_NET_STAT_NONE;
	static String sWsReason = new .() ~ delete _;
	static String sWtReason = new .() ~ delete _;
	static int sFrame;

	static bool Is(uint8* data, int32 size, StringView text) => StringView((char8*)data, size) == text;

	static void Send(wgf_webtransport_t session, StringView text, bool datagram)
	{
		if (datagram)
			wgf_webtransport_send_datagram(session, (uint8*)text.Ptr, (int32)text.Length);
		else
			wgf_webtransport_send_message(session, (uint8*)text.Ptr, (int32)text.Length);
	}

	static void Init(void* user)
	{
		sWs = wgf_websocket_create(sWsUrl);
		sWt = wgf_webtransport_create(sWtUrl, sHash);
	}

	static void Frame(void* user)
	{
		sFrame++;
		if (wgf_websocket_get_status(sWs) == WGF_WEBSOCKET_STATUS_OPEN)
		{
			if (!sWsSent)
				sWsSent = wgf_websocket_send_text(sWs, "hello");
			while (wgf_websocket_pop_message(sWs))
				if (wgf_websocket_is_text(sWs) && StringView(wgf_websocket_get_text(sWs)) == "hello")
					sWsEcho = true;
			if (sWsEcho && !sWsClosing)
				sWsClosing = wgf_websocket_send_text(sWs, "close");
		}
		if (wgf_webtransport_get_status(sWt) == WGF_WEBTRANSPORT_STATUS_OPEN)
		{
			if (!sWtSent)
			{
				Send(sWt, "hello", false);
				sWtSent = true;
			}
			// a datagram may be lost: sent again every half second until it comes back
			if (!sWtDatagram && (sFrame % 30) == 1)
				Send(sWt, "ping", true);
			while (wgf_webtransport_pop_datagram(sWt))
				if (Is(wgf_webtransport_get_data(sWt), wgf_webtransport_get_data_size(sWt), "ping"))
					sWtDatagram = true;
			while (wgf_webtransport_pop_message(sWt))
				if (Is(wgf_webtransport_get_data(sWt), wgf_webtransport_get_data_size(sWt), "hello"))
					sWtMessage = true;
			// its round trip, once both have come back (wgf_net.h's statistics)
			if (sWtDatagram && sWtMessage && sWtRtt == WGF_NET_STAT_NONE)
				sWtRtt = wgf_webtransport_get_stat(sWt, WGF_NET_STAT_RTT);
			if (sWtDatagram && sWtMessage && (sFrame % 30) == 1)
				Send(sWt, "close", true);
		}
	}

	static void Shutdown(void* user)
	{
	}

	static bool Closed(wgf_websocket_t ws, wgf_webtransport_t wt) =>
		(wgf_websocket_get_status(ws) == WGF_WEBSOCKET_STATUS_CLOSED) && (wgf_webtransport_get_status(wt) == WGF_WEBTRANSPORT_STATUS_CLOSED);

	/// Runs the check against the server on `port` whose certificate's SHA-256 is `hash`.
	public static void Run(StringView port, StringView hash, function void(bool, StringView) check)
	{
		sWsUrl.AppendF($"ws://127.0.0.1:{port}/");
		sWtUrl.AppendF($"https://127.0.0.1:{port}/");
		sHash.Append(hash);
		if (!wgf_app_start(=> Init, null, => Frame, => Shutdown, null))
		{
			check(false, "wgf_app_start (a headless build's)");
			return;
		}
		check(!wgf_net_update(), "wgf_net_update: false while libwgf's app runs");
		let start = DateTime.Now;
		while (!Closed(sWs, sWt) && (DateTime.Now - start).TotalSeconds < 30 && wgf_app_step())
		{
		}
		sWsCode = wgf_websocket_get_close_code(sWs);
		if (let reason = wgf_websocket_get_close_reason(sWs))
			sWsReason.Append(reason);
		sWtCode = wgf_webtransport_get_close_code(sWt);
		if (let reason = wgf_webtransport_get_close_reason(sWt))
			sWtReason.Append(reason);
		check(sWsEcho, "wgf_websocket: text echoed");
		check(sWsCode == 4000 && sWsReason == "bye", scope $"wgf_websocket: closed 4000 \"bye\" (got {sWsCode} \"{sWsReason}\")");
		check(sWtMessage, "wgf_webtransport: message echoed");
		check(sWtDatagram, "wgf_webtransport: datagram echoed");
		check(sWtRtt >= 0, scope $"wgf_webtransport_get_stat: a round trip (got {sWtRtt})");
		check(sWtCode == 7 && sWtReason == "bye", scope $"wgf_webtransport: closed 7 \"bye\" (got {sWtCode} \"{sWtReason}\")");
		wgf_websocket_destroy(sWs);
		wgf_webtransport_destroy(sWt);
		wgf_app_stop();
	}
}
