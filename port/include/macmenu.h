#ifndef PORT_MACMENU_H
#define PORT_MACMENU_H

/* macOS only: add the game's items to the menu bar SDL creates (Settings…
 * in the app menu, and a Game menu). Call once on the main thread after the
 * window exists. */
void macMenuInstall(void);

#endif /* PORT_MACMENU_H */
