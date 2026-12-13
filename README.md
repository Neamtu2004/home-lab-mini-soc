# Home Lab Mini-SOC

Home lab pentru învățare și testare: Wazuh colectează și analizează evenimente, n8n automatizează răspunsul, iar Telegram trimite notificări.

## Arhitectură

```text
Windows endpoint (Wazuh agent)
          │ evenimente de securitate
          ▼
Wazuh manager (Docker în WSL)
   ├─ reguli locale, inclusiv detecția brute force
   ├─ Active Response: blocare temporară prin Windows Firewall
   └─ integrarea custom-n8n trimite alerta prin HTTP POST
          ▼
n8n (Docker în WSL)
   ├─ webhook autentificat
   ├─ formatarea alertei și deduplicare
   ├─ verificare VirusTotal pentru IP-uri publice
   └─ ramificație pentru alertele fără IP public
          ▼
Telegram

Suricata rulează separat pe Windows ca senzor de rețea.
```

Fluxul principal este **Wazuh → n8n → Telegram**. Pentru alertele cu IP public, n8n interoghează VirusTotal API v3 și include rezultatele în mesaj. IP-urile private și loopback nu sunt trimise la VirusTotal. Active Response este configurat să blocheze IP-ul sursă prin Windows Firewall timp de 300 de secunde; în laborator, blocarea și expirarea ei au fost verificate.

## Componente

| Componentă | Rol |
| --- | --- |
| Wazuh agent și manager | Colectare de evenimente Windows și evaluarea regulilor |
| Wazuh Active Response | Blocarea temporară a IP-ului pentru alerta de brute force |
| n8n | Webhook, transformarea alertei, deduplicare și ramificarea după IP |
| VirusTotal | Îmbogățirea alertelor care conțin un IP public |
| Telegram | Livrarea notificărilor |
| Suricata | Senzor IDS pentru traficul de rețea |
| PowerShell | Scripturi locale pentru pornirea și oprirea mediului |

Scanarea Microsoft Defender nu face parte din proiect.

## Structura acestui repository

- `Start-HomeLabMiniSOC.ps1` — pornește Docker Desktop, stack-urile Wazuh și n8n din WSL și Suricata.
- `Stop-HomeLabMiniSOC.ps1` — oprește containerele și Suricata fără să șteargă volumele Docker.
- `.gitignore` — exclude loguri, backup-uri, configurații locale și materiale fără legătură cu acest proiect.

Configurațiile Wazuh și workflow-ul n8n sunt instalate separat pe calculator și nu sunt incluse aici. Nu publica exporturi sau copii de configurare înainte să elimini tokenuri, chei API, URL-uri private și date despre rețeaua locală.

## Cerințe pentru mediul original

- Windows 10/11 cu PowerShell și WSL 2.
- O distribuție Linux în WSL cu Docker disponibil prin Docker Desktop.
- Wazuh Docker single-node în `~/wazuh-docker/single-node`.
- n8n în `~/n8n-soar`, conectat la rețeaua Docker folosită de Wazuh.
- Wazuh agent pe endpoint-ul Windows.
- Suricata și Npcap instalate în Windows.
- Credențiale configurate local pentru Telegram, VirusTotal și autentificarea webhook-ului Wazuh–n8n.

Lansatorul folosește căile locale implicite `C:\Program Files\Suricata` și folderele WSL de mai sus. Înainte de utilizare pe alt calculator, verifică valorile din partea de sus a `Start-HomeLabMiniSOC.ps1`, în special calea Suricata și identificatorul interfeței de rețea Npcap (`$suricataInterface`). Acesta este specific calculatorului pe care a fost creat scriptul.

## Pornirea și oprirea laboratorului

Deschide PowerShell în folderul repository-ului:

```powershell
Set-Location "$HOME\OneDrive\Documents\ChatGPT\soc"
```

Pornește mediul:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Start-HomeLabMiniSOC.ps1
```

Windows poate cere confirmare UAC pentru pornirea Suricata. Oprește mediul cu:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Stop-HomeLabMiniSOC.ps1
```

Oprirea păstrează containerele și volumele Docker. Nu folosi `docker compose down -v` dacă vrei să păstrezi datele n8n și ale laboratorului.

## Configurare logică

1. Configurează Wazuh agentul să colecteze jurnalele relevante din Windows Security.
2. Configurează regulile locale Wazuh și testează-le cu evenimente controlate în laborator.
3. Configurează integrarea Wazuh `custom-n8n` cu URL-ul de producție al webhook-ului și aceeași cheie secretă folosită la autentificarea webhook-ului.
4. În n8n, păstrează tokenurile în **Credentials**, nu în expresii sau fișiere exportate.
5. Configurează workflow-ul să formeze o cheie de deduplicare și să nu trimită din nou alerte repetate în intervalul ales.
6. Pentru IP-uri publice, folosește VirusTotal API v3 și adaugă statisticile în mesajul Telegram. IP-urile private/loopback trebuie să evite interogarea VirusTotal.
7. Configurează Active Response Wazuh pentru Windows Firewall și verifică în laborator atât blocarea, cât și eliminarea blocării după 300 de secunde.

## Testare sigură

- Folosește un endpoint și conturi de test în rețeaua proprie.
- Pentru testarea nodului VirusTotal, folosește un payload mock cu un IP public cunoscut, de exemplu `8.8.8.8`; nu crea trafic de atac către sisteme externe.
- Verifică execuția în n8n, alerta în Wazuh și mesajul în Telegram.
- Pentru Active Response, confirmă regula Windows Firewall și verifică faptul că expiră după 300 de secunde.
- Nu testa blocarea pe IP-ul propriu sau pe un IP de care depinde conexiunea ta.

## Secrete și confidențialitate

Nu adăuga în GitHub:

- tokenul botului Telegram sau Chat ID-uri personale;
- cheia API VirusTotal;
- valoarea Header Auth / `api_key` folosită între Wazuh și n8n;
- exporturi n8n care conțin URL-uri webhook reale, identificatori interni ori date de execuție;
- `ossec.conf`, backup-uri, jurnale Windows/Suricata, fișiere `.wfw`, capturi de trafic sau adrese IP private;
- identificatori de interfață, nume de utilizator sau alte detalii locale fără să le anonimizezi.

Fișierul `.gitignore` exclude materialele locale cunoscute, dar nu detectează orice secret. Verifică manual lista fișierelor și conținutul staged înainte de fiecare commit. Dacă un secret ajunge într-un repository public, ștergerea commitului nu îl invalidează: rotește cheia sau tokenul.

## Publicare pe GitHub

Începe cu un repository **Private**; îl poți face public după ce ai verificat conținutul.

### 1. Creează repository-ul

Pe GitHub, apasă **New repository**, alege un nume precum `home-lab-mini-soc` și selectează **Private**. Nu bifa adăugarea automată de README, `.gitignore` sau licență; folderul local le conține deja și este inițializat cu Git.

### 2. Verifică Git și fișierele

În PowerShell, din folderul proiectului:

```powershell
git --version
git status --short --branch
```

Adaugă numai fișierele proiectului care sunt pregătite pentru publicare:

```powershell
git add README.md .gitignore Start-HomeLabMiniSOC.ps1 Stop-HomeLabMiniSOC.ps1
git diff --cached --name-only
git diff --cached --check
git diff --cached
```

Oprește-te și scoate orice fișier care conține date private sau secrete. Lista staged trebuie să conțină doar README-ul, `.gitignore` și cele două scripturi PowerShell.

### 3. Creează primul commit

```powershell
git branch -M main
git commit -m "Add Home Lab Mini-SOC documentation and launchers"
```

### 4. Leagă repository-ul GitHub și publică

Înlocuiește `<USERNAME>` cu numele tău GitHub:

```powershell
git remote add origin https://github.com/<USERNAME>/home-lab-mini-soc.git
git push -u origin main
```

GitHub îți va cere autentificare prin browser sau credential manager. Nu pune un Personal Access Token în comanda remote sau în fișiere.

La următoarele modificări:

```powershell
git status
git add README.md .gitignore Start-HomeLabMiniSOC.ps1 Stop-HomeLabMiniSOC.ps1
git diff --cached
git commit -m "Describe the change"
git push
```

## Limitări

Acesta este un proiect educațional, single-node, configurat pentru un anumit laborator. Lansatoarele nu instalează automat Wazuh, n8n, Suricata sau credențialele lor. Adaptează căile și interfața de rețea înainte să le folosești pe alt sistem. Active Response poate întrerupe conexiuni; testează-l numai într-un mediu controlat.
