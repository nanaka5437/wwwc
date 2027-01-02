/**************************************************************************

	WWWC

	version.h

	Version of WWWC.exe and wwwc.dll (used by the code and both .rc files).
	Update CHANGELOG.md and WWWC/readme*.txt together with this file.

**************************************************************************/

#ifndef WWWC_VERSION_H
#define WWWC_VERSION_H

#ifdef WWWC_USE_REVISION_H
#include "WWWCRevision.h"
#endif

#ifndef WWWC_REV_FILE_NUM
#define WWWC_REV_FILE_NUM			0
#endif

#define WWWC_VERSION_MAJOR			1
#define WWWC_VERSION_MINOR			6
#define WWWC_VERSION_PATCH			0

#define WWWC_VERSION_STR			"1.6.0"
#define WWWC_VERSION_FILE_STR		"1.6.0.0"

#ifdef WWWC_GENERATED_APP_VERSION
#define WWWC_VERSION_DISPLAY_STR	WWWC_GENERATED_APP_VERSION
#else
#define WWWC_VERSION_DISPLAY_STR	WWWC_VERSION_STR
#endif

#endif
