# Pangloss

[English](README.md) · [Português](README.pt.md) · **Deutsch**

Eine künstliche Intelligenz, die auf Ihrem eigenen Windows-Computer läuft. Ein einziges Installationsprogramm, kein Abo, keine Administratorrechte.

Pangloss verbindet kostenlose, fertige Programme ([Open WebUI](https://github.com/open-webui/open-webui), [Ollama](https://github.com/ollama/ollama), [Playwright MCP](https://github.com/microsoft/playwright-mcp) und [Windows-MCP](https://github.com/CursorTouch/Windows-MCP)) und richtet alles für Sie ein. Sie wählen ein Modell, legen fest, was die KI verwenden darf, und können loslegen.

> **Noch ganz am Anfang.** Bisher wurde Pangloss nur auf zwei Computern getestet. Wenn bei Ihnen etwas nicht klappt, [melden Sie es bitte hier](https://github.com/rubentrancoso/pangloss/issues).

**Fragen, Ideen oder etwas zu zeigen?** [Zur Community](https://github.com/rubentrancoso/pangloss/discussions). Sie können auf Deutsch, Englisch oder Portugiesisch schreiben.

## Installieren

Sie brauchen Windows 10 (1809) oder 11 mit 64 Bit, einen Intel- oder AMD-Prozessor, mindestens 8 GB Arbeitsspeicher und etwa 14 GB freien Speicherplatz, dazu die Größe des Modells.

1. Laden Sie `PanglossSetup.exe` von der [Release-Seite](https://github.com/rubentrancoso/pangloss/releases) herunter.
2. Öffnen Sie die Datei. Wahrscheinlich zeigt Windows eine Warnung; mehr dazu weiter unten.
3. Wählen Sie das Modell. Das Installationsprogramm schlägt bereits eines für Ihren Computer vor.
4. Warten Sie. Es werden mehrere GB heruntergeladen. Bricht die Internetverbindung ab, klicken Sie auf **Erneut versuchen**; es geht dort weiter, wo es aufgehört hat.
5. Klicken Sie auf **Funktionen wählen**, markieren Sie, was die KI verwenden darf, und speichern Sie. Der Chat öffnet sich und bittet Sie, einen Benutzer anzulegen, den es nur auf Ihrem Computer gibt.

### „Der Computer wurde durch Windows geschützt“

Windows zeigt diesen blauen Bildschirm, weil das Installationsprogramm keine digitale Signatur hat; dafür braucht man ein kostenpflichtiges Zertifikat. Er bedeutet, dass Windows den Herausgeber nicht kennt, nicht, dass ein Virus gefunden wurde.

Um fortzufahren, klicken Sie auf **Weitere Informationen** und dann auf **Trotzdem ausführen**. Tun Sie das nur, wenn Sie die Datei von der Release-Seite dieses Repositorys heruntergeladen haben.

Ob die Datei das Original ist, prüfen Sie mit diesem Befehl in PowerShell. Vergleichen Sie das Ergebnis mit dem SHA256-Wert auf der Release-Seite:

```powershell
Get-FileHash .\PanglossSetup.exe
```

## Modelle

| Modell | Download | Arbeitsspeicher | Quantisiert | Wofür |
|---|---:|---:|---|---|
| Qwen 3.5 0.8B | 1,3 GB | 8 GB | 8 Bit | Von Alibaba (China). Das kleinste. Zum Ausprobieren oder Chatten; schwach bei den Funktionen. |
| Qwen 3.5 2B | 2,7 GB | 8 GB | 8 Bit | Von Alibaba (China). Für einfache Computer. Gespräche und kurze Texte. |
| Qwen 3.5 4B | 3,4 GB | 12 GB | 4 Bit | Von Alibaba (China). Für normale Computer ohne starke Grafikkarte. |
| Gemma 4 E2B | 4,3 GB | 12 GB | 4 Bit | Von Google. Leicht, für normale Computer. |
| Gemma 4 E4B | 6,1 GB | 16 GB | 4 Bit | Von Google. Leistungsfähiger als E2B; besser mit einer Grafikkarte mit 8 GB. |
| Qwen 3.5 9B | 6,6 GB | 16 GB | 4 Bit | Von Alibaba (China). Ein guter Mittelweg mit einer Grafikkarte mit 8 GB. |
| MiMo V2.6 9B | 6,6 GB | 16 GB | 4 Bit | Von Xiaomi (China). Für Programmierung und Aufgaben in mehreren Schritten; besser mit einer Grafikkarte mit 8 GB. |
| Gemma 4 12B | 7,2 GB | 16 GB | 4 Bit | Von Google. Ein guter Mittelweg; schneller mit einer Grafikkarte mit 12 GB. |
| GPT-OSS 20B | 13,8 GB | 24 GB | 4 Bit | Von OpenAI. Stark; schneller mit einer Grafikkarte mit 16 GB. |
| Gemma 4 26B | 15,6 GB | 32 GB | 4 Bit | Von Google. Stark; weniger auf die Grafikkarte angewiesen. |
| Qwen 3.8 27B | 17,8 GB | 32 GB | 4 Bit | Von Alibaba (China). Stark. Braucht für gutes Tempo eine Grafikkarte mit 24 GB. |
| Gemma 4 31B | 18,9 GB | 32 GB | 4 Bit | Von Google. Stark. Braucht für gutes Tempo eine Grafikkarte mit 24 GB. |
| GLM 4.7 Flash | 19,0 GB | 32 GB | 4 Bit | Von Z.ai (China). Stark beim Programmieren; weniger auf die Grafikkarte angewiesen. Nur Text: liest keine Bilder. |
| Muse Glimmer 1.5 30B | 19,2 GB | 32 GB | 4 Bit | Von Meta. Stark. Braucht für gutes Tempo eine Grafikkarte mit 24 GB. |
| Qwen 4 35B | 37,0 GB | 48 GB | 4 Bit | Von Alibaba (China). Sehr leistungsfähig; weniger auf die Grafikkarte angewiesen. |
| Mistral 5 Nano 95B | 53,0 GB | 64 GB | 4 Bit | Von Mistral (Frankreich), Vorabversion. Sehr leistungsfähig. Nur Text. Die Lizenz enthält Bedingungen für sehr große Unternehmen. |
| GPT-OSS 120B | 65,4 GB | 96 GB | 4 Bit | Von OpenAI. Sehr leistungsfähig; weniger auf die Grafikkarte angewiesen. Nur Text: liest keine Bilder. |
| Qwen 3.5 122B | 81,4 GB | 128 GB | 4 Bit | Von Alibaba (China). Sehr leistungsfähig. Für Computer mit 128 GB Arbeitsspeicher oder einer Grafikkarte mit 96 GB. |
| Nemotron 3.5 Super | 90,2 GB | 128 GB | 4 Bit | Von NVIDIA. Sehr leistungsfähig; für lange Aufgaben gemacht. Besser mit einer großen Grafikkarte. |
| Qwen 3.8 Flash Next | 120,1 GB | 160 GB | 4 Bit | Von Alibaba (China), Vorabversion. Das größte der Liste. Die Lizenz enthält Bedingungen für sehr große Unternehmen. |

Die Angabe zum Arbeitsspeicher ist eine Empfehlung, keine Messung. Das Installationsprogramm zeigt, wie gut jedes Modell auf Ihrem Computer laufen dürfte. Ein quantisiertes Modell ist komprimiert und braucht weniger Speicher, bei etwas geringerer Qualität.

Die Liste beginnt mit den Modellen, die zu Ihrem Computer passen. Die ersten beiden Filter darüber, einer für den Arbeitsspeicher (RAM) und einer für den Speicher der Grafikkarte (VRAM), zeigen die Modelle für eine andere Größe oder alle. Die größten sind für Computer ab 96 GB Arbeitsspeicher gedacht. Das Zeichen neben jedem Modell sagt, ob es schon auf Ihrem Computer ist (✓) oder noch heruntergeladen werden muss (☁), und der dritte Filter zeigt nur die eine oder nur die andere Gruppe.

### Abliterierte Modelle

Ein *abliteriertes* Modell ist ein vorhandenes Modell, das jemand anderes so geändert hat, dass es keine Anfragen ablehnt. Die Schaltfläche **Abliteriert** neben den Filtern zeigt stattdessen diese Versionen; ein weiterer Klick führt zurück.

| Modell | Download | Arbeitsspeicher | Quantisiert | Geändert von |
|---|---:|---:|---|---|
| Qwen 3.5 0.8B abliterated | 1,0 GB | 8 GB | 8 Bit | huihui_ai |
| Qwen 3.5 2B abliterated | 2,7 GB | 8 GB | 8 Bit | huihui_ai |
| Qwen 3.5 4B abliterated | 3,3 GB | 12 GB | 4 Bit | huihui_ai |
| Gemma 4 E2B abliterated | 4,4 GB | 12 GB | 4 Bit | huihui_ai |
| Gemma 4 E4B abliterated | 6,3 GB | 16 GB | 4 Bit | huihui_ai |
| Qwen 3.5 9B abliterated | 6,6 GB | 16 GB | 4 Bit | huihui_ai |
| Gemma 4 12B abliterated | 7,6 GB | 16 GB | 4 Bit | huihui_ai |
| GPT-OSS 20B abliterated | 13,8 GB | 24 GB | 4 Bit | huihui_ai |
| Qwen 3.8 27B abliterated | 17,7 GB | 32 GB | 4 Bit | huihui_ai |
| Gemma 4 26B abliterated | 18,0 GB | 32 GB | 4 Bit | huihui_ai |
| GLM 4.7 Flash abliterated | 18,8 GB | 32 GB | 4 Bit | huihui_ai |
| Gemma 4 31B abliterated | 19,9 GB | 32 GB | 4 Bit | huihui_ai |
| Muse Glimmer 1.5 30B abliterated | 21,1 GB | 32 GB | 4 Bit | robit |
| Qwen 4 35B abliterated | 36,1 GB | 48 GB | 4 Bit | huihui_ai |
| Qwen 3.5 122B abliterated | 81,4 GB | 128 GB | 4 Bit | huihui_ai |
| GPT-OSS 120B abliterated | 87,9 GB | 128 GB | 4 Bit | huihui_ai |

Sie haben keinen Schutzfilter: Sie können mit falschen, beleidigenden oder gefährlichen Inhalten antworten, und die Änderung kann die Antworten verschlechtern. Sie stammen nicht von den Firmen hinter den Originalmodellen und sind von ihnen nicht freigegeben; die Nutzung liegt in Ihrer Verantwortung. Pangloss schlägt nie eines davon vor und lädt es nur herunter, wenn Sie es auswählen. Die KI fragt weiterhin um Erlaubnis für Terminal, Dateien und Programme, wie bei jedem anderen Modell.

### Schnell oder gründlich

Kann das Modell vor der Antwort nachdenken, erscheint es in der Modellliste des Chats mit mehreren Modi. Keiner davon lädt etwas zusätzlich herunter:

- **Schnell** antwortet sofort, mit wenig oder ohne Nachdenken.
- **Gründlich** denkt vor der Antwort nach. Das dauert länger und hilft bei schwierigen Aufgaben.
- **Normal** erscheint nur bei Modellen, deren Denkaufwand sich einstellen lässt.

## Funktionen

Anfangs ist alles ausgeschaltet. Sie schalten nur ein, was Sie möchten, und können es später über das Symbol neben der Uhr ändern.

| Funktion | Was sie macht | Was Sie tun müssen | Fragt im Chat um Erlaubnis? |
|---|---|---|---|
| Internetsuche | Sucht mit mehreren öffentlichen Suchmaschinen (Yahoo, Yandex, DuckDuckGo und andere) und liest die Seiten | Nichts | Nein |
| Browser | Öffnet und bedient Websites in einem eigenen Fenster, ohne Ihre Konten | Nichts (nutzt Ihr Chrome oder Edge) | Nein |
| Dateien | Liest, erstellt, ändert und löscht Dateien in allen Ordnern, auf die Sie Zugriff haben | Nichts | Ja |
| Google Drive | Arbeitet in Ihrem Google-Drive-Ordner | [Google Drive für den Desktop](https://www.google.com/drive/download/) installiert haben | Ja |
| Gmail | Liest E-Mails, schreibt Entwürfe und sendet sie auf Ihre Anweisung | Ein Google-App-Passwort einfügen | Nur zum Senden |
| Terminal und Windows-Steuerung | Führt Befehle aus und bedient Programme | Die Warnung bestätigen | Ja |

Die Erlaubnis wird in jedem Chat beim ersten Mal abgefragt und gilt bis zu dessen Ende.

**Bevor Sie Funktionen einschalten:**

- **Dateien** und **Terminal** erreichen alles, worauf Sie selbst am Computer Zugriff haben, und können Dinge löschen. KI macht Fehler: Sichern Sie, was Ihnen wichtig ist.
- Das Modell läuft auf Ihrem Computer, und Ihre Chats bleiben dort. **Internetsuche**, **Browser**, **Gmail** und **Google Drive** nutzen das Internet; was Sie darüber suchen, öffnen, senden oder speichern, verlässt Ihren Computer.
- Google-Dokumente, -Tabellen und -Präsentationen sind im Drive-Ordner nur Verknüpfungen, die die KI nicht lesen kann. PDF-, Word-, Excel- und Textdateien funktionieren.

### Sprache (experimentell)

Sprechen statt tippen geht bereits: Das Mikrofon im Chat verwendet Whisper, das viele Sprachen abdeckt. Der Tab **Sprache (experimentell)** im Bedienfeld bietet eine weitere Möglichkeit, [TinyASR](https://github.com/dkaraush/tinyasr), die für Telegram entwickelte Erkennung. Sie kreuzen Ihre Sprachen an, und nur diese werden heruntergeladen.

Experimentell ist sie, weil sie nicht alle Sprachen erkennt (48 stehen zur Auswahl) und in Pangloss noch wenig getestet ist. Sprechen Sie pro Aufnahme eine Sprache: Sie können mehrere ankreuzen und zwischen zwei Aufnahmen wechseln; wechseln Sie mittendrin, geht ein Teil verloren oder wird falsch erkannt. Sie ist zunächst ausgeschaltet. Nach dem Ausschalten gilt wieder die normale Erkennung. In beiden Fällen verlässt Ihre Stimme den Computer nicht.

## Aktualisieren

Das Symbol neben der Uhr fragt bei GitHub nach, ob es eine neue Version gibt: beim Start, beim Öffnen des Chats oder seines Menüs, wenn der Computer aufwacht und alle 5 Minuten. Das Menü zeigt, wann zuletzt gefragt wurde und in wie vielen Minuten es wieder so weit ist. Sofort fragen Sie über **Nach Updates suchen** in seinem Menü. Ihre Daten werden dabei nicht übertragen. Gibt es eine, meldet es sich: Stimmen Sie zu, dann lädt Pangloss sie herunter, prüft die Datei und aktualisiert sich. Vor dem Start können Sie das Modell wechseln und sehen, wie schnell jedes auf Ihrem Computer voraussichtlich läuft. Gespräche und Einstellungen bleiben, wie sie sind, und kein Modell wird gelöscht. Ist der Chat offen, schließt sich sein Fenster und öffnet sich am Ende wieder. Geht unterwegs etwas schief, kommt die vorherige Version zurück.

Version 0.1.0 kann das noch nicht. Laden Sie dafür das neue Installationsprogramm herunter und installieren Sie in denselben Ordner.

## Deinstallieren

Öffnen Sie `uninstall.exe` im Installationsordner oder gehen Sie in Windows zu Einstellungen > Apps. Programme, Modelle und Verknüpfungen werden entfernt, danach wird auf Reste geprüft. Ihre Einstellungen und Chats bleiben erhalten, falls Sie zurückkommen, außer Sie wählen, dass auch sie gelöscht werden.

## Sprache

Installationsprogramm, Bedienfeld und Meldungen gibt es auf Deutsch, Englisch und Portugiesisch. Die Sprache richtet sich zunächst nach Windows und lässt sich oben im Installationsprogramm ändern.

## Selbst erstellen

Das Installationsprogramm entsteht in wenigen Sekunden mit dem Compiler, der bei Windows dabei ist:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File empacotador\gerar-instalador.ps1
```

Das Ergebnis liegt in `saida\PanglossSetup.exe`. Die Kommentare im Code und die [Wartungshinweise](DESENVOLVIMENTO.md) sind auf Portugiesisch.

## Der Name

*Pangloss* kommt aus dem Griechischen und bedeutet „alle Sprachen“. So heißt auch der Lehrer in Voltaires *Candide*, der für alles eine Erklärung hat, selbst wenn er falschliegt. Eine gute Erinnerung für alle, die eine KI benutzen.

## Wenn etwas nicht klappt

Klicken Sie mit der rechten Maustaste auf das Symbol neben der Uhr und wählen Sie **Diagnose senden**. Pangloss sammelt Angaben zum Computer, zur Grafikkarte und zum letzten Start und öffnet eine E-Mail, die schon an den Entwickler adressiert ist. Nichts wird von selbst gesendet: Sie lesen den Text, löschen, was Sie möchten, und klicken erst dann auf Senden. Gespräche und Passwörter sind nicht enthalten.

**Pangloss verbessern helfen.** Im Installationsprogramm und im Fenster **Funktionen wählen** gibt es dafür ein Kästchen, das zunächst nicht angekreuzt ist. Mit Häkchen sendet Pangloss die Geschwindigkeitsmessung an die öffentliche Tabelle, mit dem Land nur, wenn es sicher ist, nie mit der Stadt und mit einem Code, durch den jeder Computer nur einmal erscheint, und die Diagnose nur an den Entwickler, höchstens einmal am Tag oder wenn sich Version, Modell oder Kontext ändern. Gespräche, Passwörter und Dateinamen werden nie gesendet. Zum Beenden entfernen Sie das Häkchen.

Dasselbe Menü und das Fenster mit den Funktionen zeigen, ob die Grafikkarte benutzt wird.

**Langsame Antworten?** Pangloss misst das Modell am Ende der Installation und behält die schnellste Art, es auf Ihrem Computer auszuführen. Wenn Sie den Grafiktreiber aktualisiert, das Notebook ans Stromnetz angeschlossen oder Programme beendet haben, die die Karte belegten, wählen Sie **Erneut optimieren** im selben Menü. Das dauert einige Minuten, und der Chat ist währenddessen nicht verfügbar.

**Wie schnell ist es?** Wählen Sie **Leistung anzeigen** im selben Menü. Dort sehen Sie die Tokens pro Sekunde und die Bauteile Ihres Computers, können erneut messen und das Bild kopieren. **Teilen** zeigt diese Werte und schickt sie mit einem Klick auf Senden direkt an die öffentliche Tabelle; Sie brauchen kein Konto. Land und Stadt sind freiwillig: Pangloss trägt sie, wenn möglich, aus dem Windows-Standort ein, und Ihre genaue Position verlässt den Computer nie. Die Tabelle mit den [Geschwindigkeitsergebnissen](SPEED-RESULTS.md) wird einmal am Tag aktualisiert.

## Kontakt

Entwickelt von Ruben Trancoso. Wenn Sie KI in Ihrem Unternehmen installieren möchten, [schreiben Sie mir auf LinkedIn](https://www.linkedin.com/in/rubentrancoso/).

## Lizenz

[MIT](LICENSE). Die Programme und Modelle, die das Installationsprogramm herunterlädt, haben eigene Lizenzen: siehe [THIRD-PARTY.md](THIRD-PARTY.md).
