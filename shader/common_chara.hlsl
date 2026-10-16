float3 apply_chara_color(float3 color) {
    float3 chara_color = lerp(g_chara_color0.rgb, g_chara_color1.rgb, dot(color, float3(0.2989, 0.5866, 0.1145)));
    return max(lerp(color, chara_color, g_chara_color1.a), float3(0.0, 0.0, 0.0));
}

float3 apply_fog_chara(float3 color, float3 fog_color, float fog_value) {
    return lerp(color, fog_color.rgb, fog_value);
}

float2 get_chara_shadow(SamplerState shadow_sampler, Texture2D shadow_tex, float3 normal, float3 texcoord) {
    float2 lc;
    lc.x = shadow_tex.Sample(shadow_sampler, texcoord.xy).x;
    lc.x = (lc.x - texcoord.z) * g_esm_param.x;
    lc.x = exp2(lc.x * g_material_state_emission.w);
    lc.y = dot(g_light_chara_dir.xyz, normal) + 1.0;
    lc = clamp(lc, float2(0.0, 0.0), float2(1.0, 1.0));
    lc.y *= lc.y;
    lc.y *= lc.y;
    lc.y = min(lc.x, lc.y);
    return lc;
}

float3 get_ibl_diffuse(SamplerState diffuse_ibl_sampler, TextureCube diffuse_ibl_tex, float3 ray, float lc) {
    float3 col0 = diffuse_ibl_tex.SampleLevel(diffuse_ibl_sampler, ray, 0.0).rgb;
    float3 col1 = diffuse_ibl_tex.SampleLevel(diffuse_ibl_sampler, ray, 1.0).rgb;
    return lerp(col1, col0, lc);
}

float get_face_offset(float3 normal, float3 eye) {
    float2 diff;
    diff.x = pow(clamp(dot(normal, float3(0.0, 0.0, 1.0)), 0.0, 1.0), 0.4);
    diff.y = clamp(dot(-eye, g_light_chara_dir.xyz) * 0.5 + 0.5, 0.0, 1.0);
    diff.y *= diff.x;
    diff.xy *= g_light_face_diff.xy;
    return diff.x + diff.y;
}

float4 get_fog_chara(SamplerState effect_sampler, Texture2D effect_tex, float3 pos_w, float3 pos_c) {
    float4 fog_color;
    if (SHADER_FLAGS_FOG_CHARA == 2) {
        float2 fog;
        fog.x = effect_tex.Sample(effect_sampler, pos_w.xz * float2(0.0625, -0.0625) + 0.5).x * 3.0 + 1.0;
        fog.y = clamp((pos_w.y + g_fog_height_params.y) * g_fog_height_params.w + 1.0, 0.0, 1.0);
        fog_color.w = (1.0 - pow(fog.y, fog.x)) * g_fog_height_params.x;
        fog_color.rgb = g_fog_height_color.rgb;
    }
    else if (SHADER_FLAGS_FOG_CHARA == 1) {
        fog_color.w = clamp((pos_c.z - g_fog_state_params.y)
            * g_fog_state_params.w, 0.0, 1.0) * g_fog_state_params.x;
        fog_color.rgb = g_fog_depth_color.rgb;
    }
    else
        fog_color = float4(0.0, 0.0, 0.0, 0.0);
    return fog_color;
}

float get_fresnel(float3 normal, float3 eye, float power, float coeff) {
    float2 fres;
    fres.x = clamp(dot(-eye, g_light_chara_dir.xyz), 0.0, 1.0);
    fres.x += pow(fres.x, power);
    fres.y = dot(normal, g_light_chara_dir.xyz) + 1.0;
    fres.y = clamp(fres.y * fres.y, 0.0, 1.0);
    return fres.x * fres.y * coeff;
}

float3 get_tone_curve(float3 normal) {
    float tonecurve = dot(normal, g_chara_f_dir.xyz) * 0.5 + 0.5;
    tonecurve = clamp((tonecurve - g_chara_tc_param.x) * g_chara_tc_param.y, 0.0, 1.0);
    return lerp(g_chara_f_ambient.rgb, g_chara_f_diffuse.rgb, tonecurve) * g_chara_tc_param.z;
}
