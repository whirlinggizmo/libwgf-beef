// The placeholder: what a texture that failed to load is drawn as. A texture that loads, and
// two that can't (their files aren't there), drawn side by side: the missing ones as the
// built-in magenta and black checker, or, with Space, as a placeholder of the game's own
// (wgf_render_set_placeholder), a texture made in code here: a soft gray with a yellow X.
//
//   Space   the built-in checker, or the game's own placeholder
//   Esc     quit, where quitting means anything
//
// libwgf's examples/c/gfx-placeholder, in Beef.

using System;
using Wgf;
using static Wgf.Api;

namespace GfxPlaceholder;

class Program
{
	const int SIDE = 16;

	static wgf_texture_t sFlame, sMissing, sAlsoMissing, sOwn;
	static bool sOwnSet = true;
	static uint8[SIDE * SIDE * 4] sPixels;

	/// The game's placeholder: SIDE by SIDE texels, gray with a yellow cross corner to corner.
	static wgf_texture_t MakeOwn()
	{
		let texture = wgf_texture_create_blank(SIDE, SIDE);
		for (int y < SIDE)
		{
			for (int x < SIDE)
			{
				uint8* p = &sPixels[(y * SIDE + x) * 4];
				let cross = x == y || x == SIDE - 1 - y;
				p[0] = cross ? 250 : 90;
				p[1] = cross ? 210 : 90;
				p[2] = cross ? 60 : 100;
				p[3] = 255;
			}
		}
		wgf_texture_write(texture, &sPixels, (int32)sizeof(decltype(sPixels)));
		wgf_texture_set_sampling(texture, WGF_TEXTURE_WRAP_CLAMP, WGF_TEXTURE_WRAP_CLAMP, WGF_TEXTURE_FILTER_NEAREST);
		return texture;
	}

	static void Init(void* user)
	{
		wgf_render_set_clear_color(wgf_color_make(24, 26, 34, 255));
		wgf_asset_set_host("assets"); // the files beside the application
		sFlame = wgf_texture_create("textures/flame.png");
		sMissing = wgf_texture_create("textures/not-there.png");
		sAlsoMissing = wgf_texture_create("sprites/not-there-either.png");
		sOwn = MakeOwn();
		wgf_render_set_placeholder(sOwnSet ? sOwn : 0);
	}

	static void Caption(wgf_texture_t texture, char8* name, float x, float y)
	{
		let status = wgf_resource_get_status(texture);
		wgf_draw_text(0, name, x, y, 16, WGF_COLOR_RAYWHITE);
		wgf_draw_text(0,
			status == WGF_RESOURCE_STATUS_READY ? "READY"
				: status == WGF_RESOURCE_STATUS_FAILED ? "FAILED: drawn as the placeholder"
				: "loading...",
			x, y + 20, 14, WGF_COLOR_LIGHTGRAY);
	}

	static void Frame(void* user)
	{
		if (wgf_app_can_quit() && wgf_keyboard_is_pressed(WGF_KEY_ESCAPE))
			wgf_app_quit();
		if (wgf_keyboard_is_pressed(WGF_KEY_SPACE))
		{
			sOwnSet = !sOwnSet;
			wgf_render_set_placeholder(sOwnSet ? sOwn : 0);
		}

		wgf_draw_text(0, "libwgf placeholder", 24, 24, 24, WGF_COLOR_RAYWHITE);
		wgf_draw_text(0,
			sOwnSet ? "the game's own placeholder  [Space: the built-in checker]"
				: "the built-in checker  [Space: the game's own placeholder]",
			24, 58, 16, WGF_COLOR_LIGHTGRAY);

		wgf_draw_texture(sFlame, 24, 110, 200, 200, WGF_COLOR_WHITE);
		Caption(sFlame, "textures/flame.png", 24, 320);
		wgf_draw_texture(sMissing, 264, 110, 200, 200, WGF_COLOR_WHITE);
		Caption(sMissing, "textures/not-there.png", 264, 320);
		wgf_draw_texture(sAlsoMissing, 504, 110, 120, 200, WGF_COLOR_WHITE); // stretched to what it fills
		Caption(sAlsoMissing, "sprites/not-there-either.png", 504, 320);
	}

	public static int Main(String[] args)
	{
		wgf_window_set_title("libwgf placeholder");
		wgf_window_set_size(760, 400);
#if !WGF_NO_AUTOPILOT
		wgf_app_enable_autopilot(); // LIBWGF_AUTOPILOT can fly it (autopilot/smoke.autopilot)
#endif
		return wgf_app_run(=> Init, null, => Frame, null, null) ? 0 : 1;
	}
}
