OUTPUT_ARCH( "riscv" )
ENTRY(_start)

SECTIONS
{
  . = 0x00000000;
  .text.init : { *(.text.init) }
  . = ALIGN(0x40);
  .tohost : { *(.tohost) }
  . = ALIGN(0x40);
  .text : { *(.text .text.*) }
  . = ALIGN(0x40);
  .rodata : { *(.rodata .rodata.*) }
  . = ALIGN(0x40);
  .data : { *(.data .data.*) }
  .bss : { *(.bss .bss.*) }
  _end = .;
}
