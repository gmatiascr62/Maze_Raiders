class_name WeatherView
extends CanvasLayer
## Partículas de la ambientación (nieve, arena, luciérnagas…) sobre toda la pantalla.

const LIFETIME := 7.0


func setup(style: EnvironmentStyle) -> void:
	var area := get_viewport().get_visible_rect().size
	var dot := GradientTexture2D.new()
	dot.width = 16
	dot.height = 16
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.gradient = Gradient.new()
	dot.gradient.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	dot.gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var particles := CPUParticles2D.new()
	particles.texture = dot
	particles.amount = style.particle_count
	particles.lifetime = LIFETIME
	particles.preprocess = LIFETIME
	particles.color = style.particle_color
	particles.color_ramp = fade
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = area * 0.65
	# Nacen corridas contra el viento, para cubrir la pantalla en su recorrido.
	particles.position = area * 0.5 - style.particle_velocity * LIFETIME * 0.5
	particles.direction = style.particle_velocity.normalized()
	particles.spread = 18.0
	particles.gravity = Vector2.ZERO
	particles.initial_velocity_min = style.particle_velocity.length() * 0.6
	particles.initial_velocity_max = style.particle_velocity.length() * 1.4
	particles.scale_amount_min = style.particle_size / 16.0 * 0.6
	particles.scale_amount_max = style.particle_size / 16.0 * 1.5
	add_child(particles)
