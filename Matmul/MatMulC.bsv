// MatMulC.bsv --- Design C: K-serial with double buffering.
//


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

   Reg #(Bool) rg_busy <- mkReg (False);   
   Reg #(Bit #(TLog #(K_DIM))) rg_l <- mkReg (0);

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
      f_req.deq;
      rg_rbank <= rg_wbank;
      rg_wbank <= ~rg_wbank;
      rg_busy  <= True;
      rg_l     <= 0;
      f_rsp.enq (mm_rsp_none);
   endrule

   rule rl_mul_step (rg_busy);
      Bit #(TLog #(K_DIM)) l = rg_l;
      C_Mat c = rg_c;'
































      
      A_Mat a = (rg_rbank == 0) ? rg_a0 : rg_a1;
      B_Mat b = (rg_rbank == 0) ? rg_b0 : rg_b1;
      for (Integer i = 0; i < m_dim; i = i + 1)
         for (Integer j = 0; j < n_dim; j = j + 1)
            c[i][j] = c[i][j] + (signExtend (a[i][l]) * signExtend (b[l][j]));
      rg_c <= c;

      if (l == fromInteger (k_dim - 1))
         rg_busy <= False;
      else
         rg_l <= l + 1;
   endrule

   rule rl_read_c (f_req.first matches tagged ReadC .x &&& !rg_busy);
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
