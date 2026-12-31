# Findings — Malck (Godot 4.6) : combat & progression

Enquête du 26/10/2026 (Ornith 1.5). Validation par inspection de scripts + exécution headless Godot.

## Jugement : viabilité pour un lancement (26/10/2026)

**Verdict : Maleck est INCOMPLET pour un « lancement ».** Techniquement jouable (boot, combat, dégâts), mais aucune boucle de jeu ni fin.

- **Aucune progression / objectif** : aucun objective/quest/wave/niveau, aucun timer, aucun but d'IA (`objective|quest|wave` non trouvés dans scripts).
- **Aucun win** : IA Ouda (`ouda.gd`, 3 états IDLE/WALK/RUN) n'émet **aucun** signal au joueur — victoire jamais programmée.
- **Aucun lose** : `health.gd` émet `died`, mais aucun écran/partie ne le gère → HBP (hand-breakpoint).
- **Single encounter** : 1 Riale + 1 Ouda (1v1).
- **Réapparition/bonduel d'ennemis** : non. `enemy.gd` est une IA inline statique.
- `_on_died` (riale) = animation `death_` + `queue_free` par timer, signal `died` non traité côté écran. Run headless confirmait 100% de stab des frames (ERROR=0/WARNING=0) → fonctionne côté technique mais sans fin.
- **Conclusion** : le jeu a un squelette de gameplay (combat + dégâts J→E et E→J, IA, déplacement) mais pas la structure de « session » (boucle/multi-ondroid/win/lose/replay) nécessaire à un lancement. Corroboré par l'orientation vers une analyse marketing parallèle.

| Critère lancement | Statut |
|---|---|
| Boot sans crash (headless, 200 frames) | ✅ ERROR=0/WARNING=0 |
| Combat fonctionnel (dégâts L→E) | ✅ confirmés |
| Gagné par l'ennemi (dégâts E→J) | ✅ confirmés |
| IA ennemi | ✅ (3 états) |
| **Objectif / progression** | ❌ |
| **Victoire programmée** | ❌ |
| **Défaite programmée** | ❌ |
| **Réapparition / boucle de jeu** | ❌ |

### Décision / orientation
- **Ne PAS pousser l'ajout de progression/win/lose** (Option C = écartée expressément) : l'objectif initial est l'**évaluation du lancement**, pas le développement.
- Orienter chroniclewar.com vers une **analyse marketing parallèle** tandis que Maleck reste à évaluer sur sa viabilité technique (OK) vs sa complétude ludique (incomplète).

## Mécaniques de combat

### Joueur → ennemi
- Aucune dégâts dirigés dans `riale.gd` (ATTACK1/ATTACK2 = animation-only, 15 états, `_setup_input` protégé contre doublons → **pas de bug de doublon**).
- Dégâts joueur → ennemi existant mais **côté `main.gd`** (`_check_attack_hit`, `_attack_hit_this_swing`) : Riale en état 6 (ATTACK1)/7 (ATTACK2) et à < 80 de l'ennemi → `enemy_hp.take_damage(1)`. Anti-spam par `_attack_hit_this_swing` (reset = true/False en `_process`).
- Ennemi ne réagit pas au joueur (no move-away / block AI), mais l'IA reste (3 états IDLE/WALK/RUN, agro/movement).

###collision-dégâts
- `enemy.gd` : CollisionShape2D shared, `take_damage(4)` déclenché par `_on_body_entered`/`body_entered` (collision J→E).

### Ennemi → joueur
- `enemy_controller.gd` (`enemy` dans main.gd) : IA/HP/attack-en-venant : attack=1, cooldown=1.5, `max_hp=5`, agro_range, `_attack_timer`, `_move_toward`, `_try_attack` → `take_damage(1)` joueur. **IA → joueur présente** ; **joueur → ennemi seulement dans main.gd** (ennemi n'a pas de mécanique d'attaque anti-joueur).
- `health.gd` : signal `died`+`damage_taken`, take/heal, max_hp=10.

## Absence de progression / fin
Aucun screen navigation / win / lose / respawn (`GameState`, `main_menu`, `character_select`, `main`, `riale`, `enemy`, `water_zone`) : NONE found.
- Riale (joueur) : jeu jouable bout en bout (menu → choix persos → main ; entrées dynamiques dans `_setup_input` non dupliquées).

## À combler si poursuit le dev
- Boucle de progression : wave/respawn/timer de survie/objectif clair.
- Signal `died` joueur non traité → pas de restart/quit/game-over.
