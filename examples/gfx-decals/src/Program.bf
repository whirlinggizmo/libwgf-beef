// Decals (wgf_decal3d.bf): paint splashed on a floor of tiles and on what stands on it, wet, so that
// the lamps glint in it; and a marker that circles, giving off a light of its own, laid over whatever
// it passes. The pictures are made here.
//
//   CLICK   a splash where the pointer is, on what is there, out of its surface
//   M       how they are drawn: FULL, SIMPLE, or not
//   C       no splashes
//   ESC     quit, where quitting means anything
//
// libwgf's examples/c/gfx-decals, in Beef.

using System;
using Wgf;
using static Wgf.Api;

namespace GfxDecals;

class Program
{
	const int TILES = 5;
	const int MOST_SPLASHES = 60;

	static wgf_actor_t sLayer, sMarker;
	static wgf_actor_t[MOST_SPLASHES] sSplashes;
	static wgf_texture_t sSplash;
	static wgf_decal_mode_t sMode = WGF_DECAL_MODE_FULL;
	static int sNext;
	static float sTime;

	static wgf_color_t[4] sPaints = .(0xC01028FF, 0x1060D0FF, 0xD0A010FF, 0x208040FF);

	/// A splash's drops: where each is in the picture, and its radius.
	static (float x, float y, float radius)[7] sDrops = .((0.8f, 0.25f, 0.05f), (0.15f, 0.3f, 0.04f),
		(0.85f, 0.7f, 0.035f), (0.3f, 0.88f, 0.05f), (0.62f, 0.9f, 0.025f), (0.12f, 0.62f, 0.03f),
		(0.55f, 0.08f, 0.04f));

	/// White, covering 0..1 as much as `covers` returns for each pixel.
	static wgf_texture_t MakePicture(function float(int32 x, int32 y) covers)
	{
		let image = wgf_image_create_color(256, 256, wgf_color_make(255, 255, 255, 0));
		for (int32 y < 256)
			for (int32 x < 256)
				wgf_image_set_pixel(image, x, y,
					wgf_color_make(255, 255, 255, (int32)(Math.Clamp(covers(x, y), 0.0f, 1.0f) * 255.0f)));
		let texture = wgf_texture_create_from_image(image);
		wgf_resource_release(image);
		return texture;
	}

	/// A splash: a blot of an uneven edge, and drops around it.
	static float SplashCovers(int32 x, int32 y)
	{
		let u = (float)x / 255.0f, v = (float)y / 255.0f, dx = u - 0.5f, dy = v - 0.5f;
		let turn = Math.Atan2(dy, dx);
		let edge = 0.27f + 0.035f * Math.Sin(3.0f * turn + 1.0f) + 0.03f * Math.Sin(7.0f * turn) +
			0.02f * Math.Sin(13.0f * turn + 2.0f);
		var cover = (edge - Math.Sqrt(dx * dx + dy * dy)) * 60.0f;
		for (let drop in sDrops)
		{
			let ox = u - drop.x, oy = v - drop.y;
			cover = Math.Max(cover, (drop.radius - Math.Sqrt(ox * ox + oy * oy)) * 90.0f);
		}
		return cover;
	}

	/// A spell's marker: two rings, and rays between them.
	static float RuneCovers(int32 x, int32 y)
	{
		let dx = (float)x / 127.5f - 1.0f, dy = (float)y / 127.5f - 1.0f;
		let far = Math.Sqrt(dx * dx + dy * dy), turn = Math.Atan2(dy, dx);
		var cover = Math.Max(1.0f - Math.Abs(far - 0.92f) * 30.0f, 1.0f - Math.Abs(far - 0.6f) * 40.0f);
		if (far > 0.6f && far < 0.92f) cover = Math.Max(cover, 1.0f - (1.0f - Math.Cos(turn * 9.0f)) * 14.0f);
		if (far < 0.6f) cover = Math.Max(cover, 1.0f - Math.Abs(Math.Cos(turn * 1.5f) * far) * 25.0f);
		return cover;
	}

	static wgf_actor_t Place(wgf_mesh_t mesh, wgf_color_t color, float x, float y, float z)
	{
		let model = wgf_model_create(mesh);
		wgf_model_set_tint(model, color);
		wgf_actor_set_position(model, x, y, z);
		wgf_actor_set_parent(model, sLayer);
		return model;
	}

	/// A splash at a point of a surface, out of it: its box's y axis along the normal.
	static void Splash(float x, float y, float z, float nx, float ny, float nz)
	{
		ref wgf_actor_t decal = ref sSplashes[sNext % MOST_SPLASHES];
		let size = 2.1f + 0.6f * Math.Sin(2.4f * (float)sNext);
		let across = Math.Sqrt(nx * nx + nz * nz);
		if (decal == 0)
		{
			decal = wgf_decal3d_create(sSplash);
			wgf_decal3d_set_roughness(decal, 0.12f);
			wgf_actor_set_parent(decal, sLayer);
		}
		wgf_actor_set_visible(decal, true);
		wgf_decal3d_set_tint(decal, sPaints[sNext % 4]);
		wgf_decal3d_set_size(decal, size, 0.5f, size);
		wgf_actor_set_position(decal, x, y, z);
		if (across < 0.01f)
			wgf_actor_set_rotation(decal, 0, 1.7f * (float)sNext, 0);
		else
			wgf_actor_set_rotation(decal, Math.Atan2(across, ny), Math.Atan2(nx, nz), 0);
		sNext++;
	}

	static void Init(void* user)
	{
		let tile = wgf_mesh_create_cube(2.96f, 0.2f, 2.96f);
		let crate = wgf_mesh_create_cube(1, 1, 1);
		let ball = wgf_mesh_create_sphere(0.7f, 24, 32);
		wgf_render_set_clear_color(wgf_color_make(10, 12, 18, 255));
		sLayer = wgf_layer3d_create();
		let camera = wgf_camera3d_create();
		wgf_actor_set_position(camera, 0, 6.5f, 7.5f);
		wgf_actor_look_at(camera, 0, 0, 0.3f, 0, 1, 0);
		wgf_layer3d_set_camera(sLayer, camera);
		wgf_layer3d_set_ambient(sLayer, wgf_color_make(150, 170, 220, 255), 0.3f);
		wgf_layer3d_set_bloom(sLayer, 0.8f);
		for (int z < TILES) // a floor in pieces: each shows 8 decals of its own
			for (int x < TILES)
				Place(tile, ((x + z) % 2 == 0) ? wgf_color_make(120, 116, 110, 255) : wgf_color_make(96, 94, 92, 255),
					3.0f * (float)(x - TILES / 2), -0.1f, 3.0f * (float)(z - TILES / 2));
		wgf_actor_set_rotation(Place(crate, wgf_color_make(150, 110, 70, 255), -1.9f, 0.5f, -0.4f), 0, 0.5f, 0);
		wgf_actor_set_rotation(Place(crate, wgf_color_make(150, 110, 70, 255), 2.4f, 0.5f, 1.2f), 0, -0.3f, 0);
		Place(ball, wgf_color_make(170, 170, 176, 255), 0.6f, 0.7f, -0.8f);
		wgf_color_t[3] lamps = .(0xFFB060FF, 0x80A0FFFF, 0xFF7050FF);
		for (int i < 3)
		{
			let lamp = wgf_light_create(WGF_LIGHT_TYPE_POINT);
			wgf_light_set_color(lamp, lamps[i]);
			wgf_light_set_intensity(lamp, 45);
			wgf_light_set_range(lamp, 14);
			wgf_actor_set_position(lamp, 4.0f * (float)(i - 1), 2.6f, (i == 1) ? -4.0f : 1.0f);
			wgf_light_set_shadow_casting(lamp, true);
			wgf_actor_set_parent(lamp, sLayer);
		}
		wgf_resource_release(tile);
		wgf_resource_release(crate);
		wgf_resource_release(ball);
		sSplash = MakePicture(=> SplashCovers);
		let rune = MakePicture(=> RuneCovers);
		(float x, float z)[6] first = .((-2.2f, 0.8f), (0.4f, 1.9f), (2.6f, 0.2f),
			(-0.9f, -1.2f), (1.6f, -2.0f), (-3.4f, -2.1f));
		for (let at in first)
			Splash(at.x, 0, at.z, 0, 1, 0);
		sMarker = wgf_decal3d_create(rune);
		wgf_decal3d_set_size(sMarker, 2.2f, 3.0f, 2.2f);
		wgf_decal3d_set_tint(sMarker, wgf_color_make(120, 230, 255, 255));
		wgf_decal3d_set_emissive(sMarker, WGF_COLOR_WHITE, 3.0f);
		wgf_actor_set_parent(sMarker, sLayer);
	}

	static void Frame(void* user)
	{
		if (wgf_keyboard_is_pressed(WGF_KEY_ESCAPE) && wgf_app_can_quit())
			wgf_app_quit();
		if (wgf_keyboard_is_pressed(WGF_KEY_M))
		{
			sMode = (sMode == WGF_DECAL_MODE_FULL) ? WGF_DECAL_MODE_SIMPLE :
				(sMode == WGF_DECAL_MODE_SIMPLE) ? WGF_DECAL_MODE_NONE : WGF_DECAL_MODE_FULL;
			wgf_layer3d_set_decal_mode(sLayer, sMode);
		}
		if (wgf_keyboard_is_pressed(WGF_KEY_C))
			for (let decal in sSplashes)
				if (decal != 0) wgf_actor_set_visible(decal, false);
		if (wgf_mouse_is_pressed(WGF_MOUSE_BUTTON_LEFT))
		{
			let at = wgf_mouse_get_position();
			float[8] hit = ?; // the surface's normal, a 0, the point, and how far
			if (wgf_layer3d_pick(sLayer, at.x, at.y, &hit, 8) != 0)
				Splash(hit[4], hit[5], hit[6], hit[0], hit[1], hit[2]);
		}
		sTime += wgf_loop_get_frame_delta_time();
		wgf_actor_set_position(sMarker, 2.6f * Math.Cos(0.5f * sTime), 0.4f, 1.6f * Math.Sin(0.5f * sTime) + 0.4f);
		wgf_actor_set_rotation(sMarker, 0, sTime, 0);
		wgf_layer3d_draw(sLayer);
		let mode = (sMode == WGF_DECAL_MODE_FULL) ? "full" : (sMode == WGF_DECAL_MODE_SIMPLE) ? "simple" : "none";
		wgf_draw_text(0, "libwgf decals: wet paint, and a marker of light", 14, 40, 20, WGF_COLOR_RAYWHITE);
		wgf_draw_text(0, scope $"CLICK: a splash   M: {mode}   C: clean", 14, 70, 14, WGF_COLOR_LIGHTGRAY);
	}

	public static int Main(String[] args)
	{
		wgf_window_set_size(1280, 720);
		wgf_window_set_title("libwgf: decals");
		wgf_window_set_flags(WGF_WINDOW_FLAG_MSAA);
		wgf_debug_set_fps_visible(true);
		wgf_app_enable_decals();
		wgf_app_enable_shadows();
#if !WGF_NO_AUTOPILOT
		wgf_app_enable_autopilot(); // LIBWGF_AUTOPILOT can fly it (autopilot/smoke.autopilot)
#endif
		return wgf_app_run(=> Init, null, => Frame, null, null) ? 0 : 1;
	}
}
