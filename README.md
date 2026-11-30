# Shellvive

Eat jellyfish. Dodge plastic. Stay alive.

Shellvive is a single-player 2D survival game about a sea turtle in a polluted ocean. Yangli Deng and Sarah Ali developed it for the Game Development for Social Good course at the University of Latvia.

The final project uses Godot 4.6.3 and GDScript and targets Windows PC.

## Run from source

1. Download or clone this repository.
2. Open Godot 4.6.3 and import `project.godot`.
3. Wait for the assets to finish importing.
4. Press F5 to play.

## Windows version

1. Download `Shellvive_Final_Windows.zip` from the [Releases page](https://github.com/YangliDeng/Shellvive/releases) when the final Windows package is available.
2. Extract the entire ZIP into one folder.
3. Launch `Shellvive.exe` with `Shellvive.pck` in the same folder.

The Windows build runs without Godot.

## How to play

- Move with WASD.
- If a fishing net catches the turtle, tap Space repeatedly to escape. Tearing it collects any jellyfish trapped inside.
- Eat jellyfish to restore survival and collect points. Normal jellyfish give 10 points and large jellyfish give 30.
- Avoid plastic that reduces survival or adds a stacking movement slowdown.
- Watch the shark's one-second warning and dodge its single charge.
- Collect seabed supply boxes to choose one of two face-down cards. The game pauses while you pick, and your first box includes Tailwind among the choices.
- Store up to two cards. Replace a card or skip the offer when the inventory is full.
- Click an occupied card slot to use it. Rescue removes attached plastic, Cleanup clears floating plastic and nets, Tailwind speeds up background scrolling and favors jellyfish for 30 seconds, and Turtle Strength cuts the current net escape to five total Space presses.
- A card is consumed only when its effect can be applied.

The survival bar drains over time. Use Esc to open the pause menu. When the run ends, the results show your score and let you restart or return to the main menu.

The main menu has **Start**, **Tutorial**, and **Demo**. Tutorial explains the controls and hazards. Demo lets you trigger specific encounters and equip cards for presentations.

## Features

- Sharks warn before charging and can turn to follow a dodge. Swimming, scrolling and hazards get faster throughout the run.
- Seabed litter, oil tanks and dead sharks start appearing after two minutes. Pollution increases at four and six minutes, and an oil-tank stretch is followed by a dead-shark stretch.
- Hand-drawn fishing nets start off-screen to the right, then drift left and can drag the turtle, jellyfish, and sharks out of view.
- The turtle, shark, background, jellyfish and supply box use hand-drawn artwork.
- Starvation, plastic, sharks, cargo and fishing nets each have a skippable illustrated ending.

The dead shark is part of the background. Cleanup removes gameplay hazards, while the pollution scene remains.

## Social good

The project mainly supports SDG 14: Life Below Water. Plastic affects survival and movement, making food harder to reach and hazards harder to avoid. Limited assistance cards make the player decide when to use help while pollution continues to appear.

The game aims to raise awareness of marine pollution. Its educational impact has not yet been measured in a player study.

## Final submission

- [Final presentation (PDF)](doc/Shellvive_Final_Presentation.pdf)
- [Final project report (PDF)](doc/Shellvive_Final_Report.pdf)

## Team contributions

Yangli Deng and Sarah Ali each contributed 50% of the project.

### Yangli Deng

- Drew and implemented the shark.
- Coloured the turtle drawing.
- Drew the supply box.

### Sarah Ali

- Drew the turtle.
- Drew the ocean background.
- Drew the jellyfish.

## AI usage

ChatGPT and Codex assisted with GDScript, visual effects, debugging and automated checks. OpenAI ImageGen helped prepare some sprites and colour selected card and comic art from the team's drawings. The team reviewed the results in Godot and made the final gameplay and visual decisions.

The [original proposal](Shellvive_Proposal.md) records earlier ideas. Current behaviour is defined by the scripts and scene settings.
