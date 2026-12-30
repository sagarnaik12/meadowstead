# Portable Stylized Nature Pack (Godot 4.x)

The `glTF/` folder is **100% self-contained** — all **68 `.gltf` meshes**, `.bin` geometry buffers, and all **20 `.png` textures** (including bark normal maps and alpha-cutout leaf cards) already live side by side inside `res://glTF/`.

## Use in ANY other Godot 4 project

1. Copy these two items into your target Godot 4 project:
   - `godot_project/glTF/` → `<your_project>/glTF/` (keep the `.png`, `.bin`, and `.gltf` files together!)
   - `godot_project/scripts/nature_catalog.gd` → `<your_project>/scripts/nature_catalog.gd` (optional reusable catalog of all 68 asset IDs & categories)
2. Open your target project in Godot 4 — it auto-imports all 68 meshes with textures and materials intact.
3. Optional material tweak for crisp foliage cards (`CommonTree_*`, `Pine_*`, `TwistedTree_*`, `Bush_*`, `Flower_*`, `Grass_*`):
   - Set `transparency = TRANSPARENCY_ALPHA_SCISSOR` (`alpha_scissor_threshold = 0.25`)
   - Set `cull_mode = CULL_DISABLED`
   - `NatureBuilder._prepare_nature_materials()` does this automatically at runtime!

## Duplicate format folders
`FBX/`, `FBX (Unity)/`, `OBJ/`, and the duplicate `Textures/` folder contain `.gdignore` files so Godot skips importing them while keeping them available if you ever want them for Blender or Unity.
