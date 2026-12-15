// Two 3D layers in one frame: a world, and a held weapon over it, each its own layer with its
// own camera and light. The weapon's layer clears the depth before it draws
// (wgf_layer3d_set_depth_cleared), so it draws over the world even as the camera walks up to a
// wall closer than the weapon reaches; with the clear off (Space), the barrel sinks into the
// wall. A crosshair is drawn last, in 2D. Escape quits where quitting means anything.
//
// libwgf's examples/c/gfx-layers, in Beef.

using System;
using Wgf;
using static Wgf.Api;

namespace GfxLayers;

class Program
{
	static wgf_actor_t sWorld, sWeapon, sWorldCamera;
	static bool sCleared = true;

	/// A lit model of `mesh` on `layer`, at (x, y, z), in `color`.
	static wgf_actor_t Place(wgf_actor_t layer, wgf_mesh_t mesh, float x, float y, float z, wgf_color_t color)
	{
		let model = wgf_model_create(mesh);
		let material = wgf_material_create(WGF_MATERIAL_SHADING_PBR);
		wgf_material_set_color(material, "base_color", color);
		wgf_material_set_float(material, "roughness", 0.7f);
		wgf_model_set_material(model, -1, material);
		wgf_resource_release(material);
		wgf_resource_release(mesh);
		wgf_actor_set_position(model, x, y, z);
		wgf_actor_set_parent(model, layer);
		return model;
	}

	/// A layer with a camera, a sun, and some ambient light.
	static wgf_actor_t LitLayer(out wgf_actor_t camera)
	{
		let layer = wgf_layer3d_create();
		let sun = wgf_light_create(WGF_LIGHT_TYPE_DIRECTIONAL);
		camera = wgf_camera3d_create();
		wgf_actor_set_parent(camera, layer);
		wgf_layer3d_set_camera(layer, camera);
		wgf_actor_look_at(sun, -0.4f, -1.0f, -0.6f, 0, 1, 0);
		wgf_light_set_intensity(sun, 2.5f);
		wgf_actor_set_parent(sun, layer);
		wgf_layer3d_set_ambient(layer, WGF_COLOR_WHITE, 0.35f);
		return layer;
	}

	static void Init(void* user)
	{
		wgf_render_set_clear_color(wgf_color_make(120, 160, 210, 255));

		sWorld = LitLayer(out sWorldCamera);
		Place(sWorld, wgf_mesh_create_plane(40, 40, 0), 0, 0, 0, wgf_color_make(90, 110, 80, 255));
		Place(sWorld, wgf_mesh_create_cube(8, 4, 0.5f), 0, 2, -6, wgf_color_make(170, 150, 130, 255)); // the wall ahead
		Place(sWorld, wgf_mesh_create_cube(1, 3, 1), -3, 1.5f, -3, wgf_color_make(150, 90, 70, 255));
		Place(sWorld, wgf_mesh_create_sphere(0.8f, 16, 32), 3, 0.8f, -2, wgf_color_make(70, 90, 160, 255));

		// the weapon, in front of its own still camera: down and to the right
		sWeapon = LitLayer(var weaponCamera);
		Place(sWeapon, wgf_mesh_create_cube(0.12f, 0.15f, 0.5f), 0.3f, -0.26f, -1.0f, wgf_color_make(120, 122, 132, 255));
		let barrel = Place(sWeapon, wgf_mesh_create_cylinder(0.035f, 0.6f, 24), 0.3f, -0.21f, -1.45f,
			wgf_color_make(200, 180, 90, 255));
		wgf_actor_set_rotation(barrel, 3.14159265f / 2.0f, 0, 0); // lying along the view
		wgf_layer3d_set_depth_cleared(sWeapon, sCleared);
	}

	static void Frame(void* user)
	{
		let t = (float)wgf_time_get_seconds();
		let w = (float)wgf_render_get_width() / wgf_render_get_dpi_scale();
		let h = (float)wgf_render_get_height() / wgf_render_get_dpi_scale();

		if (wgf_app_can_quit() && wgf_keyboard_is_pressed(WGF_KEY_ESCAPE))
			wgf_app_quit();
		if (wgf_keyboard_is_pressed(WGF_KEY_SPACE))
		{
			sCleared = !sCleared;
			wgf_layer3d_set_depth_cleared(sWeapon, sCleared);
		}

		// walk up to the wall, closer than the weapon reaches, and back
		wgf_actor_set_position(sWorldCamera, 0.0f, 1.6f, -5.6f + 4.5f * (0.5f + 0.5f * Math.Cos(t * 0.6f + 1.2f)));
		wgf_actor_look_at(sWorldCamera, 0.0f, 1.6f, -10.0f, 0, 1, 0);

		wgf_layer3d_draw(sWorld);
		wgf_layer3d_draw(sWeapon); // over the world when its depth is cleared

		wgf_draw_line(w * 0.5f - 8.0f, h * 0.5f, w * 0.5f + 8.0f, h * 0.5f, 1.0f, WGF_COLOR_WHITE);
		wgf_draw_line(w * 0.5f, h * 0.5f - 8.0f, w * 0.5f, h * 0.5f + 8.0f, 1.0f, WGF_COLOR_WHITE);
		wgf_draw_text(0, "libwgf layers: a weapon layer over the world", 12, 36, 20, WGF_COLOR_RAYWHITE);
		wgf_draw_text(0,
			sCleared ? "its depth cleared first: always on top  [Space]"
				: "no depth clear: it sinks into the wall  [Space]",
			12, 64, 16, WGF_COLOR_RAYWHITE);
	}

	public static int Main(String[] args)
	{
		wgf_window_set_title("libwgf layers");
		wgf_window_set_size(900, 600);
		wgf_window_set_flags(WGF_WINDOW_FLAG_MSAA);
		wgf_debug_set_fps_visible(true);
#if !WGF_NO_AUTOPILOT
		wgf_app_enable_autopilot(); // LIBWGF_AUTOPILOT can fly it (autopilot/smoke.autopilot)
#endif
		return wgf_app_run(=> Init, null, => Frame, null, null) ? 0 : 1;
	}
}
