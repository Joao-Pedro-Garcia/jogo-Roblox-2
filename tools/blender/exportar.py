"""Gera o kit: blender -b --factory-startup -P tools/blender/exportar.py
Cria assets/modelos/*.fbx, *.glb, paleta.png e mercado_kit.blend; confere triângulos, casca fechada, escala e reimporta."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
import bmesh
import bpy
import kit
import personagens
import produtos

bpy.ops.wm.read_factory_settings(use_empty=True)
kit.gravar_paleta()
itens = {k: (f, dict(limite=450)) for k, f in produtos.LISTA.items()} | personagens.LISTA
obs, ruins = [], 0
for nome, (fn, kw) in itens.items():
    kw = dict(kw)
    ob = kit.construir(nome, fn(), kw.pop("limite"), **kw)
    bpy.context.scene.collection.objects.link(ob)
    obs.append(ob)
for ob in obs:
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    base = os.path.join(kit.PASTA, ob.name)
    bpy.ops.export_scene.fbx(filepath=base + ".fbx", use_selection=True, axis_forward="-Z", axis_up="Y", apply_scale_options="FBX_SCALE_ALL",
                             bake_space_transform=True, mesh_smooth_type="OFF", path_mode="COPY", embed_textures=True, bake_anim=False)
    bpy.ops.export_scene.gltf(filepath=base + ".glb", use_selection=True, export_format="GLB", export_yup=True)
for i, ob in enumerate(obs):
    ob.location.x = i * 3
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(kit.PASTA, "mercado_kit.blend"), compress=True)
medidas = {o.name: (tuple(o.dimensions), len(o.data.polygons)) for o in obs}
for ob in obs:
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    abertas = sum(1 for e in bm.edges if len(e.link_faces) != 2)
    bm.free()
    dims, tris = medidas[ob.name]
    erros = [] if abertas == 0 else [f"{abertas} arestas abertas"]
    for ext, imp in ((".fbx", bpy.ops.import_scene.fbx), (".glb", bpy.ops.import_scene.gltf)):
        antes = set(bpy.data.objects)
        imp(filepath=os.path.join(kit.PASTA, ob.name + ext))
        novo = [o for o in set(bpy.data.objects) - antes if o.type == "MESH"][0]
        bpy.context.view_layer.update()
        if max(abs(a - b) for a, b in zip(sorted(novo.dimensions), sorted(dims))) > .01:
            erros.append(f"{ext} mudou de tamanho: {tuple(novo.dimensions)}")
        if len(novo.data.polygons) != tris:
            erros.append(f"{ext} mudou de triângulos")
        bpy.data.objects.remove(novo)
    ruins += bool(erros)
    print(f"QA {ob.name:18s} {tris:5d} tris  {dims[0]:.2f} x {dims[2]:.2f} x {dims[1]:.2f} studs  {'OK' if not erros else erros}")
print("QA TOTAL", len(obs), "modelos,", ruins, "com problema")
sys.exit(1 if ruins else 0)
