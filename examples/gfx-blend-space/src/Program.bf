// A blend space and animation events: Quaternius's Adventurer (its four parts merged on the
// body's skeleton) runs a circle at a speed that rises and falls, while it turns to face its own
// way at another pace, so it runs forward, strafes, and runs backwards in turn. A blend space of
// Idle and its four runs is placed each frame by its way relative to its facing, times its
// speed, so its feet keep pace with the ground. Its runs have an event at each footfall, and its
// sword slash, played on its upper body every three seconds (SPACE now) while its legs run on, an
// event as it strikes: the footsteps are counted, and the strike flashes the floor.
//
//   SPACE  slash now
//   ESC    quit
//
// libwgf's examples/c/gfx-blend-space, in Beef.

using System;
using Wgf;
using static Wgf.Api;

namespace GfxBlendSpace;

class Program
{
	const String CLIPS_PATH = "models/characters/Animations.glb";
	const int PARTS = 4;
	const float RADIUS = 4.0f;
	const float RUN_SPEED = 6.0f; // metres a second at the runs' pace, the character scaled 2
	const int32 STEP = 1; // the events' numbers
	const int32 STRIKE = 2;

	static String[PARTS] sPartPaths = .("models/characters/Adventurer_Body.glb",
		"models/characters/Adventurer_Legs.glb",
		"models/characters/Adventurer_Head.glb",
		"models/characters/Adventurer_Feet.glb");
	static String[4] sRuns = .("CharacterArmature|Run", "CharacterArmature|Run_Back", "CharacterArmature|Run_Left",
		"CharacterArmature|Run_Right");

	static wgf_actor_t sCamera, sLayer, sHero;
	static wgf_mesh_t sClips;
	static wgf_blend_space_t sSpace;
	static wgf_material_t sGround;
	static bool sStarted;
	static float sTime, sAround, sFacing, sSince, sFlash;
	static int sSteps, sStrikes;
	static int32 sSlash;

	static void Init(void* user)
	{
		wgf_mesh_t[PARTS] pieces = ?;
		wgf_asset_set_host("assets"); // the files beside the application
		wgf_render_set_clear_color(wgf_color_make(24, 26, 34, 255));
		sCamera = wgf_camera3d_create();
		sLayer = wgf_layer3d_create();
		wgf_layer3d_set_camera(sLayer, sCamera);
		wgf_layer3d_set_ambient(sLayer, WGF_COLOR_WHITE, 0.35f);
		let sun = wgf_light_create(WGF_LIGHT_TYPE_DIRECTIONAL);
		wgf_actor_look_at(sun, -0.4f, -1.0f, -0.6f, 0, 1, 0);
		wgf_light_set_intensity(sun, 2.5f);
		wgf_light_set_shadow_casting(sun, true);
		wgf_light_set_shadow_distance(sun, 30.0f);
		wgf_actor_set_parent(sun, sLayer);

		var mesh = wgf_mesh_create_plane(30.0f, 30.0f, 0);
		let floor = wgf_model_create(mesh);
		wgf_resource_release(mesh);
		sGround = wgf_material_create(WGF_MATERIAL_SHADING_PBR);
		wgf_material_set_float(sGround, "roughness", 0.9f);
		wgf_model_set_material(floor, -1, sGround);
		wgf_actor_set_parent(floor, sLayer);

		for (int i < PARTS)
			pieces[i] = wgf_mesh_create(sPartPaths[i]);
		mesh = wgf_mesh_create_merged(&pieces, PARTS, pieces[0]);
		for (int i < PARTS)
			wgf_resource_release(pieces[i]); // the merge retains them until it is made
		sHero = wgf_model_create(mesh);
		wgf_resource_release(mesh);
		sClips = wgf_mesh_create(CLIPS_PATH);
		wgf_model_set_animations(sHero, sClips); // the model retains them; so does `sClips`, for the events
		wgf_actor_set_scale(sHero, 2.0f, 2.0f, 2.0f);
		wgf_actor_set_parent(sHero, sLayer);

		sSpace = wgf_blend_space_create(); // shared by every model that plays it: names, not clips
		wgf_blend_space_add(sSpace, "CharacterArmature|Idle", 0, 0);
		wgf_blend_space_add(sSpace, "CharacterArmature|Run", 0, 1);
		wgf_blend_space_add(sSpace, "CharacterArmature|Run_Back", 0, -1);
		wgf_blend_space_add(sSpace, "CharacterArmature|Run_Left", -1, 0);
		wgf_blend_space_add(sSpace, "CharacterArmature|Run_Right", 1, 0);
	}

	/// Once the clips are READY: a footfall event at each half of every run, a strike in the slash,
	/// and the blend space played.
	static void Start()
	{
		for (int i < 4)
		{
			let run = wgf_model_find_animation(sHero, sRuns[i]);
			let length = wgf_model_get_animation_duration(sHero, run);
			wgf_mesh_set_animation_event(sClips, run, 0.0f, STEP);
			wgf_mesh_set_animation_event(sClips, run, length * 0.5f, STEP);
		}
		sSlash = wgf_model_find_animation(sHero, "CharacterArmature|Sword_Slash");
		wgf_mesh_set_animation_event(sClips, sSlash, 0.45f, STRIKE);
		wgf_model_play_blend_space(sHero, sSpace, 0.0f);
		sStarted = true;
	}

	static void Frame(void* user)
	{
		let dt = wgf_loop_get_frame_delta_time();
		let line = scope String();
		int32[16] events = ?;
		if (wgf_app_can_quit() && wgf_keyboard_is_pressed(WGF_KEY_ESCAPE))
			wgf_app_quit();
		if (!sStarted && wgf_resource_get_status(sClips) == WGF_RESOURCE_STATUS_READY &&
			wgf_resource_get_status(wgf_model_get_mesh(sHero)) == WGF_RESOURCE_STATUS_READY)
		{
			Start();
		}
		if (sStarted)
		{
			// its speed rises and falls, to a stop; it runs the circle while turning at its own pace
			let speed = 0.5f - 0.5f * Math.Cos(sTime * 0.5f); // 0 to 1 of a run
			let wayX = -Math.Sin(sAround), wayZ = Math.Cos(sAround); // the circle's tangent
			let aheadX = Math.Sin(sFacing), aheadZ = Math.Cos(sFacing); // the model faces +z
			sTime += dt;
			sAround += speed * RUN_SPEED / RADIUS * dt;
			sFacing += 0.35f * dt;
			wgf_actor_set_position(sHero, RADIUS * Math.Cos(sAround), 0.0f, RADIUS * Math.Sin(sAround));
			wgf_actor_set_rotation(sHero, 0.0f, sFacing, 0.0f);
			// its way relative to its facing: x to its right (-x when it faces +z), y ahead
			wgf_model_set_blend_position(sHero, (wayX * -aheadZ + wayZ * aheadX) * speed,
				(wayX * aheadX + wayZ * aheadZ) * speed);
			sSince += dt;
			if (wgf_keyboard_is_pressed(WGF_KEY_SPACE) || sSince >= 3.0f)
			{
				wgf_model_play_layer_animation(sHero, 0, sSlash, "Torso", 0.15f, false); // the legs run on
				sSince = 0.0f;
			}
			let n = wgf_model_pop_animation_events(sHero, &events, 16);
			for (int i < n)
			{
				if (events[i] == STEP)
					sSteps++;
				if (events[i] == STRIKE)
				{
					sStrikes++;
					sFlash = 1.0f;
				}
			}
		}
		sFlash = sFlash > dt * 4.0f ? sFlash - dt * 4.0f : 0.0f;
		wgf_material_set_vec4(sGround, "base_color", 0.18f + 0.5f * sFlash, 0.2f + 0.3f * sFlash, 0.24f, 1.0f);
		wgf_actor_set_position(sCamera, 0.0f, 13.0f, 13.0f);
		wgf_actor_look_at(sCamera, 0, 0.5f, 0, 0, 1, 0);

		wgf_layer3d_draw(sLayer);
		if (sStarted)
		{
			let at = wgf_model_get_blend_position(sHero);
			line.AppendF("libwgf blend space: {} weighs most at ({:F2}, {:F2}); footsteps {}, strikes {}",
				StringView(wgf_model_get_animation_name(sHero, wgf_model_get_animation(sHero))), at.x, at.y,
				sSteps, sStrikes);
		}
		else
		{
			line.AppendF("libwgf blend space: loading {}", CLIPS_PATH);
		}
		wgf_draw_text(0, line, 12, 36, 20, WGF_COLOR_RAYWHITE);
		wgf_draw_text(0, wgf_app_can_quit() ? "SPACE: slash   ESC: quit" : "SPACE: slash", 12, 64, 16, WGF_COLOR_LIGHTGRAY);
	}

	public static int Main(String[] args)
	{
		wgf_window_set_title("libwgf blend space");
		wgf_window_set_size(1000, 600);
		wgf_window_set_flags(WGF_WINDOW_FLAG_MSAA);
		wgf_window_set_resizable(true);
		wgf_debug_set_fps_visible(true);
		wgf_app_enable_gltf();
		wgf_app_enable_shadows();
#if !WGF_NO_AUTOPILOT
		wgf_app_enable_autopilot(); // LIBWGF_AUTOPILOT can fly it (autopilot/smoke.autopilot)
#endif
		return wgf_app_run(=> Init, null, => Frame, null, null) ? 0 : 1;
	}
}
