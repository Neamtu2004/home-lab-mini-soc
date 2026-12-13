# 🛡️ Home Lab Mini-SOC

<div align="center">

**De la telemetrie Windows și Linux la detecție, threat intelligence și răspuns automat.**

![Platformă](https://img.shields.io/badge/platform-Windows%20%2B%20WSL2-0078D4?logo=windows&logoColor=white)
![SIEM](https://img.shields.io/badge/SIEM-Wazuh-005571)
![SOAR](https://img.shields.io/badge/automation-n8n-EA4B71)
![Reguli custom](https://img.shields.io/badge/Wazuh%20custom%20rules-25-005571)
![Stare](https://img.shields.io/badge/status-lab%20verified-2ea44f)
![Licență](https://img.shields.io/badge/license-not%20specified-lightgrey)

</div>

> Un mini SOC educațional care colectează telemetrie de la endpoint-uri Windows și Linux, analizează evenimente Suricata, îmbogățește alertele cu VirusTotal, notifică prin Telegram și blochează temporar IP-urile sursă pentru alertele de brute force.

## 📚 Cuprins

- [Despre proiect](#-despre-proiect)
- [Arhitectură](#-arhitectură)
- [Funcționalități](#-funcționalități)
- [Reguli custom Wazuh](#-reguli-custom-wazuh)
- [Tehnologii](#-tehnologii)
- [Instalare și utilizare](#-instalare-și-utilizare)
- [Testare](#-testare)
- [Capturi și demo](#-capturi-și-demo)
- [Securitate](#-securitate)
- [Contribuții](#-contribuții)
- [Licență](#-licență)

## 🎯 Despre proiect

Home Lab Mini-SOC leagă monitorizarea endpoint-urilor Windows și Linux de răspunsul automat. Wazuh colectează jurnale Windows, Linux și evenimente Suricata. Pe endpoint-ul Windows, un set de **25 de reguli custom** detectează scenarii de securitate, iar integrarea `custom-n8n` trimite alertele către un webhook autentificat; n8n le deduplichează, le trimite în Telegram și, pentru IP-urile publice, adaugă detalii de reputație de la VirusTotal.

Proiectul a fost construit pentru învățare și testare într-un mediu controlat. Scopul lui este să arate clar cum pot colabora un SIEM, o automatizare SOAR și un serviciu de threat intelligence.

## 🗺️ Arhitectură

```mermaid
flowchart LR
  subgraph EP["Endpoint Windows"]
    AGENT["Wazuh Agent"]
    SURICATA["Suricata IDS<br/>evenimente colectate de agent"]
    FW["Windows Firewall<br/>blocare temporară"]
  end

  LINUX["Endpoint Linux<br/>Wazuh Agent"]

  subgraph STACK["WSL 2 + Docker"]
    WM["Wazuh Manager<br/>reguli și alerte"]
    WH["n8n Webhook<br/>autentificare"]
    DEDUP["Formatare<br/>și deduplicare"]
    CHECK{"IP public?"}
    VT["VirusTotal API v3"]
    TGVT["Telegram<br/>alertă + reputație IP"]
    TG["Telegram<br/>alertă"]
  end

  AGENT -->|"evenimente Windows"| WM
  SURICATA -->|"loguri IDS"| AGENT
  LINUX -->|"jurnale Linux"| WM
  WM -->|"HTTP POST"| WH
  WH --> DEDUP --> CHECK
  CHECK -->|"Da"| VT --> TGVT
  CHECK -->|"Nu: IP privat sau lipsă"| TG
  WM -.->|"Active Response · regula 100100 · 300 s"| FW

```

**Fluxul unei alerte:** eveniment Windows → regulă Wazuh → webhook n8n → deduplicare și verificarea IP-ului → VirusTotal, dacă IP-ul este public → mesaj Telegram.

## ✨ Funcționalități

- **Agenți Windows și Linux:** Wazuh colectează telemetrie de la ambele sisteme de operare.
- **Suricata integrată:** evenimentele IDS de pe Windows sunt colectate de agent și ajung în Wazuh.
- **25 de reguli custom Wazuh:** acoperă scenarii de securitate, inclusiv autentificări eșuate și activitatea task-urilor programate.
- **Detecție brute force:** regula locală Wazuh `100100` corelează 5 autentificări eșuate pentru același cont într-un interval de 180 de secunde.
- **Blocare automată:** Wazuh Active Response folosește Windows Firewall pentru a bloca IP-ul sursă timp de 300 de secunde. Blocarea și expirarea ei au fost verificate în laborator.
- **Notificări clare:** Telegram primește regula, severitatea, detaliile MITRE ATT&CK, agentul, utilizatorul, IP-ul sursă și ora evenimentului.
- **Îmbogățire VirusTotal:** n8n interoghează API-ul VirusTotal v3 pentru IP-uri publice și adaugă statistici de analiză și reputație.
- **Rutare după tipul IP-ului:** IP-urile private, loopback sau lipsă ocolesc VirusTotal și urmează ramura normală de notificare.
- **Reducerea alertelor duplicate:** n8n creează o cheie de deduplicare pe baza alertei și a unei ferestre de 5 minute.
- **Administrare rapidă:** scripturile PowerShell pornesc și opresc stack-urile Wazuh și n8n din WSL, plus Suricata pe Windows.

## 🧩 Reguli custom Wazuh

Setul are **25 de reguli locale**, iar integrarea `custom-n8n` este configurată să le trimită către n8n:

```text
100001
100100
100101
100102
100103
100104
100105
100106
100107
100108
100109
100110
100112
100113
100114
100115
100116
100117
100118
100119
100120
100121
100122
100124
100125
```

Descrierile de mai jos rezumă ce caută regulile configurate; includerea unei reguli în listă nu înseamnă că a fost testată individual.

| ID | Nivel | Scenariu detectat |
| --- | ---: | --- |
| `100001` | 5 | Test SSH: autentificare eșuată de la IP-ul `1.1.1.1` |
| `100100` | 10 | Posibil brute force: 5 autentificări eșuate pentru același cont în 180 de secunde |
| `100101` | 10 | Posibil password spraying: autentificări eșuate pentru conturi diferite în 120 de secunde |
| `100102` | 12 | Un utilizator a fost adăugat în grupul local Administrators |
| `100103` | 10 | A fost creat un cont Windows nou |
| `100104` | 10 | A fost activat un cont Windows dezactivat |
| `100105` | 10 | A fost șters un cont Windows |
| `100106` | 10 | A fost încercată resetarea parolei unui cont Windows |
| `100107` | 10 | A fost încercată schimbarea parolei unui cont Windows |
| `100108` | 10 | A fost modificată politica Windows de auditare |
| `100109` | 10 | A fost instalat un serviciu Windows nou |
| `100110` | 10 | A fost creat un task programat Windows |
| `100112` | 12 | A fost dezactivată protecția în timp real Windows Defender |
| `100113` | 12 | A fost dezactivat Windows Defender Firewall |
| `100114` | 10 | Bloc PowerShell suspect: posibilă obfuscare, descărcare de conținut sau indicator de bypass AMSI |
| `100115` | 12 | A fost detectat acces suspect al unui proces la LSASS |
| `100116` | 5 | Au fost folosite credențiale explicite; necesită analizarea contului, procesului și țintei |
| `100117` | 5 | Autentificare RDP reușită; necesită analizarea contului și sursei |
| `100118` | 5 | Autentificare RDP eșuată; corelează eșecurile repetate pentru posibile încercări de ghicire a parolei |
| `100119` | 10 | Sysmon: linie de comandă PowerShell suspectă |
| `100120` | 8 | Sysmon: a fost modificată o valoare dintr-o cheie Registry Run Windows |
| `100121` | 8 | A fost șters sau modificat un task programat Windows |
| `100122` | 7 | A fost adăugată o regulă Windows Firewall; trebuie verificate programul, porturile, acțiunea și autorul |
| `100124` | 10 | Sysmon: o aplicație Office a pornit un interpretor de comenzi sau scripturi |
| `100125` | 7 | Sysmon: un script sau utilitar a inițiat o conexiune de ieșire către porturi web |

Regulile includ metadate MITRE ATT&CK acolo unde au fost definite. Configurația completă a regulilor rămâne în mediul local și nu este publicată în acest repository.

## 🧰 Tehnologii

| Tehnologie | Utilizare |
| --- | --- |
| [Wazuh](https://wazuh.com/) | SIEM, agenți Windows/Linux, reguli de detecție și Active Response |
| [n8n](https://n8n.io/) | Webhook, transformarea alertelor și automatizare SOAR |
| [VirusTotal API v3](https://docs.virustotal.com/reference/overview) | Reputația IP-urilor publice |
| [Telegram Bot API](https://core.telegram.org/bots/api) | Livrarea notificărilor |
| Docker Compose + WSL 2 | Rularea managerului Wazuh și a n8n |
| Windows PowerShell | Scripturi de pornire și oprire |
| Suricata + Npcap | IDS pe Windows; evenimentele sunt colectate de Wazuh agent |

## 🚀 Instalare și utilizare

### Cerințe

- Windows 10/11, PowerShell și WSL 2.
- Docker Desktop cu integrarea WSL activată.
- Wazuh Docker single-node în `~/wazuh-docker/single-node`.
- n8n în `~/n8n-soar`, conectat la rețeaua Docker folosită de Wazuh.
- Wazuh agent instalat și conectat pe endpoint-urile Windows și Linux.
- Suricata și Npcap instalate în Windows.
- Credențiale configurate local pentru Telegram, VirusTotal și autentificarea webhook-ului.

### Pornire

Deschide PowerShell în folderul repository-ului și pornește stack-ul:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$PWD/Start-HomeLabMiniSOC.ps1"
```

Windows poate cere confirmare UAC pentru pornirea Suricata.

### Oprire

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$PWD/Stop-HomeLabMiniSOC.ps1"
```

Scriptul de oprire păstrează containerele și volumele Docker. Nu folosi `docker compose down -v` dacă vrei să păstrezi datele n8n și ale laboratorului.

### Configurații care trebuie completate local

Acest repository conține documentația și scripturile de administrare. Configurațiile Wazuh, workflow-ul n8n și credențialele sunt păstrate separat în mediul de laborator și **nu sunt incluse**.

Pentru a recrea proiectul, configurează local integrarea Wazuh `custom-n8n`, webhook-ul n8n, nodurile Telegram și VirusTotal și Active Response. Nu copia valori secrete din capturi sau fișiere în GitHub.

### În afara scopului

FIM nu este prezentat ca funcționalitate verificată. Simulările Atomic Red Team, Discord, MISP și scanarea Microsoft Defender sunt în afara scopului proiectului.

## 🧪 Testare

- Testează workflow-ul n8n cu un payload mock care conține IP-ul public `8.8.8.8` pentru a verifica ramura VirusTotal.
- Folosește un utilizator de test și evenimente controlate în rețeaua proprie pentru a verifica regula `100100`.
- Confirmă în Wazuh alerta, în n8n execuția workflow-ului și în Telegram mesajul primit.
- Confirmă în Windows Firewall blocarea IP-ului sursă și expirarea ei după 300 de secunde.
- Nu testa blocarea pe IP-ul propriu sau pe sisteme din afara laboratorului.

## 📸 Capturi și demo

<!-- Adaugă capturi anonimizate în docs/images/ și activează imaginile de mai jos când sunt pregătite. -->
<!-- ![Workflow-ul n8n](docs/images/n8n-workflow.png) -->
<!-- ![Alertă Telegram cu rezultate VirusTotal](docs/images/telegram-alert.png) -->
<!-- Înregistrare demo: docs/media/home-lab-mini-soc-demo.gif -->

## 🔐 Securitate

- Ține tokenul Telegram, cheia VirusTotal și valoarea Header Auth în Credentials sau într-un manager de secrete.
- Nu publica exporturi n8n cu URL-uri webhook reale, date de execuție sau referințe interne.
- Nu publica `ossec.conf`, backup-uri, jurnale, fișiere `.wfw`, capturi de trafic sau adrese IP private.
- Verifică fiecare commit înainte de push. `.gitignore` ajută, dar nu detectează orice secret.
- Scriptul de pornire are valori specifice calculatorului original, inclusiv identificatorul interfeței Npcap. Adaptează-l înainte să îl folosești pe alt sistem.
- Active Response poate întrerupe conexiuni; proiectul este pentru laborator, nu pentru deployment direct în producție.

## 🤝 Contribuții

Ideile și îmbunătățirile sunt binevenite. Deschide un Issue pentru o sugestie sau un Pull Request cu modificarea propusă. Nu include secrete, date reale de securitate sau informații private despre rețea.

## 📄 Licență

Repository-ul nu declară momentan o licență. Până la adăugarea uneia, reutilizarea și redistribuirea codului nu sunt acordate explicit.

---

<div align="center">

**Construit și testat într-un home lab — pentru învățare practică în securitate cibernetică.**

</div>
