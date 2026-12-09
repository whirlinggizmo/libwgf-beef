// libwgf's UI widgets, skinned: a settings panel of a star button, a volume slider, a music
// checkbox, a loading bar, and Load, Save, and Reset buttons, each part drawn from Kenney's UI Pack
// (CC0, assets/ui/kenney/) as a nine-slice or a bar with caps, in the pack's font. The buttons'
// four states come from one sheet, their faces on a lip their text sinks onto when pressed; the
// loading bar's blue rail is clipped, shown up to its value over the grey one, its round far end
// only when full; the star answers on its round face alone, its clear corners left to the screen,
// and sets the volume full. Save is disabled. Its tabs show four more pages: a choice, a combo,
// and numbers; a grid of level tiles in a scroll area, which the arrows move through in two
// dimensions, scrolled to the one focused; a list of tracks, one played when activated; and a
// name and a password typed in (a press places the caret, a drag or Shift selects, a double press
// a word; Ctrl's keys copy, paste, and undo), the name shown refused while it is taken. The wheel,
// a drag, or a scroll bar scrolls them. The popups: a quality dropdown, whose list opens over the
// rows below it; tooltips on the main page's buttons, after a rest on one (or the focus on it, by
// keys or a pad); Reset asks first, in a modal; and the whole UI fades in as it starts. The theme
// row shows the same panel in libwgf's own style and in a recolored one. The pointer, the arrow
// keys, Tab, Enter, and a pad work it; Escape quits where quitting means anything. Laid out for a
// design of 580 by 640, scaled to fit the window or a phone's screen (EXPAND: the blue past it).
//
// libwgf's examples/c/ui-widgets, in Beef.

using System;
using Wgf;
using static Wgf.Api;

namespace UiWidgets;

class Program
{
	const int32 PLAIN = 0, RECOLORED = 1, SKINNED = 2;

	static int32 sTheme = -1, sChosen = SKINNED;
	static float sVolume = 0.6f, sLoaded = 0.4f, sSpeed = 1.5f;
	static bool sMusic = true, sLoading, sAsking;
	static int32 sPage, sDifficulty = 1, sColor, sLives = 3, sLevel = -1, sTrack, sQuality = 1;
	static float sShown; // seconds since it started: the fade in
	static String sGreeting = new .() ~ delete _;
	static int32 sPlaying = -1;
	static String sTracks = new .() ~ delete _; // the list's items, one a line
	static wgf_texture_t[13] sTex;
	static wgf_image_t sStarMask;
	static wgf_font_t sFont;
	static wgf_text_buffer_t sNameText, sPasswordText;

	const int PANEL = 0, BUTTON = 1, RAIL = 2, RAIL_SLIDER = 3, RAIL_FILL = 4, HANDLE = 5, CHECK_BOX = 6, CHECK = 7,
		ICON_LOAD = 8, ICON_SAVE = 9, ICON_RESET = 10, STAR = 11, STAR_PRESSED = 12;
	static String[13] sTextureNames = .("panel", "button", "rail", "rail_slider", "rail_fill", "handle", "check_box",
		"check", "icon_load", "icon_save", "icon_reset", "star_button", "star_button_pressed");

	// A skin of a whole texture, `border` texels all round (or, `caps`, at its ends alone: a bar).
	static void Skin(wgf_ui_widget_t widget, wgf_ui_part_t part, int which, float border, bool caps)
	{
		wgf_ui_set_skin(widget, part, WGF_UI_STATE_NORMAL, sTex[which], 0, 0, 0, 0);
		wgf_ui_set_skin_borders(widget, part, WGF_UI_STATE_NORMAL, border, caps ? 0 : border, border, caps ? 0 : border);
	}

	// A skin of the check box's white square, tinted: a scroll bar's or a list's.
	static void Tinted(wgf_ui_widget_t widget, wgf_ui_part_t part, wgf_ui_state_t state, wgf_color_t tint)
	{
		wgf_ui_set_skin(widget, part, state, sTex[CHECK_BOX], 0, 0, 0, 0);
		wgf_ui_set_skin_borders(widget, part, state, 8, 8, 8, 8);
		wgf_ui_set_skin_tint(widget, part, state, tint);
	}

	// A face from the button sheet: four cells of 192 by 64 down it (normal, hovered, pressed,
	// disabled), each on a lip 4 texels deep that its text sits above, pressed onto.
	static void Faces(wgf_ui_widget_t widget)
	{
		wgf_ui_state_t[4] states = .(WGF_UI_STATE_NORMAL, WGF_UI_STATE_HOVERED, WGF_UI_STATE_PRESSED,
			WGF_UI_STATE_DISABLED);
		for (int i < 4)
		{
			wgf_ui_set_skin(widget, WGF_UI_PART_BASE, states[i], sTex[BUTTON], 0, 64.0f * (float)i, 192, 64);
			wgf_ui_set_skin_borders(widget, WGF_UI_PART_BASE, states[i], 16, 16, 16, 20);
			wgf_ui_set_text_offset(widget, states[i], 0, states[i] == WGF_UI_STATE_PRESSED ? 2.0f : -2.0f);
		}
	}

	static void SetTheme(int32 which)
	{
		if (which == sTheme)
			return;
		sTheme = which;
		wgf_ui_reset_style();
		wgf_ui_set_style_value(WGF_UI_VALUE_BAR_WIDTH, 200);
		if (sTheme == RECOLORED)
		{
			wgf_ui_set_style_color(WGF_UI_COLOR_PANEL, wgf_color_make(48, 28, 40, 240));
			wgf_ui_set_style_color(WGF_UI_COLOR_BUTTON, wgf_color_make(120, 52, 70, 255));
			wgf_ui_set_style_color(WGF_UI_COLOR_BUTTON_HOVERED, wgf_color_make(150, 70, 90, 255));
			wgf_ui_set_style_color(WGF_UI_COLOR_BUTTON_PRESSED, wgf_color_make(90, 36, 52, 255));
			wgf_ui_set_style_color(WGF_UI_COLOR_BAR, wgf_color_make(80, 44, 58, 255));
			wgf_ui_set_style_color(WGF_UI_COLOR_BAR_FILL, wgf_color_make(255, 170, 60, 255));
			wgf_ui_set_style_color(WGF_UI_COLOR_HANDLE, wgf_color_make(255, 220, 160, 255));
			wgf_ui_set_style_color(WGF_UI_COLOR_FOCUS, wgf_color_make(255, 220, 160, 255));
			wgf_ui_set_style_value(WGF_UI_VALUE_CORNER_RADIUS, 14);
		}
		else if (sTheme == SKINNED)
		{
			wgf_ui_set_style_font(sFont);
			wgf_ui_set_style_color(WGF_UI_COLOR_TEXT, wgf_color_make(70, 70, 80, 255));
			wgf_ui_set_style_color(WGF_UI_COLOR_SEPARATOR, wgf_color_make(190, 194, 205, 255));
			wgf_ui_set_style_value(WGF_UI_VALUE_BUTTON_PADDING, 32);
			wgf_ui_set_style_value(WGF_UI_VALUE_BUTTON_WIDTH, 160);
			wgf_ui_set_style_value(WGF_UI_VALUE_BAR_HEIGHT, 16);
			wgf_ui_set_style_value(WGF_UI_VALUE_SLIDER_HEIGHT, 32);
			wgf_ui_set_style_value(WGF_UI_VALUE_HANDLE_SIZE, 24);
			wgf_ui_set_style_value(WGF_UI_VALUE_CHECK_SIZE, 32);
			Skin(WGF_UI_WIDGET_PANEL, WGF_UI_PART_BASE, PANEL, 16, false);
			Skin(WGF_UI_WIDGET_GROUP, WGF_UI_PART_BASE, PANEL, 16, false);
			Faces(WGF_UI_WIDGET_BUTTON);
			Faces(WGF_UI_WIDGET_TOGGLE);
			Faces(WGF_UI_WIDGET_TAB);
			Faces(WGF_UI_WIDGET_COMBO);
			Faces(WGF_UI_WIDGET_TILE);
			Skin(WGF_UI_WIDGET_NUMBER, WGF_UI_PART_BASE, CHECK_BOX, 8, false);
			wgf_ui_set_style_value(WGF_UI_VALUE_TILE_SIZE, 120);
			Skin(WGF_UI_WIDGET_SLIDER, WGF_UI_PART_BASE, RAIL_SLIDER, 16, true);
			Skin(WGF_UI_WIDGET_SLIDER, WGF_UI_PART_HANDLE, HANDLE, 0, false);
			Skin(WGF_UI_WIDGET_PROGRESS, WGF_UI_PART_BASE, RAIL, 16, true);
			Skin(WGF_UI_WIDGET_PROGRESS, WGF_UI_PART_FILL, RAIL_FILL, 16, true);
			wgf_ui_set_fill(WGF_UI_WIDGET_PROGRESS, WGF_UI_FILL_CLIPPED, WGF_UI_FROM_LEFT);
			Skin(WGF_UI_WIDGET_CHECKBOX, WGF_UI_PART_BASE, CHECK_BOX, 8, false);
			Skin(WGF_UI_WIDGET_CHECKBOX, WGF_UI_PART_FILL, CHECK, 0, false);
			wgf_ui_set_style_value(WGF_UI_VALUE_SCROLL_BAR, 16);
			Tinted(WGF_UI_WIDGET_SCROLL, WGF_UI_PART_BASE, WGF_UI_STATE_NORMAL, wgf_color_make(214, 218, 226, 255));
			Tinted(WGF_UI_WIDGET_SCROLL, WGF_UI_PART_HANDLE, WGF_UI_STATE_NORMAL, wgf_color_make(150, 158, 176, 255));
			Tinted(WGF_UI_WIDGET_SCROLL, WGF_UI_PART_HANDLE, WGF_UI_STATE_HOVERED, wgf_color_make(110, 120, 142, 255));
			Tinted(WGF_UI_WIDGET_SCROLL, WGF_UI_PART_HANDLE, WGF_UI_STATE_PRESSED, wgf_color_make(52, 152, 219, 255));
			Tinted(WGF_UI_WIDGET_LIST, WGF_UI_PART_BASE, WGF_UI_STATE_NORMAL, WGF_COLOR_WHITE);
			Tinted(WGF_UI_WIDGET_LIST, WGF_UI_PART_ITEM, WGF_UI_STATE_HOVERED, wgf_color_make(226, 232, 242, 255));
			Tinted(WGF_UI_WIDGET_LIST, WGF_UI_PART_ITEM, WGF_UI_STATE_PRESSED, wgf_color_make(160, 208, 240, 255));
			Faces(WGF_UI_WIDGET_DROPDOWN);
			Tinted(WGF_UI_WIDGET_DROPDOWN, WGF_UI_PART_ITEM, WGF_UI_STATE_HOVERED, wgf_color_make(226, 232, 242, 255));
			Tinted(WGF_UI_WIDGET_DROPDOWN, WGF_UI_PART_ITEM, WGF_UI_STATE_PRESSED, wgf_color_make(160, 208, 240, 255));
			Skin(WGF_UI_WIDGET_POPUP, WGF_UI_PART_BASE, PANEL, 16, false);
			Tinted(WGF_UI_WIDGET_TEXT, WGF_UI_PART_BASE, WGF_UI_STATE_NORMAL, WGF_COLOR_WHITE);
			Tinted(WGF_UI_WIDGET_TEXT, WGF_UI_PART_BASE, WGF_UI_STATE_PRESSED, wgf_color_make(232, 244, 252, 255));
		}
	}

	static void Init(void* user)
	{
		String[10] namesOf = .("Sunrise", "Harbor", "Neon", "Dunes", "Glacier", "Canyon", "Forest", "Metro", "Comet",
			"Lagoon");
		for (int i < 30) // the list's items, one a line
			sTracks.AppendF("{}. {} {}\n", i + 1, namesOf[i % 10], i < 10 ? "Run" : i < 20 ? "Night" : "Storm");
		wgf_asset_set_host("assets"); // the files beside the application
		wgf_render_set_clear_color(wgf_color_make(52, 152, 219, 255));
		for (int i < 13)
			sTex[i] = wgf_texture_create(scope String()..AppendF("ui/kenney/{}.png", sTextureNames[i]));
		// the button sheet's cells drawn smaller than they are: from the full image, so a mipmap
		// doesn't blend a cell's edge with the next's
		wgf_texture_set_sampling(sTex[BUTTON], WGF_TEXTURE_WRAP_CLAMP, WGF_TEXTURE_WRAP_CLAMP,
			WGF_TEXTURE_FILTER_LINEAR_NO_MIPMAPS);
		sStarMask = wgf_image_create("ui/kenney/star_button.png");
		sFont = wgf_font_create("ui/kenney/font.ttf");
		SetTheme(SKINNED);
	}

	// A row: `label` in a column at least `width` wide (wider for a longer label), then what
	// follows.
	static void Row(char8* id, char8* label, float width)
	{
		wgf_ui_begin_box(id, WGF_UI_DIRECTION_ROW);
		wgf_ui_set_width(WGF_UI_SIZING_GROW, 0);
		wgf_ui_set_gap(16);
		wgf_ui_set_align(WGF_UI_ALIGN_START, WGF_UI_ALIGN_CENTER);
		wgf_ui_begin_box(null, WGF_UI_DIRECTION_COLUMN);
		wgf_ui_set_width(WGF_UI_SIZING_FIT, width);
		wgf_ui_label(label, 0);
		wgf_ui_end_box();
	}

	static void Settings()
	{
		Row("heading", "Settings", 100);
		wgf_ui_spacer(0);
		if (wgf_ui_image_button("star", sTex[STAR], sTex[STAR_PRESSED], sStarMask))
			sVolume = 1.0f; // full
		wgf_ui_end_box();

		Row("volume-row", "Volume", 100);
		sVolume = wgf_ui_slider("volume", sVolume, 0.0f, 1.0f);
		wgf_ui_end_box();

		sMusic = wgf_ui_checkbox("music", "Music", sMusic);

		if (sLoading)
		{
			let next = sLoaded + wgf_loop_get_frame_delta_time() / 4.0f;
			sLoaded = next < 1.0f ? next : 1.0f;
		}
		Row("loading-row", scope String()..AppendF("{}%", (int)(sLoaded * 100.0f + 0.5f)), 100);
		wgf_ui_progress(sLoaded);
		wgf_ui_end_box();

		wgf_ui_begin_box("buttons", WGF_UI_DIRECTION_ROW);
		wgf_ui_set_gap(20);
		if (wgf_ui_icon_button("load", sTex[ICON_LOAD], "Load"))
		{
			sLoaded = 0.0f;
			sLoading = true;
		}
		wgf_ui_tooltip("Fills the bar in four seconds");
		wgf_ui_set_disabled(true);
		wgf_ui_icon_button("save", sTex[ICON_SAVE], "Save");
		wgf_ui_tooltip("Nothing to save yet");
		wgf_ui_set_disabled(false);
		wgf_ui_end_box();
		wgf_ui_set_style_value(WGF_UI_VALUE_BUTTON_WIDTH, sTheme == SKINNED ? 340 : 200);
		if (wgf_ui_icon_button("reset", sTex[ICON_RESET], "Reset"))
			sAsking = true;
		wgf_ui_tooltip("Empties the bar, once asked");
		wgf_ui_set_style_value(WGF_UI_VALUE_BUTTON_WIDTH, sTheme == SKINNED ? 160 : 200);
	}

	// Reset's question, over the rest.
	static void Ask()
	{
		wgf_ui_begin_modal("ask");
		wgf_ui_set_align(WGF_UI_ALIGN_CENTER, WGF_UI_ALIGN_START);
		wgf_ui_label("Empty the loading bar?", 0);
		wgf_ui_begin_box("answers", WGF_UI_DIRECTION_ROW);
		wgf_ui_set_gap(20);
		if (wgf_ui_button("no", "No"))
			sAsking = false;
		if (wgf_ui_button("yes", "Yes"))
		{
			sLoaded = 0.0f;
			sLoading = sAsking = false;
		}
		wgf_ui_end_box();
		wgf_ui_end_modal();
	}

	// The choices page: a segmented choice, a combo, a dropdown, and two numbers.
	static void Choices()
	{
		Row("difficulty-row", "Level", 100);
		sDifficulty = wgf_ui_choice("difficulty", "Easy\nMid\nHard", sDifficulty);
		wgf_ui_end_box();
		Row("color-row", "Color", 100);
		sColor = wgf_ui_combo("color", "Red\nGreen\nBlue\nGold", sColor);
		wgf_ui_end_box();
		Row("quality-row", "Quality", 100);
		sQuality = wgf_ui_dropdown("quality", "Low\nMedium\nHigh\nUltra", sQuality);
		wgf_ui_end_box();
		Row("lives-row", "Lives", 100);
		sLives = (int32)wgf_ui_number("lives", (float)sLives, 1.0f, 9.0f, 1.0f);
		wgf_ui_end_box();
		Row("speed-row", "Speed", 100);
		sSpeed = wgf_ui_number("speed", sSpeed, 0.5f, 3.0f, 0.25f);
		wgf_ui_end_box();
	}

	// The levels page: a grid of tiles in a scroll area, the one chosen named below it.
	static void Levels()
	{
		wgf_ui_begin_scroll("levels-area", 0, 300);
		wgf_ui_set_gap(8);
		wgf_ui_begin_grid("levels", 3);
		for (int32 i < 12)
		{
			if (wgf_ui_tile(scope String()..AppendF("level{}", i + 1), sTex[STAR], scope String()..AppendF("{}", i + 1)))
				sLevel = i + 1;
		}
		wgf_ui_end_grid();
		wgf_ui_end_scroll();
		if (sLevel > 0)
			wgf_ui_label(scope String()..AppendF("Level {} chosen", sLevel), 0);
		else
			wgf_ui_label("Choose a level", 0);
	}

	// The list page: thirty tracks, the one chosen named below them, playing once it is activated
	// (Enter, or a press on it again).
	static void List()
	{
		sTrack = wgf_ui_list("tracks", sTracks, sTrack, 7);
		if (wgf_ui_is_activated())
			sPlaying = sTrack;
		let text = scope String("Nothing playing");
		int32 at = 0;
		for (let line in sTracks.Split('\n'))
		{
			if (at++ == sTrack)
			{
				text.Set(scope String()..AppendF("{} {}", sPlaying == sTrack ? "Playing" : "Chosen", line));
				break;
			}
		}
		wgf_ui_label(text, 0);
	}

	// The name page: a name, refused while it is taken, and a password; Enter in the name greets.
	// Their texts are text buffers, made once: the fields write what is typed into them.
	static void Name()
	{
		if (sNameText == 0)
		{
			sNameText = wgf_text_buffer_create_text(null);
			sPasswordText = wgf_text_buffer_create_text(null);
		}
		let taken = StringView(wgf_text_buffer_get_text(sNameText)) == "admin";
		Row("name-row", "Name", 130);
		wgf_ui_set_invalid(taken);
		if (wgf_ui_text_field("name", sNameText, "Your name", 16) && !taken && wgf_text_buffer_get_length(sNameText) > 0)
			sGreeting.Set(scope String()..AppendF("Hello, {}", StringView(wgf_text_buffer_get_text(sNameText))));
		wgf_ui_set_invalid(false);
		wgf_ui_end_box();
		Row("password-row", "Password", 130);
		wgf_ui_password_field("password", sPasswordText, "At least 8", 32);
		wgf_ui_end_box();
		wgf_ui_label(taken ? "That name is taken" : !sGreeting.IsEmpty ? (char8*)sGreeting : "Enter your name", 0);
	}

	static void Panel()
	{
		wgf_ui_begin_panel("panel");
		wgf_ui_set_width(WGF_UI_SIZING_FIXED, sTheme == SKINNED ? 560 : 460); // the skin's tabs are wider
		wgf_ui_set_padding(30, 20);
		wgf_ui_set_gap(14);
		sPage = wgf_ui_tabs("pages", "Main\nMore\nLevels\nList\nName", sPage);
		if (sPage == 0)
			Settings();
		else if (sPage == 1)
			Choices();
		else if (sPage == 2)
			Levels();
		else if (sPage == 3)
			List();
		else
			Name();
		wgf_ui_end_panel();
	}

	// The theme row: three toggles, one on.
	static void Themes()
	{
		String[3] labels = .("Plain", "Recolored", "Skinned");
		String[3] ids = .("plain", "recolored", "skinned");
		wgf_ui_begin_box("themes", WGF_UI_DIRECTION_ROW);
		wgf_ui_set_gap(8);
		for (int32 i < 3)
		{
			if (wgf_ui_toggle(ids[i], labels[i], sTheme == i) != (sTheme == i))
				sChosen = i;
		}
		wgf_ui_end_box();
	}

	static void Frame(void* user)
	{
		if (wgf_app_can_quit() && wgf_keyboard_is_pressed(WGF_KEY_ESCAPE))
			wgf_app_quit();
		sShown += wgf_loop_get_frame_delta_time();
		wgf_ui_set_alpha(sShown < 0.5f ? sShown / 0.5f : 1.0f);
		if (wgf_ui_begin())
		{
			Panel();
			Themes();
			if (sAsking)
				Ask();
			wgf_ui_end();
		}
		SetTheme(sChosen); // after the frame's UI is drawn: the style changes for the next
	}

	public static int Main(String[] args)
	{
		wgf_window_set_title("ui-widgets");
		wgf_presentation_set(WGF_PRESENTATION_MODE_EXPAND, 580, 640); // natively, the window opens at it
#if !WGF_NO_AUTOPILOT
		wgf_app_enable_autopilot(); // LIBWGF_AUTOPILOT can fly it (autopilot/smoke.autopilot)
#endif
		return wgf_app_run(=> Init, null, => Frame, null, null) ? 0 : 1;
	}
}
