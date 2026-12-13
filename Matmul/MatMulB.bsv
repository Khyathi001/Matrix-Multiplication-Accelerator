// MatMulB.bsv --- Design B: K-serial.


package MatMul;

import Vector   :: *;
import FIFOF    :: *;
import MM_Types :: *;

(* synthesize *)
module mkMatMul (MatMul_IFC);

   Reg #(A_Mat) rg_a <- mkReg (replicate (replicate (0)));
   Reg #(B_Mat) rg_b <- mkReg (replicate (replicate (0)));
   Reg #(C_Mat) rg_c <- mkReg (replicate (replicate (0)));

   Reg #(Bit #(TLog #(K_DIM))) rg_l <- mkReg (0);

   FIFOF #(MM_Req) f_req <- mkFIFOF;
   FIFOF #(MM_Rsp) f_rsp <- mkFIFOF;

   rule rl_load_a (f_req.first matches tagged LoadA .w);
      f_req.deq;
      let a = rg_a;
      a[w.row] = reverse (unpack (w.word));
      rg_a <= a;
      f_rsp.enq (mm_rsp_none);
   endrule

   rule rl_load_b (f_req.first matches tagged LoadB .w);
      f_req.deq;
      let b = rg_b;
      b[w.row] = reverse (unpack (w.word));
      rg_b <= b;
      f_rsp.enq (mm_rsp_none);
   endrule

   rule rl_mul (f_req.first matches tagged Mul);
      Bit #(TLog #(K_DIM)) l = rg_l;
      C_Mat c = rg_c;
      for (Integer i = 0; i < m_dim; i = i + 1)
         for (Integer j = 0; j < n_dim; j = j + 1)
            c[i][j] = c[i][j] + (signExtend (rg_a[i][l]) * signExtend (rg_b[l][j]));
      rg_c <= c;

      if (l == fromInteger (k_dim - 1)) begin
         rg_l <= 0;
         f_req.deq;
         f_rsp.enq (mm_rsp_none);
      end
      else
         rg_l <= l + 1;
   endrule

   rule rl_read_c (f_req.first matches tagged ReadC .x);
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



