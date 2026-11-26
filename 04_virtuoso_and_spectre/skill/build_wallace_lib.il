;;; ============================================================================
;;; SKILL Script : build_wallace_lib.il
;;; Project      : wallace4x4_mux (GPDK090)
;;; Description  : Automatically creates/updates library "wallace4x4_lib"
;;;                attached to gpdk090, builds all 18 schematics + 16 symbols
;;;                with full point-to-point Manhattan wire routing (no floating
;;;                label stubs), applies gpdk090 CDF callbacks, and runs
;;;                schCheck + dbSave.
;;; Usage        :
;;;   GUI   : load("/home/vlsi20/wallace4x4_project/scripts/build_wallace_lib.il")
;;;   Batch : virtuoso -nograph -restore scripts/run_build_batch.il
;;; ============================================================================

procedure(wbEnsureLib(libName techLib)
  let((libObj libPath)
    libObj = ddGetObj(libName)
    unless(libObj
      libPath = strcat(getWorkingDir() "/" libName)
      libObj = ddCreateLib(libName libPath)
      printf("[INFO] Created library %s at %s\n" libName libPath)
    )
    unless(ddGetObj(techLib)
      error("Technology library %s not found in cds.lib!" techLib)
    )
    techBindTechFile(libObj techLib)
    printf("[INFO] Attached %s to techfile %s\n" libName techLib)
    libObj
  )
)

procedure(wbOpenSch(libName cellName)
  let((cv)
    cv = dbOpenCellViewByType(libName cellName "schematic" "schematic" "w")
    unless(cv error("Cannot open schematic %s/%s" libName cellName))
    cv
  )
)

procedure(wbCreatePin(cv pinName dir x y @optional (orient "R0"))
  let((masterCell pinMaster)
    masterCell = cond(
      (dir == "input"  "ipin")
      (dir == "output" "opin")
      (t               "iopin")
    )
    pinMaster = dbOpenCellViewByType("basic" masterCell "symbol" nil "r")
    schCreatePin(cv pinMaster pinName dir nil list(x y) orient)
  )
)

procedure(wbSetMosParams(inst lVal wVal)
  let((iCDF pL pW)
    iCDF = cdfGetInstCDF(inst)
    cdfgData = iCDF
    when(fboundp('PasCdfFormInit)
      PasCdfFormInit(iCDF)
    )
    pL = cdfFindParamByName(iCDF "l")
    when(pL
      pL~>value = lVal
      gpdk090_mosCB('l)
    )
    pW = cdfFindParamByName(iCDF "w")
    when(pW
      pW~>value = wVal
      gpdk090_mosCB('w)
    )
    t
  )
)

procedure(wbPlaceMos(cv masterName instName x y wStr lStr @optional (orient "R0"))
  let((mCv inst)
    mCv = dbOpenCellViewByType("gpdk090" masterName "symbol" nil "r")
    unless(mCv error("Cannot open gpdk090/%s" masterName))
    inst = dbCreateInst(cv mCv instName list(x y) orient)
    wbSetMosParams(inst lStr wStr)
    inst
  )
)

procedure(wbPlaceCell(cv libName cellName instName x y @optional (orient "R0"))
  let((mCv)
    mCv = dbOpenCellViewByType(libName cellName "symbol" nil "r")
    unless(mCv error("Cannot open %s/%s/symbol" libName cellName))
    dbCreateInst(cv mCv instName list(x y) orient)
  )
)

procedure(wbTermCenter(inst termName)
  let((term pin fig bBox)
    term = car(setof(tObj inst~>master~>terminals tObj~>name == termName))
    unless(term error("Terminal %s not found on %s" termName inst~>name))
    pin = car(term~>pins)
    fig = car(pin~>figs)
    bBox = fig~>bBox
    dbTransformPoint(
      list((xCoord(car(bBox)) + xCoord(cadr(bBox))) / 2.0
           (yCoord(car(bBox)) + yCoord(cadr(bBox))) / 2.0)
      inst~>transform
    )
  )
)

procedure(wbPinPos(cv pinName)
  let((tm p fig)
    tm = car(setof(tObj cv~>terminals tObj~>name == pinName))
    unless(tm error("Pin %s not found in %s" pinName cv~>cellName))
    p = car(tm~>pins)
    fig = p~>fig
    fig~>xy
  )
)

;;; Draw wire segments; return first wire object
procedure(wbWire(cv pts)
  let((w)
    w = schCreateWire(cv "route" "full" pts 0.0625 0.0625 0.0)
    if(listp(w) car(w) w)
  )
)

;;; Draw polyline segment-by-segment as 2-point wires so every corner/junction is exact
procedure(wbPoly(cv pts)
  let((firstW p0 p1 w i n)
    firstW = nil
    n = length(pts)
    for(i 0 n - 2
      p0 = nth(i pts)
      p1 = nth(i + 1 pts)
      when(abs(xCoord(p0) - xCoord(p1)) > 1e-4 || abs(yCoord(p0) - yCoord(p1)) > 1e-4
        w = wbWire(cv list(p0 p1))
        unless(firstW firstW = w)
      )
    )
    firstW
  )
)

;;; Draw wire and attach label at midpoint of first segment
procedure(wbWireLabel(cv pts netName @optional (orient "R0") (h 0.05))
  let((w p0 p1 mid)
    w = wbPoly(cv pts)
    when(w && netName
      p0 = car(pts)
      p1 = cadr(pts)
      mid = list((xCoord(p0) + xCoord(p1)) / 2.0 (yCoord(p0) + yCoord(p1)) / 2.0)
      schCreateWireLabel(cv w mid netName "lowerCenter" orient "stick" h nil)
    )
    w
  )
)

;;; Connect two points with clean Manhattan wire (optional viaX vertical column)
procedure(wbRoutePts(cv p1 p2 @optional (viaX nil) (netName nil))
  let((x1 y1 x2 y2 pts)
    x1 = xCoord(p1)  y1 = yCoord(p1)
    x2 = xCoord(p2)  y2 = yCoord(p2)
    cond(
      (abs(x1 - x2) < 1e-4 && abs(y1 - y2) < 1e-4
        pts = nil
      )
      (abs(x1 - x2) < 1e-4 || abs(y1 - y2) < 1e-4
        pts = list(p1 p2)
      )
      (viaX
        pts = list(p1 list(viaX y1) list(viaX y2) p2)
      )
      (t
        pts = list(p1 list((x1 + x2) / 2.0 y1) list((x1 + x2) / 2.0 y2) p2)
      )
    )
    when(pts
      if(netName then
        wbWireLabel(cv pts netName)
      else
        wbPoly(cv pts)
      )
    )
  )
)

procedure(wbSortUniqueNums(nums)
  let((sorted uniq prev)
    sorted = sort(copy(nums) 'lessp)
    uniq = nil
    prev = nil
    foreach(v sorted
      when(null(prev) || abs(v - prev) > 1e-4
        uniq = cons(v uniq)
        prev = v
      )
    )
    reverse(uniq)
  )
)

;;; Connect list of (x y) points to a single vertical trunk at trunkX
procedure(wbRouteVTrunk(cv trunkX ptsList @optional (netName nil))
  let((ys y0 y1 i w tapW labeled)
    when(ptsList
      ys = wbSortUniqueNums(mapcar('yCoord ptsList))
      when(length(ys) >= 2
        for(i 0 length(ys) - 2
          y0 = nth(i ys)
          y1 = nth(i + 1 ys)
          wbWire(cv list(list(trunkX y0) list(trunkX y1)))
        )
      )
      labeled = nil
      foreach(pt ptsList
        when(abs(xCoord(pt) - trunkX) > 1e-4
          tapW = wbWire(cv list(pt list(trunkX yCoord(pt))))
          when(netName && !labeled && tapW
            schCreateWireLabel(cv tapW list((xCoord(pt) + trunkX) / 2.0 yCoord(pt)) netName "lowerCenter" "R0" "stick" 0.05 nil)
            labeled = t
          )
        )
      )
      when(length(ys) == 1 && netName && !labeled && length(ptsList) >= 2
        let((xs xMin xMax hw)
          xs = mapcar('xCoord ptsList)
          xMin = apply('min xs)
          xMax = apply('max xs)
          when(xMax - xMin > 1e-4
            hw = wbWire(cv list(list(xMin car(ys)) list(xMax car(ys))))
            when(hw
              schCreateWireLabel(cv hw list((xMin + xMax) / 2.0 car(ys)) netName "lowerCenter" "R0" "stick" 0.05 nil)
            )
          )
        )
      )
    )
  )
)

;;; Connect list of (x y) points to a single horizontal trunk at trunkY
procedure(wbRouteHTrunk(cv trunkY ptsList @optional (netName nil))
  let((xs x0 x1 i w tapW labeled)
    when(ptsList
      xs = wbSortUniqueNums(mapcar('xCoord ptsList))
      when(length(xs) >= 2
        for(i 0 length(xs) - 2
          x0 = nth(i xs)
          x1 = nth(i + 1 xs)
          wbWire(cv list(list(x0 trunkY) list(x1 trunkY)))
        )
      )
      labeled = nil
      foreach(pt ptsList
        when(abs(yCoord(pt) - trunkY) > 1e-4
          tapW = wbWire(cv list(pt list(xCoord(pt) trunkY)))
          when(netName && !labeled && tapW
            schCreateWireLabel(cv tapW list(xCoord(pt) (yCoord(pt) + trunkY) / 2.0) netName "lowerCenter" "R90" "stick" 0.05 nil)
            labeled = t
          )
        )
      )
    )
  )
)

procedure(wbFinishAndGenSym(cv libName cellName @optional (genSym t))
  let((chk errs warns pinList)
    chk = schCheck(cv)
    errs = car(chk)
    warns = cadr(chk)
    dbSave(cv)
    dbClose(cv)
    printf("[SCH] %-20s -> errors=%d warnings=%d\n" cellName errs warns)
    when(errs > 0
      error("schCheck failed for %s/%s with %d errors" libName cellName errs)
    )
    when(genSym
      pinList = schSchemToPinList(libName cellName "schematic")
      unless(pinList error("schSchemToPinList failed for %s" cellName))
      schPinListToSymbol(libName cellName "symbol" pinList)
      printf("[SYM] %-20s -> symbol generated\n" cellName)
    )
    t
  )
)

;;; ----------------------------------------------------------------------------
;;; 1. Basic Static CMOS & Transmission-Gate Leaf Cells
;;; ----------------------------------------------------------------------------

procedure(wbBuildInv(libName)
  let((cv mp mn pG_p pG_n pS_p pD_p pB_p pD_n pS_n pB_n)
    cv = wbOpenSch(libName "inv")
    wbCreatePin(cv "A"   "input"       -1.0    0.0)
    wbCreatePin(cv "Y"   "output"       1.25   0.0)
    wbCreatePin(cv "VDD" "inputOutput"  0.25   1.375)
    wbCreatePin(cv "VSS" "inputOutput"  0.25  -1.375)

    mp = wbPlaceMos(cv "pmos1v" "MP0" 0.0  0.625 "480n" "100n")
    mn = wbPlaceMos(cv "nmos1v" "MN0" 0.0 -0.625 "240n" "100n")

    pG_p = wbTermCenter(mp "G")  pS_p = wbTermCenter(mp "S")
    pD_p = wbTermCenter(mp "D")  pB_p = wbTermCenter(mp "B")
    pG_n = wbTermCenter(mn "G")  pD_n = wbTermCenter(mn "D")
    pS_n = wbTermCenter(mn "S")  pB_n = wbTermCenter(mn "B")

    ;; Input A -> MP0/G, MN0/G
    wbRouteVTrunk(cv -0.375 list(wbPinPos(cv "A") pG_p pG_n))
    ;; Output Y -> MP0/D, MN0/D, Y pin
    wbRouteVTrunk(cv 0.25 list(pD_p pD_n wbPinPos(cv "Y")))
    ;; VDD -> MP0/S + MP0/B
    wbRouteVTrunk(cv 0.25 list(wbPinPos(cv "VDD") pS_p list(0.25 1.0625)))
    wbPoly(cv list(pB_p list(0.625 yCoord(pB_p)) list(0.625 1.0625) list(0.25 1.0625)))
    ;; VSS -> MN0/S + MN0/B
    wbRouteVTrunk(cv 0.25 list(wbPinPos(cv "VSS") pS_n list(0.25 -1.0625)))
    wbPoly(cv list(pB_n list(0.625 yCoord(pB_n)) list(0.625 -1.0625) list(0.25 -1.0625)))

    wbFinishAndGenSym(cv libName "inv")
  )
)

procedure(wbBuildNand2(libName)
  let((cv mp0 mp1 mn0 mn1)
    cv = wbOpenSch(libName "nand2")
    wbCreatePin(cv "A"   "input"       -1.875  0.875)
    wbCreatePin(cv "B"   "input"       -1.875 -1.125)
    wbCreatePin(cv "Y"   "output"       2.125  0.25)
    wbCreatePin(cv "VDD" "inputOutput"  0.375  1.875)
    wbCreatePin(cv "VSS" "inputOutput"  0.375 -2.0)

    mp0 = wbPlaceMos(cv "pmos1v" "MP0" -0.5    0.875 "480n" "100n")
    mp1 = wbPlaceMos(cv "pmos1v" "MP1"  0.75   0.875 "480n" "100n")
    mn0 = wbPlaceMos(cv "nmos1v" "MN0"  0.125 -0.375 "480n" "100n")
    mn1 = wbPlaceMos(cv "nmos1v" "MN1"  0.125 -1.125 "480n" "100n")

    ;; VDD rail at y = 1.5
    wbRouteHTrunk(cv 1.5 list(wbPinPos(cv "VDD") wbTermCenter(mp0 "S") wbTermCenter(mp1 "S") list(0.0625 1.5) list(1.375 1.5)))
    wbPoly(cv list(wbTermCenter(mp0 "B") list(0.0625 0.875) list(0.0625 1.5)))
    wbPoly(cv list(wbTermCenter(mp1 "B") list(1.375  0.875) list(1.375  1.5)))

    ;; Output Y rail at y = 0.25
    wbRouteHTrunk(cv 0.25 list(wbTermCenter(mp0 "D") wbTermCenter(mp1 "D") wbTermCenter(mn0 "D") wbPinPos(cv "Y")))

    ;; Series NMOS MN0/S -> MN1/D
    wbWire(cv list(wbTermCenter(mn0 "S") wbTermCenter(mn1 "D")))

    ;; VSS rail at y = -1.625
    wbRouteHTrunk(cv -1.625 list(wbPinPos(cv "VSS") wbTermCenter(mn1 "S") list(0.75 -1.625)))
    wbRouteVTrunk(cv 0.75 list(wbTermCenter(mn0 "B") wbTermCenter(mn1 "B") list(0.75 -1.625)))

    ;; Input A -> MP0/G and MN0/G
    wbRouteVTrunk(cv -0.875 list(wbPinPos(cv "A") wbTermCenter(mp0 "G") wbTermCenter(mn0 "G")))

    ;; Input B -> MN1/G and MP1/G (routed cleanly at y = 0.0 and x = 0.5625)
    wbRouteVTrunk(cv -1.125 list(wbPinPos(cv "B") wbTermCenter(mn1 "G") list(-1.125 0.0)))
    wbPoly(cv list(list(-1.125 0.0) list(0.5625 0.0) list(0.5625 0.875) wbTermCenter(mp1 "G")))

    wbFinishAndGenSym(cv libName "nand2")
  )
)

procedure(wbBuildNor2(libName)
  let((cv mp0 mp1 mn0 mn1)
    cv = wbOpenSch(libName "nor2")
    wbCreatePin(cv "A"   "input"       -1.875  1.125)
    wbCreatePin(cv "B"   "input"       -1.875 -0.875)
    wbCreatePin(cv "Y"   "output"       2.125 -0.25)
    wbCreatePin(cv "VDD" "inputOutput"  0.375  2.0)
    wbCreatePin(cv "VSS" "inputOutput"  0.375 -1.875)

    mp0 = wbPlaceMos(cv "pmos1v" "MP0"  0.125  1.125 "960n" "100n")
    mp1 = wbPlaceMos(cv "pmos1v" "MP1"  0.125  0.375 "960n" "100n")
    mn0 = wbPlaceMos(cv "nmos1v" "MN0" -0.5   -0.875 "240n" "100n")
    mn1 = wbPlaceMos(cv "nmos1v" "MN1"  0.75  -0.875 "240n" "100n")

    ;; VDD rail at y = 1.625
    wbRouteHTrunk(cv 1.625 list(wbPinPos(cv "VDD") wbTermCenter(mp0 "S") list(0.75 1.625)))
    wbRouteVTrunk(cv 0.75 list(wbTermCenter(mp0 "B") wbTermCenter(mp1 "B") list(0.75 1.625)))

    ;; Series PMOS MP0/D -> MP1/S
    wbWire(cv list(wbTermCenter(mp0 "D") wbTermCenter(mp1 "S")))

    ;; Output Y rail at y = -0.25
    wbRouteHTrunk(cv -0.25 list(wbTermCenter(mp1 "D") wbTermCenter(mn0 "D") wbTermCenter(mn1 "D") wbPinPos(cv "Y")))

    ;; VSS rail at y = -1.5
    wbRouteHTrunk(cv -1.5 list(wbPinPos(cv "VSS") wbTermCenter(mn0 "S") wbTermCenter(mn1 "S") list(0.0625 -1.5) list(1.375 -1.5)))
    wbPoly(cv list(wbTermCenter(mn0 "B") list(0.0625 -0.875) list(0.0625 -1.5)))
    wbPoly(cv list(wbTermCenter(mn1 "B") list(1.375  -0.875) list(1.375  -1.5)))

    ;; Input A -> MP0/G and MN0/G
    wbRouteVTrunk(cv -0.875 list(wbPinPos(cv "A") wbTermCenter(mp0 "G") wbTermCenter(mn0 "G")))

    ;; Input B -> MN1/G and MP1/G (routed cleanly at y = 0.0)
    wbRouteVTrunk(cv -1.125 list(wbPinPos(cv "B") wbTermCenter(mn1 "G") list(-1.125 0.0)))
    wbPoly(cv list(list(-1.125 0.0) list(-0.125 0.0) list(-0.125 0.375) wbTermCenter(mp1 "G")))

    wbFinishAndGenSym(cv libName "nor2")
  )
)

procedure(wbBuildAnd2(libName)
  let((cv u0 u1)
    cv = wbOpenSch(libName "and2")
    wbCreatePin(cv "A"   "input"       -2.25  0.0)
    wbCreatePin(cv "B"   "input"       -2.25 -0.125)
    wbCreatePin(cv "Y"   "output"       3.375  0.0)
    wbCreatePin(cv "VDD" "inputOutput"  0.25   1.375)
    wbCreatePin(cv "VSS" "inputOutput"  0.25  -1.0)

    u0 = wbPlaceCell(cv libName "nand2" "I_NAND" -1.25 0.0)
    u1 = wbPlaceCell(cv libName "inv"   "I_INV"   1.125 0.0)

    wbWire(cv list(wbPinPos(cv "A") wbTermCenter(u0 "A")))
    wbWire(cv list(wbPinPos(cv "B") wbTermCenter(u0 "B")))
    wbWire(cv list(wbTermCenter(u0 "Y") wbTermCenter(u1 "A")))
    wbWire(cv list(wbTermCenter(u1 "Y") wbPinPos(cv "Y")))

    ;; VDD rail at y = 0.875, VSS rail at y = 0.6875 (routed around left x = -1.625 for bottom VSS pin)
    wbRouteHTrunk(cv 0.875 list(wbPinPos(cv "VDD") wbTermCenter(u0 "VDD") wbTermCenter(u1 "VDD")))
    wbRouteHTrunk(cv 0.6875 list(list(-1.625 0.6875) wbTermCenter(u0 "VSS") wbTermCenter(u1 "VSS")))
    wbPoly(cv list(wbPinPos(cv "VSS") list(-1.625 -1.0) list(-1.625 0.6875)))

    wbFinishAndGenSym(cv libName "and2")
  )
)

procedure(wbBuildOr2(libName)
  let((cv u0 u1)
    cv = wbOpenSch(libName "or2")
    wbCreatePin(cv "A"   "input"       -2.25  0.0)
    wbCreatePin(cv "B"   "input"       -2.25 -0.125)
    wbCreatePin(cv "Y"   "output"       3.375  0.0)
    wbCreatePin(cv "VDD" "inputOutput"  0.25   1.375)
    wbCreatePin(cv "VSS" "inputOutput"  0.25  -1.0)

    u0 = wbPlaceCell(cv libName "nor2" "I_NOR" -1.25 0.0)
    u1 = wbPlaceCell(cv libName "inv"  "I_INV"  1.125 0.0)

    wbWire(cv list(wbPinPos(cv "A") wbTermCenter(u0 "A")))
    wbWire(cv list(wbPinPos(cv "B") wbTermCenter(u0 "B")))
    wbWire(cv list(wbTermCenter(u0 "Y") wbTermCenter(u1 "A")))
    wbWire(cv list(wbTermCenter(u1 "Y") wbPinPos(cv "Y")))

    wbRouteHTrunk(cv 0.875 list(wbPinPos(cv "VDD") wbTermCenter(u0 "VDD") wbTermCenter(u1 "VDD")))
    wbRouteHTrunk(cv 0.6875 list(list(-1.625 0.6875) wbTermCenter(u0 "VSS") wbTermCenter(u1 "VSS")))
    wbPoly(cv list(wbPinPos(cv "VSS") list(-1.625 -1.0) list(-1.625 0.6875)))

    wbFinishAndGenSym(cv libName "or2")
  )
)

;;; Static CMOS 12T XOR2: Y = (A & ~B) | (~A & B)
procedure(wbBuildXor2(libName)
  let((cv ia ib mp0 mp1 mp2 mp3 mn0 mn1 mn2 mn3)
    cv = wbOpenSch(libName "xor2")
    wbCreatePin(cv "A"   "input"       -6.5  1.5)
    wbCreatePin(cv "B"   "input"       -6.5 -1.5)
    wbCreatePin(cv "Y"   "output"       4.5  0.0)
    wbCreatePin(cv "VDD" "inputOutput"  0.0  4.25)
    wbCreatePin(cv "VSS" "inputOutput"  0.0 -4.25)

    ia = wbPlaceCell(cv libName "inv" "I_INVA" -5.0  1.5)
    ib = wbPlaceCell(cv libName "inv" "I_INVB" -5.0 -1.5)

    mp0 = wbPlaceMos(cv "pmos1v" "MP0" 0.0 2.5  "960n" "100n")
    mp1 = wbPlaceMos(cv "pmos1v" "MP1" 0.0 1.25 "960n" "100n")
    mp2 = wbPlaceMos(cv "pmos1v" "MP2" 2.5 2.5  "960n" "100n")
    mp3 = wbPlaceMos(cv "pmos1v" "MP3" 2.5 1.25 "960n" "100n")

    mn0 = wbPlaceMos(cv "nmos1v" "MN0" 0.0 -1.25 "480n" "100n")
    mn1 = wbPlaceMos(cv "nmos1v" "MN1" 0.0 -2.5  "480n" "100n")
    mn2 = wbPlaceMos(cv "nmos1v" "MN2" 2.5 -1.25 "480n" "100n")
    mn3 = wbPlaceMos(cv "nmos1v" "MN3" 2.5 -2.5  "480n" "100n")

    ;; Route A and B around I_INVA / I_INVB; step Col2 gates (x=2.5) via x=1.875 alleys to avoid Col1 gates (x=0.0)
    wbRouteVTrunk(cv -5.75 list(wbPinPos(cv "A") wbTermCenter(ia "A") list(-5.75 0.5)))
    wbPoly(cv list(list(-5.75 0.5) list(-2.5 0.5)))
    wbRouteVTrunk(cv -2.5  list(list(-2.5 0.5) wbTermCenter(mp0 "G") wbTermCenter(mn0 "G")))

    wbRouteVTrunk(cv -2.0  list(wbTermCenter(ia "Y") list(-2.0 3.0) list(-2.0 -0.75)) "Ab")
    wbPoly(cv list(list(-2.0  3.0)  list(1.875  3.0)  list(1.875  2.5)  wbTermCenter(mp2 "G")))
    wbPoly(cv list(list(-2.0 -0.75) list(1.875 -0.75) list(1.875 -1.25) wbTermCenter(mn2 "G")))

    wbRouteVTrunk(cv -5.75 list(wbPinPos(cv "B") wbTermCenter(ib "A") list(-5.75 -0.5)))
    wbPoly(cv list(list(-5.75 -0.5) list(-1.5 -0.5)))
    wbRouteVTrunk(cv -1.5  list(list(-1.5 -0.5) list(-1.5 0.75) wbTermCenter(mn1 "G")))
    wbPoly(cv list(list(-1.5 0.75) list(1.75 0.75) list(1.75 1.25) wbTermCenter(mp3 "G")))

    wbRouteVTrunk(cv -1.0  list(wbTermCenter(ib "Y") wbTermCenter(mp1 "G") list(-1.0 -3.0)) "Bb")
    wbPoly(cv list(list(-1.0 -3.0) list(1.875 -3.0) list(1.875 -2.5) wbTermCenter(mn3 "G")))

    ;; Series internal nodes
    wbWire(cv list(wbTermCenter(mp0 "D") wbTermCenter(mp1 "S")))
    wbWire(cv list(wbTermCenter(mp2 "D") wbTermCenter(mp3 "S")))
    wbWire(cv list(wbTermCenter(mn0 "S") wbTermCenter(mn1 "D")))
    wbWire(cv list(wbTermCenter(mn2 "S") wbTermCenter(mn3 "D")))

    ;; Output Y: PMOS drains on y=0.25, NMOS drains on y=-0.25, joined at x=3.25
    wbRouteHTrunk(cv  0.25 list(wbTermCenter(mp1 "D") wbTermCenter(mp3 "D") list(3.25  0.25)))
    wbRouteHTrunk(cv -0.25 list(wbTermCenter(mn0 "D") wbTermCenter(mn2 "D") list(3.25 -0.25)))
    wbRouteVTrunk(cv  3.25 list(list(3.25 0.25) list(3.25 -0.25) wbPinPos(cv "Y")))

    ;; VDD rail at y = 3.5 (with inv VDD taps and PMOS body ties)
    wbRouteHTrunk(cv 3.5 list(wbPinPos(cv "VDD") wbTermCenter(mp0 "S") wbTermCenter(mp2 "S") wbTermCenter(ia "VDD") wbTermCenter(ib "VDD") list(0.5 3.5) list(3.0 3.5)))
    wbRouteVTrunk(cv 0.5 list(wbTermCenter(mp0 "B") wbTermCenter(mp1 "B") list(0.5 3.5)))
    wbRouteVTrunk(cv 3.0 list(wbTermCenter(mp2 "B") wbTermCenter(mp3 "B") list(3.0 3.5)))

    ;; VSS rail at y = -3.5 (with inv VSS taps routed via x = -5.5 and NMOS body ties)
    wbRouteHTrunk(cv -3.5 list(list(-5.5 -3.5) wbPinPos(cv "VSS") wbTermCenter(mn1 "S") wbTermCenter(mn3 "S") list(0.5 -3.5) list(3.0 -3.5)))
    wbRouteVTrunk(cv 0.5 list(wbTermCenter(mn0 "B") wbTermCenter(mn1 "B") list(0.5 -3.5)))
    wbRouteVTrunk(cv 3.0 list(wbTermCenter(mn2 "B") wbTermCenter(mn3 "B") list(3.0 -3.5)))
    wbPoly(cv list(wbTermCenter(ia "VSS") list(xCoord(wbTermCenter(ia "VSS")) 2.125) list(-5.5 2.125)))
    wbPoly(cv list(wbTermCenter(ib "VSS") list(xCoord(wbTermCenter(ib "VSS")) -0.875) list(-5.5 -0.875)))
    wbRouteVTrunk(cv -5.5 list(list(-5.5 2.125) list(-5.5 -0.875) list(-5.5 -3.5)))

    wbFinishAndGenSym(cv libName "xor2")
  )
)

;;; Transmission-Gate 8T XOR2: Y = B ? ~A : A
procedure(wbBuildXor2Tg(libName)
  let((cv ia ib mn0 mp0 mn1 mp1)
    cv = wbOpenSch(libName "xor2_tg")
    wbCreatePin(cv "A"   "input"       -6.5  1.5)
    wbCreatePin(cv "B"   "input"       -6.5 -1.5)
    wbCreatePin(cv "Y"   "output"       3.5  0.0)
    wbCreatePin(cv "VDD" "inputOutput"  0.0  4.0)
    wbCreatePin(cv "VSS" "inputOutput"  0.0 -4.0)

    ia = wbPlaceCell(cv libName "inv" "I_INVA" -5.0  1.5)
    ib = wbPlaceCell(cv libName "inv" "I_INVB" -5.0 -1.5)

    mn0 = wbPlaceMos(cv "nmos1v" "MN0" 1.0  1.0  "240n" "100n")
    mp0 = wbPlaceMos(cv "pmos1v" "MP0" 1.0  2.25 "480n" "100n")
    mn1 = wbPlaceMos(cv "nmos1v" "MN1" 1.0 -1.0  "240n" "100n")
    mp1 = wbPlaceMos(cv "pmos1v" "MP1" 1.0 -2.25 "480n" "100n")

    ;; Vertical bus channel x = -2.75..-1.0 for A, Ab, B, Bb (routing A/B around I_INVA/I_INVB)
    wbRouteVTrunk(cv -5.75 list(wbPinPos(cv "A") wbTermCenter(ia "A") list(-5.75 0.5)))
    wbPoly(cv list(list(-5.75 0.5) list(-2.75 0.5)))
    wbRouteVTrunk(cv -2.75 list(list(-2.75 0.5) wbTermCenter(mn0 "S") wbTermCenter(mp0 "S")))

    wbRouteVTrunk(cv -2.25 list(wbTermCenter(ia "Y") wbTermCenter(mn1 "S") wbTermCenter(mp1 "S")) "Ab")

    wbRouteVTrunk(cv -5.75 list(wbPinPos(cv "B") wbTermCenter(ib "A") list(-5.75 -0.5)))
    wbPoly(cv list(list(-5.75 -0.5) list(-1.5 -0.5)))
    wbRouteVTrunk(cv -1.5  list(list(-1.5 -0.5) wbTermCenter(mp0 "G") wbTermCenter(mn1 "G")))

    wbRouteVTrunk(cv -1.0  list(wbTermCenter(ib "Y") wbTermCenter(mn0 "G") wbTermCenter(mp1 "G")) "Bb")

    ;; Output Y column at x = 2.0
    wbRouteVTrunk(cv 2.0 list(wbTermCenter(mp0 "D") wbTermCenter(mn0 "D") wbTermCenter(mn1 "D") wbTermCenter(mp1 "D") wbPinPos(cv "Y")))

    ;; VDD rail at y = 3.5 & body ties
    wbRouteHTrunk(cv 3.5 list(wbPinPos(cv "VDD") wbTermCenter(ia "VDD") wbTermCenter(ib "VDD") list(1.625 3.5)))
    wbRouteVTrunk(cv 1.625 list(wbTermCenter(mp0 "B") wbTermCenter(mp1 "B") list(1.625 3.5)))

    ;; VSS rail at y = -3.5 & body ties
    wbRouteHTrunk(cv -3.5 list(list(-5.5 -3.5) wbPinPos(cv "VSS") list(1.5 -3.5)))
    wbRouteVTrunk(cv 1.5 list(wbTermCenter(mn0 "B") wbTermCenter(mn1 "B") list(1.5 -3.5)))
    wbPoly(cv list(wbTermCenter(ia "VSS") list(xCoord(wbTermCenter(ia "VSS")) 2.125) list(-5.5 2.125)))
    wbPoly(cv list(wbTermCenter(ib "VSS") list(xCoord(wbTermCenter(ib "VSS")) -0.875) list(-5.5 -0.875)))
    wbRouteVTrunk(cv -5.5 list(list(-5.5 2.125) list(-5.5 -0.875) list(-5.5 -3.5)))

    wbFinishAndGenSym(cv libName "xor2_tg")
  )
)

;;; Static CMOS 12T 2:1 MUX: Y = SEL ? D1 : D0
procedure(wbBuildMux2Cmos(libName)
  let((cv isel iy mp0 mp1 mp2 mp3 mn0 mn1 mn2 mn3)
    cv = wbOpenSch(libName "mux2_cmos")
    wbCreatePin(cv "D0"  "input"       -6.5  2.5)
    wbCreatePin(cv "D1"  "input"       -6.5  1.25)
    wbCreatePin(cv "SEL" "input"       -6.5 -1.5)
    wbCreatePin(cv "Y"   "output"       7.5  0.0)
    wbCreatePin(cv "VDD" "inputOutput"  0.0  4.25)
    wbCreatePin(cv "VSS" "inputOutput"  0.0 -4.25)

    isel = wbPlaceCell(cv libName "inv" "I_INVSEL" -5.0 -1.5)

    mp0 = wbPlaceMos(cv "pmos1v" "MP0" 0.0 2.5  "960n" "100n")
    mp1 = wbPlaceMos(cv "pmos1v" "MP1" 2.5 2.5  "960n" "100n")
    mp2 = wbPlaceMos(cv "pmos1v" "MP2" 0.0 1.25 "960n" "100n")
    mp3 = wbPlaceMos(cv "pmos1v" "MP3" 2.5 1.25 "960n" "100n")

    mn0 = wbPlaceMos(cv "nmos1v" "MN0" 0.0 -1.25 "480n" "100n")
    mn1 = wbPlaceMos(cv "nmos1v" "MN1" 0.0 -2.5  "480n" "100n")
    mn2 = wbPlaceMos(cv "nmos1v" "MN2" 2.5 -1.25 "480n" "100n")
    mn3 = wbPlaceMos(cv "nmos1v" "MN3" 2.5 -2.5  "480n" "100n")

    iy = wbPlaceCell(cv libName "inv" "I_INVY" 4.75 0.0)

    ;; Vertical input bus channel x = -2.75..-1.25; step Col2 gates (x=2.5) via alleys to avoid Col1 gates (x=0.0)
    wbRouteVTrunk(cv -2.75 list(wbPinPos(cv "D0")  wbTermCenter(mp0 "G") wbTermCenter(mn0 "G")))

    wbRouteVTrunk(cv -2.25 list(wbPinPos(cv "D1")  wbTermCenter(mp2 "G") list(-2.25 -0.625)))
    wbPoly(cv list(list(-2.25 -0.625) list(1.875 -0.625) list(1.875 -1.25) wbTermCenter(mn2 "G")))

    wbRouteVTrunk(cv -5.75 list(wbPinPos(cv "SEL") wbTermCenter(isel "A") list(-5.75 -0.5)))
    wbPoly(cv list(list(-5.75 -0.5) list(-1.75 -0.5)))
    wbRouteVTrunk(cv -1.75 list(list(-1.75 -0.5) list(-1.75 0.75) list(-1.75 -3.0)))
    wbPoly(cv list(list(-1.75  0.75) list(1.875  0.75) list(1.875  1.25) wbTermCenter(mp3 "G")))
    wbPoly(cv list(list(-1.75 -3.0)  list(1.875 -3.0)  list(1.875 -2.5)  wbTermCenter(mn3 "G")))

    wbRouteVTrunk(cv -1.25 list(wbTermCenter(isel "Y") list(-1.25 3.0) wbTermCenter(mn1 "G")) "SELb")
    wbPoly(cv list(list(-1.25 3.0) list(1.875 3.0) list(1.875 2.5) wbTermCenter(mp1 "G")))

    ;; AOI22 internal series nodes
    wbRouteHTrunk(cv 1.875 list(wbTermCenter(mp0 "D") wbTermCenter(mp1 "D") wbTermCenter(mp2 "S") wbTermCenter(mp3 "S")) "p_mid")
    wbWire(cv list(wbTermCenter(mn0 "S") wbTermCenter(mn1 "D")))
    wbWire(cv list(wbTermCenter(mn2 "S") wbTermCenter(mn3 "D")))

    ;; Yb -> I_INVY/A (split PMOS drains at y=0.25 and NMOS drains at y=-0.25 to avoid 4-way crossover)
    wbRouteHTrunk(cv  0.25 list(wbTermCenter(mp2 "D") wbTermCenter(mp3 "D") list(3.5  0.25)) "Yb")
    wbRouteHTrunk(cv -0.25 list(wbTermCenter(mn0 "D") wbTermCenter(mn2 "D") list(3.5 -0.25)))
    wbRouteVTrunk(cv  3.5  list(list(3.5 0.25) list(3.5 -0.25) wbTermCenter(iy "A")))
    wbWire(cv list(wbTermCenter(iy "Y") wbPinPos(cv "Y")))

    ;; VDD rail at y = 3.5
    wbRouteHTrunk(cv 3.5 list(wbPinPos(cv "VDD") wbTermCenter(mp0 "S") wbTermCenter(mp1 "S") wbTermCenter(isel "VDD") wbTermCenter(iy "VDD") list(0.5 3.5) list(3.0 3.5)))
    wbRouteVTrunk(cv 0.5 list(wbTermCenter(mp0 "B") wbTermCenter(mp2 "B") list(0.5 3.5)))
    wbRouteVTrunk(cv 3.0 list(wbTermCenter(mp1 "B") wbTermCenter(mp3 "B") list(3.0 3.5)))

    ;; VSS rail at y = -3.5
    wbRouteHTrunk(cv -3.5 list(list(-5.5 -3.5) wbPinPos(cv "VSS") wbTermCenter(mn1 "S") wbTermCenter(mn3 "S") list(0.5 -3.5) list(3.0 -3.5) list(6.5 -3.5)))
    wbRouteVTrunk(cv 0.5 list(wbTermCenter(mn0 "B") wbTermCenter(mn1 "B") list(0.5 -3.5)))
    wbRouteVTrunk(cv 3.0 list(wbTermCenter(mn2 "B") wbTermCenter(mn3 "B") list(3.0 -3.5)))
    wbPoly(cv list(wbTermCenter(isel "VSS") list(xCoord(wbTermCenter(isel "VSS")) -0.875) list(-5.5 -0.875) list(-5.5 -3.5)))
    wbPoly(cv list(wbTermCenter(iy "VSS") list(xCoord(wbTermCenter(iy "VSS")) 0.625) list(6.5 0.625) list(6.5 -3.5)))

    wbFinishAndGenSym(cv libName "mux2_cmos")
  )
)

;;; Transmission-Gate 6T 2:1 MUX: Y = SEL ? D1 : D0
procedure(wbBuildMux2Tg(libName)
  let((cv isel mn0 mp0 mn1 mp1)
    cv = wbOpenSch(libName "mux2_tg")
    wbCreatePin(cv "D0"  "input"       -6.5  2.0)
    wbCreatePin(cv "D1"  "input"       -6.5 -0.5)
    wbCreatePin(cv "SEL" "input"       -6.5 -1.5)
    wbCreatePin(cv "Y"   "output"       3.5  0.0)
    wbCreatePin(cv "VDD" "inputOutput"  0.0  4.0)
    wbCreatePin(cv "VSS" "inputOutput"  0.0 -4.0)

    isel = wbPlaceCell(cv libName "inv" "I_INVSEL" -5.0 -1.5)

    mn0 = wbPlaceMos(cv "nmos1v" "MN0" 1.0  1.0  "240n" "100n")
    mp0 = wbPlaceMos(cv "pmos1v" "MP0" 1.0  2.25 "480n" "100n")
    mn1 = wbPlaceMos(cv "nmos1v" "MN1" 1.0 -1.0  "240n" "100n")
    mp1 = wbPlaceMos(cv "pmos1v" "MP1" 1.0 -2.25 "480n" "100n")

    wbRouteVTrunk(cv -2.75 list(wbPinPos(cv "D0")  wbTermCenter(mn0 "S") wbTermCenter(mp0 "S")))
    wbRouteVTrunk(cv -2.25 list(wbPinPos(cv "D1")  wbTermCenter(mn1 "S") wbTermCenter(mp1 "S")))

    wbRouteVTrunk(cv -5.75 list(wbPinPos(cv "SEL") wbTermCenter(isel "A") list(-5.75 -0.75)))
    wbPoly(cv list(list(-5.75 -0.75) list(-1.75 -0.75)))
    wbRouteVTrunk(cv -1.75 list(list(-1.75 -0.75) wbTermCenter(mp0 "G") wbTermCenter(mn1 "G")))

    wbRouteVTrunk(cv -1.25 list(wbTermCenter(isel "Y") wbTermCenter(mn0 "G") wbTermCenter(mp1 "G")) "SELb")

    wbRouteVTrunk(cv 2.0 list(wbTermCenter(mp0 "D") wbTermCenter(mn0 "D") wbTermCenter(mn1 "D") wbTermCenter(mp1 "D") wbPinPos(cv "Y")))

    ;; VDD & body ties
    wbRouteHTrunk(cv 3.5 list(wbPinPos(cv "VDD") wbTermCenter(isel "VDD") list(1.625 3.5)))
    wbRouteVTrunk(cv 1.625 list(wbTermCenter(mp0 "B") wbTermCenter(mp1 "B") list(1.625 3.5)))

    ;; VSS & body ties
    wbRouteHTrunk(cv -3.5 list(list(-5.5 -3.5) wbPinPos(cv "VSS") list(1.5 -3.5)))
    wbRouteVTrunk(cv 1.5 list(wbTermCenter(mn0 "B") wbTermCenter(mn1 "B") list(1.5 -3.5)))
    wbPoly(cv list(wbTermCenter(isel "VSS") list(xCoord(wbTermCenter(isel "VSS")) -0.875) list(-5.5 -0.875) list(-5.5 -3.5)))

    wbFinishAndGenSym(cv libName "mux2_tg")
  )
)

;;; ----------------------------------------------------------------------------
;;; 2. Half Adder and 3 Full Adder Variants
;;; ----------------------------------------------------------------------------

procedure(wbBuildHalfAdder(libName)
  let((cv u0 u1)
    cv = wbOpenSch(libName "half_adder")
    wbCreatePin(cv "A"    "input"       -2.25  0.75)
    wbCreatePin(cv "B"    "input"       -2.25 -0.875)
    wbCreatePin(cv "SUM"  "output"       2.75  0.75)
    wbCreatePin(cv "COUT" "output"       2.75 -0.75)
    wbCreatePin(cv "VDD"  "inputOutput"  0.25  2.0)
    wbCreatePin(cv "VSS"  "inputOutput"  0.25 -2.0)

    u0 = wbPlaceCell(cv libName "xor2" "I_XOR" 0.0  0.75)
    u1 = wbPlaceCell(cv libName "and2" "I_AND" 0.0 -0.75)

    wbRouteVTrunk(cv -1.25 list(wbPinPos(cv "A") wbTermCenter(u0 "A") wbTermCenter(u1 "A")))
    wbRouteVTrunk(cv -0.875 list(wbPinPos(cv "B") wbTermCenter(u0 "B") wbTermCenter(u1 "B")))

    wbWire(cv list(wbTermCenter(u0 "Y") wbPinPos(cv "SUM")))
    wbWire(cv list(wbTermCenter(u1 "Y") wbPinPos(cv "COUT")))

    ;; VDD & VSS vertical spines at x = -0.375 and x = -0.25
    wbRouteVTrunk(cv -0.375 list(wbPinPos(cv "VDD") list(-0.375 1.5) list(-0.375 0.0)))
    wbPoly(cv list(wbTermCenter(u0 "VDD") list(xCoord(wbTermCenter(u0 "VDD")) 1.5) list(-0.375 1.5)))
    wbPoly(cv list(wbTermCenter(u1 "VDD") list(xCoord(wbTermCenter(u1 "VDD")) 0.0) list(-0.375 0.0)))

    wbRouteVTrunk(cv -0.25 list(wbPinPos(cv "VSS") list(-0.25 1.375) list(-0.25 -0.125)))
    wbPoly(cv list(wbTermCenter(u0 "VSS") list(xCoord(wbTermCenter(u0 "VSS")) 1.375)  list(-0.25 1.375)))
    wbPoly(cv list(wbTermCenter(u1 "VSS") list(xCoord(wbTermCenter(u1 "VSS")) -0.125) list(-0.25 -0.125)))

    wbFinishAndGenSym(cv libName "half_adder")
  )
)

;;; Design 1: Conventional Full Adder (2 XOR2 + 2 AND2 + 1 OR2 = 42T)
procedure(wbBuildFaConv(libName)
  let((cv ux1 ux2 ua1 ua2 uo vdd1 vss1 vdd2 vss2)
    cv = wbOpenSch(libName "fa_conv")
    wbCreatePin(cv "A"    "input"       -4.5  1.5)
    wbCreatePin(cv "B"    "input"       -4.5  0.0)
    wbCreatePin(cv "CIN"  "input"       -4.5 -2.25)
    wbCreatePin(cv "SUM"  "output"       4.5  1.5)
    wbCreatePin(cv "COUT" "output"       4.5 -1.125)
    wbCreatePin(cv "VDD"  "inputOutput"  0.0  3.0)
    wbCreatePin(cv "VSS"  "inputOutput"  0.0 -3.25)

    ux1 = wbPlaceCell(cv libName "xor2" "I_XOR1" -2.0  1.5)
    ua1 = wbPlaceCell(cv libName "and2" "I_AND1" -2.0 -0.25)
    ua2 = wbPlaceCell(cv libName "and2" "I_AND2" -2.0 -2.125)
    ux2 = wbPlaceCell(cv libName "xor2" "I_XOR2"  1.5  1.5)
    uo  = wbPlaceCell(cv libName "or2"  "I_OR1"   1.5 -1.125)

    ;; Left inputs A, B, CIN
    wbRouteVTrunk(cv -3.25 list(wbPinPos(cv "A")   wbTermCenter(ux1 "A") wbTermCenter(ua1 "A")))
    wbRouteVTrunk(cv -2.875 list(wbPinPos(cv "B")  wbTermCenter(ux1 "B") wbTermCenter(ua1 "B")))
    wbRouteVTrunk(cv -3.625 list(wbPinPos(cv "CIN") wbTermCenter(ua2 "A") list(-3.625 0.75)))
    ;; CIN -> ux2/B routed cleanly above ua1 at y = 0.75
    wbPoly(cv list(list(-3.625 0.75) list(0.5 0.75) list(0.5 yCoord(wbTermCenter(ux2 "B"))) wbTermCenter(ux2 "B")))

    ;; Intermediate axb, ab, c_axb
    wbRouteVTrunk(cv 0.0 list(wbTermCenter(ux1 "Y") wbTermCenter(ux2 "A") wbTermCenter(ua2 "B")) "axb")
    wbRoutePts(cv wbTermCenter(ua1 "Y") wbTermCenter(uo "A") 0.5 "ab")
    wbRoutePts(cv wbTermCenter(ua2 "Y") wbTermCenter(uo "B") 0.75 "c_axb")

    ;; Outputs
    wbWire(cv list(wbTermCenter(ux2 "Y") wbPinPos(cv "SUM")))
    wbWire(cv list(wbTermCenter(uo "Y")  wbPinPos(cv "COUT")))

    ;; VDD & VSS power spines for Col1 (x=-2.375,-2.25) and Col2 (x=1.125,1.25)
    wbRouteHTrunk(cv 2.375 list(wbPinPos(cv "VDD") list(-2.375 2.375) list(1.125 2.375)))
    wbRouteHTrunk(cv -2.875 list(wbPinPos(cv "VSS") list(-2.25 -2.875) list(1.25 -2.875)))
    vdd1 = list(list(-2.375 2.375))  vss1 = list(list(-2.25 -2.875))
    foreach(inst list(ux1 ua1 ua2)
      let((pv ps yv ys)
        pv = wbTermCenter(inst "VDD") ps = wbTermCenter(inst "VSS")
        yv = yCoord(pv) + 0.25 ys = yCoord(ps) + 0.125
        wbPoly(cv list(pv list(xCoord(pv) yv) list(-2.375 yv)))
        wbPoly(cv list(ps list(xCoord(ps) ys) list(-2.25 ys)))
        vdd1 = cons(list(-2.375 yv) vdd1)
        vss1 = cons(list(-2.25 ys) vss1)
      )
    )
    wbRouteVTrunk(cv -2.375 vdd1)
    wbRouteVTrunk(cv -2.25  vss1)

    vdd2 = list(list(1.125 2.375))  vss2 = list(list(1.25 -2.875))
    foreach(inst list(ux2 uo)
      let((pv ps yv ys)
        pv = wbTermCenter(inst "VDD") ps = wbTermCenter(inst "VSS")
        yv = yCoord(pv) + 0.25 ys = yCoord(ps) + 0.125
        wbPoly(cv list(pv list(xCoord(pv) yv) list(1.125 yv)))
        wbPoly(cv list(ps list(xCoord(ps) ys) list(1.25 ys)))
        vdd2 = cons(list(1.125 yv) vdd2)
        vss2 = cons(list(1.25 ys) vss2)
      )
    )
    wbRouteVTrunk(cv 1.125 vdd2)
    wbRouteVTrunk(cv 1.25  vss2)

    wbFinishAndGenSym(cv libName "fa_conv")
  )
)

;;; Design 2: Static CMOS MUX-Based Full Adder (1 XOR2 + 1 INV + 2 MUX2_CMOS = 38T)
procedure(wbBuildFaMux(libName)
  let((cv ux ui um1 um2 vdd1 vss1 vdd2 vss2)
    cv = wbOpenSch(libName "fa_mux")
    wbCreatePin(cv "A"    "input"       -4.5  1.5)
    wbCreatePin(cv "B"    "input"       -4.5 -0.75)
    wbCreatePin(cv "CIN"  "input"       -4.5 -1.5)
    wbCreatePin(cv "SUM"  "output"       4.5  1.5)
    wbCreatePin(cv "COUT" "output"       4.5 -0.875)
    wbCreatePin(cv "VDD"  "inputOutput"  0.0  2.875)
    wbCreatePin(cv "VSS"  "inputOutput"  0.0 -2.625)

    ui  = wbPlaceCell(cv libName "inv"       "I_INV_A"   -2.0  1.5)
    ux  = wbPlaceCell(cv libName "xor2"      "I_XOR_BC"  -2.0 -0.875)
    um1 = wbPlaceCell(cv libName "mux2_cmos" "I_MUX_SUM"  1.5  1.5)
    um2 = wbPlaceCell(cv libName "mux2_cmos" "I_MUX_COUT" 1.5 -0.875)

    ;; Left inputs: A -> I_INV_A/A, um1/D0, um2/D1; B -> ux/A, um2/D0; CIN -> ux/B
    wbRouteHTrunk(cv 1.5 list(wbPinPos(cv "A") list(-3.0 1.5) wbTermCenter(ui "A")))
    wbPoly(cv list(list(-3.0 1.5) list(-3.0 0.5) list(0.5 0.5)))
    wbRouteVTrunk(cv 0.5 list(list(0.5 0.5) wbTermCenter(um1 "D0") wbTermCenter(um2 "D1")))

    wbRouteVTrunk(cv -3.375 list(wbPinPos(cv "B") wbTermCenter(ux "A") list(-3.375 -2.0)))
    wbPoly(cv list(list(-3.375 -2.0) list(0.75 -2.0) list(0.75 yCoord(wbTermCenter(um2 "D0"))) wbTermCenter(um2 "D0")))

    wbRoutePts(cv wbPinPos(cv "CIN") wbTermCenter(ux "B") -3.75)

    ;; Intermediate Ab and x
    wbRoutePts(cv wbTermCenter(ui "Y") wbTermCenter(um1 "D1") 0.0 "Ab")
    wbRouteVTrunk(cv 0.25 list(wbTermCenter(ux "Y") wbTermCenter(um1 "SEL") wbTermCenter(um2 "SEL")) "x")

    ;; Outputs
    wbWire(cv list(wbTermCenter(um1 "Y") wbPinPos(cv "SUM")))
    wbWire(cv list(wbTermCenter(um2 "Y") wbPinPos(cv "COUT")))

    ;; VDD & VSS power spines
    wbRouteHTrunk(cv 2.375 list(wbPinPos(cv "VDD") list(-2.375 2.375) list(1.125 2.375)))
    wbRouteHTrunk(cv -2.25 list(wbPinPos(cv "VSS") list(-2.25 -2.25) list(1.25 -2.25)))
    vdd1 = list(list(-2.375 2.375))  vss1 = list(list(-2.25 -2.25))
    foreach(inst list(ui ux)
      let((pv ps yv ys)
        pv = wbTermCenter(inst "VDD") ps = wbTermCenter(inst "VSS")
        yv = yCoord(pv) + 0.25 ys = yCoord(ps) + 0.125
        wbPoly(cv list(pv list(xCoord(pv) yv) list(-2.375 yv)))
        wbPoly(cv list(ps list(xCoord(ps) ys) list(-2.25 ys)))
        vdd1 = cons(list(-2.375 yv) vdd1)
        vss1 = cons(list(-2.25 ys) vss1)
      )
    )
    wbRouteVTrunk(cv -2.375 vdd1)
    wbRouteVTrunk(cv -2.25  vss1)

    vdd2 = list(list(1.125 2.375))  vss2 = list(list(1.25 -2.25))
    foreach(inst list(um1 um2)
      let((pv ps yv ys)
        pv = wbTermCenter(inst "VDD") ps = wbTermCenter(inst "VSS")
        yv = yCoord(pv) + 0.25 ys = yCoord(ps) + 0.125
        wbPoly(cv list(pv list(xCoord(pv) yv) list(1.125 yv)))
        wbPoly(cv list(ps list(xCoord(ps) ys) list(1.25 ys)))
        vdd2 = cons(list(1.125 yv) vdd2)
        vss2 = cons(list(1.25 ys) vss2)
      )
    )
    wbRouteVTrunk(cv 1.125 vdd2)
    wbRouteVTrunk(cv 1.25  vss2)

    wbFinishAndGenSym(cv libName "fa_mux")
  )
)

;;; Design 3 (Novelty): 20T Transmission-Gate MUX Full Adder
procedure(wbBuildFaTg(libName)
  let((cv ia ib ic ix m_x1n m_x1p m_x2n m_x2p m_s1n m_s1p m_s2n m_s2p m_c1n m_c1p m_c2n m_c2p vddL vssL)
    cv = wbOpenSch(libName "fa_tg")
    wbCreatePin(cv "A"    "input"       -8.0  2.5)
    wbCreatePin(cv "B"    "input"       -8.0  0.0)
    wbCreatePin(cv "CIN"  "input"       -8.0 -2.5)
    wbCreatePin(cv "SUM"  "output"       8.5  1.875)
    wbCreatePin(cv "COUT" "output"       8.5 -1.875)
    wbCreatePin(cv "VDD"  "inputOutput"  0.0  4.75)
    wbCreatePin(cv "VSS"  "inputOutput"  0.0 -4.75)

    ia = wbPlaceCell(cv libName "inv" "I_INVA" -6.25  2.5)
    ib = wbPlaceCell(cv libName "inv" "I_INVB" -6.25  0.0)
    ic = wbPlaceCell(cv libName "inv" "I_INVC" -6.25 -2.5)

    m_x1n = wbPlaceMos(cv "nmos1v" "MN_X1" -1.5  1.25 "240n" "100n")
    m_x1p = wbPlaceMos(cv "pmos1v" "MP_X1" -1.5  2.50 "480n" "100n")
    m_x2n = wbPlaceMos(cv "nmos1v" "MN_X2" -1.5 -1.25 "240n" "100n")
    m_x2p = wbPlaceMos(cv "pmos1v" "MP_X2" -1.5 -2.50 "480n" "100n")

    ix = wbPlaceCell(cv libName "inv" "I_INVX" 0.75 0.0)

    m_s1n = wbPlaceMos(cv "nmos1v" "MN_S1" 4.5  1.25 "240n" "100n")
    m_s1p = wbPlaceMos(cv "pmos1v" "MP_S1" 4.5  2.50 "480n" "100n")
    m_s2n = wbPlaceMos(cv "nmos1v" "MN_S2" 6.5  1.25 "240n" "100n")
    m_s2p = wbPlaceMos(cv "pmos1v" "MP_S2" 6.5  2.50 "480n" "100n")

    m_c1n = wbPlaceMos(cv "nmos1v" "MN_C1" 4.5 -1.25 "240n" "100n")
    m_c1p = wbPlaceMos(cv "pmos1v" "MP_C1" 4.5 -2.50 "480n" "100n")
    m_c2n = wbPlaceMos(cv "nmos1v" "MN_C2" 6.5 -1.25 "240n" "100n")
    m_c2p = wbPlaceMos(cv "pmos1v" "MP_C2" 6.5 -2.50 "480n" "100n")

    ;; Route A, B, CIN around I_INVA/B/C; carry A, Ab, B, x, xb in clean alleys so no transistor pins/bodies are crossed
    wbRouteVTrunk(cv -7.25 list(wbPinPos(cv "A") wbTermCenter(ia "A") list(-7.25 3.5)))
    wbPoly(cv list(list(-7.25 3.5) list(3.125 3.5)))
    wbRouteVTrunk(cv 3.125 list(list(3.125 3.5) wbTermCenter(m_s1n "S") wbTermCenter(m_s1p "S") list(3.125 -3.25)))
    wbPoly(cv list(list(3.125 -3.25) list(5.625 -3.25) list(5.625 -0.75) list(6.75 -0.75) wbTermCenter(m_c2n "S")))
    wbPoly(cv list(list(5.625 -3.25) list(6.75 -3.25) wbTermCenter(m_c2p "S")))

    wbRouteVTrunk(cv -3.875 list(wbTermCenter(ia "Y") list(-3.875 3.25)) "Ab")
    wbPoly(cv list(list(-3.875 3.25) list(5.875 3.25) list(6.75 3.25) wbTermCenter(m_s2p "S")))
    wbPoly(cv list(list(5.875 3.25) list(5.875 0.75) list(6.75 0.75) wbTermCenter(m_s2n "S")))

    wbRouteVTrunk(cv -7.0  list(wbPinPos(cv "B") wbTermCenter(ib "A") list(-7.0 -3.5)))
    wbPoly(cv list(list(-7.0 -3.5) list(3.375 -3.5)))
    wbRouteVTrunk(cv -2.0  list(list(-2.0 -3.5) wbTermCenter(m_x1p "G") wbTermCenter(m_x2n "G")))
    wbRouteVTrunk(cv 3.375 list(list(3.375 -3.5) wbTermCenter(m_c1n "S") wbTermCenter(m_c1p "S")))

    wbRouteVTrunk(cv -3.125 list(wbTermCenter(ib "Y") wbTermCenter(m_x1n "G") list(-3.125 -2.875)) "Bb")
    wbPoly(cv list(list(-3.125 -2.875) list(-1.75 -2.875) list(-1.75 -2.50) wbTermCenter(m_x2p "G")))

    wbRouteVTrunk(cv -7.5  list(wbPinPos(cv "CIN") wbTermCenter(ic "A") list(-7.5 -3.75)))
    wbPoly(cv list(list(-7.5 -3.75) list(-2.75 -3.75)))
    wbRouteVTrunk(cv -2.75 list(list(-2.75 -3.75) wbTermCenter(m_x1n "S") wbTermCenter(m_x1p "S")))
    wbRouteVTrunk(cv -2.375 list(wbTermCenter(ic "Y") wbTermCenter(m_x2n "S") wbTermCenter(m_x2p "S")) "Cb")

    ;; Node x from XOR TGs -> I_INVX/A, and routed via y=-0.625 / y=0.625 alleys to S1/C1 (x=3.625) & S2/C2 (x=6.0)
    wbRouteVTrunk(cv 0.125 list(wbTermCenter(m_x1n "D") wbTermCenter(m_x1p "D") wbTermCenter(m_x2n "D") wbTermCenter(m_x2p "D") wbTermCenter(ix "A") list(0.125 -0.625)) "x")
    wbPoly(cv list(list(0.125 -0.625) list(3.625 -0.625)))
    wbRouteVTrunk(cv 3.625 list(list(3.625 -0.625) wbTermCenter(m_s1p "G") wbTermCenter(m_c1p "G") list(3.625 0.625)))
    wbPoly(cv list(list(3.625 0.625) list(6.0 0.625)))
    wbRouteVTrunk(cv 6.0   list(list(6.0 0.625) wbTermCenter(m_s2n "G") wbTermCenter(m_c2n "G")))

    wbRouteVTrunk(cv 3.875 list(wbTermCenter(ix "Y") wbTermCenter(m_s1n "G") wbTermCenter(m_c1n "G") list(3.875 -0.375)) "xb")
    wbPoly(cv list(list(3.875 -0.375) list(6.25 -0.375)))
    wbRouteVTrunk(cv 6.25  list(list(6.25 -0.375) wbTermCenter(m_s2p "G") wbTermCenter(m_c2p "G")))

    ;; Outputs SUM & COUT (offset PMOS drain x by +0.125 to avoid 4-way crossovers)
    wbPoly(cv list(wbTermCenter(m_s1p "D") list(4.875 yCoord(wbTermCenter(m_s1p "D"))) list(4.875 1.875)))
    wbPoly(cv list(wbTermCenter(m_s2p "D") list(6.875 yCoord(wbTermCenter(m_s2p "D"))) list(6.875 1.875)))
    wbRouteHTrunk(cv 1.875 list(wbTermCenter(m_s1n "D") list(4.875 1.875) wbTermCenter(m_s2n "D") list(6.875 1.875) wbPinPos(cv "SUM")))

    wbPoly(cv list(wbTermCenter(m_c1p "D") list(4.875 yCoord(wbTermCenter(m_c1p "D"))) list(4.875 -1.875)))
    wbPoly(cv list(wbTermCenter(m_c2p "D") list(6.875 yCoord(wbTermCenter(m_c2p "D"))) list(6.875 -1.875)))
    wbRouteHTrunk(cv -1.875 list(wbTermCenter(m_c1n "D") list(4.875 -1.875) wbTermCenter(m_c2n "D") list(6.875 -1.875) wbPinPos(cv "COUT")))

    ;; VDD rail at y = 4.0 & PMOS body ties
    wbRouteHTrunk(cv 4.0 list(wbPinPos(cv "VDD") list(-6.625 4.0) list(-0.75 4.0) list(0.375 4.0) list(5.125 4.0) list(7.125 4.0)))
    vddL = list(list(-6.625 4.0))
    foreach(inst list(ia ib ic)
      let((pv yv) pv = wbTermCenter(inst "VDD") yv = yCoord(pv) + 0.25 wbPoly(cv list(pv list(xCoord(pv) yv) list(-6.625 yv))) vddL = cons(list(-6.625 yv) vddL))
    )
    wbRouteVTrunk(cv -6.625 vddL)
    wbPoly(cv list(wbTermCenter(ix "VDD") list(xCoord(wbTermCenter(ix "VDD")) 0.75) list(0.375 0.75) list(0.375 4.0)))
    wbRouteVTrunk(cv -0.75 list(wbTermCenter(m_x1p "B") wbTermCenter(m_x2p "B") list(-0.75 4.0)))
    wbRouteVTrunk(cv  5.125 list(wbTermCenter(m_s1p "B") wbTermCenter(m_c1p "B") list(5.125 4.0)))
    wbRouteVTrunk(cv  7.125 list(wbTermCenter(m_s2p "B") wbTermCenter(m_c2p "B") list(7.125 4.0)))

    ;; VSS rail at y = -4.0 & NMOS body ties
    wbRouteHTrunk(cv -4.0 list(wbPinPos(cv "VSS") list(-6.5 -4.0) list(-0.625 -4.0) list(0.5 -4.0) list(5.25 -4.0) list(7.25 -4.0)))
    vssL = list(list(-6.5 -4.0))
    foreach(inst list(ia ib ic)
      let((ps ys) ps = wbTermCenter(inst "VSS") ys = yCoord(ps) + 0.125 wbPoly(cv list(ps list(xCoord(ps) ys) list(-6.5 ys))) vssL = cons(list(-6.5 ys) vssL))
    )
    wbRouteVTrunk(cv -6.5 vssL)
    wbPoly(cv list(wbTermCenter(ix "VSS") list(xCoord(wbTermCenter(ix "VSS")) 0.625) list(0.5 0.625) list(0.5 -4.0)))
    wbRouteVTrunk(cv -0.625 list(wbTermCenter(m_x1n "B") wbTermCenter(m_x2n "B") list(-0.625 -4.0)))
    wbRouteVTrunk(cv  5.25  list(wbTermCenter(m_s1n "B") wbTermCenter(m_c1n "B") list(5.25 -4.0)))
    wbRouteVTrunk(cv  7.25  list(wbTermCenter(m_s2n "B") wbTermCenter(m_c2n "B") list(7.25 -4.0)))

    wbFinishAndGenSym(cv libName "fa_tg")
  )
)

;;; ----------------------------------------------------------------------------
;;; 3. Top-Level 4x4 Wallace Tree Multipliers (conv, mux, tg) - Fully Wired
;;; ----------------------------------------------------------------------------

procedure(wbBuildWallaceTop(libName cellName faCell)
  let((cv idx r c y inst ppInsts uha11 ufa12 ufa13 ufa14 uha22 ufa23 uha24 ufa25 uha33 ufa34 ufa35 ufa36
       busPts col0Vdd col0Vss col1Vdd col1Vss col2Vdd col2Vss col3Vdd col3Vss)
    cv = wbOpenSch(libName cellName)

    ;; Input Pins A0..A3, B0..B3 on the left (offset .1875 so never collinear with AND2 row taps)
    for(idx 0 3
      wbCreatePin(cv sprintf(nil "A%d" idx) "input" -12.75 8.1875 - idx * 1.0)
      wbCreatePin(cv sprintf(nil "B%d" idx) "input" -12.75 3.1875 - idx * 1.0)
    )
    ;; Output Pins P0..P7 on the right (offset .8125 so never collinear with Stage 3 taps)
    for(idx 0 7
      wbCreatePin(cv sprintf(nil "P%d" idx) "output" 18.0 8.8125 - idx * 2.0)
    )
    ;; Power Pins
    wbCreatePin(cv "VDD" "inputOutput" 1.0  12.0)
    wbCreatePin(cv "VSS" "inputOutput" 1.0 -12.5)

    ;; Column 0: 16 Partial Product AND2 gates stacked cleanly at x = -8.5
    ;; y_r_c = 9.0 - (r*4 + c)*1.25  -> ranges from +9.0 down to -9.75 (0.375 gap between cells)
    ppInsts = makeTable("pp" nil)
    col0Vdd = nil  col0Vss = nil
    for(r 0 3
      for(c 0 3
        y = 9.0 - (r * 4 + c) * 1.25
        inst = wbPlaceCell(cv libName "and2" sprintf(nil "U_PP_%d_%d" r c) -8.5 y)
        ppInsts[sprintf(nil "%d_%d" r c)] = inst
        col0Vdd = cons(inst col0Vdd)
        col0Vss = cons(inst col0Vss)
      )
    )

    ;; Route A0..A3 and B0..B3 vertical trunks in x = -11.75 .. -10.0
    for(idx 0 3
      busPts = list(wbPinPos(cv sprintf(nil "A%d" idx)))
      for(r 0 3
        busPts = cons(wbTermCenter(ppInsts[sprintf(nil "%d_%d" r idx)] "A") busPts)
      )
      wbRouteVTrunk(cv (-11.75 + idx * 0.25) busPts)

      busPts = list(wbPinPos(cv sprintf(nil "B%d" idx)))
      for(c 0 3
        busPts = cons(wbTermCenter(ppInsts[sprintf(nil "%d_%d" idx c)] "B") busPts)
      )
      wbRouteVTrunk(cv (-10.75 + idx * 0.25) busPts)
    )

    ;; Column 1 (Stage 1): x = 0.0, y in {.5625} family -> 5.5625, 2.5625, -0.4375, -3.4375
    uha11 = wbPlaceCell(cv libName "half_adder" "U_HA_1_1" 0.0  5.5625)
    ufa12 = wbPlaceCell(cv libName faCell       "U_FA_1_2" 0.0  2.5625)
    ufa13 = wbPlaceCell(cv libName faCell       "U_FA_1_3" 0.0 -0.4375)
    ufa14 = wbPlaceCell(cv libName faCell       "U_FA_1_4" 0.0 -3.4375)
    col1Vdd = list(uha11 ufa12 ufa13 ufa14)
    col1Vss = col1Vdd

    ;; Column 2 (Stage 2): x = 6.5, y in {.75} family -> 5.75, 2.75, -0.25, -3.25
    uha22 = wbPlaceCell(cv libName "half_adder" "U_HA_2_2" 6.5  5.75)
    ufa23 = wbPlaceCell(cv libName faCell       "U_FA_2_3" 6.5  2.75)
    uha24 = wbPlaceCell(cv libName "half_adder" "U_HA_2_4" 6.5 -0.25)
    ufa25 = wbPlaceCell(cv libName faCell       "U_FA_2_5" 6.5 -3.25)
    col2Vdd = list(uha22 ufa23 uha24 ufa25)
    col2Vss = col2Vdd

    ;; Column 3 (Stage 3 Final CPA): x = 13.0, y in {.5625} family -> 5.5625, 2.5625, -0.4375, -3.4375
    uha33 = wbPlaceCell(cv libName "half_adder" "U_HA_3_3" 13.0  5.5625)
    ufa34 = wbPlaceCell(cv libName faCell       "U_FA_3_4" 13.0  2.5625)
    ufa35 = wbPlaceCell(cv libName faCell       "U_FA_3_5" 13.0 -0.4375)
    ufa36 = wbPlaceCell(cv libName faCell       "U_FA_3_6" 13.0 -3.4375)
    col3Vdd = list(uha33 ufa34 ufa35 ufa36)
    col3Vss = col3Vdd

    ;; --- Channel 0 -> 1 (x = -6.0 .. -1.25): partial products to Stage 1 ---
    wbRoutePts(cv wbTermCenter(ppInsts["0_1"] "Y") wbTermCenter(uha11 "A")   -5.75 "pp_0_1")
    wbRoutePts(cv wbTermCenter(ppInsts["1_0"] "Y") wbTermCenter(uha11 "B")   -5.50 "pp_1_0")

    wbRoutePts(cv wbTermCenter(ppInsts["0_2"] "Y") wbTermCenter(ufa12 "A")   -5.25 "pp_0_2")
    wbRoutePts(cv wbTermCenter(ppInsts["1_1"] "Y") wbTermCenter(ufa12 "B")   -5.00 "pp_1_1")
    wbRoutePts(cv wbTermCenter(ppInsts["2_0"] "Y") wbTermCenter(ufa12 "CIN") -4.75 "pp_2_0")

    wbRoutePts(cv wbTermCenter(ppInsts["0_3"] "Y") wbTermCenter(ufa13 "A")   -4.50 "pp_0_3")
    wbRoutePts(cv wbTermCenter(ppInsts["1_2"] "Y") wbTermCenter(ufa13 "B")   -4.25 "pp_1_2")
    wbRoutePts(cv wbTermCenter(ppInsts["2_1"] "Y") wbTermCenter(ufa13 "CIN") -4.00 "pp_2_1")

    wbRoutePts(cv wbTermCenter(ppInsts["1_3"] "Y") wbTermCenter(ufa14 "A")   -3.75 "pp_1_3")
    wbRoutePts(cv wbTermCenter(ppInsts["2_2"] "Y") wbTermCenter(ufa14 "B")   -3.50 "pp_2_2")
    wbRoutePts(cv wbTermCenter(ppInsts["3_1"] "Y") wbTermCenter(ufa14 "CIN") -3.25 "pp_3_1")

    ;; --- Bypass partial products routed cleanly below Stage 1/2 (y = -7.0 .. -11.0) ---
    ;; pp_2_3 -> ufa25/A (channel 1->2 x = 5.25)
    let((pOut pIn)
      pOut = wbTermCenter(ppInsts["2_3"] "Y")  pIn = wbTermCenter(ufa25 "A")
      wbWireLabel(cv list(pOut list(-2.75 yCoord(pOut)) list(-2.75 -7.5) list(5.25 -7.5) list(5.25 yCoord(pIn)) pIn) "pp_2_3")
      pOut = wbTermCenter(ppInsts["3_0"] "Y")  pIn = wbTermCenter(ufa23 "B")
      wbWireLabel(cv list(pOut list(-2.50 yCoord(pOut)) list(-2.50 -8.0) list(5.00 -8.0) list(5.00 yCoord(pIn)) pIn) "pp_3_0")
      pOut = wbTermCenter(ppInsts["3_2"] "Y")  pIn = wbTermCenter(ufa25 "B")
      wbWireLabel(cv list(pOut list(-2.25 yCoord(pOut)) list(-2.25 -8.5) list(5.50 -8.5) list(5.50 yCoord(pIn)) pIn) "pp_3_2")
      pOut = wbTermCenter(ppInsts["3_3"] "Y")  pIn = wbTermCenter(ufa36 "A")
      wbWireLabel(cv list(pOut list(-2.00 yCoord(pOut)) list(-2.00 -9.0) list(11.75 -9.0) list(11.75 yCoord(pIn)) pIn) "pp_3_3")
    )

    ;; --- Channel 1 -> 2 (x = 2.75 .. 4.75): Stage 1 outputs to Stage 2 ---
    wbRoutePts(cv wbTermCenter(uha11 "COUT") wbTermCenter(uha22 "B")   2.75 "c_1_1")
    wbRoutePts(cv wbTermCenter(ufa12 "SUM")  wbTermCenter(uha22 "A")   3.00 "s_1_2")
    wbRoutePts(cv wbTermCenter(ufa12 "COUT") wbTermCenter(ufa23 "CIN") 3.25 "c_1_2")
    wbRoutePts(cv wbTermCenter(ufa13 "SUM")  wbTermCenter(ufa23 "A")   3.50 "s_1_3")
    wbRoutePts(cv wbTermCenter(ufa13 "COUT") wbTermCenter(uha24 "B")   3.75 "c_1_3")
    wbRoutePts(cv wbTermCenter(ufa14 "SUM")  wbTermCenter(uha24 "A")   4.00 "s_1_4")
    wbRoutePts(cv wbTermCenter(ufa14 "COUT") wbTermCenter(ufa25 "CIN") 4.25 "c_1_4")

    ;; --- Channel 2 -> 3 (x = 9.25 .. 11.25): Stage 2 outputs to Stage 3 ---
    wbRoutePts(cv wbTermCenter(uha22 "COUT") wbTermCenter(uha33 "B")   9.25  "c_2_2")
    wbRoutePts(cv wbTermCenter(ufa23 "SUM")  wbTermCenter(uha33 "A")   9.50  "s_2_3")
    wbRoutePts(cv wbTermCenter(ufa23 "COUT") wbTermCenter(ufa34 "B")   9.75  "c_2_3")
    wbRoutePts(cv wbTermCenter(uha24 "SUM")  wbTermCenter(ufa34 "A")   10.00 "s_2_4")
    wbRoutePts(cv wbTermCenter(uha24 "COUT") wbTermCenter(ufa35 "B")   10.25 "c_2_4")
    wbRoutePts(cv wbTermCenter(ufa25 "SUM")  wbTermCenter(ufa35 "A")   10.50 "s_2_5")
    wbRoutePts(cv wbTermCenter(ufa25 "COUT") wbTermCenter(ufa36 "B")   10.75 "c_2_5")

    ;; --- Ripple carries inside Stage 3 (channel x = 15.25 .. 15.75) ---
    wbRoutePts(cv wbTermCenter(uha33 "COUT") wbTermCenter(ufa34 "CIN") 15.25 "c3")
    wbRoutePts(cv wbTermCenter(ufa34 "COUT") wbTermCenter(ufa35 "CIN") 15.50 "c4")
    wbRoutePts(cv wbTermCenter(ufa35 "COUT") wbTermCenter(ufa36 "CIN") 15.75 "c5")

    ;; --- Outputs P0..P7 ---
    ;; P0, P1, P2 routed via top horizontal highway (y = 10.75, 10.50, 10.25) to right output channel
    let((p0 p1 p2)
      p0 = wbTermCenter(ppInsts["0_0"] "Y")
      wbPoly(cv list(p0 list(-6.0 yCoord(p0)) list(-6.0 10.75) list(16.75 10.75) list(16.75 yCoord(wbPinPos(cv "P0"))) wbPinPos(cv "P0")))
      p1 = wbTermCenter(uha11 "SUM")
      wbPoly(cv list(p1 list(2.375 yCoord(p1)) list(2.375 10.50) list(16.50 10.50) list(16.50 yCoord(wbPinPos(cv "P1"))) wbPinPos(cv "P1")))
      p2 = wbTermCenter(uha22 "SUM")
      wbPoly(cv list(p2 list(8.875 yCoord(p2)) list(8.875 10.25) list(16.25 10.25) list(16.25 yCoord(wbPinPos(cv "P2"))) wbPinPos(cv "P2")))
    )
    wbRoutePts(cv wbTermCenter(uha33 "SUM")  wbPinPos(cv "P3") 16.00)
    wbRoutePts(cv wbTermCenter(ufa34 "SUM")  wbPinPos(cv "P4") 16.25)
    wbRoutePts(cv wbTermCenter(ufa35 "SUM")  wbPinPos(cv "P5") 16.50)
    wbRoutePts(cv wbTermCenter(ufa36 "SUM")  wbPinPos(cv "P6") 16.75)
    wbRoutePts(cv wbTermCenter(ufa36 "COUT") wbPinPos(cv "P7") 17.00)

    ;; --- Clean VDD (top rail y = 11.25) & VSS (bottom rail y = -11.5) Spines per Column ---
    wbRouteHTrunk(cv 11.25 list(wbPinPos(cv "VDD") list(-9.0 11.25) list(-0.375 11.25) list(6.125 11.25) list(12.625 11.25)))
    wbRouteHTrunk(cv -11.5 list(wbPinPos(cv "VSS") list(-8.875 -11.5) list(-0.25 -11.5) list(6.25 -11.5) list(12.75 -11.5)))

    foreach(colSpec list(
      list(col0Vdd -9.0   -8.875 11.25 -11.5)
      list(col1Vdd -0.375 -0.25  11.25 -11.5)
      list(col2Vdd  6.125  6.25  11.25 -11.5)
      list(col3Vdd 12.625 12.75  11.25 -11.5)
    )
      let((insts xVdd xVss yTop yBot vPts sPts)
        insts = nth(0 colSpec) xVdd = nth(1 colSpec) xVss = nth(2 colSpec)
        yTop = nth(3 colSpec) yBot = nth(4 colSpec)
        vPts = list(list(xVdd yTop))
        sPts = list(list(xVss yBot))
        foreach(inst insts
          let((pv ps yv ys)
            pv = wbTermCenter(inst "VDD")
            ps = wbTermCenter(inst "VSS")
            yv = yCoord(pv) + 0.25
            ys = yCoord(ps) + 0.125
            wbPoly(cv list(pv list(xCoord(pv) yv) list(xVdd yv)))
            wbPoly(cv list(ps list(xCoord(ps) ys) list(xVss ys)))
            vPts = cons(list(xVdd yv) vPts)
            sPts = cons(list(xVss ys) sPts)
          )
        )
        wbRouteVTrunk(cv xVdd vPts)
        wbRouteVTrunk(cv xVss sPts)
      )
    )

    wbFinishAndGenSym(cv libName cellName)
  )
)

;;; ----------------------------------------------------------------------------
;;; 4. Testbench Cellviews (tb_fa_compare & tb_wallace4x4_mux) - Fully Wired
;;; ----------------------------------------------------------------------------

procedure(wbSetParam(inst pName pVal)
  let((cdf p)
    cdf = cdfGetInstCDF(inst)
    p = cdfFindParamByName(cdf pName)
    when(p p~>value = pVal)
  )
)

procedure(wbAttachLocalGnd(cv inst gName)
  let((pM gInst)
    pM = wbTermCenter(inst "MINUS")
    gInst = wbPlaceCell(cv "analogLib" "gnd" gName xCoord(pM) yCoord(pM) - 0.25)
    wbWire(cv list(pM wbTermCenter(gInst "gnd!")))
    gInst
  )
)

procedure(wbBuildTbFaCompare(libName)
  let((cv vdd va vb vc uConv uMux uTg c1 c2 c3 c4 c5 c6 vssPts)
    cv = wbOpenSch(libName "tb_fa_compare")

    vdd = wbPlaceCell(cv "analogLib" "vdc" "V_VDD" -5.0 3.0)
    wbSetParam(vdd "vdc" "1.2")
    wbAttachLocalGnd(cv vdd "GND_VDD")

    va = wbPlaceCell(cv "analogLib" "vpulse" "V_A" -3.25 2.375)
    wbSetParam(va "v1" "0") wbSetParam(va "v2" "1.2")
    wbSetParam(va "per" "40n") wbSetParam(va "pw" "20n")
    wbSetParam(va "tr" "50p") wbSetParam(va "tf" "50p")
    wbAttachLocalGnd(cv va "GND_A")

    vb = wbPlaceCell(cv "analogLib" "vpulse" "V_B" -3.25 0.375)
    wbSetParam(vb "v1" "0") wbSetParam(vb "v2" "1.2")
    wbSetParam(vb "per" "20n") wbSetParam(vb "pw" "10n")
    wbSetParam(vb "tr" "50p") wbSetParam(vb "tf" "50p")
    wbAttachLocalGnd(cv vb "GND_B")

    vc = wbPlaceCell(cv "analogLib" "vpulse" "V_CIN" -3.25 -1.625)
    wbSetParam(vc "v1" "0") wbSetParam(vc "v2" "1.2")
    wbSetParam(vc "per" "10n") wbSetParam(vc "pw" "5n")
    wbSetParam(vc "tr" "50p") wbSetParam(vc "tf" "50p")
    wbAttachLocalGnd(cv vc "GND_CIN")

    uConv = wbPlaceCell(cv libName "fa_conv" "I_FA_CONV" 1.0  2.0)
    uMux  = wbPlaceCell(cv libName "fa_mux"  "I_FA_MUX"  1.0  0.0)
    uTg   = wbPlaceCell(cv libName "fa_tg"   "I_FA_TG"   1.0 -2.0)

    c1 = wbPlaceCell(cv "analogLib" "cap" "C_SC" 4.75  1.6875) wbSetParam(c1 "c" "10f") wbAttachLocalGnd(cv c1 "GND_C1")
    c2 = wbPlaceCell(cv "analogLib" "cap" "C_CC" 6.00  2.3125) wbSetParam(c2 "c" "10f") wbAttachLocalGnd(cv c2 "GND_C2")
    c3 = wbPlaceCell(cv "analogLib" "cap" "C_SM" 4.75 -0.3125) wbSetParam(c3 "c" "10f") wbAttachLocalGnd(cv c3 "GND_C3")
    c4 = wbPlaceCell(cv "analogLib" "cap" "C_CM" 6.00  0.3125) wbSetParam(c4 "c" "10f") wbAttachLocalGnd(cv c4 "GND_C4")
    c5 = wbPlaceCell(cv "analogLib" "cap" "C_ST" 4.75 -2.3125) wbSetParam(c5 "c" "10f") wbAttachLocalGnd(cv c5 "GND_C5")
    c6 = wbPlaceCell(cv "analogLib" "cap" "C_CT" 6.00 -1.6875) wbSetParam(c6 "c" "10f") wbAttachLocalGnd(cv c6 "GND_C6")

    ;; DUT VSS spine at x = 0.5 tied to GND_DUT
    let((gDut vddPts)
      gDut = wbPlaceCell(cv "analogLib" "gnd" "GND_DUT" 0.5 -3.5)
      vssPts = list(wbTermCenter(gDut "gnd!"))
      vddPts = list(list(0.375 3.25))
      foreach(u list(uConv uMux uTg)
        let((ps ys pv yv)
          ps = wbTermCenter(u "VSS") ys = yCoord(ps) + 0.125
          pv = wbTermCenter(u "VDD") yv = yCoord(pv) + 0.25
          wbPoly(cv list(ps list(xCoord(ps) ys) list(0.5 ys)))
          wbPoly(cv list(pv list(xCoord(pv) yv) list(0.375 yv)))
          vssPts = cons(list(0.5 ys) vssPts)
          vddPts = cons(list(0.375 yv) vddPts)
        )
      )
      wbRouteVTrunk(cv 0.5   vssPts)
      wbRouteVTrunk(cv 0.375 vddPts)
    )
    ;; VDD rail at y = 3.25
    wbRouteHTrunk(cv 3.25 list(wbTermCenter(vdd "PLUS") list(0.375 3.25)) "VDD")

    ;; Input buses A, B, CIN
    wbRouteVTrunk(cv -1.25 list(wbTermCenter(va "PLUS") wbTermCenter(uConv "A")   wbTermCenter(uMux "A")   wbTermCenter(uTg "A"))   "A")
    wbRouteVTrunk(cv -0.75 list(wbTermCenter(vb "PLUS") wbTermCenter(uConv "B")   wbTermCenter(uMux "B")   wbTermCenter(uTg "B"))   "B")
    wbRouteVTrunk(cv -0.25 list(wbTermCenter(vc "PLUS") wbTermCenter(uConv "CIN") wbTermCenter(uMux "CIN") wbTermCenter(uTg "CIN")) "CIN")

    ;; Outputs to caps
    wbRoutePts(cv wbTermCenter(uConv "SUM")  wbTermCenter(c1 "PLUS") 3.75 "SUM_CONV")
    wbRoutePts(cv wbTermCenter(uConv "COUT") wbTermCenter(c2 "PLUS") 4.00 "COUT_CONV")
    wbRoutePts(cv wbTermCenter(uMux  "SUM")  wbTermCenter(c3 "PLUS") 3.75 "SUM_MUX")
    wbRoutePts(cv wbTermCenter(uMux  "COUT") wbTermCenter(c4 "PLUS") 4.00 "COUT_MUX")
    wbRoutePts(cv wbTermCenter(uTg   "SUM")  wbTermCenter(c5 "PLUS") 3.75 "SUM_TG")
    wbRoutePts(cv wbTermCenter(uTg   "COUT") wbTermCenter(c6 "PLUS") 4.00 "COUT_TG")

    wbFinishAndGenSym(cv libName "tb_fa_compare" nil)
  )
)

procedure(wbBuildTbWallace(libName)
  let((cv vdd gDut vsrc dut idx cap)
    cv = wbOpenSch(libName "tb_wallace4x4_mux")

    vdd = wbPlaceCell(cv "analogLib" "vdc" "V_VDD" -6.0 4.0)
    wbSetParam(vdd "vdc" "1.2")
    wbAttachLocalGnd(cv vdd "GND_VDD")

    dut = wbPlaceCell(cv libName "wallace4x4_mux" "I_DUT" 2.0 0.0)

    for(idx 0 3
      vsrc = wbPlaceCell(cv "analogLib" "vpulse" sprintf(nil "V_A%d" idx) -3.5 3.6875 - idx * 1.125)
      wbSetParam(vsrc "v1" "0") wbSetParam(vsrc "v2" "1.2")
      wbSetParam(vsrc "per" sprintf(nil "%dn" 10 * round(pow(2 idx))))
      wbSetParam(vsrc "pw"  sprintf(nil "%dn" 5  * round(pow(2 idx))))
      wbSetParam(vsrc "tr" "50p") wbSetParam(vsrc "tf" "50p")
      wbAttachLocalGnd(cv vsrc sprintf(nil "GND_A%d" idx))
      wbRoutePts(cv wbTermCenter(vsrc "PLUS") wbTermCenter(dut sprintf(nil "A%d" idx)) (-1.5 + idx * 0.25) sprintf(nil "A%d" idx))

      vsrc = wbPlaceCell(cv "analogLib" "vpulse" sprintf(nil "V_B%d" idx) -3.5 -0.8125 - idx * 1.125)
      wbSetParam(vsrc "v1" "0") wbSetParam(vsrc "v2" "1.2")
      wbSetParam(vsrc "per" sprintf(nil "%dn" 160 * round(pow(2 idx))))
      wbSetParam(vsrc "pw"  sprintf(nil "%dn" 80  * round(pow(2 idx))))
      wbSetParam(vsrc "tr" "50p") wbSetParam(vsrc "tf" "50p")
      wbAttachLocalGnd(cv vsrc sprintf(nil "GND_B%d" idx))
      wbRoutePts(cv wbTermCenter(vsrc "PLUS") wbTermCenter(dut sprintf(nil "B%d" idx)) (-0.5 + idx * 0.25) sprintf(nil "B%d" idx))
    )

    for(idx 0 7
      cap = wbPlaceCell(cv "analogLib" "cap" sprintf(nil "C_P%d" idx) 6.75 3.5625 - idx * 1.0)
      wbSetParam(cap "c" "10f")
      wbAttachLocalGnd(cv cap sprintf(nil "GND_P%d" idx))
      wbRoutePts(cv wbTermCenter(dut sprintf(nil "P%d" idx)) wbTermCenter(cap "PLUS") (4.5 + idx * 0.1875) sprintf(nil "P%d" idx))
    )

    ;; DUT VSS -> local GND_DUT
    gDut = wbPlaceCell(cv "analogLib" "gnd" "GND_DUT" 1.25 -2.0)
    wbPoly(cv list(wbTermCenter(dut "VSS") list(xCoord(wbTermCenter(dut "VSS")) 0.625) list(1.25 0.625) wbTermCenter(gDut "gnd!")))

    ;; VDD rail at y = 4.25
    wbRouteHTrunk(cv 4.25 list(wbTermCenter(vdd "PLUS") list(xCoord(wbTermCenter(dut "VDD")) 4.25)) "VDD")
    wbWire(cv list(wbTermCenter(dut "VDD") list(xCoord(wbTermCenter(dut "VDD")) 4.25)))

    wbFinishAndGenSym(cv libName "tb_wallace4x4_mux" nil)
  )
)

;;; ----------------------------------------------------------------------------
;;; Main Entry
;;; ----------------------------------------------------------------------------
procedure(wbBuildAll()
  let((libName)
    libName = "wallace4x4_lib"
    wbEnsureLib(libName "gpdk090")
    wbBuildInv(libName)
    wbBuildNand2(libName)
    wbBuildNor2(libName)
    wbBuildAnd2(libName)
    wbBuildOr2(libName)
    wbBuildXor2(libName)
    wbBuildXor2Tg(libName)
    wbBuildMux2Cmos(libName)
    wbBuildMux2Tg(libName)
    wbBuildHalfAdder(libName)
    wbBuildFaConv(libName)
    wbBuildFaMux(libName)
    wbBuildFaTg(libName)
    wbBuildWallaceTop(libName "wallace4x4_conv" "fa_conv")
    wbBuildWallaceTop(libName "wallace4x4_mux"  "fa_mux")
    wbBuildWallaceTop(libName "wallace4x4_tg"   "fa_tg")
    wbBuildTbFaCompare(libName)
    wbBuildTbWallace(libName)
    printf("\n=== ALL 18 WIRED SCHEMATICS & 16 SYMBOLS BUILT IN %s ===\n" libName)
    t
  )
)

unless(boundp('wbSkipAutoRun) && wbSkipAutoRun
  wbBuildAll()
)
