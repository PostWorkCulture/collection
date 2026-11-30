extends SkeletonModifier3D
## After the animation and the hands: the arms' twist bones. The clips roll an upper arm or forearm about its own
## length by up to 130 degrees, and one bone per segment put all of that roll where the sleeve joins the shoulder or
## the elbow (torn, pinched sleeves, warped stripes). Each segment has a second bone at its top, <bone>Untwist (added
## to the character files by tools/characters/clean_character.py), which is turned back here by the segment's roll:
## it swings with the arm but doesn't roll. The skin is shared between the two along the segment, so the roll is
## spread evenly down the sleeve.

const SEGMENTS := [["LeftArm", "LeftForeArm"], ["LeftForeArm", "LeftHand"], ["RightArm", "RightForeArm"], ["RightForeArm", "RightHand"]]

var _found := false
var _bones: Array[int] = []            # the segment's bone
var _untwist: Array[int] = []          # its twist bone
var _rest_inv: Array[Quaternion] = []  # the segment's rest turn, undone
var _axis: Array[Vector3] = []         # the segment's length, in its own space

func _find(sk: Skeleton3D) -> void:
	_found = true
	for seg in SEGMENTS:
		var b := sk.find_bone(seg[0])
		var c := sk.find_bone(seg[1])
		var u := sk.find_bone(seg[0] + "Untwist")
		if b < 0 or c < 0 or u < 0:
			continue
		var along := sk.get_bone_rest(c).origin
		# (a forearm's length runs on from the upper arm's in the rest pose; its hand bone sits in the middle of the
		# wrist, which on arms that hang outwards is off that line)
		if String(seg[0]).ends_with("ForeArm"):
			along = sk.get_bone_rest(b).basis.inverse() * sk.get_bone_rest(b).origin
		if along.length() < 1e-5:
			continue
		_bones.append(b)
		_untwist.append(u)
		_rest_inv.append(sk.get_bone_rest(b).basis.get_rotation_quaternion().inverse())
		_axis.append(along.normalized())

func _process_modification() -> void:
	var sk := get_skeleton()
	if not sk:
		return
	if not _found:
		_find(sk)
	for i in _bones.size():
		# the bone's turn from its rest is a swing, then a roll about its own length: the roll is what's undone
		var d := _rest_inv[i] * sk.get_bone_pose_rotation(_bones[i])
		var a := _axis[i]
		var p := Vector3(d.x, d.y, d.z).dot(a)
		var roll := Quaternion(a.x * p, a.y * p, a.z * p, d.w)
		if roll.length_squared() < 1e-8:   # swung right round (never from these clips): leave it
			sk.set_bone_pose_rotation(_untwist[i], Quaternion.IDENTITY)
			continue
		sk.set_bone_pose_rotation(_untwist[i], roll.normalized().inverse())
