#!/usr/bin/env python3
"""Generate crisp Hindi spoken voice clips for DESI DANGAL using macOS Lekha."""
import os
import subprocess
import tempfile

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(__file__)), "assets", "audio")
os.makedirs(OUT_DIR, exist_ok=True)

CLIPS = {
    # Fighter callouts (match kFighters ids in lib/data/fighters.dart)
    "voice_callout_chaiwala": "चाय गरम, हाथ गरम!",
    "voice_callout_auto-raja": "भैया, मीटर से चलेगा!",
    "voice_callout_pehelwan": "ज़ोर लगा के, हैया!",
    "voice_callout_yoga-guru": "साँस अंदर, शक्ति बाहर!",
    "voice_callout_news-anchor": "जनता जवाब माँगती है!",
    "voice_callout_cricket-captain": "मैच अभी बाक़ी है, दोस्त!",
    "voice_callout_tech-bro": "आओ, इस दंगल को हिला दें!",
    "voice_callout_dadi-ji": "बेटा, खाना खा के आया है?",
    "voice_callout_bhai-sahab": "गली में मेरा हुक्म चलता है!",
    # Fighter win quotes
    "voice_win_chaiwala": "एक कटिंग और हो जाए, चैंपियन के नाम!",
    "voice_win_auto-raja": "रूट क्लियर, राजा क्लियर!",
    "voice_win_pehelwan": "अखाड़ा जीता, दिल भी जीता!",
    "voice_win_yoga-guru": "शांति मिली। तुम्हें भी मिलेगी, कल सुबह पाँच बजे!",
    "voice_win_news-anchor": "और ये थी आज की सबसे बड़ी ख़बर, मेरी जीत!",
    "voice_win_cricket-captain": "ट्रॉफी गली की, मेहनत मेरी!",
    "voice_win_tech-bro": "वैल्यूएशन ऊपर, दुश्मन नीचे!",
    "voice_win_dadi-ji": "जीत गई दादी! अब सब चाय पियो!",
    "voice_win_bhai-sahab": "बादशाह एक ही होता है!",
    # Hindi announcer lines
    "voice_round_start": "राउंड शुरू! तैयार हो जाओ!",
    "voice_fight": "दंगल शुरू!",
    "voice_ko": "के ओ! ख़त्म!",
    "voice_champion": "शानदार जीत! गली का चैंपियन!",
}

with tempfile.TemporaryDirectory() as tmp:
    for name, text in CLIPS.items():
        aiff = os.path.join(tmp, f"{name}.aiff")
        mp3 = os.path.join(OUT_DIR, f"{name}.mp3")
        subprocess.run(["say", "-v", "Lekha", "-r", "185", "-o", aiff, text], check=True)
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-i", aiff, "-ar", "22050", "-ac", "1", "-b:a", "48k", mp3],
            check=True,
        )
        size_kb = os.path.getsize(mp3) / 1024
        print(f"wrote {name}.mp3 ({size_kb:.1f} KB)")
