// The UI pinned over a 3D world: a name tag and a health bar over each of five walkers, each the
// screen's UI placed each frame where its head shows (wgf_camera3d_world_to_screen, then
// wgf_ui_set_position), as a Unity game's screen-space canvas follows a world point. Each tag is a
// panel and a bar skinned from Kenney's UI Pack (CC0, assets/ui/kenney/): a nine-sliced panel, the
// bar's rail and its fill with round caps, so it is as sharp and as big at any distance. A head
// behind the camera hides its tag, and the nearer tags are drawn over the farther. A hit's damage
// number rises from a walker in immediate mode, drawn at its projected point (wgf_draw_text), the
// other way to draw 2D over 3D.
//
//   Escape   quit, where quitting means anything
//
// libwgf's examples/c/ui-pinned, in Beef.

using System;
using Wgf;
using static Wgf.Api;

namespace UiPinned;

class Program
{
	const int WALKERS = 5;

	static String[WALKERS] sNames = .("Ash", "Bram", "Cleo", "Dov", "Esme");
	static uint32[WALKERS] sColors = .(0xE62937FF, 0x0079F1FF, 0xFDF900FF, 0x00E430FF, 0xC87AFFFF); // RGBA

	static wgf_actor_t sLayer, sCamera;
	static wgf_actor_t[WALKERS] sWalkers;
	static float[WALKERS] sHealth;
	static float sT;
	static int sHitWalker = -1;
	static float sHitAge = 2.0f; // seconds since the hit; past 1 it is gone
	static int sHitAmount;

	static void Init(void* user)
	{
		wgf_asset_set_host("assets"); // the files beside the application
		wgf_render_set_clear_color(wgf_color_make(24, 28, 36, 255));
		sLayer = wgf_layer3d_create();
		sCamera = wgf_camera3d_create();
		wgf_actor_set_parent(sCamera, sLayer);
		wgf_layer3d_set_camera(sLayer, sCamera);
		for (int i < WALKERS)
		{
			sWalkers[i] = wgf_shape3d_create();
			wgf_shape3d_set_cube(sWalkers[i], 0.8f, 1.8f, 0.8f);
			wgf_shape3d_set_color(sWalkers[i], wgf_color_make((uint8)(sColors[i] >> 24), (uint8)(sColors[i] >> 16),
				(uint8)(sColors[i] >> 8), 255));
			wgf_actor_set_parent(sWalkers[i], sLayer);
			sHealth[i] = 0.35f + 0.15f * (float)i;
		}

		// the tags' look: a nine-sliced panel, and a bar of a rail and its fill, each with caps
		let panel = wgf_texture_create("ui/kenney/panel.png");
		let rail = wgf_texture_create("ui/kenney/rail.png");
		let railFill = wgf_texture_create("ui/kenney/rail_fill.png");
		wgf_ui_set_skin(WGF_UI_WIDGET_PANEL, WGF_UI_PART_BASE, WGF_UI_STATE_NORMAL, panel, 0, 0, 0, 0);
		wgf_ui_set_skin_borders(WGF_UI_WIDGET_PANEL, WGF_UI_PART_BASE, WGF_UI_STATE_NORMAL, 12, 12, 12, 12);
		wgf_ui_set_skin(WGF_UI_WIDGET_PROGRESS, WGF_UI_PART_BASE, WGF_UI_STATE_NORMAL, rail, 0, 0, 0, 0);
		wgf_ui_set_skin_borders(WGF_UI_WIDGET_PROGRESS, WGF_UI_PART_BASE, WGF_UI_STATE_NORMAL, 16, 0, 16, 0);
		wgf_ui_set_skin(WGF_UI_WIDGET_PROGRESS, WGF_UI_PART_FILL, WGF_UI_STATE_NORMAL, railFill, 0, 0, 0, 0);
		wgf_ui_set_skin_borders(WGF_UI_WIDGET_PROGRESS, WGF_UI_PART_FILL, WGF_UI_STATE_NORMAL, 16, 0, 16, 0);
		wgf_ui_set_fill(WGF_UI_WIDGET_PROGRESS, WGF_UI_FILL_CLIPPED, WGF_UI_FROM_LEFT);
		wgf_ui_set_style_value(WGF_UI_VALUE_BAR_WIDTH, 96);
		wgf_ui_set_style_value(WGF_UI_VALUE_BAR_HEIGHT, 16);
		wgf_ui_set_style_value(WGF_UI_VALUE_PADDING, 8);
		wgf_ui_set_style_value(WGF_UI_VALUE_GAP, 4);
		wgf_ui_set_style_color(WGF_UI_COLOR_TEXT, wgf_color_make(60, 64, 76, 255));
		wgf_resource_release(panel); // the style retains its own references
		wgf_resource_release(rail);
		wgf_resource_release(railFill);
	}

	// Where walker `i`'s head shows: x and y on the screen, and its depth (below 0 behind the
	// camera).
	static wgf_vec3_t HeadOf(int i)
	{
		let at = wgf_actor_get_position(sWalkers[i]);
		return wgf_camera3d_world_to_screen(sCamera, at.x, at.y + 1.2f, at.z);
	}

	static void Walk(float dt)
	{
		for (int i < WALKERS)
		{
			let radius = 2.0f + 1.2f * (float)i;
			let speed = 0.5f - 0.07f * (float)i;
			let angle = sT * speed + 1.3f * (float)i;
			wgf_actor_set_position(sWalkers[i], Math.Cos(angle) * radius, 0.9f, Math.Sin(angle) * radius);
			sHealth[i] = Math.Min(1.0f, sHealth[i] + dt * 0.03f); // healing
		}
		sHitAge += dt;
		if (sHitAge > 1.5f) // another hit, on the next walker
		{
			sHitWalker = (sHitWalker + 1) % WALKERS;
			sHitAmount = 10 + (int)((sT * 37.0f) % 30.0f);
			sHitAge = 0.0f;
			sHealth[sHitWalker] = Math.Max(0.0f, sHealth[sHitWalker] - (float)sHitAmount / 100.0f);
		}
	}

	// The tags, farthest first, so the nearer are drawn over them.
	static void Tags()
	{
		int[WALKERS] order = ?;
		float[WALKERS] depth = ?;
		for (int i < WALKERS)
		{
			order[i] = i;
			depth[i] = HeadOf(i).z;
		}
		for (int i = 1; i < WALKERS; i++) // by depth, farthest first
		{
			for (int j = i; j > 0 && depth[order[j]] > depth[order[j - 1]]; j--)
			{
				let swap = order[j];
				order[j] = order[j - 1];
				order[j - 1] = swap;
			}
		}
		if (!wgf_ui_begin())
			return;
		for (int i < WALKERS)
		{
			let w = order[i];
			let head = HeadOf(w);
			if (head.z < 0.0f || head.z > 1.0f)
				continue; // behind the camera, or past its far plane
			wgf_ui_begin_panel(scope String()..AppendF("tag{}", w));
			wgf_ui_set_position(head.x, head.y, WGF_UI_ALIGN_CENTER, WGF_UI_ALIGN_END); // its bottom middle there
			wgf_ui_set_align(WGF_UI_ALIGN_CENTER, WGF_UI_ALIGN_CENTER);
			wgf_ui_label(sNames[w], 16);
			wgf_ui_progress(sHealth[w]);
			wgf_ui_end_panel();
		}
		wgf_ui_end();
	}

	// The last hit's damage, rising from the walker and fading: 2D in immediate mode, drawn at its
	// projected point.
	static void Damage()
	{
		if (sHitWalker < 0 || sHitAge > 1.0f)
			return;
		var at = wgf_actor_get_position(sWalkers[sHitWalker]);
		at = wgf_camera3d_world_to_screen(sCamera, at.x + 0.5f, at.y + 0.4f + sHitAge * 0.8f, at.z);
		if (at.z < 0.0f || at.z > 1.0f)
			return;
		let fade = 1.0f - sHitAge;
		wgf_draw_text(0, scope String()..AppendF("-{}", sHitAmount), at.x, at.y, 24,
			wgf_color_make(255, 90, 60, (uint8)(255.0f * fade)));
	}

	static void Frame(void* user)
	{
		let dt = wgf_loop_get_frame_delta_time();
		sT += dt;
		if (wgf_app_can_quit() && wgf_keyboard_is_pressed(WGF_KEY_ESCAPE))
			wgf_app_quit();
		Walk(dt);
		wgf_actor_set_position(sCamera, Math.Cos(sT * 0.15f) * 14.0f, 6.0f, Math.Sin(sT * 0.15f) * 14.0f);
		wgf_actor_look_at(sCamera, 0.0f, 1.0f, 0.0f, 0, 1, 0);

		wgf_draw_begin_3d(sCamera);
		wgf_draw_grid(24, 1.0f, WGF_COLOR_DARKGRAY);
		wgf_draw_end_3d();
		wgf_layer3d_draw(sLayer);
		Damage();
		Tags();
		wgf_draw_text(0, "libwgf UI pinned to the world", 12, 12, 24, WGF_COLOR_RAYWHITE);
		wgf_draw_text(0, "each tag the screen's UI, placed where its walker's head shows", 12, 42, 16,
			WGF_COLOR_LIGHTGRAY);
	}

	public static int Main(String[] args)
	{
		wgf_window_set_title("libwgf UI pinned");
		wgf_window_set_size(900, 700);
		wgf_window_set_flags(WGF_WINDOW_FLAG_MSAA);
#if !WGF_NO_AUTOPILOT
		wgf_app_enable_autopilot(); // LIBWGF_AUTOPILOT can fly it (autopilot/smoke.autopilot)
#endif
		return wgf_app_run(=> Init, null, => Frame, null, null) ? 0 : 1;
	}
}
