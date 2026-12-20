ÿØÿÛ«schematic
  «component (-100,-200) 0 0
    «symbol R
      «type: R»
      «description: Resistor(USA Style Symbol)»
      «shorted pins: false»
      «line (0,200) (0,180) 0 0 0x1000000 -1 -1»
      «line (0,-180) (0,-200) 0 0 0x1000000 -1 -1»
      «zigzag (-80,180) (80,-180) 0 0 0 0x1000000 -1 -1»
      «text (100,150) 1 7 0 0x1000000 -1 -1 "R1"»
      «text (100,-150) 1 7 0 0x1000000 -1 -1 "10K"»
      «pin (0,200) (0,0) 1 0 0 0x0 -1 "+"»
      «pin (0,-200) (0,0) 1 0 0 0x0 -1 "-"»
    »
  »
  «component (400,-200) 0 0
    «symbol C
      «type: C»
      «description: Capacitor»
      «shorted pins: false»
      «line (0,200) (0,40) 0 0 0x1000000 -1 -1»
      «line (0,-40) (0,-200) 0 0 0x1000000 -1 -1»
      «rect (-130,-40) (130,-30) 0 0 0 0x1000000 0x3000000 -1 0 -1»
      «rect (-130,30) (130,40) 0 0 0 0x1000000 0x3000000 -1 0 -1»
      «text (100,150) 1 7 0 0x1000000 -1 -1 "C1"»
      «text (100,-150) 1 7 0 0x1000000 -1 -1 "10p"»
      «pin (0,200) (0,0) 1 0 0 0x0 -1 "+"»
      «pin (0,-200) (0,0) 1 0 0 0x0 -1 "-"»
    »
  »
  «component (-1200,-600) 0 0
    «symbol V
      «type: V»
      «description: Independent Voltage Source»
      «shorted pins: false»
      «line (0,-130) (0,-200) 0 0 0x1000000 -1 -1»
      «line (0,200) (0,130) 0 0 0x1000000 -1 -1»
      «rect (-25,77) (25,73) 0 0 0 0x1000000 0x3000000 -1 0 -1»
      «rect (-2,50) (2,100) 0 0 0 0x1000000 0x3000000 -1 0 -1»
      «rect (-25,-73) (25,-77) 0 0 0 0x1000000 0x3000000 -1 0 -1»
      «ellipse (-130,130) (130,-130) 0 0 0 0x1000000 0x1000000 -1 -1»
      «text (100,150) 1 7 0 0x1000000 -1 -1 "V3"»
      «text (100,-150) 1 7 0 0x1000000 -1 -1 "pulse -50m 50m 250n 1n 1n 1µ 2µ"»
      «pin (0,200) (0,0) 1 0 0 0x0 -1 "+"»
      «pin (0,-200) (0,0) 1 0 0 0x0 -1 "-"»
    »
  »
  «component (-2400,-600) 0 0
    «symbol V
      «type: V»
      «description: Independent Voltage Source»
      «shorted pins: false»
      «line (0,-130) (0,-200) 0 0 0x1000000 -1 -1»
      «line (0,200) (0,130) 0 0 0x1000000 -1 -1»
      «rect (-25,77) (25,73) 0 0 0 0x1000000 0x3000000 -1 0 -1»
      «rect (-2,50) (2,100) 0 0 0 0x1000000 0x3000000 -1 0 -1»
      «rect (-25,-73) (25,-77) 0 0 0 0x1000000 0x3000000 -1 0 -1»
      «ellipse (-130,130) (130,-130) 0 0 0 0x1000000 0x1000000 -1 -1»
      «text (100,150) 1 7 0 0x1000000 -1 -1 "V1"»
      «text (100,-150) 1 7 0 0x1000000 -1 -1 "15"»
      «pin (0,200) (0,0) 1 0 0 0x0 -1 "+"»
      «pin (0,-200) (0,0) 1 0 0 0x0 -1 "-"»
    »
  »
  «component (-1800,-600) 0 0
    «symbol V
      «type: V»
      «description: Independent Voltage Source»
      «shorted pins: false»
      «line (0,-130) (0,-200) 0 0 0x1000000 -1 -1»
      «line (0,200) (0,130) 0 0 0x1000000 -1 -1»
      «rect (-25,77) (25,73) 0 0 0 0x1000000 0x3000000 -1 0 -1»
      «rect (-2,50) (2,100) 0 0 0 0x1000000 0x3000000 -1 0 -1»
      «rect (-25,-73) (25,-77) 0 0 0 0x1000000 0x3000000 -1 0 -1»
      «ellipse (-130,130) (130,-130) 0 0 0 0x1000000 0x1000000 -1 -1»
      «text (100,150) 1 7 0 0x1000000 -1 -1 "V2"»
      «text (100,-150) 1 7 0 0x1000000 -1 -1 "-15"»
      «pin (0,200) (0,0) 1 0 0 0x0 -1 "+"»
      «pin (0,-200) (0,0) 1 0 0 0x0 -1 "-"»
    »
  »
  «component (-800,100) 0 0
    «symbol UniversalOpAmp1
      «type: X»
      «description: (LTspice) UniversalOpAmp1»
      «library file: |.subckt level1 1 2 3 4 5\nXA1 2 1 0 0 0 0 5 0 LTspiceOTA-SymVddVss-A1 G={Avol/Rout} ref={Vos} Cout={Cout} en={en} enk={enk} in={in} ink={ink} incm={incm} incmk={incmk} Vhigh=1e308 Vlow=-1e308 Rout={Rout}\n.subckt LTspiceOTA-SymVddVss-A1 N1 N2 N3 N4 N5 N6 N7 N8\nÃ1 Vdd Vss O1 N1 N2 N3 N4 ¥ ¥ ¥ ¥ ¥ ¥ ¥ ¥ ¥ MultGmAmp Gm=Gm VOS1=ref EN=en ENK=enk IN=in INK=ink Rout=Rout Capvdd=Cout/2 Capvss=Cout/2 Vdsat=1p\n×1 «O1 0 N7 N6» Turns=1 1\nV1 Vdd 0 Vdd\nV2 Vss 0 Vss\n.param g=1 Vhigh=2 Vlow=0 Iout=10µ Isink=Iout ref=0 en=0 enk=0 in=0 ink=0 Rout=1/1e-12 Cout=0\n.param Gm=max(1p,g)\n.param Vdd=min(Vhigh,1e9)\n.param Vss=max(Vlow,-1e9)\n.ends LTspiceOTA-SymVddVss-A1\nR5 2 3 {2*Rin} noiseless\nR6 1 4 {2*Rin} noiseless\nR1 3 1 {2*Rin} noiseless\nR2 2 4 {2*Rin} noiseless\n.param Rout=.1\n.param Cout={Avol/GBW/2/pi/Rout}\n.param Avol=1Meg GBW=10Meg Slew=10Meg ilimit=25m rail=0 Vos=0\n.param en=0 enk=0 in=0 ink=0 incm=0 incmk=0 Rin=1G\n.ends level1»
      «shorted pins: false»
      «line (-150,-200) (-50,-200) 0 0 0x1000000 -1 -1»
      «line (-150,200) (-50,200) 0 0 0x1000000 -1 -1»
      «line (-100,-150) (-100,-250) 0 0 0x1000000 -1 -1»
      «line (-200,-450) (-200,450) 0 0 0x1000000 -1 -1»
      «line (-200,450) (400,0) 0 0 0x1000000 -1 -1»
      «line (400,0) (-200,-450) 0 0 0x1000000 -1 -1»
      «line (50,300) (110,300) 0 0 0x1000000 -1 -1»
      «line (80,330) (80,270) 0 0 0x1000000 -1 -1»
      «line (50,-300) (110,-300) 0 0 0x1000000 -1 -1»
      «text (200,550) 1 7 0 0x1000000 -1 -1 "X1"»
      «text (-150,0) 1 7 0 0x1000000 -1 -1 "level1"»
      «text (200,400) 1 7 0 0x1000000 -1 -1 "Avol=1Meg GBW=10Meg Vos=0"»
      «text (200,250) 1 7 0 0x1000000 -1 -1 "En=0 Enk=0 In=0 Ink=0 Rin=500Meg"»
      «pin (-200,-200) (20,0) 1 15 0 0x0 -1 "IN+"»
      «pin (-200,200) (20,0) 1 15 0 0x0 -1 "IN-"»
      «pin (0,300) (20,0) 1 15 0 0x0 -1 "Vdd"»
      «pin (0,-300) (-20,0) 1 15 0 0x0 -1 "Vss"»
      «pin (400,0) (-20,0) 1 15 0 0x0 -1 "OUT"»
    »
  »
  «net (-100,-500) 1 13 0 "GND"»
  «net (400,-500) 1 13 0 "GND"»
  «net (400,100) 1 14 0 "OUT"»
  «net (-1200,-800) 1 13 0 "GND"»
  «net (-800,600) 1 14 0 "+V"»
  «net (-800,-400) 1 13 0 "-V"»
  «net (-2400,-800) 1 13 0 "GND"»
  «net (-1800,-800) 1 13 0 "GND"»
  «net (-2400,-400) 1 14 0 "+V"»
  «net (-1800,-400) 1 14 0 "-V"»
  «net (-1200,-100) 1 14 0 "IN"»
  «junction (-100,100)»
  «wire (-400,100) (-100,100) "OUT"»
  «wire (-1000,300) (-1200,300) "OUT"»
  «wire (-1200,300) (-1200,1100) "OUT"»
  «wire (-1200,1100) (-100,1100) "OUT"»
  «wire (-100,100) (-100,0) "OUT"»
  «wire (-100,1100) (-100,100) "OUT"»
  «wire (-100,-500) (-100,-400) "GND"»
  «wire (400,0) (400,100) "OUT"»
  «wire (400,-500) (400,-400) "GND"»
  «wire (400,100) (-100,100) "OUT"»
  «wire (-1000,-100) (-1200,-100) "IN"»
  «wire (-1200,-400) (-1200,-100) "IN"»
  «wire (-800,-200) (-800,-400) "-V"»
  «wire (-800,600) (-800,400) "+V"»
  «text (-2550,-1300) 1 7 0 0x1000000 -1 -1 "ï»¿.tran 1.5Âµ\n.plot V(IN) V(OUT)"»
»

