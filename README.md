# GRADIENT MASTER

## Overview

Gradient Master is an experimental puzzle game developed in Godot 4 where the player interacts with a simplified neural network and attempts to minimize the error between the network output and a target value.

The project combines:

* educational visualization,
* puzzle-solving mechanics,
* and cyberpunk-inspired interface design.

Rather than teaching machine learning through equations alone, the game attempts to transform optimization and feedback propagation into an interactive experience.

---

## Core Gameplay

The player manipulates the input nodes of a neural network using mouse interactions.

Each modification changes:

* hidden activations,
* network output,
* and the global error.

The objective is to bring the OUTPUT value as close as possible to the TARGET before running out of available moves.

The game provides immediate visual feedback:

* green signals → good move,
* red signals → bad move,
* blue signals → neutral move.

---

## Features

* Interactive neural network visualization
* Real-time output computation
* Hidden layer simulation
* Signal pulse animations
* Dynamic feedback coloring
* Multiple difficulty modes
* Fullscreen support
* Mouse capture system
* Minimal cyberpunk UI
* Combo system
* Error-based progression feedback

---

## Controls

| Action              | Input       |
| ------------------- | ----------- |
| Increase node value | Left Click  |
| Decrease node value | Right Click |
| Restart level       | R           |
| Open menu           | ESC         |

---

## Difficulty Modes

### Easy

* More available moves
* Higher tolerance
* Easier optimization targets

### Medium

* Balanced gameplay experience

### Hard

* Limited moves
* Tight tolerance
* Requires precise optimization

---

## Technical Details

Engine:

* Godot 4.x

Language:

* GDScript

Main systems:

* Neural network simulation
* UI management
* Signal propagation effects
* Tween animations
* Dynamic difficulty balancing

---

## Neural Network Structure

The network architecture currently includes:

* 3 input nodes
* 2 hidden nodes
* 1 output node

Each hidden node computes:

sigmoid(sum(inputs + bias))

The output node computes:

sigmoid(sum(hidden_outputs + bias))

The player indirectly controls the final output through manipulation of the input node values.

---

## Visual Design

The visual identity is inspired by:

* futuristic control systems,
* neural activity visualizations,
* cyberpunk interfaces,
* sci-fi data displays.

Color coding:

* blue → neutral signal
* green → positive optimization
* red → negative optimization
* violet → hidden neural layers

---

## Educational Objective

The project does not aim to reproduce accurate machine learning training algorithms.

Instead, the objective is to create intuition and interaction around concepts such as:

* optimization,
* feedback propagation,
* hidden layers,
* activation functions,
* error minimization.

---

## Future Improvements

Planned or possible future additions:

* simplified backpropagation system
* procedural adaptive soundtrack
* XR / AR implementation
* mobile version
* larger neural architectures
* scoring system
* competitive optimization mode
* dynamic audio feedback

---

## Android / Mobile AR Notes

The project now includes a conservative mobile layer:

* `mobile_ui.gd` provides a phone-first HUD, hamburger menu, large `+` / `-` touch controls, and the `ATTIVA RETE` button.
* `touch_input_manager.gd` selects input nodes through tap raycasts, then reuses the existing node value logic.
* `ar_manager.gd` keeps AR setup separate from gameplay and falls back to a simulated AR-ready mode when real AR is unavailable.

For Android export:

* Use a portrait-friendly or sensor orientation export.
* Keep the GL Compatibility renderer for broad mobile support.
* Enable the Android camera permission in the export preset if real camera/AR support is added.
* Install and configure an AR/OpenXR/ARCore-compatible Godot plugin before expecting real camera passthrough or plane detection.

Without a real AR plugin, pressing `ATTIVA RETE` starts the fallback mode: the network is placed in front of the standard 3D camera and the game remains playable.

---

## Credits

Created with:

* Godot Engine
* GDScript

Inspired by:

* neural network visualization systems
* cyberpunk UI design
* experimental educational games

---

## License

This project is intended for educational and experimental purposes.
