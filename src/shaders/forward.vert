precision highp float;

layout (location = 0) in vec2 a_ray_origin;
layout (location = 1) in vec2 a_ray_direction;
layout (location = 2) in float a_wavelength;
layout (location = 3) in float a_throughput;
layout (location = 4) in uint a_alive;
layout (location = 5) in uint a_num_paths;

out vec2 tf_ray_origin;
out vec2 tf_ray_direction;
out float tf_wavelength;
out float tf_throughput;
flat out uint tf_alive;
flat out uint tf_num_paths;

out vec2 tf_segment_start;
out vec2 tf_segment_end;
out vec3 tf_color;

uniform uint u_segment_index;
uniform uint u_global_segment_index;

// TODO: we probably need a u_target_invocations, which we can use as a signal to
// not spawn new paths when gl_VertexID >= u_target_invocations, and we can set
// u_target_invocations to 0 when stopping completely


void main()
{
    gl_Position = vec4(0.0, 0.0, 0.0, 1.0);

    uint rng_state = hash(uint(gl_VertexID)) ^ hash(u_global_segment_index);
    
    vec2 origin;
    vec2 direction;
    if (u_segment_index == 0u)
    {
        origin = vec2(0.8, 0.5);
        float angle = 2.0 * PI * random(rng_state);
        angle = 1.15 * PI;
        direction = vec2(cos(angle), sin(angle));
        tf_wavelength = 380.0 + random(rng_state) * 400.0;
        tf_throughput = 1.0;
        tf_alive = 1u;
        if (u_global_segment_index == 0u)
        {
            tf_num_paths = 0u;
        }
        else
        {
            tf_num_paths = a_num_paths;
        }
    }
    else if (a_alive == 1u)
    {
        origin = a_ray_origin;
        direction = a_ray_direction;
        tf_wavelength = a_wavelength;
        tf_throughput = a_throughput;
        tf_alive = 1u;
        tf_num_paths = a_num_paths;
    }
    else
    {
        tf_ray_origin = vec2(0.0);
        tf_ray_direction = vec2(0.0);
        tf_wavelength = 0.0;
        tf_throughput = 0.0;
        tf_alive = 0u;
        tf_num_paths = a_num_paths;
        tf_segment_start = vec2(0.0);
        tf_segment_end = vec2(0.0);
        tf_color = vec3(0.0);
        return;
    }
    
    tf_segment_start = origin;
    tf_color = xyz_to_rgb(tf_throughput * cie_1931_cmf_xyz(tf_wavelength)); // FIXME

    float t;
    vec2 local;
    uint geometry_type;
    uint geometry_index;
    uint volume_mask;
    bool is_hit = intersect(origin, direction, t, local, geometry_type, geometry_index, volume_mask);
    if (is_hit)
    {
        Hit hit = get_hit(origin, direction, t, local, geometry_type, geometry_index);
        if (hit.surface_id != INVALID_ID)
        {
            Surface surface = surfaces[hit.surface_id];

            float pdf;
            bool is_delta;
            evaluate_surface(hit, surface, origin, direction, tf_wavelength, tf_throughput, pdf, is_delta, rng_state);
        }
        else
        {
            vec2 inside_normal = dot(direction, hit.normal) >= 0.0 ? hit.normal : -hit.normal;
            origin = offset_position_along_normal(hit.position, inside_normal);
        }

        tf_ray_origin = origin;
        tf_ray_direction = direction;
        tf_segment_end = vec2(hit.position);

        if (u_segment_index == 31u)
        {
            tf_alive = 0u;
            tf_num_paths = a_num_paths + 1u;
        }
    }
    else
    {
        tf_ray_origin = origin;
        tf_ray_direction = vec2(0.0, 0.0);
        // TODO: clip to visible view
        tf_segment_end = vec2(origin + direction * 10.0);
        tf_alive = 0u;
        tf_num_paths = a_num_paths + 1u;
    }
}
