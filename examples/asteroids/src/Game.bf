// Asteroids on libwgf, in Beef: a port of libwgf-daslang's examples/asteroids (itself libwgf's
// games/asteroids as it was in Haxe), on the C API.
//
// The world is the game's scene file (assets/scenes/asteroids.scene). The ecs moves everything,
// wraps it, ages bullets and explosions out, and finds the overlaps; this code only sets intent
// and keeps the score. Where the Haxe game has behavior classes its binding's runtime drives,
// this takes the world's events itself each tick (TakeEvents) and calls the ship's and the
// rocks' functions.

using System;
using Wgf;
using static Wgf.Api;

namespace Asteroids;

static class Game
{
	public const int32 WIDTH = 960;
	public const int32 HEIGHT = 720;

	const int32 STATE_TITLE = 0;
	const int32 STATE_PLAYING = 1;
	const int32 STATE_GAME_OVER = 2;

	public const int32 ROCK_LARGE = 0;
	public const int32 ROCK_MEDIUM = 1;
	public const int32 ROCK_SMALL = 2;

	const int32 SHIP_LAYER = 1; // the collision layers: the ship 1, rocks 2, bullets 4
	const int32 BULLET_LAYER = 4;

	// the ship
	const float TURN = 4.2f; // radians a second
	const float THRUST = 420.0f; // units a second, a second
	const float BULLET_SPEED = 560.0f;
	const float FIRE_EVERY = 0.16f;
	const int32 BULLETS_MAX = 6;
	const float SAFE_FOR = 2.0f;

	const float PI = Math.PI_f;

	// ---- the state -----------------------------------------------------------------------

	static wgf_actor_t sWorld;
	static wgf_scene_file_t sSceneFile;
	static wgf_prefab_t[3] sRockPrefabs;
	static wgf_prefab_t sBulletPrefab;
	static wgf_prefab_t sExplosionPrefab;
	static wgf_prefab_t sShipPrefab;
	static int32 sState;
	static int32 sScore;
	static int32 sLives;
	static int32 sWave;
	static int32 sBest;
	static bool sReady;
	static float sWaveDelay;
	static float sRespawnDelay;

	// the one ship's behavior data (Ship.hx's fields)
	static wgf_actor_t sShip;
	static wgf_actor_t sFlame;
	static float sCooldown;
	static float sSafe;
	static bool sThrusting;

	// ---- rocks ---------------------------------------------------------------------------

	static float RockRadius(int32 size) => (size == ROCK_LARGE) ? 44.0f : (size == ROCK_MEDIUM) ? 24.0f : 12.0f;
	static float RockSpeed(int32 size) => (size == ROCK_LARGE) ? 50.0f : (size == ROCK_MEDIUM) ? 90.0f : 140.0f;
	static int32 RockPoints(int32 size) => (size == ROCK_LARGE) ? 20 : (size == ROCK_MEDIUM) ? 50 : 100;

	static wgf_actor_t RockSpawnToward(int32 size, float x, float y, float angle)
	{
		let rock = wgf_prefab_spawn_at(sRockPrefabs[size], sWorld, x, y, 0.0f, 0.0f);
		let speed = RockSpeed(size) * wgf_rng_next_range(WGF_RNG_GLOBAL, 0.7f, 1.3f);
		wgf_motion_set_velocity(rock, Math.Cos(angle) * speed, Math.Sin(angle) * speed, 0.0f);
		wgf_motion_set_spin(rock, 0.0f, 0.0f, wgf_rng_next_range(WGF_RNG_GLOBAL, -1.5f, 1.5f));
		wgf_behavior_set_param(rock, wgf_actor_find_behavior(rock, "Rock"), "size", scope $"{size}");
		return rock;
	}

	static wgf_actor_t RockSpawn(int32 size, float x, float y) => RockSpawnToward(size, x, y, wgf_rng_next_range(WGF_RNG_GLOBAL, 0.0f, PI * 2.0f));

	static int32 RockSize(wgf_actor_t rock) => (int32)wgf_behavior_get_param_number(rock, wgf_actor_find_behavior(rock, "Rock"), "size");

	// The world's CREATED event for a Rock behavior: its outline, jagged at random.
	static void RockOnCreate(wgf_actor_t rock)
	{
		let radius = RockRadius(RockSize(rock));
		let corners = 9 + wgf_rng_next_int(WGF_RNG_GLOBAL, 0, 3);
		float[24] points = default;
		for (int32 i < corners)
		{
			let a = (float)i / (float)corners * PI * 2.0f;
			let r = radius * wgf_rng_next_range(WGF_RNG_GLOBAL, 0.72f, 1.08f);
			points[i * 2] = Math.Cos(a) * r;
			points[i * 2 + 1] = Math.Sin(a) * r;
		}
		wgf_shape2d_set_polygon(rock, &points, corners * 2); // a rock is a shape
	}

	// Sparks at (x, y), as many as the size calls for: an emitter's burst, ending itself with its
	// last spark.
	static void RockExplosion(float x, float y, int32 size)
	{
		let sparks = wgf_prefab_spawn_at(sExplosionPrefab, sWorld, x, y, 0.0f, 0.0f);
		wgf_emitter2d_burst(sparks, (size == ROCK_LARGE) ? 40 : (size == ROCK_MEDIUM) ? 24 : 14);
	}

	static void RockSplit(wgf_actor_t rock)
	{
		let at = wgf_actor_get_position(rock);
		let size = RockSize(rock);
		AddScore(RockPoints(size));
		RockExplosion(at.x, at.y, size);
		Sounds.Bang(size);
		wgf_actor_destroy(rock, WGF_ACTOR_DESTROY_CHILDREN);
		if (size != ROCK_SMALL)
		{
			let heading = wgf_rng_next_range(WGF_RNG_GLOBAL, 0.0f, PI * 2.0f);
			RockSpawnToward(size + 1, at.x, at.y, heading);
			RockSpawnToward(size + 1, at.x, at.y, heading + PI * wgf_rng_next_range(WGF_RNG_GLOBAL, 0.6f, 1.4f));
		}
	}

	// The world's TRIGGER_ENTER event for a rock: what it met, and that one's layer.
	static void RockOnTriggerEnter(wgf_actor_t rock, wgf_actor_t other, int32 layer)
	{
		if (layer == BULLET_LAYER)
		{
			wgf_actor_destroy(other, WGF_ACTOR_DESTROY_CHILDREN);
			RockSplit(rock);
		}
		else if (layer == SHIP_LAYER)
		{
			ShipExplode();
			RockSplit(rock);
		}
	}

	// ---- the ship ------------------------------------------------------------------------
	// It turns the input into intent -- a spin to turn, thrust added to its velocity, a bullet
	// fired -- and the ecs does the rest (its motion's damping and top speed, wrapping at the
	// screen's edge). A new ship can't be hit for its first two seconds (its collider switched
	// off), and blinks meanwhile.

	// The world's CREATED event for the Ship behavior.
	static void ShipOnCreate(wgf_actor_t actor)
	{
		sShip = actor;
		sCooldown = 0.0f;
		sSafe = SAFE_FOR;
		sThrusting = false;
		wgf_actor_set_collidable(actor, false); // safe while it blinks
		sFlame = wgf_actor_find(actor, "emitter2d"); // its part, found once
	}

	static void ShipOnDestroy()
	{
		sShip = 0;
		Sounds.Thrust(false);
	}

	static void ShipTick(float dt)
	{
		if ((sShip == 0) || (sState != STATE_PLAYING))
			return;
		if (sSafe > 0.0f)
		{
			sSafe -= dt;
			let blinkOn = ((int32)(sSafe * 8.0f) % 2) == 0;
			wgf_actor_set_visible(sShip, (sSafe <= 0.0f) || blinkOn);
			if (sSafe <= 0.0f)
				wgf_actor_set_collidable(sShip, true); // rocks again
		}

		let stick = wgf_gamepad_get_stick(0, WGF_GAMEPAD_STICK_LEFT);
		float turn = 0.0f;
		if (wgf_keyboard_is_down(WGF_KEY_LEFT) || wgf_keyboard_is_down(WGF_KEY_A) ||
			wgf_gamepad_is_down(0, WGF_GAMEPAD_BUTTON_DPAD_LEFT) || (stick.x < -0.4f))
			turn -= 1.0f;
		if (wgf_keyboard_is_down(WGF_KEY_RIGHT) || wgf_keyboard_is_down(WGF_KEY_D) ||
			wgf_gamepad_is_down(0, WGF_GAMEPAD_BUTTON_DPAD_RIGHT) || (stick.x > 0.4f))
			turn += 1.0f;
		if (sTouch) // the on-screen stick turns as far as it is pulled
			turn = Math.Clamp(turn + wgf_action_get_axis(TOUCH_TURN), -1.0f, 1.0f);
		wgf_motion_set_spin(sShip, 0.0f, 0.0f, turn * TURN);

		let rotation = wgf_actor_get_rotation(sShip);
		let dx = Math.Cos(rotation.z);
		let dy = Math.Sin(rotation.z);
		let thrust = wgf_keyboard_is_down(WGF_KEY_UP) || wgf_keyboard_is_down(WGF_KEY_W) ||
			wgf_gamepad_is_down(0, WGF_GAMEPAD_BUTTON_SOUTH) ||
			(wgf_gamepad_get_trigger(0, WGF_GAMEPAD_TRIGGER_RIGHT) > 0.3f) ||
			(sTouch && wgf_action_is_down(TOUCH_THRUST));
		let v = wgf_motion_get_velocity(sShip);
		if (thrust)
			wgf_motion_set_velocity(sShip, v.x + dx * THRUST * dt, v.y + dy * THRUST * dt, 0.0f);
		if (thrust != sThrusting)
		{
			sThrusting = thrust;
			Sounds.Thrust(thrust);
			wgf_emitter2d_set_emitting(sFlame, thrust);
		}

		sCooldown -= dt;
		let fireDown = wgf_keyboard_is_down(WGF_KEY_SPACE) || wgf_gamepad_is_down(0, WGF_GAMEPAD_BUTTON_EAST) ||
			wgf_gamepad_is_down(0, WGF_GAMEPAD_BUTTON_RIGHT_BUMPER) || (sTouch && wgf_action_is_down(TOUCH_FIRE));
		if (fireDown && (sCooldown <= 0.0f) && (wgf_actor_count_with_behavior("Bullet") < BULLETS_MAX))
		{
			sCooldown = FIRE_EVERY;
			let at = wgf_actor_get_position(sShip);
			let bullet = wgf_prefab_spawn_at(sBulletPrefab, sWorld, at.x + dx * 18.0f, at.y + dy * 18.0f, 0.0f, 0.0f);
			wgf_motion_set_velocity(bullet, v.x + dx * BULLET_SPEED, v.y + dy * BULLET_SPEED, 0.0f);
			Sounds.sFire.Play();
		}
	}

	// Hit by a rock: an explosion where it was, and a life lost.
	static void ShipExplode()
	{
		if (sShip == 0)
			return;
		let at = wgf_actor_get_position(sShip);
		RockExplosion(at.x, at.y, ROCK_SMALL);
		Sounds.sBangLarge.Play();
		wgf_actor_destroy(sShip, WGF_ACTOR_DESTROY_CHILDREN);
		ShipOnDestroy();
		ShipLost();
	}

	// The ship's outline at (x, y), pointing up: the HUD's lives.
	static void ShipDrawIcon(float x, float y)
	{
		float[8] points = .(x, y - 12.0f, x + 8.0f, y + 10.0f, x, y + 5.0f, x - 8.0f, y + 10.0f);
		wgf_draw_polyline(&points, 8, true, 2.0f, WGF_COLOR_SKYBLUE);
	}

	// ---- touch ---------------------------------------------------------------------------
	// On a device with touch (a phone, a tablet): a stick on the left half that turns the ship,
	// and two buttons at the right, thrust and fire. They are actions bound to touch regions, in
	// the design's coordinates, which libwgf maps touches into. Keys and pads work alongside them.

	const char8* TOUCH_TURN = "touch_turn";
	const char8* TOUCH_UP = "touch_up"; // the stick's pull up, which the game doesn't read
	const char8* TOUCH_THRUST = "touch_thrust";
	const char8* TOUCH_FIRE = "touch_fire";
	const float STICK_RADIUS = 70.0f;
	const float BUTTON_RADIUS = 56.0f;
	const float FIRE_X = 860.0f;
	const float FIRE_Y = 600.0f;
	const float THRUST_X = 720.0f;
	const float THRUST_Y = 650.0f;

	static bool sTouch;

	// Binds the controls once the device reports touch; on the web a page learns it late.
	static void TouchBind()
	{
		if (sTouch || !wgf_window_has_touch())
			return;
		sTouch = true;
		// the left half below the HUD: a finger landing there creates the stick
		wgf_action_bind_touch_stick(TOUCH_TURN, TOUCH_UP, 0.0f, 120.0f, (float)WIDTH / 2.0f, (float)HEIGHT - 120.0f,
			STICK_RADIUS);
		wgf_action_bind_touch(TOUCH_THRUST, THRUST_X - BUTTON_RADIUS, THRUST_Y - BUTTON_RADIUS,
			BUTTON_RADIUS * 2.0f, BUTTON_RADIUS * 2.0f);
		wgf_action_bind_touch(TOUCH_FIRE, FIRE_X - BUTTON_RADIUS, FIRE_Y - BUTTON_RADIUS,
			BUTTON_RADIUS * 2.0f, BUTTON_RADIUS * 2.0f);
	}

	static void TouchButton(float x, float y, char8* action, char8* label)
	{
		let down = wgf_action_is_down(action);
		wgf_draw_circle(x, y, BUTTON_RADIUS, wgf_color_make(120, 220, 255, down ? 90 : 36));
		wgf_draw_circle_lines(x, y, BUTTON_RADIUS, 2.0f, wgf_color_make(120, 220, 255, down ? 220 : 110));
		wgf_draw_text_aligned(0, label, x, y, 16.0f, wgf_color_make(220, 240, 255, down ? 255 : 170),
			WGF_TEXT_HALIGN_CENTER, WGF_TEXT_VALIGN_MIDDLE);
	}

	// The controls, faint over the field: the stick where the finger landed (or a ring where to
	// hold it), and the two buttons, brighter while held.
	static void TouchDraw()
	{
		if (wgf_action_is_stick_held(TOUCH_TURN))
		{
			let origin = wgf_action_get_stick_origin(TOUCH_TURN);
			let knob = wgf_action_get_stick_knob(TOUCH_TURN);
			wgf_draw_circle_lines(origin.x, origin.y, STICK_RADIUS, 2.0f, wgf_color_make(120, 220, 255, 140));
			wgf_draw_circle(knob.x, knob.y, 28.0f, wgf_color_make(120, 220, 255, 110));
		}
		else
		{
			wgf_draw_circle_lines(150.0f, 580.0f, STICK_RADIUS, 2.0f, wgf_color_make(120, 220, 255, 60));
		}
		TouchButton(THRUST_X, THRUST_Y, TOUCH_THRUST, "THRUST");
		TouchButton(FIRE_X, FIRE_Y, TOUCH_FIRE, "FIRE");
	}

	// ---- the game's states ---------------------------------------------------------------

	static void SpawnShip()
	{
		wgf_prefab_spawn_at(sShipPrefab, sWorld, (float)WIDTH / 2.0f, (float)HEIGHT / 2.0f, 0.0f, 0.0f);
	}

	static void NextWave()
	{
		sWave++;
		for (int32 i < 3 + sWave)
		{
			// at an edge, away from the ship in the middle, the random numbers drawn in the Haxe
			// game's order, so a seeded run matches it
			let side = wgf_rng_next_int(WGF_RNG_GLOBAL, 0, 3);
			float x = 0.0f;
			float y = 0.0f;
			if (side == 1)
				x = (float)WIDTH;
			if (side > 1)
				x = wgf_rng_next_range(WGF_RNG_GLOBAL, 0.0f, (float)WIDTH);
			if (side == 3)
				y = (float)HEIGHT;
			if (side < 2)
				y = wgf_rng_next_range(WGF_RNG_GLOBAL, 0.0f, (float)HEIGHT);
			RockSpawn(ROCK_LARGE, x, y);
		}
	}

	// A new game: the rocks of the title cleared, the ship made, the first wave.
	static void StartGame()
	{
		wgf_world_clear();
		ShipOnDestroy();
		sScore = 0;
		sLives = 3;
		sWave = 0;
		sWaveDelay = 0.0f; // a delay left from the last game would cut this one's first wait short
		sRespawnDelay = 0.0f;
		sState = STATE_PLAYING;
		SpawnShip();
		NextWave();
		Sounds.sStart.Play();
	}

	// The ship was hit: a life lost, and the next ship in a while, or the game over.
	static void ShipLost()
	{
		sLives--;
		if (sLives > 0)
		{
			sRespawnDelay = 2.0f;
		}
		else
		{
			sState = STATE_GAME_OVER;
			sBest = Math.Max(sBest, sScore);
			wgf_ui_set_focus("again");
			Sounds.sGameOver.Play();
		}
	}

	// The title's drifting rocks, behind its menu.
	static void TitleField()
	{
		wgf_world_clear();
		ShipOnDestroy();
		for (int i < 6)
		{
			let x = wgf_rng_next_range(WGF_RNG_GLOBAL, 0.0f, (float)WIDTH);
			let y = wgf_rng_next_range(WGF_RNG_GLOBAL, 0.0f, (float)HEIGHT);
			RockSpawn(ROCK_LARGE, x, y);
		}
	}

	static void AddScore(int32 points)
	{
		let before = sScore / 10000;
		sScore += points;
		if (sScore / 10000 > before) // a ship every 10,000 points
		{
			sLives++;
			Sounds.sExtraLife.Play();
		}
	}

	// ---- the world's events --------------------------------------------------------------

	// What the Haxe binding's runtime does for its behavior classes: each event to the function
	// of the behavior it is for. An event is four ints: what happened, the actor, and two more.
	static void TakeEvents()
	{
		int32[256] events = ?;
		var taken = wgf_world_pop_events(&events, 256);
		while (taken > 0)
		{
			for (int e < taken / 4)
			{
				let kind = (wgf_world_event_t)events[e * 4];
				let actor = (wgf_actor_t)events[e * 4 + 1];
				let second = events[e * 4 + 2];
				let third = events[e * 4 + 3];
				switch (kind)
				{
				case WGF_WORLD_EVENT_CREATED:
					if (wgf_handle_is_alive(actor))
					{
						let name = StringView(wgf_actor_get_behavior_name(actor, second));
						if (name == "Ship")
							ShipOnCreate(actor);
						else if (name == "Rock")
							RockOnCreate(actor);
					}
				case WGF_WORLD_EVENT_DESTROYED:
					if (actor == sShip)
						ShipOnDestroy();
				case WGF_WORLD_EVENT_TRIGGER_ENTER:
					// one destroyed earlier in this batch is dropped, as the Haxe binding does
					let other = (wgf_actor_t)second;
					if (wgf_handle_is_alive(actor) && wgf_handle_is_alive(other) && (wgf_actor_find_behavior(actor, "Rock") != 0))
						RockOnTriggerEnter(actor, other, third);
				default:
				}
			}
			taken = wgf_world_pop_events(&events, 256);
		}
	}

	// ---- the screens ---------------------------------------------------------------------

	// what an autopilot reads, and waits for (ready: the scene file loaded)
	static void Publish()
	{
		wgf_probe_set_value("asteroids.state", sState);
		wgf_probe_set_value("asteroids.score", sScore);
		wgf_probe_set_value("asteroids.lives", sLives);
		wgf_probe_set_value("asteroids.wave", sWave);
		wgf_probe_set_value("asteroids.ready", sReady ? 1.0 : 0.0);
	}

	static void Hud()
	{
		wgf_draw_text(0, scope $"{sScore}", 24.0f, 16.0f, 32.0f, WGF_COLOR_WHITE);
		for (int32 i < sLives)
			ShipDrawIcon(32.0f + (float)i * 26.0f, 72.0f);
		wgf_draw_text_aligned(0, scope $"wave {sWave}", (float)WIDTH - 24.0f, 20.0f, 18.0f, WGF_COLOR_LIGHTGRAY,
			WGF_TEXT_HALIGN_RIGHT, WGF_TEXT_VALIGN_TOP);
	}

	static void TitleScreen()
	{
		if (!wgf_ui_begin())
			return;
		wgf_ui_begin_panel("title");
		wgf_ui_set_align(WGF_UI_ALIGN_CENTER, WGF_UI_ALIGN_START);
		wgf_ui_label("ASTEROIDS", 64.0f);
		if (sTouch)
			wgf_ui_label("turn: drag on the left   thrust and fire: the buttons on the right", 16.0f);
		else
			wgf_ui_label("turn: left and right   thrust: up   fire: space", 16.0f);
		wgf_ui_spacer(16.0f);
		if (wgf_ui_button("play", "Play") && sReady)
			StartGame();
		if (wgf_app_can_quit() && wgf_ui_button("quit", "Quit"))
			wgf_app_quit();
		if (sBest > 0)
			wgf_ui_label(scope $"best: {sBest}", 18.0f);
		wgf_ui_end_panel();
		wgf_ui_end();
	}

	static void GameOverScreen()
	{
		if (!wgf_ui_begin())
			return;
		wgf_ui_begin_panel("over");
		wgf_ui_set_align(WGF_UI_ALIGN_CENTER, WGF_UI_ALIGN_START);
		wgf_ui_label("GAME OVER", 56.0f);
		wgf_ui_label(scope $"score: {sScore}   best: {sBest}", 20.0f);
		wgf_ui_spacer(12.0f);
		if (wgf_ui_button("again", "Play again"))
			StartGame();
		if (wgf_ui_button("title", "Title"))
		{
			sState = STATE_TITLE;
			TitleField();
			wgf_ui_set_focus("play");
		}
		wgf_ui_end_panel();
		wgf_ui_end();
	}

	// ---- what the application calls ------------------------------------------------------

	// Before the window opens.
	public static void Configure()
	{
		wgf_window_set_title("Asteroids (Beef)");
		wgf_window_set_size(WIDTH, HEIGHT);
		// the design the game is written in, fitted to any window or screen, bars around it
		wgf_presentation_set(WGF_PRESENTATION_MODE_FIT, WIDTH, HEIGHT);
		wgf_presentation_set_bar_color(wgf_color_make(2, 3, 6, 255));
		wgf_app_enable_emitters(); // the ship's flame and the rocks' sparks
	}

	public static void Init()
	{
		wgf_asset_set_host("assets");
		wgf_render_set_clear_color(wgf_color_make(6, 8, 14, 255));
		sWorld = wgf_layer2d_create();
		sSceneFile = wgf_scene_file_create("scenes/asteroids.scene");
		sLives = 3;
		Sounds.Init();
		wgf_ui_set_style_color(WGF_UI_COLOR_PANEL, wgf_color_make(14, 18, 30, 230));
		wgf_ui_set_style_color(WGF_UI_COLOR_BUTTON, wgf_color_make(32, 40, 62, 255));
		wgf_ui_set_style_color(WGF_UI_COLOR_BUTTON_HOVERED, wgf_color_make(48, 60, 92, 255));
		wgf_ui_set_style_color(WGF_UI_COLOR_FOCUS, wgf_color_make(120, 220, 255, 255));
		wgf_ui_set_style_value(WGF_UI_VALUE_CORNER_RADIUS, 6.0f);
		Publish();
	}

	public static void Tick()
	{
		let dt = wgf_loop_get_tick_delta_time();
		TakeEvents();
		ShipTick(dt);
		if (sState == STATE_PLAYING)
		{
			if ((sShip == 0) && (sRespawnDelay > 0.0f))
			{
				sRespawnDelay -= dt;
				if (sRespawnDelay <= 0.0f)
					SpawnShip();
			}
			if (wgf_actor_count_with_behavior("Rock") == 0)
			{
				sWaveDelay += dt;
				if (sWaveDelay > 1.5f)
				{
					sWaveDelay = 0.0f;
					NextWave();
				}
			}
		}
		Publish();
	}

	public static void Frame()
	{
		if (!sReady && (wgf_resource_get_status(sSceneFile) == WGF_RESOURCE_STATUS_READY))
		{
			sReady = true;
			sRockPrefabs[0] = wgf_scene_file_find_prefab(sSceneFile, "rock_large");
			sRockPrefabs[1] = wgf_scene_file_find_prefab(sSceneFile, "rock_medium");
			sRockPrefabs[2] = wgf_scene_file_find_prefab(sSceneFile, "rock_small");
			sBulletPrefab = wgf_scene_file_find_prefab(sSceneFile, "bullet");
			sExplosionPrefab = wgf_scene_file_find_prefab(sSceneFile, "explosion");
			sShipPrefab = wgf_scene_file_find_prefab(sSceneFile, "ship");
			TitleField();
			wgf_ui_set_focus("play");
		}
		TouchBind();
		wgf_layer2d_draw(sWorld);
		switch (sState)
		{
		case STATE_TITLE: TitleScreen();
		case STATE_PLAYING:
			Hud();
			if (sTouch)
				TouchDraw();
		default:
			Hud();
			GameOverScreen();
		}
		if (wgf_app_can_quit() && wgf_keyboard_is_pressed(WGF_KEY_ESCAPE))
			wgf_app_quit();
	}
}
