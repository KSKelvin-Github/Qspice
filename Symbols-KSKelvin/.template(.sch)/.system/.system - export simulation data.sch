ÿØÿÛ«schematic
  «text (-1850,-900) 1 7 0 0x1000000 -1 -1 "ï»¿; Export simulation data to a CSV file using the .system command\n;   - Syntax : QUX -Export <PATH> EXPR1[EXPR2,[EXPR]] [NPOINTS] CSV [-stdout]\n;   - this example save user-defined expressions V(OUT), I(L1), and V(IN,SW) across all simulation steps to ExportCSV.csv\n.system %QUX% -Export "%RAWFILE%" V(OUT),I(L1),V(IN,SW) all CSV -stdout>"ExportCSV-All.csv"\n.system %QUX% -Export "%RAWFILE%" V(OUT),I(L1),V(IN,SW) 1000 CSV -stdout>"ExportCSV-1000pts.csv""»
»

