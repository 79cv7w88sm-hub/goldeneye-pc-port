#ifndef PORT_AIRPLAY_H
#define PORT_AIRPLAY_H
/*
 * "Screen Mirroring" (Apple platforms). Apps cannot start screen mirroring
 * themselves, so this takes the player to where it is turned on:
 *   iPhone / iPad  a short how-to (Control Center > Screen Mirroring)
 *   Mac            System Settings > Displays (+ > AirPlay display)
 * Safe to call from any thread; the work runs on the main thread.
 */
void airplayOpen(void);

/* iPad: add a Game menu (Screen Mirroring…) to the menu bar. Main thread, once. */
void airplayInstallMenu(void);
#endif
