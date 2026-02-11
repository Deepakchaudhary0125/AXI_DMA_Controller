`timescale 1ns/1ps

module tb_dma_controller();

 logic clk;
 logic rstn;

//=======================================
// -----------CPU Interface--------------
//=======================================

   logic [31:0] cpu_src_add;
   logic [31:0] cpu_dest_add;
   logic [1:0]  trans_func;
   logic        cpu_cmd_vali;
   logic        cpu_cmd_ready;

//=======================================
// ----AXI read Slave to Peripheral -----
//=======================================

    logic [31:0] AR_ADDER_PERIPH;
    logic        AR_READY_PERIPH;
    logic        AR_VALID_PERIPH;

    logic [31:0] R_DATA_PERIPH;
    logic        R_READY_PERIPH;
    logic        R_VALID_PERIPH;
    logic [1:0]  RRESP_PERIPH;

//=======================================
// ----AXI Write Slave to Memory--------
//=======================================

  logic [31:0]  AW_ADDR_RAM;
  logic         AW_VALID_RAM;
  logic         AW_READY_RAM;

  logic [31:0]  W_DATA_RAM;
  logic         W_VALID_RAM;
  logic         W_READY_RAM;

  logic [1:0]  B_RESP_RAM;
  logic        B_VALID_RAM;
  logic        B_READY_RAM;

//=======================================
//-------Status Signals-----------------
//=======================================

 logic        transfer_active;
 logic        transfer_complete;
 logic        transfer_error;



dmac_controller_top dut(
  .clk                (clk),
  .rst_n              (rst_n),
  .cpu_src_add       (cpu_src_add),
  .cpu_dest_add      (cpu_dest_add),
  .cpu_trans_func     (cpu_trans_func),
  .cpu_cmd_valid      (cpu_cmd_valid),
  .cpu_cmd_ready      (cpu_cmd_ready),
  .AR_ADDR_PERIPH     (AR_ADDR_PERIPH),
  .AR_VALID_PERIPH    (AR_VALID_PERIPH),
  .AR_READY_PERIPH    (AR_READY_PERIPH),
  .R_DATA_PERIPH      (R_DATA_PERIPH),
  .R_VALID_PERIPH     (R_VALID_PERIPH),
  .R_RESP_PERIPH      (R_RESP_PERIPH),
  .R_READY_PERIPH     (R_READY_PERIPH),
  .AW_ADDR_RAM        (AW_ADDR_RAM),
  .AW_VALID_RAM       (AW_VALID_RAM),
  .AW_READY_RAM       (AW_READY_RAM),
  .W_DATA_RAM         (W_DATA_RAM),
  .W_VALID_RAM        (W_VALID_RAM),
  .W_READY_RAM        (W_READY_RAM),
  .B_VALID_RAM        (B_VALID_RAM),
  .B_RESP_RAM         (B_RESP_RAM),
  .B_READY_RAM        (B_READY_RAM),
  .transfer_active    (transfer_active),
  .transfer_complete  (transfer_complete),
  .transfer_error     (transfer_error)
);

// axi_lite_read dut(
//     .ACLK(clk),
//     .ARSTn(rstn),
//     .ARADDER(AR_ADDER_PERIPH),
//     .ARREADY(AR_AREADY_PERIPH),
//     .ARVALID(AR_VALID_PERIPH),
//     .RDATA(R_DATA_PERIPH),
//     .RREADY(R_READY_PERIPH),
//     .RVALID(R_VALID_PERIPH),
//     .RRESP(RRESP_PERIPH),
//     .trans_func (cpu_trans_func)

// );


// axi_lite_write dut(

// .ACLK       (clk),
// .ARSTn      (rst_n),
// .AWADDR     (AW_ADDR_RAM),
// .AWVALID    (AW_VALID_RAM),
// .AWREADY    (AW_READY_RAM),
// .WDATA      (W_DATA_RAM),
// .WVALID     (W_VALID_RAM),
// .WREADY     (W_READY_RAM),
// .BVALID     (B_VALID_RAM),
// .BREADY     (B_READY_RAM),
// .BRESP      (B_RESP_RAM)

// );


// ========================================================================
    // Clock Generation
    // ========================================================================
    
initial begin
  clk = 0;
  forever #5 clk = ~clk;  // 100MHz
end

// ========================================================================
// Test Stimulus
// ========================================================================


initial begin
  $dumpfile("dump.vcd");
  $dumpvars(0,tb_dma_controller);


// Initializing Signals

  rstn = 0;
  cpu_dest_add = 32'h0;
  cpu_src_add = 32'h0;
  cpu_trans_func = 0;
  cpu_cmd_valid=0;

  $display("\n========================================");
  $display("[%0t] Applying Reset", $time);
  $display("========================================\n");

  repeat(5) @(posedge clk);
  rstn=1;
  $display("[%0t] Releasing Reset", $time);
  repeat(3) @(posedge clk);

        // ====================================================================
        // TEST 1: Peripheral to Memory Transfer (P->M)
        // ====================================================================

        $display("========================================");
        $display("Peripheral to Memory Transfer  P->M");
        $display("========================================");

        cpu_dest_add  = 32'hE4B029A1;
        cpu_src_add   = 32'h728EA53B;
        cpu_trans_func= 2'b00;
        cpu_cmd_valid = 1'b1;

        @(posedge clk);
        wait(cpu_cmd_ready);
        @(posedge clk);
        cpu_cmd_ready=0;

        $display("[%0t] DMA Command Issued:", $time);
        $display("  Source (Peripheral): 0x%08h", cpu_src_addr);
        $display("  Dest (RAM):          0x%08h", cpu_dest_addr);
        $display("  Function:            P->M\n");
              
        // Wait for transfer to complete
        wait(transfer_complete);
        $display("[%0t] ✓ Transfer Complete!\n", $time);
              
        repeat(10) @(posedge clk);

        // ====================================================================
        // TEST 2: Memory to Peripheral Transfer (M->P)
        // ====================================================================
        $display("========================================");
        $display("TEST 2: Memory → Peripheral Transfer");
        $display("========================================");
        
        cpu_src_addr   = 32'h2000;       // Read from RAM
        cpu_dest_addr  = 32'h0F7C88D3;   // Write to peripheral
        cpu_trans_func = 2'b01;           // M->P
        cpu_cmd_valid  = 1;
        
        @(posedge clk);
        wait(cpu_cmd_ready);
        @(posedge clk);
        cpu_cmd_valid = 0;
        
        $display("[%0t] DMA Command Issued:", $time);
        $display("  Source (RAM):        0x%08h", cpu_src_addr);
        $display("  Dest (Peripheral):   0x%08h", cpu_dest_addr);
        $display("  Function:            M->P\n");
        
        wait(transfer_complete);
        $display("[%0t] ✓ Transfer Complete!\n", $time);
        
        repeat(10) @(posedge clk);

end
        always @(posedge clk) begin
          if (AR_VALID_PERIPH && AR_READY_PERIPH) begin
              $display("[%0t] [READ REQ] Address: 0x%08h", $time, AR_ADDR_PERIPH);
          end
          
          if (R_VALID_PERIPH && R_READY_PERIPH) begin
              $display("[%0t] [READ DATA] Data: 0x%08h (%0d)", $time, R_DATA_PERIPH, R_DATA_PERIPH);
          end
          
          if (AW_VALID_RAM && AW_READY_RAM) begin
              $display("[%0t] [WRITE ADDR] Address: 0x%08h", $time, AW_ADDR_RAM);
          end
          
          if (W_VALID_RAM && W_READY_RAM) begin
              $display("[%0t] [WRITE DATA] Data: 0x%08h (%0d)", $time, W_DATA_RAM, W_DATA_RAM);
          end
          
          if (B_VALID_RAM && B_READY_RAM) begin
              $display("[%0t] [WRITE RESP] Response: %s", $time, 
                       (B_RESP_RAM == 2'b00) ? "OKAY" : "ERROR");
          end
      end
      
      // Timeout
      initial begin
          #100000;
          $display("\n[ERROR] Simulation timeout!");
          $finish;
      end

endmodule 