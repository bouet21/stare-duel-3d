# Stare Duel 3D

FPS táctico-terror asimétrico para **3 jugadores** hecho en **Godot 4.8 (GDScript)** con movimiento CS2 (*bunnyhop* y *walljump*), **16 personajes con habilidades**, **11 mapas**, **7 modos de juego**, lobby 3D en vivo estilo Fortnite y **crossplay Windows ↔ Linux** por **Steam** y **LAN/IP**.

## Descargar y jugar
Descarga la última versión ya compilada desde [**Releases**](https://github.com/bouet21/stare-duel-3d/releases/latest):
- **Windows:** `StareDuel3D_Windows.zip` → descomprimir y abrir `StareDuel3D.exe`.
- **Linux (`x86_64`):** `StareDuel3D_Linux.tar.gz` → descomprimir (`tar -xzf StareDuel3D_Linux.tar.gz`) y ejecutar `./jugar_stare_duel.sh`.

> Abre **Steam** antes de iniciar el juego para usar invitaciones y salas online de Steam (usa `AppID 480 / Spacewar`).

## 7 Modos de Juego
1. **Duelo Clásico:** 2 Pistoleros PvP (USP-S `20` cuerpo / `50` cabeza) contra 1 Ente inmortal que ve a través de las paredes y se congela al mirarlo (conservando su inercia al descongelarse). Si un pistolero mata al otro debe sobrevivir `25s` al Ente para ganar la ronda; el Ente gana la partida con `5` puntos.
2. **Pilla-Pilla:** Velocidad de parkour igualada (`330 u/s` base, `640 u/s` bhop/walljump), mapa aleatorio distinto cada ronda, sin disparos; mirar al Ente lo congela `2s` seguidos de `2s` de inmunidad.
3. **Patata Caliente:** Velocidad igualada (`640 u/s`) y bomba de `40s` en el Ente; al pillar a un corredor se intercambian los roles al instante (`1.8s` de freno para dejar escapar). Quien sea el Ente a `0s` explota.
4. **Cooperativo: Balizas (2 vs 1):** Sin fuego amigo; activad 5 balizas luminosas (`3s` cada una) mientras uno congela al Ente y el otro captura o revive al compañero derribado (`2s`).
5. **Apagón:** Oscuridad total. Enciende/apaga tu linterna (`Click Der` / `L`): solo congelas al Ente si le iluminas con la linterna, mientras el Ente recibe pulsos de rayos X cada `4s`.
6. **Una Bala:** USP-S letal de `1` bala (`100` daño a cuerpo o cabeza) y `2.8s` de recarga.
7. **Zona Maldita:** Rey de la colina con zona dorada rotativa cada `20s`; el primer pistolero en acumular `25s` dentro gana la ronda.

## Características destacadas
- **Lobby 3D en vivo** con los 3 personajes del escuadrón en pedestales iluminados, giro 360° y pestaña **Taquilla** con zoom.
- **16 personajes** (8 Agentes + 8 Entes), cada uno con habilidad única `[E]`, más 8 modelos de **Sport Gloves** de CS2 y acabados de **USP-S**.
- **11 mapas** con texturas procedurales ligeras (incluyendo *Laboratorio Springs* exclusivo con jump pads y *Debug Lab*).
- **Modo espectador** al morir (`Click Izq / Der / Espacio` para cambiar de jugador).
- **Optimizado para cualquier PC:** presets gráficos **Bajo / Medio / Alto**, MSAA (`OFF / 2x / 4x`), escala de resolución 3D (`65%–100%`), Sombras, Bloom, VSync, limitador interno de FPS y **controles 100% remapeables**.

## Controles por defecto
| Acción | Tecla |
|---|---|
| Moverse | `W A S D` |
| Saltar / Bhop / Walljump | `Espacio` / `Rueda ↓` |
| Agacharse | `Ctrl` |
| Disparar / Pillar | `Click Izquierdo` |
| Linterna Táctica | `Click Derecho` / `L` |
| Recargar | `R` |
| Habilidad del personaje | `E` / `Q` |
| Marcador | `Tab` |
| Menú de Pausa / Gráficos / Teclas | `Esc` |

## Abrir en Godot
Requiere **Godot 4.8** (y **Git LFS** al clonar para descargar los modelos `.fbx`/`.glb` y las librerías de GodotSteam):
```bash
git lfs install
git clone https://github.com/bouet21/stare-duel-3d.git
```
