// The binding's test: calls that cross by value both ways (a struct to and from compiled
// libwgf, and through the static inline shim), enums, constants and a stock color. Prints
// PASS when every check holds, as the tools look for.

using System;
using Wgf;
using static Wgf.Api;

namespace WgfTest;

class Program
{
	static int sFailed;

	static void Check(bool ok, StringView what)
	{
		if (!ok)
		{
			Console.WriteLine($"FAIL: {what}");
			sFailed++;
		}
	}

	static bool Near(float a, float b) => Math.Abs(a - b) < 0.0001f;

	public static int Main(String[] args)
	{
		// a struct returned by value from compiled libwgf
		wgf_vec2_t cs = wgf_trig_cos_sin(0.0f);
		Check(Near(cs.x, 1.0f) && Near(cs.y, 0.0f), "wgf_trig_cos_sin(0)");

		// structs passed and returned by value through the shim
		wgf_vec2_t sum = wgf_vec2_add(wgf_vec2_make(1.0f, 2.0f), wgf_vec2_make(3.0f, 4.0f));
		Check(Near(sum.x, 4.0f) && Near(sum.y, 6.0f), "wgf_vec2_add");
		wgf_vec3_t cross = wgf_vec3_cross(wgf_vec3_make(1, 0, 0), wgf_vec3_make(0, 1, 0));
		Check(Near(cross.x, 0) && Near(cross.y, 0) && Near(cross.z, 1), "wgf_vec3_cross");
		Check(Near(wgf_vec4_dot(wgf_vec4_make(1, 2, 3, 4), wgf_vec4_make(5, 6, 7, 8)), 70.0f), "wgf_vec4_dot");
		wgf_vec4_t rect = .(1, 2, 3, 4);
		wgf_vec4_t made = wgf_vec4_make(1, 2, 3, 4);
		Check(rect.x == made.x && rect.y == made.y && rect.z == made.z && rect.w == made.w, "wgf_vec4_t .(x, y, z, w)");
		wgf_vec2_t zero = .();
		wgf_quat_t q = .(0, 0, 0, 1);
		Check(zero.x == 0 && zero.y == 0 && q.w == 1 && wgf_vec3_add(.(1, 2, 3), .(1, 1, 1)).z == 4, "wgf_vec2_t .(), wgf_quat_t and wgf_vec3_t .(...)");

		// a 64-byte struct both ways
		wgf_mat4_t m = wgf_mat4_from_trs(wgf_vec3_make(1, 2, 3), wgf_quat_identity(), wgf_vec3_make(1, 1, 1));
		wgf_mat4_t product = wgf_mat4_mul(wgf_mat4_identity(), m);
		wgf_vec3_t moved = wgf_mat4_transform_point(product, wgf_vec3_make(10, 20, 30));
		Check(Near(moved.x, 11) && Near(moved.y, 22) && Near(moved.z, 33), "wgf_mat4_mul and transform_point");
		Check(sizeof(wgf_mat4_t) == 64, "wgf_mat4_t is 64 bytes");

		// enums, constants and a stock color
		Check((int32)WGF_KEY_SPACE == 32, "WGF_KEY_SPACE");
		Check(WGF_COLLIDER_POLYGON_MAX == 16, "WGF_COLLIDER_POLYGON_MAX");
		Check(WGF_COLOR_WHITE == wgf_color_make(255, 255, 255, 255), "WGF_COLOR_WHITE");

		// the network, against libwgf's test server: tools/net_test.py runs the Headless build so
		if (args.Count == 3 && args[0] == "--echo")
			Net.Run(args[1], args[2], => Check);

		Console.WriteLine((sFailed == 0) ? "PASS" : scope $"{sFailed} failed");
		return (sFailed == 0) ? 0 : 1;
	}
}
