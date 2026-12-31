# AGENTS — Riale Isometric  
Jeu Godot 4.6 isométrique pixel art (Riale joueur vs Ouda ennemi). Guide pour éviter des erreurs courantes et s'orienter rapidement.

---

## 🚀 Points d'entrée & commandes exactes

- **Lancer / Debugger** :
```bash
godot --version
./Godot_v4.*.linuxbsd.bin/godot --path .   # ou via launcher Godot GUI > run main_menu → character_select
# Dev/Debug (pas dans projet actuel mais utile) 
gdb ./bin/game -ex "run" ... 2>/dev/null || just godot --debug-remote localhost:39016
```

- **Lancer preprocessing** : chaque script génère PNGs spritesheets isométriques pour un perso.  
  ```bash
    python3 scripts/preprocess_walk.py        # riale idle+walk sources → art/riale/walk (8 dirs)
    python3 scripts/preprocess_run.py         # run/combat/déath/etc 
    python3 scripts/preprocess_ouda.py        # ouda idle+wak  
  ```

- **Pur cache Godot après modif PNGs/scripts Python** : `rm -rf .godot/imported/*` + régénérer toutes les spritesheets.
```bash
python3 scripts/*.py && rm -rf .godot/imported/*   # workflow recommandé avant ré-export project.godot → main_menu

# Vérifier sorties (tailles) 
ls -lh art/riale/walk/down_*.png | head -5     # vérifier tous les fichiers PNGs sortis sont bien 768×448 ou multiples de cells
```

- **Export build** : Godot UI > Project → Export > Windows/Linux/Mac → Packager archive.

---

## 📦 Architecture monorepo (Godot scènes + Python preprocessing)

```bash
game/
├── project.godot                    # autoload GameState, texture_filter=NEAREST partout
├── scripts/*.gd                     # main.gd génère map+props, riale/oanda état machines + signals santé/stamina  
│   ├── game_state.gd               # Autoload : selected_character ("riale"|ouda) persiste entre scènes
│   └── preprocessing/*.py          # Python bbox extraction → crop unifié alignement pieds y=344 (canvas cible 768x448)  
├── scenes/                         # main_menu.tscn → character_select → main + pickup_item/block/water_zone etc.
├── shaders/**                      # tile_pbr.gdshader sol isométrique, prop_pbr rim light, riale_godot PBR outline+filllight (ACER tonemap)
└── art/                           # Spritesheets découpés par persos/anims + props/tiles/eau  
    ├── riale/*.png                # 15 × 8 dirs = 120 PNGs per perso Riale  
    └── ouda/(idle|walk|run)/      # Ouda (3 états)
```

---

## ⚙️ Conventions & pièges uniques au projet Godot Python preprocessing

- **Format spritesheet source** : grille 768×448 cellule, max ~29 frames per animation + mirroirs horizontaux pour directions opposées.  

- **Alignement visuel cible** : `TARGET_FEET_Y=344` (pour idle/walk/idle). Run/combat/swim/etc ont un alignement spécifique par anim state (`target_h_map`).  
  - Exemple : combat_idle down/up = 205/235, run = 29/185-200 pour diagonaux.

- **Z-index dynamique** : Tile grid z_index = `(gx+gy)*2 + 50`, joueur `floor(y / step_y) * 2 + 61` (step_y=50). Main updates `_update_z_indices()` en processeur chaque frame.

- **Rayon interactions main.gd _ready()** :  
  - Pickup spawn dist > 3 du centre, pushable_blocks dist > 3, climbable ledges dist > 4 exclus de zone centrale (balancé terrain).

- **Eau lac central "donut"** : `_spawn_water_zones()` place 24 rectangulaires `[[-2,-1]]` formant cercle vide `(0,0)`, sprite water animé + `SWIM state`.

---

## 🧪 Validation manuelle (pas de framework unit/integ dédié documenté)

- **Après préprocessing** : inspections visuelles → animations bouclent bien dans Godot main.tscn exported ; aucun PNG corrompu.
- **Build/Export run Windows/Linux/Mac** testé via project.godot > Export preset + Packager archives (pas de CI workflows actifs).

---

## 📚 Fichiers docs à consulter par priorité pour onboarding rapide

1. `README.md` / `DOCUMENTATION.md` → architecture jeu, controls, scènes
2. `scripts/riale.gd`, `ouda.gd` + autoloads en `.gd` root (`GameState`)
3. Python preprocessing scripts liste dans readme ou grep `"preprocess_.*\.py"`  
