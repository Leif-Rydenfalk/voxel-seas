# Voxel Seas

A small browser voxel world: islands, animated sea, and a ship, drawn with three.js. An early prototype.

Run it: `./serve.sh`, then open http://127.0.0.1:8850. Click to capture the mouse. WASD move, Space and C up and down, Shift fast.

On a phone or tablet: a thumb stick on the left flies, a drag anywhere else looks around, and Up, Down and Fast sit bottom right. Touch devices also render below screen resolution and stream fewer chunks, so the frame rate holds. Append `?touch=1` or `?touch=0` to force either set of controls, and `?rs=` to set the render scale.

Licence: [AGPL-3.0](LICENSE). three.js in `vendor/` is under its MIT licence.
