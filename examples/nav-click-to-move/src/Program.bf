// Click to move around walls: a navmesh (wgf_navmesh.h) built from a level's models, and a hero, a
// capsule on the 3D arcade body, walking the path's corners one after another. The level is a room
// of walls with gaps, a block too high to climb, and a stair up to a landing. On its own the hero
// walks to one place after another across the room; a click on the floor sends it there instead.
// The path's corners are marked, and the text shows how many it has.
//
//   click  walk there
//   ESC    quit
//
// libwgf's examples/c/nav-click-to-move, in Beef.

using System;
using Wgf;
using static Wgf.Api;

namespace NavClickToMove;

class Program
{
	const float SPEED = 4.0f;
	const int CORNERS = 32;

	static wgf_actor_t sCamera, sLayer, sLevel, sHero;
	static wgf_actor_t[CORNERS] sMarkers;
	static wgf_navmesh_t sNav;
	static float[3 * CORNERS] sPath;
	static int32 sCorners;
	static int sNext, sPlace;
	static bool sClicked;

	/// The places the hero walks to on its own: x, y, z.
	static (float x, float y, float z)[5] sPlaces = .((-8, 0, -8), (8, 0, 8), (-8, 1, 7), (8, 0, -8), (0, 0, 0));

	static wgf_material_t Material(float r, float g, float b)
	{
		let m = wgf_material_create(WGF_MATERIAL_SHADING_PBR);
		wgf_material_set_vec4(m, "base_color", r, g, b, 1.0f);
		wgf_material_set_float(m, "roughness", 0.85f);
		return m;
	}

	/// A box of w, h, d with its centre at x, y, z under the level.
	static void Block(float w, float h, float d, float x, float y, float z, wgf_material_t m)
	{
		let mesh = wgf_mesh_create_cube(w, h, d);
		let model = wgf_model_create(mesh);
		wgf_resource_release(mesh);
		wgf_model_set_material(model, -1, m);
		wgf_actor_set_position(model, x, y, z);
		wgf_actor_set_parent(model, sLevel);
	}

	/// A path from where the hero stands to x, y, z, its corners marked.
	static void WalkTo(float x, float y, float z)
	{
		let at = wgf_actor_get_position(sHero);
		sCorners = wgf_navmesh_find_path(sNav, at.x, at.y - 0.9f, at.z, x, y, z, &sPath, 3 * CORNERS);
		sNext = 1;
		for (int i < CORNERS)
		{
			wgf_actor_set_visible(sMarkers[i], i < sCorners);
			if (i < sCorners)
				wgf_actor_set_position(sMarkers[i], sPath[3 * i], sPath[3 * i + 1] + 0.05f, sPath[3 * i + 2]);
		}
	}

	static void Init(void* user)
	{
		wgf_render_set_clear_color(wgf_color_make(24, 26, 34, 255));
		sCamera = wgf_camera3d_create();
		sLayer = wgf_layer3d_create();
		wgf_layer3d_set_camera(sLayer, sCamera);
		wgf_layer3d_set_ambient(sLayer, WGF_COLOR_WHITE, 0.4f);
		let sun = wgf_light_create(WGF_LIGHT_TYPE_DIRECTIONAL);
		wgf_actor_look_at(sun, -0.4f, -1.0f, -0.5f, 0, 1, 0);
		wgf_light_set_intensity(sun, 2.5f);
		wgf_light_set_shadow_casting(sun, true);
		wgf_actor_set_parent(sun, sLayer);

		let stone = Material(0.35f, 0.36f, 0.4f);
		let accent = Material(0.55f, 0.45f, 0.3f);
		let mark = Material(1.0f, 0.8f, 0.2f);
		sLevel = wgf_actor_create();
		wgf_actor_set_parent(sLevel, sLayer);
		Block(22, 1, 22, 0, -0.5f, 0, stone);          // the floor: its top at 0
		Block(14, 2, 0.5f, -4, 1, -3, stone);          // walls with gaps at their ends
		Block(14, 2, 0.5f, 4, 1, 3, stone);
		Block(0.5f, 2, 6, 3, 1, -7, stone);
		Block(3, 1.5f, 3, -6, 0.75f, -7, accent);      // a block too high to climb
		Block(4, 1, 4, -8, 0.5f, 7, accent);           // a landing, 1 up, x from -10 to -6
		for (int i < 4)                                // a stair of 0.25 steps down from it along +x
		{
			let h = 1.0f - 0.25f * (float)i;
			Block(1, h, 2, -5.5f + (float)i, h / 2, 7, accent);
		}
		Block(22, 2, 0.5f, 0, 1, 10.75f, stone);       // the room's walls
		Block(22, 2, 0.5f, 0, 1, -10.75f, stone);
		Block(0.5f, 2, 22, 10.75f, 1, 0, stone);
		Block(0.5f, 2, 22, -10.75f, 1, 0, stone);
		wgf_actor_add_component(sLevel, WGF_COMPONENT_COLLIDER);
		wgf_collider_set_mesh(sLevel);

		sNav = wgf_navmesh_create();
		wgf_navmesh_set_agent(sNav, 0.35f, 1.8f, 0.4f, 45);
		wgf_navmesh_add_actor(sNav, sLevel);

		sHero = wgf_actor_create();
		wgf_actor_set_parent(sHero, sLayer);
		wgf_actor_set_position(sHero, 0, 1.0f, 0);
		wgf_actor_add_component(sHero, WGF_COMPONENT_ARCADE3D);
		wgf_arcade3d_set_capsule(sHero, 0.35f, 1.8f);
		wgf_arcade3d_set_step_height(sHero, 0.4f);
		wgf_arcade3d_set_gravity(sHero, 20.0f);
		var mesh = wgf_mesh_create_capsule(0.35f, 1.8f, 8, 16);
		let body = wgf_model_create(mesh);
		wgf_resource_release(mesh);
		wgf_model_set_material(body, -1, Material(0.3f, 0.6f, 0.9f));
		wgf_actor_set_parent(body, sHero);

		mesh = wgf_mesh_create_cube(0.3f, 0.1f, 0.3f);
		for (int i < CORNERS)
		{
			sMarkers[i] = wgf_model_create(mesh);
			wgf_model_set_material(sMarkers[i], -1, mark);
			wgf_actor_set_visible(sMarkers[i], false);
			wgf_actor_set_parent(sMarkers[i], sLayer);
		}
		wgf_resource_release(mesh);
	}

	static void Tick(void* user)
	{
		let at = wgf_actor_get_position(sHero);
		float x = 0.0f, z = 0.0f;
		if (wgf_mouse_is_pressed(WGF_MOUSE_BUTTON_LEFT)) // the floor's place under the cursor
		{
			let m = wgf_mouse_get_position();
			let o = wgf_camera3d_screen_to_origin(sCamera, m.x, m.y);
			let d = wgf_camera3d_screen_to_direction(sCamera, m.x, m.y);
			float[7] hit = default;
			wgf_actor_t met = 0;
			if (wgf_collider_cast_ray(sLayer, o.x, o.y, o.z, d.x, d.y, d.z, 100, -1, &met, 1, &hit, 7) == 1)
			{
				sClicked = true;
				WalkTo(hit[0], hit[1], hit[2]);
			}
		}
		if (sCorners == 0 && !sClicked && wgf_resource_get_status(sNav) == WGF_RESOURCE_STATUS_READY)
		{
			let p = sPlaces[sPlace];
			sPlace = (sPlace + 1) % sPlaces.Count;
			WalkTo(p.x, p.y, p.z);
		}
		if (sNext < sCorners) // toward the next corner, then the one after
		{
			x = sPath[3 * sNext] - at.x;
			z = sPath[3 * sNext + 2] - at.z;
			if (x * x + z * z < 0.04f)
			{
				sNext++;
				if (sNext == sCorners) sCorners = 0;
			}
		}
		let length = Math.Sqrt(x * x + z * z);
		if (length > 0.0f)
		{
			let speed = Math.Min(SPEED, length * 10.0f);
			x *= speed / length;
			z *= speed / length;
		}
		wgf_arcade3d_set_velocity(sHero, x, wgf_arcade3d_get_velocity(sHero).y, z);
	}

	static void Frame(void* user)
	{
		let at = wgf_actor_get_position(sHero);
		if (wgf_app_can_quit() && wgf_keyboard_is_pressed(WGF_KEY_ESCAPE))
			wgf_app_quit();
		wgf_actor_set_position(sCamera, at.x, at.y + 14.0f, at.z + 10.0f);
		wgf_actor_look_at(sCamera, at.x, at.y, at.z, 0, 1, 0);
		wgf_layer3d_draw(sLayer);
		let line = scope String();
		line.AppendF("libwgf navmesh: {}, a path of {} corners",
			wgf_resource_get_status(sNav) == WGF_RESOURCE_STATUS_READY ? "built" : "building", sCorners);
		wgf_draw_text(0, line, 12, 36, 20, WGF_COLOR_RAYWHITE);
		wgf_draw_text(0, wgf_app_can_quit() ? "click: walk there   ESC: quit" : "click: walk there", 12, 64, 16,
			WGF_COLOR_LIGHTGRAY);
	}

	public static int Main(String[] args)
	{
		wgf_window_set_title("libwgf click to move");
		wgf_window_set_size(1000, 600);
		wgf_window_set_flags(WGF_WINDOW_FLAG_MSAA);
		wgf_window_set_resizable(true);
		wgf_debug_set_fps_visible(true);
		wgf_app_enable_arcade3d();
		wgf_app_enable_shadows();
#if !WGF_NO_AUTOPILOT
		wgf_app_enable_autopilot(); // LIBWGF_AUTOPILOT can fly it (autopilot/smoke.autopilot)
#endif
		return wgf_app_run(=> Init, => Tick, => Frame, null, null) ? 0 : 1;
	}
}
