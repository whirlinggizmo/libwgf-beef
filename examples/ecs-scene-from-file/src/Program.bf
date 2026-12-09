// Scenes from their files: a title (assets/scenes/title.scene: a 3D layer with its camera, a light,
// and a model turning, under a 2D layer of text) and a pause menu (assets/scenes/pause.scene: not
// opaque, so the title shows through it, paused), each made by one call and pushed, without any
// code that builds them. P pauses and resumes; with no key it does so by itself every second and
// a half. Escape quits where quitting means anything.
//
// libwgf's examples/c/ecs-scene-from-file, in Beef.

using System;
using Wgf;
using static Wgf.Api;

namespace EcsSceneFromFile;

class Program
{
	const int32 W = 640;
	const int32 H = 360;

	static wgf_actor_t sTitle, sPauseMenu;
	static float sSince;

	static void Init(void* user)
	{
		wgf_asset_set_host("assets"); // the files beside the application
		wgf_render_set_clear_color(wgf_color_make(20, 24, 36, 255));
		sTitle = wgf_scene_create_from_file("scenes/title.scene");
		sPauseMenu = wgf_scene_create_from_file("scenes/pause.scene");
		wgf_stage_push_scene(sTitle); // the change waits for its file
	}

	static void Frame(void* user)
	{
		if (wgf_app_can_quit() && wgf_keyboard_is_pressed(WGF_KEY_ESCAPE))
			wgf_app_quit();
		sSince += wgf_loop_get_frame_delta_time();
		if ((wgf_keyboard_is_pressed(WGF_KEY_P) || sSince > 1.5f) && !wgf_stage_is_changing())
		{
			if (wgf_stage_get_top_scene() == sTitle)
				wgf_stage_push_scene(sPauseMenu);
			else if (wgf_stage_get_top_scene() == sPauseMenu)
				wgf_stage_pop_scene();
			sSince = 0;
		}
		wgf_stage_draw();
	}

	public static int Main(String[] args)
	{
		wgf_window_set_title("libwgf: ecs-scene-from-file");
		wgf_window_set_size(W, H);
#if !WGF_NO_AUTOPILOT
		wgf_app_enable_autopilot(); // LIBWGF_AUTOPILOT can fly it (autopilot/smoke.autopilot)
#endif
		return wgf_app_run(=> Init, null, => Frame, null, null) ? 0 : 1;
	}
}
