// Wounds on a character that moves: decals (wgf_decal3d.bf) under its joints, so each stays where it
// was made as the clip plays. A click makes one where the pointer is, under the nearest joint. Each part
// of a model shows 8 decals at most, the last ones, so an older wound gives way. A wound is laid on
// whatever is in its box, which is why the robots are on decal layers of their own: one's wounds don't
// show on the other.
//
//   CLICK   a wound where the pointer is
//   N       the next clip
//   SPACE   pause
//   C       no wounds
//   ESC     quit, where quitting means anything
//
// libwgf's examples/c/gfx-wounds, in Beef.

using System;
using Wgf;
using static Wgf.Api;

namespace GfxWounds;

class Program
{
	const int ROBOTS = 2;
	const int MOST_WOUNDS = 24;

	static String[4] sClips = .("Robot_Walking", "Robot_Dance", "Robot_Punch", "Robot_Idle");
	static String[11] sJoints = .("Head", "Torso", "Hips", "UpperArm.L", "UpperArm.R", "LowerArm.L",
		"LowerArm.R", "UpperLeg.L", "UpperLeg.R", "LowerLeg.L", "LowerLeg.R");

	static wgf_actor_t sLayer;
	static wgf_actor_t[ROBOTS] sRobots;
	static wgf_actor_t[MOST_WOUNDS] sWounds;
	static wgf_texture_t sGash;
	static int sNext, sClip;
	static bool sBegun, sPaused;

	/// A gash: long, thin, ragged at its edges, and darker down its middle.
	static wgf_texture_t MakeGash()
	{
		let image = wgf_image_create_color(128, 128, wgf_color_make(120, 6, 10, 0));
		for (int32 y < 128)
		{
			for (int32 x < 128)
			{
				let u = (float)x / 63.5f - 1.0f, v = (float)y / 63.5f - 1.0f;
				let half = 0.34f * (1.0f - u * u) + 0.05f * Math.Sin(9.0f * u) + 0.04f * Math.Sin(23.0f * u + 1.0f);
				let cover = Math.Clamp((half - Math.Abs(v)) * 9.0f, 0.0f, 1.0f);
				let deep = Math.Clamp((half * 0.45f - Math.Abs(v)) * 14.0f, 0.0f, 1.0f);
				wgf_image_set_pixel(image, x, y,
					wgf_color_make(170 - (int32)(130.0f * deep), 10, 14, (int32)(cover * 255.0f)));
			}
		}
		let texture = wgf_texture_create_from_image(image);
		wgf_resource_release(image);
		return texture;
	}

	/// Where `joint`'s own x, y, and z are in the layer, each as long as one of its units: a probe under
	/// it, moved.
	static wgf_vec3_t[3] AxesOf(wgf_actor_t joint)
	{
		let from = wgf_actor_get_world_position(joint);
		let probe = wgf_actor_create();
		wgf_vec3_t[3] axes = default;
		wgf_actor_set_parent(probe, joint);
		for (int i < 3)
		{
			wgf_actor_set_position(probe, (i == 0) ? 1.0f : 0.0f, (i == 1) ? 1.0f : 0.0f, (i == 2) ? 1.0f : 0.0f);
			axes[i] = wgf_vec3_sub(wgf_actor_get_world_position(probe), from);
		}
		wgf_actor_destroy(probe, WGF_ACTOR_DESTROY_CHILDREN);
		return axes;
	}

	/// A wound at a point of a robot's surface, `size` across, under the joint nearest to it.
	static void Wound(int robot, wgf_vec3_t point, wgf_vec3_t normal, float size)
	{
		ref wgf_actor_t decal = ref sWounds[sNext++ % MOST_WOUNDS];
		wgf_actor_t joint = 0;
		var nearest = 1e9f;
		for (let name in sJoints)
		{
			let found = wgf_model_find_node(sRobots[robot], name);
			let far = (found != 0) ? wgf_vec3_distance(wgf_actor_get_world_position(found), point) : 1e9f;
			if (far < nearest)
			{
				nearest = far;
				joint = found;
			}
		}
		if (joint == 0) return; // still loading
		let axes = AxesOf(joint);
		let unit = wgf_vec3_length(axes[0]);
		// the point and the normal, along the joint's own axes
		let offset = wgf_vec3_scale(wgf_vec3_sub(point, wgf_actor_get_world_position(joint)), 1.0f / (unit * unit));
		let turned = wgf_vec3_make(wgf_vec3_dot(normal, axes[0]), wgf_vec3_dot(normal, axes[1]),
			wgf_vec3_dot(normal, axes[2]));
		if (decal == 0)
		{
			decal = wgf_decal3d_create(sGash);
			wgf_decal3d_set_roughness(decal, 0.15f);
		}
		wgf_actor_set_parent(decal, joint);
		wgf_actor_set_visible(decal, true);
		wgf_decal3d_set_decal_mask(decal, 1 << (int32)(robot + 1));
		wgf_decal3d_set_size(decal, size / unit, size / unit, 0.6f * size / unit);
		wgf_actor_set_position(decal, wgf_vec3_dot(offset, axes[0]), wgf_vec3_dot(offset, axes[1]),
			wgf_vec3_dot(offset, axes[2]));
		// its y axis out of the surface
		wgf_actor_set_rotation(decal, Math.Atan2(Math.Sqrt(turned.x * turned.x + turned.z * turned.z), turned.y),
			Math.Atan2(turned.x, turned.z), 0);
	}

	/// Three to begin with on the first robot: rays into it from the front.
	static void Begin()
	{
		(float x, float y)[3] first = .((-0.15f, 2.6f), (0.35f, 2.1f), (0.1f, 3.7f));
		let robot = wgf_actor_get_world_position(sRobots[0]);
		for (let at in first)
		{
			float[8] hit = ?; // the surface's normal, a 0, the point, and how far
			if (wgf_layer3d_pick_ray(sLayer, robot.x + at.x, at.y, robot.z + 6.0f, 0, 0, -1, &hit, 8) != 0)
				Wound(0, wgf_vec3_make(hit[4], hit[5], hit[6]), wgf_vec3_make(hit[0], hit[1], hit[2]), 0.9f);
		}
	}

	static void Play()
	{
		for (int r < ROBOTS)
			wgf_model_play_animation(sRobots[r], wgf_model_find_animation(sRobots[r], sClips[(sClip + r) % 4]), 0.25f,
				true);
	}

	static void Init(void* user)
	{
		wgf_asset_set_host("assets"); // the files beside the application
		let ground = wgf_mesh_create_plane(30, 30, 0);
		let floor = wgf_model_create(ground);
		let sun = wgf_light_create(WGF_LIGHT_TYPE_DIRECTIONAL);
		let robot = wgf_mesh_create("models/robot.glb");
		wgf_render_set_clear_color(wgf_color_make(24, 26, 34, 255));
		sLayer = wgf_layer3d_create();
		let camera = wgf_camera3d_create();
		wgf_actor_set_position(camera, 0, 4.0f, 10.0f);
		wgf_actor_look_at(camera, 0, 2.3f, 0, 0, 1, 0);
		wgf_layer3d_set_camera(sLayer, camera);
		wgf_layer3d_set_ambient(sLayer, WGF_COLOR_WHITE, 0.35f);
		wgf_model_set_tint(floor, wgf_color_make(90, 94, 104, 255));
		wgf_actor_set_parent(floor, sLayer);
		wgf_light_set_intensity(sun, 3.0f);
		wgf_actor_look_at(sun, 0.4f, -1.0f, -0.8f, 0, 1, 0);
		wgf_light_set_shadow_casting(sun, true);
		wgf_actor_set_parent(sun, sLayer);
		for (int32 r < ROBOTS)
		{
			sRobots[r] = wgf_model_create(robot);
			wgf_model_set_decal_layer(sRobots[r], 1 << (r + 1)); // a wound's mask is its own robot's
			wgf_actor_set_position(sRobots[r], (r == 0) ? -1.9f : 1.9f, 0, 0);
			wgf_actor_set_parent(sRobots[r], sLayer);
		}
		wgf_resource_release(robot);
		wgf_resource_release(ground);
		sGash = MakeGash();
	}

	static void Frame(void* user)
	{
		if (wgf_keyboard_is_pressed(WGF_KEY_ESCAPE) && wgf_app_can_quit())
			wgf_app_quit();
		if (!sBegun && wgf_model_get_animation_count(sRobots[0]) > 0)
		{
			sBegun = true;
			Play();
			Begin();
		}
		if (wgf_keyboard_is_pressed(WGF_KEY_N))
		{
			sClip++;
			Play();
		}
		if (wgf_keyboard_is_pressed(WGF_KEY_SPACE))
		{
			sPaused = !sPaused;
			for (let robot in sRobots)
			{
				if (sPaused) wgf_model_pause_animation(robot);
				else wgf_model_resume_animation(robot);
			}
		}
		if (wgf_keyboard_is_pressed(WGF_KEY_C))
			for (let decal in sWounds)
				if (decal != 0) wgf_actor_set_visible(decal, false);
		if (sBegun && wgf_mouse_is_pressed(WGF_MOUSE_BUTTON_LEFT))
		{
			let at = wgf_mouse_get_position();
			float[8] hit = ?;
			if (wgf_layer3d_pick(sLayer, at.x, at.y, &hit, 8) != 0 && hit[5] > 0.05f) // not the floor
				Wound((hit[4] < 0) ? 0 : 1, wgf_vec3_make(hit[4], hit[5], hit[6]),
					wgf_vec3_make(hit[0], hit[1], hit[2]), 0.9f);
		}
		wgf_layer3d_draw(sLayer);
		wgf_draw_text(0, "libwgf decals on characters: a wound stays where it was made", 14, 40, 20, WGF_COLOR_RAYWHITE);
		wgf_draw_text(0, "CLICK: a wound   N: the next clip   SPACE: pause   C: clean", 14, 70, 14, WGF_COLOR_LIGHTGRAY);
	}

	public static int Main(String[] args)
	{
		wgf_window_set_size(1280, 720);
		wgf_window_set_title("libwgf: wounds");
		wgf_window_set_flags(WGF_WINDOW_FLAG_MSAA);
		wgf_debug_set_fps_visible(true);
		wgf_app_enable_gltf();
		wgf_app_enable_decals();
		wgf_app_enable_shadows();
#if !WGF_NO_AUTOPILOT
		wgf_app_enable_autopilot(); // LIBWGF_AUTOPILOT can fly it (autopilot/smoke.autopilot)
#endif
		return wgf_app_run(=> Init, null, => Frame, null, null) ? 0 : 1;
	}
}
