#include <flutter/runtime_effect.glsl>
precision highp float;
#include "water_surface.glsl"

uniform vec2 uSize;
uniform vec2 uOrbit;
uniform vec2 uLight;
uniform float uPixel;
uniform vec2 uFlow;
uniform float uEnergy;
uniform vec2 uImageOffset;
uniform vec2 uImageSize;
uniform float uTime;
uniform float uShore;
uniform float uMirrorBase;
uniform float uMirrorScale;
uniform vec4 uForm;
uniform vec4 uScaleX;
uniform vec4 uScaleY;
uniform sampler2D uLake;
uniform sampler2D uAurora;
uniform sampler2D uCanyon;
uniform sampler2D uHarbour;
out vec4 fragColor;

const float tube = 0.176;
const float majorRadius = 0.532;
const float twistRadius = 0.277;

mat2 turn(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, s, -s, c);
}

// Implicit (2,3) torus knot. A meridian cuts through two opposing strands.
// They rotate by 3/2 of the azimuth. Computing the squared projection with
// the triple-angle identity avoids a branch cut where the strands exchange.
float trefoil(vec3 p) {
    float rho = max(length(p.xy), 0.0001);
    vec2 u = p.xy / rho;
    vec2 phase = u * (4.0 * u * u - 3.0) * vec2(1.0, -1.0);
    vec2 q = vec2(rho - majorRadius, p.z);
    float q2 = dot(q,q);
    vec2 twice = vec2(q.x*q.x - q.y*q.y, 2.0*q.x*q.y);
    float along = sqrt(max(0.0, 0.5 * (q2 + dot(twice,phase))));
    // Refine the closest point along the winding. A slice at a fixed
    // azimuth alone pinches the inside bends, especially near the axis.
    vec2 axis = vec2(q.x*(1.0+phase.x) + q.y*phase.y,
                     q.y*(1.0-phase.x) + q.x*phase.y);
    axis *= 0.5 * twistRadius / max(0.0001,along);
    float slope = 1.5 * (q.y*axis.x - q.x*axis.y);
    float curve = rho * (majorRadius+axis.x) + 2.25*twistRadius*along;
    float stepAngle = clamp(slope / max(0.01,curve), -0.94, 0.94);
    // Taylor polynomials keep the ray loop free from trigonometric calls.
    float x = 1.5 * stepAngle;
    float x2 = x*x;
    float c = 1.0 - x2 * (0.5 - x2 * (0.04166667 - x2 / 720.0));
    float s = x * (1.0 - x2 * (0.16666667 - x2 / 120.0));
    vec2 strand = vec2(c*axis.x - s*axis.y, s*axis.x + c*axis.y);
    float a2 = stepAngle*stepAngle;
    float across = rho * (majorRadius + strand.x) * a2 * (1.0-a2/12.0);
    vec2 offset = q-strand;
    float distance3D = sqrt(dot(offset,offset) + across);
    // Both strands are equally near on the bisector. Extend the distance
    // through that region rather than leaving a constant-distance sheet
    // that becomes a thin visible fin when another volume is blended in.
    float bisector = sqrt(twistRadius*twistRadius + .72*q2);
    float dist = mix(bisector, distance3D, smoothstep(0.0,.094,along));
    dist = max(dist, length(p) - (majorRadius + twistRadius));
    // A slow wave travels around the actual tube. The radius varies on
    // both faces, so the silhouette and the path through the glass agree.
    float tide = dot(phase,uFlow) + 0.55 * dot(p.xy,vec2(uFlow.y,-uFlow.x));
    float swell = (0.008 + 0.009*uEnergy) * tide;
    return (dist - tube - swell) * 0.79;
}

// A continuous band swept up and down twice around a horizontal circle.
// Viewed from the front its two lobes cross at different depths.
float ribbon(vec3 p) {
    p.xy = mat2(.785, .619, -.619, .785) * p.xy;
    float r = max(.0001, length(p.xz));
    vec2 u = p.xz / max(.31,r);
    float wave = 2.0*u.x*u.y;
    float width = .166 + .034*u.y + .014*dot(u,uFlow);
    vec2 section = vec2((r-.691)*1.19, (p.y-.372*wave)*.79);
    return (length(section) - width) * .67;
}

// Ellipsoid distance, corrected by the gradient so that the grazing rays
// converge at the ends of the flattened stones as well as on their crowns.
float pebble(vec3 p, vec3 radii) {
    vec3 q = p/radii;
    float k = length(q);
    float gradient = length(q/radii) / max(.0001,k);
    // The gradient correction gets steep near the ends of a very flat
    // ellipsoid. Ease it towards a conservative bound while the glass joins.
    float bound = mix(1.0/radii.y, gradient, .25+.75*uForm.z);
    return (k-1.0) / max(1.0, bound);
}

float merge(float a, float b, float radius) {
    float h = max(0.0, radius-abs(a-b))/radius;
    return min(a,b) - .25*radius*h*h;
}

float cairn(vec3 p) {
    p.xy = mat2(.445, .896, -.896, .445) * p.xy;
    p.y += .057*p.x*p.z + .035*(p.x*p.x-p.z*p.z);
    vec3 bottom = p - vec3(.02,-.496,.018);
    vec3 middle = p - vec3(-.104,.018,-.03);
    vec3 top = p - vec3(.093,.517,.045);
    bottom.y -= .071*bottom.x;
    middle.y += .119*middle.x;
    top.y -= .14*top.x;
    middle.xz = mat2(.78,.626,-.626,.78)*middle.xz;
    float a = pebble(bottom,vec3(.794,.193,.535));
    float b = pebble(middle,vec3(.663,.209,.474));
    float c = pebble(top,vec3(.403,.208,.345));
    float radius = .004 + .27*(1.0-uForm.z);
    return .79*merge(merge(a,b,radius),c,radius);
}

float ring(vec3 p, vec3 axis, float radius, float thickness) {
    float h = dot(p,axis);
    return length(vec2(length(p-axis*h)-radius,h))-thickness;
}

// Two tilted meridians round a droplet. The inner and outer circles are
// separated in space so their edges move past each other as the viewer turns.
float armillary(vec3 p) {
    float a = ring(p, vec3(.353, .312, .882), .816, .108);
    float b = ring(p, vec3(-.836, .281, .471), .551, .092);
    float radius = .004 + .27*(1.0-uForm.w);
    return .87*merge(merge(a,b,radius),length(p)-.303,radius);
}

// A far-away lobe should pull gently on the glass. Limiting the exterior
// distance prevents the opposite side of a bend from cutting through it.
float influence(float d, float weight) {
    return weight * d / (1.0 + 7.0*(1.0-weight)*max(d,0.0));
}

float field(vec3 p) {
    // Evaluate only the contributing volumes. A small pressure term keeps
    // the liquid connected while apertures open and individual lobes divide.
    float d = 0.0;
    if (uForm.x > 0.0) d += influence(trefoil(p), uForm.x);
    if (uForm.y > 0.0) d += influence(ribbon(p), uForm.y);
    if (uForm.z > 0.0) d += influence(cairn(p), uForm.z);
    if (uForm.w > 0.0) d += influence(armillary(p), uForm.w);
    float tide = dot(p.xy, uFlow)*(1.0 - 2.1*p.z*p.z) + p.z*dot(p.xy,uFlow.yx);
    d -= (1.0-uForm.x)*(.013+.014*uEnergy)*tide;
    float melt = clamp(2.0*(1.0-dot(uForm,uForm)),0.0,1.0);
    // Round the joining surface so the narrow channels between the source
    // and destination close into droplets without a visible second shell.
    float core = .76*(length(p)-.695);
    return mix(d - .046*melt, core, .59*melt*melt);
}

vec3 surfaceNormal(vec3 p) {
    vec2 h = vec2(0.0018,0.0);
    vec3 gradient = vec3(
        field(p+h.xyy) - field(p-h.xyy),
        field(p+h.yxy) - field(p-h.yxy),
        field(p+h.yyx) - field(p-h.yyx));
    // Two smaller crossing waves disturb the reflections and transmitted
    // light without adding a trigonometric calculation to each ray step.
    vec3 a = vec3(0.77,0.39,0.50);
    vec3 b = vec3(-0.29,0.81,0.51);
    vec2 waves = vec2(dot(p,a)*9.4,dot(p,b)*13.0);
    vec2 drift = cos(waves)*uFlow.x + sin(waves)*vec2(uFlow.y,-uFlow.y);
    vec3 ripple = a*drift.x + b*drift.y*.65;
    return normalize(normalize(gradient) + ripple * (.025 + uEnergy*.045));
}

// The backdrop is a plane in camera space. The Glass and Knot painters use
// the same logical pixels, including BoxFit.cover cropping and page scroll.
const float eyeDepth = 5.4;
const float halfView = 1.035;
const float water = 1.333;

vec2 crop(vec2 uv, vec2 scale, bool project) {
    if (!project) return uv;
    // Mirror only after mapping into this landscape's crop.
    return 1.0-abs(mod(.5+(uv-.5)*scale,2.0)-1.0);
}

vec3 environment(vec2 uv, bool project) {
    vec3 sky = vec3(0.0);
    if (uForm.x > 0.0) sky += uForm.x*texture(uLake,crop(uv,vec2(uScaleX.x,uScaleY.x),project)).rgb;
    if (uForm.y > 0.0) sky += uForm.y*texture(uAurora,crop(uv,vec2(uScaleX.y,uScaleY.y),project)).rgb;
    if (uForm.z > 0.0) sky += uForm.z*texture(uCanyon,crop(uv,vec2(uScaleX.z,uScaleY.z),project)).rgb;
    if (uForm.w > 0.0) sky += uForm.w*texture(uHarbour,crop(uv,vec2(uScaleX.w,uScaleY.w),project)).rgb;
    return sky;
}

vec3 sceneAt(vec2 pixel) {
    return environment(pixel/uImageSize,true);
}

vec3 reflectedSky(vec3 dir) {
    return environment(vec2(.5 + .49*dir.x, .52 - .46*dir.y),false);
}

float shoreline(vec2 uv) {
    return mix(waterMask(uv,uShore,0.0),waterMask(uv,uShore,2.0),uForm.z);
}

vec3 landscape(vec3 exitPoint, vec3 direction, vec3 incident, vec2 pixel) {
    float depth = clamp(0.75*uImageSize.y/uSize.y,1.75,3.5);
    // Project both paths onto the photograph. With no bend the two hits
    // coincide, leaving the original screen coordinate exactly unchanged.
    vec2 hit = exitPoint.xy + direction.xy *
               ((exitPoint.z + depth)/max(-direction.z,0.18));
    vec2 straight = incident.xy * ((eyeDepth+depth)/(-incident.z));
    vec2 scale = vec2(1.0,-1.0)*uSize*(0.5/halfView)*eyeDepth/(eyeDepth+depth);
    vec2 bend = (hit - straight)*scale;
    vec2 at = pixel + bend;
    vec2 photo = at / uImageSize;
    if (uShore > 0.0 && photo.y > uShore) {
        vec3 ripples = rippleField(photo,uShore,uTime);
        at += shoreline(photo) * ripples.xy * vec2(.003,.007)*uImageSize;
    }
    // A small spread on the already bent path keeps dispersion at the edges.
    // Filter across the elongated pixel footprint. Fine details such as lit
    // windows on the far bank otherwise glitter when the tube turns.
    vec2 spread = bend * 0.023 / (1.0 + length(bend)/230.0);
    vec2 across = vec2(-spread.y,spread.x)*.44;
    vec3 transmitted = sceneAt(at) * .24;
    transmitted += (sceneAt(at+across)+sceneAt(at-across)) * .14;
    transmitted += sceneAt(at-spread) * vec3(.24,.16,.08);
    transmitted += sceneAt(at+spread) * vec3(.08,.16,.24);
    transmitted += (sceneAt(at+spread*1.85)+sceneAt(at-spread*1.85)) * .08;
    return mix(reflectedSky(direction),transmitted,smoothstep(0.16,0.46,-direction.z));
}

float strip(vec3 d, vec3 axis, float width) {
    float dist = dot(d,axis) / width;
    return exp(-dist * dist);
}

// Travel inside the liquid until the next interface. The entry point is
// already on the surface so begin a short distance along the transmitted ray.
float crossTube(vec3 entry, vec3 dir, float start) {
    float lengthInside = start;
    for (int j = 0; j < 8; ++j) {
        lengthInside -= field(entry + dir*lengthInside) * 1.08;
    }
    return lengthInside;
}

vec3 crystal(vec3 p, vec3 n, vec3 ray, vec3 localPoint, vec3 localRay,
             mat3 worldToObject, vec2 pixel) {
    float facing = clamp(dot(-ray,n),0.0,1.0);
    vec3 r = reflect(ray,n);
    vec3 enter = refract(localRay,worldToObject*n,1.0/water);
    float path = crossTube(localPoint,enter,0.065);
    vec3 back = localPoint + enter*path;
    vec3 inner = -surfaceNormal(back);
    vec3 exitDir = refract(enter,inner,water);
    // A steep internal hit can reflect back through the tube. Follow one
    // bounce to the next interface rather than looking through the front.
    if (dot(exitDir,exitDir) < 0.1) {
        enter = reflect(enter,inner);
        float next = crossTube(back,enter,0.024);
        path += next;
        back += enter*next;
        inner = -surfaceNormal(back);
        exitDir = refract(enter,inner,water);
        if (dot(exitDir,exitDir) < 0.1) exitDir = reflect(enter,inner);
    }
    vec3 outRay = exitDir*worldToObject;
    vec3 transmitted = landscape(back*worldToObject,outRay,ray,pixel);
    vec3 reflected = reflectedSky(r);

    // Clear water reflects about 2% at normal incidence. Most of the front
    // face stays transparent, while the steep edges catch the landscape.
    float fresnel = 0.0204 + 0.9796 * pow(1.0-facing,5.0);
    float backFresnel = 0.0204 + 0.9796 * pow(1.0-clamp(-dot(inner,exitDir),0.0,1.0),5.0);
    vec3 absorption = exp(-vec3(0.122,0.042,0.018)*path);
    vec3 color = transmitted * absorption;
    color = mix(color,reflectedSky(reflect(enter,inner)*worldToObject),backFresnel*.82);
    color = mix(color,reflected,fresnel);
    color *= 0.88 + 0.21 * smoothstep(-0.56,0.48,p.z);

    // Broad, neutral reflections with fine, bright crests. Their hues come
    // from the chosen landscape, so the water can catch warm and cool light.
    vec3 top = normalize(vec3(-0.17,0.81,-0.56) + vec3(uLight,0.0)*0.16);
    float sky = smoothstep(.12,.75,r.y);
    float white = strip(r,top,.044) * sky;
    float silk = strip(r,top,.28) * sky;
    float side = strip(r,normalize(vec3(-.57,-.32,.76)),.077) * smoothstep(.0,.8,-r.x);
    float base = strip(r,normalize(vec3(.33,.82,.46)),.064) * smoothstep(.1,.78,-r.y);
    vec3 sheen = mix(vec3(0.94,0.98,1.0),reflected,.27);
    color += sheen * (1.12*white + .17*silk + .44*side + .55*base);
    vec3 lightDir = normalize(vec3(-.55,.85,.65) + vec3(uLight,0.0)*.54);
    vec3 sparkle = normalize(vec3(uLight*1.6-p.xy*.6,1.7)-ray);
    float shine = max(dot(n,sparkle),0.0);
    color += vec3(.94,.98,1.0)*(.045*pow(shine,20.0)+.82*pow(shine,280.0));
    float rim = pow(1.0-facing,2.6);
    color += vec3(.81,.94,1.0) * (.94*rim + .31*exp(-abs(facing-.32)*34.0));
    float lower = strip(r,normalize(vec3(.35,-.86,.38)),.052) * smoothstep(.15,.68,-r.z);
    color += sheen * (.46*lower + .15*pow(1.0-abs(dot(n,lightDir)),9.0));
    // Keep a little optical separation between crossing strands.
    float gap = field(localPoint+worldToObject*(n*.14+lightDir*.15));
    color *= mix(.65,1.0,smoothstep(-.035,.115,gap));
    return color;
}

void main() {
    vec2 pixel = FlutterFragCoord().xy;
    float visibility = 1.0;
    if (uMirrorBase > 0.0) {
        // The mirrored camera is compressed into the apparent water plane.
        vec2 waterUV = vec2((pixel.x+uImageOffset.x)/uImageSize.x,
                            uMirrorBase - uMirrorScale * pixel.y/uImageSize.y);
        vec3 wave = rippleField(waterUV,uShore,uTime);
        float distanceFromObject = 1.0 - clamp(pixel.y/uSize.y,0.0,1.0);
        float distortion = .47+distanceFromObject;
        pixel += wave.xy * uSize * vec2(.078,.041)*distortion;
        visibility = shoreline(waterUV) *
                     (.52+.42*wave.z)*(1.0-.40*distanceFromObject);
    }
    vec2 uv = 2.0*pixel/uSize - 1.0;
    uv.y = -uv.y;
    vec3 eye = vec3(0.0,0.0,eyeDepth);
    vec3 ray = normalize(vec3(uv*halfView,-eyeDepth));
    mat2 yaw = turn(uOrbit.x), pitch = turn(uOrbit.y);
    mat2 roll = turn(-1.11);
    mat3 orientation = mat3(
        vec3(yaw[0].x,0.0,yaw[0].y),vec3(0.0,1.0,0.0),vec3(yaw[1].x,0.0,yaw[1].y))
        * mat3(vec3(1.0,0.0,0.0),vec3(0.0,pitch[0]),vec3(0.0,pitch[1]));
    mat3 local = mat3(vec3(roll[0],0.0),vec3(roll[1],0.0),vec3(0.0,0.0,1.0)) * orientation;
    vec3 origin = local * eye;
    vec3 dir = local * ray;

    float t = 4.38;
    float nearest = 1.0;
    float best = t;
    // Bounded walk from the front to the back of the object's bounding box.
    for (int i = 0; i < 46; ++i) {
        if (t < 6.42 && nearest > 0.0005) {
            float d = field(origin + dir*t);
            if (d < nearest) {
                nearest = d;
                best = t;
            }
            t += max(0.0006,d);
        }
    }
    vec4 result = vec4(0.0);
    if (nearest < uPixel) {
        vec3 point = origin + best*dir;
        vec3 normal = surfaceNormal(point) * local;
        vec3 color = crystal(eye + ray*best,normal,ray,point,dir,local, uImageOffset + pixel);
        // Let the underlying panel and its moving ripples pass through the
        // front. Preserve the strength of the reflective rim and highlights.
        float facing = clamp(-dot(normal,ray),0.0,1.0);
        float spec = smoothstep(.72,1.15,max(color.r,max(color.g,color.b)));
        float alpha = (1.0 - smoothstep(0.0005,uPixel,nearest)) *
                      (1.0 - .39*smoothstep(.38,.96,facing)*(1.0-spec));
        if (uMirrorBase>0.0) {
            color *= 1.19;
            alpha = 1.0 - smoothstep(0.0005,uPixel,nearest);
        }
        result = vec4(clamp(color,0.0,1.0)*alpha,alpha);
    }
    fragColor = result * visibility;
}
