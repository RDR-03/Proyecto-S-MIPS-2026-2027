# CPU multiciclo S-MIPS con caché

### Arquitectura de Computadoras, curso 2026–2027. Segunda convocatoria

**Nombre:** __________Omar A. Cuellar Ash__________

**Grupo:** ____C211____


## 1. Uso de VHDL
**Componentes en VHDL:** ninguno. `Register_File`, `ALU`, `Instruction_Decoder` y `Cache`
están construidos con componentes de Logisim Evolution 5.0.0. Así todo el diseño se puede
inspeccionar y simular en Logisim, sin depender de Questa.

**Jerarquía:** 

```text
Board
├── Clock, Button, LED (Halt), TTY       reloj, reset, aviso de parada y terminal
├── CPU
│   ├── Instruction_Decoder              op, funct -> clase, ALU_OP, TYPE_EXT, ILLEGAL
│   ├── Control_Unit                     FSM de 16 estados -> señales de control
│   ├── Branch_Control                   decide si se escribe el PC
│   └── Datapath                         PC, IR, A, B, ALUOut, MDR y multiplexores
│       ├── Register_File                banco de 32 registros
│       │   └── REG_Presets (x2)         registros con valor inicial
│       ├── ALU                          8 operaciones y señal Zero
│       └── Cache                        8 líneas de 1 palabra, correspondencia directa
└── Memory                               RAM de 4096 x 32 bits (16 KiB)
```

## 2. Ruta de datos

### 2.1 Diagrama

Los nombres entre corchetes son señales de control.

```text
          ┌─ /HIT ─┐
          ▼        │
RESET ─► FETCH ────┘
          │ HIT
          ▼
        DECODE ─┬─ IN_R ───────► EXE_R ─────┐
                ├─ IN_SHAMT ───► EXE_SH ────┼─► WB_ALU ───────────────────────┐
                ├─ IN_I ───────► EXE_I ─────┘                                 │
                ├─ LOAD/STORE ─► MEM_ADDR ──┬─ IN_STORE ─► MEM_Store ─────────┤
                │                           └─ IN_LOAD ──► MEM_RD ◄─┐         │
                │                                           │  └/HIT┘         │
                │                                           │ HIT             │
                │                                           └──► MEM_Load ────┤
                ├─ IN_BRANCH ──► BRANCH ──────────────────────────────────────┤
                ├─ IN_J ───────► JUMP ────────────────────────────────────────┤
                ├─ IN_JR ──────► JR ──────────────────────────────────────────┼─► FETCH
                ├─ IN_SYSCALL ─► SYSCALL ─┬─ v0=11 ─► PRINT ──────────────────┤
                │                         ├─ otro ────────────────────────────┘
                │                         └─ v0=10 ─┐
                └─ ILLEGAL ─────────────────────────┴─► HALT (hasta RESET)
```

`PC_WE = PC_WRITE + S_BRANCH · (BEQ · Zero + BNE · /Zero)` se calcula en
`Branch_Control`. Hay una sola ALU. El PC+4, los destinos de salto y las direcciones de
memoria se calculan en ella en ciclos distintos.

### 2.2 Subcircuito `Cache`

Caché unificada, de correspondencia directa y solo lectura, con 8 líneas de una palabra.

```text
ADDR[31:0] ─┬─ TAG   = ADDR[13:5]
            ├─ INDEX = ADDR[4:2]
            └─ ADDR[1:0] (no se usa)

INDEX ──► Decodificador 3:8 ──► I0..I7
             F_i    = I_i · FILL
             INV_i  = I_i · INVAL
             V_WE_i = F_i + INV_i

           ┌────────────────┬───────────────────┬─────────────────────────┐
           │ V_i (1 bit)    │ T_i (9 bits)      │ D_i (32 bits)           │
  línea i  │ WE = V_WE_i    │ WE = F_i          │ WE = F_i                │
           │ D  = /INVAL    │ D  = TAG          │ D  = MEM_RDATA          │
           │ RESET -> 0     │                   │                         │
           └────────┬───────┴─────────┬─────────┴────────────┬────────────┘
                    │                 │                      │
                MUX 8:1           MUX 8:1                MUX 8:1    selector: INDEX
                    │                 │                      │
                    │ V               ▼                      │
                    │         comparador T == TAG            └──► DATA
                    │                 ▼
                    └──────────────► AND
                                      │
                                      ▼
                                     HIT
```

Todos los registros cambian en el flanco de subida de `CLK`. `HIT` y `DATA` son
combinacionales. `IR` y el registro de carga (`MDR`) se cargan solo desde `DATA`.

## 3. Máquina de estados

El estado se guarda en un registro de 4 bits con reset asíncrono al estado 0. Un
decodificador 4:16 genera una señal por estado.

### 3.1 Diagrama

```text
                +--- /HIT ---+
                v            |
  RESET --> [0 FETCH] -------+
                | HIT
                v
            [1 DECODE] -- ILLEGAL ------------------------------> [15 HALT] (bucle)
                |
   IN_R -------> [2 EXE_R] ---+
   IN_SHAMT ---> [3 EXE_SH] --+--> [5 WB_ALU] --> FETCH
   IN_I -------> [4 EXE_I] ---+
   IN_LOAD/STORE -> [6 MEM_ADDR] -- IN_LOAD --> [7 MEM_RD] --HIT--> [8 MEM_Load] --> FETCH
                          |                      ^     |
                          |                      +-/HIT+
                          +-- IN_STORE --> [9 MEM_Store] --> FETCH
   IN_BRANCH --> [10 BRANCH] --> FETCH
   IN_J -------> [11 JUMP] ----> FETCH
   IN_JR ------> [12 JR] ------> FETCH
   IN_SYSCALL -> [13 SYSCALL] -- v0=11 --> [14 PRINT] --> FETCH
                          |-- v0=10 --> [15 HALT]
                          +-- otro  --> FETCH
```

### 3.2 Transiciones

| Estado (código) | Condición | Siguiente |
|:----------------|:----------|:----------|
| FETCH (0000) | HIT / no HIT | DECODE / FETCH |
| DECODE (0001) | ILLEGAL | HALT |
| | IN_R / IN_SHAMT / IN_I | EXE_R / EXE_SH / EXE_I |
| | IN_LOAD + IN_STORE | MEM_ADDR |
| | IN_BRANCH / IN_J / IN_JR | BRANCH / JUMP / JR |
| | IN_SYSCALL | SYSCALL |
| EXE_R (0010), EXE_SH (0011), EXE_I (0100) | siempre | WB_ALU |
| WB_ALU (0101) | siempre | FETCH |
| MEM_ADDR (0110) | IN_LOAD / IN_STORE | MEM_RD / MEM_Store |
| MEM_RD (0111) | HIT / no HIT | MEM_Load / MEM_RD |
| MEM_Load (1000), MEM_Store (1001) | siempre | FETCH |
| BRANCH (1010), JUMP (1011), JR (1100) | siempre | FETCH |
| SYSCALL (1101) | v0_is_11 / v0_is_10 / otro | PRINT / HALT / FETCH |
| PRINT (1110) | siempre | FETCH |
| HALT (1111) | siempre | HALT (hasta RESET) |

### 3.3 Cambios introducidos por la caché

| Señal o transición | Estados | Condición |
|:-------------------|:--------|:----------|
| `FILL` | FETCH, MEM_RD | `HIT = 0` |
| `INVAL` | MEM_Store | `HIT = 1` (mismo ciclo que `MEM_WE`) |
| Espera en FETCH | FETCH → FETCH | `HIT = 0` |
| Espera en MEM_RD | MEM_RD → MEM_RD | `HIT = 0` |
| `IR_WE` | FETCH | `HIT = 1` |
| `Mem_LD_WE` | MEM_RD | `HIT = 1` |
| `ALUOUT_WE` en FETCH | FETCH | `HIT = 1` |

Durante una espera la dirección no cambia (`PC` o `ALUOut`) y no se escribe ningún
registro de la CPU. Solo se rellena la línea de la caché.

## 4. Señales de control por estado

Un 0 o una celda vacía indica señal inactiva. `H` = `HIT`.

### 4.1 Habilitaciones

| Estado | IR_WE | R_Reg_WE | ALUOUT_WE | Mem_LD_WE | RF_WE | PC_WRITE |
|:-------|:-----:|:--------:|:---------:|:---------:|:-----:|:--------:|
| FETCH | H | | H | | | |
| DECODE | | 1 | 1 | | | /ILLEGAL |
| EXE_R, EXE_SH, EXE_I | | | 1 | | | |
| WB_ALU | | | | | 1 | |
| MEM_ADDR | | | 1 | | | |
| MEM_RD | | | | H | | |
| MEM_Load | | | | | 1 | |
| MEM_Store | | | | | | |
| BRANCH | | | | | | (nota) |
| JUMP | | | | | IS_JAL | 1 |
| JR | | | | | | 1 |
| SYSCALL, PRINT, HALT | | | | | | |

Nota: en BRANCH el PC lo escribe `Branch_Control` mediante `S_BRANCH` si el salto se toma.

### 4.2 Memoria, caché y salidas

| Estado | Is_Data | FILL | INVAL | MEM_WE | TTY_WE | HALT | Is_SYSCALL |
|:-------|:-------:|:----:|:-----:|:------:|:------:|:----:|:----------:|
| FETCH | 0 | /H | 0 | 0 | 0 | 0 | 0 |
| DECODE | 0 | 0 | 0 | 0 | 0 | 0 | IN_SYSCALL |
| MEM_RD | 1 | /H | 0 | 0 | 0 | 0 | 0 |
| MEM_Store | 1 | 0 | H | 1 | 0 | 0 | 0 |
| PRINT | 0 | 0 | 0 | 0 | 1 | 0 | 0 |
| HALT | 0 | 0 | 0 | 0 | 0 | 1 | 0 |
| Resto | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

### 4.3 Selectores

Codificación:

- `S_opA`: 00 PC, 01 A, 10 shamt, 11 ALUOut.
- `S_opB`: 00 B, 01 constante 4, 10 inmediato extendido, 11 inmediato extendido << 2.
- `PC_SRC`: 00 ALUOut, 01 resultado de la ALU, 10 destino de `j`/`jal`.
- `REG_DST`: 00 rd, 01 rt, 10 registro 31.
- `Data_To_RF`: 00 ALUOut, 01 dato cargado, 10 PC.

| Estado | S_opA | S_opB | ALU_OP | PC_SRC | REG_DST | Data_To_RF |
|:-------|:-----:|:-----:|:------:|:------:|:-------:|:----------:|
| FETCH | 00 | 01 | suma | 00 | 00 | 00 |
| DECODE | 11 | 11 | suma | 00 | 00 | 00 |
| EXE_R | 01 | 00 | decod. | 00 | 00 | 00 |
| EXE_SH | 10 | 00 | decod. | 00 | 00 | 00 |
| EXE_I | 01 | 10 | decod. | 00 | 00 | 00 |
| WB_ALU | 00 | 00 | suma | 00 | 00 (01 si IN_I) | 00 |
| MEM_ADDR | 01 | 10 | suma | 00 | 00 | 00 |
| MEM_Load | 00 | 00 | suma | 00 | 01 | 01 |
| BRANCH | 01 | 00 | resta | 00 | 00 | 00 |
| JUMP | 00 | 00 | suma | 10 | 00 (10 si jal) | 00 (10 si jal) |
| JR | 01 | 00 | suma | 01 | 00 | 00 |
| Resto | 00 | 00 | suma | 00 | 00 | 00 |

"decod." es el valor que entrega el decodificador. En DECODE la ALU calcula el destino del
salto condicional (`ALUOut`, que vale PC+4, más el inmediato << 2) mientras el PC carga el
valor anterior de `ALUOut`.

## 5. Codificación de la ALU y del decodificador

### 5.1 Operaciones de la ALU

| ALU_OP | Operación | Instrucciones |
|:------:|:----------|:--------------|
| 000 | A + B | add, addu, addi, addiu y cálculos de PC y direcciones |
| 001 | A − B | sub, beq, bne |
| 010 | A AND B | and, andi |
| 011 | A OR B | or, ori |
| 100 | B (pasa el operando) | lui |
| 101 | A < B con signo (1 o 0) | slt, slti |
| 110 | B >> A[4:0], lógico | srl |
| 111 | B << A[4:0] | sll |

`Zero` vale 1 cuando el resultado es 0.

### 5.2 Salidas del decodificador

`op` y, si `op = 0`, `funct` se comparan con constantes.

| Salida | Se activa con |
|:-------|:--------------|
| IN_R | add, addu, sub, and, or, slt |
| IN_SHAMT | sll, srl |
| IN_I | addi, addiu, slti, andi, ori, lui |
| IN_LOAD | lw, lb, lbu |
| IN_STORE | sw, sb |
| IN_BRANCH / BEQ / BNQ | beq o bne / beq / bne |
| IN_J / IS_JAL | j o jal / jal |
| IN_JR / IN_SYSCALL | jr / syscall |
| L_BYTE / LB_SIGN / S_BYTE | lb o lbu / lb / sb |
| ILLEGAL | ninguna clase anterior está activa |

| TYPE_EXT | Extensión | Instrucciones |
|:--------:|:----------|:--------------|
| 00 | con ceros | andi, ori |
| 01 | de signo | resto |
| 10 | inmediato en los 16 bits altos | lui |

`ALU_OP[2] = IN_SHAMT + lui + slti + slt`

`ALU_OP[1] = and + andi + or + ori + IN_SHAMT`

`ALU_OP[0] = sub + or + ori + slt + slti + sll`

## 6. Ciclos por clase de instrucción

Un fallo añade un ciclo: en el primero se rellena la línea y en el siguiente se acierta.
Puede fallar la búsqueda de la instrucción y, en las cargas, también la lectura del dato.

| Clase | Secuencia | Todo acierto | Con fallo |
|:------|:----------|:------------:|:---------:|
| Tipo R (add, addu, sub, and, or, slt) | F, D, EXE_R, WB | 4 | 5 |
| Desplazamientos (sll, srl) | F, D, EXE_SH, WB | 4 | 5 |
| Con inmediato (addi, addiu, slti, andi, ori, lui) | F, D, EXE_I, WB | 4 | 5 |
| Cargas (lw, lb, lbu) | F, D, ADDR, RD, LOAD | 5 | 6 (un fallo), 7 (dos) |
| Almacenamientos (sw, sb) | F, D, ADDR, STORE | 4 | 5 |
| beq, bne (tomado o no) | F, D, BRANCH | 3 | 4 |
| j, jal, jr | F, D, JUMP o JR | 3 | 4 |
| syscall 11 | F, D, SYSCALL, PRINT | 4 | 5 |
| syscall 10 | F, D, SYSCALL, HALT | 3 hasta HALT | 4 |
| syscall con otro servicio | F, D, SYSCALL | 3 | 4 |
| Instrucción ilegal | F, D, HALT | 2 hasta HALT | 3 |

Las escrituras no tienen fallo de datos: van a memoria e invalidan la línea si acierta.

## 7. Cobertura de los programas de `tests/`

### 7.1 Filas de la tabla 3

| Fila | Programa | Caso cubierto |
|:-----|:---------|:--------------|
| add, sub | `test_mult`, `test_li_move`, `test_sub_slt` | positivos y negativos |
| and, or | `test_and_or` | unos en los bits 31:16 |
| slt, slti | `test_sub_slt`, `test_imm` | resultados 1 y 0; −1 frente a 1 |
| sll, srl | `test_shamt0` | shamt 0 y distinto de 0; srl de negativo |
| addi | `test_imm`, `test_andi` | inmediato negativo |
| addiu, addu | `test_li_move` | `li` y `move` |
| andi, ori | `test_imm`, `test_andi` | inmediato con bit 15 a 1 |
| lui | `test_lui` | inmediato 0x8001 |
| lw, sw | `test_sw`, `test_zero_offset` | desplazamientos positivos y negativos |
| lb, lbu | `test_lb_lbu` | bit 7 a 1 en las posiciones 0 y 2 |
| sb | `test_sb` | cuatro posiciones y comprobación con `lw` |
| beq, bne | `test_branches` | tomado, no tomado y salto hacia atrás |
| j | `test_branches` | salto incondicional |
| jal, jr | `test_nonleaf_stack`, `test_jal_jr` | `$ra` en la pila, llamadas anidadas |
| syscall | todos | servicios 11 y 10 |
| `$zero` | `test_zero_offset` | se escribe en él y sigue valiendo 0 |

### 7.2 Pruebas de la caché [C9]

| Caso | Programa |
|:-----|:---------|
| Lecturas repetidas de una palabra | `cache_lectura` |
| Mismo índice y distinta etiqueta, alternadas | `cache_lectura` |
| Dato que comparte línea con una instrucción del bucle | `cache_bucle` |
| Leer, modificar con `sw` y con `sb`, volver a leer | `cache_escritura` |

## 8. Resultados y limitaciones conocidas

### 8.1 Resultados de `run_tests.py`

```text
Ejecutando 25 programas en la placa...
OK    programs/arithmetic.asm  (7704 ciclos)
OK    programs/array_sum.asm  (1072 ciclos)
OK    programs/branches.asm  (1054 ciclos)
OK    programs/gcd.asm  (3370 ciclos)
OK    programs/hello.asm  (322 ciclos)
OK    programs/memory.asm  (5888 ciclos)
OK    programs/multiply.asm  (2300 ciclos)
OK    tests/cache_bucle.asm  (2601 ciclos)
OK    tests/cache_escritura.asm  (4266 ciclos)
OK    tests/cache_lectura.asm  (2458 ciclos)
OK    tests/test_and_or.asm  (1621 ciclos)
OK    tests/test_andi.asm  (1554 ciclos)
OK    tests/test_branches.asm  (2091 ciclos)
OK    tests/test_imm.asm  (1959 ciclos)
OK    tests/test_jal_jr.asm  (1220 ciclos)
OK    tests/test_lb_lbu.asm  (3142 ciclos)
OK    tests/test_li_move.asm  (2359 ciclos)
OK    tests/test_lui.asm  (1204 ciclos)
OK    tests/test_mult.asm  (1080 ciclos)
OK    tests/test_nonleaf_stack.asm  (2054 ciclos)
OK    tests/test_sb.asm  (871 ciclos)
OK    tests/test_shamt0.asm  (2362 ciclos)
OK    tests/test_sub_slt.asm  (3176 ciclos)
OK    tests/test_sw.asm  (1209 ciclos)
OK    tests/test_zero_offset.asm  (2809 ciclos)

25/25 correctos
```

### 8.2 Limitaciones de la arquitectura

La CPU no tiene excepciones ni interrupciones. En los casos siguientes, cuyo comportamiento
la especificación deja libre, no se detiene ni avisa del error.

| Situación | Comportamiento de esta CPU |
|:----------|:---------------------------|
| `lw` con dirección no múltiplo de 4 | ignora `d[1:0]` y lee la palabra alineada que contiene `d` |
| `sw` con dirección no múltiplo de 4 | escribe los 4 bytes en la palabra alineada que contiene `d` |
| `jr` a una dirección no múltiplo de 4 | busca la palabra alineada; el PC conserva los 2 bits bajos |
| Desbordamiento en `add`, `addi`, `sub` | el resultado se trunca módulo 2^32^ (MARS detendría el programa) |
| Acceso fuera de los 16 KiB | se ignoran los bits 31:14; las direcciones se repiten cada 16 KiB |

Otras restricciones:

- No hay multiplicación ni división en hardware, ni registros Hi/Lo. Se resuelven por
  software, como en `test_mult`.
- `syscall` solo atiende los servicios 10 y 11. Los demás no tienen efecto.
- Por el TTY solo salen los 7 bits bajos de `$a0` (ASCII).

### 8.3 Limitaciones de la caché

- **`INVAL` no comprueba el acierto dentro de `Cache`** ([C3], [C5]). El subcircuito
  invalida la línea de `ADDR` siempre que `INVAL = 1`, aunque la etiqueta no coincida. En
  la CPU el resultado es correcto porque `Control_Unit` genera
  `INVAL = MEM_Store · HIT`. Probado de forma aislada, `Cache` no cumpliría [C5].
- **`INVAL` condicionado en la unidad de control** ([C8]). Como consecuencia de lo
  anterior, en un `sw`/`sb` que falla `INVAL` permanece a 0 durante el ciclo de escritura.
- La caché no acelera la CPU: la memoria de la placa responde en el mismo ciclo y cada
  fallo añade un ciclo.
