# Android XR export

Il preset `Android` resta dedicato al normale gioco mobile con fallback 3D.

Il preset `Android OpenXR` abilita la feature `openxr`, `XR Mode = OpenXR` e
Gradle. L'OpenXR globale resta disattivato nell'APK Android normale, evitando
che il runtime XR venga caricato su telefoni che non lo supportano. Prima di una
pubblicazione su uno store, installare e configurare Godot OpenXR Vendors v4
per il visore scelto e abilitare nel preset la relativa XR Feature. Su Godot
4.6 il plugin vendor e opzionale per molti dispositivi, ma resta consigliato
per le integrazioni e gli store specifici.

Il runtime inizializza OpenXR solo quando l'utente preme `ATTIVA RETE`. Se
OpenXR non e disponibile, `ARManager` mantiene la camera standard e posiziona
la rete davanti all'utente senza interrompere il gioco.
