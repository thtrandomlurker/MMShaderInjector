float4 get_ibl_specular(SamplerState specular_ibl_sampler, TextureCube tex, TextureCube tex_rough, float3 ray, float shininess) {
    float4 spec = tex.Sample(specular_ibl_sampler, ray);
    float4 spec_rough = tex_rough.Sample(specular_ibl_sampler, ray);
    return lerp(spec_rough, spec, shininess);
}
