// A light volume (wgf_light_volume.bf): 12 rooms with 6 lamps each, 72 in all, baked into a grid of
// cells. The walls stop the light, which falls through the doors into the next room, and the balls that go
// from room to room are lit by where they are. The white lamp that goes with one is live, as it moves.
//
//   SPACE      the lamps baked, or live: then a model is lit by the 8 that reach it most, through the walls
//   UP, DOWN   smaller or larger cells, baked again
//   ESC        quit, where quitting means anything
//
// libwgf's examples/c/gfx-light-volume, in Beef.

using System;
using Wgf;
using static Wgf.Api;

namespace GfxLightVolume;

class Program
{
	const int ACROSS = 4;
	const int DEEP = 3;
	const float ROOM = 6.0f;
	const float TALL = 2.4f;
	const int LAMPS = ACROSS * DEEP * 6;
	const int BALLS = 5;

	static wgf_color_t[4] sColors = .(0xFFB46EFF, 0x78B4FFFF, 0xFF7A6EFF, 0x8CFFA0FF);

	static wgf_actor_t sLayer, sCamera, sVolume;
	static wgf_actor_t[LAMPS] sLamps;
	static wgf_actor_t[BALLS] sBalls;
	static bool sBaked = true;
	static float sCell = 0.5f, sTime;

	static wgf_material_t Matte(int32 r, int32 g, int32 b)
	{
		let material = wgf_material_create(WGF_MATERIAL_SHADING_PBR);
		wgf_material_set_color(material, "base_color", wgf_color_make(r, g, b, 255));
		wgf_material_set_float(material, "roughness", 0.9f);
		wgf_material_set_float(material, "metallic", 0.0f);
		return material;
	}

	static wgf_actor_t Place(wgf_mesh_t mesh, wgf_material_t material, float x, float y, float z)
	{
		let model = wgf_model_create(mesh);
		wgf_model_set_material(model, 0, material);
		wgf_actor_set_position(model, x, y, z);
		wgf_actor_set_parent(model, sLayer);
		return model;
	}

	/// A wall as long as a room with a door in its middle, along x or along z.
	static void Wall(wgf_material_t material, float x, float z, bool alongX)
	{
		let half = 0.5f * (ROOM - 1.6f);
		let part = alongX ? wgf_mesh_create_cube(half, TALL, 0.3f) : wgf_mesh_create_cube(0.3f, TALL, half);
		for (int side = -1; side <= 1; side += 2)
		{
			let off = (float)side * 0.5f * (half + 1.6f);
			Place(part, material, alongX ? x + off : x, 0.5f * TALL, alongX ? z : z + off);
		}
		wgf_resource_release(part);
	}

	/// The lamps into the volume, or none of them: a volume without a light doesn't light anything.
	static void Bake()
	{
		if (sVolume != 0)
			wgf_actor_destroy(sVolume, WGF_ACTOR_DESTROY_CHILDREN);
		sVolume = wgf_light_volume_create(ROOM * ACROSS + 1, 3, ROOM * DEEP + 1, sCell);
		wgf_actor_set_position(sVolume, 0, 1.5f, 0); // its middle: from the floor up
		wgf_actor_set_parent(sVolume, sLayer);
		for (let lamp in sLamps)
			wgf_light_set_baked(lamp, sBaked);
		wgf_light_volume_bake(sVolume);
		wgf_layer3d_prepare_shaders(sLayer, WGF_LAYER3D_CHANGE_NONE);
	}

	/// A lamp, and the bulb it is seen as.
	static wgf_actor_t Lamp(wgf_mesh_t bulb, wgf_color_t color, float x, float z)
	{
		let glass = wgf_material_create(WGF_MATERIAL_SHADING_UNLIT);
		wgf_material_set_color(glass, "base_color", color);
		wgf_model_set_shadow_casting(Place(bulb, glass, x, 1.3f, z), false); // a bulb doesn't stop its own light
		wgf_resource_release(glass);
		let lamp = wgf_light_create(WGF_LIGHT_TYPE_POINT);
		wgf_light_set_color(lamp, color);
		wgf_light_set_intensity(lamp, 2);
		wgf_light_set_range(lamp, 7);
		wgf_light_set_specular(lamp, 0);
		wgf_actor_set_position(lamp, x, 1.3f, z);
		wgf_actor_set_parent(lamp, sLayer);
		return lamp;
	}

	static void Init(void* user)
	{
		let tile = wgf_mesh_create_plane(ROOM, ROOM, 0);
		let bulb = wgf_mesh_create_sphere(0.07f, 8, 12);
		let ball = wgf_mesh_create_sphere(0.45f, 24, 32);
		let stone = Matte(170, 165, 155);
		let plaster = Matte(200, 195, 185);
		let white = Matte(235, 235, 235);
		let live = wgf_light_create(WGF_LIGHT_TYPE_POINT);
		sLayer = wgf_layer3d_create();
		sCamera = wgf_camera3d_create();
		wgf_layer3d_set_camera(sLayer, sCamera);
		wgf_layer3d_set_ambient(sLayer, WGF_COLOR_WHITE, 0.01f);
		int k = 0;
		for (int z < DEEP)
		{
			for (int x < ACROSS)
			{
				let cx = ROOM * ((float)x - 0.5f * (ACROSS - 1)), cz = ROOM * ((float)z - 0.5f * (DEEP - 1));
				Place(tile, stone, cx, 0, cz);
				if (x > 0) Wall(plaster, cx - 0.5f * ROOM, cz, false);
				if (z > 0) Wall(plaster, cx, cz - 0.5f * ROOM, true);
				for (int i < 6) // along two sides of its room, one color a room
				{
					let side = (i < 3) ? -1.0f : 1.0f, along = 1.9f * (float)(i % 3 - 1);
					sLamps[k++] = Lamp(bulb, sColors[(x + 2 * z) % 4], cx + side * 2.3f, cz + along);
				}
			}
		}
		for (int i < BALLS) // they move, so the bake is without them
		{
			sBalls[i] = Place(ball, white, 0, 0.45f, 0);
			wgf_model_set_shadow_casting(sBalls[i], false);
		}
		wgf_light_set_intensity(live, 5);
		wgf_light_set_range(live, 4);
		wgf_light_set_specular(live, 0);
		wgf_actor_set_position(live, 0, 1.4f, 0);
		wgf_actor_set_parent(live, sBalls[0]);
		Bake();
		wgf_resource_release(tile);
		wgf_resource_release(bulb);
		wgf_resource_release(ball);
		wgf_resource_release(stone);
		wgf_resource_release(plaster);
		wgf_resource_release(white);
	}

	static void Frame(void* user)
	{
		if (wgf_keyboard_is_pressed(WGF_KEY_ESCAPE) && wgf_app_can_quit())
			wgf_app_quit();
		if (wgf_keyboard_is_pressed(WGF_KEY_SPACE))
		{
			sBaked = !sBaked;
			Bake();
		}
		if (wgf_keyboard_is_pressed(WGF_KEY_UP) && sCell > 0.25f)
		{
			sCell *= 0.5f;
			Bake();
		}
		if (wgf_keyboard_is_pressed(WGF_KEY_DOWN) && sCell < 2.0f)
		{
			sCell *= 2.0f;
			Bake();
		}
		sTime += wgf_loop_get_frame_delta_time();
		for (int i < BALLS) // through the doors, along the rows and the columns of rooms
		{
			let way = Math.Sin(0.35f * sTime + 1.3f * (float)i);
			if (i < DEEP)
				wgf_actor_set_position(sBalls[i], way * 0.42f * ROOM * ACROSS, 0.45f, ROOM * (float)(i - 1));
			else
				wgf_actor_set_position(sBalls[i], ROOM * ((float)i - 3.5f), 0.45f, way * 0.42f * ROOM * DEEP);
		}
		wgf_actor_set_position(sCamera, 3 * Math.Sin(0.1f * sTime), 17, 13);
		wgf_actor_look_at(sCamera, 0, 0, 0.8f, 0, 1, 0);
		wgf_layer3d_draw(sLayer);

		let how = sBaked ? "baked" : "live, 8 a model";
		wgf_draw_text(0, "libwgf light volume: still lights baked into a grid", 14, 40, 20, WGF_COLOR_RAYWHITE);
		wgf_draw_text(0, scope $"SPACE: the {LAMPS} lamps are {how}   UP, DOWN: cells of {sCell:F2}", 14, 70, 14,
			WGF_COLOR_RAYWHITE);
	}

	public static int Main(String[] args)
	{
		wgf_window_set_size(1280, 720);
		wgf_window_set_title("libwgf: light volume");
		wgf_window_set_flags(WGF_WINDOW_FLAG_MSAA);
		wgf_render_set_clear_color(WGF_COLOR_BLACK);
		wgf_debug_set_fps_visible(true);
#if !WGF_NO_AUTOPILOT
		wgf_app_enable_autopilot(); // LIBWGF_AUTOPILOT can fly it (autopilot/smoke.autopilot)
#endif
		return wgf_app_run(=> Init, null, => Frame, null, null) ? 0 : 1;
	}
}
