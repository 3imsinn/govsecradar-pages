# Öffentliche Nachrichtenseite auf Hetzner

Ziel ist der bestehende Nginx mit TLS auf dem Server. Die statische Startseite und ihr stündlicher Feed verwenden denselben Build wie GitHub Pages. Die persönliche Cloud-Anwendung wird separat bereitgestellt. Der Staging-Port 18080 gehört nicht auf den öffentlichen vHost.

## Betrieb hinter einem Hetzner Load Balancer

Für einen neuen gemeinsamen Eingang mit vorhandener Nginx-Zertifikatsverwaltung: LB und Server demselben privaten Hetzner-Netz zuordnen, die private Server-IP als Target wählen und TCP 443 → 443 sowie TCP 80 → 80 konfigurieren. Nginx beendet TLS und wählt die Website anhand des Hostnamens aus. TCP-Healthchecks auf den Zielports prüfen die Erreichbarkeit; die HTTPS-Prüfungen weiter unten testen zusätzlich Zertifikat, Inhalt und Redirect. Ohne abgestimmte Nginx-Konfiguration das PROXY-Protokoll ausgeschaltet lassen; Nginx sieht dann den LB als Verbindungsquelle. Vor Aktivierung von IP-basierten Limits oder Audit-Logs die Weitergabe der Client-IP einrichten und testen.

Bei einem bestehenden gemeinsamen LB zuerst Protokoll, Zielports, Targets und PROXY-Protokoll des bestehenden 443-Service prüfen. Wenn HTTPS bereits am LB endet, diesen Service beibehalten, dort das Zertifikat für beide Namen hinzufügen und Nginx für den privaten HTTP-Zielport konfigurieren. Die mitgelieferte TCP/Nginx-TLS-Vorlage gilt für TLS am Nginx. Bei mehreren Targets muss jedes für beide Domainnamen eingerichtet sein, bevor DNS auf den LB zeigt.

Für den Vorabtest weiter unten PUBLIC_IP auf die öffentliche LB-Adresse setzen. Ebenso A/AAAA auf die getesteten LB-Adressen setzen. PUBLIC_SSH_HOST bleibt der direkte Deployment-Zugang zum Server. Andere Domains können unabhängig umziehen.

## Einrichtung

1. Der Publish-Job erstellt /srv/www/govsecradar/releases selbst, sofern der Deploy-Benutzer die erforderlichen Rechte hat. Er serialisiert Veröffentlichungen, vergleicht den Inhalt und wechselt current nur bei einer Änderung. Ein manueller Workflow-Lauf ermittelt zusätzlich die Herkunft der gemeinsamen Edge-Konfiguration. Der Zielname für die gemeinsame Infrastruktur ist klangklubben. Änderungen an Compose, Zertifikatserneuerung und vHosts gehören in das zuständige Infrastruktur-Repository; die folgenden Hinweise beschreiben dessen Anforderungen. Bei Nginx in Docker das gesamte Verzeichnis dort unter demselben Pfad read-only einbinden, damit der Wechsel von current sichtbar ist. Hat Nginx mehrere Replikate, muss jede denselben Webroot sehen.
2. In GitHub unter Settings → Environments → hetzner-public die Variablen PUBLIC_SSH_HOST (direkter SSH-Hostname oder IP des Servers) und PUBLIC_SSH_USER sowie die Secrets PUBLIC_SSH_KEY und PUBLIC_KNOWN_HOSTS setzen. Den SSH-Hostschlüssel über den vorhandenen vertrauenswürdigen Zugang bestätigen. Repository-Variable HETZNER_PUBLIC_ENABLED auf true setzen. Nach Merge den Workflow GovSecRadar Pages auf main starten. Der Job publish-hetzner muss erfolgreich sein. Auf dem Host current/index.html und current/api/feed.json prüfen.
3. Über den bestehenden Zertifikatsdienst ein automatisch erneuerbares Zertifikat mit beiden Namen govsecradar.de und www.govsecradar.de ausstellen. Für den Umzug vor dem DNS-Wechsel DNS-01 mit dem verwendeten DNS-Anbieter nutzen. Die Challenge läuft über TXT-Einträge unter _acme-challenge, die bisherigen Webziele können aktiv bleiben. Bei einem anderen Zertifikatspfad oder Zertifikatsclient die beiden Pfade in der Vorlage entsprechend ändern. Den bestehenden Renewal-/Reload-Mechanismus übernehmen und prüfen.
4. deploy/nginx/govsecradar.conf in die bestehende Nginx-Konfiguration aufnehmen. Listen-Adressen, TLS-Vorgaben und ggf. Docker-Mounts mit dem bestehenden Klangklubben-vHost abgleichen. Nur bei erfolgreichem nginx -t neu laden. Vor dem DNS-Wechsel mit der öffentlichen IP testen:

```sh
curl --resolve "govsecradar.de:443:$PUBLIC_IP" -fsS https://govsecradar.de/ -o /dev/null
curl --resolve "govsecradar.de:443:$PUBLIC_IP" -fsS https://govsecradar.de/api/feed.json | python3 -m json.tool > /dev/null
curl --resolve "www.govsecradar.de:443:$PUBLIC_IP" -sSI https://www.govsecradar.de/
```

Der letzte Aufruf muss mit gültigem Zertifikat auf https://govsecradar.de/ weiterleiten. Jeden später im DNS veröffentlichten IPv4- und IPv6-Endpunkt prüfen, bei IPv6 die Adresse in --resolve in eckige Klammern setzen.

5. Bisherige DNS-Werte und TTL festhalten. A der Hauptdomain auf die getestete IPv4 setzen, vorhandenen AAAA auf die getestete IPv6 setzen oder bei IPv4-only entfernen. www als CNAME auf govsecradar.de. MX und Mail-TXT-Einträge bleiben beim bestehenden Maildienst. Die gewohnte Website und ihren Feed nach Ablauf der TTL über beide Namen prüfen. Die bestehende Pages-Veröffentlichung während des Umzugs weiterführen. Bei Problemen die zuvor gesicherten DNS-Werte wiederherstellen.
6. Bei einer fehlerhaften Inhaltsversion zunächst HETZNER_PUBLIC_ENABLED deaktivieren und laufende Publikation abwarten. current per temporärem Symlink und mv -Tf auf ein geprüftes Vorgängerverzeichnis in releases umstellen. Die Pipeline behält frühere Versionen für mindestens zwei Tage.
