// MatMulC2.bsv --- Design C2: Design C with two K-terms per cycle.
// (Extra exploration, not one of the three required designs.)
//
// Same as Design C (two banks of A and B, rl_mul_start / rl_mul_step /
// rl_read_c), except that the engine does two K-terms per cycle, so a Mul
// takes 2 cycles instead of 4.
//
//   rg_step : 0 on the first step, 1 on the second.
//   base    : {rg_step, 1'b0}, so 0 on the first step and 2 on the second.
//             The engine adds a[i][base]*b[base][j] and
//             a[i][base+1]*b[base+1][j].
//
// Indexing with a value computed from rg_step lets the same multipliers be
// used on both steps. Writing the four products out with constant indices
// in two branches would build separate multipliers for each.

// The stall saving is capped at 2 x 256 output tiles = 512 cycles, but the
// extra depth is paid on every cycle, so C2 is worse than C on cycles x depth
// and cells x depth.

// To test this design on its own: copy this file's contents into MatMul.bsv.

package MatMul;

import Vector   :: *;
import FIFOF    :: *;
import MM_Types :: *;

(* synthesize *)
module mkMatMul (MatMul_IFC);

   Reg #(A_Mat) rg_a0 <- mkReg (replicate (replicate (0)));
   Reg #(A_Mat) rg_a1 <- mkReg (replicate (replicate (0)));
   Reg #(B_Mat) rg_b0 <- mkReg (replicate (replicate (0)));
   Reg #(B_Mat) rg_b1 <- mkReg (replicate (replicate (0)));

   Reg #(C_Mat) rg_c <- mkReg (replicate (replicate (0)));

   Reg #(Bit #(1)) rg_wbank <- mkReg (0);   
   Reg #(Bit #(1)) rg_rbank <- mkReg (0);   

   Reg #(Bool)     rg_busy <- mkReg (False);  
   Reg #(Bit #(1)) rg_step <- mkReg (0);     

   FIFOF #(MM_Req) f_req <- mkFIFOF;
   FIFOF #(MM_Rsp) f_rsp <- mkFIFOF;

   rule rl_load_a (f_req.first matches tagged LoadA .w);
      f_req.deq;
      if (rg_wbank == 0) begin
         let a = rg_a0;
         a[w.row] = reverse (unpack (w.word));
         rg_a0 <= a;
      end
      else begin
         let a = rg_a1;
         a[w.row] = reverse (unpack (w.word));
         rg_a1 <= a;
      end
      f_rsp.enq (mm_rsp_none);
   endrule

   rule rl_load_b (f_req.first matches tagged LoadB .w);
      f_req.deq;
      if (rg_wbank == 0) begin
         let b = rg_b0;
         b[w.row] = reverse (unpack (w.word));
         rg_b0 <= b;
      end
      else begin
         let b = rg_b1;
         b[w.row] = reverse (unpack (w.word));
         rg_b1 <= b;
      end
      f_rsp.enq (mm_rsp_none);
   endrule

   rule rl_mul_start (f_req.first matches tagged Mul &&& !rg_busy);
      $display ("rl_mul_start: wbank=%0d rbank(next)=%0d", rg_wbank, rg_wbank);
      f_req.deq;
      rg_rbank <= rg_wbank;
      rg_wbank <= ~rg_wbank;
      rg_busy  <= True;
      rg_step  <= 0;
      f_rsp.enq (mm_rsp_none);
   endrule

   // ---- The K-step engine: 2 K-terms per cycle,

   rule rl_mul_step (rg_busy);
      Bit #(2) base = {rg_step, 1'b0};   
      $display ("rl_mul_step: rg_step=%0d base=%0d", rg_step, base);
      C_Mat c = rg_c;
      A_Mat a = (rg_rbank == 0) ? rg_a0 : rg_a1;
      B_Mat b = (rg_rbank == 0) ? rg_b0 : rg_b1;

      for (Integer i = 0; i < m_dim; i = i + 1)
         for (Integer j = 0; j < n_dim; j = j + 1) begin
            Acc s = c[i][j];
            s = s + (signExtend (a[i][base])     * signExtend (b[base][j]));
            s = s + (signExtend (a[i][base + 1]) * signExtend (b[base + 1][j]));
            c[i][j] = s;
         end
      rg_c <= c;

      if (rg_step == 1)
         rg_busy <= False;
      else
         rg_step <= 1;
   endrule

   rule rl_read_c (f_req.first matches tagged ReadC .x &&& !rg_busy);
      $display ("rl_read_c: row=%0d chunk=%0d", x.row, x.chunk);
      f_req.deq;
      let c = rg_c;
      Acc v = c [x.row][x.chunk];
      c [x.row][x.chunk] = 0;
      rg_c <= c;
      f_rsp.enq (mm_rsp_value (pack (v)));
   endrule

   method Action req (MM_Req r) = f_req.enq (r);

   method ActionValue #(MM_Rsp) rsp;
      f_rsp.deq;
      return f_rsp.first;
   endmethod
endmodule

endpackage: MatMul