// Scenes and scene flow: a title, play (a shape turning by its motion), a pause menu laid over
// play (not opaque: play shows through it, paused, frozen), and game over, changed through each
// transition in turn -- fade, slides, wipe, iris. Space goes on to the next scene, P pauses and
// resumes; with no key it goes on by itself every second and a half. Escape quits where
// quitting means anything.
//
// libwgf's examples/c/ecs-scenes, in Beef.

using System;
using Wgf;
using static Wgf.Api;

namespace EcsScenes;

class Program
{
	const int32 W = 640;
	const int32 H = 360;

	static wgf_actor_t sTitle, sPlay, sPausedMenu, sOver;
	static float sSince;
	static int32 sNextTransition;
	static int32 sPauses;

	static wgf_transition_t[?] sKinds = .(WGF_TRANSITION_FADE, WGF_TRANSITION_SLIDE_LEFT, WGF_TRANSITION_IRIS,
		WGF_TRANSITION_SLIDE_DOWN, WGF_TRANSITION_WIPE, WGF_TRANSITION_SLIDE_UP, WGF_TRANSITION_SLIDE_RIGHT);

	// A scene with one 2D layer: a backdrop in `color` (none when see-through) and a line of text.
	static wgf_actor_t Scene(char8* text, wgf_color_t color, bool backdrop)
	{
		let s = wgf_scene_create();
		let layer = wgf_layer2d_create();
		let label = wgf_text_create(0);
		wgf_scene_add_layer(s, layer);
		if (backdrop)
		{
			let back = wgf_shape2d_create();
			wgf_shape2d_set_rectangle(back, W, H);
			wgf_shape2d_set_pivot(back, 0, 0); // from the screen's top-left
			wgf_shape2d_set_color(back, color);
			wgf_actor_set_parent(back, layer);
		}
		else
		{
			let band = wgf_shape2d_create();
			wgf_shape2d_set_rectangle(band, W, 80);
			wgf_shape2d_set_pivot(band, 0, 0);
			wgf_shape2d_set_color(band, wgf_color_make(0, 0, 0, 160));
			wgf_actor_set_position(band, 0, H / 2 - 40, 0);
			wgf_actor_set_parent(band, layer);
		}
		wgf_text_set_string(label, text);
		wgf_text_set_font_size(label, 28);
		wgf_text_set_color(label, WGF_COLOR_WHITE);
		wgf_actor_set_position(label, 40, H / 2 - 14, 0);
		wgf_actor_set_parent(label, layer);
		return s;
	}

	static void Init(void* user)
	{
		wgf_render_set_clear_color(wgf_color_make(0, 0, 0, 255));
		sTitle = Scene("libwgf: ecs-scenes -- the title", wgf_color_make(40, 60, 120, 255), true);
		sPlay = Scene("play", wgf_color_make(30, 90, 50, 255), true);
		sPausedMenu = Scene("paused (play frozen under it)", 0, false);
		sOver = Scene("game over", wgf_color_make(120, 30, 30, 255), true);
		wgf_scene_set_opaque(sPausedMenu, false);

		let spinner = wgf_shape2d_create(); // on play's layer: it turns while play runs
		wgf_shape2d_set_rectangle(spinner, 80, 80);
		wgf_shape2d_set_color(spinner, WGF_COLOR_GOLD);
		wgf_actor_set_position(spinner, W - 120, H / 2, 0);
		wgf_actor_set_parent(spinner, wgf_scene_get_layer(sPlay, 0));
		wgf_actor_add_component(spinner, WGF_COMPONENT_MOTION);
		wgf_motion_set_spin(spinner, 0, 0, 2.0f);

		wgf_stage_set_transition_color(wgf_color_make(10, 10, 16, 255));
		wgf_stage_push_scene(sTitle);
	}

	// The next transition of the kinds, in turn.
	static void NextKind()
	{
		wgf_stage_set_transition(sKinds[sNextTransition], 0.8f);
		sNextTransition = (sNextTransition + 1) % sKinds.Count;
	}

	// On from the top: title to play, play to its pause menu, the menu back to play (the second
	// time to game over), game over to the title.
	static void GoOn()
	{
		let top = wgf_stage_get_top_scene();
		if (wgf_stage_is_changing())
			return;
		NextKind();
		if (top == sTitle)
		{
			wgf_stage_replace_scene(sPlay);
		}
		else if (top == sPlay)
		{
			wgf_stage_set_transition(WGF_TRANSITION_NONE, 0); // a pause menu opens at once
			wgf_stage_push_scene(sPausedMenu);
		}
		else if (top == sPausedMenu)
		{
			wgf_stage_set_transition(WGF_TRANSITION_NONE, 0);
			wgf_stage_pop_scene();
			if (++sPauses % 2 == 0)
			{
				NextKind();
				wgf_stage_replace_scene(sOver);
			}
		}
		else
		{
			wgf_stage_replace_scene(sTitle);
		}
		sSince = 0;
	}

	static void Frame(void* user)
	{
		if (wgf_app_can_quit() && wgf_keyboard_is_pressed(WGF_KEY_ESCAPE))
			wgf_app_quit();
		sSince += wgf_loop_get_frame_delta_time();
		if (wgf_keyboard_is_pressed(WGF_KEY_SPACE) || sSince > 1.5f)
			GoOn();
		if (wgf_keyboard_is_pressed(WGF_KEY_P) && !wgf_stage_is_changing())
		{
			if (wgf_stage_get_top_scene() == sPlay)
				wgf_stage_push_scene(sPausedMenu);
			else if (wgf_stage_get_top_scene() == sPausedMenu)
				wgf_stage_pop_scene();
		}
		wgf_stage_draw();
	}

	public static int Main(String[] args)
	{
		wgf_window_set_title("libwgf: ecs-scenes");
		wgf_window_set_size(W, H);
#if !WGF_NO_AUTOPILOT
		wgf_app_enable_autopilot(); // LIBWGF_AUTOPILOT can fly it (autopilot/smoke.autopilot)
#endif
		return wgf_app_run(=> Init, null, => Frame, null, null) ? 0 : 1;
	}
}
