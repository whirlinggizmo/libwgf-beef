// A 3D layer's bloom and grading (wgf_layer3d_set_bloom and the calls after it). Pillars stand in
// the dark between lamps, each an emissive ball brighter than white, and a fire's sparks: what is
// brighter than white glows, and the text, which is 2D, doesn't.
//
//   B            bloom, or none
//   UP, DOWN     how strong
//   LEFT, RIGHT  how far it spreads
//   1, 2, 3, 4   the grading: none, night, old film, vivid
//   ESC          quit, where quitting means anything
//
// libwgf's examples/c/gfx-bloom, in Beef.

using System;
using Wgf;
using static Wgf.Api;

namespace GfxBloom;

class Program
{
	const int LAMPS = 5;
	const int PILLARS = 7;

	/// The gradings: each one's name, contrast, saturation, and color filter.
	static (char8* name, float contrast, float saturation, wgf_color_t filter)[4] sLooks = .(
		("none", 1.0f, 1.0f, 0xFFFFFFFF),
		("night", 1.1f, 0.6f, 0x9FB8FFFF),
		("old film", 1.25f, 0.0f, 0xFFF0D8FF),
		("vivid", 1.1f, 1.6f, 0xFFFFFFFF));

	static wgf_color_t[LAMPS] sColors = .(0xFF9040FF, 0x40A0FFFF, 0xFF4060FF, 0x60FF90FF, 0xC070FFFF);
	/// The same, as light: an emissive color past 1 is brighter than white, so it glows.
	static (float r, float g, float b)[LAMPS] sGlow = .((1.0f, 0.28f, 0.05f), (0.05f, 0.35f, 1.0f),
		(1.0f, 0.05f, 0.12f), (0.12f, 1.0f, 0.28f), (0.53f, 0.16f, 1.0f));

	static wgf_actor_t sLayer;
	static wgf_actor_t[LAMPS] sLamps;
	static bool sBlooming = true;
	static float sStrength = 0.6f, sRadius = 0.6f, sTime;
	static int sLook;

	static wgf_actor_t Place(wgf_mesh_t mesh, wgf_material_t material, float x, float y, float z)
	{
		let model = wgf_model_create(mesh);
		wgf_model_set_material(model, 0, material);
		wgf_actor_set_position(model, x, y, z);
		wgf_actor_set_parent(model, sLayer);
		return model;
	}

	static void Init(void* user)
	{
		let ball = wgf_mesh_create_sphere(0.18f, 16, 24);
		let pillar = wgf_mesh_create_cube(0.5f, 2.6f, 0.5f);
		let ground = wgf_mesh_create_plane(30, 30, 0);
		let stone = wgf_material_create(WGF_MATERIAL_SHADING_PBR);
		wgf_render_set_clear_color(wgf_color_make(4, 5, 9, 255));
		sLayer = wgf_layer3d_create();
		let camera = wgf_camera3d_create();
		wgf_actor_set_position(camera, 0, 2.6f, 7.5f);
		wgf_actor_look_at(camera, 0, 1.0f, 0, 0, 1, 0);
		wgf_layer3d_set_camera(sLayer, camera);
		wgf_layer3d_set_ambient(sLayer, wgf_color_make(120, 140, 200, 255), 0.05f);
		wgf_material_set_color(stone, "base_color", wgf_color_make(150, 145, 140, 255));
		wgf_material_set_float(stone, "roughness", 0.55f);
		wgf_material_set_float(stone, "metallic", 0.0f);
		Place(ground, stone, 0, 0, 0);
		for (int i < PILLARS)
			Place(pillar, stone, 1.8f * (float)(i - PILLARS / 2), 1.3f, -1.6f);
		for (int i < LAMPS)
		{
			let glass = wgf_material_create(WGF_MATERIAL_SHADING_PBR);
			let light = wgf_light_create(WGF_LIGHT_TYPE_POINT);
			let glow = sGlow[i];
			wgf_material_set_color(glass, "base_color", WGF_COLOR_BLACK);
			wgf_material_set_vec3(glass, "emissive", 8.0f * glow.r, 8.0f * glow.g, 8.0f * glow.b);
			sLamps[i] = Place(ball, glass, 0, 0, 0);
			wgf_resource_release(glass);
			wgf_light_set_color(light, sColors[i]);
			wgf_light_set_intensity(light, 9.0f);
			wgf_light_set_range(light, 6.0f);
			wgf_actor_set_parent(light, sLamps[i]);
		}
		let sparks = wgf_emitter3d_create();
		wgf_emitter3d_set_rate(sparks, 90);
		wgf_emitter3d_set_life(sparks, 0.5f, 1.2f);
		wgf_emitter3d_set_velocity(sparks, 0, 1.6f, 0, 0.35f, 0.5f);
		wgf_emitter3d_set_size(sparks, 0.14f, 0.02f, 0.4f);
		wgf_emitter3d_set_color(sparks, wgf_color_make(255, 150, 50, 255), wgf_color_make(200, 40, 0, 0));
		wgf_actor_set_position(sparks, 0, 0.1f, 1.4f);
		wgf_actor_set_parent(sparks, sLayer);
		wgf_resource_release(stone);
		wgf_resource_release(ball);
		wgf_resource_release(pillar);
		wgf_resource_release(ground);
	}

	static void Frame(void* user)
	{
		let dt = wgf_loop_get_frame_delta_time();
		if (wgf_keyboard_is_pressed(WGF_KEY_ESCAPE) && wgf_app_can_quit())
			wgf_app_quit();
		if (wgf_keyboard_is_pressed(WGF_KEY_B)) sBlooming = !sBlooming;
		if (wgf_keyboard_is_down(WGF_KEY_UP)) sStrength = Math.Min(sStrength + dt, 3.0f);
		if (wgf_keyboard_is_down(WGF_KEY_DOWN)) sStrength = Math.Max(sStrength - dt, 0.0f);
		if (wgf_keyboard_is_down(WGF_KEY_RIGHT)) sRadius = Math.Min(sRadius + 0.5f * dt, 1.0f);
		if (wgf_keyboard_is_down(WGF_KEY_LEFT)) sRadius = Math.Max(sRadius - 0.5f * dt, 0.0f);
		if (wgf_keyboard_is_pressed(WGF_KEY_1)) sLook = 0;
		if (wgf_keyboard_is_pressed(WGF_KEY_2)) sLook = 1;
		if (wgf_keyboard_is_pressed(WGF_KEY_3)) sLook = 2;
		if (wgf_keyboard_is_pressed(WGF_KEY_4)) sLook = 3;
		sTime += dt;
		for (int i < LAMPS)
		{
			let at = 0.4f * sTime + 6.2832f * (float)i / (float)LAMPS;
			wgf_actor_set_position(sLamps[i], 4.2f * Math.Cos(at), 1.1f + 0.4f * Math.Sin(2.0f * at),
				2.4f * Math.Sin(at) - 0.6f);
		}
		let look = sLooks[sLook];
		wgf_layer3d_set_bloom(sLayer, sBlooming ? sStrength : 0.0f);
		wgf_layer3d_set_bloom_radius(sLayer, sRadius);
		wgf_layer3d_set_contrast(sLayer, look.contrast);
		wgf_layer3d_set_saturation(sLayer, look.saturation);
		wgf_layer3d_set_color_filter(sLayer, look.filter);
		wgf_layer3d_draw(sLayer);
		let line = scope String();
		line.AppendF("B: {}   UP, DOWN: strength {:F1}   LEFT, RIGHT: radius {:F1}   1 2 3 4: grading {}",
			sBlooming ? "bloom" : "no bloom", (double)sStrength, (double)sRadius, StringView(look.name));
		wgf_draw_text(0, "libwgf bloom: what is brighter than white glows", 14, 40, 20, WGF_COLOR_RAYWHITE);
		wgf_draw_text(0, line, 14, 70, 14, WGF_COLOR_LIGHTGRAY);
	}

	public static int Main(String[] args)
	{
		wgf_window_set_size(1280, 720);
		wgf_window_set_title("libwgf: bloom");
		wgf_window_set_flags(WGF_WINDOW_FLAG_MSAA);
		wgf_debug_set_fps_visible(true);
		wgf_app_enable_emitters();
#if !WGF_NO_AUTOPILOT
		wgf_app_enable_autopilot(); // LIBWGF_AUTOPILOT can fly it (autopilot/smoke.autopilot)
#endif
		return wgf_app_run(=> Init, null, => Frame, null, null) ? 0 : 1;
	}
}
