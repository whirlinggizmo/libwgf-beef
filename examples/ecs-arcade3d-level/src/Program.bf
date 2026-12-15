// A capsule walking a level without a physics world: a 3D arcade body with a capsule
// (wgf_arcade3d_set_capsule) on a mesh collider (wgf_collider_set_mesh), the level's models made in
// code under one actor whose collider is their triangles. The hero, 0.35 by 1.8 with a step height
// of 0.4, walks a loop on its own: up a stair of 0.25 steps, along the landing, down a 25 degree
// ramp, and around a block too high to step onto, sliding along the walls. WASD walks it instead
// (toward the camera's view), SPACE jumps. The text shows whether it is grounded, and the ground's
// slope.
//
//   WASD   walk
//   SPACE  jump
//   ESC    quit
//
// libwgf's examples/c/ecs-arcade3d-level, in Beef.

using System;
using Wgf;
using static Wgf.Api;

namespace EcsArcade3dLevel;

class Program
{
	const float SPEED = 4.0f;

	static wgf_actor_t sCamera, sLayer, sLevel, sHero;
	static wgf_material_t sStone, sAccent;
	static int sWaypoint;
	static bool sSteered;

	/// The loop the hero walks on its own: x, z of each place it heads for.
	static (float x, float z)[7] sLoop = .((-6, 4), (-6, -2), (-1, -2.5f), (3, -6), (8, -6), (8, 6), (0, 6));

	/// A box of w by h by d placed with its centre at x, y, z under the level.
	static void Block(float w, float h, float d, float x, float y, float z, wgf_material_t material)
	{
		let mesh = wgf_mesh_create_cube(w, h, d);
		let model = wgf_model_create(mesh);
		wgf_resource_release(mesh);
		wgf_model_set_material(model, -1, material);
		wgf_actor_set_position(model, x, y, z);
		wgf_actor_set_parent(model, sLevel);
	}

	static wgf_material_t Material(float r, float g, float b)
	{
		let m = wgf_material_create(WGF_MATERIAL_SHADING_PBR);
		wgf_material_set_vec4(m, "base_color", r, g, b, 1.0f);
		wgf_material_set_float(m, "roughness", 0.85f);
		return m;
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

		sStone = Material(0.35f, 0.36f, 0.4f);
		sAccent = Material(0.55f, 0.45f, 0.3f);
		sLevel = wgf_actor_create();
		wgf_actor_set_parent(sLevel, sLayer);
		Block(20, 1, 20, 0, -0.5f, 0, sStone);              // the floor: its top at 0
		for (int i < 4)                                     // a stair of 0.25 steps up to a landing
			Block(3, 0.25f * (float)(i + 1), 1, -6, 0.125f * (float)(i + 1), 2.5f - (float)i, sAccent);
		Block(3, 1, 4, -6, 0.5f, -2, sAccent);              // the landing, 1 up
		{   // down a 25 degree ramp from the landing's side, along +x, two triangles with both faces
			let run = 1.0f / Math.Tan(0.436332f);
			float[12] p = .(-4.5f, 1, -4, -4.5f, 1, -1, -4.5f + run, 0, -1, -4.5f + run, 0, -4);
			int32[12] ix = .(0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2);
			let mesh = wgf_mesh_create_triangles(&p, 12, null, 0, null, 0, &ix, 12);
			let body = wgf_model_create(mesh);
			wgf_resource_release(mesh);
			wgf_model_set_material(body, -1, sAccent);
			wgf_actor_set_parent(body, sLevel);
		}
		Block(2, 1.2f, 2, 6, 0.6f, -3, sStone);             // a block too high to step onto
		Block(20, 2, 0.5f, 0, 1, 9.75f, sStone);            // walls
		Block(0.5f, 2, 20, 9.75f, 1, 0, sStone);
		wgf_actor_add_component(sLevel, WGF_COMPONENT_COLLIDER);
		wgf_collider_set_mesh(sLevel); // the triangles of every model under it

		sHero = wgf_actor_create();
		wgf_actor_set_parent(sHero, sLayer);
		wgf_actor_set_position(sHero, 0, 1.0f, 6);
		wgf_actor_add_component(sHero, WGF_COMPONENT_ARCADE3D);
		wgf_arcade3d_set_capsule(sHero, 0.35f, 1.8f);
		wgf_arcade3d_set_step_height(sHero, 0.4f);
		wgf_arcade3d_set_gravity(sHero, 20.0f);
		let mesh = wgf_mesh_create_capsule(0.35f, 1.8f, 8, 16);
		let body = wgf_model_create(mesh);
		wgf_resource_release(mesh);
		wgf_model_set_material(body, -1, Material(0.3f, 0.6f, 0.9f));
		wgf_actor_set_parent(body, sHero);
	}

	static void Tick(void* user)
	{
		let at = wgf_actor_get_position(sHero);
		float x = 0.0f, z = 0.0f;
		if (wgf_keyboard_is_down(WGF_KEY_W)) z -= 1.0f;
		if (wgf_keyboard_is_down(WGF_KEY_S)) z += 1.0f;
		if (wgf_keyboard_is_down(WGF_KEY_A)) x -= 1.0f;
		if (wgf_keyboard_is_down(WGF_KEY_D)) x += 1.0f;
		sSteered = sSteered || x != 0.0f || z != 0.0f;
		if (!sSteered) // on its own: toward the loop's next place
		{
			x = sLoop[sWaypoint].x - at.x;
			z = sLoop[sWaypoint].z - at.z;
			if (x * x + z * z < 0.25f) sWaypoint = (sWaypoint + 1) % sLoop.Count;
		}
		let length = Math.Sqrt(x * x + z * z);
		if (length > 0.0f)
		{
			x *= SPEED / length;
			z *= SPEED / length;
		}
		wgf_arcade3d_set_velocity(sHero, x, wgf_arcade3d_get_velocity(sHero).y, z);
		if (wgf_keyboard_is_pressed(WGF_KEY_SPACE) && wgf_arcade3d_is_grounded(sHero))
			wgf_arcade3d_set_velocity(sHero, x, 7.0f, z);
	}

	static void Frame(void* user)
	{
		let at = wgf_actor_get_position(sHero);
		let ground = wgf_arcade3d_get_ground_normal(sHero);
		if (wgf_app_can_quit() && wgf_keyboard_is_pressed(WGF_KEY_ESCAPE))
			wgf_app_quit();
		wgf_actor_set_position(sCamera, at.x, at.y + 11.0f, at.z + 9.0f);
		wgf_actor_look_at(sCamera, at.x, at.y, at.z, 0, 1, 0);
		wgf_layer3d_draw(sLayer);
		let line = scope String();
		line.AppendF("libwgf arcade3d capsule: {}, the ground {:F0} degrees from level, {:F2} up",
			wgf_arcade3d_is_grounded(sHero) ? "grounded" : "in the air",
			ground.y > 0.0f ? (double)(Math.Acos(Math.Min(ground.y, 1.0f)) * 57.29578f) : 0.0,
			(double)(at.y - 0.9f));
		wgf_draw_text(0, line, 12, 36, 20, WGF_COLOR_RAYWHITE);
		wgf_draw_text(0, wgf_app_can_quit() ? "WASD: walk   SPACE: jump   ESC: quit" : "WASD: walk   SPACE: jump", 12, 64,
			16, WGF_COLOR_LIGHTGRAY);
	}

	public static int Main(String[] args)
	{
		wgf_window_set_title("libwgf arcade3d level");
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
