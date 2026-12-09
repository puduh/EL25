#!/bin/bash
# EL 25 — Genera los 6 jugadores (Blender como módulo de Python + MPFB).
# Uso: bash tools/hero/build_squad.sh [ids...]     (sin ids = todos)
# Animaciones de Mixamo: _externos/mixamo/*.fbx y _externos/mixamo/pack/*.fbx (o MIXAMO=carpeta)
# Salida: assets/characters/players/<id>.glb
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
WORK="${WORK:-/home/claude/work/squad}"
mkdir -p "$WORK" "$ROOT/assets/characters/players"
IDS="${@:-nico tomi benja coke fena pato}"
for id in $IDS; do
  echo "== $id"
  python3 "$HERE/build_hero.py"   "$HERE/squad.json" "$id" "$WORK/${id}_1.blend" | grep -E "HERO_OK|Error" | cut -c1-80
  python3 "$HERE/dress_hero.py"   "$HERE/squad.json" "$id" "$WORK/${id}_1.blend" "$WORK/${id}_2.blend" "$WORK/tex_$id" | grep -E "DRESS_OK|Error|Traceback" | cut -c1-120
  python3 "$HERE/pose_hero.py"    "$WORK/${id}_2.blend" "$WORK/${id}_3.blend" | grep -E "POSE_OK|Error"
  python3 "$HERE/animate_hero.py" "$WORK/${id}_3.blend" "$WORK/${id}_4.blend" | grep -E "ANIM_OK|Error|Traceback" | cut -c1-80
  MIX="${MIXAMO:-$ROOT/_externos/mixamo}"
  if [ -d "$MIX" ]; then
    python3 "$HERE/mixamo_hero.py" "$WORK/${id}_4.blend" "$WORK/${id}_4.blend" "$MIX" | grep -E "^  |MIXAMO_OK|Error|Traceback" | grep -v "FBX version" | cut -c1-110
  fi
  python3 "$HERE/export_hero.py"  "$WORK/${id}_4.blend" "$ROOT/assets/characters/players/$id.glb" - | grep -E "TRIANGULOS|EXPORT_HERO_OK|Error"
done
