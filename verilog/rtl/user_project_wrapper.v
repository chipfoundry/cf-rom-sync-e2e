// SPDX-License-Identifier: Apache-2.0
//
// End-to-end test wrapper (Caravel user project).
//
// Macros:
//   u_selftest   selftest_core: self-test sequencer plus CF_SRAM_1024x32
//   u_rom_boot   CF_ROM_SYNC__boot, image rom/CF_ROM_SYNC__boot.rom
//   u_rom_data1  CF_ROM_SYNC__data1, image rom/CF_ROM_SYNC__data1.rom
//
// The ROM tags select the images. Do not rename the cells by hand.
//
// self_test_done drives io_out[37] and self_test_pass drives io_out[36]. The other pads and the Wishbone and
// logic-analyzer ports are unused: outputs are driven low and inputs are ignored.

`default_nettype none

module user_project_wrapper #(
    parameter BITS = 32
) (
`ifdef USE_POWER_PINS
    inout vdda1,
    inout vdda2,
    inout vssa1,
    inout vssa2,
    inout vccd1,
    inout vccd2,
    inout vssd1,
    inout vssd2,
`endif
    input wb_clk_i,
    input wb_rst_i,

    // Wishbone slave (unused)
    input         wbs_stb_i,
    input         wbs_cyc_i,
    input         wbs_we_i,
    input  [3:0]  wbs_sel_i,
    input  [31:0] wbs_dat_i,
    input  [31:0] wbs_adr_i,
    output        wbs_ack_o,
    output [31:0] wbs_dat_o,

    // Logic analyzer (unused)
    input  [127:0] la_data_in,
    output [127:0] la_data_out,
    input  [127:0] la_oenb,

    // GPIO pads
    input  [`MPRJ_IO_PADS-1:0] io_in,
    output [`MPRJ_IO_PADS-1:0] io_out,
    output [`MPRJ_IO_PADS-1:0] io_oeb,

    // Analog (unused)
    inout [`MPRJ_IO_PADS-10:0] analog_io,

    input user_clock2,
    output [2:0] user_irq
);

    // ------------------------------------------------------------------
    // Self-test macro: sequencer and SRAM
    // ------------------------------------------------------------------
    wire [9:0] rom_addr;
    wire       rom_en;
    wire       rom_oe;
    wire       self_test_done;
    wire       self_test_pass;

    selftest_core u_selftest (
`ifdef USE_POWER_PINS
        .VPWR(vccd1),
        .VGND(vssd1),
`endif
        .CLK          (wb_clk_i),
        .RST          (wb_rst_i),
        .rom_addr     (rom_addr),
        .rom_en       (rom_en),
        .rom_oe       (rom_oe),
        .self_test_done(self_test_done),
        .self_test_pass(self_test_pass)
    );

    // ------------------------------------------------------------------
    // ROMs: addresses come from u_selftest
    // ------------------------------------------------------------------
    wire [7:0] boot_do;
    CF_ROM_SYNC__boot u_rom_boot (
`ifdef USE_POWER_PINS
        .vpwr(vccd1),
        .vgnd(vssd1),
`endif
        .DO  (boot_do),
        .A   (rom_addr),
        .EN  (rom_en),
        .CLK (wb_clk_i),
        .RST (wb_rst_i),
        .OE  (rom_oe)
    );

    wire [7:0] data1_do;
    CF_ROM_SYNC__data1 u_rom_data1 (
`ifdef USE_POWER_PINS
        .vpwr(vccd1),
        .vgnd(vssd1),
`endif
        .DO  (data1_do),
        .A   (rom_addr),
        .EN  (rom_en),
        .CLK (wb_clk_i),
        .RST (wb_rst_i),
        .OE  (rom_oe)
    );

    // ------------------------------------------------------------------
    // Pads and unused Caravel outputs
    // ------------------------------------------------------------------
    assign io_out = {self_test_done, self_test_pass, {(`MPRJ_IO_PADS-2){1'b0}}};
    assign io_oeb = {1'b0, 1'b0, {(`MPRJ_IO_PADS-2){1'b1}}};

    assign wbs_ack_o  = 1'b0;
    assign wbs_dat_o  = 32'd0;
    assign la_data_out = 128'd0;
    assign user_irq   = 3'd0;

endmodule

`default_nettype wire
