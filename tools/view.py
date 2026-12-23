import bpy,sys,numpy as np,math
def render(objs,out,views,res=(640,480),samples=20,target=(0,.7,.1),dist=3.4):
    """objs: [(v,f,col,rough,smooth)] no referencial de modelagem (x,y,f) -> Blender (x,f,y)"""
    bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
    for v,f,c,r in objs:
        m=bpy.data.meshes.new('m'); m.from_pydata([(a,cc,b) for a,b,cc in v.tolist()],[],f[:,::-1].tolist()); m.update(); m.polygons.foreach_set('use_smooth',[True]*len(m.polygons))
        o=bpy.data.objects.new('o',m); sc.collection.objects.link(o); mt=bpy.data.materials.new('x'); mt.use_nodes=True; n=mt.node_tree; b=n.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=r
        if isinstance(c,tuple): b.inputs['Base Color'].default_value=(*c,1)
        else:
            a=m.color_attributes.new('c','FLOAT_COLOR','POINT'); a.data.foreach_set('color',np.c_[c[:,:3],np.ones(len(c))].astype('f4').ravel()); q=n.nodes.new('ShaderNodeVertexColor'); q.layer_name='c'; n.links.new(q.outputs[0],b.inputs['Base Color'])
        m.materials.append(mt)
    bpy.ops.mesh.primitive_plane_add(size=30); w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.55,.65,.8,1); w.node_tree.nodes['Background'].inputs[1].default_value=.7
    l=bpy.data.lights.new('s','SUN'); l.energy=3; l.angle=.05; lo=bpy.data.objects.new('s',l); lo.rotation_euler=(.7,.35,.5); sc.collection.objects.link(lo)
    cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); cam.data.lens=60; sc.collection.objects.link(cam); sc.camera=cam
    sc.render.engine='CYCLES'; sc.cycles.samples=samples; sc.cycles.use_denoising=True; sc.render.resolution_x,sc.render.resolution_y=res; sc.view_settings.view_transform='Standard'
    from mathutils import Vector
    fs=[]
    for i,(az,el,tg,d) in enumerate(views):
        t=Vector((tg[0],tg[2],tg[1])); a,e=math.radians(az),math.radians(el); cam.location=t+Vector((math.sin(a)*math.cos(e),math.cos(a)*math.cos(e),math.sin(e)))*d
        cam.rotation_euler=(t-cam.location).to_track_quat('-Z','Y').to_euler(); sc.render.filepath=f'{out}{i}.png'; bpy.ops.render.render(write_still=True); fs.append(sc.render.filepath)
    from PIL import Image
    k=len(fs); W=Image.new('RGB',(res[0]*min(k,2),res[1]*((k+1)//2)))
    for i,f in enumerate(fs): W.paste(Image.open(f).convert('RGB'),(i%2*res[0],i//2*res[1]))
    W.save(out+'.jpg',quality=88)
