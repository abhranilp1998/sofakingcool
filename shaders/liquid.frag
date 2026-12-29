#include <flutter/runtime_effect.glsl>
precision highp float;
#include "water_surface.glsl"

// The background, lens and pointer share the same logical screen coordinates.
uniform vec2 uSize;
uniform vec2 uOrigin;
uniform vec2 uImageSize;
uniform vec2 uImageOrigin;
uniform vec2 uAngle;
uniform vec2 uPointer;
uniform float uPower;
uniform float uRadius;
// Panel coordinates, seconds since contact and speed-dependent amplitude.
uniform vec4 uWave0;
uniform vec4 uWave1;
uniform vec4 uWave2;
uniform vec4 uWave3;
uniform vec3 uInk;
uniform vec3 uWater;
uniform float uLens;
uniform float uOpacity;
uniform sampler2D uScene;
out vec4 fragColor;

vec3 sampleScene(vec2 p) {
    vec2 uv = (p - uImageOrigin) / uImageSize;
    return texture(uScene, clamp(uv, vec2(0.001), vec2(0.999))).rgb;
}

// Slopes of a spreading, damped capillary wave. Only the leading crest
// and its trough contribute, so old positions remain visible during a turn.
vec2 waveSlope(vec2 here, vec4 drop) {
    if (drop.w <= 0.0) return vec2(0.0);
    vec2 r = here - drop.xy;
    float d = length(r);
    float t = drop.z;
    float offset = (d - 225.0*t) / (13.0 + t*21.0);
    float amplitude = drop.w * smoothstep(0.0, .046, t) *
        exp(-6.9*t) * (1.0 - smoothstep(.44, .62, t));
    return r / max(d, 12.0) * offset * exp(-.5*offset*offset) * amplitude;
}

vec4 panel(vec2 here, vec2 p, vec2 normal, float inside) {
    float bevel = exp(-inside / 11.0);

    // Project the tilted plane just as Flutter does, keeping highlights under the pointer.
    vec2 s = sin(uAngle), c = cos(uAngle);
    float z = s.x * p.y - c.x * s.y * p.x;
    vec2 screen = vec2(c.y * p.x, c.x * p.y + s.x * s.y * p.x) / (1.0 + 0.00042 * z) + uSize * 0.5;
    vec2 delta = screen - uPointer;
    vec2 wake = waveSlope(here, uWave0) + waveSlope(here, uWave1)
              + waveSlope(here, uWave2) + waveSlope(here, uWave3);
    // A shallow dimple under the light, with a slightly wider reflection.
    // The normal bends the scene and shifts the reflected sky together.
    float dist2 = dot(delta, delta);
    float lens = uPower * exp(-dist2 / 9700.0);
    vec2 slope = delta * (lens * .0035) + wake * .39;
    vec2 lean = vec2(uAngle.y, -uAngle.x);
    vec2 light = normalize(vec2(-.58, -.83) + lean*3.4);
    float shine = dot(normal, light);

    // The perimeter bends much more strongly than the flat center. Offsetting
    // the red and blue samples a little lets the edge split reflected light.
    float meniscus = exp(-abs(inside - 8.0) * 0.24);
    vec2 at = screen + uOrigin - 0.045 * p - normal * (bevel * 54.0 + meniscus * 9.0);
    at -= slope * 109.0 + lean * 154.0;
    vec2 photo = (at-uImageOrigin)/uImageSize;
    if (photo.y>uWater.x && uWater.z>0.0) {
        at += waterMask(photo,uWater.x,uWater.y)*rippleField(photo,uWater.x,uWater.z).xy*
              vec2(.003,.007)*uImageSize;
    }
    float v = here.y / uSize.y;
    float h = here.x / uSize.x;
    // Keep the copy frosted, but leave the ridge and horizon legible behind
    // the transparent knot on either side of the responsive breakpoint.
    float clearArea = uSize.x < 520.0 ? 1.0 - smoothstep(.23,.45,v) : smoothstep(.47,.76,h);
    float blur = (1.0 - bevel) * (1.0 - lens * 0.78) * (1.0 - .72*clearArea);
    vec2 a = vec2(5.0, 9.0) * blur;
    vec2 b = vec2(9.0, -5.0) * blur;
    vec3 albedo = sampleScene(at) * 0.2;
    albedo += (sampleScene(at+a)+sampleScene(at-a)+sampleScene(at+b)+sampleScene(at-b)) * 0.12;
    albedo += (sampleScene(at+a+b)+sampleScene(at-a-b)+sampleScene(at+b-a)+sampleScene(at-b+a)) * 0.08;
    vec2 split = normal * bevel * 7.0 + slope * 5.0;
    vec3 edge = vec3(sampleScene(at+split).r, sampleScene(at).g, sampleScene(at-split).b);
    float reflection = smoothstep(0.3, 0.95, h) * 0.14 + clearArea * .19;
    vec3 tint = mix(uInk*1.35 + .018, uInk*.54,v);
    vec3 glass = mix(tint, albedo, 0.345 + reflection + lens * 0.053);
    glass += (vec3(.085) + .31*uInk) * pow(1.0-v, 2.0);
    glass = mix(glass, edge, .90 * bevel);
    float underCopy = (1.0 - smoothstep(.4,.65,h)) * smoothstep(0.0,.3,v);
    if (uSize.x < 520.0) underCopy = smoothstep(.23,.55,v);
    float strength = 1.0 - .65 * underCopy;

    // The cold face reflects a strip of this scene's sky. Move its narrow
    // highlight and the darker return with the normals, even on slow passes.
    vec2 skyUV = vec2(.5 + p.x/uImageSize.x, .23 - p.y/uImageSize.y*.36)
               - lean*1.4 - slope*.66;
    vec3 sky = texture(uScene, clamp(skyUV, vec2(.002), vec2(.998))).rgb;
    vec3 daylight = mix(vec3(.89,.95,1.0), sky, .48);
    float band = dot(delta, vec2(.89,.46)) + 105.0 * dot(slope,light);
    float along = dot(delta, vec2(-.46,.89));
    float beam = exp(-band*band/1650.0 - along*along/41000.0);
    float reflectance = uPower * (.095 * beam + .046 * exp(-dist2/42000.0));
    glass += strength * (daylight * reflectance +
             daylight * (.41 * dot(slope,light) + .23 * dot(wake,wake)));
    // The bevel should catch light before the pointer crosses its edge.
    // A second, weaker return gives the rim a visible thickness.
    float rim = 1.0 - smoothstep(.65, 1.85, inside);
    float spec = pow(abs(shine), 4.0);
    float hot = uPower * exp(-dist2/26100.0);
    float nearRim = exp(-abs(inside-4.8)*.82);
    glass += daylight * meniscus * (.085 + .28*hot);
    glass += daylight * bevel * (.095 + .26*max(shine,0.0) + .44*hot);
    glass += rim * (.23 + spec*.61 + .78*hot);
    glass += nearRim * daylight * (.064 + .33*hot);
    glass -= vec3(.11) * hot * exp(-abs(inside-13.0)*.27);
    float alpha = smoothstep(0.0, 1.0, inside);
    return vec4(glass * alpha, alpha);
}

void main() {
    vec2 here = FlutterFragCoord().xy;
    vec2 p = here - uSize * 0.5;
    vec2 d = abs(p) - uSize * 0.5 + uRadius;
    float inside = uRadius - length(max(d, vec2(0.0))) - min(max(d.x, d.y), 0.0);
    inside = max(0.0, inside);
    vec2 normal = sign(p) * normalize(max(d, vec2(0.001)));
    // Bend the landscape around the circular lip of the scene dial.
    if (uLens > 0.5) {
        float edge = exp(-inside / 4.4);
        vec2 uv = uOrigin + uSize * 0.5 + p * 0.84 - normal * edge * 39.0;
        vec3 sky = sampleScene(uv);
        float glint = pow(abs(dot(normal, vec2(-0.62,-0.785))), 4.0);
        float rim = 1.0 - smoothstep(0.65, 1.65, inside);
        vec3 glass = mix(uInk, sky, 0.36 + edge * 0.51);
        glass += vec3(0.15,0.16,0.18) * pow(1.0 - here.y / uSize.y, 2.0);
        glass += edge * (0.10 + 0.24 * glint) + rim * (0.25 + 0.50 * glint);
        float a = smoothstep(0.0, 1.0, inside);
        fragColor = vec4(glass * a, a);
    } else {
        fragColor = panel(here, p, normal, inside);
    }
    fragColor *= uOpacity;
}
