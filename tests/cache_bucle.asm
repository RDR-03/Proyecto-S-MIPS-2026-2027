# Prueba de cache (C9): un dato comparte linea con una instruccion del bucle que lo lee.
# Instrucciones: lw, lbu, la, add, addi, slti, beq, bne, sll, srl, j, jal, jr, syscall (11 y 10).
# Caso: (3) el vector ocupa 8 palabras consecutivas (0x2000..0x201c), es decir, los 8 indices
#       de la cache; el bucle de suma (instrucciones en 0x0000..) comparte indice con alguno
#       de sus elementos, asi que buscar la instruccion y leer el dato se expulsan mutuamente.
        .data
vec:    .word 1, 2, 3, 4, 5, 6, 7, 8

        .text
main:   addi $s4, $zero, 3           # tres pasadas sobre el vector
pasada: la   $s0, vec
        addi $s1, $zero, 8
        add  $s2, $zero, $zero
suma:   lw   $t0, 0($s0)             # dato (comparte indice con codigo)
        add  $s2, $s2, $t0
        addi $s0, $s0, 4
        addi $s1, $s1, -1
        bne  $s1, $zero, suma
        add  $a0, $s2, $zero         # 36 = 0x24 en cada pasada
        jal  ph
        addi $s4, $s4, -1
        bne  $s4, $zero, pasada
        jal  nl
        la   $s0, vec
        lbu  $a0, 16($s0)            # byte bajo de vec[4] = 5
        jal  ph
        lw   $a0, 28($s0)            # vec[7] = 8
        jal  ph
        jal  nl
        addi $v0, $zero, 10
        syscall

ph:     add  $t3, $a0, $zero
        addi $t4, $zero, 8
phl:    srl  $t5, $t3, 28
        slti $t6, $t5, 10
        beq  $t6, $zero, pha
        addi $a0, $t5, 48
        j    phi
pha:    addi $a0, $t5, 87
phi:    addi $v0, $zero, 11
        syscall
        sll  $t3, $t3, 4
        addi $t4, $t4, -1
        bne  $t4, $zero, phl
        addi $a0, $zero, 32
        addi $v0, $zero, 11
        syscall
        jr   $ra

nl:     addi $a0, $zero, 10
        addi $v0, $zero, 11
        syscall
        jr   $ra
