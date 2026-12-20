extends SceneTree
func _init():
	var t=preload("res://truss.gd").new()
	t.prepare()
	assert(t.stable)
	var w=[0,1,1,1,13,1,1,1,0]
	print(t.loads(w,1).max())
	assert(t.loads(w,1).max()>1)
	for bar in t.bars: bar[2]=2
	t.prepare()
	assert(t.loads(w,1).max()<1)
	t.bars.pop_back()
	t.prepare()
	assert(not t.stable)
	var models=preload("res://models.gd")
	for kind in models.PROFILES:
		var mesh=models.shape(kind)
		var faces=mesh.get_faces()
		assert(faces.size()==models.PROFILES[kind].size()*24)
		for j in range(0,faces.size(),3):
			var normal=(faces[j+2]-faces[j]).cross(faces[j+1]-faces[j])
			assert(normal.dot(faces[j])>0)
	# A concave web has inward steps. Check oriented volume and watertight
	# seams instead of assuming every plane faces away from the origin.
	var faces=models.girder().get_faces()
	assert(faces.size()==28*3)
	var edges={}
	var volume=0.
	for i in range(0,faces.size(),3):
		var normal=(faces[i+2]-faces[i]).cross(faces[i+1]-faces[i])
		assert(normal.length_squared()>.000001)
		volume+=normal.dot(faces[i])/6.
		for j in 3:
			var edge=[faces[i+j],faces[i+(j+1)%3]]
			assert(not edges.has(edge))
			edges[edge]=true
	for edge in edges: assert(edges.has([edge[1],edge[0]]))
	assert(is_equal_approx(volume,1.-.34*.64))
	print("PASS")
	quit()
