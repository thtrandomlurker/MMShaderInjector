// item_blinn_ps.hlsl

#define cmp(x) (x)

#define g_cel_params g_material_state_ambient

#include "common_scene.hlsl"
#include "common_chara.hlsl"
#include "common_ibl.hlsl"

#define to_ybr float4(0.3, 0.59, 0.11, 0)
#define to_rgb float4(-0.508475, 1, -0.186441, 0)

SamplerState g_diffuse_sampler : register(s0);
SamplerState g_tooncurve_sampler : register(s1);
SamplerState g_normal_sampler : register(s2);
SamplerState g_specular_sampler : register(s3);
SamplerState g_envmap_sampler : register(s5);
SamplerState g_shadow_depth_sampler : register(s7);
SamplerState g_ibl_samplers_0 : register(s9);
SamplerState g_ibl_samplers_1 : register(s10);
Texture2D<float4> g_diffuse : register(t0);
Texture2D<float4> g_tooncurve : register(t1);
Texture2D<float4> g_normal : register(t2);
Texture2D<float4> g_specular : register(t3);
TextureCube<float4> g_envmap : register(t5);
TextureCube<float4> g_ibl_diffuse : register(t9);
TextureCube<float4> g_ibl_specular : register(t10);
TextureCube<float4> g_ibl_specular_rough : register(t11);
Texture2D<float4> g_shadow_depth0 : register(t19);

float4 divsq(float4 a, float b)
{
	float4 tmp = a / sqrt(abs(b));
	float4 choice = abs(a);
	return lerp(a, tmp, float4(choice.x > 0, choice.y > 0, choice.z > 0, choice.w > 0));
}

void main( 
  float4 frg_position : SV_POSITION0,
  float3 frg_normal : NORMAL0,
  float3 frg_tangent : TANGENT0,
  float3 frg_binormal : BINORMAL0,
  float4 frg_texcoord : TEXCOORD0,
  float4 frg_eye : TEXCOORD1,
  float4 frg_texcoord_shadow0 : TEXCOORD2,
  float4 frg_vcolor : COLOR0,
  float4 frg_fog_color : COLOR1,
  out float4 result : SV_Target0)
{
  if (bitfieldExtract((uint)g_cel_params.a, 15, 1) != 0) {
    half3 viewDirection = normalize(frg_eye.xyz);

    float diffuseToneCurveOfs = 0.875;
	
	float3 lightDir = normalize(g_light_chara_dir.xyz);

    half3 halfwayDirection = viewDirection + lightDir;

    if (bitfieldExtract((uint)g_cel_params.a, 14, 1)) {
      halfwayDirection = viewDirection + float3(0, 1, 0);
    }

    float3 normal = normalize(frg_normal.xyz);

    half nDotL = dot(normal, lightDir);

    half3 nHalfwayDirection = normalize(halfwayDirection);
    float cond = nDotL;

    half nDotV = saturate(dot(normal, viewDirection));
	if (bitfieldExtract((uint)g_cel_params.a, 16, 1) != 0) {
	  if (nDotV < 0)
	    discard;
	}
    float nDotL_adj = (nDotL + 1) * 0.5;

    float4 specularTex = g_specular.Sample(g_specular_sampler, frg_texcoord.xy);
    specularTex.rgb *= specularTex.rgb;
	//specularTex.rgb = pow(specularTex.rgb, 2.2);
    half nNdotLadj = saturate(-nDotL + 1);

    half3 fresnelColor = specularTex.w * (g_light_env_chara_diffuse.rgb * 0.8);

    half nDotH = saturate(dot(normal, nHalfwayDirection));

    half nNdotLadjadj = nNdotLadj * nNdotLadj;

    float specularToneCurveOfs = 0.625;

    nDotL = nNdotLadjadj * nNdotLadjadj;

    float3 emissionColor = g_material_state_emission.rgb;

    half3 specularCol = -nDotL * specularTex.xyz + specularTex.xyz;

    //specularCol.xyz *= pow(g_light_env_chara_specular.rgb, 2.2);

    if (cond > 0 || bitfieldExtract((uint)g_cel_params.a, 14, 1)) {
      float3 specularToneCurve = g_tooncurve.Sample(g_tooncurve_sampler, float2(nDotH, specularToneCurveOfs)).rgb;
	  specularToneCurve *= specularToneCurve;
	  //specularToneCurve = pow(specularToneCurve, 2.2);
      specularCol *= specularToneCurve;
    }
	
	//float3 diffPx = g_ibl_diffuse.SampleLevel(g_ibl_samplers_0, float3(1.0, 0.0, 0.0), 0.0).xyz;
	//float3 diffNx = g_ibl_diffuse.SampleLevel(g_ibl_samplers_0, float3(-1.0, 0.0, 0.0), 0.0).xyz;
	//float3 diffPy = g_ibl_diffuse.SampleLevel(g_ibl_samplers_0, float3(0.0, 1.0, 0.0), 0.0).xyz;
	//float3 diffNy = float3(1.0, 1.0, 1.0);
	//float3 diffPz = g_ibl_diffuse.SampleLevel(g_ibl_samplers_0, float3(0.0, 0.0, 1.0), 0.0).xyz;
	//float3 diffNz = g_ibl_diffuse.SampleLevel(g_ibl_samplers_0, float3(0.0, 0.0, -1.0), 0.0).xyz;
	
	float3 diffAvg = g_ibl_diffuse.SampleLevel(g_ibl_samplers_0, float3(0,0,0), 0.0).xyz;
	float3 spcAvg = g_ibl_specular.Sample(g_ibl_samplers_0, float3(0,0,0), 0.0).xyz;

    float3 diffuseToneCurve = g_tooncurve.Sample(g_tooncurve_sampler, float2(nDotL_adj, diffuseToneCurveOfs)).rgb;
	diffuseToneCurve *= diffuseToneCurve;
	//diffuseToneCurve = pow(diffuseToneCurve, 2.2);


    if (SHADER_FLAGS_TONE_CURVE != 0) {
      diffuseToneCurve += get_tone_curve(normal);
    }

    float nNdotVadj = -nDotV + 1;
    float4 diffuseTex = g_diffuse.Sample(g_diffuse_sampler, frg_texcoord.xy);
	diffuseTex.rgb *= diffuseTex.rgb;
	//diffuseTex.rgb = pow(diffuseTex.rgb, 2.2);

    #if ALPHA_TEST_DEF
    if (diffuseTex.a < min(g_max_alpha.z, 0.5))
      discard;

    result.a = g_max_alpha.z < 0.5 ? max(diffuseTex.a, g_max_alpha.w) : 1.0;
    #else
    result.a = max(diffuseTex.a, g_max_alpha.w);
    #endif

    float lc;
    if ((SHADER_FLAGS_CHARA_SHADOW != 0) && (bitfieldExtract((uint)g_material_state_ambient.w, 13, 1) != 0)) {
      lc = get_chara_shadow(g_shadow_depth_sampler, g_shadow_depth0, normal, frg_texcoord_shadow0.xyz).y;
      float3 shadowDiffuseCurve = g_tooncurve.Sample(g_tooncurve_sampler, float2((1 - specularTex.w) * lc, diffuseToneCurveOfs)).rgb;
	  shadowDiffuseCurve *= shadowDiffuseCurve;
	  //shadowDiffuseCurve = pow(shadowDiffuseCurve, 2.2);
      diffuseToneCurve = lerp(shadowDiffuseCurve, diffuseToneCurve, lc);
    }


    float3 diffuseCol = (diffuseToneCurve.xyz * diffAvg.xyz * g_light_env_chara_diffuse.rgb) + (diffuseTex.xyz * emissionColor);

    float fresnelToneCurveOfs = 0.375;

    float3 fresnelToneCurve = g_tooncurve.Sample(g_tooncurve_sampler, float2(nNdotVadj, fresnelToneCurveOfs)).xyz;
	fresnelToneCurve *= fresnelToneCurve;
	//fresnelToneCurve = pow(fresnelToneCurve, 2.2);

    float3 directLighting = fresnelToneCurve * fresnelColor + (specularCol * spcAvg * lc);

    float3 combinedLighting = (diffuseCol * diffuseTex.xyz + directLighting);

    if (SHADER_FLAGS_CHARA_COLOR != 0)
      result.rgb = apply_chara_color(combinedLighting);
    else
      result.rgb = apply_fog_chara(combinedLighting, frg_fog_color.rgb, frg_texcoord_shadow0.w);
	
	//stencil_depth_target = float4(0, frg_position.z, 0, 0);
	
    return;
  }
  else {
    float4 r0,r1,r2,r3,r4,r5,r6,r7,r8;
    uint4 bitmask, uiDest;
    float4 fDest;
    
    if (2 == 0) r0.x = 0; else if (2+2 < 32) {   r0.x = (uint)g_shader_flags.w << (32-(2 + 2)); r0.x = (uint)r0.x >> (32-2);  } else r0.x = (uint)g_shader_flags.w >> 2;
    if (1 == 0) r0.y = 0; else if (1+8 < 32) {   r0.y = (uint)g_shader_flags.w << (32-(1 + 8)); r0.y = (uint)r0.y >> (32-1);  } else r0.y = (uint)g_shader_flags.w >> 8;
    if (1 == 0) r0.z = 0; else if (1+9 < 32) {   r0.z = (uint)g_shader_flags.z << (32-(1 + 9)); r0.z = (uint)r0.z >> (32-1);  } else r0.z = (uint)g_shader_flags.z >> 9;
    if (1 == 0) r0.w = 0; else if (1+4 < 32) {   r0.w = (uint)g_shader_flags.w << (32-(1 + 4)); r0.w = (uint)r0.w >> (32-1);  } else r0.w = (uint)g_shader_flags.w >> 4;
    r0.y = cmp((int)r0.y == 1);
    if (r0.x == 0) {
      r1.xyzw = g_material_state_diffuse.xyzw;
    } else {
      r1.xyzw = g_diffuse.Sample(g_diffuse_sampler, frg_texcoord.xy).xyzw;
    }

	#if ALPHA_TEST_DEF
	if (r1.a < min(g_max_alpha.z, 0.5))
	  discard;

	result.a = g_max_alpha.z < 0.5 ? max(r1.a, g_max_alpha.w) : 1.0;
	#else
	result.a = max(r1.a, g_max_alpha.w);
	#endif
    if (r0.y != 0) {
      r0.xy = g_normal.Sample(g_normal_sampler, frg_texcoord.xy).xy;
      r2.xy = r0.xy * float2(2,2) + float2(-1,-1);
      r0.x = r2.y * r2.y;
      r2.z = r0.x * r2.y;
      r2.xyz = float3(1.5,1.5,2) * r2.xyz;
      r0.xy = r2.xy + r2.zz;
      r2.xyz = frg_binormal.xyz * r0.yyy;
      r2.xyz = frg_tangent.xyz * r0.xxx + r2.xyz;
      r2.xyz = frg_normal.xyz + r2.xyz;
      r0.x = dot(r2.xyz, r2.xyz);
      r0.x = rsqrt(r0.x);
      r2.xyz = r2.xyz * r0.xxx;
    } else {
      r0.x = dot(frg_normal.xyz, frg_normal.xyz);
      r0.x = rsqrt(r0.x);
      r2.xyz = frg_normal.xyz * r0.xxx;
    }
    r0.x = dot(frg_eye.xyz, frg_eye.xyz);
    r0.x = rsqrt(r0.x);
    r3.xyz = frg_eye.xyz * r0.xxx;
    r4.x = dot(g_normal_tangent_transforms[0].xyz, r2.xyz);
    r4.y = dot(g_normal_tangent_transforms[1].xyz, r2.xyz);
    r4.z = dot(g_normal_tangent_transforms[2].xyz, r2.xyz);
    r5.x = dot(g_normal_tangent_transforms[0].xyz, r3.xyz);
    r5.y = dot(g_normal_tangent_transforms[1].xyz, r3.xyz);
    r5.z = dot(g_normal_tangent_transforms[2].xyz, r3.xyz);
    r0.x = dot(r3.xyz, r2.xyz);
    r0.x = r0.x + r0.x;
    r3.xyz = r2.xyz * -r0.xxx + r3.xyz;
    r6.x = dot(g_normal_tangent_transforms[0].xyz, -r3.xyz);
    r6.y = dot(g_normal_tangent_transforms[1].xyz, -r3.xyz);
    r6.z = dot(g_normal_tangent_transforms[2].xyz, -r3.xyz);
    if (r0.z != 0) {
      r0.x = g_shadow_depth0.Sample(g_shadow_depth_sampler, frg_texcoord_shadow0.xy).x;
      r0.x = -frg_texcoord_shadow0.z + r0.x;
      r0.x = g_esm_param.x * r0.x;
      r0.x = g_material_state_emission.w * r0.x;
      r0.x = exp2(r0.x);
      r0.x = min(1, r0.x);
      r0.y = dot(g_light_chara_dir.xyz, r2.xyz);
      r0.y = 1 + r0.y;
      r0.y = min(1, r0.y);
      r0.y = r0.y * r0.y;
      r0.y = r0.y * r0.y;
      r0.x = min(r0.x, r0.y);
      r0.y = r0.x;
    } else {
      r0.xy = float2(1,1);
    }
    r0.z = saturate(dot(r4.xyz, r5.xyz));
    r0.z = 1 + -r0.z;
    r1.w = r0.z * r0.z;
    r1.w = r1.w * r1.w;
    r0.z = r1.w * r0.z;
    r3.xy = r0.xx * float2(0.699999988,0.5) + float2(0.300000012,0.5);
    r0.z = r3.x * r0.z;
    r1.w = g_fresnel_coefficients.x * r0.z;
    r5.xyz = r0.zzz * g_fresnel_coefficients.xxx + g_fresnel_coefficients.yyy;
    r5.w = r1.w * 10 + 1;
    r5.xyzw = g_material_state_specular.xyzw * r5.xyzw;
    if (r0.w != 0) {
      r3.xzw = g_envmap.Sample(g_envmap_sampler, r6.xyz).xyz;
    } else {
      r3.xzw = float3(0,0,0);
    }
    r0.z = (int)g_shader_flags.z & 1;
    r0.z = cmp((int)r0.z == 1);
    if (1 == 0) r1.w = 0; else if (1+11 < 32) {   r1.w = (uint)g_npr_flags.y << (32-(1 + 11)); r1.w = (uint)r1.w >> (32-1);  } else r1.w = (uint)g_npr_flags.y >> 11;
    r1.w = cmp((int)r1.w != 0);
    r0.z = r0.z ? r1.w : 0;
    if (r0.z != 0) {
      if (1 == 0) r0.z = 0; else if (1+15 < 32) {     r0.z = (uint)g_skip_flags.x << (32-(1 + 15)); r0.z = (uint)r0.z >> (32-1);    } else r0.z = (uint)g_skip_flags.x >> 15;
      r0.z = r0.z ? g_npr_param[4].z : g_npr_param[4].w;
      r1.w = cmp(0 < r0.z);
      if (r1.w != 0) {
        r7.xyz = g_ibl_diffuse.SampleLevel(g_ibl_samplers_0, r4.xyz, 0).xyz;
        r8.xyz = g_ibl_diffuse.SampleLevel(g_ibl_samplers_0, r4.xyz, 1).xyz;
        r7.xyz = -r8.xyz + r7.xyz;
        r7.xyz = r0.yyy * r7.xyz + r8.xyz;
        r1.w = cmp(0 < g_npr_param[5].w);
        r2.w = dot(r7.xyz, r7.xyz);
        r2.w = sqrt(r2.w);
        r2.w = r2.w / g_npr_param[6].z;
        r4.w = cmp(r2.w < g_npr_param[6].w);
        r6.w = cmp(1 < r2.w);
        r2.w = -g_npr_param[6].w + r2.w;
        r8.xy = float2(1,1) + -g_npr_param[6].wy;
        r2.w = r2.w / r8.x;
        r2.w = r2.w * r8.y + g_npr_param[6].y;
        r2.w = r6.w ? 1 : r2.w;
        r2.w = r4.w ? g_npr_param[6].y : r2.w;
        r8.xyz = g_npr_param[6].xxx * r2.www + -r7.xyz;
        r8.xyz = g_npr_param[5].www * r8.xyz + r7.xyz;
        r7.xyz = r1.www ? r8.xyz : r7.xyz;
        r7.xyz = float3(-1,-1,-1) + r7.xyz;
        r7.xyz = r0.zzz * r7.xyz + float3(1,1,1);
      } else {
        r7.xyz = float3(1,1,1);
      }
    } else {
      r8.xyz = g_ibl_diffuse.SampleLevel(g_ibl_samplers_0, r4.xyz, 0).xyz;
      r4.xyz = g_ibl_diffuse.SampleLevel(g_ibl_samplers_0, r4.xyz, 1).xyz;
      r8.xyz = r8.xyz + -r4.xyz;
      r7.xyz = r0.yyy * r8.xyz + r4.xyz;
    }
    r0.y = cmp(0 < (uint)g_npr_flags.x);
    r4.xyz = g_light_env_chara_diffuse.xyz * r7.xyz;
    r4.xyz = r4.xyz * g_npr_param[0].www + frg_vcolor.www;
    r7.xyz = r7.xyz * g_light_env_chara_diffuse.xyz + frg_vcolor.www;
    r4.xyz = r0.yyy ? r4.xyz : r7.xyz;
    r4.xyz = g_light_env_chara_ambient.xyz + r4.xyz;
    r7.xyz = g_npr_param[0].yyy * r4.xyz;
    r4.xyz = r0.yyy ? r7.xyz : r4.xyz;
    r4.xyz = g_material_state_emission.xyz + r4.xyz;
    if (1 == 0) r7.x = 0; else if (1+12 < 32) {   r7.x = (uint)g_shader_flags.y << (32-(1 + 12)); r7.x = (uint)r7.x >> (32-1);  } else r7.x = (uint)g_shader_flags.y >> 12;
    if (2 == 0) r7.y = 0; else if (2+22 < 32) {   r7.y = (uint)g_shader_flags.z << (32-(2 + 22)); r7.y = (uint)r7.y >> (32-2);  } else r7.y = (uint)g_shader_flags.z >> 22;
    if (1 == 0) r7.z = 0; else if (1+10 < 32) {   r7.z = (uint)g_shader_flags.x << (32-(1 + 10)); r7.z = (uint)r7.z >> (32-1);  } else r7.z = (uint)g_shader_flags.x >> 10;
    r0.yz = cmp((int2)r7.xz == int2(1,1));
    r1.w = dot(r2.xyz, g_chara_f_dir.xyz);
    r1.w = r1.w * 0.5 + 0.5;
    r1.w = -g_chara_tc_param.x + r1.w;
    r1.w = saturate(g_chara_tc_param.y * r1.w);
    r2.xyz = g_chara_f_diffuse.xyz + -g_chara_f_ambient.xyz;
    r2.xyz = r1.www * r2.xyz + g_chara_f_ambient.xyz;
    r2.xyz = r2.xyz * g_chara_tc_param.zzz + r4.xyz;
    r2.xyz = r0.yyy ? r2.xyz : r4.xyz;
    r1.xyz = r2.xyz * r1.xyz;
    r1.xyz = float3(0.959999979,0.959999979,0.959999979) * r1.xyz;
    if (r7.y != 0) {
      r2.xyz = g_ibl_specular_rough.Sample(g_ibl_samplers_1, r6.xyz).xyz;
      r4.xyz = g_ibl_specular.Sample(g_ibl_samplers_1, r6.xyz).xyz;
      r4.xyz = r4.xyz + -r2.xyz;
      r2.xyz = g_material_state_shininess.xxx * r4.xyz + r2.xyz;
      r4.xyz = min(float3(3,3,3), r2.xyz);
      r2.xyz = -r4.xyz + r2.xyz;
      r2.xyz = r0.xxx * r2.xyz + r4.xyz;
      r2.xyz = g_light_env_chara_specular.xyz * r2.xyz;
      if (1 == 0) r0.x = 0; else if (1+14 < 32) {     r0.x = (uint)g_shader_flags.w << (32-(1 + 14)); r0.x = (uint)r0.x >> (32-1);    } else r0.x = (uint)g_shader_flags.w >> 14;
      r0.x = cmp((int)r0.x == 1);
      if (r0.x != 0) {
        r4.xyzw = g_specular.Sample(g_specular_sampler, frg_texcoord.xy).xyzw;
        r5.xyzw = r5.xyzw * r4.xyzw;
      }
      r1.xyz = r2.xyz * r5.xyz + r1.xyz;
    }
    r0.x = g_light_env_chara_specular.w * r3.y;
    r2.xyz = r3.xzw * r0.xxx;
    r2.xyz = r2.xyz * r5.www + r1.xyz;
    r0.xyw = r0.www ? r2.xyz : r1.xyz;
    r1.x = dot(r0.xyw, float3(0.298900008,0.586600006,0.114500001));
    r1.yzw = g_chara_color1.xyz + -g_chara_color0.xyz;
    r1.xyz = r1.xxx * r1.yzw + g_chara_color0.xyz;
    r1.xyz = r1.xyz + -r0.xyw;
    r1.xyz = g_chara_color1.www * r1.xyz + r0.xyw;
    r1.xyz = max(float3(0,0,0), r1.xyz);
    r2.xyz = frg_fog_color.xyz + -r0.xyw;
    r0.xyw = frg_texcoord_shadow0.www * r2.xyz + r0.xyw;
    result.xyz = r0.zzz ? r1.xyz : r0.xyw;
    return;
  }
}