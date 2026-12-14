# Prueba de cache (C9): leer, modificar con sw (y con sb) y volver a leer.
# Instrucciones: lw, lb, lbu, sw, sb, la, lui, ori, add, addi, slti, beq, bne, sll, srl, j, jal, jr, syscall.
# Casos: (4) palabra leida, modificada con sw y vuelta a leer (la escritura invalida la linea);
#        igual con sb en las cuatro posiciones; escribir en una palabra de distinta etiqueta
#        pero mismo indice no debe alterar la palabra que sigue en la cache.
        .data
pal:    .word 0x01020304
        .space 28
otra:   .word 0xa5a5a5a5

        .text
main:   la   $s0, pal
        la   $s1, otra
        lw   $a0, 0($s0)             # fallo: la linea 0 queda cargada
        jal  ph
        lui  $t0, 0xdead
        ori  $t0, $t0, 0xbeef
        sw   $t0, 0($s0)             # modifica y debe invalidar
        lw   $a0, 0($s0)
        jal  ph
        lw   $a0, 0($s0)             # otra lectura (acierto)
        jal  ph
        jal  nl
        addi $t1, $zero, 0x11        # sb en las cuatro posiciones, releyendo con lw
        sb   $t1, 0($s0)
        lw   $a0, 0($s0)
        jal  ph
        addi $t1, $zero, 0x22
        sb   $t1, 1($s0)
        lw   $a0, 0($s0)
        jal  ph
        addi $t1, $zero, -1
        sb   $t1, 2($s0)
        lw   $a0, 0($s0)
        jal  ph
        addi $t1, $zero, 0x44
        sb   $t1, 3($s0)
        lw   $a0, 0($s0)
        jal  ph
        jal  nl
        lw   $a0, 0($s1)             # misma linea 0, otra etiqueta: expulsa a pal
        jal  ph
        sw   $t0, 0($s0)             # etiqueta distinta a la de la linea: no invalida otra
        lw   $a0, 0($s1)             # sigue valiendo 0xa5a5a5a5 (acierto)
        jal  ph
        lb   $a0, 2($s0)             # byte 2 = 0xad: lb extiende el signo (ffffffad)
        jal  ph
        lbu  $a0, 2($s0)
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
