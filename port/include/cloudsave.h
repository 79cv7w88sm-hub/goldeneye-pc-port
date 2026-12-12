#ifndef PORT_CLOUDSAVE_H
#define PORT_CLOUDSAVE_H
/*
 * iCloud Drive sync of the cartridge save (ge007.eep), Apple platforms.
 *
 * The save is kept in "iCloud Drive/GoldenEye/ge007.eep":
 *   Mac            used automatically (the app is not sandboxed)
 *   iPhone / iPad  the player picks that folder once (options menu
 *                  "iCloud saves"); a bookmark keeps access to it
 * At launch the newer of the local and iCloud copies wins (the local one is
 * backed up first if replaced); every save is copied up in the background.
 * The game reads its save once at boot, so quit it on one device before
 * playing on another.
 */
/* Before the game's first save read: bring in a newer iCloud copy. */
void cloudSaveSyncIn(const char *localPath);
/* After the game writes its save: copy it up (asynchronous). */
void cloudSavePush(const char *localPath);
/* iPhone / iPad: show the folder picker. No-op on the Mac. */
void cloudSaveChooseFolder(void);
#endif
