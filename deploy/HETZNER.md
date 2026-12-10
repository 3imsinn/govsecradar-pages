# Öffentliche Nachrichtenseite auf Hetzner

Ziel ist der bestehende Nginx mit TLS auf dem Server. Die statische Startseite und ihr stündlicher Feed verwenden denselben Build wie GitHub Pages. Die persönliche Cloud-Anwendung wird separat bereitgestellt. Der Staging-Port 18080 gehört nicht auf den öffentlichen vHost.

1. Auf dem Host ein eigenes Verzeichnis /srv/www/govsecradar für den SSH-Deploy-Benutzer mit Schreibrecht und Leserecht für Nginx bereitstellen. Bei Nginx in Docker das gesamte Verzeichnis dort unter demselben Pfad read-only einbinden, damit der Wechsel von current sichtbar ist. Hat Nginx mehrere Replikate, muss jede denselben Webroot sehen.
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
