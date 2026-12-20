extends Node3D

# Display-only geometry shares the region's meshes, materials and environment.
const Truss=preload("res://truss.gd")
const VEHICLES=[0,3,2,0,1]
const DAY_SECONDS:=60.
var cars:Array[Node3D]=[]
var wheels:Array=[]
var shadows:Array=[]
var elapsed:=0.
var hidden_cars:Array[Node3D]=[]

func build(world, player_cars:Array) -> void:
	for car in player_cars:
		if car.visible:
			hidden_cars.append(car)
			car.hide()
	var design=Truss.new()
	for bar in design.bars:
		var a:Vector2=design.points[bar[0]]
		var b:Vector2=design.points[bar[1]]
		var p:Vector2=(a+b)*.5
		world.put("section",Vector3(p.x,p.y,1.31),Vector3(a.distance_to(b),.41,.38),"d4583e",Vector3(0,0,(b-a).angle()))
	for p in design.points:
		world.put("trim",Vector3(p.x,p.y,1.51),Vector3(.68,.6,.145),"843b31")
		world.put("round",Vector3(p.x,p.y,1.6),Vector3(.27,.15,.27),"e7d8b7",Vector3(PI/2,0,0))
	world.put("box",Vector3(0,.21,0),Vector3(30,.28,3),"505966")
	world.put("box",Vector3(0,.34,1.435),Vector3(30,.115,.19),"99a4a5")
	world.put("box",Vector3(0,.74,-1.43),Vector3(30,.11,.11),"bac6c7")
	for i in Truss.N:
		var x:float=-15.+(i+.5)*Truss.STEP
		world.put("box",Vector3(x,.53,-1.43),Vector3(.105,.42,.105),"778895")
		world.put("lamp",Vector3(x,.81,-1.43),Vector3(.17,.115,.15),"ffffff")
		for side in [-1,1]:
			world.put("box",Vector3(x+side*.93,.36,0),Vector3(.92,.018,.065),"fff5cd")
	world.flush(self)
	for i in VEHICLES.size():
		var car:Node3D=world.Models.vehicle(world,VEHICLES[i],i%4,self)
		add_child(car)
		car.position=Vector3(-16.+8.*i,.36,0)
		cars.append(car)
	advance(0.)

func advance(dt:float) -> void:
	elapsed+=dt
	var distance:=3.2*dt
	for car in cars:
		car.position.x=wrapf(car.position.x+distance,-20.,20.)
	for wheel in wheels:
		wheel.rotation.z-=distance/wheel.position.y
	# Accelerate only the lighting. The boat and river use real seconds.
	get_parent().render_time(elapsed,2,false,26.+elapsed*200./DAY_SECONDS)

func finish() -> void:
	for car in hidden_cars: car.show()
	hide()
	queue_free()
