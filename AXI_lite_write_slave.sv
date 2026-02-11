module axi_lite_write (
    input         ACLK,
    input         ARSTn,

// master port
    input  [31:0] AWADDR,
    input         AWVALID,
    output logic    AWREADY,

// slave port
    input  [31:0] WDATA,
    input         WVALID,
    output logic    WREADY,

//responses
    output logic   BVALID,
    input          BREADY,
    output logic  [1:0] BRESP
);

parameter IDLE  = 2'b00,
          START = 2'b01,
          DATA  = 2'b10,
          RESP  = 2'b11;

reg [1:0] state;

reg [31:0] addr_in_reg;
reg [31:0] data_in_reg;  

// Memory arrays for addresses and corresponding data
logic [31:0] addr_array [0:9];   // 10 addresses
logic [31:0] data_array [0:9];   // 10 data values

reg [31:0] slave_register;
integer i=0;

// Initialize memory array using $readmemh
initial begin
    $readmemh("data.txt",data_array);
    $readmemh("address.txt",addr_array);

    $display("Address data pairs are->");
    for(i=0; i<10;i++) begin
        $display("Index[%0d]: Address->0x%08h, Data ->0x%08h (%0d) ",i, addr_array[i], data_array[i], data_array[i]);
    end
end

always @(posedge ACLK or negedge ARSTn) begin
    if (!ARSTn) begin
        state          <= IDLE;
        AWREADY        <= 0;
        WREADY         <= 0;
        BVALID         <= 0;
        BRESP          <= 2'b00;
        slave_register <= 32'd0;
    end else begin
        // Default outputs
        AWREADY <= 0;
        WREADY  <= 0;

        case (state)

            IDLE: begin
                if (AWVALID) begin
                    AWREADY     <= 1;
                    addr_in_reg <= AWADDR;
                    state       <= START;
                end
            end

            START: begin
                if (WVALID) begin
                    WREADY       <= 1;
                    data_in_reg  <= WDATA;
                    slave_register <= WDATA;
                    state        <= RESP;
                end
            end

            RESP: begin
                BVALID <= 1;
                BRESP  <= 2'b00;  // OKAY

                if (BREADY) begin
                    BVALID <= 0;
                    state  <= IDLE;
                end
            end

        endcase
    end
end

endmodule


`timescale 1ns/1ps

module tb_axi_lite_write;

logic         ACLK;
logic         ARSTn;
logic  [31:0] AWADDR;
logic         AWVALID;
logic  [31:0] WDATA;
logic         WVALID;
logic         BREADY;

logic        AWREADY;
logic        WREADY;
logic        BVALID;
logic [1:0]  BRESP;

axi_lite_write dut (
    .ACLK     (ACLK),
    .ARSTn    (ARSTn),
    .AWADDR   (AWADDR),
    .AWVALID  (AWVALID),
    .AWREADY  (AWREADY),
    .WDATA    (WDATA),
    .WVALID   (WVALID),
    .WREADY   (WREADY),
    .BVALID   (BVALID),
    .BREADY   (BREADY),
    .BRESP    (BRESP)
);

initial begin
    ACLK = 0;
    forever #5 ACLK = ~ACLK;   // 100MHz clock
end

integer successes;
integer errors;
integer i;
initial begin
    $dumpfile("axi_write_tb.vcd");
    $dumpvars(0, tb_axi_lite_write);

    // Reset
    ARSTn   = 0;
    AWADDR  = 0;
    AWVALID = 0;
    WDATA   = 0;
    WVALID  = 0;
    BREADY  = 0;


    $display("Reset applied at %0t",$time); 
    #20;
    ARSTn = 1;
    $display("Reset released at %0t",$time); 

    for (i=0; i<10; i++) begin
        write_transaction(dut.addr_array[i],dut.data_array[i],i);
        repeat(2) @(posedge ACLK);
    end
 

    // Testing invalid address
    $display("testing Invalid address");

    AWADDR=32'hDEADBEEF;
    AWVALID=1;

    @(posedge ACLK);
    wait(AWREADY);
    @(posedge ACLK);
    AWVALID=0;

    WVALID=1;

    @(posedge ACLK);
    wait (WREADY);
    @(posedge ACLK);
    WVALID=0;

    BREADY=1;

    if (BRESP==2'b10) begin
        if (BRESP == 2'b10) begin
            $display("[%0t] ✓ PASS: Invalid address 0x%08h correctly returned SLVERR", 
                     $time, 32'hDEADBEEF);
            successes = successes + 1;
        end 
        else begin
            $display("[%0t] ✗ FAIL: Invalid address should return SLVERR (10), got %02b", 
                     $time, BRESP);
            errors = errors + 1;
        end

     wait(WREADY);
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


    task write_transaction(
    input [31:0] addr,
    input [31:0] expected_data,
    input integer index

    );

    begin
        $display("-----------Transaction %0d------------",index); 
        $display("[%0t] writing to address: 0x%08h", $time, addr);

    @(posedge ACLK);
    AWADDR  <= addr;
    AWVALID <= 1;
    
    @(posedge ACLK);
    wait (AWREADY) ;
    @(posedge ACLK);
    AWVALID <= 0;

    WDATA  <= expected_data;
    WVALID <= 1;

    @(posedge ACLK);
    wait (WREADY) 
    @(posedge ACLK);
    WVALID <= 0;

    BREADY <= 1;
    @(posedge ACLK);
    while (!BVALID) @(posedge ACLK);
    $display("BRESP = %b (expected 00)", BRESP);
    BREADY <= 0;

    #20;
    $finish;
    end
    endtask

endmodule
