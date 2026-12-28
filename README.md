# NEON STRIKE

An original 3D car-football prototype built with Godot 4.8.

## Included
- Real 3D arena with field markings, stands, roof trusses, lighting and goal nets.
- Sports-car style player and CPU vehicles built from 3D meshes.
- Rigid-body football with bounce and spin.
- 1v1 quick match, score tracking and a three-minute timer.
- Nitro boost, jump, garage paint selection, graphics presets and pause menu.
- Windows x64 export through GitHub Actions.

## Controls
- W / S: accelerate / reverse
- A / D: steer
- Shift: boost
- Space: jump
- Escape: pause

## Open in Godot
1. Install Godot 4.8 Standard (not .NET).
2. Import this repository folder.
3. Run main.tscn or press F6 after opening the project.

The project uses the Compatibility renderer to support OpenGL 3.3-class hardware. On a lower-end laptop, choose Settings then Performance.

## Download the Windows executable
Every push to main or neon-strike starts the Build Windows Game workflow.
Open the repository Actions tab, choose the latest successful run, and download the NEON_STRIKE-Windows-x64 artifact.

The executable is self-contained with the project data embedded. The exact size depends on the engine export template and bundled assets.

## Notes
This is an early playable vertical slice, not a commercial Rocket League clone. It uses original project code and generated 3D geometry; it does not include Rocket League names, logos, vehicles, or proprietary assets.
