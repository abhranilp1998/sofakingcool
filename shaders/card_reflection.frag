#include <flutter/runtime_effect.glsl>
precision highp float;
#include "water_surface.glsl"

uniform vec4 uPhoto;
uniform float uShore;
uniform float uScene;
uniform float uTime;
uniform float uAxis;
uniform float uScale;
uniform vec2 uSize;
uniform float uRadius;
uniform vec3 uRowX;
uniform vec3 uRowY;
uniform vec3 uRowW;
uniform vec4 uType;
uniform vec3 uInk;
uniform float uOpacity;
uniform float uCopy;
uniform vec2 uPointer;
uniform sampler2D uLandscape;
uniform sampler2D uPrint;
out vec4 fragColor;

void main() {
    vec2 pixel = FlutterFragCoord().xy;
    vec2 photo = (pixel - uPhoto.xy) / uPhoto.zw;
    float mask = waterMask(photo, uShore, uScene);
    vec3 wave = rippleField(photo, uShore, uTime);
    vec2 delta = (pixel - uPointer) * vec2(.7, 1.32);
    float radius = length(delta);
    float wake = exp(-radius*radius/16200.0) * sin(radius*.129-uTime*7.1);
    vec2 water = wave.xy + delta / max(1.0, radius) * wake * .64;
    float distanceDown = (pixel.y - uAxis) / (uSize.y * uScale);

    // Reflect each water sample back into the tilted pane. The near lip
    // holds its shape while the far edge dissolves into broken wavelets.
    vec2 source = vec2(pixel.x, uAxis - (pixel.y-uAxis)/uScale);
    float spread = .48 + max(distanceDown, 0.0);
    source += water * vec2(23.0, 17.0) * spread;
    vec3 screen = vec3(source, 1.0);
    vec2 at = vec2(dot(uRowX,screen), dot(uRowY,screen)) / dot(uRowW,screen);
    vec2 p = at - uSize*.5;
    vec2 d = abs(p) - uSize*.5 + uRadius;
    float inside = uRadius - length(max(d,vec2(0.0))) - min(max(d.x,d.y),0.0);
    float coverage = smoothstep(-1.6, 2.0, inside);
    float rim = exp(-abs(inside-2.0)*.29);
    float bevel = exp(-abs(inside-8.0)*.13);
    vec2 normal = sign(p) * normalize(max(d,vec2(.001)));
    vec2 refracted = (source - .045*p - normal*bevel*48.0 - uPhoto.xy)/uPhoto.zw;
    vec3 backdrop = texture(uLandscape,clamp(refracted,vec2(.001),vec2(.999))).rgb;
    vec3 color = mix(uInk, backdrop, .43 + .31*bevel);
    color += vec3(.07,.085,.12) + (vec3(.74,.84,1.0) + backdrop*.33) *
             (.87*rim + .19*bevel);

    vec2 uv = (at - uType.xy) / uType.zw;
    vec2 blur = vec2(1.3, 2.4) * (.5 + max(distanceDown,0.0)) / uType.zw;
    vec4 face = .5 * texture(uPrint, uv)
              + .25 * texture(uPrint, uv + blur)
              + .25 * texture(uPrint, uv - blur);
    float onFace = step(0.0, min(uv.x,uv.y)) * step(max(uv.x,uv.y),1.0);
    face *= onFace * mix(uCopy,1.0,smoothstep(.66,.80,uv.y));
    color = color*(1.0 - face.a) + face.rgb;

    float fade = 1.0 - smoothstep(.24,1.04,distanceDown);
    float alpha = coverage * mask * uOpacity * fade * (.35 + .32*wave.z);
    fragColor = vec4(clamp(color,0.0,1.0)*alpha,alpha);
}
