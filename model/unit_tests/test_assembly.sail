// Verify that C.LUI disassembles its 6-bit immediate as a 20-bit
// sign-extended unsigned hex value, and rejects non-sign-extended
// 20-bit immediates when parsing assembly.
$[test]
function test_c_lui_disassembly() -> unit = {
  assert(assembly(C_LUI(0b000001, ra)) == "c.lui x1, 0x1");
  assert(assembly(C_LUI(0b011111, ra)) == "c.lui x1, 0x1f");
  assert(assembly(C_LUI(0b100000, ra)) == "c.lui x1, 0xfffe0");
  assert(assembly(C_LUI(0b100011, ra)) == "c.lui x1, 0xfffe3");
  assert(assembly(C_LUI(0b111111, ra)) == "c.lui x1, 0xfffff");

  // Reverse mapping accepts valid 20-bit sign-extended immediates
  assert(assembly_backwards("c.lui x1, 0xfffe3") == C_LUI(0b100011, ra));
  // Reverse mapping rejects 20-bit values that do not sign-extend from 6 bits
  assert(not(assembly_backwards_matches("c.lui x1, 0x00020")));
  assert(not(assembly_backwards_matches("c.lui x1, 0x12345")));
}
