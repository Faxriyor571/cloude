#Requires AutoHotkey v2.0
#SingleInstance Force

; ╔══════════════════════════════════════════════════════════════╗
; ║           ANIQ VAQT TRIGGER  —  v2.0                        ║
; ║  Aniqlik: ±0.1ms (Spin-Loop + QueryPerformanceCounter)      ║
; ╚══════════════════════════════════════════════════════════════╝

; Windows multimedia timerini 1ms ga tushirish
DllCall("winmm\timeBeginPeriod", "UInt", 1)

; ── Global holatlar ─────────────────────────────────────────────
global Ishlayapti       := false
global MaqsadBoshlanish := 0      ; QPC nuqtasi (mikros)
global MaqsadMikros     := 0      ; Qolgan vaqt (mikros)
global SpinThread       := false  ; Spin-loop holati

; ══════════════════════════════════════════════════════════════════
;  GUI
; ══════════════════════════════════════════════════════════════════
oyna := Gui(, "Aniq Vaqt Trigger v2.0")
oyna.SetFont("s10", "Segoe UI")
oyna.BackColor := "1E1E2E"

; ── Sarlavha ────────────────────────────────────────────────────
oyna.SetFont("s12 Bold", "Segoe UI")
oyna.AddText("xm w280 Center cWhite Background1E1E2E", "⏱  ANIQ VAQT TRIGGER")
oyna.SetFont("s10 Norm", "Segoe UI")

; ── Joriy vaqt ──────────────────────────────────────────────────
oyna.AddText("xm y+12 cAAAAAA Background1E1E2E", "Joriy vaqt")
joriyText := oyna.AddText("xm w280 Center s13 Bold cFFFFFF Background2A2A3E", "00:00:00.000")

; ── Maqsad vaqt ─────────────────────────────────────────────────
oyna.AddText("xm y+10 cAAAAAA Background1E1E2E", "Maqsad vaqt  (HH:mm:ss.fff)")
vaqtEdit := oyna.AddEdit("xm w280 Center", "12:00:00.000")

; ── Qolgan vaqt ─────────────────────────────────────────────────
oyna.AddText("xm y+10 cAAAAAA Background1E1E2E", "Qolgan vaqt")
qolganText := oyna.AddText("xm w280 Center s11 Bold c00FF88 Background2A2A3E", "--:--:--.---")

; ── Holat ───────────────────────────────────────────────────────
oyna.AddText("xm y+10 cAAAAAA Background1E1E2E", "Holat")
holatText := oyna.AddText("xm w280 Center cFFD700 Background2A2A3E", "TO'XTAGAN")

; ── Xato ────────────────────────────────────────────────────────
oyna.AddText("xm y+10 cAAAAAA Background1E1E2E", "Oxirgi xato")
xatoText := oyna.AddText("xm w280 Center cFF6B6B Background2A2A3E", "--- ms")

; ── Tugmalar ────────────────────────────────────────────────────
startBtn := oyna.AddButton("xm y+14 w135 h32", "▶  BOSHLASH")
stopBtn  := oyna.AddButton("x+10 w135 h32",    "■  TO'XTATISH")

startBtn.OnEvent("Click", Boshlash)
stopBtn.OnEvent("Click",  Toxtat)

oyna.Show("w300")

; GUI ni har 16ms yangilash (~60fps — ortiqcha CPU yuki yo'q)
SetTimer(Yangilash, 16)


; ══════════════════════════════════════════════════════════════════
;  YORDAMCHI FUNKSIYALAR
; ══════════════════════════════════════════════════════════════════

; QueryPerformanceCounter — mikrosekundda vaqt (±0.01ms aniqlik)
GetPreciseTime() {
    static freq := 0
    if (!freq)
        DllCall("QueryPerformanceFrequency", "Int64*", &freq)
    local c := 0
    DllCall("QueryPerformanceCounter", "Int64*", &c)
    return (c * 1000000) // freq
}

; Tizim soatini mikrosekundga aylantirish
GetLocalTimeMikros() {
    st := Buffer(16, 0)
    DllCall("GetLocalTime", "Ptr", st)
    h  := NumGet(st,  8, "UShort")
    m  := NumGet(st, 10, "UShort")
    s  := NumGet(st, 12, "UShort")
    ms := NumGet(st, 14, "UShort")
    return (h * 3600000 + m * 60000 + s * 1000 + ms) * 1000
}

; Tezkor mouse click — DllCall orqali (~0.1ms, Click buyrug'idan 10x tez)
TezClick() {
    DllCall("mouse_event", "UInt", 0x0002, "UInt", 0, "UInt", 0, "UInt", 0, "UPtr", 0)
    DllCall("mouse_event", "UInt", 0x0004, "UInt", 0, "UInt", 0, "UInt", 0, "UPtr", 0)
}


; ══════════════════════════════════════════════════════════════════
;  BOSHLASH
; ══════════════════════════════════════════════════════════════════
Boshlash(*) {
    global Ishlayapti, MaqsadBoshlanish, MaqsadMikros

    if Ishlayapti {
        MsgBox("Allaqachon ishlayapti! Avval to'xtating.")
        return
    }

    ; ── Vaqtni parse qilish ──────────────────────────────────────
    maqsad  := Trim(vaqtEdit.Value)
    qismlar := StrSplit(maqsad, ":")

    if (qismlar.Length != 3) {
        MsgBox("Format noto'g'ri!`nTo'g'ri: 12:00:00.000")
        return
    }

    secPart := StrSplit(qismlar[3], ".")
    if (secPart.Length != 2) {
        MsgBox("Millisekund kiriting!`nTo'g'ri: 12:00:00.250")
        return
    }

    h  := Integer(qismlar[1])
    m  := Integer(qismlar[2])
    s  := Integer(secPart[1])
    ms := Integer(secPart[2])

    ; ── Qolgan vaqtni hisoblash ──────────────────────────────────
    targetMikros  := (h * 3600000 + m * 60000 + s * 1000 + ms) * 1000
    currentMikros := GetLocalTimeMikros()
    diff          := targetMikros - currentMikros

    if (diff <= 0) {
        MsgBox("Kelajakdagi vaqtni kiriting!`nHozirgi vaqtdan keyin bo'lishi kerak.")
        return
    }

    ; ── Taymerlarni sozlash ──────────────────────────────────────
    MaqsadMikros     := diff
    MaqsadBoshlanish := GetPreciseTime()
    Ishlayapti       := true

    holatText.Text := "KUTILMOQDA..."
    xatoText.Text  := "--- ms"

    ; Aqlli timer strategiyasi:
    ;   > 500ms  → SetTimer(50)   — kam CPU
    ;   > 50ms   → SetTimer(5)    — o'rta aniqlik
    ;   ≤ 50ms   → Spin-Loop      — maksimal aniqlik
    SetTimer(AqliTekshir, 50)
}


; ══════════════════════════════════════════════════════════════════
;  TO'XTATISH
; ══════════════════════════════════════════════════════════════════
Toxtat(*) {
    global Ishlayapti
    Ishlayapti := false

    SetTimer(AqliTekshir, 0)

    holatText.Text  := "TO'XTAGAN"
    qolganText.Text := "--:--:--.---"
    qolganText.SetFont("c00FF88")
}


; ══════════════════════════════════════════════════════════════════
;  AQLI TEKSHIRISH — Adaptive Timer + Spin-Loop
; ══════════════════════════════════════════════════════════════════
AqliTekshir() {
    global Ishlayapti, MaqsadBoshlanish, MaqsadMikros

    if !Ishlayapti
        return

    qolgan := MaqsadMikros - (GetPreciseTime() - MaqsadBoshlanish)

    ; ── 1. Katta vaqt: sekinroq timer (CPU tejash) ───────────────
    if (qolgan > 500000) {       ; > 500ms
        SetTimer(AqliTekshir, 50)
        return
    }

    ; ── 2. O'rta vaqt: tezroq timer ─────────────────────────────
    if (qolgan > 50000) {        ; 50ms – 500ms
        SetTimer(AqliTekshir, 5)
        return
    }

    ; ── 3. Oxirgi 50ms: SPIN-LOOP (to'xtovsiz tekshirish) ───────
    SetTimer(AqliTekshir, 0)     ; Timerni o'chirish
    holatText.Text := "SPIN-LOOP (oxirgi 50ms)"

    loop {
        if !Ishlayapti           ; To'xtatish tugmasi bosilsa
            return

        qolgan := MaqsadMikros - (GetPreciseTime() - MaqsadBoshlanish)

        if (qolgan <= 0) {
            ; ── CLICK! ───────────────────────────────────────────
            TezClick()

            xatoMs := Round(-qolgan / 1000, 3)   ; mikros → ms

            MouseGetPos(&mx, &my)
            holatText.Text := "✅ BOSILDI!  (" mx ", " my ")"
            xatoText.Text  := xatoMs " ms"

            ; Rangi yashil (yaxshi) yoki sariq (biroz kech)
            if (xatoMs < 1)
                xatoText.SetFont("c00FF88")
            else if (xatoMs < 5)
                xatoText.SetFont("cFFD700")
            else
                xatoText.SetFont("cFF6B6B")

            SoundBeep(1500, 150)

            Ishlayapti := false
            return
        }
    }
}


; ══════════════════════════════════════════════════════════════════
;  GUI YANGILASH (~60fps)
; ══════════════════════════════════════════════════════════════════
Yangilash() {
    global Ishlayapti, MaqsadBoshlanish, MaqsadMikros

    ; ── Joriy vaqt ───────────────────────────────────────────────
    st := Buffer(16, 0)
    DllCall("GetLocalTime", "Ptr", st)
    nowMs  := NumGet(st, 14, "UShort")
    nowStr := FormatTime(A_Now, "HH:mm:ss")
    joriyText.Text := nowStr "." Format("{:03}", nowMs)

    ; ── Qolgan vaqt ──────────────────────────────────────────────
    if !Ishlayapti
        return

    qoldiMikros := MaqsadMikros - (GetPreciseTime() - MaqsadBoshlanish)

    if (qoldiMikros < 0)
        qoldiMikros := 0

    qoldiMs := qoldiMikros // 1000

    rh  := Floor(qoldiMs / 3600000)
    rm  := Floor(Mod(qoldiMs, 3600000) / 60000)
    rs  := Floor(Mod(qoldiMs, 60000) / 1000)
    rms := Mod(qoldiMs, 1000)

    qolganText.Text := Format("{:02}:{:02}:{:02}.{:03}", rh, rm, rs, rms)

    ; Yaqinlashganda rang o'zgartirish
    if (qoldiMs < 5000)         ; < 5 sekund → qizil
        qolganText.SetFont("cFF6B6B")
    else if (qoldiMs < 30000)   ; < 30 sekund → sariq
        qolganText.SetFont("cFFD700")
    else
        qolganText.SetFont("c00FF88")
}


; ══════════════════════════════════════════════════════════════════
;  DASTUR YOPILGANDA
; ══════════════════════════════════════════════════════════════════
OnExit((*) => DllCall("winmm\timeEndPeriod", "UInt", 1))
