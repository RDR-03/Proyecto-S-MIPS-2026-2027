# Prueba de cache (C9): lecturas repetidas y conflicto de indice.
# Instrucciones: lw, la, add, addi, slti, beq, bne, sll, srl, j, jal, jr, syscall (11 y 10).
# Casos: (1) lecturas repetidas de una misma palabra (acierto tras el primer fallo);
#        (2) dos palabras con el mismo indice d[4:2] y distinta etiqueta d[13:5]
#            (0x2000 y 0x2020) leidas alternadamente: cada lectura expulsa a la otra.
        .data
w0:     .word 0x11111111
        .space 28
w1:     .word 0x22222222

        .text
main:   la   $s0, w0
        la   $s1, w1
        lw   $a0, 0($s0)             # fallo
        jal  ph
        lw   $a0, 0($s0)             # acierto
        jal  ph
        lw   $a0, 0($s0)             # acierto
        jal  ph
        jal  nl
        add  $s2, $zero, $zero       # suma alternando w0 y w1 (mismo indice)
        addi $s3, $zero, 2
bucle:  lw   $t0, 0($s0)
        add  $s2, $s2, $t0
        lw   $t1, 0($s1)
        add  $s2, $s2, $t1
        addi $s3, $s3, -1
        bne  $s3, $zero, bucle
        add  $a0, $s2, $zero         # 2 * (0x11111111 + 0x22222222) = 0x66666666
        jal  ph
        lw   $a0, 0($s1)
        jal  ph
        lw   $a0, 0($s0)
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
