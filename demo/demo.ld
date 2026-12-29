SECTIONS {
  . = 0;
  .text : { *(.vetores) *(.text .text.*) }
  .rodata : { *(.rodata .rodata.*) }
  .data : { *(.data .data.*) }
  ASSERT(SIZEOF(.data) == 0, "variavel com valor inicial: ficaria na ROM")
  . = 0x40000;
  .dados : { *(.dados) }
  .bss 0xFF0000 (NOLOAD) : { *(.bss .bss.* COMMON) }
  /DISCARD/ : { *(.comment) *(.note*) *(.eh_frame*) }
}
