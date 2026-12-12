// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Tracing implementation internals

#include "verilated_vcd_c.h"
#include "Vtb_smoke__Syms.h"


VL_ATTR_COLD void Vtb_smoke___024root__trace_init_dtype____0(Vtb_smoke___024root* vlSelf, VerilatedVcd* tracep, const char* name, uint32_t fidx, uint32_t c, VerilatedTraceSigDirection direction);

VL_ATTR_COLD void Vtb_smoke___024root__trace_init_sub__TOP__0(Vtb_smoke___024root* vlSelf, VerilatedVcd* tracep) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root__trace_init_sub__TOP__0\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    const int c = vlSymsp->__Vm_baseCode;
    VL_TRACE_PUSH_PREFIX(tracep, "tb_smoke", VerilatedTracePrefixType::SCOPE_MODULE, 0, 0);
    VL_TRACE_DECL_BIT(tracep,c+85,0,"clk",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+86,0,"rst_n",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+0,0,"imem_req_valid",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+87,0,"imem_req_ready",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+88,0,"imem_resp_valid",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+1,0,"imem_req_addr",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+89,0,"imem_resp_rdata",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BIT(tracep,c+2,0,"dmem_req_valid",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+90,0,"dmem_req_ready",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+3,0,"dmem_req_write",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+91,0,"dmem_resp_valid",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+4,0,"dmem_req_addr",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+5,0,"dmem_req_wdata",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+92,0,"dmem_resp_rdata",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+6,0,"dmem_req_wstrb",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 3,0);
    VL_TRACE_DECL_BUS(tracep,c+7,0,"pc_debug",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BIT(tracep,c+8,0,"trap",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+93,0,"imem_pending_addr",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+94,0,"dmem_pending_addr",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BIT(tracep,c+95,0,"imem_pending",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+96,0,"dmem_pending",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_PUSH_PREFIX(tracep, "dut", VerilatedTracePrefixType::SCOPE_MODULE, 0, 0);
    VL_TRACE_DECL_BIT(tracep,c+85,0,"clk",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+86,0,"rst_n",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+0,0,"imem_req_valid",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+87,0,"imem_req_ready",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+1,0,"imem_req_addr",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BIT(tracep,c+88,0,"imem_resp_valid",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+89,0,"imem_resp_rdata",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BIT(tracep,c+2,0,"dmem_req_valid",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+90,0,"dmem_req_ready",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+3,0,"dmem_req_write",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+4,0,"dmem_req_addr",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+5,0,"dmem_req_wdata",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+6,0,"dmem_req_wstrb",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 3,0);
    VL_TRACE_DECL_BIT(tracep,c+91,0,"dmem_resp_valid",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+92,0,"dmem_resp_rdata",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+7,0,"pc_debug",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BIT(tracep,c+8,0,"trap",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+9,0,"ic_req_valid",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+10,0,"ic_req_ready",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+11,0,"ic_resp_valid",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+7,0,"ic_req_addr",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+12,0,"ic_resp_rdata",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BIT(tracep,c+13,0,"dc_req_valid",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+14,0,"dc_req_ready",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+15,0,"dc_req_write",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+16,0,"dc_resp_valid",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+17,0,"dc_req_addr",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+18,0,"dc_req_wdata",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+19,0,"dc_resp_rdata",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+20,0,"dc_req_wstrb",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 3,0);
    VL_TRACE_DECL_BIT(tracep,c+0,0,"ic_mem_req_valid",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+87,0,"ic_mem_req_ready",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+88,0,"ic_mem_resp_valid",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+1,0,"ic_mem_req_addr",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+89,0,"ic_mem_resp_rdata",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BIT(tracep,c+2,0,"dc_mem_req_valid",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+90,0,"dc_mem_req_ready",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+3,0,"dc_mem_req_write",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+91,0,"dc_mem_resp_valid",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+4,0,"dc_mem_req_addr",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+5,0,"dc_mem_req_wdata",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+92,0,"dc_mem_resp_rdata",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+6,0,"dc_mem_req_wstrb",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 3,0);
    VL_TRACE_PUSH_PREFIX(tracep, "u_core", VerilatedTracePrefixType::SCOPE_MODULE, 0, 0);
    VL_TRACE_DECL_BIT(tracep,c+85,0,"clk",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+86,0,"rst_n",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+9,0,"i_req_valid",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+10,0,"i_req_ready",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+7,0,"i_req_addr",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BIT(tracep,c+11,0,"i_resp_valid",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+12,0,"i_resp_rdata",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BIT(tracep,c+13,0,"d_req_valid",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+14,0,"d_req_ready",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+15,0,"d_req_write",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+17,0,"d_req_addr",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+18,0,"d_req_wdata",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+20,0,"d_req_wstrb",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 3,0);
    VL_TRACE_DECL_BIT(tracep,c+16,0,"d_resp_valid",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+19,0,"d_resp_rdata",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+7,0,"pc_debug",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BIT(tracep,c+8,0,"trap",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+21,0,"state",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 2,0);

    Vtb_smoke___024root__trace_init_dtype____0(vlSelf, tracep, "regs", 0, c+22, VerilatedTraceSigDirection::NONE);
    VL_TRACE_DECL_BUS(tracep,c+7,0,"pc",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+54,0,"instr",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+17,0,"mem_addr_q",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+18,0,"mem_wdata_q",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+20,0,"mem_wstrb_q",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 3,0);
    VL_TRACE_DECL_BIT(tracep,c+15,0,"mem_write_q",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+55,0,"load_rd_q",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 4,0);
    VL_TRACE_DECL_BUS(tracep,c+56,0,"load_funct3_q",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 2,0);
    VL_TRACE_DECL_BUS(tracep,c+57,0,"load_offset_q",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 1,0);
    VL_TRACE_DECL_BUS(tracep,c+58,0,"pc_next",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+59,0,"rs1",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+60,0,"rs2",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+61,0,"imm",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+59,0,"alu_a",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+62,0,"alu_b",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+63,0,"alu_y",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+64,0,"opcode",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 6,0);
    VL_TRACE_DECL_BUS(tracep,c+65,0,"rd",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 4,0);
    VL_TRACE_DECL_BUS(tracep,c+66,0,"rs1_idx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 4,0);
    VL_TRACE_DECL_BUS(tracep,c+67,0,"rs2_idx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 4,0);
    VL_TRACE_DECL_BUS(tracep,c+68,0,"funct3",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 2,0);
    VL_TRACE_DECL_BUS(tracep,c+69,0,"funct7",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 6,0);
    VL_TRACE_DECL_BIT(tracep,c+70,0,"branch_taken",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+71,0,"load_shifted",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+97,0,"n",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::INTEGER, 31,0);
    VL_TRACE_POP_PREFIX(tracep);
    VL_TRACE_PUSH_PREFIX(tracep, "u_dcache", VerilatedTracePrefixType::SCOPE_MODULE, 0, 0);
    VL_TRACE_DECL_BUS(tracep,c+98,0,"LINES",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::PARAMETER, VerilatedTraceSigType::INTEGER, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+99,0,"READ_ONLY",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::PARAMETER, VerilatedTraceSigType::INTEGER, 31,0);
    VL_TRACE_DECL_BIT(tracep,c+85,0,"clk",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+86,0,"rst_n",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+13,0,"req_valid",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+14,0,"req_ready",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+15,0,"req_write",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+17,0,"req_addr",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+18,0,"req_wdata",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+20,0,"req_wstrb",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 3,0);
    VL_TRACE_DECL_BIT(tracep,c+16,0,"resp_valid",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+19,0,"resp_rdata",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BIT(tracep,c+2,0,"mem_req_valid",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+90,0,"mem_req_ready",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+3,0,"mem_req_write",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+4,0,"mem_req_addr",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+5,0,"mem_req_wdata",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+6,0,"mem_req_wstrb",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 3,0);
    VL_TRACE_DECL_BIT(tracep,c+91,0,"mem_resp_valid",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+92,0,"mem_resp_rdata",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+100,0,"INDEX_W",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::PARAMETER, VerilatedTraceSigType::INTEGER, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+72,0,"state",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 2,0);
    VL_TRACE_DECL_BUS(tracep,c+73,0,"addr_q",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+5,0,"wdata_q",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+6,0,"wstrb_q",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 3,0);
    VL_TRACE_DECL_BUS(tracep,c+74,0,"index_q",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 7,0);
    VL_TRACE_DECL_BUS(tracep,c+75,0,"tag_q",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 21,0);
    VL_TRACE_DECL_BUS(tracep,c+76,0,"merged_word",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+101,0,"b",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::INTEGER, 31,0);
    VL_TRACE_POP_PREFIX(tracep);
    VL_TRACE_PUSH_PREFIX(tracep, "u_icache", VerilatedTracePrefixType::SCOPE_MODULE, 0, 0);
    VL_TRACE_DECL_BUS(tracep,c+98,0,"LINES",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::PARAMETER, VerilatedTraceSigType::INTEGER, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+102,0,"READ_ONLY",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::PARAMETER, VerilatedTraceSigType::INTEGER, 31,0);
    VL_TRACE_DECL_BIT(tracep,c+85,0,"clk",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+86,0,"rst_n",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+9,0,"req_valid",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+10,0,"req_ready",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+103,0,"req_write",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+7,0,"req_addr",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+104,0,"req_wdata",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+105,0,"req_wstrb",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 3,0);
    VL_TRACE_DECL_BIT(tracep,c+11,0,"resp_valid",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+12,0,"resp_rdata",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BIT(tracep,c+0,0,"mem_req_valid",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+87,0,"mem_req_ready",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BIT(tracep,c+77,0,"mem_req_write",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+1,0,"mem_req_addr",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+78,0,"mem_req_wdata",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+79,0,"mem_req_wstrb",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 3,0);
    VL_TRACE_DECL_BIT(tracep,c+88,0,"mem_resp_valid",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC);
    VL_TRACE_DECL_BUS(tracep,c+89,0,"mem_resp_rdata",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+100,0,"INDEX_W",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::PARAMETER, VerilatedTraceSigType::INTEGER, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+80,0,"state",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 2,0);
    VL_TRACE_DECL_BUS(tracep,c+81,0,"addr_q",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+78,0,"wdata_q",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+79,0,"wstrb_q",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 3,0);
    VL_TRACE_DECL_BUS(tracep,c+82,0,"index_q",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 7,0);
    VL_TRACE_DECL_BUS(tracep,c+83,0,"tag_q",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 21,0);
    VL_TRACE_DECL_BUS(tracep,c+84,0,"merged_word",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, 31,0);
    VL_TRACE_DECL_BUS(tracep,c+101,0,"b",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::INTEGER, 31,0);
    VL_TRACE_POP_PREFIX(tracep);
    VL_TRACE_POP_PREFIX(tracep);
    VL_TRACE_POP_PREFIX(tracep);
}

VL_ATTR_COLD void Vtb_smoke___024root__trace_init_dtype_sub____0(Vtb_smoke___024root* vlSelf, VerilatedVcd* tracep, const char* name, uint32_t fidx, uint32_t c, VerilatedTraceSigDirection direction);

VL_ATTR_COLD void Vtb_smoke___024root__trace_init_dtype____0(Vtb_smoke___024root* vlSelf, VerilatedVcd* tracep, const char* name, uint32_t fidx, uint32_t c, VerilatedTraceSigDirection direction) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root__trace_init_dtype____0\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    Vtb_smoke___024root__trace_init_dtype_sub____0(vlSelf, tracep, name, fidx, c, direction);
}

VL_ATTR_COLD void Vtb_smoke___024root__trace_init_dtype_sub____0(Vtb_smoke___024root* vlSelf, VerilatedVcd* tracep, const char* name, uint32_t fidx, uint32_t c, VerilatedTraceSigDirection direction) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root__trace_init_dtype_sub____0\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    VL_TRACE_PUSH_PREFIX(tracep, name, VerilatedTracePrefixType::ARRAY_UNPACKED, 0, 31);
    for (int i = 0; i < 32; ++i) {
        VL_TRACE_DECL_BUS_ARRAY(tracep,c+0+i*1,fidx,"",-1, direction, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, (i + 0), 31,0);
    }
    VL_TRACE_POP_PREFIX(tracep);
}

VL_ATTR_COLD void Vtb_smoke___024root__trace_init_top(Vtb_smoke___024root* vlSelf, VerilatedVcd* tracep) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root__trace_init_top\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    Vtb_smoke___024root__trace_init_sub__TOP__0(vlSelf, tracep);
}

VL_ATTR_COLD void Vtb_smoke___024root__trace_const_0(void* voidSelf, VerilatedVcd::Buffer* bufp);
VL_ATTR_COLD void Vtb_smoke___024root__trace_full_0(void* voidSelf, VerilatedVcd::Buffer* bufp);
void Vtb_smoke___024root__trace_chg_0(void* voidSelf, VerilatedVcd::Buffer* bufp);
void Vtb_smoke___024root__trace_cleanup(void* voidSelf, VerilatedVcd* /*unused*/);

VL_ATTR_COLD void Vtb_smoke___024root__trace_register(Vtb_smoke___024root* vlSelf, VerilatedVcd* tracep) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root__trace_register\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    tracep->addConstCb(&Vtb_smoke___024root__trace_const_0, 0, vlSelf);
    tracep->addFullCb(&Vtb_smoke___024root__trace_full_0, 0, vlSelf);
    tracep->addChgCb(&Vtb_smoke___024root__trace_chg_0, 0, vlSelf);
    tracep->addCleanupCb(&Vtb_smoke___024root__trace_cleanup, vlSelf);
}

VL_ATTR_COLD void Vtb_smoke___024root__trace_const_0_sub_0(Vtb_smoke___024root* vlSelf, VerilatedVcd::Buffer* bufp);

VL_ATTR_COLD void Vtb_smoke___024root__trace_const_0(void* voidSelf, VerilatedVcd::Buffer* bufp) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root__trace_const_0\n"); );
    // Body
    Vtb_smoke___024root* const __restrict vlSelf VL_ATTR_UNUSED = static_cast<Vtb_smoke___024root*>(voidSelf);
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    Vtb_smoke___024root__trace_const_0_sub_0((&vlSymsp->TOP), bufp);
}

VL_ATTR_COLD void Vtb_smoke___024root__trace_const_0_sub_0(Vtb_smoke___024root* vlSelf, VerilatedVcd::Buffer* bufp) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root__trace_const_0_sub_0\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    uint32_t* const oldp VL_ATTR_UNUSED = bufp->oldp(vlSymsp->__Vm_baseCode);
    bufp->fullIData(oldp+98,(0x00000100U),32);
    bufp->fullIData(oldp+99,(0U),32);
    bufp->fullIData(oldp+100,(8U),32);
    bufp->fullIData(oldp+101,(4U),32);
    bufp->fullIData(oldp+102,(1U),32);
    bufp->fullBit(oldp+103,(0U));
    bufp->fullIData(oldp+104,(0U),32);
    bufp->fullCData(oldp+105,(0U),4);
}

VL_ATTR_COLD void Vtb_smoke___024root__trace_full_0_sub_0(Vtb_smoke___024root* vlSelf, VerilatedVcd::Buffer* bufp);

VL_ATTR_COLD void Vtb_smoke___024root__trace_full_0(void* voidSelf, VerilatedVcd::Buffer* bufp) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root__trace_full_0\n"); );
    // Body
    Vtb_smoke___024root* const __restrict vlSelf VL_ATTR_UNUSED = static_cast<Vtb_smoke___024root*>(voidSelf);
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    Vtb_smoke___024root__trace_full_0_sub_0((&vlSymsp->TOP), bufp);
}

VL_ATTR_COLD void Vtb_smoke___024root__trace_full_dtype____0(Vtb_smoke___024root* vlSelf, VerilatedVcd::Buffer* bufp, uint32_t offset, const VlUnpacked<IData/*31:0*/, 32>& __VdtypeVar);

VL_ATTR_COLD void Vtb_smoke___024root__trace_full_0_sub_0(Vtb_smoke___024root* vlSelf, VerilatedVcd::Buffer* bufp) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root__trace_full_0_sub_0\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    uint32_t* const oldp VL_ATTR_UNUSED = bufp->oldp(vlSymsp->__Vm_baseCode);
    bufp->fullBit(oldp+0,(vlSelfRef.tb_smoke__DOT__dut__DOT__imem_req_valid));
    bufp->fullIData(oldp+1,((0xfffffffcU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__addr_q)),32);
    bufp->fullBit(oldp+2,(vlSelfRef.tb_smoke__DOT__dut__DOT__dmem_req_valid));
    bufp->fullBit(oldp+3,((3U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state))));
    bufp->fullIData(oldp+4,((0xfffffffcU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__addr_q)),32);
    bufp->fullIData(oldp+5,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wdata_q),32);
    bufp->fullCData(oldp+6,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wstrb_q),4);
    bufp->fullIData(oldp+7,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc),32);
    bufp->fullBit(oldp+8,(vlSelfRef.tb_smoke__DOT__trap));
    bufp->fullBit(oldp+9,((0U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__state))));
    bufp->fullBit(oldp+10,((0U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state))));
    bufp->fullBit(oldp+11,(vlSelfRef.tb_smoke__DOT__dut__DOT__ic_resp_valid));
    bufp->fullIData(oldp+12,(vlSelfRef.tb_smoke__DOT__dut__DOT__ic_resp_rdata),32);
    bufp->fullBit(oldp+13,((3U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__state))));
    bufp->fullBit(oldp+14,((0U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state))));
    bufp->fullBit(oldp+15,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_write_q));
    bufp->fullBit(oldp+16,(vlSelfRef.tb_smoke__DOT__dut__DOT__dc_resp_valid));
    bufp->fullIData(oldp+17,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q),32);
    bufp->fullIData(oldp+18,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wdata_q),32);
    bufp->fullIData(oldp+19,(vlSelfRef.tb_smoke__DOT__dut__DOT__dc_resp_rdata),32);
    bufp->fullCData(oldp+20,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wstrb_q),4);
    bufp->fullCData(oldp+21,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__state),3);
    Vtb_smoke___024root__trace_full_dtype____0(vlSelf, bufp, 22, vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs);
    bufp->fullIData(oldp+54,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr),32);
    bufp->fullCData(oldp+55,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_rd_q),5);
    bufp->fullCData(oldp+56,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_funct3_q),3);
    bufp->fullCData(oldp+57,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_offset_q),2);
    bufp->fullIData(oldp+58,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_next),32);
    bufp->fullIData(oldp+59,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1),32);
    bufp->fullIData(oldp+60,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2),32);
    bufp->fullIData(oldp+61,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__imm),32);
    bufp->fullIData(oldp+62,(((0x00000040U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                               ? vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2
                               : ((0x00000020U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                   ? vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2
                                   : ((0x00000010U 
                                       & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                       ? ((8U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                           ? vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2
                                           : ((4U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                               ? vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2
                                               : ((2U 
                                                   & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                   ? 
                                                  ((1U 
                                                    & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                    ? vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__imm
                                                    : vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2)
                                                   : vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2)))
                                       : vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2)))),32);
    bufp->fullIData(oldp+63,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__alu_y),32);
    bufp->fullCData(oldp+64,((0x0000007fU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)),7);
    bufp->fullCData(oldp+65,((0x0000001fU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                             >> 7U))),5);
    bufp->fullCData(oldp+66,((0x0000001fU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                             >> 0x0000000fU))),5);
    bufp->fullCData(oldp+67,((0x0000001fU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                             >> 0x00000014U))),5);
    bufp->fullCData(oldp+68,((7U & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                    >> 0x0000000cU))),3);
    bufp->fullCData(oldp+69,((vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                              >> 0x00000019U)),7);
    bufp->fullBit(oldp+70,((IData)(((0x00000063U == 
                                     (0x0000007fU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) 
                                    & ((0x00004000U 
                                        & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                        ? ((0x00002000U 
                                            & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                            ? ((0x00001000U 
                                                & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                ? (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                                   >= vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2)
                                                : (IData)(vlSelfRef.__VdfgRegularize_h6e95ff9d_0_6))
                                            : ((0x00001000U 
                                                & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                ? VL_GTES_III(32, vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1, vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2)
                                                : (IData)(vlSelfRef.__VdfgRegularize_h6e95ff9d_0_7)))
                                        : ((~ (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                               >> 0x0000000dU)) 
                                           & ((0x00001000U 
                                               & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                               ? (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                                  != vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2)
                                               : (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                                  == vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2))))))));
    bufp->fullIData(oldp+71,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_shifted),32);
    bufp->fullCData(oldp+72,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state),3);
    bufp->fullIData(oldp+73,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__addr_q),32);
    bufp->fullCData(oldp+74,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__index_q),8);
    bufp->fullIData(oldp+75,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_q),22);
    bufp->fullIData(oldp+76,(((((0x0000ff00U & (((8U 
                                                  & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wstrb_q))
                                                  ? 
                                                 (vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wdata_q 
                                                  >> 0x00000018U)
                                                  : 
                                                 (vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array
                                                  [vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__index_q] 
                                                  >> 0x00000018U)) 
                                                << 8U)) 
                                | (0x000000ffU & ((4U 
                                                   & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wstrb_q))
                                                   ? 
                                                  (vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wdata_q 
                                                   >> 0x00000010U)
                                                   : 
                                                  (vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array
                                                   [vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__index_q] 
                                                   >> 0x00000010U)))) 
                               << 0x00000010U) | ((0x0000ff00U 
                                                   & (((2U 
                                                        & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wstrb_q))
                                                        ? 
                                                       (vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wdata_q 
                                                        >> 8U)
                                                        : 
                                                       (vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array
                                                        [vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__index_q] 
                                                        >> 8U)) 
                                                      << 8U)) 
                                                  | (0x000000ffU 
                                                     & ((1U 
                                                         & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wstrb_q))
                                                         ? vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wdata_q
                                                         : vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array
                                                        [vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__index_q]))))),32);
    bufp->fullBit(oldp+77,((3U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state))));
    bufp->fullIData(oldp+78,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__wdata_q),32);
    bufp->fullCData(oldp+79,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__wstrb_q),4);
    bufp->fullCData(oldp+80,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state),3);
    bufp->fullIData(oldp+81,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__addr_q),32);
    bufp->fullCData(oldp+82,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__index_q),8);
    bufp->fullIData(oldp+83,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_q),22);
    bufp->fullIData(oldp+84,(((((0x0000ff00U & (((8U 
                                                  & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__wstrb_q))
                                                  ? 
                                                 (vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__wdata_q 
                                                  >> 0x00000018U)
                                                  : 
                                                 (vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array
                                                  [vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__index_q] 
                                                  >> 0x00000018U)) 
                                                << 8U)) 
                                | (0x000000ffU & ((4U 
                                                   & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__wstrb_q))
                                                   ? 
                                                  (vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__wdata_q 
                                                   >> 0x00000010U)
                                                   : 
                                                  (vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array
                                                   [vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__index_q] 
                                                   >> 0x00000010U)))) 
                               << 0x00000010U) | ((0x0000ff00U 
                                                   & (((2U 
                                                        & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__wstrb_q))
                                                        ? 
                                                       (vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__wdata_q 
                                                        >> 8U)
                                                        : 
                                                       (vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array
                                                        [vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__index_q] 
                                                        >> 8U)) 
                                                      << 8U)) 
                                                  | (0x000000ffU 
                                                     & ((1U 
                                                         & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__wstrb_q))
                                                         ? vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__wdata_q
                                                         : vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array
                                                        [vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__index_q]))))),32);
    bufp->fullBit(oldp+85,(vlSelfRef.tb_smoke__DOT__clk));
    bufp->fullBit(oldp+86,(vlSelfRef.tb_smoke__DOT__rst_n));
    bufp->fullBit(oldp+87,((1U & (~ (IData)(vlSelfRef.tb_smoke__DOT__imem_pending)))));
    bufp->fullBit(oldp+88,(vlSelfRef.tb_smoke__DOT__imem_resp_valid));
    bufp->fullIData(oldp+89,(vlSelfRef.tb_smoke__DOT__imem_resp_rdata),32);
    bufp->fullBit(oldp+90,((1U & (~ (IData)(vlSelfRef.tb_smoke__DOT__dmem_pending)))));
    bufp->fullBit(oldp+91,(vlSelfRef.tb_smoke__DOT__dmem_resp_valid));
    bufp->fullIData(oldp+92,(vlSelfRef.tb_smoke__DOT__dmem_resp_rdata),32);
    bufp->fullIData(oldp+93,(vlSelfRef.tb_smoke__DOT__imem_pending_addr),32);
    bufp->fullIData(oldp+94,(vlSelfRef.tb_smoke__DOT__dmem_pending_addr),32);
    bufp->fullBit(oldp+95,(vlSelfRef.tb_smoke__DOT__imem_pending));
    bufp->fullBit(oldp+96,(vlSelfRef.tb_smoke__DOT__dmem_pending));
    bufp->fullIData(oldp+97,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__n),32);
}

VL_ATTR_COLD void Vtb_smoke___024root__trace_full_dtype____0(Vtb_smoke___024root* vlSelf, VerilatedVcd::Buffer* bufp, uint32_t offset, const VlUnpacked<IData/*31:0*/, 32>& __VdtypeVar) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root__trace_full_dtype____0\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    uint32_t* const oldp VL_ATTR_UNUSED = bufp->oldp(vlSymsp->__Vm_baseCode + offset);
    bufp->fullIData(oldp+0,(__VdtypeVar[0]),32);
    bufp->fullIData(oldp+1,(__VdtypeVar[1]),32);
    bufp->fullIData(oldp+2,(__VdtypeVar[2]),32);
    bufp->fullIData(oldp+3,(__VdtypeVar[3]),32);
    bufp->fullIData(oldp+4,(__VdtypeVar[4]),32);
    bufp->fullIData(oldp+5,(__VdtypeVar[5]),32);
    bufp->fullIData(oldp+6,(__VdtypeVar[6]),32);
    bufp->fullIData(oldp+7,(__VdtypeVar[7]),32);
    bufp->fullIData(oldp+8,(__VdtypeVar[8]),32);
    bufp->fullIData(oldp+9,(__VdtypeVar[9]),32);
    bufp->fullIData(oldp+10,(__VdtypeVar[10]),32);
    bufp->fullIData(oldp+11,(__VdtypeVar[11]),32);
    bufp->fullIData(oldp+12,(__VdtypeVar[12]),32);
    bufp->fullIData(oldp+13,(__VdtypeVar[13]),32);
    bufp->fullIData(oldp+14,(__VdtypeVar[14]),32);
    bufp->fullIData(oldp+15,(__VdtypeVar[15]),32);
    bufp->fullIData(oldp+16,(__VdtypeVar[16]),32);
    bufp->fullIData(oldp+17,(__VdtypeVar[17]),32);
    bufp->fullIData(oldp+18,(__VdtypeVar[18]),32);
    bufp->fullIData(oldp+19,(__VdtypeVar[19]),32);
    bufp->fullIData(oldp+20,(__VdtypeVar[20]),32);
    bufp->fullIData(oldp+21,(__VdtypeVar[21]),32);
    bufp->fullIData(oldp+22,(__VdtypeVar[22]),32);
    bufp->fullIData(oldp+23,(__VdtypeVar[23]),32);
    bufp->fullIData(oldp+24,(__VdtypeVar[24]),32);
    bufp->fullIData(oldp+25,(__VdtypeVar[25]),32);
    bufp->fullIData(oldp+26,(__VdtypeVar[26]),32);
    bufp->fullIData(oldp+27,(__VdtypeVar[27]),32);
    bufp->fullIData(oldp+28,(__VdtypeVar[28]),32);
    bufp->fullIData(oldp+29,(__VdtypeVar[29]),32);
    bufp->fullIData(oldp+30,(__VdtypeVar[30]),32);
    bufp->fullIData(oldp+31,(__VdtypeVar[31]),32);
}
