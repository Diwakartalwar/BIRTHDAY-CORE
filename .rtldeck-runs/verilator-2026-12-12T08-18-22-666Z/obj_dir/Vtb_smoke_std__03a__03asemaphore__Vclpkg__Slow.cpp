// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design implementation internals
// See Vtb_smoke.h for the primary calling header

#include "Vtb_smoke__pch.h"


Vtb_smoke_std__03a__03asemaphore__Vclpkg::Vtb_smoke_std__03a__03asemaphore__Vclpkg() = default;
Vtb_smoke_std__03a__03asemaphore__Vclpkg::~Vtb_smoke_std__03a__03asemaphore__Vclpkg() = default;

void Vtb_smoke_std__03a__03asemaphore__Vclpkg::ctor(Vtb_smoke__Syms* symsp, const char* namep) {
    vlSymsp = symsp;
    vlNamep = strdup(Verilated::catName(vlSymsp->name(), namep));
    // Reset structure values
}

void Vtb_smoke_std__03a__03asemaphore__Vclpkg::__Vconfigure(bool first) {
    (void)first;  // Prevent unused variable warning
}

void Vtb_smoke_std__03a__03asemaphore__Vclpkg::dtor() {
    VL_DO_DANGLING(std::free(const_cast<char*>(vlNamep)), vlNamep);
}
