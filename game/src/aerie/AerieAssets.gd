extends RefCounted

const TIERS := ["low", "mid", "high"]

static func path_for(asset: String, tier: int) -> String:
	return "res://assets/aerie/%s_%s.glb" % [asset, TIERS[clampi(tier, 0, 2)]]

static func startup_paths(tier: int) -> Array[String]:
	return [path_for("carrier", tier), path_for("pad", tier)]
