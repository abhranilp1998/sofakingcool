// Photo coordinates keep the shoreline fixed when the window is resized.
float waterMask(vec2 uv, float shore, float scene) {
    float mask = smoothstep(shore,shore+.009,uv.y);
    if (abs(scene-2.0) < .5) {
        // The curved banks on the canyon plate are stationary sandstone.
        float left = .596 - .062*smoothstep(.04,.77,uv.x);
        float bank = .784 - .064*smoothstep(.532,.625,uv.y)
                   + .32*smoothstep(.622,.726,uv.y);
        mask *= smoothstep(left,left+.012,uv.y) * (1.0-smoothstep(bank-.014,bank,uv.x));
    }
    return mask;
}

// Short wavelets in the distance give way to broader crests at the camera.
// All three shaders use the same water clock and coordinates.
vec3 rippleField(vec2 uv, float shore, float t) {
    float depth = max(0.0,(uv.y-shore)/(1.0-shore));
    float y = sqrt(depth+.038);
    float broad = sin(y*87.0 + uv.x*15.0 + t*1.34 + sin(uv.x*25.0-t*.55));
    float crossWind = sin(uv.x*42.0 - t*.75 + 1.1*broad);
    float medium = sin(y*186.0 + 1.5*crossWind - t*2.2 + uv.x*26.0);
    float fine = sin(y*437.0 + uv.x*81.0 + 1.7*medium + t*2.7);
    vec2 slope = vec2(crossWind*.63+.25*fine, broad+.65*medium+.23*fine);
    return vec3(slope*(.19+depth*.81), .5 + .5*medium*fine);
}
