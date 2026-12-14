// Clips (wgf_clip2d.h) on a 2D layer: a panel whose clip shows part of a list of twenty rows,
// scrolling up by itself and coming round again (a list moved under the clip is all scrolling
// is); its frame a border (wgf_draw_border); and a card turning, its clip's rectangle outlined in
// white, what is under it drawn in the upright box around that (a clip is a scissor), and a
// smaller clip inside it clipping to both. Escape quits where quitting means anything.
//
// libwgf's examples/c/gfx-scroll, in Beef.

using System;
using Wgf;
using static Wgf.Api;

namespace GfxScroll;

class Program
{
	const int ROWS = 20;
	const float ROW_HEIGHT = 32.0f;
	const float PANEL_WIDTH = 300.0f;
	const float PANEL_HEIGHT = 220.0f;

	static wgf_actor_t sLayer, sList, sCard;
	static float sTimePassed;

	static wgf_actor_t Rectangle(float width, float height, wgf_color_t color, wgf_actor_t parent)
	{
		let shape = wgf_shape2d_create();
		wgf_shape2d_set_rectangle(shape, width, height);
		wgf_shape2d_set_pivot(shape, 0, 0);
		wgf_shape2d_set_color(shape, color);
		wgf_actor_set_parent(shape, parent);
		return shape;
	}

	static void Init(void* user)
	{
		wgf_render_set_clear_color(wgf_color_make(14, 16, 26, 255));
		wgf_app_enable_clips();
		sLayer = wgf_layer2d_create();

		// the panel: its clip, and the list under it
		var clip = wgf_clip2d_create();
		wgf_clip2d_set_size(clip, PANEL_WIDTH, PANEL_HEIGHT);
		wgf_actor_set_position(clip, 60, 120, 0);
		wgf_actor_set_parent(clip, sLayer);
		sList = wgf_actor_create();
		wgf_actor_set_parent(sList, clip);
		for (int i < ROWS)
		{
			let row = Rectangle(PANEL_WIDTH, ROW_HEIGHT - 4.0f,
				(i % 2 != 0) ? wgf_color_make(40, 48, 72, 255) : wgf_color_make(52, 62, 94, 255), sList);
			let label = wgf_text_create(0);
			wgf_actor_set_position(row, 0, (float)i * ROW_HEIGHT, 0);
			wgf_text_set_string(label, scope String()..AppendF("row {} of {}", i + 1, ROWS));
			wgf_text_set_font_size(label, 18);
			wgf_actor_set_position(label, 12, 4, 0);
			wgf_actor_set_parent(label, row);
		}

		// the card: turned about its middle, its clip the box around it on the screen
		sCard = wgf_actor_create();
		wgf_actor_set_position(sCard, 560, 230, 0);
		wgf_actor_set_parent(sCard, sLayer);
		clip = wgf_clip2d_create();
		wgf_clip2d_set_size(clip, 160, 160);
		wgf_actor_set_position(clip, -80, -80, 0);
		wgf_actor_set_parent(clip, sCard);
		let fill = Rectangle(400, 400, wgf_color_make(230, 150, 60, 255), clip); // past it every way: the box filled
		wgf_actor_set_position(fill, -120, -120, 0);
		let inner = wgf_clip2d_create(); // inside the card's clip: what is under it clipped to both
		wgf_clip2d_set_size(inner, 120, 40);
		wgf_actor_set_position(inner, 100, 60, 0);
		wgf_actor_set_parent(inner, clip);
		let stripe = Rectangle(400, 400, wgf_color_make(90, 200, 255, 255), inner);
		wgf_actor_set_position(stripe, -200, -200, 0);
		let outline = Rectangle(160, 160, WGF_COLOR_WHITE, sCard); // the clip's own rectangle, turned with it
		wgf_shape2d_set_outline(outline, 2);
		wgf_actor_set_position(outline, -80, -80, 0);
	}

	static void Frame(void* user)
	{
		let scroll = (sTimePassed * 40.0f) % ((float)ROWS * ROW_HEIGHT - PANEL_HEIGHT); // C's fmodf
		if (wgf_app_can_quit() && wgf_keyboard_is_pressed(WGF_KEY_ESCAPE))
			wgf_app_quit();
		sTimePassed += wgf_loop_get_frame_delta_time();
		wgf_actor_set_position(sList, 0, -scroll, 0);
		wgf_actor_set_rotation(sCard, 0, 0, sTimePassed * 0.5f);
		wgf_layer2d_draw(sLayer);
		// the panel's frame, just outside its clip: thick at its foot, rounded on top
		wgf_draw_border(52, 112, PANEL_WIDTH + 16, PANEL_HEIGHT + 20, 8, 8, 8, 12, 14, 14, 4, 4,
			wgf_color_make(200, 210, 240, 255));
		wgf_draw_text(0, "gfx-scroll: a list scrolling under a clip, and a turning card's clip", 20, 20, 18,
			WGF_COLOR_LIGHTGRAY);
	}

	public static int Main(String[] args)
	{
		wgf_window_set_title("gfx-scroll");
		wgf_window_set_size(800, 450);
#if !WGF_NO_AUTOPILOT
		wgf_app_enable_autopilot(); // LIBWGF_AUTOPILOT can fly it (autopilot/smoke.autopilot)
#endif
		return wgf_app_run(=> Init, null, => Frame, null, null) ? 0 : 1;
	}
}
