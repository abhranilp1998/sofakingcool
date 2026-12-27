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
uniform vec2 uTrail;
uniform float uPhase;
uniform float uSwell;
uniform vec3 uInk;
uniform vec3 uWater;
uniform sampler2D uScene;
out vec4 fragColor;

vec3 sampleScene(vec2 p) {
    vec2 uv = (p - uImageOrigin) / uImageSize;
    return texture(uScene, clamp(uv, vec2(0.001), vec2(0.999))).rgb;
}

vec4 panel(vec2 here, vec2 p, vec2 normal, float inside) {
    float bevel = exp(-inside / 11.0);

    // Project the tilted plane just as Flutter does, keeping highlights under the pointer.
    vec2 s = sin(uAngle), c = cos(uAngle);
    float z = s.x * p.y - c.x * s.y * p.x;
    vec2 screen = vec2(c.y * p.x, c.x * p.y + s.x * s.y * p.x) / (1.0 + 0.0008 * z) + uSize * 0.5;
    vec2 delta = screen - uPointer;
    float distanceToPointer = length(delta);
    // The surface lags the cursor. A moving source stretches the wave fronts
    // along its path, then the last few crests travel outwards and dissipate.
    vec2 wake = screen - uTrail;
    vec2 flow = uPointer - uTrail;
    vec2 axis = flow / max(1.0, length(flow));
    vec2 radial = wake - axis * dot(wake,axis) * min(length(flow) / 380.0,0.43);
    float radius = length(radial);
    vec2 outward = radial / max(1.0, radius);
    float envelope = uSwell * exp(-radius*radius/28000.0) * smoothstep(0.0,28.0,radius);
    float wave = radius * 0.079 - uPhase;
    float slope = envelope * (sin(wave) + 0.22*sin(1.6*radius*0.079 - 2.0*uPhase));
    float crest = envelope * pow(max(0.0,cos(wave)), 5.0);
    float lens = uPower * exp(-dot(delta,delta) / 10800.0);
    float caustic = uPower * exp(-abs(distanceToPointer - 54.0 - 7.0*slope) / 9.0);
    float sweep = dot(normalize(delta + vec2(0.001)),normalize(vec2(-0.58, -0.83)));
    vec2 light = normalize(vec2(-0.58, -0.83) + vec2(uAngle.y, -uAngle.x)*4.0);
    float shine = dot(normal, light);

    // The perimeter bends much more strongly than the flat center. Offsetting
    // the red and blue samples a little lets the edge split reflected light.
    float meniscus = exp(-abs(inside - 8.0) * 0.24);
    vec2 at = screen + uOrigin - 0.045 * p - normal * (bevel * 54.0 + meniscus * 9.0);
    at -= delta * (lens * 0.65 + caustic * 0.23) + vec2(uAngle.y, -uAngle.x) * 205.0;
    at += outward * slope * 25.0 - flow * lens * .12;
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
    vec2 split = normal * bevel * 7.0 + outward * slope * 3.0;
    vec3 edge = vec3(sampleScene(at+split).r, sampleScene(at).g, sampleScene(at-split).b);
    float reflection = smoothstep(0.3, 0.95, h) * 0.14 + clearArea * .19;
    vec3 tint = mix(uInk*1.35 + .018, uInk*.54,v);
    vec3 glass = mix(tint, albedo, 0.345 + reflection + lens * 0.053);
    glass += (vec3(.085) + .31*uInk) * pow(1.0-v, 2.0);
    glass = mix(glass,edge,0.90 * bevel + crest * 0.10);
    float underCopy = (1.0 - smoothstep(0.4,0.65,h)) * smoothstep(0.0,0.3,v);
    if (uSize.x < 520.0) underCopy = smoothstep(0.23,0.55,v);
    float strength = 1.0 - 0.57 * underCopy;
    float glint = 0.25 + 0.75 * abs(dot(light, outward));
    glass += strength * glint * (vec3(.22,.38,.51) * crest + vec3(.05,.08,.13) * slope);
    glass += vec3(.30,.53,.84) * meniscus * (0.12 + 0.21*lens + 0.23*crest);
    glass += strength * vec3(0.65,0.86,1.0) * (lens * 0.14 + 0.14*uPower*exp(-dot(delta,delta)/360.0));
    glass += strength * caustic * pow(abs(sweep),3.0) * vec3(0.15, 0.19, 0.24);
    glass += vec3(0.8,0.92,1.0) * bevel * (0.085 + 0.19 * max(shine,0.0) + 0.32*lens);
    float rim = 1.0 - smoothstep(0.7, 1.9, inside);
    float spec = pow(abs(shine), 4.0);
    glass += rim * (0.22 + spec * 0.7 + lens * 0.62);
    glass += vec3(0.45,0.67,1.0) * exp(-abs(inside-4.2)*1.25) * (0.04 + spec*0.20);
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
    // A shallow, rounded lens for the scene rail. Bend the landscape back
    // over the lip and catch the skylight around both ends.
    if (uSize.y < 64.0) {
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
}
