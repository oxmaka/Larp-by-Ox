// All arguments are finite NIS luminances in linear HDR's square-root
// domain, except the signed sharpening correction. Only adjust an extremum
// unsupported by any of the eight neighbours and outside their range.
// Leave coherent lines and edges alone. Limit the correction for isolated
// lamps and stars. Dark scenes are gated out and RGB ratios stay unchanged.
float shadowLuma(float y, float usm, float a, float b, float c, float d,
                 float e, float f, float g, float h)
{
    float lo = min(min(min(a,b), min(c,d)), min(min(e,f), min(g,h)));
    float hi = max(max(max(a,b), max(c,d)), max(max(e,f), max(g,h)));
    float delta = y - clamp(y, lo, hi);
    float gate = saturate((max(y,lo) - 0.035f) * 20.0f);
    float tol = 0.003f + 0.20f * (hi - lo) + 0.022f * y;
    float isolated = gate * saturate((abs(delta) - tol) / (tol + 0.001f));
    float limitY = 0.095f * y;
    float pull = clamp(0.45f * delta, -limitY, limitY);
    return y + (1.0f - isolated) * usm - isolated * pull;
}
