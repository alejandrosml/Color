#!/bin/bash
# Starts the trial of Color many times, on new simulators, and says where it stops.
app="$COLOR_LOCAL_BUILD/mobiles/ios-applications/Color-essai.app"; id=fr.aisml.color; out="$RUNNER_TEMP/images"; mkdir -p "$out"
type="$(xcrun simctl list devicetypes | grep 'iPad Air 13' | tail -1 | grep -oE 'com.apple[^)]*')"
runtime="$(xcrun simctl list runtimes | grep '^iOS' | grep -v -i 'iphone' | tail -1 | grep -oE 'com.apple.CoreSimulator.SimRuntime[^ ]*')"; xcrun simctl list runtimes | sed 's/^/RESULTAT /'
echo "RESULTAT $type $runtime"
for tour in 1 2 3; do
  d="$(xcrun simctl create "Essai $tour" "$type" "$runtime")"; [ -n "$d" ] || { echo "RESULTAT pas de simulateur"; exit 1; }; xcrun simctl boot "$d"; xcrun simctl bootstatus "$d" -b | tail -1
  for fois in 1 2 3; do
    xcrun simctl uninstall "$d" $id 2>/dev/null; xcrun simctl install "$d" "$app"
    debut=$(date +%s); pid="$(xcrun simctl launch "$d" $id | awk '{print $2}')"; c="$(xcrun simctl get_app_container "$d" $id data)"
    fait=non; for s in $(seq 1 90); do [ -f "$c/Library/Application Support/color-essai.json" ] && { fait=oui; break; }; sleep 2; done
    echo "RESULTAT tour $tour, fois $fois : fini=$fait en $(( $(date +%s) - debut )) s ; $(wc -l < "$c/tmp/trace.txt" 2>/dev/null) pas, dernier : $(tail -1 "$c/tmp/trace.txt" 2>/dev/null)"
    if [ $fait = non ]; then
      sed 's/^/RESULTAT    /' "$c/tmp/trace.txt"; ls -R "$c/Library/Application Support" "$c/tmp" | sed 's/^/RESULTAT    /' | head -20
      sample "$pid" 3 -file "$out/sample-$tour-$fois.txt" >/dev/null 2>&1; xcrun simctl io "$d" screenshot "$out/ecran-$tour-$fois.png" >/dev/null 2>&1
    fi
    xcrun simctl terminate "$d" $id 2>/dev/null
  done
  xcrun simctl shutdown "$d"; xcrun simctl delete "$d"
done
