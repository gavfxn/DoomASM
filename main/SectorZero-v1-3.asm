# SECTOR ZERO | CS240 Doom-inspired movement and firing prototype
# MARS 4.5, default memory configuration, extended instructions enabled.
# Assemble. In Tools > Bitmap Display set BOTH unit dimensions to 8,
# BOTH display dimensions to 512, and the base to 0x10010000 (static data).
# Connect it AND Tools > Keyboard and Display MMIO Simulator to MIPS.
# Run, click the lower keyboard area in the MMIO tool, and press Enter to start.
# WASD moves and aims. Space fires. Try Space at spawn to hit the red target.
# Reach the green lift. R restarts the level. M returns to the menu. Q quits.

.data 0x10010000
# 64 x 64 display units, one RGB word per unit. Keep this first.
framebuffer: .space 16384
playerX:     .word 1
playerY:     .word 1
aimDX:       .word 1           # Start facing right.
aimDY:       .word 0
levelClear:  .word 0
inMenu:      .word 1

# Each map row occupies 16 bytes (no null terminator).
# '#' is a bulkhead, '.' is deck plating, 'T' is a target, 'E' is the lift.
level:
    .ascii "################"
    .ascii "#..."
practiceTarget: .ascii "."    # Column 4 of row 1. Restart restores this byte.
    .ascii ".#........#"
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

enemy1X: .word 4
enemy1Y: .word 1
enemy1aimDX: .word 0
enemy1aimDY: .word 1
enemy1Dead: .word 0
lastSysTime: .word 0


palette:
    .word 0x141c24, 0x1c2730, 0x253139   # 0-2 deck and seams
    .word 0x422d2e, 0x76443a, 0xa46146   # 3-5 bulkhead steel
    .word 0x46e2df, 0xd2fff3, 0x096874   # 6-8 suit, visor, boots
    .word 0x164338, 0x48d273, 0xbaf983   # 9-11 lift and lights
    .word 0xe44838                      # 12 practice target
floorSprite: .byte 1,1,1,0, 1,1,1,0, 1,1,2,0, 0,0,0,0
wallSprite:  .byte 5,5,5,3, 5,4,4,3, 4,4,4,3, 3,3,3,3
suitSprite:  .byte 0,6,6,0, 0,7,7,0, 6,8,8,6, 0,6,6,0
liftSprite:  .byte 9,10,10,9, 10,9,9,10, 10,9,9,10, 9,10,10,9
clearSprite: .byte 9,9,9,11, 9,9,11,9, 11,9,11,9, 9,11,9,9
targetSprite: .byte 1,12,12,0, 12,7,7,12, 12,7,7,12, 0,12,12,0
menuMessage: .asciiz "\nSECTOR ZERO\nEnter: start a new game   Q: quit\n"
intro:       .asciiz "WASD: move/aim   Space: fire   R: restart   M: main menu   Q: quit\nTry Space to hit the red target, then reach the green extraction lift.\n"
winMessage:  .asciiz "SECTOR CLEAR. Lift online. R: play again   M: main menu   Q: quit\n"

# Menu rectangles: x, y, width, height, palette index (in display units).
menuRects:
    .byte 0,0,64,64,0            # Background
    .byte 8,34,48,1,2            # Divider below title
    .byte 8,34,10,1,6
    .byte 8,39,24,9,6            # Enter keycap
    .byte 8,51,24,9,2            # Q keycap
menuRectsEnd:

# Menu labels: x, y, scale (1 or 2), palette index, then uppercase text.
menuLabels:
    .byte 8,7,2,7
    .asciiz "SECTOR"
    .byte 8,20,2,6
    .asciiz "ZERO"
    .byte 11,41,1,0
    .asciiz "ENTER"
    .byte 36,41,1,7
    .asciiz "START"
    .byte 18,53,1,7
    .asciiz "Q"
    .byte 36,53,1,7
    .asciiz "QUIT"
menuLabelsEnd:

# Three-bit rows, top to bottom, for each 3x5 uppercase glyph.
menuFont:
    .byte 2,5,7,5,5   # A
    .byte 6,5,6,5,6   # B
    .byte 7,4,4,4,7   # C
    .byte 6,5,5,5,6   # D
    .byte 7,4,6,4,7   # E
    .byte 7,4,6,4,4   # F
    .byte 7,4,5,5,7   # G
    .byte 5,5,7,5,5   # H
    .byte 7,2,2,2,7   # I
    .byte 1,1,1,5,7   # J
    .byte 5,5,6,5,5   # K
    .byte 4,4,4,4,7   # L
    .byte 5,7,7,5,5   # M
    .byte 5,7,7,7,5   # N
    .byte 7,5,5,5,7   # O
    .byte 7,5,7,4,4   # P
    .byte 7,5,5,7,1   # Q
    .byte 6,5,6,5,5   # R
    .byte 7,4,7,1,7   # S
    .byte 7,2,2,2,2   # T
    .byte 5,5,5,5,7   # U
    .byte 5,5,5,5,2   # V
    .byte 5,5,7,7,5   # W
    .byte 5,5,2,5,5   # X
    .byte 5,5,2,2,2   # Y
    .byte 7,1,2,4,7   # Z

.text
.globl main
main:
main_menu:
    li    $t0, 1
    sw    $t0, inMenu
    li    $v0, 4
    la    $a0, menuMessage
    syscall
    jal   draw_menu
    nop
    j     poll_keyboard
    nop

menu_key:
    beq   $t1, 10, start_game   # Accept LF and CR from the MMIO keyboard.
    nop
    bne   $t1, 13, poll_keyboard
    nop
start_game:
    sw    $zero, inMenu
    li    $v0, 4
    la    $a0, intro
    syscall

restart:
 # Clear the enemy's current map location
    lw   $t0, enemy1X
    lw   $t1, enemy1Y

    sll  $t2, $t1, 4
    addu $t2, $t2, $t0

    li   $t3, '.'
    sb   $t3, level($t2)

    # Restore the original target location
    li   $t0, 'T'
    sb   $t0, practiceTarget
    li    $t0, 1
    sw    $t0, playerX
    sw    $t0, playerY
    sw    $t0, aimDX
    sw    $zero, aimDY
    sw $t0, enemy1Y
    li $t0, 4
    sw $t0, enemy1X
    li $t0, 1
    sw $t0, enemy1aimDY
    sw $zero, enemy1aimDX
    sw $zero, enemy1Dead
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
    j enemy_movement
    nop
enemy_movement:
    # Do not move or draw enemies while in the menu
    lw   $t0, inMenu
    bnez $t0, poll_keyboard
    nop
    
    # Do not move or draw enemies if they are dead
    lw $t0, enemy1Dead
    bnez $t0, poll_keyboard
    nop

    # Get current system time
    li   $v0, 30
    syscall

    lw   $t0, lastSysTime
    li   $t1, 500
    sub  $t2, $a0, $t0
    ble  $t2, $t1, poll_keyboard
    nop

    sw   $a0, lastSysTime
    calculate_movement_offset:
	lw $t0, enemy1X
	lw $t1, enemy1Y
	li $t2, 16
	mul $t2, $t1, $t2
	add $t2, $t2, $t0 #Finish Calculting offset
	move $t5, $t2
	li $t3, '.'
	sb $t3, level($t2)
	lw $t3, enemy1aimDX
	add $t2, $t2, $t3
	lw $t3, enemy1aimDY
	li $t4, 16
	mul $t3, $t3, $t4
	add $t2, $t2, $t3 #Calculated Offset of Potential Enemy Movement
	
	    # $t2 = monster's proposed map offset

    # Calculate player's map offset
    lw   $t0, playerX
    lw   $t1, playerY

    sll  $t9, $t1, 4          # playerY * 16
    addu $t9, $t9, $t0        # player offset = y * 16 + x

    # Check whether monster is moving into player
    beq  $t2, $t9, enemy_hit_player
    nop
    
    
	lb $t3, level($t2)
	li $t4, '.'
	bne $t3, $t4, change_enemy_direction
	    # Mark the new location on the map
    li   $t4, 'T'
    sb   $t4, level($t2)

    # Save the enemy's old coordinates
    lw   $t6, enemy1X
    lw   $t7, enemy1Y

    # Calculate and store the new X coordinate
    lw   $t0, enemy1aimDX
    addu $t8, $t6, $t0
    sw   $t8, enemy1X

    # Calculate and store the new Y coordinate
    lw   $t0, enemy1aimDY
    addu $t8, $t7, $t0
    sw   $t8, enemy1Y

    # Redraw the old position as terrain
    move $a0, $t6
    move $a1, $t7
    jal  draw_terrain
    nop

    # Redraw the new position as the enemy
    lw   $a0, enemy1X
    lw   $a1, enemy1Y
    jal  draw_terrain
    nop

    j    poll_keyboard
    nop
    
enemy_hit_player:
	j main_menu
	nop
	
change_enemy_direction:
	li   $a0, 0        # Random generator ID
	li   $a1, 2        # Range: 0 or 1
	li   $v0, 42       # MARS random integer range syscall
	syscall            # $a0 becomes 0 or 1
	
	move $t2, $a0
	
	# Generate either -1 or 1
	# Result is stored in $t0

	li   $a0, 0        # Random generator ID
	li   $a1, 2        # Range: 0 or 1
	li   $v0, 42       # MARS random integer range syscall
	syscall            # $a0 becomes 0 or 1

	sll  $t0, $a0, 1   # 0 -> 0, 1 -> 2
	addi $t0, $t0, -1  # 0 -> -1, 2 -> 1
	li $t3, 0
	
	bne $t2, $t3, change_y_direction
	sw $t0, enemy1aimDX
	sw $t3, enemy1aimDY
	
	j calculate_movement_offset
	nop
	change_y_direction:
	sw $t0, enemy1aimDY
	sw $t3, enemy1aimDX
	j calculate_movement_offset
	nop
	
	

	
	
	
	

read_key:
    lw    $t1, 4($t0)          # Reading receiver data acknowledges the key.
    ori   $t2, $t1, 0x20       # Keep the raw Enter code for the menu.
    beq   $t2, 'q', quit
    nop
    lw    $t3, inMenu
    bnez  $t3, menu_key
    nop
    move  $t1, $t2
    beq   $t1, 'm', main_menu
    nop
    beq   $t1, 'r', restart
    nop
    lw    $t2, levelClear
    bnez  $t2, poll_keyboard
    nop
    beq   $t1, 0x20, fire       # ASCII Space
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
    # Save the requested direction even when a wall or target blocks movement.
    lw    $a0, playerX
    lw    $a1, playerY
    subu  $t0, $t3, $a0
    sw    $t0, aimDX
    subu  $t0, $t4, $a1
    sw    $t0, aimDY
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
    beq   $t1, 'T', main_menu
    nop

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

# Fire one hitscan shot. $s0/$s1 start at the suit, $s2/$s3 hold its
# direction, and $s4 counts the tiles to flash and then repaint.
fire:
    lw    $s0, playerX
    lw    $s1, playerY
    lw    $s2, aimDX
    lw    $s3, aimDY
    move  $s4, $zero
    move  $t3, $s0
    move  $t4, $s1
shot_step:
    addu  $t3, $t3, $s2
    addu  $t4, $t4, $s3
    sltiu $t0, $t3, 16
    beqz  $t0, shot_flash
    nop
    sltiu $t0, $t4, 16
    beqz  $t0, shot_flash
    nop
    sll   $t0, $t4, 4
    addu  $t0, $t0, $t3
    lbu   $t1, level($t0)
    beq   $t1, '#', shot_flash
    nop
    addiu $s4, $s4, 1
    bne   $t1, 'T', shot_step
    nop
    li    $t1, '.'              # The first target absorbs the shot.
    sb    $t1, level($t0)
    li $t1, 1
    sw $t1, enemy1Dead

shot_flash:
    # Start at unit (1,1) in the suit tile. Take one unit step for the
    # muzzle flash, then four per traversed tile. Even a blocked shot flashes.
    la    $t0, framebuffer
    sll   $t1, $s1, 10
    addu  $t0, $t0, $t1
    sll   $t1, $s0, 4
    addu  $t0, $t0, $t1
    addiu $t0, $t0, 260         # One display row (256 bytes) plus one unit.
    sll   $t1, $s2, 2
    sll   $t2, $s3, 8
    addu  $t1, $t1, $t2        # Signed byte stride: dx * 4 + dy * 256.
    sll   $t2, $s4, 2
    addiu $t2, $t2, 1
    li    $t3, 0xffdf62
shot_pixel:
    addu  $t0, $t0, $t1
    sw    $t3, 0($t0)
    addiu $t2, $t2, -1
    bnez  $t2, shot_pixel
    nop
    li    $v0, 32
    li    $a0, 80              # Hold the full tracer on screen for 80 ms.
    syscall

    move  $a0, $s0
    move  $a1, $s1
    la    $a2, suitSprite
    jal   draw_tile
    nop
shot_restore:
    beqz  $s4, poll_keyboard
    nop
    addu  $s0, $s0, $s2
    addu  $s1, $s1, $s3
    move  $a0, $s0
    move  $a1, $s1
    jal   draw_terrain
    nop
    addiu $s4, $s4, -1
    j     shot_restore
    nop

# Draw the title screen once on entry. The keyboard loop leaves it in place.
draw_menu:
    la    $a0, menuRects
    la    $a1, menuRectsEnd
menu_rect:
    lbu   $t0, 0($a0)           # x
    lbu   $t1, 1($a0)           # y
    sll   $t0, $t0, 2
    sll   $t1, $t1, 8
    addu  $t0, $t0, $t1
    la    $t1, framebuffer
    addu  $t0, $t0, $t1        # First unit of current row
    lbu   $t2, 2($a0)           # Width
    lbu   $t3, 3($a0)           # Remaining rows
    lbu   $t4, 4($a0)
    sll   $t4, $t4, 2
    lw    $t4, palette($t4)
menu_rect_row:
    move  $t5, $t0
    move  $t6, $t2
menu_rect_pixel:
    sw    $t4, 0($t5)
    addiu $t5, $t5, 4
    addiu $t6, $t6, -1
    bnez  $t6, menu_rect_pixel
    nop
    addiu $t0, $t0, 256
    addiu $t3, $t3, -1
    bnez  $t3, menu_rect_row
    nop
    addiu $a0, $a0, 5
    bne   $a0, $a1, menu_rect
    nop

    la    $a0, menuLabels
menu_label:
    lbu   $t0, 0($a0)
    lbu   $t1, 1($a0)
    sll   $t0, $t0, 2
    sll   $t1, $t1, 8
    addu  $t0, $t0, $t1
    la    $a1, framebuffer
    addu  $a1, $a1, $t0        # Top-left unit of the current glyph
    lbu   $a3, 2($a0)           # Scale 1 for controls, 2 for the title
    lbu   $t0, 3($a0)
    sll   $t0, $t0, 2
    lw    $a2, palette($t0)
    sll   $t7, $a3, 8           # Scaled row stride, in bytes
    sll   $t8, $a3, 2           # Scaled column stride
    addiu $a0, $a0, 4
menu_char:
    lbu   $t0, 0($a0)
    addiu $a0, $a0, 1
    beqz  $t0, menu_label_end
    nop
    addiu $t0, $t0, -65         # Glyph offset = (letter - 'A') * 5
    sll   $t1, $t0, 2
    addu  $t1, $t1, $t0
    la    $t0, menuFont
    addu  $t1, $t1, $t0
    move  $t2, $a1
    li    $t3, 5
menu_glyph_row:
    lbu   $t4, 0($t1)
    move  $t6, $t2
    li    $t5, 4                # Three columns, leftmost bit first
menu_glyph_pixel:
    and   $t0, $t4, $t5
    beqz  $t0, menu_glyph_next
    nop
    sw    $a2, 0($t6)
    beq   $a3, 1, menu_glyph_next
    nop
    sw    $a2, 4($t6)           # Complete a 2x2 title pixel
    sw    $a2, 256($t6)
    sw    $a2, 260($t6)
menu_glyph_next:
    addu  $t6, $t6, $t8
    srl   $t5, $t5, 1
    bnez  $t5, menu_glyph_pixel
    nop
    addiu $t1, $t1, 1
    addu  $t2, $t2, $t7
    addiu $t3, $t3, -1
    bnez  $t3, menu_glyph_row
    nop
    sll   $t0, $t8, 2           # Three columns plus one column of spacing
    addu  $a1, $a1, $t0
    j     menu_char
    nop
menu_label_end:
    la    $t0, menuLabelsEnd
    bne   $a0, $t0, menu_label
    nop
    jr    $ra
    nop

# Draw the 256 terrain tiles. $s0 survives each call to draw_tile.
draw_level:
    addiu $sp, $sp, -8
    sw    $ra, 4($sp)
    sw    $s0, 0($sp)
    li    $s0, 0
level_loop:
    andi  $a0, $s0, 15         # x = tile index % 16
    srl   $a1, $s0, 4          # y = tile index / 16
    jal   draw_terrain
    nop
    addiu $s0, $s0, 1
    blt   $s0, 256, level_loop
    nop
    lw    $s0, 0($sp)
    lw    $ra, 4($sp)
    addiu $sp, $sp, 8
    jr    $ra
    nop

# draw_terrain($a0 = tile x, $a1 = tile y). Draw the current map byte.
draw_terrain:
    sll   $t0, $a1, 4
    addu  $t0, $t0, $a0
    lbu   $t0, level($t0)
    la    $a2, wallSprite
    beq   $t0, '#', draw_tile
    nop
    la    $a2, liftSprite
    beq   $t0, 'E', draw_tile
    nop
    la    $a2, targetSprite
    beq   $t0, 'T', draw_tile
    nop
    la    $a2, floorSprite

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
