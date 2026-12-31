WWWC Ver 1.6.0 (modified fork of nakkag/WWWC)
------------------------

* Introduction

WWWC is a web page update checker for Windows.
Register the URLs of the web pages you visit often, and WWWC notifies you
when the pages are updated.


Files
	- WWWC.exe		: WWWC
	- wwwc.dll		: Protocol DLL that checks HTTP items
	- wwwc.html		: Manual (Japanese)
	- wwwc_en.html		: Manual (English)
	- manual		: Images of the manuals
	- ini_sample.txt	: Description of the INI file (Japanese)
	- filter_sample.txt	: Description of the filter file (Japanese)
	- readme.txt		: Readme (Japanese)
	- readme_en.txt		: This file


* Installation

Use either the installer or a ZIP file.

- Installer (wwwc<version>.exe)
  Run it to install WWWC. The installer runs as administrator and installs
  WWWC in the WWWC folder under Program Files by default.
  It contains the 32-bit version of WWWC, which also runs on 64-bit Windows.
  To uninstall WWWC, use "Programs and Features" in the Control Panel
  ("Apps" in Settings).

- ZIP file (wwwc-<version>-x64.zip or wwwc-<version>-x86.zip)
  Use x64 on 64-bit Windows and x86 on 32-bit Windows.
  Extract the file, put the extracted folder where you like and run WWWC.exe
  in it.
  The settings and items are saved in the same folder, so do not put it in a
  place that cannot be written to, such as Program Files.
  To update WWWC, exit it and overwrite the files in the folder with all the
  files of the new ZIP file. The settings and items are kept.
  To remove WWWC, exit it and delete the folder. This also deletes the
  settings and items.

At startup, WWWC first checks the folder containing WWWC.exe for existing
general.ini, wwwc.ini, filter.txt, or a user data folder. If found, those
settings and items continue to be used, even with portable=0. Updating the
executable in an old installation needs no manual copy to LocalAppData.
A fresh installed copy uses %LOCALAPPDATA%\WWWC. ZIP distributions (no
wwwc_app.ini, or portable=1) remain portable. The shortcut working directory
does not affect this lookup. The /d: data directory override remains available.


* Language

WWWC is displayed in Japanese if the display language of Windows is
Japanese, and in English otherwise.
To specify the language, set Language in the [GENERAL] section of user.ini
to ja (Japanese) or en (English). The change takes effect the next time
WWWC starts.


* Usage

1. Select "File" - "New" - "Add HTTP Item..." and enter the URL of the
   web page to check.
2. Select "Check" - "Check All Items" (Ctrl+F5) to check the items.
   Updated items are shown with the updated icon, and the update message
   is displayed.
3. Double-click an item to open the page in the browser.

You can set the auto check in "View" - "Options..." - "Auto Check".
For details, see wwwc_en.html. It is opened by "Help" - "Help" in the
menu.


* History

- Ver 1.5.2 -> Ver 1.6.0 (modified fork)
	- Merged the features of the original WWWC 1.2.0 and 1.2.1 (see below):
	  page archives, browser information from Edge, Chrome, Firefox and
	  Opera, English display, the installer and others.
	- Fixed problems that could lose items or folders.
	  - The old Item.dat is kept when saving fails or is interrupted.
	  - Folders and settings files that cannot be read are no longer
	    overwritten with empty contents.
	  - Fixed a crash or the loss of another item when a check ended while
	    WWWC asked whether to overwrite an item.
	  - Deleting or moving an item no longer removes other items with the
	    same title and URL, or items with a tab in the title.
	  - The source folder is kept when copying fails while moving a folder.
	  - Deleting a folder no longer deletes the files behind a junction.
	- Fixed problems of the checks.
	  - Updates that only add characters to the end of a value, such as a
	    META value, are no longer missed.
	  - META values in single quotes or without quotes are read.
	  - URLs with a query and no path, and URLs with an IPv6 address, can be
	    checked.
	  - Fixed garbled half-width kana in EUC-JP pages.
	  - Fixed auto checks at a set time being skipped or run twice.
	- Fixed some folders staying in the tree after refreshing when several
	  folders were deleted outside WWWC.
	- Fixed files not being pasted after an overwrite was cancelled.
	- Tools set not to run while checking are now disabled in the window menu
	  during a check.
	- Sizes of 2 GB and more are now sorted correctly.
	- Fixed security-related issues.
	- Notes for upgrading
	  - Some items that check the size, MD5 or a META tag may be reported as
	    updated once at the first check after upgrading.
	  - Write "?" as "%3F" and "#" as "%23" in a user name or password in a
	    URL.
	  - Programs that send a command line to a running WWWC with WM_COPYDATA
	    must set dwData to 0x57575743.

- Ver 1.2.0 -> Ver 1.2.1
	- Archive improvements
	  - The number of archive generations is now 1 to 999, and 0 keeps all.
	    (Archives are not saved when the free disk space is less than 5%.)
	  - The list of archive generations is now shown as a calendar by year.
	  - Archives can now save the page as shown in a browser (Microsoft Edge
	    etc. run in the background), including the data loaded by JavaScript.
	- Added "Archive Progress" to the "View" menu and the toolbar. It shows
	  the page being archived, the pages waiting to be archived and the
	  history of results, and archiving can be stopped from it.
	- Getting browser information now supports Opera.
	- Fixed getting browser information from Firefox sometimes returning the
	  page of a tab that was not selected.
	- Fixed the proxy set for an item not being used when the proxy was
	  disabled in the global settings.
	- Fixed security-related issues.

- Ver 1.1.3 -> Ver 1.2.0
	- Checked pages can be archived and viewed later.
	- Getting browser information now supports Edge, Chrome and Firefox.
	- Passwords are encrypted for each Windows user.
	  (Set PassProtect=0 in [HTTP] of wwwc.ini to share with other PCs.)
	- Improved the robustness of HTTP and external data processing.
	- Tools do not run batch files with unsafe characters in the arguments.
	- Added a confirmation before opening items of unregistered protocols.
	- Added English display and the English manual.
	- Added the installer.
	- Fixed security-related issues.


* Others

WWWC is free software. You may distribute it freely without permission.

--
Special thanks:
  Jun-ya Kato
  Masaru Tsuchiyama
  Shinobu
--

/* Copyright (C) 1991-2, RSA Data Security, Inc. Created 1991. All
rights reserved.

License to copy and use this software is granted provided that it
is identified as the "RSA Data Security, Inc. MD5 Message-Digest
Algorithm" in all material mentioning or referencing this software
or this function.

License is also granted to make and use derivative works provided
that such works are identified as "derived from the RSA Data
Security, Inc. MD5 Message-Digest Algorithm" in all material
mentioning or referencing the derived work.

RSA Data Security, Inc. makes no representations concerning either
the merchantability of this software or the suitability of this
software for any particular purpose. It is provided "as is"
without express or implied warranty of any kind.

These notices must be retained in any copies of any part of this
documentation and/or software.
 */

------------------------

Copyright (C) 1996-2026 by Ohno Tomoaki. All rights reserved.
	https://nakka.com/
	nakka@nakka.com
