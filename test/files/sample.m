(* A Mathematica-syntax file for the tests. read_file returns the value of the last expression. *)
ssTestCube[x_] := x^3
ssTestA = ssTestCube[2];
ssTestB = Expand[(1 + y)^2]

ssTestSum = {1,
             2, 3} // Total;
ssTestA + 1
