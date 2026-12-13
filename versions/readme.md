# Route 2: Assembly Project

## How to Run
### Prerequisites
1. MARS or an equivalent software must have the ability to open a "BitMap Display" and the "Keyboard and Display MMIO Simulator".
2. For Bitmap Display, ensure that __both__ dimensions are set to 512 and the base (if different) set to 0x10010000.
3. Both tools MUST be connected before compiling and code execution.

## How to Move
This portion presumes that you followed the "Prerequisites".

1. Use WASD to move around
2. Use Space bar to shoot an enemy.
3. Cannot move in the walls.

## Cases
Generally speaking, there may be a way to test code by writing code to do so. However, we have opted to do this visually because of time constraints. A ✅ (checkmark emoji) shall signify that the test has passed and the ❌ shall signify a fail. These test cases also include normal and edge cases.

1. Shooting against a wall and ensuring the mechanic does not pass through the wall ✅
2. Shooting against an enemy ✅
3. Moving using W ✅
4. Moving using A ✅
5. Moving using S ✅
6. Moving using D ✅
7. Moving against a wall and ensuring that the character does not pass through ✅
8. Main Menu where the player can start a level ✅
9. Restart a level ✅
10. Main Menu where the player can quit ✅
