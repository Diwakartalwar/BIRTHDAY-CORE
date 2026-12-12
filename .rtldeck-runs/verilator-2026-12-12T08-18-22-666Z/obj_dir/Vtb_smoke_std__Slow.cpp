// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design implementation internals
// See Vtb_smoke.h for the primary calling header

#include "Vtb_smoke__pch.h"


Vtb_smoke_std::Vtb_smoke_std() = default;
Vtb_smoke_std::~Vtb_smoke_std() = default;

void Vtb_smoke_std::ctor(Vtb_smoke__Syms* symsp, const char* namep) {
    vlSymsp = symsp;
    vlNamep = strdup(Verilated::catName(vlSymsp->name(), namep));
    // Reset structure values
}

void Vtb_smoke_std::__Vconfigure(bool first) {
    (void)first;  // Prevent unused variable warning
}

void Vtb_smoke_std::dtor() {
    VL_DO_DANGLING(std::free(const_cast<char*>(vlNamep)), vlNamep);
}
