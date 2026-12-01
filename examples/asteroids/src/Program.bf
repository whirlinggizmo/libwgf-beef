// The program: libwgf runs the loop, calling the game's Init, Tick and Frame.

using System;
using Wgf;
using static Wgf.Api;

namespace Asteroids;

class Program
{
	static void OnInit(void* user) => Game.Init();
	static void OnTick(void* user) => Game.Tick();
	static void OnFrame(void* user) => Game.Frame();

	public static int Main(String[] args)
	{
		Game.Configure();
#if !WGF_NO_AUTOPILOT
		wgf_app_enable_autopilot(); // LIBWGF_AUTOPILOT can fly it (autopilot/), as the other ports
#endif
		return wgf_app_run(=> OnInit, => OnTick, => OnFrame, null, null) ? 0 : 1;
	}
}
