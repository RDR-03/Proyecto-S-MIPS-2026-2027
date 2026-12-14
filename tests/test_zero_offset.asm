# Cubre las filas de la tabla 3:
#   lw, sw : desplazamiento positivo y desplazamiento negativo.
#   $zero  : instrucciones que escriben en $zero; despues sigue valiendo 0.
# Instrucciones: la, addi, lui, lw, sw, add, slti, beq, bne, sll, srl, j, jal, jr, syscall (11 y 10).
        .data
datos:  .word 0x11111111, 0x22222222, 0x33333333

        .text
main:   la   $s0, datos
        addi $s0, $s0, 8             # $s0 apunta a la tercera palabra
        la   $s1, datos

        lw   $a0, -8($s0)            # 11111111
        jal  imprimir_hex
        lw   $a0, -4($s0)            # 22222222
        jal  imprimir_hex
        addi $t0, $zero, 0x55
        sw   $t0, -4($s0)            # sw con desplazamiento negativo
        lw   $a0, 4($s1)             # 00000055 (lw con desplazamiento positivo)
        jal  imprimir_hex
        sw   $t0, 8($s1)             # sw con desplazamiento positivo
        lw   $a0, 0($s0)             # 00000055
        jal  imprimir_hex
        jal  nueva_linea

        addi $zero, $zero, 123
        add  $a0, $zero, $zero       # 00000000
        jal  imprimir_hex
        lui  $zero, 0xffff
        add  $a0, $zero, $zero       # 00000000
        jal  imprimir_hex
        lw   $zero, 0($s1)
        add  $a0, $zero, $zero       # 00000000
        jal  imprimir_hex
        jal  nueva_linea

        addi $v0, $zero, 10
        syscall

# Imprime $a0 como 8 digitos hexadecimales y un espacio.
imprimir_hex:
        add  $t0, $a0, $zero
        addi $t1, $zero, 8
ih_bucle:
        srl  $t2, $t0, 28
        slti $t3, $t2, 10
        beq  $t3, $zero, ih_letra
        addi $a0, $t2, 48
        j    ih_imprime
ih_letra:
        addi $a0, $t2, 87
ih_imprime:
        addi $v0, $zero, 11
        syscall
        sll  $t0, $t0, 4
        addi $t1, $t1, -1
        bne  $t1, $zero, ih_bucle
        addi $a0, $zero, 32
        addi $v0, $zero, 11
        syscall
        jr   $ra

nueva_linea:
        addi $a0, $zero, 10
        addi $v0, $zero, 11
        syscall
        jr   $ra
