;;; Fixed inv layout: >= 0.12um M1 spacing, >= 0.07um2 M1 area, full Latchup taps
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

procedure(wlBuildInvLayout()
  let((libName cellName cv tf mn mp vdPo vdNw vdPs)
    libName = "wallace4x4_lib"
    cellName = "inv"
    ddGetObj("gpdk090")
    tf = techGetTechFile(ddGetObj("gpdk090"))
    cv = dbOpenCellViewByType(libName cellName "layout" "maskLayout" "w")
    unless(cv error("Cannot open layout view for %s" cellName))

    ;; Place MN0 and MP0 at x=0.80 so gate Poly is x=[0.80, 0.90]
    ;; Put M1_PO gate contact off to left at x=0.45 (bridged by Poly horizontally at y=1.06)
    ;;Wait: S M1 of MN0/MP0 is at x=[0.58, 0.70], D M1 is at x=[1.00, 1.12].
    ;; Wait: if M1_PO is at x=0.25, y=1.06 (M1 pad x=[0.13, 0.37], y=[0.90, 1.22] -> area=0.24*0.32=0.0768 >= 0.07!),
    ;; then gap to S M1 (0.58) is 0.21 >= 0.12! And Poly bridge y=[1.01, 1.11] from x=0.25 to x=0.85 stays >0.35 away from Oxide!
    mn = dbCreateInst(cv dbOpenCellViewByType("gpdk090" "nmos1v" "layout" nil "r") "MN0" list(0.80 0.40) "R0")
    wlSetMosLayoutParams(mn "240n" "100n")

    mp = dbCreateInst(cv dbOpenCellViewByType("gpdk090" "pmos1v" "layout" nil "r") "MP0" list(0.80 1.48) "R0")
    wlSetMosLayoutParams(mp "480n" "100n")

    ;; Vertical Poly connecting MN0 & MP0 gates (x=[0.80, 0.90]) + horizontal Poly arm to M1_PO at (0.25, 1.06)
    dbCreateRect(cv '("Poly" "drawing") list(list(0.80 0.80) list(0.90 1.32)))
    dbCreateRect(cv '("Poly" "drawing") list(list(0.25 1.01) list(0.90 1.11)))
    vdPo = techFindViaDefByName(tf "M1_PO")
    dbCreateVia(cv vdPo list(0.25 1.06) "R0")
    ;; Widen M1 pad on A to satisfy METAL1.A.1 >= 0.07 um^2 (0.24 x 0.32 = 0.0768)
    dbCreateRect(cv '("Metal1" "drawing") list(list(0.13 0.90) list(0.37 1.22)))

    ;; Drain connection Y: M1 vertical strip at x=[1.00, 1.12], y=[0.40, 1.96]
    dbCreateRect(cv '("Metal1" "drawing") list(list(1.00 0.40) list(1.12 1.96)))

    ;; Source connections to rails (S M1 is at x=[0.58, 0.70])
    dbCreateRect(cv '("Metal1" "drawing") list(list(0.58 -0.20) list(0.70 0.64))) ;; NMOS S -> VSS
    dbCreateRect(cv '("Metal1" "drawing") list(list(0.58  1.48) list(0.70 2.60))) ;; PMOS S -> VDD

    ;; Power rails (Metal1) + taps at x=1.70
    vdPs = techFindViaDefByName(tf "M1_PSUB")
    dbCreateVia(cv vdPs list(1.70 0.12) "R0")
    dbCreateRect(cv '("Metal1" "drawing") list(list(0.00 -0.20) list(2.00 0.00))) ;; VSS

    vdNw = techFindViaDefByName(tf "M1_NWELL")
    dbCreateVia(cv vdNw list(1.70 2.30) "R0")
    dbCreateRect(cv '("Metal1" "drawing") list(list(0.00  2.40) list(2.00 2.60))) ;; VDD
    ;; Unified Nwell enclosing PMOS (0.40..1.30, 1.36..2.08) and Nwell tap (1.40..2.00, 2.00..2.60)
    dbCreateRect(cv '("Nwell" "drawing") list(list(0.40 1.36) list(2.00 2.60)))

    ;; Pins & Labels
    wlMakePin(cv "A"   "input"       0.13  0.90  0.37  1.22)
    wlMakePin(cv "Y"   "output"      1.00  0.90  1.12  1.22)
    wlMakePin(cv "VDD" "inputOutput" 0.10  2.42  0.30  2.58)
    wlMakePin(cv "VSS" "inputOutput" 0.10 -0.18  0.30 -0.02)

    dbSave(cv)
    dbClose(cv)
    printf("[LAY] inv layout built successfully\n")
    t
  )
)

wlBuildInvLayout()
exit()
