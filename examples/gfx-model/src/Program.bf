// A glTF file on a lit layer, under a circling camera: a model of it is created at once, and the
// file's nodes appear under it once it has loaded (libwgf's toy car: a body, a see-through cabin,
// four wheels, emissive headlights, and a spot light at each). Its parts are found by name, as any
// actor is: the wheels turn, and H switches the headlights' lights. O stops the camera, and C
// flies it instead (wgf_fly.h): free (the mouse looks, WASD or the arrows move, Space and Left
// Control rise and fall), then first person (on the ground, at eye height), then circling again.
// Escape lands a flying camera, and otherwise quits where quitting means anything.
//
// libwgf's examples/c/gfx-model, in Beef.

using System;
using Wgf;
using static Wgf.Api;

namespace GfxModel;

class Program
{
	const String MODEL_PATH = "models/toy_car.glb";

	static String[4] sWheelNames = .("toy_car/body/wheel_fl", "toy_car/body/wheel_fr", "toy_car/body/wheel_rl",
		"toy_car/body/wheel_rr");

	static wgf_actor_t sLayer, sCamera, sCar;
	static bool sOrbit = true, sLights = true;
	static float sAngle, sRoll;
	static wgf_fly_mode_t sFly = WGF_FLY_MODE_NONE; // NONE: circling

	// The camera circling, flown free, or walked in first person, in that order.
	static void NextCamera()
	{
		sFly = sFly == WGF_FLY_MODE_NONE ? WGF_FLY_MODE_FREE
			: sFly == WGF_FLY_MODE_FREE ? WGF_FLY_MODE_FIRST_PERSON
			: WGF_FLY_MODE_NONE;
		if (sFly == WGF_FLY_MODE_FIRST_PERSON) // down to eye height, looking level
		{
			let at = wgf_actor_get_position(sCamera);
			wgf_actor_set_position(sCamera, at.x, 1.2f, at.z);
			wgf_fly_set_look(sCamera, wgf_fly_get_look(sCamera).x, 0.0f);
		}
		wgf_fly_set_mode(sCamera, sFly);
	}

	static void Init(void* user)
	{
		wgf_asset_set_host("assets"); // the files beside the application
		wgf_render_set_clear_color(wgf_color_make(20, 22, 28, 255));

		sCamera = wgf_camera3d_create();
		sLayer = wgf_layer3d_create();
		wgf_layer3d_set_camera(sLayer, sCamera);
		wgf_layer3d_set_ambient(sLayer, WGF_COLOR_WHITE, 0.2f);
		let sun = wgf_light_create(WGF_LIGHT_TYPE_DIRECTIONAL);
		wgf_actor_look_at(sun, -0.5f, -1.0f, -0.4f, 0, 1, 0); // from the origin, shining that way
		wgf_light_set_intensity(sun, 2.0f);
		wgf_actor_set_parent(sun, sLayer);

		var mesh = wgf_mesh_create_plane(14.0f, 14.0f, 0);
		let floor = wgf_model_create(mesh);
		wgf_resource_release(mesh); // the model retains its own reference
		let ground = wgf_material_create(WGF_MATERIAL_SHADING_PBR);
		wgf_material_set_vec4(ground, "base_color", 0.12f, 0.12f, 0.13f, 1.0f);
		wgf_material_set_float(ground, "roughness", 0.9f);
		wgf_model_set_material(floor, -1, ground);
		wgf_resource_release(ground);
		wgf_actor_set_parent(floor, sLayer);

		mesh = wgf_mesh_create(MODEL_PATH); // loading: its model doesn't draw anything until it is READY
		sCar = wgf_model_create(mesh);
		wgf_resource_release(mesh);
		wgf_actor_set_parent(sCar, sLayer);
	}

	static void Frame(void* user)
	{
		let dt = wgf_loop_get_frame_delta_time();
		// loaded: its mesh READY, and with that its nodes created and its animations there
		let loaded = wgf_resource_get_status(wgf_model_get_mesh(sCar)) == WGF_RESOURCE_STATUS_READY;
		if (wgf_keyboard_is_pressed(WGF_KEY_ESCAPE) && sFly != WGF_FLY_MODE_NONE)
		{
			sFly = WGF_FLY_MODE_NONE; // landed: circling again
			wgf_fly_set_mode(sCamera, sFly);
		}
		else if (wgf_app_can_quit() && wgf_keyboard_is_pressed(WGF_KEY_ESCAPE))
		{
			wgf_app_quit();
		}
		if (wgf_keyboard_is_pressed(WGF_KEY_C))
			NextCamera();
		if (wgf_keyboard_is_pressed(WGF_KEY_O))
			sOrbit = !sOrbit;
		if (loaded && wgf_keyboard_is_pressed(WGF_KEY_H))
		{
			sLights = !sLights;
			wgf_actor_set_enabled(wgf_actor_find(sCar, "toy_car/body/headlight_l/headlight_l_beam"), sLights);
			wgf_actor_set_enabled(wgf_actor_find(sCar, "toy_car/body/headlight_r/headlight_r_beam"), sLights);
		}
		if (sFly == WGF_FLY_MODE_NONE) // flying, wgf_fly moves it before the frame
		{
			if (sOrbit)
				sAngle += dt * 0.25f;
			wgf_actor_set_position(sCamera, 7.0f * Math.Sin(sAngle), 3.0f, 7.0f * Math.Cos(sAngle));
			wgf_actor_look_at(sCamera, 0, 0.5f, 0, 0, 1, 0);
		}
		sRoll += dt * 3.0f; // the wheels, found by name
		for (int i = 0; loaded && i < 4; i++)
			wgf_actor_set_rotation(wgf_actor_find(sCar, sWheelNames[i]), sRoll, 0, 0);

		wgf_layer3d_draw(sLayer);
		wgf_draw_text(0, loaded ? "libwgf glTF model: models/toy_car.glb" : "libwgf glTF model: loading models/toy_car.glb",
			12, 36, 20, WGF_COLOR_RAYWHITE);
		wgf_draw_text(0, wgf_app_can_quit() ? "O: the camera   C: fly it   H: the headlights   ESC: quit"
			: "O: the camera   C: fly it   H: the headlights", 12, 64, 16, WGF_COLOR_LIGHTGRAY);
		if (sFly != WGF_FLY_MODE_NONE)
		{
			wgf_draw_text(0, sFly == WGF_FLY_MODE_FREE ? "free: mouse looks, WASD moves, Space / Ctrl up and down, ESC lands"
				: "first person: mouse looks, WASD walks, ESC lands", 12, 86, 16, WGF_COLOR_GRAY);
		}
	}

	public static int Main(String[] args)
	{
		wgf_window_set_title("libwgf model");
		wgf_window_set_size(1000, 600);
		wgf_window_set_flags(WGF_WINDOW_FLAG_MSAA);
		wgf_window_set_resizable(true);
		wgf_debug_show_fps(0, 12, 10, 16.0f, wgf_color_make(0, 255, 0, 255));
		wgf_app_enable_gltf();
#if !WGF_NO_AUTOPILOT
		wgf_app_enable_autopilot(); // LIBWGF_AUTOPILOT can fly it (autopilot/smoke.autopilot)
#endif
		return wgf_app_run(=> Init, null, => Frame, null, null) ? 0 : 1;
	}
}
