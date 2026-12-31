// Particle emitters (wgf_emitter3d, wgf_emitter2d): a fountain, sparks, a campfire, confetti, fireflies, a
// vortex, a comet, and a shockwave. In 3D, a fountain (blended drops under gravity), sparks (added, from a
// point circling the fountain: they trail behind it, are thrown along by it, slowed by drag, and stretched
// along their motion), and a campfire, flames (from a flipbook texture, colored by a curve) under smoke
// (blended, with curves of size and color). The steady ones are prewarmed, so they already run as they
// appear. A click is a burst of confetti there, on a 2D layer over the 3D one: squares cut from the middle
// of the particle texture, each tinted by a color of the emitter's palette. Each emitter is an actor, so
// the sparks' source moves by its actor's position.
//
// Each of these on by default, and switched by a key: fireflies that wander and pulse; a vortex born on a
// sphere's shell, orbiting its upward axis; a comet circling the lower right, whose aura, born on a
// circle's shell and orbiting it, moves with it in local space; and rabbits thrown from the lower left,
// each turned along its motion.
//
// And a shockwave over the ground every few seconds: a ring born on a flat ellipsoid's rim
// (wgf_emitter3d_set_spawn_ellipsoid), each particle thrown outward (wgf_emitter3d_set_normal_velocity).
//
//   CLICK   confetti
//   SPACE   pause the steady emitters (the particles alive finish their lives)
//   O       stop or restart the camera
//   W, P    the fireflies' wander, and pulse
//   R, H    the vortex's orbit, and shell (and the aura's)
//   L       the comet's aura in local space, or left behind
//   A       the rabbits aligned to their motion
//   ESC     quit, where quitting means anything
//
// libwgf's examples/c/gfx-particles, in Beef.

using System;
using Wgf;
using static Wgf.Api;

namespace GfxParticles;

class Program
{
	const float ORBIT_RADIUS = 16.0f;
	const float ORBIT_SPEED = 0.15f; // radians a second
	const float SHOCK_SECONDS = 2.5f;

	static wgf_actor_t sLayer, sCamera, sFlat;
	static wgf_actor_t sFountain, sSparks, sSmoke, sFlame, sConfetti;
	static wgf_actor_t sFireflies, sVortex, sAura, sRabbits, sShockwave;
	static int sShocks; // so far
	static bool sPaused, sOrbit = true;
	static bool sWander = true, sPulse = true, sCircling = true, sShell = true, sLocal = true, sAligned = true;
	static float sTime, sOrbitAngle; // radians around the fountain, held while the orbit is stopped

	static wgf_actor_t AddEmitter(wgf_texture_t texture, float x, float y, float z)
	{
		let emitter = wgf_emitter3d_create();
		wgf_emitter3d_set_texture(emitter, texture);
		wgf_actor_set_position(emitter, x, y, z);
		wgf_actor_set_parent(emitter, sLayer);
		return emitter;
	}

	static void MakeFountain(wgf_texture_t texture)
	{
		sFountain = AddEmitter(texture, 0, 0.2f, 0);
		wgf_emitter3d_set_max(sFountain, 4096);
		wgf_emitter3d_set_rate(sFountain, 1200);
		wgf_emitter3d_set_life(sFountain, 1.4f, 1.9f);
		wgf_emitter3d_set_spawn_box(sFountain, 0.15f, 0, 0.15f);
		wgf_emitter3d_set_velocity(sFountain, 0, 9, 0, 0.22f, 0.15f);
		wgf_emitter3d_set_gravity(sFountain, 0, -9.8f, 0);
		wgf_emitter3d_set_size(sFountain, 0.22f, 0.12f, 0.4f);
		wgf_emitter3d_set_color(sFountain, wgf_color_make(150, 210, 255, 230), wgf_color_make(60, 120, 255, 0));
		wgf_emitter3d_set_alpha_mode(sFountain, WGF_ALPHA_MODE_BLEND, 0);
		wgf_emitter3d_prewarm(sFountain, 2); // it already runs as it opens
	}

	static void MakeSparks(wgf_texture_t texture)
	{
		sSparks = AddEmitter(texture, 3.5f, 1.5f, 0);
		wgf_emitter3d_set_max(sSparks, 2048);
		wgf_emitter3d_set_rate(sSparks, 600);
		wgf_emitter3d_set_life(sSparks, 0.5f, 1.2f);
		wgf_emitter3d_set_velocity(sSparks, 0, 4, 0, 1.2f, 0.6f);
		wgf_emitter3d_set_gravity(sSparks, 0, -6, 0);
		wgf_emitter3d_set_drag(sSparks, 1.5f); // they slow down
		wgf_emitter3d_set_inherit_velocity(sSparks, 0.4f); // thrown along by the moving source
		wgf_emitter3d_set_stretch(sSparks, 0.04f); // streaks along their motion
		wgf_emitter3d_set_size(sSparks, 0.08f, 0.02f, 0.5f);
		wgf_emitter3d_set_color(sSparks, wgf_color_make(255, 220, 120, 255), wgf_color_make(255, 60, 10, 0));
		// WGF_ALPHA_MODE_ADD is the default
	}

	static void MakeSmoke(wgf_texture_t texture)
	{
		sSmoke = AddEmitter(texture, -5, 1.5f, -2); // above the fire
		wgf_emitter3d_set_max(sSmoke, 512);
		wgf_emitter3d_set_rate(sSmoke, 30);
		wgf_emitter3d_set_life(sSmoke, 3, 4.5f);
		wgf_emitter3d_set_spawn_ellipsoid(sSmoke, 0.3f, 0.3f, 0.3f);
		wgf_emitter3d_set_velocity(sSmoke, 0, 1.4f, 0, 0.35f, 0.3f);
		wgf_emitter3d_set_gravity(sSmoke, 0.35f, 0, 0); // a breeze
		wgf_emitter3d_set_spin(sSmoke, -0.8f, 0.8f);
		// curves: a quick puff that goes on spreading; dark, then light, then gone
		wgf_emitter3d_clear_size_keys(sSmoke);
		wgf_emitter3d_add_size_key(sSmoke, 0, 0.3f);
		wgf_emitter3d_add_size_key(sSmoke, 0.15f, 1.4f);
		wgf_emitter3d_add_size_key(sSmoke, 1, 3.6f);
		wgf_emitter3d_clear_color_keys(sSmoke);
		wgf_emitter3d_add_color_key(sSmoke, 0, wgf_color_make(40, 36, 34, 0));
		wgf_emitter3d_add_color_key(sSmoke, 0.1f, wgf_color_make(50, 46, 44, 190));
		wgf_emitter3d_add_color_key(sSmoke, 0.5f, wgf_color_make(130, 130, 140, 120));
		wgf_emitter3d_add_color_key(sSmoke, 1, wgf_color_make(170, 170, 180, 0));
		wgf_emitter3d_set_alpha_mode(sSmoke, WGF_ALPHA_MODE_BLEND, 0);
		wgf_emitter3d_prewarm(sSmoke, 5);
	}

	// A campfire's flames: puffs from a 4x4 flipbook, played once over each one's life, white-yellow, then
	// orange, red, and out as they rise and break up.
	static void MakeFlame(wgf_texture_t texture)
	{
		sFlame = AddEmitter(texture, -5, 0.3f, -2);
		wgf_emitter3d_set_frames(sFlame, 4, 4, 0, 0);
		wgf_emitter3d_set_rate(sFlame, 40);
		wgf_emitter3d_set_life(sFlame, 0.7f, 1.1f);
		wgf_emitter3d_set_spawn_ellipsoid(sFlame, 0.3f, 0.3f, 0.3f);
		wgf_emitter3d_set_velocity(sFlame, 0, 1.8f, 0, 0.2f, 0.3f);
		wgf_emitter3d_set_drag(sFlame, 0.8f);
		wgf_emitter3d_set_spin(sFlame, -1.5f, 1.5f);
		wgf_emitter3d_clear_size_keys(sFlame);
		wgf_emitter3d_add_size_key(sFlame, 0, 0.6f);
		wgf_emitter3d_add_size_key(sFlame, 0.3f, 1.1f);
		wgf_emitter3d_add_size_key(sFlame, 1, 0.4f);
		wgf_emitter3d_clear_color_keys(sFlame);
		wgf_emitter3d_add_color_key(sFlame, 0, wgf_color_make(255, 235, 190, 0));
		wgf_emitter3d_add_color_key(sFlame, 0.08f, wgf_color_make(255, 235, 190, 110));
		wgf_emitter3d_add_color_key(sFlame, 0.25f, wgf_color_make(255, 150, 40, 100));
		wgf_emitter3d_add_color_key(sFlame, 0.65f, wgf_color_make(200, 50, 15, 60));
		wgf_emitter3d_add_color_key(sFlame, 1, wgf_color_make(80, 15, 5, 0));
		wgf_emitter3d_prewarm(sFlame, 1); // added: WGF_ALPHA_MODE_ADD, the default
	}

	static void MakeConfetti(wgf_texture_t texture)
	{
		sConfetti = wgf_emitter2d_create();
		wgf_emitter2d_set_texture(sConfetti, texture);
		wgf_actor_set_parent(sConfetti, sFlat);
		wgf_emitter2d_set_source_rect(sConfetti, 24, 24, 16, 16); // the dot's solid middle: squares
		wgf_emitter2d_set_max(sConfetti, 4096);
		wgf_emitter2d_set_life(sConfetti, 1.2f, 2.2f);
		wgf_emitter2d_set_velocity(sConfetti, 0, -420, 1.3f, 0.7f);
		wgf_emitter2d_set_gravity(sConfetti, 0, 700);
		wgf_emitter2d_set_drag(sConfetti, 0.8f); // it flutters down
		wgf_emitter2d_set_size(sConfetti, 12, 6, 0.5f);
		wgf_emitter2d_set_spin(sConfetti, -8, 8);
		wgf_emitter2d_set_color(sConfetti, WGF_COLOR_WHITE, wgf_color_make(255, 255, 255, 0));
		// each piece has one of these from its birth
		wgf_emitter2d_add_palette_color(sConfetti, WGF_COLOR_RED);
		wgf_emitter2d_add_palette_color(sConfetti, WGF_COLOR_GOLD);
		wgf_emitter2d_add_palette_color(sConfetti, WGF_COLOR_LIME);
		wgf_emitter2d_add_palette_color(sConfetti, WGF_COLOR_SKYBLUE);
		wgf_emitter2d_add_palette_color(sConfetti, WGF_COLOR_VIOLET);
		wgf_emitter2d_set_alpha_mode(sConfetti, WGF_ALPHA_MODE_BLEND, 0);
	}

	// Fireflies past the fountain: each drifts on a course of its own (wander) and twinkles (pulse).
	static void MakeFireflies(wgf_texture_t texture)
	{
		sFireflies = AddEmitter(texture, 4, 2.5f, -3);
		wgf_emitter3d_set_max(sFireflies, 256);
		wgf_emitter3d_set_rate(sFireflies, 30);
		wgf_emitter3d_set_life(sFireflies, 4, 6);
		wgf_emitter3d_set_spawn_ellipsoid(sFireflies, 1.6f, 1.6f, 1.6f);
		wgf_emitter3d_set_size(sFireflies, 0.18f, 0.12f, 0.3f);
		wgf_emitter3d_clear_color_keys(sFireflies);
		wgf_emitter3d_add_color_key(sFireflies, 0, wgf_color_make(200, 255, 90, 0));
		wgf_emitter3d_add_color_key(sFireflies, 0.15f, wgf_color_make(200, 255, 90, 255));
		wgf_emitter3d_add_color_key(sFireflies, 0.85f, wgf_color_make(160, 230, 60, 255));
		wgf_emitter3d_add_color_key(sFireflies, 1, wgf_color_make(160, 230, 60, 0));
		wgf_emitter3d_set_wander(sFireflies, 0.8f, 0.35f);
		wgf_emitter3d_set_pulse(sFireflies, 1.2f, 1);
		wgf_emitter3d_prewarm(sFireflies, 5);
	}

	// A vortex: born on a sphere's shell, rising slowly, orbiting its upward axis.
	static void MakeVortex(wgf_texture_t texture)
	{
		sVortex = AddEmitter(texture, 4, 0.6f, 3);
		wgf_emitter3d_set_max(sVortex, 2048);
		wgf_emitter3d_set_rate(sVortex, 350);
		wgf_emitter3d_set_life(sVortex, 2, 3);
		wgf_emitter3d_set_spawn_ellipsoid(sVortex, 1.2f, 1.2f, 1.2f);
		wgf_emitter3d_set_spawn_shell(sVortex, true);
		wgf_emitter3d_set_velocity(sVortex, 0, 0.6f, 0, 0, 0.3f);
		wgf_emitter3d_set_orbit(sVortex, 1.5f, 2.5f);
		wgf_emitter3d_set_size(sVortex, 0.12f, 0.04f, 0.3f);
		wgf_emitter3d_set_color(sVortex, wgf_color_make(190, 120, 255, 255), wgf_color_make(80, 40, 255, 0));
		wgf_emitter3d_prewarm(sVortex, 3);
	}

	// A shockwave over the ground: born on a flat ellipsoid's rim, and each thrown outward from it.
	static void MakeShockwave(wgf_texture_t texture)
	{
		sShockwave = AddEmitter(texture, 0, 0.1f, 0);
		wgf_emitter3d_set_max(sShockwave, 1024);
		wgf_emitter3d_set_life(sShockwave, 0.8f, 1);
		wgf_emitter3d_set_spawn_ellipsoid(sShockwave, 0.5f, 0, 0.5f);
		wgf_emitter3d_set_spawn_shell(sShockwave, true);
		wgf_emitter3d_set_normal_velocity(sShockwave, 14, 0.05f);
		wgf_emitter3d_set_drag(sShockwave, 2.4f);
		wgf_emitter3d_set_size(sShockwave, 0.45f, 0.15f, 0.3f);
		wgf_emitter3d_set_color(sShockwave, wgf_color_make(120, 255, 170, 255), wgf_color_make(20, 120, 60, 0));
	}

	// The comet's aura, on the 2D layer: born on a circle's shell around it, orbiting it, and carried along
	// with it (local space).
	static void MakeAura(wgf_texture_t texture)
	{
		sAura = wgf_emitter2d_create();
		wgf_emitter2d_set_texture(sAura, texture);
		wgf_actor_set_parent(sAura, sFlat);
		wgf_emitter2d_set_max(sAura, 1024);
		wgf_emitter2d_set_rate(sAura, 160);
		wgf_emitter2d_set_life(sAura, 0.8f, 1.4f);
		wgf_emitter2d_set_spawn_ellipse(sAura, 26, 26);
		wgf_emitter2d_set_spawn_shell(sAura, true);
		wgf_emitter2d_set_orbit(sAura, 2, 3.5f);
		wgf_emitter2d_set_local_space(sAura, true);
		wgf_emitter2d_set_size(sAura, 10, 3, 0.3f);
		wgf_emitter2d_set_color(sAura, wgf_color_make(120, 220, 255, 255), wgf_color_make(40, 90, 255, 0));
	}

	// Rabbits thrown from the lower left, arcing under gravity, each turned along its motion.
	static void MakeRabbits(wgf_texture_t texture)
	{
		sRabbits = wgf_emitter2d_create();
		wgf_emitter2d_set_texture(sRabbits, texture);
		wgf_actor_set_parent(sRabbits, sFlat);
		wgf_emitter2d_set_max(sRabbits, 256);
		wgf_emitter2d_set_rate(sRabbits, 6);
		wgf_emitter2d_set_life(sRabbits, 2.2f, 2.6f);
		wgf_emitter2d_set_velocity(sRabbits, 260, -420, 0.15f, 0.15f);
		wgf_emitter2d_set_gravity(sRabbits, 0, 380);
		wgf_emitter2d_set_size(sRabbits, 34, 34, 0);
		wgf_emitter2d_set_color(sRabbits, WGF_COLOR_WHITE, wgf_color_make(255, 255, 255, 0));
		wgf_emitter2d_set_alpha_mode(sRabbits, WGF_ALPHA_MODE_BLEND, 0);
		wgf_emitter2d_set_aligned_to_motion(sRabbits, true);
	}

	// A burst where (x, y) is, without a trail from where the last one was.
	static void BurstConfetti(float x, float y)
	{
		wgf_emitter2d_skip_trail(sConfetti);
		wgf_actor_set_position(sConfetti, x, y, 0);
		wgf_emitter2d_burst(sConfetti, 300);
	}

	static void Init(void* user)
	{
		wgf_asset_set_host("assets"); // the files beside the application
		wgf_render_set_clear_color(wgf_color_make(14, 16, 24, 255));
		sLayer = wgf_layer3d_create();
		sCamera = wgf_camera3d_create();
		wgf_camera3d_set_fov(sCamera, Math.PI_f / 4.0f);
		wgf_actor_set_parent(sCamera, sLayer);
		wgf_layer3d_set_camera(sLayer, sCamera);
		sFlat = wgf_layer2d_create(); // the confetti's, over the 3D layer

		// the emitters run at once; their particles are drawn once the textures load
		let particle = wgf_texture_create("textures/particle.png");
		MakeFountain(particle);
		MakeSparks(particle);
		MakeSmoke(particle);
		MakeConfetti(particle);
		MakeFireflies(particle);
		MakeVortex(particle);
		MakeShockwave(particle);
		MakeAura(particle);
		wgf_resource_release(particle); // each emitter retains its own reference
		let flame = wgf_texture_create("textures/flame.png");
		MakeFlame(flame);
		wgf_resource_release(flame);
		let rabbit = wgf_texture_create("textures/wabbit_alpha.png");
		MakeRabbits(rabbit);
		wgf_resource_release(rabbit);
		let size = wgf_window_get_size();
		wgf_actor_set_position(sRabbits, 90, size.y - 60.0f, 0);
		BurstConfetti(size.x * 0.5f, size.y * 0.4f); // one to start
	}

	static void SetPaused(bool paused)
	{
		sPaused = paused;
		wgf_emitter3d_set_emitting(sFountain, !paused);
		wgf_emitter3d_set_emitting(sSparks, !paused);
		wgf_emitter3d_set_emitting(sSmoke, !paused);
		wgf_emitter3d_set_emitting(sFlame, !paused);
	}

	static StringView OnOff(bool on) { return on ? "on" : "off"; }

	static void Keys()
	{
		if (wgf_keyboard_is_pressed(WGF_KEY_SPACE)) SetPaused(!sPaused);
		if (wgf_keyboard_is_pressed(WGF_KEY_O)) sOrbit = !sOrbit;
		if (wgf_keyboard_is_pressed(WGF_KEY_W))
		{
			sWander = !sWander;
			wgf_emitter3d_set_wander(sFireflies, sWander ? 0.8f : 0, 0.35f);
		}
		if (wgf_keyboard_is_pressed(WGF_KEY_P))
		{
			sPulse = !sPulse;
			wgf_emitter3d_set_pulse(sFireflies, sPulse ? 1.2f : 0, 1);
		}
		if (wgf_keyboard_is_pressed(WGF_KEY_R)) // an orbit is a particle's from its birth: the new ones show it
		{
			sCircling = !sCircling;
			wgf_emitter3d_set_orbit(sVortex, sCircling ? 1.5f : 0, sCircling ? 2.5f : 0);
			wgf_emitter2d_set_orbit(sAura, sCircling ? 2.0f : 0, sCircling ? 3.5f : 0);
		}
		if (wgf_keyboard_is_pressed(WGF_KEY_H))
		{
			sShell = !sShell;
			wgf_emitter3d_set_spawn_shell(sVortex, sShell);
			wgf_emitter2d_set_spawn_shell(sAura, sShell);
		}
		if (wgf_keyboard_is_pressed(WGF_KEY_L))
		{
			sLocal = !sLocal;
			wgf_emitter2d_set_local_space(sAura, sLocal);
		}
		if (wgf_keyboard_is_pressed(WGF_KEY_A))
		{
			sAligned = !sAligned;
			wgf_emitter2d_set_aligned_to_motion(sRabbits, sAligned);
		}
	}

	static void Frame(void* user)
	{
		let dt = wgf_loop_get_frame_delta_time();
		if (wgf_app_can_quit() && wgf_keyboard_is_pressed(WGF_KEY_ESCAPE))
			wgf_app_quit();
		sTime += dt;
		// the sparks' source circles the fountain; the sparks stay where they were born
		wgf_actor_set_position(sSparks, 3.5f * Math.Cos(sTime * 1.3f), 1.5f + 0.8f * Math.Sin(sTime * 2.1f),
			3.5f * Math.Sin(sTime * 1.3f));
		if (!sPaused && (int)(sTime / SHOCK_SECONDS) >= sShocks)
		{
			sShocks = (int)(sTime / SHOCK_SECONDS) + 1;
			wgf_emitter3d_burst(sShockwave, 420);
		}
		if (wgf_mouse_is_pressed(WGF_MOUSE_BUTTON_LEFT))
		{
			let mouse = wgf_mouse_get_position();
			BurstConfetti(mouse.x, mouse.y);
		}
		Keys();
		// the comet circles the lower right; its aura goes with it, or stays behind
		let size = wgf_window_get_size();
		wgf_actor_set_position(sAura, size.x - 170.0f + 110.0f * Math.Cos(sTime * 1.4f),
			size.y - 170.0f + 80.0f * Math.Sin(sTime * 1.4f), 0);
		if (sOrbit) sOrbitAngle += dt * ORBIT_SPEED;
		wgf_actor_set_position(sCamera, ORBIT_RADIUS * Math.Sin(sOrbitAngle), 6, ORBIT_RADIUS * Math.Cos(sOrbitAngle));
		wgf_actor_look_at(sCamera, 0, 3, 0, 0, 1, 0);

		wgf_draw_begin_3d(sCamera);
		wgf_draw_grid(24, 1, WGF_COLOR_DARKGRAY);
		wgf_draw_end_3d();
		wgf_layer3d_draw(sLayer);
		wgf_layer2d_draw(sFlat);

		StringView pause = sPaused ? "resume" : "pause", turn = sOrbit ? "stop" : "turn";
		wgf_draw_text(0, "libwgf particles", 12, 36, 24, WGF_COLOR_RAYWHITE);
		wgf_draw_text(0, scope $"click / tap: confetti   space: {pause}   O: {turn} the camera", 12, 70, 16,
			WGF_COLOR_LIGHTGRAY);
		wgf_draw_text(0, scope $"fountain {wgf_emitter3d_get_count(sFountain)}   sparks {wgf_emitter3d_get_count(sSparks)}   flame {wgf_emitter3d_get_count(sFlame)}   smoke {wgf_emitter3d_get_count(sSmoke)}   confetti {wgf_emitter2d_get_count(sConfetti)}",
			12, 94, 16, WGF_COLOR_LIGHTGRAY);
		wgf_draw_text(0, scope $"W wander {OnOff(sWander)}   P pulse {OnOff(sPulse)}   R orbit {OnOff(sCircling)}   H shell {OnOff(sShell)}   L local space {OnOff(sLocal)}   A aligned {OnOff(sAligned)}",
			12, 118, 16, WGF_COLOR_LIGHTGRAY);
	}

	public static int Main(String[] args)
	{
		wgf_window_set_title("libwgf particles");
		wgf_window_set_size(1000, 700);
		wgf_window_set_flags(WGF_WINDOW_FLAG_MSAA);
		wgf_debug_set_fps_visible(true);
		wgf_app_enable_emitters();
#if !WGF_NO_AUTOPILOT
		wgf_app_enable_autopilot(); // LIBWGF_AUTOPILOT can fly it (autopilot/smoke.autopilot)
#endif
		return wgf_app_run(=> Init, null, => Frame, null, null) ? 0 : 1;
	}
}
