class_name AreaFinds
## Models for the finds that only turn up out at the islands and dive spots
## (F.KINDS after the dock jobs): beach shells and drift, the garrison's
## leavings, the Calloway's stores, the galleon's treasure, the deep stuff.
## Each sits on its origin at about real size.

const PH := "res://models/polyhaven/"

## the ones made from the model library: [path, size m, lie on side]
const LIBRARY := {
	"conch": [PH + "lambis_shell/lambis_shell.gltf", 0.24, false],
	"driftcrate": [PH + "wooden_crate_01/wooden_crate_01.gltf", 0.42, false],
	"ammotin": [PH + "ammo_box/ammo_box.gltf", 0.3, false],
	"bleach": [PH + "bleach_bottle/bleach_bottle.gltf", 0.28, true],
	"plasticbottle": [PH + "plastic_bottle_gallon/plastic_bottle_gallon.gltf", 0.3, true],
	"can": [PH + "can_rusted/can_rusted.gltf", 0.12, true],
}


static func has(kind: String) -> bool:
	return LIBRARY.has(kind) or kind in ["scallop", "cowrie", "bottlemsg", "coconut", "obsidian", "tiki", "casings", "dogtag",
		"helmet", "flipflop", "pearl", "blackpearl", "cannonball", "flintlock", "spyglass", "goldbar", "porthole", "rum",
		"biscuits", "sextant", "captcap", "coal", "divehelmet", "astrolabe", "phone", "sunglasses", "reel"]


static func model(kind: String) -> Node3D:
	var n := Node3D.new()
	var F: GDScript = load("res://scripts/finds.gd")
	if LIBRARY.has(kind):
		var e: Array = LIBRARY[kind]
		var m := Kit.make(str(e[0]), float(e[1]))
		if bool(e[2]):
			m.rotation.z = PI / 2
			m.position.y = Kit.size_of(m).x * 0.5
		n.add_child(m)
		return n
	# the finished models, made at the same size and sitting on the origin
	var made := Props.custom_model("afind_" + kind)
	if made != null:
		n.add_child(made)
		return n
	var brass := Build.mat(Color(0.82, 0.62, 0.26), 0.32, 0.9)
	var green_brass := Build.mat(Color(0.42, 0.55, 0.4), 0.6, 0.5)
	var gold := Build.mat(Color(1.0, 0.8, 0.3), 0.18, 1.0)
	var iron := Build.mat(Color(0.2, 0.19, 0.18), 0.75, 0.6)
	var rust := Build.mat(Props.RUST, 0.8, 0.3, Build.Pattern.RUST)
	var wood := Build.mat(Color(0.42, 0.28, 0.16), 0.7)
	var black := Build.mat(Color(0.04, 0.04, 0.05), 0.35, 0.2)
	match kind:
		"scallop":
			# a fan of ribs, cream and coral pink
			var shell := Node3D.new()
			shell.position.y = 0.01
			n.add_child(shell)
			for k in 11:
				var a := -1.05 + k * 0.21
				var rib := Build.capsule_mesh(0.009, 0.09, Color(0.95, 0.72, 0.62) if k % 2 else Color(0.98, 0.88, 0.78))
				rib.rotation = Vector3(PI / 2, 0, 0)
				rib.basis = Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI / 2 - 0.12)
				rib.position = Vector3(sin(a), 0.0, cos(a)) * 0.04
				shell.add_child(rib)
			for s in [-1.0, 1.0]:
				var ear := Build.box_mesh(Vector3(0.025, 0.006, 0.018), Color(0.9, 0.7, 0.6))
				ear.position = Vector3(s * 0.016, 0.0, -0.006)
				shell.add_child(ear)
		"cowrie":
			var body := Build.sphere_mesh(0.022, Color(0.85, 0.62, 0.38), 14)
			body.material_override = Build.mat(Color(0.86, 0.64, 0.4), 0.15, 0.1)
			body.scale = Vector3(0.75, 0.55, 1.0)
			body.position.y = 0.012
			n.add_child(body)
			for k in 6:
				var spot := Build.sphere_mesh(0.004, Color(0.98, 0.94, 0.85), 6)
				spot.position = Vector3(cos(k * 1.3) * 0.009, 0.024, -0.012 + k * 0.005)
				n.add_child(spot)
			var lip := Build.box_mesh(Vector3(0.004, 0.003, 0.034), Color(0.95, 0.9, 0.82))
			lip.position.y = 0.002
			n.add_child(lip)
		"bottlemsg":
			# a corked green bottle on its side, a rolled note inside
			var b := Node3D.new()
			b.rotation.z = PI / 2
			b.position.y = 0.04
			n.add_child(b)
			var glass := Build.glass(Color(0.35, 0.6, 0.4, 0.45))
			b.add_child(F._lathe(PackedVector2Array([Vector2(0.0, -0.11), Vector2(0.038, -0.11), Vector2(0.04, -0.1), Vector2(0.04, 0.03), Vector2(0.016, 0.07), Vector2(0.013, 0.11), Vector2(0.016, 0.115)]), 14, glass))
			var cork := Build.cylinder_mesh(0.013, 0.03, Color(0.7, 0.52, 0.32), 10)
			cork.position.y = 0.12
			b.add_child(cork)
			var note := Build.cylinder_mesh(0.018, 0.12, Color(0.92, 0.86, 0.68), 10)
			note.position.y = -0.03
			b.add_child(note)
			var ribbon := Build.torus_mesh(0.017, 0.021, Color(0.7, 0.12, 0.1), 12)
			ribbon.position.y = -0.03
			b.add_child(ribbon)
		"coconut":
			var nut := Build.sphere_mesh(0.07, Color(0.38, 0.25, 0.14), 12)
			nut.scale = Vector3(1.0, 0.85, 1.15)
			nut.position.y = 0.06
			n.add_child(nut)
			for k in 3:
				var eye := Build.sphere_mesh(0.008, Color(0.1, 0.07, 0.05), 6)
				eye.position = Vector3(-0.012 + k * 0.012, 0.1, 0.06 + (k % 2) * 0.004)
				n.add_child(eye)
		"obsidian":
			var rock := MeshInstance3D.new()
			rock.mesh = AreaArt.rock_mesh(11, 1)
			rock.material_override = Build.mat(Color(0.05, 0.05, 0.07), 0.05, 0.4)
			rock.scale = Vector3(0.06, 0.04, 0.05)
			rock.position.y = 0.025
			n.add_child(rock)
		"tiki":
			var t := Tiki.totem(7, 1, 0.16)
			n.add_child(t)
		"casings":
			for k in 7:
				var c: MeshInstance3D = F._rod(Vector3.ZERO, Vector3(0, 0.07, 0), 0.007, brass, 8)
				c.position = Vector3(cos(k * 2.1) * 0.03, 0.007, sin(k * 1.7) * 0.03)
				c.rotation = Vector3(PI / 2, k * 0.9, 0)
				n.add_child(c)
		"dogtag":
			var steel := Build.mat(Color(0.72, 0.72, 0.74), 0.35, 0.9)
			var tag := Build.extrude(F._round_rect(0.05, 0.028, 0.008), 0.002, Color(0.72, 0.72, 0.74))
			tag.material_override = steel
			tag.rotation.x = -PI / 2
			tag.position.y = 0.002
			n.add_child(tag)
			F._arc(n, Vector3(0.0, 0.002, -0.05), Vector3.RIGHT, Vector3.BACK, 0.05, 0.0, PI * 1.6, 10, 0.0015, steel)
		"helmet":
			var shell := Build.dome_mesh(0.15, 0.11, Color(0.33, 0.37, 0.24), 18)
			shell.material_override = Build.mat(Color(0.33, 0.37, 0.24), 0.75, 0.3, Build.Pattern.RUST)
			n.add_child(shell)
			var brim := Build.cylinder_mesh(0.19, 0.006, Color(0.3, 0.33, 0.22), 18)
			brim.material_override = shell.material_override
			brim.position.y = 0.004
			n.add_child(brim)
			n.rotation.z = 0.3
		"flipflop":
			var sole := Build.extrude(F._round_rect(0.1, 0.26, 0.045), 0.02, Color(0.2, 0.55, 0.85))
			sole.rotation.x = -PI / 2
			sole.position.y = 0.0
			n.add_child(sole)
			var strap := Build.mat(Color(0.95, 0.85, 0.2), 0.6)
			F._arc(n, Vector3(0, 0.02, 0.0), Vector3.RIGHT, Vector3.UP, 0.04, 0.2, PI - 0.2, 6, 0.006, strap)
			n.add_child(F._rod(Vector3(0, 0.02, -0.06), Vector3(0, 0.045, -0.005), 0.005, strap))
		"pearl", "blackpearl":
			# in a half-open oyster
			var shell_col := Color(0.55, 0.5, 0.45)
			var lower := Build.dome_mesh(0.06, 0.02, shell_col, 14)
			lower.rotation.x = PI
			lower.position.y = 0.02
			lower.scale = Vector3(1.0, 1.0, 1.25)
			n.add_child(lower)
			var inner := Build.cylinder_mesh(0.055, 0.003, Color(0.92, 0.9, 0.95), 16)
			inner.material_override = Build.mat(Color(0.9, 0.88, 0.95), 0.15, 0.3)
			inner.scale = Vector3(1.0, 1.0, 1.25)
			inner.position.y = 0.02
			n.add_child(inner)
			var upper := Build.dome_mesh(0.06, 0.018, shell_col, 14)
			upper.scale = Vector3(1.0, 1.0, 1.25)
			upper.rotation.x = -0.9
			upper.position = Vector3(0, 0.03, -0.06)
			n.add_child(upper)
			var pearl := Build.sphere_mesh(0.016, Color.WHITE, 14)
			pearl.material_override = Build.mat(Color(0.95, 0.93, 0.9) if kind == "pearl" else Color(0.12, 0.12, 0.16), 0.08, 0.5)
			pearl.position.y = 0.036
			n.add_child(pearl)
		"cannonball":
			var ball := Build.sphere_mesh(0.07, Color.WHITE, 14)
			ball.material_override = iron
			ball.position.y = 0.07
			n.add_child(ball)
			for k in 5:
				var crust := Build.sphere_mesh(0.02, Color(0.45, 0.32, 0.2), 6)
				crust.material_override = rust
				crust.position = Vector3(cos(k * 1.4) * 0.05, 0.07 + sin(k * 2.0) * 0.05, sin(k * 1.4) * 0.05)
				n.add_child(crust)
		"flintlock":
			var g := Node3D.new()
			g.position.y = 0.025
			g.rotation.y = 0.4
			n.add_child(g)
			g.add_child(F._rod(Vector3(-0.02, 0, 0), Vector3(0.24, 0, 0), 0.011, iron, 8, 0.013))
			g.add_child(F._rod(Vector3(-0.08, 0, 0), Vector3(0.12, -0.004, 0), 0.016, wood, 8))
			var grip: MeshInstance3D = F._rod(Vector3(-0.06, -0.004, 0), Vector3(-0.15, -0.05, 0), 0.018, wood, 8, 0.024)
			g.add_child(grip)
			var cap := Build.sphere_mesh(0.026, Color.WHITE, 10)
			cap.material_override = brass
			cap.position = Vector3(-0.155, -0.054, 0)
			g.add_child(cap)
			var lock := Build.box_mesh(Vector3(0.06, 0.025, 0.012), Color.WHITE)
			lock.material_override = brass
			lock.position = Vector3(-0.03, 0.006, 0.016)
			g.add_child(lock)
			g.add_child(F._rod(Vector3(-0.04, 0.012, 0.018), Vector3(-0.055, 0.04, 0.018), 0.004, iron, 5))
			F._arc(g, Vector3(-0.05, -0.02, 0), Vector3.RIGHT, Vector3.DOWN, 0.018, 0.0, PI, 6, 0.003, brass)
		"spyglass":
			var s := Node3D.new()
			s.rotation.z = PI / 2
			s.position.y = 0.026
			n.add_child(s)
			s.add_child(F._rod(Vector3(0, -0.14, 0), Vector3(0, 0.0, 0), 0.026, brass, 14))
			s.add_child(F._rod(Vector3(0, 0.0, 0), Vector3(0, 0.1, 0), 0.021, brass, 14))
			s.add_child(F._rod(Vector3(0, 0.1, 0), Vector3(0, 0.17, 0), 0.016, brass, 14))
			s.add_child(F._rod(Vector3(0, -0.1, 0), Vector3(0, -0.03, 0), 0.027, Build.mat(Color(0.3, 0.18, 0.1), 0.6), 14))
			var lens := Build.cylinder_mesh(0.022, 0.004, Color(0.6, 0.75, 0.9), 14)
			lens.material_override = Build.glass(Color(0.6, 0.75, 0.9, 0.6))
			lens.position.y = -0.142
			s.add_child(lens)
		"goldbar":
			var bar: MeshInstance3D = F._lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.11, 0.0), Vector2(0.095, 0.045), Vector2(0.0, 0.045)]), 4, gold)
			bar.rotation.y = PI / 4
			bar.scale = Vector3(1.0, 1.0, 0.45)
			n.add_child(bar)
			var stamp := Build.box_mesh(Vector3(0.05, 0.002, 0.02), Color(0.85, 0.66, 0.22))
			stamp.position.y = 0.046
			n.add_child(stamp)
		"porthole":
			var p := Node3D.new()
			p.rotation.x = -PI / 2
			p.position.y = 0.03
			n.add_child(p)
			var ring := Build.torus_mesh(0.12, 0.16, Color.WHITE, 24)
			ring.material_override = green_brass
			ring.rotation.x = PI / 2
			p.add_child(ring)
			var glass := Build.cylinder_mesh(0.125, 0.01, Color.WHITE, 24)
			glass.material_override = Build.glass(Color(0.5, 0.7, 0.75, 0.5))
			glass.rotation.x = PI / 2
			p.add_child(glass)
			for k in 3:
				var a := k * TAU / 3.0 + 0.5
				var dog := Build.box_mesh(Vector3(0.05, 0.02, 0.03), Color.WHITE)
				dog.material_override = green_brass
				dog.position = Vector3(cos(a), sin(a), 0.02) * 0.17
				dog.rotation.z = a
				p.add_child(dog)
		"rum":
			var b := Node3D.new()
			n.add_child(b)
			b.add_child(F._lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.045, 0.0), Vector2(0.048, 0.02), Vector2(0.046, 0.15), Vector2(0.018, 0.2), Vector2(0.015, 0.25), Vector2(0.018, 0.26)]), 14, Build.glass(Color(0.35, 0.2, 0.08, 0.75))))
			var label := Build.cylinder_mesh(0.049, 0.07, Color(0.85, 0.78, 0.6), 14)
			label.position.y = 0.08
			b.add_child(label)
			var seal := Build.cylinder_mesh(0.02, 0.025, Color(0.6, 0.1, 0.08), 10)
			seal.position.y = 0.26
			b.add_child(seal)
			n.rotation.z = 1.3
			n.position.y = 0.04
		"biscuits":
			var tin := Build.box_mesh(Vector3(0.2, 0.09, 0.14), Color.WHITE)
			tin.material_override = Build.mat(Color(0.55, 0.12, 0.1), 0.6, 0.5, Build.Pattern.RUST)
			tin.position.y = 0.045
			n.add_child(tin)
			var lid := Build.box_mesh(Vector3(0.205, 0.015, 0.145), Color(0.75, 0.6, 0.25))
			lid.position.y = 0.095
			n.add_child(lid)
			for k in 3:
				var b := Build.cylinder_mesh(0.03, 0.01, Color(0.85, 0.72, 0.45), 10)
				b.position = Vector3(0.14 + k * 0.03, 0.006 + k * 0.01, 0.0)
				n.add_child(b)
		"sextant":
			var s := Node3D.new()
			s.position.y = 0.01
			n.add_child(s)
			# the frame: an arc with two arms up to the apex
			F._arc(s, Vector3(0, 0.0, 0.1), Vector3.RIGHT, Vector3.FORWARD, 0.18, -0.55, 0.55, 8, 0.008, brass)
			for a in [-0.55, 0.55]:
				s.add_child(F._rod(Vector3(0, 0.0, 0.1) + Vector3(sin(a), 0, -cos(a)) * 0.18, Vector3(0, 0.0, 0.1), 0.006, brass))
			s.add_child(F._rod(Vector3(0, 0.002, 0.1), Vector3(0.06, 0.002, -0.07), 0.005, brass))
			var scope: MeshInstance3D = F._rod(Vector3(-0.07, 0.02, 0.0), Vector3(0.05, 0.02, 0.02), 0.012, black, 10)
			s.add_child(scope)
			var handle: MeshInstance3D = F._rod(Vector3(0.0, -0.005, 0.03), Vector3(0.0, -0.005, -0.03), 0.01, wood, 8)
			handle.position.y = 0.012
			s.add_child(handle)
		"captcap":
			var crown := Build.cylinder_mesh(0.095, 0.05, Color(0.9, 0.9, 0.88), 18, 0.11)
			crown.position.y = 0.07
			n.add_child(crown)
			var band := Build.cylinder_mesh(0.092, 0.04, Color(0.06, 0.06, 0.12), 18)
			band.position.y = 0.025
			n.add_child(band)
			var peak := Build.dome_mesh(0.09, 0.02, Color(0.04, 0.04, 0.05), 14)
			peak.scale = Vector3(1.0, 1.0, 0.6)
			peak.rotation.x = 0.35
			peak.position = Vector3(0, 0.01, 0.07)
			n.add_child(peak)
			var badge := Build.sphere_mesh(0.014, Color.WHITE, 8)
			badge.material_override = gold
			badge.scale = Vector3(1.3, 1.0, 0.4)
			badge.position = Vector3(0, 0.04, 0.093)
			n.add_child(badge)
		"coal":
			for k in 3:
				var lump := MeshInstance3D.new()
				lump.mesh = AreaArt.rock_mesh(k + 3, 1)
				lump.material_override = Build.mat(Color(0.07, 0.07, 0.08), 0.5, 0.2)
				lump.scale = Vector3.ONE * (0.035 - k * 0.006)
				lump.position = Vector3(-0.03 + k * 0.035, 0.025, (k % 2) * 0.03)
				n.add_child(lump)
		"divehelmet":
			var h := Node3D.new()
			n.add_child(h)
			var dome := Build.sphere_mesh(0.17, Color.WHITE, 20)
			dome.material_override = Build.mat(Color(0.75, 0.5, 0.25), 0.3, 0.9)
			dome.position.y = 0.24
			h.add_child(dome)
			var collar: MeshInstance3D = F._lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.22, 0.0), Vector2(0.23, 0.04), Vector2(0.16, 0.12), Vector2(0.0, 0.12)]), 18, brass)
			h.add_child(collar)
			for dir in [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
				var port := Build.torus_mesh(0.045, 0.06, Color.WHITE, 16)
				port.material_override = brass
				port.basis = Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.RIGHT, PI / 2)
				port.position = Vector3(0, 0.25, 0) + dir * 0.165
				h.add_child(port)
				var glass := Build.cylinder_mesh(0.046, 0.005, Color.WHITE, 14)
				glass.material_override = Build.glass(Color(0.4, 0.6, 0.65, 0.55))
				glass.basis = port.basis
				glass.position = port.position
				h.add_child(glass)
			h.add_child(F._rod(Vector3(0, 0.36, -0.08), Vector3(0, 0.42, -0.16), 0.025, brass, 10))
		"astrolabe":
			var a := Node3D.new()
			a.rotation.x = -PI / 2 + 0.25
			a.position.y = 0.11
			n.add_child(a)
			var ring := Build.torus_mesh(0.085, 0.1, Color.WHITE, 28)
			ring.material_override = gold
			ring.rotation.x = PI / 2
			a.add_child(ring)
			for k in 4:
				var spoke: MeshInstance3D = F._rod(Vector3.ZERO, Vector3(cos(k * PI / 2), sin(k * PI / 2), 0) * 0.088, 0.005, gold)
				a.add_child(spoke)
			a.add_child(F._rod(Vector3(-0.09, -0.02, 0.008), Vector3(0.09, 0.02, 0.008), 0.004, brass))
			var shackle := Build.torus_mesh(0.012, 0.018, Color.WHITE, 12)
			shackle.material_override = gold
			shackle.position = Vector3(0, 0.115, 0)
			a.add_child(shackle)
			var hub := Build.cylinder_mesh(0.012, 0.02, Color.WHITE, 10)
			hub.material_override = gold
			hub.rotation.x = PI / 2
			a.add_child(hub)
		"phone":
			var body := Build.extrude(F._round_rect(0.075, 0.155, 0.01), 0.008, Color(0.08, 0.08, 0.09))
			body.rotation.x = -PI / 2
			n.add_child(body)
			var screen := Build.box_mesh(Vector3(0.066, 0.001, 0.14), Color(0.1, 0.18, 0.22), 0.05)
			screen.position.y = 0.0085
			n.add_child(screen)
			var crack := Build.box_mesh(Vector3(0.002, 0.0012, 0.09), Color(0.7, 0.75, 0.8), 0.1)
			crack.rotation.y = 0.5
			crack.position.y = 0.009
			n.add_child(crack)
			n.rotation.y = 0.4
		"sunglasses":
			var frame := Build.mat(Color(0.06, 0.06, 0.07), 0.4, 0.1)
			for s in [-1.0, 1.0]:
				var lens := Build.cylinder_mesh(0.026, 0.004, Color.WHITE, 16)
				lens.material_override = Build.mat(Color(0.05, 0.05, 0.08), 0.05, 0.6)
				lens.rotation.x = PI / 2
				lens.scale = Vector3(1.15, 1.0, 1.0)
				lens.position = Vector3(s * 0.034, 0.026, 0)
				n.add_child(lens)
				n.add_child(F._rod(Vector3(s * 0.064, 0.03, 0), Vector3(s * 0.07, 0.012, -0.13), 0.003, frame))
			n.add_child(F._rod(Vector3(-0.01, 0.034, 0), Vector3(0.01, 0.034, 0), 0.003, frame))
			n.rotation.z = 0.1
		"reel":
			var r := Node3D.new()
			r.rotation.z = PI / 2
			r.position.y = 0.045
			n.add_child(r)
			for s in [-0.025, 0.025]:
				var side := Build.cylinder_mesh(0.045, 0.006, Color(0.75, 0.75, 0.78), 18)
				side.material_override = Build.mat(Color(0.7, 0.7, 0.74), 0.3, 0.8)
				side.position.y = s
				r.add_child(side)
			var spool := Build.cylinder_mesh(0.035, 0.044, Color(0.2, 0.6, 0.3), 16)
			r.add_child(spool)
			r.add_child(F._rod(Vector3(0, 0.028, 0.0), Vector3(0, 0.035, 0.05), 0.004, black))
			var knob := Build.cylinder_mesh(0.008, 0.02, Color(0.1, 0.1, 0.1), 8)
			knob.position = Vector3(0, 0.045, 0.05)
			r.add_child(knob)
	return n
