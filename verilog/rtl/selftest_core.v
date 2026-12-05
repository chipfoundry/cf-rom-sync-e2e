// Self-test macro: sequencer plus CF_SRAM_1024x32.
//
// Hardened as one intermediate macro (u_selftest in user_project_wrapper),
// so the SRAM's met2 power pins are reached through this macro's own power
// grid, not the wrapper grid. The two CF_ROM_SYNC instances stay at wrapper
// level and take their address and control from the outputs here.
//
// Sequencer (starts on reset release, runs once):
//   1. ROM read: addresses 0..1023 are presented on rom_addr.
//   2. SRAM write: word a gets sram_pattern(a).
//   3. SRAM read: word a is read back and compared to sram_pattern(a).
//   then self_test_done is raised and the sequencer stops.
//   self_test_pass is high with self_test_done when every read matched.
//   After that, la_addr drives the ROM address so firmware can read both
//   images back on the logic analyzer.
//
// Power: with USE_POWER_PINS, VPWR and VGND carry the core supply and ground.
// The SRAM's vpwrac and vpwrpc are signal pins (LEF USE SIGNAL), so they are
// tied high in RTL, not connected to a supply.

`default_nettype none

module selftest_core (
`ifdef USE_POWER_PINS
    inout VPWR,
    inout VGND,
`endif
    input  wire       CLK,
    input  wire       RST,
    input  wire [9:0] la_addr,
    output wire [9:0] rom_addr,
    output wire       rom_en,
    output wire       rom_oe,
    output wire       self_test_done,
    output wire       self_test_pass,
    output wire [1:0] io_oeb_lo
);

    localparam [1:0] PH_ROM = 2'd0, PH_WR = 2'd1, PH_RD = 2'd2, PH_DONE = 2'd3;

    reg  [1:0]  phase;
    reg  [10:0] cnt;             // 0..1023 within a phase
    wire [9:0]  addr = cnt[9:0];

    always @(posedge CLK) begin
        if (RST) begin
            phase <= PH_ROM;
            cnt   <= 11'd0;
        end else if (phase != PH_DONE) begin
            if (cnt == 11'd1023) begin
                cnt   <= 11'd0;
                phase <= phase + 2'd1;
            end else begin
                cnt <= cnt + 11'd1;
            end
        end
    end

    // After the sequence, firmware sets the ROM address through the LA.
    assign rom_addr       = (phase == PH_DONE) ? la_addr : addr;
    assign rom_en         = 1'b1;
    assign rom_oe         = 1'b1;

    // Output enables for the two status pads; the wrapper is elaborate-only
    // and cannot tie constants itself.
    assign io_oeb_lo      = 2'b00;

    // Pattern written to SRAM word a and expected back on read.
    function [31:0] sram_pattern(input [9:0] a);
        sram_pattern = 32'hA5A5_0000 ^ {22'd0, a};
    endfunction

    wire sram_wr = (phase == PH_WR);
    wire sram_rd = (phase == PH_RD);

    wire [31:0] sram_do;
    wire        sram_scan_out;

    // Read-back check. The flow-through SRAM shows the word read in the
    // previous cycle on DO, so the compare is one cycle behind the address.
    reg        rd_q;
    reg  [9:0] rd_addr_q;
    reg        sram_fail;
    always @(posedge CLK) begin
        if (RST) begin
            rd_q      <= 1'b0;
            rd_addr_q <= 10'd0;
            sram_fail <= 1'b0;
        end else begin
            rd_q      <= sram_rd;
            rd_addr_q <= addr;
            if (rd_q && (sram_do !== sram_pattern(rd_addr_q)))
                sram_fail <= 1'b1;
        end
    end

    // The last compare lands two edges after the sequencer reaches PH_DONE.
    // Delay done by two edges so done and pass are valid together.
    reg done_q1, done_q2;
    always @(posedge CLK) begin
        if (RST) begin
            done_q1 <= 1'b0;
            done_q2 <= 1'b0;
        end else begin
            done_q1 <= (phase == PH_DONE);
            done_q2 <= done_q1;
        end
    end

    assign self_test_done = done_q2;
    assign self_test_pass = done_q2 & ~sram_fail;

    // CF_SRAM_1024x32: single-port, flow-through read. Active mode per the
    // CF_SRAM integration doc: WLOFF=0, WLBI=0, TM=0, SM=0, scan inputs low.
    // Power switch not used: vpwrm, vpwra, vpwrp, and vpb are the core
    // supply, and vgnd and vnb are ground.
    CF_SRAM_1024x32 u_sram (
`ifdef USE_POWER_PINS
        .vpwrm  (VPWR),
        .vpwra  (VPWR),
        .vpwrp  (VPWR),
        .vpb    (VPWR),
        .vgnd   (VGND),
        .vnb    (VGND),
`endif
        .vpwrac (1'b1),
        .vpwrpc (1'b1),
        .DO        (sram_do),
        .ScanOutCC (sram_scan_out),
        .AD        (addr),
        .BEN       (32'hFFFF_FFFF),
        .CLKin     (CLK),
        .DI        (sram_pattern(addr)),
        .EN        (sram_wr | sram_rd),
        .R_WB      (~sram_wr),
        .ScanInCC  (1'b0),
        .ScanInDL  (1'b0),
        .ScanInDR  (1'b0),
        .SM        (1'b0),
        .TM        (1'b0),
        .WLBI      (1'b0),
        .WLOFF     (1'b0)
    );

endmodule

`default_nettype wire
