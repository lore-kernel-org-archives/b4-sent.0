From: Daniel Turull <daniel.turull@ericsson.com>
Date: Thu, 10 Dec 2026 07:54:59 +0000
Subject: [meta-filesystems][PATCH 1/2] recipes: use https for SRC_URI
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-https_meta-filesystems-v1-1-8ae63e0e278d@ericsson.com>
References: <20261210-https_meta-filesystems-v1-0-8ae63e0e278d@ericsson.com>
In-Reply-To: <20261210-https_meta-filesystems-v1-0-8ae63e0e278d@ericsson.com>
To: openembedded-devel@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796889302; l=6175;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=NkVBeDNMG06lkUPDIel4y++66V+XQ/I966o5wU9wJ9I=;
 b=aHd7I1YK3p7lf+NLq1Fy2roWTjR4U8Z9g+dozCvvtgb1gXavkSnEFxHMJoohHblZlrR26O2wS
 kojkSEKyHYSDhvCGs4pegTsATl0/1JFHU712sVmyU3KB8+ASjJPfbH2
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Neither the git:// protocol nor plain http protects the integrity or
confidentiality of a download. Use https instead, with protocol=https
for git sources.

Recipes: aufs-util, f2fs-tools, libburn, libisoburn, libisofs, xfstests

Each was verified with 'bitbake -c fetch' from an empty DL_DIR.

AI-Generated: Uses Kiro
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 meta-filesystems/recipes-filesystems/burnia/libburn_1.5.8.bb         | 2 +-
 meta-filesystems/recipes-filesystems/burnia/libisoburn_1.5.8.pl02.bb | 2 +-
 meta-filesystems/recipes-filesystems/burnia/libisofs_1.5.8.pl02.bb   | 2 +-
 meta-filesystems/recipes-utils/aufs-util/aufs-util_git.bb            | 2 +-
 meta-filesystems/recipes-utils/f2fs-tools/f2fs-tools_1.16.0.bb       | 2 +-
 meta-filesystems/recipes-utils/xfstests/xfstests_2026.12.07.bb       | 2 +-
 6 files changed, 6 insertions(+), 6 deletions(-)

diff --git a/meta-filesystems/recipes-filesystems/burnia/libburn_1.5.8.bb b/meta-filesystems/recipes-filesystems/burnia/libburn_1.5.8.bb
index 1e84d12a03..0fcdca6f3e 100644
--- a/meta-filesystems/recipes-filesystems/burnia/libburn_1.5.8.bb
+++ b/meta-filesystems/recipes-filesystems/burnia/libburn_1.5.8.bb
@@ -5,7 +5,7 @@ LICENSE = "GPL-2.0-or-later"
 LIC_FILES_CHKSUM = "file://COPYING;md5=9ac2e7cff1ddaf48b6eab6028f23ef88 \
                     file://COPYRIGHT;md5=a91b9b862895b64e68e5b321873c9111"
 
-SRC_URI = "http://files.libburnia-project.org/releases/${BP}.tar.gz"
+SRC_URI = "https://files.libburnia-project.org/releases/${BP}.tar.gz"
 
 SRC_URI[sha256sum] = "8e24dd99f5b7cafbecf0116d61b619ee89098e20263e6f47c793aaf4a98d6473"
 
diff --git a/meta-filesystems/recipes-filesystems/burnia/libisoburn_1.5.8.pl02.bb b/meta-filesystems/recipes-filesystems/burnia/libisoburn_1.5.8.pl02.bb
index 83c36b73b8..85ac77c476 100644
--- a/meta-filesystems/recipes-filesystems/burnia/libisoburn_1.5.8.pl02.bb
+++ b/meta-filesystems/recipes-filesystems/burnia/libisoburn_1.5.8.pl02.bb
@@ -5,7 +5,7 @@ LICENSE = "GPL-2.0-or-later"
 LIC_FILES_CHKSUM = "file://COPYING;md5=9ac2e7cff1ddaf48b6eab6028f23ef88 \
                     file://COPYRIGHT;md5=43cfe25a7e4a65f722d6253fa0649bb1"
 
-SRC_URI = "http://files.libburnia-project.org/releases/libisoburn-${PV}.tar.gz"
+SRC_URI = "https://files.libburnia-project.org/releases/libisoburn-${PV}.tar.gz"
 SRC_URI[sha256sum] = "a977b03dc3686d9fdca600458b1578f9cac2b875609bd5ec21f5ada55f20ec50"
 
 UPSTREAM_CHECK_REGEX = "libisoburn-(?P<pver>\d+(\.\d+)+(\.pl\d+)?)\.tar\.gz"
diff --git a/meta-filesystems/recipes-filesystems/burnia/libisofs_1.5.8.pl02.bb b/meta-filesystems/recipes-filesystems/burnia/libisofs_1.5.8.pl02.bb
index b0cd91fe52..264e0c1343 100644
--- a/meta-filesystems/recipes-filesystems/burnia/libisofs_1.5.8.pl02.bb
+++ b/meta-filesystems/recipes-filesystems/burnia/libisofs_1.5.8.pl02.bb
@@ -5,7 +5,7 @@ LICENSE = "GPL-2.0-or-later"
 LIC_FILES_CHKSUM = "file://COPYING;md5=9ac2e7cff1ddaf48b6eab6028f23ef88 \
                     file://COPYRIGHT;md5=1c1e5a960562d65f6449bb1d21e1dffc"
 
-SRC_URI = "http://files.libburnia-project.org/releases/${BP}.tar.gz"
+SRC_URI = "https://files.libburnia-project.org/releases/${BP}.tar.gz"
 SRC_URI[sha256sum] = "10bd584d8f00d8091e814902b9f0a3e209f16e938f510fc23ba05f3fa469db5a"
 
 UPSTREAM_CHECK_REGEX = "libisofs-(?P<pver>\d+(\.\d+)+(\.pl\d+)?)\.tar\.gz"
diff --git a/meta-filesystems/recipes-utils/aufs-util/aufs-util_git.bb b/meta-filesystems/recipes-utils/aufs-util/aufs-util_git.bb
index 0abbc9ef50..181105fbdc 100644
--- a/meta-filesystems/recipes-utils/aufs-util/aufs-util_git.bb
+++ b/meta-filesystems/recipes-utils/aufs-util/aufs-util_git.bb
@@ -8,7 +8,7 @@ DEPENDS = "coreutils-native aufs-util-native"
 DEPENDS:class-native = ""
 
 SRCREV = "8f35db59ef83078f87879ec2828e0bb45719e0ef"
-SRC_URI = "git://git.code.sf.net/p/aufs/aufs-util;protocol=git;branch=aufs4.9 \
+SRC_URI = "git://git.code.sf.net/p/aufs/aufs-util;protocol=https;branch=aufs4.9 \
            https://raw.githubusercontent.com/sfjro/aufs4-linux/aufs4.9/include/uapi/linux/aufs_type.h;name=aufs_type \
            file://aufs-util-don-t-strip-executables.patch \
            file://aufs-util-add-tool-concept-to-Makefile-for-cross-com.patch \
diff --git a/meta-filesystems/recipes-utils/f2fs-tools/f2fs-tools_1.16.0.bb b/meta-filesystems/recipes-utils/f2fs-tools/f2fs-tools_1.16.0.bb
index 78a71359cf..d15b968c8c 100644
--- a/meta-filesystems/recipes-utils/f2fs-tools/f2fs-tools_1.16.0.bb
+++ b/meta-filesystems/recipes-utils/f2fs-tools/f2fs-tools_1.16.0.bb
@@ -8,7 +8,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=362b4b2594cd362b874a97718faa51d3"
 DEPENDS = "util-linux"
 
 SRCREV = "06c027abc6153c4a97cba5317844e8dcaaee3cf7"
-SRC_URI = "git://git.kernel.org/pub/scm/linux/kernel/git/jaegeuk/f2fs-tools.git;branch=master;tag=v${PV} \
+SRC_URI = "git://git.kernel.org/pub/scm/linux/kernel/git/jaegeuk/f2fs-tools.git;protocol=https;branch=master;tag=v${PV} \
            file://0001-f2fs-tools-use-stdbool.h-instead-of-bool.patch \
            file://0002-f2fs_io-Define-_FILE_OFFSET_BITS-64.patch \
            "
diff --git a/meta-filesystems/recipes-utils/xfstests/xfstests_2026.12.07.bb b/meta-filesystems/recipes-utils/xfstests/xfstests_2026.12.07.bb
index 2e88fc7bce..2ab397056f 100644
--- a/meta-filesystems/recipes-utils/xfstests/xfstests_2026.12.07.bb
+++ b/meta-filesystems/recipes-utils/xfstests/xfstests_2026.12.07.bb
@@ -6,7 +6,7 @@ SRCREV = "51346b3cce8c5a8b60b1ad890fa8773b558d0369"
 SRCREV_unionmount = "f48a57d2a7db5f86ff3dbc4444c3c3041e182d7d"
 SRCREV_FORMAT = "default_unionmount"
 
-SRC_URI = "git://git.kernel.org/pub/scm/fs/xfs/xfstests-dev.git;branch=for-next;tag=v${PV} \
+SRC_URI = "git://git.kernel.org/pub/scm/fs/xfs/xfstests-dev.git;protocol=https;branch=for-next;tag=v${PV} \
            git://github.com/amir73il/unionmount-testsuite.git;branch=master;protocol=https;name=unionmount;destsuffix=unionmount-testsuite \
            file://0001-add-missing-FTW_-macros-when-not-available-in-libc.patch \
            file://0001-include-libgen.h-for-basename-API-prototype.patch \

-- 
2.43.0

