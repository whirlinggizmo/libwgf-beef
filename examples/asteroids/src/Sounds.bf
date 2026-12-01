// Asteroids' sounds (assets/sounds/, Ogg Vorbis) and the voices that play them: a few voices of
// each, taken in turn, so a quick second shot doesn't cut off the first.

using System;
using Wgf;
using static Wgf.Api;

namespace Asteroids;

struct SoundPool
{
	public wgf_voice_t[4] mVoices;
	public int32 mCount;
	public int32 mNext;

	public this(StringView name, int32 count, float volume)
	{
		this = default;
		let sound = wgf_sound_create(scope $"sounds/{name}.ogg");
		mCount = count;
		for (int i < count)
		{
			mVoices[i] = wgf_voice_create(sound);
			wgf_voice_set_volume(mVoices[i], volume);
		}
		wgf_resource_release(sound); // the voices hold their own
	}

	public void Play() mut
	{
		let i = mNext;
		mNext = (i + 1) % mCount;
		wgf_voice_stop(mVoices[i]);
		wgf_voice_play(mVoices[i]);
	}
}

static class Sounds
{
	public static SoundPool sFire;
	public static SoundPool sBangLarge;
	public static SoundPool sBangMedium;
	public static SoundPool sBangSmall;
	public static SoundPool sExtraLife;
	public static SoundPool sStart;
	public static SoundPool sGameOver;
	static wgf_voice_t sThrust;

	public static void Init()
	{
		sFire = .("fire", 4, 0.5f);
		sBangLarge = .("bang_large", 3, 0.8f);
		sBangMedium = .("bang_medium", 3, 0.7f);
		sBangSmall = .("bang_small", 3, 0.6f);
		sExtraLife = .("extra_life", 1, 0.7f);
		sStart = .("start", 1, 0.6f);
		sGameOver = .("game_over", 1, 0.7f);

		let thrust = wgf_sound_create("sounds/thrust.ogg");
		sThrust = wgf_voice_create(thrust);
		wgf_voice_set_loop(sThrust, true);
		wgf_voice_set_volume(sThrust, 0.45f);
		wgf_resource_release(thrust);
	}

	public static void Bang(int32 size)
	{
		switch (size)
		{
		case Game.ROCK_LARGE: sBangLarge.Play();
		case Game.ROCK_MEDIUM: sBangMedium.Play();
		default: sBangSmall.Play();
		}
	}

	public static void Thrust(bool on)
	{
		if (on)
			wgf_voice_play(sThrust);
		else
			wgf_voice_stop(sThrust);
	}
}
