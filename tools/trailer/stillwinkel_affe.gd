extends Node3D
# Same mesh and seated eating cycle as the game's monkey sprites.
var rig: Skeleton3D
var clip: AnimationPlayer

func build(animal):
	animal.reparent(self,false)
	# Root in the sprite rig is between the feet. Put the rump on the fork.
	animal.position=Vector3(0,-.375,.193)
	rig=animal.find_children("*","Skeleton3D",true,false)[0]
	clip=animal.find_children("*","AnimationPlayer",true,false)[0]
	clip.play("Frucht")
	for part in animal.find_children("*","MeshInstance3D",true,false):
		part.extra_cull_margin=1.2

func animate(t,reach):
	rig.reset_bone_poses()
	# Keep the fruit below the muzzle as the head follows the queen.
	var bite=smoothstep(2.83,3.54,t)*(1.-smoothstep(3.69,4.14,t))
	clip.seek(.199*bite*clip.current_animation_length,true)
	var glance=smoothstep(3.1,4.59,t)
	for joint in ["neck","head","tail1","tail2","tail3"]:
		var id=rig.find_bone(joint)
		var transform=rig.get_bone_global_pose(id)
		var angle=(.34-1.42*glance)*(.42 if joint=="neck" else .58)
		if joint.begins_with("tail"):
			angle={"tail1":1.12,"tail2":.17*sin(t*3.),"tail3":.26}[joint]
		transform.basis=Basis(Vector3.RIGHT if joint.begins_with("tail") else Vector3.UP,angle)*transform.basis
		if joint=="tail1":
			transform.basis=Basis(Vector3.UP,-.98)*transform.basis
		rig.set_bone_global_pose(id,transform)
	if bite>.0:
		# Follow the muzzle during the glance, with the berry in the palm.
		var head=rig.find_bone("head")
		var wrist=rig.find_bone("f_hand.R")
		var hand=rig.get_bone_global_pose(wrist)
		var offset=hand.basis*rig.get_bone_global_rest(wrist).basis.inverse()*Vector3(0,-.0011,.03575)
		var muzzle=rig.get_bone_global_pose(head)*rig.get_bone_global_rest(head).affine_inverse()*Vector3(-.018,.501,.483)
		reach.call(rig,"f_up.R","f_low.R","f_hand.R",muzzle-offset,Vector3(-.32,-1.,-.1),bite)
		hand.origin=rig.get_bone_global_pose(wrist).origin
		rig.set_bone_global_pose(wrist,hand)
