#Requires AutoHotkey v2.0
#SingleInstance Force

; Yuqori aniqlikli Windows timerini yoqish (10-16ms -> 1ms)
DllCall("winmm\timeBeginPeriod", "UInt", 1)

; Global o'zgaruvchilar
global Ishlayapti      := false
global MaqsadBoshlanish := 0
global MaqsadMikros     := 0

; ──────────────────────────────────────────────
; GUI yaratish
; ──────────────────────────────────────────────
oyna := Gui(, "Aniq Vaqt Trigger")
oyna.SetFont("s10")

oyna.AddText("xm", "Joriy vaqt:")
joriyText := oyna.AddText("xm w260", "00:00:00.000")

oyna.AddText("xm y+10", "Maqsad vaqt (HH:mm:ss.fff):")
vaqtEdit := oyna.AddEdit("xm w260", "12:00:00.000")

oyna.AddText("xm y+10", "Qolgan vaqt:")
qolganText := oyna.AddText("xm w260", "--:--:--.---")

oyna.AddText("xm y+10", "Holat:")
holatText := oyna.AddText("xm w260", "TO'XTAGAN")

oyna.AddText("xm y+10", "Xato:")
xatoText := oyna.AddText("xm w260", "--- ms")

startBtn := oyna.AddButton("xm y+10 w125", "BOSHLASH")
stopBtn  := oyna.AddButton("x+10 w125",    "TO'XTATISH")

startBtn.OnEvent("Click", Boshlash)
stopBtn.OnEvent("Click",  Toxtat)

oyna.Show()

; GUI ni har 10ms yangilash
SetTimer(Yangilash, 10)

; ──────────────────────────────────────────────
; Yuqori aniqlikli vaqt (mikrosekundda)
; ──────────────────────────────────────────────
GetPreciseTime() {
    static freq := 0
    if (!freq) {
        DllCall("QueryPerformanceFrequency", "Int64*", &freq)
    }
    local counter := 0
    DllCall("QueryPerformanceCounter", "Int64*", &counter)
    return (counter * 1000000) // freq   ; mikrosekundda
}

; ──────────────────────────────────────────────
; Tizim soatini mikrosekundga o'girish
; ──────────────────────────────────────────────
GetLocalTimeMikros() {
    st := Buffer(16, 0)
    DllCall("GetLocalTime", "Ptr", st)
    h  := NumGet(st,  8, "UShort")
    m  := NumGet(st, 10, "UShort")
    s  := NumGet(st, 12, "UShort")
    ms := NumGet(st, 14, "UShort")
    return (h * 3600000 + m * 60000 + s * 1000 + ms) * 1000  ; mikrosekundda
}

; ──────────────────────────────────────────────
; BOSHLASH tugmasi
; ──────────────────────────────────────────────
Boshlash(*) {
    global Ishlayapti, MaqsadBoshlanish, MaqsadMikros

    maqsad  := vaqtEdit.Value
    qismlar := StrSplit(maqsad, ":")

    if (qismlar.Length != 3) {
        MsgBox("Format noto'g'ri! Masalan: 12:00:00.000")
        return
    }

    secPart := StrSplit(qismlar[3], ".")
    if (secPart.Length != 2) {
        MsgBox("Millisekund kiriting. Masalan: 12:00:00.250")
        return
    }

    h  := Integer(qismlar[1])
    m  := Integer(qismlar[2])
    s  := Integer(secPart[1])
    ms := Integer(secPart[2])

    ; Maqsad vaqtni mikrosekundga o'girish
    targetMikros  := (h * 3600000 + m * 60000 + s * 1000 + ms) * 1000
    currentMikros := GetLocalTimeMikros()
    diff          := targetMikros - currentMikros

    if (diff <= 0) {
        MsgBox("Kelajakdagi vaqtni kiriting!")
        return
    }

    ; Aniq hisoblash uchun: qolgan mikros + hozirgi QPC nuqtasi
    MaqsadMikros     := diff
    MaqsadBoshlanish := GetPreciseTime()

    Ishlayapti := true
    holatText.Text := "KUTILMOQDA"
    xatoText.Text  := "--- ms"

    SetTimer(Tekshir, 1)
}

; ──────────────────────────────────────────────
; TO'XTATISH tugmasi
; ──────────────────────────────────────────────
Toxtat(*) {
    global Ishlayapti
    Ishlayapti := false
    holatText.Text  := "TO'XTAGAN"
    qolganText.Text := "--:--:--.---"
    SetTimer(Tekshir, 0)
}

; ──────────────────────────────────────────────
; TEKSHIRISH (har 1ms)
; ──────────────────────────────────────────────
Tekshir() {
    global Ishlayapti, MaqsadBoshlanish, MaqsadMikros

    if !Ishlayapti
        return

    qolgan := MaqsadMikros - (GetPreciseTime() - MaqsadBoshlanish)

    if (qolgan <= 0) {
        ; Tezkor click — DllCall orqali (Click buyrug'idan ~10ms tez)
        DllCall("mouse_event", "UInt", 0x0002, "UInt", 0, "UInt", 0, "UInt", 0, "UPtr", 0)  ; LEFTDOWN
        DllCall("mouse_event", "UInt", 0x0004, "UInt", 0, "UInt", 0, "UInt", 0, "UPtr", 0)  ; LEFTUP

        ; Xatoni millisekundga o'girish (qolgan manfiy = kechikish)
        xatoMs := Round(-qolgan / 1000, 2)

        MouseGetPos(&mx, &my)
        holatText.Text := "BOSILDI! (" mx ", " my ")"
        xatoText.Text  := xatoMs " ms"

        SoundBeep(1500, 200)

        Ishlayapti := false
        SetTimer(Tekshir, 0)
    }
}

; ──────────────────────────────────────────────
; GUI YANGILASH (har 10ms)
; ──────────────────────────────────────────────
Yangilash() {
    global Ishlayapti, MaqsadBoshlanish, MaqsadMikros

    ; Joriy vaqtni ko'rsatish
    st := Buffer(16, 0)
    DllCall("GetLocalTime", "Ptr", st)
    nowMs  := NumGet(st, 14, "UShort")
    nowStr := FormatTime(A_Now, "HH:mm:ss")
    joriyText.Text := nowStr "." Format("{:03}", nowMs)

    ; Qolgan vaqtni ko'rsatish
    if Ishlayapti {
        qoldiMikros := MaqsadMikros - (GetPreciseTime() - MaqsadBoshlanish)

        if (qoldiMikros < 0)
            qoldiMikros := 0

        qoldiMs := qoldiMikros // 1000   ; millisekundga

        rh := Floor(qoldiMs / 3600000)
        rm := Floor(Mod(qoldiMs, 3600000) / 60000)
        rs := Floor(Mod(qoldiMs, 60000) / 1000)
        rms := Mod(qoldiMs, 1000)

        qolganText.Text := Format("{:02}:{:02}:{:02}.{:03}", rh, rm, rs, rms)
    }
}

; ──────────────────────────────────────────────
; Dastur yopilganda timerni qaytarish
; ──────────────────────────────────────────────
OnExit((*) => DllCall("winmm\timeEndPeriod", "UInt", 1))
