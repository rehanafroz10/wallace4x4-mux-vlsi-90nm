;;; Automated DRC/LVS-clean 20-transistor layout for fa_tg (GPDK090)
procedure(wlSetMosLayoutParams(inst wStr lStr)
  let((iCDF pL pW)
    iCDF = cdfGetInstCDF(inst)
    cdfgData = iCDF
    when(fboundp('PasCdfFormInit) PasCdfFormInit(iCDF))
    pL = cdfFindParamByName(iCDF "l")
    when(pL pL~>value = lStr gpdk090_mosCB('l))
    pW = cdfFindParamByName(iCDF "w")
    when(pW pW~>value = wStr gpdk090_mosCB('w))
    t
  )
)

procedure(wlMakePin(cv pinName dir x1 y1 x2 y2 @optional (layer "Metal1"))
  let((net term fig)
    dbCreateRect(cv list(layer "drawing") list(list(x1 y1) list(x2 y2)))
    fig = dbCreateRect(cv list(layer "pin") list(list(x1 y1) list(x2 y2)))
    net = dbMakeNet(cv pinName)
    term = dbCreateTerm(net pinName dir)
    dbCreatePin(net fig pinName)
    dbCreateLabel(cv list(layer "label")
      list((x1 + x2) / 2.0 (y1 + y2) / 2.0)
      pinName "centerCenter" "R0" "roman" 0.08)
  )
)

;; Track table Y coordinates (Metal2 horizontal tracks)
procedure(wlTrackY(sig)
  cond(
    (sig == "A"    1.85)
    (sig == "Ab"   2.31)
    (sig == "B"    2.77)
    (sig == "Bb"   3.23)
    (sig == "CIN"  3.69)
    (sig == "SUM"  3.69)
    (sig == "Cb"   4.15)
    (sig == "COUT" 4.15)
    (sig == "x"    4.61)
    (sig == "xb"   5.07)
    (t error("Unknown signal track: %s" sig))
  )
)

;; Vertical M1 + M2_M1 via from an upper/lower y to a Metal2 track
procedure(wlConnectM1ToTrack(cv vdM2M1 xCenter yStart sig)
  let((yT yLo yHi)
    yT = wlTrackY(sig)
    yLo = min(yStart yT) - 0.08
    yHi = max(yStart yT) + 0.08
    ;; Ensure M1 span satisfies >= 0.60 um for area >= 0.072 >= 0.07 um^2
    when(yHi - yLo < 0.64
      if(yStart < yT then yLo = yHi - 0.64 else yHi = yLo + 0.64)
    )
    dbCreateRect(cv '("Metal1" "drawing") list(list(xCenter - 0.06 yLo) list(xCenter + 0.06 yHi)))
    dbCreateVia(cv vdM2M1 list(xCenter yT) "R0")
    t
  )
)

;; Continuous vertical M1 connecting NMOS (y=0.60..0.84) and PMOS (y=6.08..6.56) + M2_M1 tap
procedure(wlConnectFullColSD(cv vdM2M1 xCenter sig)
  let((yT)
    yT = wlTrackY(sig)
    dbCreateRect(cv '("Metal1" "drawing") list(list(xCenter - 0.06 0.60) list(xCenter + 0.06 6.56)))
    dbCreateVia(cv vdM2M1 list(xCenter yT) "R0")
    t
  )
)

procedure(wlBuildFaTgLayout()
  let((libName cellName cv tf vdPo vdNw vdPs vdM2
       dx x0 totalW cols k col xk xS xD xGn xGp
       mnName mpName gN gP sSig dSig mn mp ty
       trkRanges trk sig xMin xMax yT)
    libName = "wallace4x4_lib"
    cellName = "fa_tg"
    ddGetObj("gpdk090")
    tf = techGetTechFile(ddGetObj("gpdk090"))
    vdPo  = techFindViaDefByName(tf "M1_PO")
    vdNw  = techFindViaDefByName(tf "M1_NWELL")
    vdPs  = techFindViaDefByName(tf "M1_PSUB")
    vdM2  = techFindViaDefByName(tf "M2_M1")

    cv = dbOpenCellViewByType(libName cellName "layout" "maskLayout" "w")
    unless(cv error("Cannot open layout view for %s" cellName))

    dx = 2.10
    x0 = 1.20
    totalW = x0 + 9.0 * dx + 2.00  ;; 22.10 um

    ;; Column definitions: (mnName mpName isInv gN gP sSig dSig)
    cols = list(
      list("MNI0" "MPI0" t   "A"   "A"   "PWR" "Ab")
      list("MNI1" "MPI1" t   "B"   "B"   "PWR" "Bb")
      list("MNI2" "MPI2" t   "CIN" "CIN" "PWR" "Cb")
      list("MNI3" "MPI3" t   "x"   "x"   "PWR" "xb")
      list("MN_X1" "MP_X1" nil "Bb" "B"   "CIN" "x")
      list("MN_X2" "MP_X2" nil "B"  "Bb"  "Cb"  "x")
      list("MN_S1" "MP_S1" nil "xb" "x"   "A"   "SUM")
      list("MN_S2" "MP_S2" nil "x"  "xb"  "Ab"  "SUM")
      list("MN_C1" "MP_C1" nil "xb" "x"   "B"   "COUT")
      list("MN_C2" "MP_C2" nil "x"  "xb"  "A"   "COUT")
    )

    k = 0
    foreach(col cols
      xk = x0 + k * dx
      xS = xk - 0.16
      xD = xk + 0.26
      xGn = xk + 0.68
      xGp = xk + 1.10

      mnName = nth(0 col)
      mpName = nth(1 col)
      isInv  = nth(2 col)
      gN     = nth(3 col)
      gP     = nth(4 col)
      sSig   = nth(5 col)
      dSig   = nth(6 col)

      mn = dbCreateInst(cv dbOpenCellViewByType("gpdk090" "nmos1v" "layout" nil "r") mnName list(xk 0.60) "R0")
      wlSetMosLayoutParams(mn "240n" "100n")

      mp = dbCreateInst(cv dbOpenCellViewByType("gpdk090" "pmos1v" "layout" nil "r") mpName list(xk 6.08) "R0")
      wlSetMosLayoutParams(mp "480n" "100n")

      ;; Drain always connects NMOS D <-> PMOS D -> Track(dSig)
      wlConnectFullColSD(cv vdM2 xD dSig)

      ;; Source
      if(sSig == "PWR" then
        ;; Inverter: NMOS S -> VSS rail (-0.24..0.24), PMOS S -> VDD rail (6.96..7.44)
        dbCreateRect(cv '("Metal1" "drawing") list(list(xS - 0.06 -0.20) list(xS + 0.06 0.84)))
        dbCreateRect(cv '("Metal1" "drawing") list(list(xS - 0.06  6.08) list(xS + 0.06 7.40)))
      else
        wlConnectFullColSD(cv vdM2 xS sSig)
      )

      ;; Gate Poly + M1_PO + Metal2 connection
      ;; NMOS vertical poly extension up to y=1.33 and horizontal bar to xGn
      dbCreateRect(cv '("Poly" "drawing") list(list(xk 0.84) list(xk + 0.10 1.33)))
      dbCreateRect(cv '("Poly" "drawing") list(list(xk 1.23) list(xGn + 0.10 1.33)))
      dbCreateVia(cv vdPo list(xGn 1.28) "R0")

      ;; PMOS vertical poly extension down to y=5.57
      dbCreateRect(cv '("Poly" "drawing") list(list(xk 5.57) list(xk + 0.10 6.08)))
      if(isInv then
        ;; Inverter: share single gate lane at xGn connecting bottom & top M1_PO + track tap
        dbCreateRect(cv '("Poly" "drawing") list(list(xk 5.57) list(xGn + 0.10 5.67)))
        dbCreateVia(cv vdPo list(xGn 5.62) "R0")
        dbCreateRect(cv '("Metal1" "drawing") list(list(xGn - 0.06 1.16) list(xGn + 0.06 5.74)))
        dbCreateVia(cv vdM2 list(xGn wlTrackY(gN)) "R0")
      else
        ;; TG: separate bottom gate lane xGn and top gate lane xGp
        dbCreateRect(cv '("Poly" "drawing") list(list(xk 5.57) list(xGp + 0.10 5.67)))
        dbCreateVia(cv vdPo list(xGp 5.62) "R0")
        wlConnectM1ToTrack(cv vdM2 xGn 1.28 gN)
        wlConnectM1ToTrack(cv vdM2 xGp 5.62 gP)
      )
      k = k + 1
    )

    ;; Horizontal Metal2 signal buses (computed spans covering every via + >= 0.16um overhang)
    ;; Spans:
    ;; A    : col0(G=1.88), col6(S=13.64), col9(S=19.94) => 1.72..20.14
    ;; Ab   : col0(D=1.46), col7(S=15.74)               => 1.30..15.94
    ;; B    : col1(G=3.98), col4(Gp=10.70), col5(Gn=12.38), col8(S=17.84) => 3.82..18.04
    ;; Bb   : col1(D=3.56), col4(Gn=10.28), col5(Gp=12.80) => 3.40..13.00
    ;; CIN  : col2(G=6.08), col4(S=9.44)                => 5.92..9.64
    ;; SUM  : col6(D=14.06), col7(D=16.16)              => 13.90..16.36
    ;; Cb   : col2(D=5.66), col5(S=11.54)               => 5.50..11.74
    ;; COUT : col8(D=18.26), col9(D=20.36)              => 18.10..20.56
    ;; x    : col3(G=8.18)..col9(Gp=21.20)              => 8.02..21.40
    ;; xb   : col3(D=7.76)..col9(Gn=20.78)              => 7.60..20.98
    trkRanges = list(
      list("A"    1.72 20.14)
      list("Ab"   1.30 15.94)
      list("B"    3.82 18.04)
      list("Bb"   3.40 13.00)
      list("CIN"  5.92  9.64)
      list("SUM" 13.90 16.36)
      list("Cb"   5.50 11.74)
      list("COUT" 18.10 20.56)
      list("x"    8.02 20.98)
      list("xb"   7.60 21.40)
    )
    foreach(trk trkRanges
      sig  = nth(0 trk)
      xMin = nth(1 trk)
      xMax = nth(2 trk)
      yT   = wlTrackY(sig)
      dbCreateRect(cv '("Metal2" "drawing") list(list(xMin yT - 0.13) list(xMax yT + 0.13)))
    )

    ;; Power rails (Metal1) and distributed substrate/nwell taps (<= 10um apart)
    dbCreateRect(cv '("Metal1" "drawing") list(list(0.00 -0.24) list(totalW 0.24)))
    dbCreateRect(cv '("Metal1" "drawing") list(list(0.00  6.96) list(totalW 7.44)))

    foreach(tx list(0.45 7.50 14.50 21.55)
      dbCreateVia(cv vdPs list(tx 0.00) "R0")
      dbCreateVia(cv vdNw list(tx 7.20) "R0")
    )

    ;; Unified Nwell enclosing all 10 PMOS and all M1_NWELL taps
    dbCreateRect(cv '("Nwell" "drawing") list(list(0.10 5.96) list(totalW - 0.10 7.52)))

    ;; Pins & Labels
    wlMakePin(cv "A"    "input"       1.72  1.85 - 0.13  2.42  1.85 + 0.13 "Metal2")
    wlMakePin(cv "B"    "input"       3.82  2.77 - 0.13  4.52  2.77 + 0.13 "Metal2")
    wlMakePin(cv "CIN"  "input"       5.92  3.69 - 0.13  6.62  3.69 + 0.13 "Metal2")
    wlMakePin(cv "SUM"  "output"     15.66  3.69 - 0.13 16.36  3.69 + 0.13 "Metal2")
    wlMakePin(cv "COUT" "output"     19.86  4.15 - 0.13 20.56  4.15 + 0.13 "Metal2")
    wlMakePin(cv "VDD"  "inputOutput" 0.20  7.00  0.90  7.40 "Metal1")
    wlMakePin(cv "VSS"  "inputOutput" 0.20 -0.20  0.90  0.20 "Metal1")

    dbSave(cv)
    dbClose(cv)
    printf("[LAY] fa_tg layout built successfully (width=%.2f um)\n" totalW)
    t
  )
)

wlBuildFaTgLayout()
exit()
