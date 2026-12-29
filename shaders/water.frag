#include <flutter/runtime_effect.glsl>
precision highp float;
#include "water_surface.glsl"

uniform vec2 uOrigin;
uniform vec2 uSize;
uniform float uShore;
uniform float uScene;
uniform float uTime;
uniform vec2 uPointer;
uniform float uEnergy;
uniform float uOpacity;
uniform sampler2D uPhoto;
out vec4 fragColor;

void main() {
    vec2 pixel = FlutterFragCoord().xy;
    vec2 uv = (pixel-uOrigin)/uSize;
    float mask = waterMask(uv,uShore,uScene);
    vec3 wave = rippleField(uv,uShore,uTime);
    vec2 delta = (pixel-uPointer)*vec2(.7,1.32);
    float radius = length(delta);
    float pulse = exp(-radius*radius/16200.0) * (.15 + .85*uEnergy);
    float wake = pulse * sin(radius*.129-uTime*7.1) * smoothstep(0.0,12.0,radius);
    vec2 slope = wave.xy + delta/max(1.0,radius)*wake*1.9;
    float depth = max(0.0,uv.y-uShore);
    vec2 drift = slope*vec2(.003,.007);
    vec2 waterUV = uv+drift;
    waterUV.y = max(uShore,waterUV.y);
    vec3 surface = texture(uPhoto,clamp(waterUV,vec2(.001),vec2(.999))).rgb;
    // Break the reflected skyline into bands according to the wave slope.
    vec2 mirrored = vec2(uv.x, uShore-depth*1.14) + drift*vec2(2.8,6.4);
    vec3 sky = texture(uPhoto,clamp(mirrored,vec2(.001),vec2(.999))).rgb;
    float strength = .12 + .18*wave.z;
    if (abs(uScene-1.0)<.5) strength *= .62;
    vec3 color = mix(surface,sky*.87,strength);
    float glint = pow(max(0.0,wave.z),9.0);
    color += (.055 + .27*sky)*glint + vec3(.14,.20,.24)*max(wake,0.0);
    // Include the dry shore in this pass so the entire bottom strip blends
    // exactly once, even where the canyon bank cuts into the water.
    vec3 photo = texture(uPhoto,clamp(uv,vec2(.001),vec2(.999))).rgb;
    fragColor = vec4(mix(photo,clamp(color,0.0,1.0),mask)*uOpacity,uOpacity);
}
