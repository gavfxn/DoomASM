# SECTOR ZERO | CS240 Doom-inspired movement prototype
# MARS 4.5, default memory configuration, extended instructions enabled.
# Assemble. In Tools > Bitmap Display set BOTH unit dimensions to 8,
# BOTH display dimensions to 512, and the base to 0x10010000 (static data).
# Connect it AND Tools > Keyboard and Display MMIO Simulator to MIPS.
# Run, then click the lower keyboard area in the MMIO tool and type WASD.
# Reach the green lift. R restarts/redraws the level. Q quits.



.data 0x10010000
# 64 x 64 display units, one RGB word per unit. Keep this first.
framebuffer: .space 16384
playerX:     .word 1
playerY:     .word 1
levelClear:  .word 0

# Each .ascii row is exactly 16 bytes (no null terminator).
# '#' is a bulkhead, '.' is deck plating, 'E' is the extraction lift.
level:
    .ascii "################"
    .ascii "#.....#........#"
    .ascii "#.....#..####..#"
    .ascii "#........#.....#"
    .ascii "###.####.#.###.#"
    .ascii "#...#....#...#.#"
    .ascii "#...#..####..#.#"
    .ascii "#......#.......#"
    .ascii "#.####.#.#####.#"
    .ascii "#....#...#.....#"
    .ascii "####.###.#.###.#"
    .ascii "#......#.#...#.#"
    .ascii "#.####.#.###.#.#"
    .ascii "#.#....#.....#.#"
    .ascii "#......#......E#"
    .ascii "################"

.align 2
palette:
    .word 0x141c24, 0x1c2730, 0x253139   # 0-2 deck and seams
    .word 0x422d2e, 0x76443a, 0xa46146   # 3-5 bulkhead steel
    .word 0x46e2df, 0xd2fff3, 0x096874   # 6-8 suit, visor, boots
    .word 0x164338, 0x48d273, 0xbaf983   # 9-11 lift and lights
floorSprite: .byte 1,1,1,0, 1,1,1,0, 1,1,2,0, 0,0,0,0
wallSprite:  .byte 5,5,5,3, 5,4,4,3, 4,4,4,3, 3,3,3,3
suitSprite:  .byte 0,6,6,0, 0,7,7,0, 6,8,8,6, 0,6,6,0
liftSprite:  .byte 9,10,10,9, 10,9,9,10, 10,9,9,10, 9,10,10,9
clearSprite: .byte 9,9,9,11, 9,9,11,9, 11,9,11,9, 9,11,9,9
intro:       .asciiz "SECTOR ZERO\nWASD: move   R: restart   Q: quit\nReach the green extraction lift.\n"
winMessage:  .asciiz "SECTOR CLEAR. Lift online. Press R to play again or Q to quit.\n"

.text
.globl main
main:
    li    $v0, 4
    la    $a0, intro
    syscall

restart:
    li    $t0, 1
    sw    $t0, playerX
    sw    $t0, playerY
    sw    $zero, levelClear
    jal   draw_level
    nop
    lw    $a0, playerX
    lw    $a1, playerY
    la    $a2, suitSprite
    jal   draw_tile
    nop

poll_keyboard:
    li    $t0, 0xffff0000      # Receiver control. Bit 0 means a key is ready.
    lw    $t1, 0($t0)
    andi  $t1, $t1, 1
    bnez  $t1, read_key
    nop
    li    $v0, 32              # Sleep 10 ms between empty polls.
    li    $a0, 10
    syscall
    j     poll_keyboard
    nop

read_key:
    lw    $t1, 4($t0)          # Reading receiver data acknowledges the key.
    ori   $t1, $t1, 0x20       # ASCII letter keys, upper or lower case.
    beq   $t1, 'q', quit
    nop
    beq   $t1, 'r', restart
    nop
    lw    $t2, levelClear
    bnez  $t2, poll_keyboard
    nop

    lw    $t3, playerX          # Proposed destination (column, row).
    lw    $t4, playerY
    beq   $t1, 'w', move_up
    nop
    beq   $t1, 's', move_down
    nop
    beq   $t1, 'a', move_left
    nop
    bne   $t1, 'd', poll_keyboard
    nop
    addiu $t3, $t3, 1
    j     try_move
    nop
move_up:
    addiu $t4, $t4, -1
    j     try_move
    nop
move_down:
    addiu $t4, $t4, 1
    j     try_move
    nop
move_left:
    addiu $t3, $t3, -1

try_move:
    # Unsigned bounds checks also reject negative coordinates.
    sltiu $t0, $t3, 16
    beqz  $t0, poll_keyboard
    nop
    sltiu $t0, $t4, 16
    beqz  $t0, poll_keyboard
    nop
    sll   $t0, $t4, 4           # Map byte offset = y * 16 + x.
    addu  $t0, $t0, $t3
    lbu   $t1, level($t0)
    beq   $t1, '#', poll_keyboard
    nop

    lw    $a0, playerX          # Erase the suit at its previous position.
    lw    $a1, playerY
    sw    $t3, playerX
    sw    $t4, playerY
    seq   $t2, $t1, 'E'
    sw    $t2, levelClear
    la    $a2, floorSprite      # A move can only originate on a floor tile.
    jal   draw_tile
    nop
    lw    $a0, playerX
    lw    $a1, playerY
    lw    $t0, levelClear
    bnez  $t0, extract
    nop
    la    $a2, suitSprite
    jal   draw_tile
    nop
    j     poll_keyboard
    nop

extract:
    la    $a2, clearSprite      # Light the lift with a green check mark.
    jal   draw_tile
    nop
    li    $v0, 4
    la    $a0, winMessage
    syscall
    j     poll_keyboard
    nop
quit:
    li    $v0, 10
    syscall

# Draw the 256 terrain tiles. $s0 survives each call to draw_tile.
draw_level:
    addiu $sp, $sp, -8
    sw    $ra, 4($sp)
    sw    $s0, 0($sp)
    li    $s0, 0
level_loop:
    andi  $a0, $s0, 15         # x = tile index % 16
    srl   $a1, $s0, 4          # y = tile index / 16
    lbu   $t0, level($s0)
    la    $a2, wallSprite
    beq   $t0, '#', paint_terrain
    nop
    la    $a2, liftSprite
    beq   $t0, 'E', paint_terrain
    nop
    la    $a2, floorSprite
paint_terrain:
    jal   draw_tile
    nop
    addiu $s0, $s0, 1
    blt   $s0, 256, level_loop
    nop
    lw    $s0, 0($sp)
    lw    $ra, 4($sp)
    addiu $sp, $sp, 8
    jr    $ra
    nop

# draw_tile($a0 = tile x, $a1 = tile y, $a2 = 16 palette indices)
# Each tile is 4x4 display units. Each display row occupies 64 * 4 bytes.
draw_tile:
    sll   $t0, $a1, 10         # y * 4 unit rows * 256 bytes
    sll   $t1, $a0, 4          # x * 4 unit columns * 4 bytes
    addu  $t0, $t0, $t1
    la    $t1, framebuffer
    addu  $t0, $t0, $t1
    la    $t1, palette
    li    $t2, 4
tile_row:
    li    $t3, 4
tile_pixel:
    lbu   $t4, 0($a2)
    sll   $t4, $t4, 2
    addu  $t4, $t4, $t1
    lw    $t5, 0($t4)
    sw    $t5, 0($t0)
    addiu $a2, $a2, 1
    addiu $t0, $t0, 4
    addiu $t3, $t3, -1
    bnez  $t3, tile_pixel
    nop
    addiu $t0, $t0, 240        # Finish the 256-byte stride after 16 drawn bytes.
    addiu $t2, $t2, -1
    bnez  $t2, tile_row
    nop
    jr    $ra
    nop
