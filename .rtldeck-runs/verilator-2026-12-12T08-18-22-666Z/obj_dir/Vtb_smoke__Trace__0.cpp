// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Tracing implementation internals

#include "verilated_vcd_c.h"
#include "Vtb_smoke__Syms.h"


void Vtb_smoke___024root__trace_chg_0_sub_0(Vtb_smoke___024root* vlSelf, VerilatedVcd::Buffer* bufp);

void Vtb_smoke___024root__trace_chg_0(void* voidSelf, VerilatedVcd::Buffer* bufp) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root__trace_chg_0\n"); );
    // Body
    Vtb_smoke___024root* const __restrict vlSelf VL_ATTR_UNUSED = static_cast<Vtb_smoke___024root*>(voidSelf);
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    if (VL_UNLIKELY(!vlSymsp->__Vm_activity)) return;
    Vtb_smoke___024root__trace_chg_0_sub_0((&vlSymsp->TOP), bufp);
}

void Vtb_smoke___024root__trace_chg_dtype____0(Vtb_smoke___024root* vlSelf, VerilatedVcd::Buffer* bufp, uint32_t offset, const VlUnpacked<IData/*31:0*/, 32>& __VdtypeVar);

void Vtb_smoke___024root__trace_chg_0_sub_0(Vtb_smoke___024root* vlSelf, VerilatedVcd::Buffer* bufp) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root__trace_chg_0_sub_0\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    uint32_t* const oldp VL_ATTR_UNUSED = bufp->oldp(vlSymsp->__Vm_baseCode + 0);
    if (VL_UNLIKELY((vlSelfRef.__Vm_traceActivity[1U]))) {
        bufp->chgBit(oldp+0,(vlSelfRef.tb_smoke__DOT__dut__DOT__imem_req_valid));
        bufp->chgIData(oldp+1,((0xfffffffcU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__addr_q)),32);
        bufp->chgBit(oldp+2,(vlSelfRef.tb_smoke__DOT__dut__DOT__dmem_req_valid));
        bufp->chgBit(oldp+3,((3U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state))));
        bufp->chgIData(oldp+4,((0xfffffffcU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__addr_q)),32);
        bufp->chgIData(oldp+5,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wdata_q),32);
        bufp->chgCData(oldp+6,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wstrb_q),4);
        bufp->chgIData(oldp+7,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc),32);
        bufp->chgBit(oldp+8,(vlSelfRef.tb_smoke__DOT__trap));
        bufp->chgBit(oldp+9,((0U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__state))));
        bufp->chgBit(oldp+10,((0U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state))));
        bufp->chgBit(oldp+11,(vlSelfRef.tb_smoke__DOT__dut__DOT__ic_resp_valid));
        bufp->chgIData(oldp+12,(vlSelfRef.tb_smoke__DOT__dut__DOT__ic_resp_rdata),32);
        bufp->chgBit(oldp+13,((3U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__state))));
        bufp->chgBit(oldp+14,((0U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state))));
        bufp->chgBit(oldp+15,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_write_q));
        bufp->chgBit(oldp+16,(vlSelfRef.tb_smoke__DOT__dut__DOT__dc_resp_valid));
        bufp->chgIData(oldp+17,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q),32);
        bufp->chgIData(oldp+18,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wdata_q),32);
        bufp->chgIData(oldp+19,(vlSelfRef.tb_smoke__DOT__dut__DOT__dc_resp_rdata),32);
        bufp->chgCData(oldp+20,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wstrb_q),4);
        bufp->chgCData(oldp+21,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__state),3);
        Vtb_smoke___024root__trace_chg_dtype____0(vlSelf, bufp, 22, vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs);
        bufp->chgIData(oldp+54,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr),32);
        bufp->chgCData(oldp+55,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_rd_q),5);
        bufp->chgCData(oldp+56,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_funct3_q),3);
        bufp->chgCData(oldp+57,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_offset_q),2);
        bufp->chgIData(oldp+58,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1),32);
        bufp->chgIData(oldp+59,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2),32);
        bufp->chgIData(oldp+60,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__imm),32);
        bufp->chgIData(oldp+61,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__alu_y),32);
        bufp->chgIData(oldp+62,(((IData)(4U) + vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc)),32);
        bufp->chgIData(oldp+63,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr),32);
        bufp->chgIData(oldp+64,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__jump_target),32);
        bufp->chgIData(oldp+65,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__branch_target),32);
        bufp->chgCData(oldp+66,((0x0000007fU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)),7);
        bufp->chgCData(oldp+67,((0x0000001fU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                >> 7U))),5);
        bufp->chgCData(oldp+68,((0x0000001fU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                >> 0x0000000fU))),5);
        bufp->chgCData(oldp+69,((0x0000001fU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                >> 0x00000014U))),5);
        bufp->chgCData(oldp+70,((7U & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                       >> 0x0000000cU))),3);
        bufp->chgCData(oldp+71,((vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                 >> 0x00000019U)),7);
        bufp->chgBit(oldp+72,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__branch_taken));
        bufp->chgBit(oldp+73,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__alu_illegal));
        bufp->chgIData(oldp+74,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_shifted),32);
        bufp->chgCData(oldp+75,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state),3);
        bufp->chgIData(oldp+76,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__addr_q),32);
        bufp->chgCData(oldp+77,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__index_q),8);
        bufp->chgIData(oldp+78,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_q),22);
        bufp->chgIData(oldp+79,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__i),32);
        bufp->chgIData(oldp+80,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__k),32);
        bufp->chgBit(oldp+81,((3U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state))));
        bufp->chgIData(oldp+82,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__wdata_q),32);
        bufp->chgCData(oldp+83,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__wstrb_q),4);
        bufp->chgCData(oldp+84,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state),3);
        bufp->chgIData(oldp+85,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__addr_q),32);
        bufp->chgCData(oldp+86,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__index_q),8);
        bufp->chgIData(oldp+87,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_q),22);
        bufp->chgIData(oldp+88,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__i),32);
    }
    bufp->chgBit(oldp+89,(vlSelfRef.tb_smoke__DOT__clk));
    bufp->chgBit(oldp+90,(vlSelfRef.tb_smoke__DOT__rst_n));
    bufp->chgBit(oldp+91,((1U & (~ (IData)(vlSelfRef.tb_smoke__DOT__imem_pending)))));
    bufp->chgBit(oldp+92,(vlSelfRef.tb_smoke__DOT__imem_resp_valid));
    bufp->chgIData(oldp+93,(vlSelfRef.tb_smoke__DOT__imem_resp_rdata),32);
    bufp->chgBit(oldp+94,((1U & (~ (IData)(vlSelfRef.tb_smoke__DOT__dmem_pending)))));
    bufp->chgBit(oldp+95,(vlSelfRef.tb_smoke__DOT__dmem_resp_valid));
    bufp->chgIData(oldp+96,(vlSelfRef.tb_smoke__DOT__dmem_resp_rdata),32);
    bufp->chgIData(oldp+97,(vlSelfRef.tb_smoke__DOT__imem_pending_addr),32);
    bufp->chgIData(oldp+98,(vlSelfRef.tb_smoke__DOT__dmem_pending_addr),32);
    bufp->chgBit(oldp+99,(vlSelfRef.tb_smoke__DOT__imem_pending));
    bufp->chgBit(oldp+100,(vlSelfRef.tb_smoke__DOT__dmem_pending));
    bufp->chgIData(oldp+101,(vlSelfRef.tb_smoke__DOT__j),32);
    bufp->chgIData(oldp+102,(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__n),32);
}

void Vtb_smoke___024root__trace_chg_dtype____0(Vtb_smoke___024root* vlSelf, VerilatedVcd::Buffer* bufp, uint32_t offset, const VlUnpacked<IData/*31:0*/, 32>& __VdtypeVar) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root__trace_chg_dtype____0\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    uint32_t* const oldp VL_ATTR_UNUSED = bufp->oldp(vlSymsp->__Vm_baseCode +  offset);
    bufp->chgIData(oldp+0,(__VdtypeVar[0]),32);
    bufp->chgIData(oldp+1,(__VdtypeVar[1]),32);
    bufp->chgIData(oldp+2,(__VdtypeVar[2]),32);
    bufp->chgIData(oldp+3,(__VdtypeVar[3]),32);
    bufp->chgIData(oldp+4,(__VdtypeVar[4]),32);
    bufp->chgIData(oldp+5,(__VdtypeVar[5]),32);
    bufp->chgIData(oldp+6,(__VdtypeVar[6]),32);
    bufp->chgIData(oldp+7,(__VdtypeVar[7]),32);
    bufp->chgIData(oldp+8,(__VdtypeVar[8]),32);
    bufp->chgIData(oldp+9,(__VdtypeVar[9]),32);
    bufp->chgIData(oldp+10,(__VdtypeVar[10]),32);
    bufp->chgIData(oldp+11,(__VdtypeVar[11]),32);
    bufp->chgIData(oldp+12,(__VdtypeVar[12]),32);
    bufp->chgIData(oldp+13,(__VdtypeVar[13]),32);
    bufp->chgIData(oldp+14,(__VdtypeVar[14]),32);
    bufp->chgIData(oldp+15,(__VdtypeVar[15]),32);
    bufp->chgIData(oldp+16,(__VdtypeVar[16]),32);
    bufp->chgIData(oldp+17,(__VdtypeVar[17]),32);
    bufp->chgIData(oldp+18,(__VdtypeVar[18]),32);
    bufp->chgIData(oldp+19,(__VdtypeVar[19]),32);
    bufp->chgIData(oldp+20,(__VdtypeVar[20]),32);
    bufp->chgIData(oldp+21,(__VdtypeVar[21]),32);
    bufp->chgIData(oldp+22,(__VdtypeVar[22]),32);
    bufp->chgIData(oldp+23,(__VdtypeVar[23]),32);
    bufp->chgIData(oldp+24,(__VdtypeVar[24]),32);
    bufp->chgIData(oldp+25,(__VdtypeVar[25]),32);
    bufp->chgIData(oldp+26,(__VdtypeVar[26]),32);
    bufp->chgIData(oldp+27,(__VdtypeVar[27]),32);
    bufp->chgIData(oldp+28,(__VdtypeVar[28]),32);
    bufp->chgIData(oldp+29,(__VdtypeVar[29]),32);
    bufp->chgIData(oldp+30,(__VdtypeVar[30]),32);
    bufp->chgIData(oldp+31,(__VdtypeVar[31]),32);
}

void Vtb_smoke___024root__trace_cleanup(void* voidSelf, VerilatedVcd* /*unused*/) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root__trace_cleanup\n"); );
    // Body
    Vtb_smoke___024root* const __restrict vlSelf VL_ATTR_UNUSED = static_cast<Vtb_smoke___024root*>(voidSelf);
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    vlSymsp->__Vm_activity = false;
    vlSymsp->TOP.__Vm_traceActivity[0U] = 0U;
    vlSymsp->TOP.__Vm_traceActivity[1U] = 0U;
}
