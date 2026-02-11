

module axi_lite_read (
     // Global Signals
     input          ACLK,
     input          ARSTn,
     
     // Signals by Master
     input [31:0]   ARADDER ,     // ADDRESS SENT ON CHANNEL BY MASTER
     input          ARVALID,       //  VALID ADDRESS SENT ON CHANNEL 
     output logic   ARREADY,       // MASTER IS READY TO GET RESPONSE 

     // Signals by Slave
     input               RREADY,
     output logic [31:0] RDATA ,
     output logic [1:0]  RRESP,   // Response signal, 00 for OKAY
     output logic        RVALID ,    // DATA SENT BY SLAVE IS VALID

    //CPU command 
     input [1:0] trans_func
    
);

parameter  IDLE= 2'b00 ,ACK_ADD  = 2'b01, READ_DATA = 2'b10;
            
logic [1:0] state;

// Memory arrays for addresses and corresponding data
logic [31:0] addr_array [0:9];   // 10 addresses
logic [31:0] data_array [0:9];   // 10 data values

logic [31:0] reg_data;
logic [31:0] reg_addr;
logic addr_found;
integer i=0;


// Initialize memory array using $readmemh
initial begin
    $readmemh("data.txt", data_array);
    $readmemh("address.txt", addr_array);

    $display("Address data pairs");
    for(i=0; i<10; i++) begin
        $display("Index[%0d]: Address ->0x%08h  and Data ->0x%08h  (%0d)",i, addr_array[i], data_array[i], data_array[i] );
    end
end

// Address matching process
always @(*) begin
    reg_data<=0;
    addr_found =0;
    reg_data = 32'd0; // Default value
    for(i=0; i<10; i++) begin
        if(reg_addr == addr_array[i]) begin
            reg_data = data_array[i];
            addr_found= 1'b1;
        end
    end
end


     

/// Main FSM
always @(posedge ACLK or negedge ARSTn) begin
     if(!ARSTn) begin
          state <= IDLE;
          ARREADY <= 1'b0;
          RVALID  <= 1'b0;
          RDATA   <= 32'd0;
          RRESP   <= 2'b00;
          reg_addr  <= 32'd0;

     end else begin
       case(state)

          IDLE:  begin
               RVALID <=1'b0;  // intitallly data channel is not in use
                    if(ARVALID) begin
                         ARREADY<=1'b1;
                         reg_addr<= ARADDER;
                         state<=ACK_ADD;
                    end else 
                         ARREADY<=1'b0;
          end

          ACK_ADD : begin
               state<=READ_DATA;
               ARREADY<= 1'b0; 
          end
          

          READ_DATA: begin
                    RVALID  <=1'b1;
                    RDATA   <= reg_data;
                    RRESP   <=2'b00;

                    if(addr_found) begin
                        RRESP <= 2'b00;
                    end
                    else begin 
                        RRESP<=0;
                    end
               
                    if(RREADY ) begin
                         state<=IDLE;
                         RVALID<=1'b0;
                    end else begin
                    state  <= READ_DATA; // Wait for RREADY
               end
            end
          
            default: begin
                state<=IDLE;
            end
        endcase
    end
     
end
endmodule


//TestBench

`timescale 1ps/1ps
module tb_axi();

reg         ACLK;
reg         ARSTn;
reg  [31:0] ARADDER;
reg         ARVALID;
reg         RREADY;

wire        ARREADY;
wire [31:0] RDATA;
wire [1:0]  RRESP;
wire        RVALID;


axi_lite_read dut(
     .ACLK    (ACLK),
    .ARSTn   (ARSTn),
    .ARADDER  (ARADDER),
    .ARVALID (ARVALID),
    .RREADY  (RREADY),
    .ARREADY (ARREADY),
    .RDATA   (RDATA),
    .RRESP   (RRESP),
    .RVALID  (RVALID)
);

// 100MHz clock Generation (10ns period)
initial begin
     ACLK = 0;
     forever #5 ACLK = ~ACLK; 
 end

  // Test variables
 integer i;
 integer errors = 0;
 integer successes = 0;

 // 4. Main stimulus block
 initial begin
     // Waveform dumping at the start
     $dumpfile("axi_read_tb.vcd");
     $dumpvars(0, tb_axi);

     
     ARSTn    <= 1'b0; 
     ARADDER  <= 32'b0;
     ARVALID  <= 1'b0;
     RREADY   <= 1'b0;

     // Reset applied
     $display("Reset applied at %0t",$time);
     #20;
     ARSTn   <= 1'b1; 
     $display("Reset released at %0t",$time);

    // Wait for a few clock cycles
     repeat(3) @(posedge ACLK);

     // Test all 10 address data pairs

     $display("=======================================");
     $display("Starting AXI Lite Read Transactions");
     $display("========================================\n");

     for( i=0; i<10; i++) begin
        read_transaction(dut.addr_array[i], dut.data_array[i], i);
        repeat(2) @(posedge ACLK);
     end

     // Testing invalid address
     $display("\n--- Testing Invalid Address ---");
     ARADDER = 32'hDEADBEEF;
     ARVALID=1;

     @(posedge ACLK);
    wait(ARREADY)
     @(posedge ACLK);
     ARVALID=0;

     RREADY=1;
     wait(RVALID);
     @(posedge ACLK);

     if (RRESP==2'b10) begin
        if (RRESP == 2'b10) begin
            $display("[%0t] ✓ PASS: Invalid address 0x%08h correctly returned SLVERR", 
                     $time, 32'hDEADBEEF);
            successes = successes + 1;
        end 
        else begin
            $display("[%0t] ✗ FAIL: Invalid address should return SLVERR (10), got %02b", 
                     $time, RRESP);
            errors = errors + 1;
        end

     RREADY=1;
     repeat(2) @( posedge ACLK);

     
        
        $display("\n========================================");
        $display("Test Summary");
        $display("========================================");
        $display("Total Transactions: %0d", successes + errors);
        $display("Passed: %0d", successes);
        $display("Failed: %0d", errors);
        
        if (errors == 0) begin
            $display("\n✓✓✓ ALL TESTS PASSED ✓✓✓\n");
            end 
            else begin
                $display("\n✗✗✗ SOME TESTS FAILED ✗✗✗\n");
            end
            
            #50;
            $finish;
        end
    end

    // ========================================================================
    // Task: Perform a single AXI read transaction
    // ========================================================================
        task read_transaction(
            input [31:0] addr,
            input [31:0] expected_data,
            input integer index
        );
        begin
            $display("-----------Transaction %0d------------",index); 
            $display("[%0t] Reading from address: 0x%08h", $time, addr);


            ARADDER=addr;
            ARVALID=1;

            @(posedge ACLK);
            wait(ARREADY);
            @(posedge ACLK);
            ARVALID=0;
            $display("[%0t] Address recieved by slave : 0x%08h", $time, addr);

            // Prepare to recieve data
            RREADY=1;
            wait(RVALID);
            @(posedge ACLK);

            if(RRESP==2'b00) begin
                if(RDATA==expected_data) begin
                    $display("[%0t] ✓ PASS: Data = 0x%08h (%0d) [Expected: 0x%08h]", 
                             $time, RDATA, RDATA, expected_data);
                    successes = successes + 1;
                end
                else begin
                    $display("[%0t] x FAIL: DATA :0x%08h,Expected: 0x%08h",$time, RDATA, expected_data);
                    errors=errors +1;
                end


            end else begin
                $display("[%0t] ✗ FAIL: Received error response RRESP=%02b", $time, RRESP);
                errors= errors +1;
            end

            // Complete handshake
            RREADY = 1'b0;
            $display("");
        end

    endtask

    initial begin
        #1000;
        $finish();
    end
endmodule