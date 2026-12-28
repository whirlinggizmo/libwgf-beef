// A 3D layer's fog (wgf_layer3d_set_linear_fog and the calls after it). A colonnade runs away from the
// camera over a floor with a pit in it; fires burn along it, whose light fades with the rest. The clear
// color is the distance's fog's, so the far end is lost in it.
//
//   1          linear fog, or none: clear up to 12 units, whole from 60 on
//   2          exponential fog, or none: a haze
//   3          floor fog, or none: a mist in the pit and over the floor
//   UP, DOWN   how thick the floor's and the exponential are
//   SPACE      the camera above, looking down, or on the floor
//   ESC        quit, where quitting means anything
//
// libwgf's examples/c/gfx-fog, in Beef.

using System;
using Wgf;
using static Wgf.Api;

namespace GfxFog;

class Program
{
	const int PAIRS = 14;
	const int FIRES = 5;
	const wgf_color_t FAR_COLOR = 0x8E9BB0FF;
	const wgf_color_t MIST_COLOR = 0x6F9C86FF;

	static wgf_actor_t sLayer, sCamera;
	static bool sLinear = true, sExponential, sFloor = true, sAbove;
	static float sThickness = 1.0f, sHeight = 2.2f, sTime;

	static void Place(wgf_mesh_t mesh, wgf_material_t material, float x, float y, float z)
	{
		let model = wgf_model_create(mesh);
		wgf_model_set_material(model, 0, material);
		wgf_actor_set_position(model, x, y, z);
		wgf_actor_set_parent(model, sLayer);
	}

	static wgf_material_t Stone(int32 r, int32 g, int32 b)
	{
		let material = wgf_material_create(WGF_MATERIAL_SHADING_PBR);
		wgf_material_set_color(material, "base_color", wgf_color_make(r, g, b, 255));
		wgf_material_set_float(material, "roughness", 0.8f);
		wgf_material_set_float(material, "metallic", 0.0f);
		return material;
	}

	/// Flames, and the light they give, which goes where they do.
	static void Fire(float x, float y, float z)
	{
		let flame = wgf_emitter3d_create();
		let light = wgf_light_create(WGF_LIGHT_TYPE_POINT);
		wgf_emitter3d_set_rate(flame, 40);
		wgf_emitter3d_set_life(flame, 0.4f, 0.9f);
		wgf_emitter3d_set_velocity(flame, 0, 1.3f, 0, 0.25f, 0.4f);
		wgf_emitter3d_set_size(flame, 0.45f, 0.05f, 0.3f);
		wgf_emitter3d_set_color(flame, wgf_color_make(255, 140, 50, 255), wgf_color_make(160, 30, 0, 0));
		wgf_actor_set_position(flame, x, y, z);
		wgf_actor_set_parent(flame, sLayer);
		wgf_light_set_color(light, wgf_color_make(255, 150, 70, 255));
		wgf_light_set_intensity(light, 14);
		wgf_light_set_range(light, 9);
		wgf_actor_set_position(light, 0, 0.4f, 0);
		wgf_actor_set_parent(light, flame);
	}

	static void Init(void* user)
	{
		let column = wgf_mesh_create_cylinder(0.45f, 4.6f, 24);
		let capital = wgf_mesh_create_cube(1.3f, 0.3f, 1.3f);
		let step = wgf_mesh_create_cube(5.0f, 0.4f, 3.0f);
		let side = wgf_mesh_create_cube(20.0f, 2.2f, 90.0f);
		let bed = wgf_mesh_create_plane(8, 90, 0);
		let pale = Stone(190, 180, 165);
		let dark = Stone(110, 104, 98);
		let sun = wgf_light_create(WGF_LIGHT_TYPE_DIRECTIONAL);
		let sign = wgf_text_create(0);
		sLayer = wgf_layer3d_create();
		sCamera = wgf_camera3d_create();
		wgf_layer3d_set_camera(sLayer, sCamera);
		wgf_layer3d_set_ambient(sLayer, wgf_color_make(170, 185, 210, 255), 0.35f);
		wgf_light_set_intensity(sun, 1.2f);
		wgf_actor_look_at(sun, 0.5f, -1.0f, -0.4f, 0, 1, 0);
		wgf_actor_set_parent(sun, sLayer);
		// a walk on each side, and between them a channel two units deep, crossed by steps
		Place(side, dark, -13, -1.1f, -35);
		Place(side, dark, 13, -1.1f, -35);
		Place(bed, dark, 0, -2.0f, -35);
		for (int i < 6)
			Place(step, pale, 0, -0.9f, -4.0f - 11.0f * (float)i);
		for (int i < PAIRS)
		{
			let z = 2.0f - 5.0f * (float)i;
			for (int k = -1; k <= 1; k += 2)
			{
				Place(column, pale, 4.4f * (float)k, 2.3f, z);
				Place(capital, pale, 4.4f * (float)k, 4.7f, z);
			}
		}
		for (int i < FIRES)
			Fire((i % 2 != 0) ? 3.2f : -3.2f, 0.2f, -2.0f - 9.0f * (float)i);
		wgf_text_set_string(sign, "the far end");
		wgf_text_set_font_size(sign, 1.1f);
		wgf_text_set_color(sign, WGF_COLOR_WHITE);
		wgf_text_set_align(sign, WGF_TEXT_HALIGN_CENTER, WGF_TEXT_VALIGN_MIDDLE);
		wgf_actor_set_position(sign, 0, 3.2f, -22);
		wgf_actor_set_parent(sign, sLayer);

		wgf_layer3d_set_linear_fog(sLayer, FAR_COLOR, 12, 60);
		wgf_layer3d_set_linear_fog_enabled(sLayer, sLinear);
		wgf_layer3d_set_floor_fog_enabled(sLayer, sFloor);
		wgf_layer3d_prepare_shaders(sLayer, WGF_LAYER3D_CHANGE_FOG); // it is turned on and off below
		wgf_resource_release(column);
		wgf_resource_release(capital);
		wgf_resource_release(step);
		wgf_resource_release(side);
		wgf_resource_release(bed);
		wgf_resource_release(pale);
		wgf_resource_release(dark);
	}

	static void Frame(void* user)
	{
		let dt = wgf_loop_get_frame_delta_time();
		if (wgf_keyboard_is_pressed(WGF_KEY_ESCAPE) && wgf_app_can_quit())
			wgf_app_quit();
		if (wgf_keyboard_is_pressed(WGF_KEY_1)) sLinear = !sLinear;
		if (wgf_keyboard_is_pressed(WGF_KEY_2)) sExponential = !sExponential;
		if (wgf_keyboard_is_pressed(WGF_KEY_3)) sFloor = !sFloor;
		if (wgf_keyboard_is_pressed(WGF_KEY_SPACE)) sAbove = !sAbove;
		if (wgf_keyboard_is_down(WGF_KEY_UP)) sThickness = Math.Min(sThickness + dt, 4.0f);
		if (wgf_keyboard_is_down(WGF_KEY_DOWN)) sThickness = Math.Max(sThickness - dt, 0.0f);
		sTime += dt;
		sHeight += ((sAbove ? 13.0f : 2.2f) - sHeight) * Math.Min(3.0f * dt, 1.0f);
		wgf_actor_set_position(sCamera, 1.6f * Math.Sin(0.25f * sTime), sHeight, 9);
		wgf_actor_look_at(sCamera, 0, sAbove ? 0.0f : 1.4f, sAbove ? -3.0f : -12.0f, 0, 1, 0);

		wgf_layer3d_set_exponential_fog(sLayer, FAR_COLOR, 0.03f * sThickness);
		wgf_layer3d_set_floor_fog(sLayer, MIST_COLOR, 0.35f * sThickness, -1.2f, 0.7f);
		wgf_layer3d_set_linear_fog_enabled(sLayer, sLinear);
		wgf_layer3d_set_exponential_fog_enabled(sLayer, sExponential);
		wgf_layer3d_set_floor_fog_enabled(sLayer, sFloor);
		wgf_layer3d_draw(sLayer);

		let linear = sLinear ? "on" : "off";
		let exponential = sExponential ? "on" : "off";
		let floor = sFloor ? "on" : "off";
		let space = sAbove ? "down to the floor" : "up above";
		wgf_draw_text(0, "libwgf fog: linear, exponential, and on the floor", 14, 40, 20, WGF_COLOR_RAYWHITE);
		wgf_draw_text(0, scope $"1: linear {linear}   2: exponential {exponential}   3: floor {floor}   UP, DOWN: thickness {sThickness:F1}   SPACE: {space}",
			14, 70, 14, WGF_COLOR_RAYWHITE);
	}

	public static int Main(String[] args)
	{
		wgf_window_set_size(1280, 720);
		wgf_window_set_title("libwgf: fog");
		wgf_window_set_flags(WGF_WINDOW_FLAG_MSAA);
		wgf_render_set_clear_color(FAR_COLOR);
		wgf_debug_set_fps_visible(true);
		wgf_app_enable_emitters();
#if !WGF_NO_AUTOPILOT
		wgf_app_enable_autopilot(); // LIBWGF_AUTOPILOT can fly it (autopilot/smoke.autopilot)
#endif
		return wgf_app_run(=> Init, null, => Frame, null, null) ? 0 : 1;
	}
}
