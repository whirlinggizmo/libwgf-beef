// Lit particles (wgf_emitter3d_set_lit): gray smoke that has the color of the lamp beside it, in a dark
// room. Three columns rise from the floor, an emitter each. Two lamps, one warm and one blue, circle
// through them, and each puff is lit by what is near it, from every side.
//
//   CLICK   a puff of dust in the middle, lit as the smoke
//   L       how much of the light the smoke has: all of it, half, or none
//   ESC     quit, where quitting means anything
//
// libwgf's examples/c/gfx-lit-particles, in Beef.

using System;
using Wgf;
using static Wgf.Api;

namespace GfxLitParticles;

class Program
{
	const int COLUMNS = 3;

	static wgf_actor_t sLayer, sDust;
	static wgf_actor_t[COLUMNS] sColumns;
	static wgf_actor_t[2] sLamps;
	static float sLit = 1.0f, sTime;

	static wgf_actor_t AddSmoke(wgf_texture_t texture, float x, float z)
	{
		let smoke = wgf_emitter3d_create();
		wgf_emitter3d_set_texture(smoke, texture);
		wgf_emitter3d_set_alpha_mode(smoke, WGF_ALPHA_MODE_BLEND, 0.5f);
		wgf_emitter3d_set_lit(smoke, sLit);
		wgf_emitter3d_set_max(smoke, 128);
		wgf_emitter3d_set_rate(smoke, 14);
		wgf_emitter3d_set_life(smoke, 4, 5);
		wgf_emitter3d_set_spawn_ellipsoid(smoke, 0.15f, 0.15f, 0.15f);
		wgf_emitter3d_set_velocity(smoke, 0, 0.8f, 0, 0.2f, 0.2f);
		wgf_emitter3d_set_spin(smoke, -0.5f, 0.5f);
		wgf_emitter3d_set_size(smoke, 0.6f, 2.2f, 0.3f);
		wgf_emitter3d_clear_color_keys(smoke);
		wgf_emitter3d_add_color_key(smoke, 0, 0xB0B0B000);
		wgf_emitter3d_add_color_key(smoke, 0.15f, 0xB0B0B070);
		wgf_emitter3d_add_color_key(smoke, 1, 0xD0D0D000);
		wgf_actor_set_position(smoke, x, 0.1f, z);
		wgf_actor_set_parent(smoke, sLayer);
		wgf_emitter3d_prewarm(smoke, 5);
		return smoke;
	}

	static void AddLamp(int i, wgf_color_t color, wgf_mesh_t mesh)
	{
		let glow = wgf_material_create(WGF_MATERIAL_SHADING_UNLIT);
		let lamp = wgf_light_create(WGF_LIGHT_TYPE_POINT);
		wgf_light_set_color(lamp, color);
		wgf_light_set_intensity(lamp, 14);
		wgf_light_set_range(lamp, 6);
		wgf_actor_set_parent(lamp, sLayer);
		let bulb = wgf_model_create(mesh);
		wgf_model_set_material(bulb, 0, glow);
		wgf_model_set_tint(bulb, color);
		wgf_resource_release(glow);
		wgf_actor_set_parent(bulb, lamp); // it goes where the lamp goes
		sLamps[i] = lamp;
	}

	static void Init(void* user)
	{
		wgf_asset_set_host("assets"); // the files beside the application
		wgf_render_set_clear_color(wgf_color_make(4, 5, 8, 255));
		sLayer = wgf_layer3d_create();
		wgf_layer3d_set_ambient(sLayer, WGF_COLOR_WHITE, 0.01f);
		let camera = wgf_camera3d_create();
		wgf_actor_set_position(camera, 0, 3.2f, 8.5f);
		wgf_actor_look_at(camera, 0, 1.5f, 0, 0, 1, 0);
		wgf_actor_set_parent(camera, sLayer);
		wgf_layer3d_set_camera(sLayer, camera);
		let ground = wgf_mesh_create_plane(24, 24, 0);
		wgf_actor_set_parent(wgf_model_create(ground), sLayer);
		wgf_resource_release(ground);
		let ball = wgf_mesh_create_sphere(0.07f, 12, 16);
		AddLamp(0, wgf_color_make(255, 150, 60, 255), ball);
		AddLamp(1, wgf_color_make(70, 120, 255, 255), ball);
		wgf_resource_release(ball);
		let puff = wgf_texture_create("textures/particle.png");
		for (int i < COLUMNS)
			sColumns[i] = AddSmoke(puff, (float)(i - 1) * 2.6f, 0);
		sDust = AddSmoke(puff, 0, 1.5f); // the same, thrown out low and at once
		wgf_emitter3d_clear(sDust);
		wgf_emitter3d_set_rate(sDust, 0);
		wgf_emitter3d_set_life(sDust, 0.8f, 1.6f);
		wgf_emitter3d_set_velocity(sDust, 0, 1.2f, 0, 1.5f, 0.6f);
		wgf_emitter3d_set_drag(sDust, 2);
		wgf_emitter3d_set_size(sDust, 0.3f, 1.2f, 0.4f);
		wgf_resource_release(puff);
	}

	static void Frame(void* user)
	{
		if (wgf_keyboard_is_pressed(WGF_KEY_ESCAPE) && wgf_app_can_quit())
			wgf_app_quit();
		if (wgf_mouse_is_pressed(WGF_MOUSE_BUTTON_LEFT)) wgf_emitter3d_burst(sDust, 40);
		if (wgf_keyboard_is_pressed(WGF_KEY_L))
		{
			sLit = (sLit == 1.0f) ? 0.5f : (sLit == 0.5f) ? 0.0f : 1.0f;
			for (let column in sColumns)
				wgf_emitter3d_set_lit(column, sLit);
			wgf_emitter3d_set_lit(sDust, sLit);
		}
		sTime += wgf_loop_get_frame_delta_time();
		for (int i < 2)
		{
			let turn = sTime * 0.5f + Math.PI_f * (float)i;
			wgf_actor_set_position(sLamps[i], 3.4f * Math.Cos(turn), 1.3f + 0.5f * Math.Sin(sTime * 0.8f + (float)i),
				1.6f * Math.Sin(turn));
		}
		wgf_layer3d_draw(sLayer);
		wgf_draw_text(0, "libwgf lit particles", 12, 36, 24, WGF_COLOR_RAYWHITE);
		wgf_draw_text(0, scope $"L: lit {(int)(sLit * 100.0f)}%   click / tap: dust", 12, 70, 16, WGF_COLOR_LIGHTGRAY);
	}

	public static int Main(String[] args)
	{
		wgf_window_set_title("libwgf lit particles");
		wgf_window_set_size(1000, 640);
		wgf_window_set_flags(WGF_WINDOW_FLAG_MSAA);
		wgf_debug_set_fps_visible(true);
		wgf_app_enable_emitters();
#if !WGF_NO_AUTOPILOT
		wgf_app_enable_autopilot(); // LIBWGF_AUTOPILOT can fly it (autopilot/smoke.autopilot)
#endif
		return wgf_app_run(=> Init, null, => Frame, null, null) ? 0 : 1;
	}
}
