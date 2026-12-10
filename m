From: Daniel Turull <daniel.turull@ericsson.com>
Date: Thu, 10 Dec 2026 07:49:02 +0000
Subject: [meta-oe][PATCH 1/3] recipes: use https for SRC_URI
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-srcuri_changes-v1-1-3cb1fb2c740d@ericsson.com>
References: <20261210-srcuri_changes-v1-0-3cb1fb2c740d@ericsson.com>
In-Reply-To: <20261210-srcuri_changes-v1-0-3cb1fb2c740d@ericsson.com>
To: openembedded-devel@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796888950; l=104821;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=j14Krl/5ytpS3BE5pgftDM6OkaMceWSQgQOJ8jfCfYk=;
 b=Ibc5s0dsFq7hvc9Qgnvrjzg+bXmKWweosvBzKo+NZEZg31cwFmkcEVPi0pWnJ20K0rxgmQXFd
 kaxpbQXdFMCASyjJmM7v2xQ9I0n8vzdoXrO/Xmn8/HFAnPhtN4iGrq0
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Neither the git:// protocol nor plain http protects the integrity or
confidentiality of a download. Use https instead, with protocol=https
for git sources.

Recipes: agent-proxy, atop, augeas, bonnie++, cgdb, ckermit, cppunit,
cpuid, cscope, cxxtest, daemontools, dbench, dfu-util, dhex, dhrystone,
directfb, directfb-examples, dmalloc, espeak, fftw, fsverity-utils,
gradm, gst-editing-services, gtkperf, gtkwave, hostapd, icon-slicer,
ifplugd, iozone3, krb5, lapack, libabigail, libconfig-general-perl,
libestr, libev, libforms, libftdi, libjs-jquery, libjs-sizzle,
liblogging, libnice, liboop, libopus, libotr, libsdl, libsdl-gfx,
libsdl-image, libsdl-mixer, libsdl-ttf, libsdl2-compat, libsdl2-image,
libsdl2-mixer, libsdl2-ttf, libsdl3, libsdl3-ttf, libserialport,
libsigrok, libsigrokdecode, libspatialite, libutempter, libxpresent,
links, linpack, lirc, lockdev, log4cpp, luajit, lvm2, mbuffer,
mce-inject, mce-test, mcelog, memstat, memtester, memtool, mpich,
mscgen, nmap, nspr, numlockx, obconf, obexftp, openbox, openldap,
openocd, pahole, pam-ssh-agent-auth, plymouth, pngcheck, poppler,
poppler-data, raptor2, rarpd, reboot-mode, redis, rfkill,
sblim-sfc-common, sblim-sfcb, scsirastools, sgpio, sigrok-cli,
smstools3, ssiapi, st, surf, telepathy-glib, testfloat, tipcutils,
tiptop, ttf-abyssinica, ttf-inconsolata, ttf-pt-sans, ttf-tlwg,
usb-modeswitch, usb-modeswitch-data, utouch-evemu, utouch-frame,
utouch-mtview, vboxguestdrivers, whetstone, xbindkeys, xcursorgen,
xdg-user-dirs, xerces-c, xterm, zeromq

Each was verified with 'bitbake -c fetch' from an empty DL_DIR.

AI-Generated: Uses Kiro
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 .../meta-oe-python/recipes-connectivity/lirc/lirc_0.10.2.bb         | 2 +-
 meta-oe/recipes-benchmark/bonnie/bonnie++_1.04.bb                   | 2 +-
 meta-oe/recipes-benchmark/bonnie/bonnie++_2.00a.bb                  | 2 +-
 meta-oe/recipes-benchmark/dbench/dbench_4.0.bb                      | 2 +-
 meta-oe/recipes-benchmark/dhrystone/dhrystone_2.1.bb                | 2 +-
 meta-oe/recipes-benchmark/iozone3/iozone3_510.bb                    | 2 +-
 meta-oe/recipes-benchmark/linpack/linpack_1.0.bb                    | 2 +-
 meta-oe/recipes-benchmark/memtester/memtester_4.7.1.bb              | 2 +-
 meta-oe/recipes-benchmark/whetstone/whetstone_1.2.bb                | 2 +-
 meta-oe/recipes-connectivity/hostapd/hostapd_2.12.2.bb              | 2 +-
 meta-oe/recipes-connectivity/ifplugd/ifplugd_0.28.bb                | 2 +-
 meta-oe/recipes-connectivity/krb5/krb5_1.22.3.bb                    | 2 +-
 meta-oe/recipes-connectivity/libev/libev_4.33.bb                    | 2 +-
 meta-oe/recipes-connectivity/obexftp/obexftp_0.24.2.bb              | 2 +-
 meta-oe/recipes-connectivity/rfkill/rfkill_1.0.bb                   | 2 +-
 meta-oe/recipes-connectivity/smstools3/smstools3_3.1.21.bb          | 2 +-
 meta-oe/recipes-connectivity/telepathy/telepathy-glib_0.24.2.bb     | 2 +-
 meta-oe/recipes-connectivity/zeromq/zeromq_4.3.5.bb                 | 2 +-
 meta-oe/recipes-core/plymouth/plymouth_26.134.222.bb                | 2 +-
 meta-oe/recipes-crypto/fsverity-utils/fsverity-utils_1.7.bb         | 2 +-
 meta-oe/recipes-devtools/cgdb/cgdb_0.8.0.bb                         | 2 +-
 meta-oe/recipes-devtools/cpuid/cpuid_20260503.bb                    | 2 +-
 meta-oe/recipes-devtools/cscope/cscope_15.9.bb                      | 2 +-
 meta-oe/recipes-devtools/dmalloc/dmalloc_5.6.5.bb                   | 2 +-
 .../gst-editing-services/gst-editing-services_1.28.9.bb             | 2 +-
 meta-oe/recipes-devtools/icon-slicer/icon-slicer_0.3.bb             | 2 +-
 meta-oe/recipes-devtools/lapack/lapack_3.12.1.bb                    | 2 +-
 meta-oe/recipes-devtools/libabigail/libabigail_3.0.bb               | 2 +-
 meta-oe/recipes-devtools/luajit/luajit_git.bb                       | 2 +-
 meta-oe/recipes-devtools/memstat/memstat_1.0.bb                     | 2 +-
 meta-oe/recipes-devtools/memtool/memtool_2018.03.0.bb               | 2 +-
 meta-oe/recipes-devtools/mpich/mpich_5.0.2.bb                       | 2 +-
 meta-oe/recipes-devtools/openocd/openocd_git.bb                     | 6 +++---
 meta-oe/recipes-devtools/pahole/pahole_1.32.bb                      | 2 +-
 meta-oe/recipes-devtools/perl/libconfig-general-perl_2.69.bb        | 2 +-
 meta-oe/recipes-devtools/xerces-c/xerces-c_3.3.0.bb                 | 2 +-
 meta-oe/recipes-extended/liblogging/liblogging_1.0.8.bb             | 2 +-
 meta-oe/recipes-extended/libserialport/libserialport_0.1.2.bb       | 2 +-
 meta-oe/recipes-extended/pam/pam-ssh-agent-auth_0.10.3.bb           | 2 +-
 meta-oe/recipes-extended/rarpd/rarpd_ss981107.bb                    | 2 +-
 meta-oe/recipes-extended/redis/redis_8.12.2.bb                      | 2 +-
 meta-oe/recipes-extended/sblim-sfc-common/sblim-sfc-common_1.0.1.bb | 2 +-
 meta-oe/recipes-extended/sblim-sfcb/sblim-sfcb_1.4.9.bb             | 2 +-
 meta-oe/recipes-extended/scsirastools/scsirastools_1.6.6.bb         | 2 +-
 meta-oe/recipes-extended/sgpio/sgpio_1.2.1.bb                       | 2 +-
 meta-oe/recipes-extended/sigrok/libsigrok_0.5.2.bb                  | 2 +-
 meta-oe/recipes-extended/sigrok/libsigrokdecode_0.5.3.bb            | 2 +-
 meta-oe/recipes-extended/sigrok/sigrok-cli_0.7.2.bb                 | 2 +-
 meta-oe/recipes-extended/tipcutils/tipcutils_3.0.7.bb               | 2 +-
 meta-oe/recipes-extended/tiptop/tiptop_2.3.2.bb                     | 2 +-
 meta-oe/recipes-graphics/directfb/directfb-examples_1.7.0.bb        | 2 +-
 meta-oe/recipes-graphics/directfb/directfb.inc                      | 2 +-
 meta-oe/recipes-graphics/gtkperf/gtkperf_0.40.bb                    | 2 +-
 meta-oe/recipes-graphics/gtkwave/gtkwave_3.3.128.bb                 | 2 +-
 meta-oe/recipes-graphics/libforms/libforms_1.2.5pre1.bb             | 2 +-
 meta-oe/recipes-graphics/libsdl/libsdl-gfx_2.0.27.bb                | 2 +-
 meta-oe/recipes-graphics/libsdl/libsdl-image_1.2.12.bb              | 2 +-
 meta-oe/recipes-graphics/libsdl/libsdl-mixer_1.2.12.bb              | 2 +-
 meta-oe/recipes-graphics/libsdl/libsdl-ttf_2.0.11.bb                | 2 +-
 meta-oe/recipes-graphics/libsdl/libsdl2-image_2.8.12.bb             | 2 +-
 meta-oe/recipes-graphics/libsdl/libsdl2-mixer_2.8.2.bb              | 2 +-
 meta-oe/recipes-graphics/libsdl/libsdl2-ttf_2.24.0.bb               | 2 +-
 meta-oe/recipes-graphics/libsdl/libsdl_1.2.15.bb                    | 2 +-
 meta-oe/recipes-graphics/libsdl3/libsdl2-compat_2.32.70.bb          | 2 +-
 meta-oe/recipes-graphics/libsdl3/libsdl3-ttf_3.2.2.bb               | 2 +-
 meta-oe/recipes-graphics/libsdl3/libsdl3_3.4.22.bb                  | 2 +-
 meta-oe/recipes-graphics/numlockx/numlockx_1.2.bb                   | 2 +-
 meta-oe/recipes-graphics/openbox/obconf_git.bb                      | 2 +-
 meta-oe/recipes-graphics/openbox/openbox_3.6.1.bb                   | 2 +-
 meta-oe/recipes-graphics/suckless/st_0.9.3.bb                       | 2 +-
 meta-oe/recipes-graphics/surf/surf_2.1.bb                           | 2 +-
 meta-oe/recipes-graphics/ttf-fonts/ttf-abyssinica_2.300.bb          | 2 +-
 meta-oe/recipes-graphics/ttf-fonts/ttf-inconsolata_20100526.bb      | 2 +-
 meta-oe/recipes-graphics/ttf-fonts/ttf-pt-sans_1.1.bb               | 2 +-
 meta-oe/recipes-graphics/ttf-fonts/ttf-tlwg_0.7.4.bb                | 4 ++--
 meta-oe/recipes-graphics/xbindkeys/xbindkeys_1.8.7.bb               | 2 +-
 meta-oe/recipes-graphics/xcursorgen/xcursorgen_1.0.9.bb             | 2 +-
 meta-oe/recipes-graphics/xorg-app/xterm_414.bb                      | 2 +-
 meta-oe/recipes-graphics/xorg-lib/libxpresent_1.0.2.bb              | 2 +-
 meta-oe/recipes-kernel/agent-proxy/agent-proxy_1.97.bb              | 2 +-
 meta-oe/recipes-multimedia/libopus/libopus_1.6.1.bb                 | 2 +-
 meta-oe/recipes-navigation/libspatialite/libspatialite_5.1.0.bb     | 2 +-
 meta-oe/recipes-security/nmap/nmap_7.993.bb                         | 2 +-
 meta-oe/recipes-support/atop/atop_2.13.0.bb                         | 2 +-
 meta-oe/recipes-support/augeas/augeas_1.12.0.bb                     | 2 +-
 meta-oe/recipes-support/ckermit/ckermit_302.bb                      | 2 +-
 meta-oe/recipes-support/daemontools/daemontools_0.76.bb             | 2 +-
 meta-oe/recipes-support/dfu-util/dfu-util_0.11.bb                   | 2 +-
 meta-oe/recipes-support/dhex/dhex_0.69.bb                           | 2 +-
 meta-oe/recipes-support/espeak/espeak_1.48.04.bb                    | 2 +-
 meta-oe/recipes-support/fftw/fftw_3.3.11.bb                         | 2 +-
 meta-oe/recipes-support/gradm/gradm_3.1-202111052217.bb             | 2 +-
 meta-oe/recipes-support/libestr/libestr_0.1.11.bb                   | 2 +-
 meta-oe/recipes-support/libftdi/libftdi_1.5.bb                      | 2 +-
 meta-oe/recipes-support/libjs/libjs-jquery_3.3.1.bb                 | 2 +-
 meta-oe/recipes-support/libjs/libjs-sizzle_1.10.18.bb               | 2 +-
 meta-oe/recipes-support/libnice/libnice_0.1.24.bb                   | 2 +-
 meta-oe/recipes-support/liboop/liboop_1.0.1.bb                      | 2 +-
 meta-oe/recipes-support/libutempter/libutempter_1.2.3-alt1.bb       | 2 +-
 meta-oe/recipes-support/links/links.inc                             | 2 +-
 meta-oe/recipes-support/lockdev/lockdev_1.0.3.bb                    | 2 +-
 meta-oe/recipes-support/log4cpp/log4cpp_1.1.6.bb                    | 2 +-
 meta-oe/recipes-support/lvm2/lvm2.inc                               | 2 +-
 meta-oe/recipes-support/mbuffer/mbuffer_20261024.bb                 | 2 +-
 meta-oe/recipes-support/mcelog/mce-inject_git.bb                    | 2 +-
 meta-oe/recipes-support/mcelog/mce-test_git.bb                      | 2 +-
 meta-oe/recipes-support/mcelog/mcelog_213.bb                        | 2 +-
 meta-oe/recipes-support/mscgen/mscgen_0.20.bb                       | 2 +-
 meta-oe/recipes-support/nspr/nspr_4.41.bb                           | 2 +-
 meta-oe/recipes-support/openldap/openldap_2.7.2.bb                  | 2 +-
 meta-oe/recipes-support/pidgin/libotr_4.1.1.bb                      | 2 +-
 meta-oe/recipes-support/pngcheck/pngcheck_3.0.3.bb                  | 2 +-
 meta-oe/recipes-support/poppler/poppler-data_0.4.12.bb              | 2 +-
 meta-oe/recipes-support/poppler/poppler_26.12.0.bb                  | 2 +-
 meta-oe/recipes-support/raptor2/raptor2_2.0.16.bb                   | 2 +-
 meta-oe/recipes-support/reboot-mode/reboot-mode_git.bb              | 2 +-
 meta-oe/recipes-support/ssiapi/ssiapi_1.3.0.bb                      | 2 +-
 .../recipes-support/usb-modeswitch/usb-modeswitch-data_20261111.bb  | 2 +-
 meta-oe/recipes-support/usb-modeswitch/usb-modeswitch_2.6.3.bb      | 2 +-
 meta-oe/recipes-support/utouch/utouch-evemu_git.bb                  | 2 +-
 meta-oe/recipes-support/utouch/utouch-frame_git.bb                  | 2 +-
 meta-oe/recipes-support/utouch/utouch-mtview_git.bb                 | 2 +-
 meta-oe/recipes-support/vboxguestdrivers/vboxguestdrivers_7.2.22.bb | 2 +-
 meta-oe/recipes-support/xdg-user-dirs/xdg-user-dirs_0.20.bb         | 2 +-
 meta-oe/recipes-test/cppunit/cppunit_1.15.1.bb                      | 2 +-
 meta-oe/recipes-test/cxxtest/cxxtest_4.4.bb                         | 2 +-
 meta-oe/recipes-test/testfloat/testfloat_3e.bb                      | 4 ++--
 127 files changed, 131 insertions(+), 131 deletions(-)

diff --git a/meta-oe/dynamic-recipes/meta-oe-python/recipes-connectivity/lirc/lirc_0.10.2.bb b/meta-oe/dynamic-recipes/meta-oe-python/recipes-connectivity/lirc/lirc_0.10.2.bb
index 63c1bee4d0..c9031c3585 100644
--- a/meta-oe/dynamic-recipes/meta-oe-python/recipes-connectivity/lirc/lirc_0.10.2.bb
+++ b/meta-oe/dynamic-recipes/meta-oe-python/recipes-connectivity/lirc/lirc_0.10.2.bb
@@ -10,7 +10,7 @@ DEPENDS = "libxslt-native alsa-lib libftdi libusb1 libusb-compat jack portaudio-
 
 LIC_FILES_CHKSUM = "file://COPYING;md5=b234ee4d69f5fce4486a80fdaf4a4263"
 
-SRC_URI = "http://prdownloads.sourceforge.net/lirc/lirc-${PV}.tar.bz2 \
+SRC_URI = "https://prdownloads.sourceforge.net/lirc/lirc-${PV}.tar.bz2 \
            file://0001-Fix-build-on-32bit-arches-with-64bit-time_t.patch \
            file://fix_build_errors.patch \
            file://0001-mplay-Fix-build-with-musl.patch \
diff --git a/meta-oe/recipes-benchmark/bonnie/bonnie++_1.04.bb b/meta-oe/recipes-benchmark/bonnie/bonnie++_1.04.bb
index c70f8a9ef4..2a4de6a190 100644
--- a/meta-oe/recipes-benchmark/bonnie/bonnie++_1.04.bb
+++ b/meta-oe/recipes-benchmark/bonnie/bonnie++_1.04.bb
@@ -4,7 +4,7 @@ SECTION = "benchmark/tests"
 LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://copyright.txt;md5=cd4dde95a6b9d122f0a9150ae9cc3ee0"
 
-SRC_URI = "http://www.coker.com.au/bonnie++/${BPN}_${PV}.tgz \
+SRC_URI = "https://www.coker.com.au/bonnie++/${BPN}_${PV}.tgz \
 "
 SRC_URI[sha256sum] = "507bd2ce5360c7c98b91b0fdc2bed5c9320b5c9699f7d4a3d1c86b256896c15e"
 
diff --git a/meta-oe/recipes-benchmark/bonnie/bonnie++_2.00a.bb b/meta-oe/recipes-benchmark/bonnie/bonnie++_2.00a.bb
index 1029a0c480..ed2d9e113d 100644
--- a/meta-oe/recipes-benchmark/bonnie/bonnie++_2.00a.bb
+++ b/meta-oe/recipes-benchmark/bonnie/bonnie++_2.00a.bb
@@ -5,7 +5,7 @@ LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://copyright.txt;md5=cd4dde95a6b9d122f0a9150ae9cc3ee0"
 
 SRC_URI = "\
-    http://www.coker.com.au/bonnie++/${BPN}-${PV}.tgz \
+    https://www.coker.com.au/bonnie++/${BPN}-${PV}.tgz \
     file://fix-configure-lfs.patch \
     file://fix-csv2html-data.patch \
     file://makefile-use-link-for-helper.patch \
diff --git a/meta-oe/recipes-benchmark/dbench/dbench_4.0.bb b/meta-oe/recipes-benchmark/dbench/dbench_4.0.bb
index d300c40a47..a24777bb48 100644
--- a/meta-oe/recipes-benchmark/dbench/dbench_4.0.bb
+++ b/meta-oe/recipes-benchmark/dbench/dbench_4.0.bb
@@ -8,7 +8,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=d32239bcb673463ab874e80d47fae504"
 DEPENDS = "popt"
 
 SRC_URI = "\
-    http://samba.org/ftp/tridge/dbench/dbench-${PV}.tar.gz \
+    https://samba.org/ftp/tridge/dbench/dbench-${PV}.tar.gz \
     file://destdir.patch \
     file://makefile.patch"
 
diff --git a/meta-oe/recipes-benchmark/dhrystone/dhrystone_2.1.bb b/meta-oe/recipes-benchmark/dhrystone/dhrystone_2.1.bb
index 819b076816..48bb785280 100644
--- a/meta-oe/recipes-benchmark/dhrystone/dhrystone_2.1.bb
+++ b/meta-oe/recipes-benchmark/dhrystone/dhrystone_2.1.bb
@@ -2,7 +2,7 @@ SUMMARY = "Dhrystone CPU benchmark"
 LICENSE = "LicenseRef-PD"
 LIC_FILES_CHKSUM = "file://${COREBASE}/meta/files/common-licenses/PD;md5=b3597d12946881e13cb3b548d1173851"
 
-SRC_URI = "http://www.netlib.org/benchmark/dhry-c;downloadfilename=dhry-c.shar \
+SRC_URI = "https://www.netlib.org/benchmark/dhry-c;downloadfilename=dhry-c.shar \
            file://dhrystone.patch \
            file://dhrystone-c89.patch \
            file://0001-fix-too-many-arguments-error-in-gcc15.patch \
diff --git a/meta-oe/recipes-benchmark/iozone3/iozone3_510.bb b/meta-oe/recipes-benchmark/iozone3/iozone3_510.bb
index 79e4846f8c..2bd76e4ddf 100644
--- a/meta-oe/recipes-benchmark/iozone3/iozone3_510.bb
+++ b/meta-oe/recipes-benchmark/iozone3/iozone3_510.bb
@@ -5,7 +5,7 @@ LICENSE = "LicenseRef-iozone3"
 LIC_FILES_CHKSUM = "file://iozone.c;beginline=37;endline=48;md5=7331260091868dcad0f9edea735b5f4b \
     file://iozone.c;beginline=317;endline=323;md5=77f9ee51e45b57a7e7519c4fa0b4f00b \
 "
-SRC_URI = "http://www.iozone.org/src/current/${BPN}_${PV}.tar \
+SRC_URI = "https://www.iozone.org/src/current/${BPN}_${PV}.tar \
     file://parallelism.patch \
     file://copyright.txt \
 "
diff --git a/meta-oe/recipes-benchmark/linpack/linpack_1.0.bb b/meta-oe/recipes-benchmark/linpack/linpack_1.0.bb
index fe45e496a3..3dcd7e5853 100644
--- a/meta-oe/recipes-benchmark/linpack/linpack_1.0.bb
+++ b/meta-oe/recipes-benchmark/linpack/linpack_1.0.bb
@@ -4,7 +4,7 @@ SUMMARY = "LINPACK is a software library for performing numerical linear algebra
 LICENSE = "LicenseRef-PD"
 LIC_FILES_CHKSUM = "file://${UNPACKDIR}/linpacknew.c;beginline=1;endline=23;md5=aa025e3bc44190c71e4c5e3b084fed87"
 
-SRC_URI = "http://www.netlib.org/benchmark/linpackc.new;downloadfilename=linpacknew.c \
+SRC_URI = "https://www.netlib.org/benchmark/linpackc.new;downloadfilename=linpacknew.c \
            file://0001-linpack-Define-DP-only-when-SP-is-not-defined.patch \
 		   file://0001-Fix-build-error-in-gcc-15.0.1-due-to-function-redecl.patch \
           "
diff --git a/meta-oe/recipes-benchmark/memtester/memtester_4.7.1.bb b/meta-oe/recipes-benchmark/memtester/memtester_4.7.1.bb
index fd6713ea9f..404e4412f0 100644
--- a/meta-oe/recipes-benchmark/memtester/memtester_4.7.1.bb
+++ b/meta-oe/recipes-benchmark/memtester/memtester_4.7.1.bb
@@ -5,7 +5,7 @@ LICENSE = "GPL-2.0-only"
 
 LIC_FILES_CHKSUM = "file://COPYING;md5=0636e73ff0215e8d672dc4c32c317bb3"
 
-SRC_URI = "http://pyropus.ca/software/memtester/old-versions/${BP}.tar.gz \
+SRC_URI = "https://pyropus.ca/software/memtester/old-versions/${BP}.tar.gz \
            file://Makefile.patch \
            "
 SRC_URI[sha256sum] = "e427de663f7bd22d1ebee8af12506a852c010bd4fcbca1e0e6b02972d298b5bb"
diff --git a/meta-oe/recipes-benchmark/whetstone/whetstone_1.2.bb b/meta-oe/recipes-benchmark/whetstone/whetstone_1.2.bb
index cd2b2fab19..4aad584e20 100644
--- a/meta-oe/recipes-benchmark/whetstone/whetstone_1.2.bb
+++ b/meta-oe/recipes-benchmark/whetstone/whetstone_1.2.bb
@@ -4,7 +4,7 @@ SUMMARY = "CPU benchmark to measure floating point performance"
 LICENSE = "LicenseRef-PD"
 LIC_FILES_CHKSUM = "file://${UNPACKDIR}/whetstone.c;beginline=1;endline=52;md5=c795edc15e7e1d92ca8f88ad718449f5"
 
-SRC_URI = "http://www.netlib.org/benchmark/whetstone.c"
+SRC_URI = "https://www.netlib.org/benchmark/whetstone.c"
 SRC_URI[sha256sum] = "333e4ceca042c146f63eec605573d16ae8b07166cbc44a17bec1ea97c6f1efbf"
 
 S = "${UNPACKDIR}"
diff --git a/meta-oe/recipes-connectivity/hostapd/hostapd_2.12.2.bb b/meta-oe/recipes-connectivity/hostapd/hostapd_2.12.2.bb
index 71c3370584..d43626a318 100644
--- a/meta-oe/recipes-connectivity/hostapd/hostapd_2.12.2.bb
+++ b/meta-oe/recipes-connectivity/hostapd/hostapd_2.12.2.bb
@@ -7,7 +7,7 @@ LIC_FILES_CHKSUM = "file://hostapd/README;beginline=5;endline=47;md5=4d666937756
 DEPENDS = "libnl openssl"
 
 SRC_URI = " \
-    http://w1.fi/releases/hostapd-${PV}.tar.gz \
+    https://w1.fi/releases/hostapd-${PV}.tar.gz \
     file://defconfig \
     file://init \
     file://hostapd.service \
diff --git a/meta-oe/recipes-connectivity/ifplugd/ifplugd_0.28.bb b/meta-oe/recipes-connectivity/ifplugd/ifplugd_0.28.bb
index 14104ffcce..7e97e8ecf3 100644
--- a/meta-oe/recipes-connectivity/ifplugd/ifplugd_0.28.bb
+++ b/meta-oe/recipes-connectivity/ifplugd/ifplugd_0.28.bb
@@ -6,7 +6,7 @@ LIC_FILES_CHKSUM = "file://LICENSE;md5=94d55d512a9ba36caa9b7df079bae19f"
 
 DEPENDS = "libdaemon"
 
-SRC_URI = "http://0pointer.de/lennart/projects/ifplugd/ifplugd-${PV}.tar.gz \
+SRC_URI = "https://0pointer.de/lennart/projects/ifplugd/ifplugd-${PV}.tar.gz \
            file://0001-src-interface.h-Make-declarations-as-extern.patch \
           "
 
diff --git a/meta-oe/recipes-connectivity/krb5/krb5_1.22.3.bb b/meta-oe/recipes-connectivity/krb5/krb5_1.22.3.bb
index 1a13f1e85a..bbd57714c9 100644
--- a/meta-oe/recipes-connectivity/krb5/krb5_1.22.3.bb
+++ b/meta-oe/recipes-connectivity/krb5/krb5_1.22.3.bb
@@ -19,7 +19,7 @@ LIC_FILES_CHKSUM = "file://${S}/../NOTICE;md5=c6db3fa5ceaf04e691eece16e60a9ef2"
 inherit autotools-brokensep binconfig perlnative systemd update-rc.d pkgconfig
 
 SHRT_VER = "${@oe.utils.trim_version("${PV}", 2)}"
-SRC_URI = "http://web.mit.edu/kerberos/dist/${BPN}/${SHRT_VER}/${BP}.tar.gz \
+SRC_URI = "https://web.mit.edu/kerberos/dist/${BPN}/${SHRT_VER}/${BP}.tar.gz \
            file://debian-suppress-usr-lib-in-krb5-config.patch;striplevel=2 \
            file://crosscompile_nm.patch \
            file://0001-configure.ac-replace-K5_AC_INIT-with-explicit-AC_INI.patch;striplevel=2 \
diff --git a/meta-oe/recipes-connectivity/libev/libev_4.33.bb b/meta-oe/recipes-connectivity/libev/libev_4.33.bb
index 3d05d32817..c4a3f8e0a5 100644
--- a/meta-oe/recipes-connectivity/libev/libev_4.33.bb
+++ b/meta-oe/recipes-connectivity/libev/libev_4.33.bb
@@ -4,7 +4,7 @@ HOMEPAGE = "http://software.schmorp.de/pkg/libev.html"
 LICENSE = "BSD-2-Clause OR GPL-2.0-or-later"
 LIC_FILES_CHKSUM = "file://LICENSE;md5=d6ad416afd040c90698edcdf1cbee347"
 
-SRC_URI = "http://dist.schmorp.de/libev/Attic/${BP}.tar.gz"
+SRC_URI = "https://dist.schmorp.de/libev/Attic/${BP}.tar.gz"
 SRC_URI[sha256sum] = "507eb7b8d1015fbec5b935f34ebed15bf346bed04a11ab82b8eee848c4205aea"
 
 inherit autotools
diff --git a/meta-oe/recipes-connectivity/obexftp/obexftp_0.24.2.bb b/meta-oe/recipes-connectivity/obexftp/obexftp_0.24.2.bb
index 1ee52a44d1..c6a0aa5d30 100644
--- a/meta-oe/recipes-connectivity/obexftp/obexftp_0.24.2.bb
+++ b/meta-oe/recipes-connectivity/obexftp/obexftp_0.24.2.bb
@@ -6,7 +6,7 @@ LIC_FILES_CHKSUM = "file://LGPL-2.1.txt;md5=4fbd65380cdd255951079008b364516c \
                    "
 
 DEPENDS += "openobex obexftp-native"
-SRC_URI = "http://downloads.sourceforge.net/openobex/${BP}-Source.tar.gz \
+SRC_URI = "https://downloads.sourceforge.net/openobex/${BP}-Source.tar.gz \
            file://Remove_some_printf_in_obexftpd.patch \
            file://0001-apps-CMakeLists.txt-Explicitly-link-libbfb-and-libmu.patch \
            file://make_fuse_swig_optional.patch \
diff --git a/meta-oe/recipes-connectivity/rfkill/rfkill_1.0.bb b/meta-oe/recipes-connectivity/rfkill/rfkill_1.0.bb
index c9c0738abe..d1e6638cd0 100644
--- a/meta-oe/recipes-connectivity/rfkill/rfkill_1.0.bb
+++ b/meta-oe/recipes-connectivity/rfkill/rfkill_1.0.bb
@@ -4,7 +4,7 @@ SECTION = "base"
 LICENSE = "0BSD"
 LIC_FILES_CHKSUM = "file://COPYING;md5=c6036d0eb7edbfced28c4160e5d3fa94"
 
-SRC_URI = "http://www.kernel.org/pub/software/network/${BPN}/${BP}.tar.xz \
+SRC_URI = "https://www.kernel.org/pub/software/network/${BPN}/${BP}.tar.xz \
            file://0001-rfkill-makefile-don-t-use-t-the-OE-install-wrapper-d.patch \
            file://dont.call.git.rev-parse.on.parent.dir.patch"
 
diff --git a/meta-oe/recipes-connectivity/smstools3/smstools3_3.1.21.bb b/meta-oe/recipes-connectivity/smstools3/smstools3_3.1.21.bb
index e5a3f88867..8239423d13 100644
--- a/meta-oe/recipes-connectivity/smstools3/smstools3_3.1.21.bb
+++ b/meta-oe/recipes-connectivity/smstools3/smstools3_3.1.21.bb
@@ -5,7 +5,7 @@ LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://LICENSE;md5=4d21efa1bb2a186360dde4035f860682"
 HOMEPAGE = "http://smstools3.kekekasvi.com"
 
-SRC_URI = "http://smstools3.kekekasvi.com/packages/${BP}.tar.gz \
+SRC_URI = "https://smstools3.kekekasvi.com/packages/${BP}.tar.gz \
            file://sms_binpath.patch \
            file://scripts_no_bash.patch \
            file://0001-Make-extern-declarations-to-avoid-duplicate-var-defi.patch \
diff --git a/meta-oe/recipes-connectivity/telepathy/telepathy-glib_0.24.2.bb b/meta-oe/recipes-connectivity/telepathy/telepathy-glib_0.24.2.bb
index 7c56b6a716..442c93c9b0 100644
--- a/meta-oe/recipes-connectivity/telepathy/telepathy-glib_0.24.2.bb
+++ b/meta-oe/recipes-connectivity/telepathy/telepathy-glib_0.24.2.bb
@@ -4,7 +4,7 @@ HOMEPAGE = "http://telepathy.freedesktop.org/wiki/"
 DEPENDS = "glib-2.0 dbus hostpython-runtime-native dbus-native dbus-glib libxslt-native"
 LICENSE = "LGPL-2.1-or-later"
 
-SRC_URI = "http://telepathy.freedesktop.org/releases/telepathy-glib/${BP}.tar.gz"
+SRC_URI = "https://telepathy.freedesktop.org/releases/telepathy-glib/${BP}.tar.gz"
 SRC_URI[sha256sum] = "b0a374d771cdd081125f38c3abd079657642301c71a543d555e2bf21919273f0"
 
 LIC_FILES_CHKSUM = "file://COPYING;md5=e413d83db6ee8f2c8e6055719096a48e"
diff --git a/meta-oe/recipes-connectivity/zeromq/zeromq_4.3.5.bb b/meta-oe/recipes-connectivity/zeromq/zeromq_4.3.5.bb
index 5aa2013219..34c336afee 100644
--- a/meta-oe/recipes-connectivity/zeromq/zeromq_4.3.5.bb
+++ b/meta-oe/recipes-connectivity/zeromq/zeromq_4.3.5.bb
@@ -6,7 +6,7 @@ LIC_FILES_CHKSUM = "file://LICENSE;md5=9741c346eef56131163e13b9db1241b3"
 PACKAGECONFIG ??= "libsodium"
 PACKAGECONFIG[libsodium] = "-DWITH_LIBSODIUM=ON,-DWITH_LIBSODIUM=OFF, libsodium"
 
-SRC_URI = "http://github.com/zeromq/libzmq/releases/download/v${PV}/zeromq-${PV}.tar.gz \
+SRC_URI = "https://github.com/zeromq/libzmq/releases/download/v${PV}/zeromq-${PV}.tar.gz \
     file://0001-CMakeLists-txt-Avoid-host-specific-path-to-libsodium.patch \
     file://0002-cmake_minimum_required-before-project.patch \
     file://0003-set-upper-bound-in-cmake_minimum_required.patch \
diff --git a/meta-oe/recipes-core/plymouth/plymouth_26.134.222.bb b/meta-oe/recipes-core/plymouth/plymouth_26.134.222.bb
index 42ad983df1..88f22f52f2 100644
--- a/meta-oe/recipes-core/plymouth/plymouth_26.134.222.bb
+++ b/meta-oe/recipes-core/plymouth/plymouth_26.134.222.bb
@@ -9,7 +9,7 @@ LICENSE = "GPL-2.0-or-later"
 LIC_FILES_CHKSUM = "file://COPYING;md5=94d55d512a9ba36caa9b7df079bae19f"
 
 SRC_URI = " \
-    http://www.freedesktop.org/software/plymouth/releases/${BPN}-${PV}.tar.xz \
+    https://www.freedesktop.org/software/plymouth/releases/${BPN}-${PV}.tar.xz \
     file://0001-Make-full-path-to-systemd-tty-ask-password-agent-con.patch \
     file://0001-Drop-libdl-references.patch \
     file://0001-Avoid-linking-to-plymouth_logo_file.patch \
diff --git a/meta-oe/recipes-crypto/fsverity-utils/fsverity-utils_1.7.bb b/meta-oe/recipes-crypto/fsverity-utils/fsverity-utils_1.7.bb
index 2f82518e11..5f04858685 100644
--- a/meta-oe/recipes-crypto/fsverity-utils/fsverity-utils_1.7.bb
+++ b/meta-oe/recipes-crypto/fsverity-utils/fsverity-utils_1.7.bb
@@ -10,7 +10,7 @@ LICENSE = "MIT"
 LIC_FILES_CHKSUM = "file://LICENSE;md5=bc974d217b525ea216a336adb73e1220"
 
 SRCREV = "96d12bd0d34a034d6e0b85512422f0d6df3c7c4a"
-SRC_URI = "git://git.kernel.org/pub/scm/fs/fsverity/fsverity-utils.git;branch=master"
+SRC_URI = "git://git.kernel.org/pub/scm/fs/fsverity/fsverity-utils.git;protocol=https;branch=master"
 
 
 DEPENDS = "openssl"
diff --git a/meta-oe/recipes-devtools/cgdb/cgdb_0.8.0.bb b/meta-oe/recipes-devtools/cgdb/cgdb_0.8.0.bb
index fbd3618b4f..d4392f963c 100644
--- a/meta-oe/recipes-devtools/cgdb/cgdb_0.8.0.bb
+++ b/meta-oe/recipes-devtools/cgdb/cgdb_0.8.0.bb
@@ -9,7 +9,7 @@ DEPENDS = "flex-native readline ncurses"
 
 inherit autotools texinfo
 
-SRC_URI = "http://cgdb.me/files/${BP}.tar.gz \
+SRC_URI = "https://cgdb.me/files/${BP}.tar.gz \
            file://0001-cgdb-Do-not-search-for-cgdb.txt-in-build-dir.patch"
 SRC_URI[sha256sum] = "0d38b524d377257b106bad6d856d8ae3304140e1ee24085343e6ddf1b65811f1"
 
diff --git a/meta-oe/recipes-devtools/cpuid/cpuid_20260503.bb b/meta-oe/recipes-devtools/cpuid/cpuid_20260503.bb
index ece8aacad8..ebec5ea7ee 100644
--- a/meta-oe/recipes-devtools/cpuid/cpuid_20260503.bb
+++ b/meta-oe/recipes-devtools/cpuid/cpuid_20260503.bb
@@ -7,7 +7,7 @@ HOMEPAGE = "http://www.etallen.com/cpuid.html"
 LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://LICENSE;md5=b234ee4d69f5fce4486a80fdaf4a4263"
 
-SRC_URI = "http://www.etallen.com/${BPN}/${BP}.src.tar.gz \
+SRC_URI = "https://www.etallen.com/${BPN}/${BP}.src.tar.gz \
            file://0001-Makefile-update-the-hardcode-path-to-bindir-mandir.patch \
            "
 SRC_URI[sha256sum] = "8ee10fb48d4aa20c484a75d6852883710286ed2975c314bda6d0b0383908cbfe"
diff --git a/meta-oe/recipes-devtools/cscope/cscope_15.9.bb b/meta-oe/recipes-devtools/cscope/cscope_15.9.bb
index 7bcc5e65e4..ab5646324d 100644
--- a/meta-oe/recipes-devtools/cscope/cscope_15.9.bb
+++ b/meta-oe/recipes-devtools/cscope/cscope_15.9.bb
@@ -18,7 +18,7 @@ inherit autotools
 
 DEPENDS += "ncurses"
 
-SRC_URI = "http://downloads.sourceforge.net/project/cscope/cscope/v${PV}/${BP}.tar.gz"
+SRC_URI = "https://downloads.sourceforge.net/project/cscope/cscope/v${PV}/${BP}.tar.gz"
 
 SRC_URI[sha256sum] = "c5505ae075a871a9cd8d9801859b0ff1c09782075df281c72c23e72115d9f159"
 
diff --git a/meta-oe/recipes-devtools/dmalloc/dmalloc_5.6.5.bb b/meta-oe/recipes-devtools/dmalloc/dmalloc_5.6.5.bb
index 7672d6e399..818beb4b83 100644
--- a/meta-oe/recipes-devtools/dmalloc/dmalloc_5.6.5.bb
+++ b/meta-oe/recipes-devtools/dmalloc/dmalloc_5.6.5.bb
@@ -17,7 +17,7 @@ LIC_FILES_CHKSUM = "file://dmalloc.c;beginline=4;endline=17;md5=26436803f036fe80
 
 SECTION = "libs"
 
-SRC_URI = "http://dmalloc.com/releases/dmalloc-${PV}.tgz \
+SRC_URI = "https://dmalloc.com/releases/dmalloc-${PV}.tgz \
            file://02-Makefile.in.patch \
            file://03-threads.patch \
            file://13-fix-ldflags-in-makefile.patch \
diff --git a/meta-oe/recipes-devtools/gst-editing-services/gst-editing-services_1.28.9.bb b/meta-oe/recipes-devtools/gst-editing-services/gst-editing-services_1.28.9.bb
index d90169639c..b389faaf8c 100644
--- a/meta-oe/recipes-devtools/gst-editing-services/gst-editing-services_1.28.9.bb
+++ b/meta-oe/recipes-devtools/gst-editing-services/gst-editing-services_1.28.9.bb
@@ -17,7 +17,7 @@ inherit meson pkgconfig upstream-version-is-even gobject-introspection features_
 
 EXTRA_OEMESON = "-Dvalidate=disabled"
 
-SRC_URI = "http://gstreamer.freedesktop.org/src/gst-editing-services/gst-editing-services-${PV}.tar.xz"
+SRC_URI = "https://gstreamer.freedesktop.org/src/gst-editing-services/gst-editing-services-${PV}.tar.xz"
 SRC_URI[sha256sum] = "23caf8439ba063091da226e7a1774915848105ff47ebdbe7773fffa21a094692"
 
 PACKAGES += "gst-validate-launcher libges"
diff --git a/meta-oe/recipes-devtools/icon-slicer/icon-slicer_0.3.bb b/meta-oe/recipes-devtools/icon-slicer/icon-slicer_0.3.bb
index f9ae4de0fb..cc7e0c98bc 100644
--- a/meta-oe/recipes-devtools/icon-slicer/icon-slicer_0.3.bb
+++ b/meta-oe/recipes-devtools/icon-slicer/icon-slicer_0.3.bb
@@ -3,7 +3,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=94d55d512a9ba36caa9b7df079bae19f"
 
 DEPENDS = "gdk-pixbuf popt xcursorgen"
 
-SRC_URI = "http://freedesktop.org/software/${BPN}/releases/${BPN}-${PV}.tar.gz \
+SRC_URI = "https://freedesktop.org/software/${BPN}/releases/${BPN}-${PV}.tar.gz \
            file://0001-Makefile.am-no-examples.patch \
            file://hotspotfix.patch \
            "
diff --git a/meta-oe/recipes-devtools/lapack/lapack_3.12.1.bb b/meta-oe/recipes-devtools/lapack/lapack_3.12.1.bb
index 63069b4b83..14945f51a8 100644
--- a/meta-oe/recipes-devtools/lapack/lapack_3.12.1.bb
+++ b/meta-oe/recipes-devtools/lapack/lapack_3.12.1.bb
@@ -1,5 +1,5 @@
 SUMMARY = "Linear Algebra PACKage"
-URL = "http://www.netlib.org/lapack"
+URL = "https://www.netlib.org/lapack"
 LICENSE = "BSD-3-Clause"
 LIC_FILES_CHKSUM = "file://LICENSE;md5=d0e7a458f9fcbf0a3ba97cef3128b85d"
 
diff --git a/meta-oe/recipes-devtools/libabigail/libabigail_3.0.bb b/meta-oe/recipes-devtools/libabigail/libabigail_3.0.bb
index ebae94f5d7..46ef86cbe0 100644
--- a/meta-oe/recipes-devtools/libabigail/libabigail_3.0.bb
+++ b/meta-oe/recipes-devtools/libabigail/libabigail_3.0.bb
@@ -4,7 +4,7 @@ HOMEPAGE = "https://sourceware.org/libabigail/"
 LICENSE = "Apache-2.0 WITH LLVM-exception"
 LIC_FILES_CHKSUM = "file://LICENSE.txt;md5=0bcd48c3bdfef0c9d9fd17726e4b7dab"
 
-SRC_URI = "http://mirrors.kernel.org/sourceware/${BPN}/${BP}.tar.xz \
+SRC_URI = "https://mirrors.kernel.org/sourceware/${BPN}/${BP}.tar.xz \
            file://0001-Link-tools-with-argp-standalone-when-the-C-library-l.patch \
            file://0002-configure-Use-pkg-config-cflags-for-elfutils-header-.patch \
            "
diff --git a/meta-oe/recipes-devtools/luajit/luajit_git.bb b/meta-oe/recipes-devtools/luajit/luajit_git.bb
index 8c23b9b911..6affc17260 100644
--- a/meta-oe/recipes-devtools/luajit/luajit_git.bb
+++ b/meta-oe/recipes-devtools/luajit/luajit_git.bb
@@ -3,7 +3,7 @@ LICENSE = "MIT"
 LIC_FILES_CHKSUM = "file://COPYRIGHT;md5=a2c43bf4a9ea63755af2131b0ae59ff3"
 HOMEPAGE = "http://luajit.org"
 
-FORK ?= "git://luajit.org/git/luajit-2.0.git;protocol=http;branch=v2.1"
+FORK ?= "git://luajit.org/git/luajit-2.0.git;protocol=https;branch=v2.1"
 FORK:riscv64 = "git://github.com/plctlab/LuaJIT.git;protocol=https;branch=v2.1-riscv64"
 SRC_URI = "${FORK} \
            file://0001-Do-not-strip-automatically-this-leaves-the-stripping.patch \
diff --git a/meta-oe/recipes-devtools/memstat/memstat_1.0.bb b/meta-oe/recipes-devtools/memstat/memstat_1.0.bb
index a0b4d0b9cc..c66888d197 100644
--- a/meta-oe/recipes-devtools/memstat/memstat_1.0.bb
+++ b/meta-oe/recipes-devtools/memstat/memstat_1.0.bb
@@ -12,7 +12,7 @@ S = "${UNPACKDIR}/memstattool"
 
 LIC_FILES_CHKSUM = "file://debian/copyright;md5=87be186443b1ac2cfa466f475e1ee0cb"
 
-SRC_URI = "http://sourceforge.net/projects/memstattool/files/memstat_${PV}.tar.gz \
+SRC_URI = "https://sourceforge.net/projects/memstattool/files/memstat_${PV}.tar.gz \
            file://0001-Include-limits.h-for-PATH_MAX-definition.patch \
            file://0001-makefile-Do-not-override-cflags.patch \
            "
diff --git a/meta-oe/recipes-devtools/memtool/memtool_2018.03.0.bb b/meta-oe/recipes-devtools/memtool/memtool_2018.03.0.bb
index 1e2e93bcd5..5e9e06ee78 100644
--- a/meta-oe/recipes-devtools/memtool/memtool_2018.03.0.bb
+++ b/meta-oe/recipes-devtools/memtool/memtool_2018.03.0.bb
@@ -14,7 +14,7 @@ LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=b234ee4d69f5fce4486a80fdaf4a4263"
 
 SRC_URI = " \
-    http://www.pengutronix.de/software/memtool/downloads/memtool-${PV}.tar.xz \
+    https://www.pengutronix.de/software/memtool/downloads/memtool-${PV}.tar.xz \
     file://run-ptest \
     file://test_read_write_plainfiles.sh \
 "
diff --git a/meta-oe/recipes-devtools/mpich/mpich_5.0.2.bb b/meta-oe/recipes-devtools/mpich/mpich_5.0.2.bb
index ade5938dd5..6e939a0085 100644
--- a/meta-oe/recipes-devtools/mpich/mpich_5.0.2.bb
+++ b/meta-oe/recipes-devtools/mpich/mpich_5.0.2.bb
@@ -5,7 +5,7 @@ SECTION = "devel"
 LICENSE = "BSD-2-Clause"
 LIC_FILES_CHKSUM = "file://COPYRIGHT;md5=3a296dfb961b957b0e8adf67d8478d3d"
 
-SRC_URI = "http://www.mpich.org/static/downloads/${PV}/mpich-${PV}.tar.gz"
+SRC_URI = "https://www.mpich.org/static/downloads/${PV}/mpich-${PV}.tar.gz"
 SRC_URI[sha256sum] = "928c2f18d350a91443fe8024ad01ce2c6009e9c551e0a73e797fc567f119137d"
 
 RDEPENDS:${PN} += "bash perl libxml2"
diff --git a/meta-oe/recipes-devtools/openocd/openocd_git.bb b/meta-oe/recipes-devtools/openocd/openocd_git.bb
index 90b42cfac6..59fe4465c9 100644
--- a/meta-oe/recipes-devtools/openocd/openocd_git.bb
+++ b/meta-oe/recipes-devtools/openocd/openocd_git.bb
@@ -9,10 +9,10 @@ MIRRORS += " \
 "
 
 SRC_URI = " \
-    git://repo.or.cz/openocd.git;protocol=http;name=openocd;branch=master \
-    git://repo.or.cz/r/git2cl.git;protocol=http;destsuffix=tools/git2cl;name=git2cl;branch=master \
+    git://repo.or.cz/openocd.git;protocol=https;name=openocd;branch=master \
+    git://repo.or.cz/r/git2cl.git;protocol=https;destsuffix=tools/git2cl;name=git2cl;branch=master \
     git://github.com/msteveb/jimtcl.git;protocol=https;destsuffix=${BB_GIT_DEFAULT_DESTSUFFIX}/jimtcl;name=jimtcl;branch=master \
-    git://repo.or.cz/r/libjaylink.git;protocol=http;destsuffix=${BB_GIT_DEFAULT_DESTSUFFIX}/src/jtag/drivers/libjaylink;name=libjaylink;branch=master \
+    git://repo.or.cz/r/libjaylink.git;protocol=https;destsuffix=${BB_GIT_DEFAULT_DESTSUFFIX}/src/jtag/drivers/libjaylink;name=libjaylink;branch=master \
     file://0001-tcl-board-ti_-_swd_native.cfg-Add-support-for-direct.patch \
     file://0002-tcl-target-ti_k3.cfg-Add-support-for-direct-memory-a.patch \
 "
diff --git a/meta-oe/recipes-devtools/pahole/pahole_1.32.bb b/meta-oe/recipes-devtools/pahole/pahole_1.32.bb
index 68797fc7ec..4e537f3ed8 100644
--- a/meta-oe/recipes-devtools/pahole/pahole_1.32.bb
+++ b/meta-oe/recipes-devtools/pahole/pahole_1.32.bb
@@ -10,7 +10,7 @@ PACKAGE_ARCH = "${MACHINE_ARCH}"
 COMPATIBLE_HOST = "(x86_64|i.86|arm|aarch64|riscv64|powerpc|powerpc64|mips64).*-linux"
 
 SRCREV = "fa725d687ce3a712ef296b46bc63ea57ef466014"
-SRC_URI = "git://git.kernel.org/pub/scm/devel/pahole/pahole.git;branch=master;tag=v${PV} \
+SRC_URI = "git://git.kernel.org/pub/scm/devel/pahole/pahole.git;protocol=https;branch=master;tag=v${PV} \
            file://0001-Use-usr-bin-env-python3-instead-of-just-usr-bin-pyth.patch \
            file://0001-dutil-Split-the-objcopy-command-into-words-in-exec_o.patch \
            "
diff --git a/meta-oe/recipes-devtools/perl/libconfig-general-perl_2.69.bb b/meta-oe/recipes-devtools/perl/libconfig-general-perl_2.69.bb
index a3bb37e17c..f762369c6c 100644
--- a/meta-oe/recipes-devtools/perl/libconfig-general-perl_2.69.bb
+++ b/meta-oe/recipes-devtools/perl/libconfig-general-perl_2.69.bb
@@ -6,7 +6,7 @@ LIC_FILES_CHKSUM = "file://README;beginline=90;endline=90;md5=53fe13727e61798809
 
 SRCNAME = "Config-General"
 
-SRC_URI = "http://search.cpan.org/CPAN/authors/id/T/TL/TLINDEN/${SRCNAME}-${PV}.tar.gz"
+SRC_URI = "https://search.cpan.org/CPAN/authors/id/T/TL/TLINDEN/${SRCNAME}-${PV}.tar.gz"
 
 SRC_URI[sha256sum] = "6538a47e6950bca0b0b6ac4c69a7a5e915fc52cf060346d935f16570fec86d43"
 
diff --git a/meta-oe/recipes-devtools/xerces-c/xerces-c_3.3.0.bb b/meta-oe/recipes-devtools/xerces-c/xerces-c_3.3.0.bb
index 0a3fbf5b93..5ca53d40f6 100644
--- a/meta-oe/recipes-devtools/xerces-c/xerces-c_3.3.0.bb
+++ b/meta-oe/recipes-devtools/xerces-c/xerces-c_3.3.0.bb
@@ -11,7 +11,7 @@ LIC_FILES_CHKSUM = "file://LICENSE;md5=3b83ef96387f14655fc854ddc3c6bd57"
 
 CVE_PRODUCT = "xerces-c++"
 
-SRC_URI = "http://archive.apache.org/dist/xerces/c/3/sources/${BP}.tar.bz2 \
+SRC_URI = "https://archive.apache.org/dist/xerces/c/3/sources/${BP}.tar.bz2 \
     file://0001-aclocal.m4-don-t-use-full-path-of-with_curl-in-xerce.patch \
 "
 SRC_URI[sha256sum] = "ef752578587e26013a933f16d76305c9b43ca32f869e3d3426986e03efb01d64"
diff --git a/meta-oe/recipes-extended/liblogging/liblogging_1.0.8.bb b/meta-oe/recipes-extended/liblogging/liblogging_1.0.8.bb
index 54c3f357d4..c703d2994b 100644
--- a/meta-oe/recipes-extended/liblogging/liblogging_1.0.8.bb
+++ b/meta-oe/recipes-extended/liblogging/liblogging_1.0.8.bb
@@ -10,7 +10,7 @@ journal)."
 SECTION = "libs"
 LICENSE = "BSD-2-Clause"
 LIC_FILES_CHKSUM = "file://COPYING;md5=63fe03535d83726f5655072502bef1bc"
-SRC_URI = "http://download.rsyslog.com/${BPN}/${BPN}-${PV}.tar.gz"
+SRC_URI = "https://download.rsyslog.com/${BPN}/${BPN}-${PV}.tar.gz"
 
 SRC_URI[sha256sum] = "6449b7bb75dc282ec6bf1b98a753c950746ea5b190ec9aee097881e4dc5c4bf1"
 
diff --git a/meta-oe/recipes-extended/libserialport/libserialport_0.1.2.bb b/meta-oe/recipes-extended/libserialport/libserialport_0.1.2.bb
index 71dc33da90..5eebce3af5 100644
--- a/meta-oe/recipes-extended/libserialport/libserialport_0.1.2.bb
+++ b/meta-oe/recipes-extended/libserialport/libserialport_0.1.2.bb
@@ -6,6 +6,6 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=e6a600fd5e1d9cbde2d983680233ad02"
 
 inherit autotools
 
-SRC_URI = "http://sigrok.org/download/source/libserialport/libserialport-${PV}.tar.gz"
+SRC_URI = "https://sigrok.org/download/source/libserialport/libserialport-${PV}.tar.gz"
 
 SRC_URI[sha256sum] = "5deb92b5ca72c0347b07b786848350deca2dcfd975ce613b8e0e1d947a4b4ca9"
diff --git a/meta-oe/recipes-extended/pam/pam-ssh-agent-auth_0.10.3.bb b/meta-oe/recipes-extended/pam/pam-ssh-agent-auth_0.10.3.bb
index 0f2055c5ca..c2b7e80367 100644
--- a/meta-oe/recipes-extended/pam/pam-ssh-agent-auth_0.10.3.bb
+++ b/meta-oe/recipes-extended/pam/pam-ssh-agent-auth_0.10.3.bb
@@ -7,7 +7,7 @@ LIC_FILES_CHKSUM = "file://LICENSE.OpenSSL;md5=8ab01146141ded59b75f8ba7811ed05a
                     file://OPENSSH_LICENSE;md5=7ae09218173be1643c998a4b71027f9b \
 "
 
-SRC_URI = "http://sourceforge.net/projects/pamsshagentauth/files/pam_ssh_agent_auth/v${PV}/pam_ssh_agent_auth-${PV}.tar.bz2 \
+SRC_URI = "https://sourceforge.net/projects/pamsshagentauth/files/pam_ssh_agent_auth/v${PV}/pam_ssh_agent_auth-${PV}.tar.bz2 \
            file://0001-Adapt-to-OpenSSL-1.1.1.patch \
            file://0002-Check-against-the-correct-OPENSSL_VERSION_NUMBER.patch \
            file://0001-configure-Include-stdio.h-for-printf.patch \
diff --git a/meta-oe/recipes-extended/rarpd/rarpd_ss981107.bb b/meta-oe/recipes-extended/rarpd/rarpd_ss981107.bb
index 2eef885428..2f8fc34da9 100644
--- a/meta-oe/recipes-extended/rarpd/rarpd_ss981107.bb
+++ b/meta-oe/recipes-extended/rarpd/rarpd_ss981107.bb
@@ -9,7 +9,7 @@ You should install rarpd if you want to set up a RARP server on your \
 network."
 SECTION = "System Environment/Daemons"
 
-SRC_URI = "http://pkgs.fedoraproject.org/repo/pkgs/${BPN}/${BP}.tar.gz/be2a88f8ccddf2a40ac484cb3294fedc/${BP}.tar.gz"
+SRC_URI = "https://pkgs.fedoraproject.org/repo/pkgs/${BPN}/${BP}.tar.gz/be2a88f8ccddf2a40ac484cb3294fedc/${BP}.tar.gz"
 SRC_URI[sha256sum] = "4d6145d435a5d8b567b9798620f57f9b0a464078a1deba267958f168fbe776e6"
 # Snapshot ss981107 from the Fedora lookaside cache; upstream is long dead and
 # there is no release listing to check.
diff --git a/meta-oe/recipes-extended/redis/redis_8.12.2.bb b/meta-oe/recipes-extended/redis/redis_8.12.2.bb
index 8746c6f611..d7c6bd254d 100644
--- a/meta-oe/recipes-extended/redis/redis_8.12.2.bb
+++ b/meta-oe/recipes-extended/redis/redis_8.12.2.bb
@@ -6,7 +6,7 @@ LICENSE = "AGPL-3.0-only OR LicenseRef-RSAL-2 OR SSPL-1.0"
 LIC_FILES_CHKSUM = "file://LICENSE.txt;md5=9f1da87999fb281d8a9e3e3b2d0403b4"
 DEPENDS = "readline lua ncurses"
 
-SRC_URI = "http://download.redis.io/releases/${BP}.tar.gz \
+SRC_URI = "https://download.redis.io/releases/${BP}.tar.gz \
            file://redis.conf \
            file://init-redis-server \
            file://redis.service \
diff --git a/meta-oe/recipes-extended/sblim-sfc-common/sblim-sfc-common_1.0.1.bb b/meta-oe/recipes-extended/sblim-sfc-common/sblim-sfc-common_1.0.1.bb
index 03d8d4940c..cc8be82a7f 100644
--- a/meta-oe/recipes-extended/sblim-sfc-common/sblim-sfc-common_1.0.1.bb
+++ b/meta-oe/recipes-extended/sblim-sfc-common/sblim-sfc-common_1.0.1.bb
@@ -10,7 +10,7 @@ SECTION = "Development/Libraries"
 DEPENDS = "cmpi-bindings"
 
 S = "${UNPACKDIR}/sblim-sfcCommon-${PV}"
-SRC_URI = "http://downloads.sourceforge.net/sblim/sblim-sfcCommon-${PV}.tar.bz2"
+SRC_URI = "https://downloads.sourceforge.net/sblim/sblim-sfcCommon-${PV}.tar.bz2"
 SRC_URI[sha256sum] = "b9b1037173d6ae0181c3bd5a316ddab5afd6a342ad0dbdc18e940fc0ad2c3297"
 
 UPSTREAM_CHECK_URI = "https://sourceforge.net/projects/sblim/files/sblim-sfcCommon/"
diff --git a/meta-oe/recipes-extended/sblim-sfcb/sblim-sfcb_1.4.9.bb b/meta-oe/recipes-extended/sblim-sfcb/sblim-sfcb_1.4.9.bb
index c5ac1f684b..7215c803bd 100644
--- a/meta-oe/recipes-extended/sblim-sfcb/sblim-sfcb_1.4.9.bb
+++ b/meta-oe/recipes-extended/sblim-sfcb/sblim-sfcb_1.4.9.bb
@@ -14,7 +14,7 @@ DEPENDS = "curl libpam openssl sblim-sfc-common unzip-native"
 inherit features_check
 REQUIRED_DISTRO_FEATURES = "pam"
 
-SRC_URI = "http://downloads.sourceforge.net/sblim/${BP}.tar.bz2 \
+SRC_URI = "https://downloads.sourceforge.net/sblim/${BP}.tar.bz2 \
            file://sfcb.service \
            file://sblim-sfcb-1.3.9-sfcbrepos-schema-location.patch \
            file://sblim-sfcb-1.3.15-fix-provider-debugging.patch \
diff --git a/meta-oe/recipes-extended/scsirastools/scsirastools_1.6.6.bb b/meta-oe/recipes-extended/scsirastools/scsirastools_1.6.6.bb
index 85e645c315..711c608c31 100644
--- a/meta-oe/recipes-extended/scsirastools/scsirastools_1.6.6.bb
+++ b/meta-oe/recipes-extended/scsirastools/scsirastools_1.6.6.bb
@@ -10,7 +10,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=687ea108478d26152ae46eb29d9d1545"
 
 DEPENDS += "groff-native"
 
-SRC_URI = "http://prdownloads.sourceforge.net/scsirastools/scsirastools-${PV}.tar.gz \
+SRC_URI = "https://prdownloads.sourceforge.net/scsirastools/scsirastools-${PV}.tar.gz \
            file://mdadm.patch;apply=no \
            file://print-format.patch \
 "
diff --git a/meta-oe/recipes-extended/sgpio/sgpio_1.2.1.bb b/meta-oe/recipes-extended/sgpio/sgpio_1.2.1.bb
index 9754ae49db..707c5e178e 100644
--- a/meta-oe/recipes-extended/sgpio/sgpio_1.2.1.bb
+++ b/meta-oe/recipes-extended/sgpio/sgpio_1.2.1.bb
@@ -2,7 +2,7 @@ SUMMARY = "SGPIO captive backplane tool"
 HOMEPAGE = "http://sources.redhat.com/lvm2/wiki/DMRAID_Eventing"
 DESCRIPTION = "Intel SGPIO enclosure management utility"
 
-SRC_URI = "http://pkgs.fedoraproject.org/repo/pkgs/${BPN}/${BPN}-1.2-0.10-src.tar.gz/a417bf68da4e9bd79a4664c11d7debd1/${BPN}-1.2-0.10-src.tar.gz \
+SRC_URI = "https://pkgs.fedoraproject.org/repo/pkgs/${BPN}/${BPN}-1.2-0.10-src.tar.gz/a417bf68da4e9bd79a4664c11d7debd1/${BPN}-1.2-0.10-src.tar.gz \
            file://Makefile-error-fix.patch \
            file://0001-makefile-Add-LDFLAGS-to-linking-rule.patch \
            "
diff --git a/meta-oe/recipes-extended/sigrok/libsigrok_0.5.2.bb b/meta-oe/recipes-extended/sigrok/libsigrok_0.5.2.bb
index 1e63179e84..8cecbc4597 100644
--- a/meta-oe/recipes-extended/sigrok/libsigrok_0.5.2.bb
+++ b/meta-oe/recipes-extended/sigrok/libsigrok_0.5.2.bb
@@ -17,7 +17,7 @@ PACKAGECONFIG ??= "serialport ftdi usb"
 
 inherit autotools pkgconfig mime
 
-SRC_URI = "http://sigrok.org/download/source/libsigrok/libsigrok-${PV}.tar.gz"
+SRC_URI = "https://sigrok.org/download/source/libsigrok/libsigrok-${PV}.tar.gz"
 
 SRC_URI[sha256sum] = "4d341f90b6220d3e8cb251dacf726c41165285612248f2c52d15df4590a1ce3c"
 
diff --git a/meta-oe/recipes-extended/sigrok/libsigrokdecode_0.5.3.bb b/meta-oe/recipes-extended/sigrok/libsigrokdecode_0.5.3.bb
index 4ea2287e40..7ecb4336db 100644
--- a/meta-oe/recipes-extended/sigrok/libsigrokdecode_0.5.3.bb
+++ b/meta-oe/recipes-extended/sigrok/libsigrokdecode_0.5.3.bb
@@ -8,7 +8,7 @@ DEPENDS = "glib-2.0 python3"
 
 inherit autotools pkgconfig
 
-SRC_URI = "http://sigrok.org/download/source/libsigrokdecode/libsigrokdecode-${PV}.tar.gz \
+SRC_URI = "https://sigrok.org/download/source/libsigrokdecode/libsigrokdecode-${PV}.tar.gz \
            file://python39.patch \
            file://0001-configure.ac-add-py-3.10-support.patch \
            "
diff --git a/meta-oe/recipes-extended/sigrok/sigrok-cli_0.7.2.bb b/meta-oe/recipes-extended/sigrok/sigrok-cli_0.7.2.bb
index f9da51fe6c..2f738d9597 100644
--- a/meta-oe/recipes-extended/sigrok/sigrok-cli_0.7.2.bb
+++ b/meta-oe/recipes-extended/sigrok/sigrok-cli_0.7.2.bb
@@ -12,7 +12,7 @@ PACKAGECONFIG ??= "decode"
 
 inherit autotools pkgconfig mime-xdg
 
-SRC_URI = "http://sigrok.org/download/source/sigrok-cli/sigrok-cli-${PV}.tar.gz"
+SRC_URI = "https://sigrok.org/download/source/sigrok-cli/sigrok-cli-${PV}.tar.gz"
 SRC_URI[sha256sum] = "71d0443f36897bf565732dec206830dbea0f2789b6601cf10536b286d1140ab8"
 
 FILES:${PN} += "${datadir}/icons/hicolor"
diff --git a/meta-oe/recipes-extended/tipcutils/tipcutils_3.0.7.bb b/meta-oe/recipes-extended/tipcutils/tipcutils_3.0.7.bb
index ffb8e60105..7809cc5a82 100644
--- a/meta-oe/recipes-extended/tipcutils/tipcutils_3.0.7.bb
+++ b/meta-oe/recipes-extended/tipcutils/tipcutils_3.0.7.bb
@@ -2,7 +2,7 @@ SUMMARY = "Transparent Inter-Process Communication protocol"
 LICENSE = "BSD-3-Clause"
 LIC_FILES_CHKSUM = "file://LICENSE;md5=796417cb33987d462bc15155605a1861"
 
-SRC_URI = "git://git.code.sf.net/p/tipc/tipcutils;branch=master \
+SRC_URI = "git://git.code.sf.net/p/tipc/tipcutils;protocol=https;branch=master \
            file://tipcutils.conf \
            file://0001-include-sys-select.h-for-FD_-definitions.patch \
            file://0002-replace-non-standard-uint-with-unsigned-int.patch \
diff --git a/meta-oe/recipes-extended/tiptop/tiptop_2.3.2.bb b/meta-oe/recipes-extended/tiptop/tiptop_2.3.2.bb
index fe703c7e95..22d53016cf 100644
--- a/meta-oe/recipes-extended/tiptop/tiptop_2.3.2.bb
+++ b/meta-oe/recipes-extended/tiptop/tiptop_2.3.2.bb
@@ -4,7 +4,7 @@ LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=b234ee4d69f5fce4486a80fdaf4a4263"
 DEPENDS = "ncurses libxml2 bison-native flex-native"
 
-SRC_URI = "http://files.inria.fr/pacap/${BPN}/${BP}.tar.gz \
+SRC_URI = "https://files.inria.fr/pacap/${BPN}/${BP}.tar.gz \
            file://0001-Fix-build-when-S-B.patch \
            "
 SRC_URI[sha256sum] = "a14b1b59ea4856844e27bc4e22129b7906b8815afaf50a25ac60998dafcc93a7"
diff --git a/meta-oe/recipes-graphics/directfb/directfb-examples_1.7.0.bb b/meta-oe/recipes-graphics/directfb/directfb-examples_1.7.0.bb
index f4a257ce89..ca0209b6d8 100644
--- a/meta-oe/recipes-graphics/directfb/directfb-examples_1.7.0.bb
+++ b/meta-oe/recipes-graphics/directfb/directfb-examples_1.7.0.bb
@@ -7,7 +7,7 @@ SECTION = "libs"
 LICENSE = "MIT"
 
 SRC_URI = " \
-           http://downloads.yoctoproject.org/mirror/sources/DirectFB-examples-${PV}.tar.gz \
+           https://downloads.yoctoproject.org/mirror/sources/DirectFB-examples-${PV}.tar.gz \
            file://configure.in-Fix-string-argument-syntax.patch \
            file://0001-spacedream-Add-typecast-to-pthread_t-in-assignment.patch \
           "
diff --git a/meta-oe/recipes-graphics/directfb/directfb.inc b/meta-oe/recipes-graphics/directfb/directfb.inc
index 70e1280e2f..0b69660c71 100644
--- a/meta-oe/recipes-graphics/directfb/directfb.inc
+++ b/meta-oe/recipes-graphics/directfb/directfb.inc
@@ -11,7 +11,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=dcf3c825659e82539645da41a7908589"
 HOMEPAGE = "http://directfb.org"
 DEPENDS = "jpeg libpng"
 
-SRC_URI = "http://downloads.yoctoproject.org/mirror/sources/DirectFB-${PV}.tar.gz \
+SRC_URI = "https://downloads.yoctoproject.org/mirror/sources/DirectFB-${PV}.tar.gz \
            file://configurefix.patch \
            file://fusion.patch \
            file://bashism.patch \
diff --git a/meta-oe/recipes-graphics/gtkperf/gtkperf_0.40.bb b/meta-oe/recipes-graphics/gtkperf/gtkperf_0.40.bb
index 815c7985fa..b544650a9e 100644
--- a/meta-oe/recipes-graphics/gtkperf/gtkperf_0.40.bb
+++ b/meta-oe/recipes-graphics/gtkperf/gtkperf_0.40.bb
@@ -3,7 +3,7 @@ SECTION = "libs"
 LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=94d55d512a9ba36caa9b7df079bae19f"
 
-SRC_URI = "http://prdownloads.sourceforge.net/${BPN}/${BPN}_${PV}.tar.gz \
+SRC_URI = "https://prdownloads.sourceforge.net/${BPN}/${BPN}_${PV}.tar.gz \
            file://Makevars \
            file://0001-Include-stdlib.h-for-exit-API.patch \
            file://0002-timing.c-Fix-format-security-errors.patch \
diff --git a/meta-oe/recipes-graphics/gtkwave/gtkwave_3.3.128.bb b/meta-oe/recipes-graphics/gtkwave/gtkwave_3.3.128.bb
index 62ffafe08d..4f93a8a9a6 100644
--- a/meta-oe/recipes-graphics/gtkwave/gtkwave_3.3.128.bb
+++ b/meta-oe/recipes-graphics/gtkwave/gtkwave_3.3.128.bb
@@ -5,7 +5,7 @@ HOMEPAGE = "http://gtkwave.sourceforge.net/"
 LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=c5b1819073ecce49dec65a690b638c48"
 
-SRC_URI = "http://gtkwave.sourceforge.net/gtkwave-gtk3-${PV}.tar.gz"
+SRC_URI = "https://gtkwave.sourceforge.net/gtkwave-gtk3-${PV}.tar.gz"
 SRC_URI[sha256sum] = "817e197fc1808f8aac3543c2c2f9683cb01368c91192b8eae5af58070ef1d1f8"
 S = "${UNPACKDIR}/${BPN}-gtk3-${PV}"
 
diff --git a/meta-oe/recipes-graphics/libforms/libforms_1.2.5pre1.bb b/meta-oe/recipes-graphics/libforms/libforms_1.2.5pre1.bb
index d5200f5815..51ed99aaa5 100644
--- a/meta-oe/recipes-graphics/libforms/libforms_1.2.5pre1.bb
+++ b/meta-oe/recipes-graphics/libforms/libforms_1.2.5pre1.bb
@@ -4,7 +4,7 @@ HOMEPAGE = "http://savannah.nongnu.org/projects/xforms/"
 LICENSE = "LGPL-2.1-or-later"
 LIC_FILES_CHKSUM = "file://COPYING.LIB;md5=ade9a053df81f5b9408d2f4f5546df86"
 
-SRC_URI = "http://download.savannah.nongnu.org/releases/xforms/xforms-${PV}.tar.gz \
+SRC_URI = "https://download.savannah.nongnu.org/releases/xforms/xforms-${PV}.tar.gz \
            file://fix-link-to-xforms-man.patch \
            file://add-absolute-path-for-include-dir.patch \
            file://fix-path-fdesign_LDADD.patch \
diff --git a/meta-oe/recipes-graphics/libsdl/libsdl-gfx_2.0.27.bb b/meta-oe/recipes-graphics/libsdl/libsdl-gfx_2.0.27.bb
index d707b6c9b4..d6adea625f 100644
--- a/meta-oe/recipes-graphics/libsdl/libsdl-gfx_2.0.27.bb
+++ b/meta-oe/recipes-graphics/libsdl/libsdl-gfx_2.0.27.bb
@@ -5,7 +5,7 @@ LIC_FILES_CHKSUM = "file://LICENSE;md5=5d1de21f0b70830e299905eac3419084"
 
 DEPENDS = "libsdl"
 
-SRC_URI = "http://www.ferzkopp.net/Software/SDL_gfx-2.0/SDL_gfx-${PV}.tar.gz"
+SRC_URI = "https://www.ferzkopp.net/Software/SDL_gfx-2.0/SDL_gfx-${PV}.tar.gz"
 SRC_URI[sha256sum] = "dfb15ac5f8ce7a4952dc12d2aed9747518c5e6b335c0e31636d23f93c630f419"
 
 UPSTREAM_CHECK_URI = "https://sourceforge.net/projects/sdlgfx/files/"
diff --git a/meta-oe/recipes-graphics/libsdl/libsdl-image_1.2.12.bb b/meta-oe/recipes-graphics/libsdl/libsdl-image_1.2.12.bb
index b4b5047d73..51d7853b74 100644
--- a/meta-oe/recipes-graphics/libsdl/libsdl-image_1.2.12.bb
+++ b/meta-oe/recipes-graphics/libsdl/libsdl-image_1.2.12.bb
@@ -6,7 +6,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=613734b7586e1580ef944961c6d62227"
 
 DEPENDS = "tiff zlib libpng jpeg libsdl"
 
-SRC_URI = "http://www.libsdl.org/projects/SDL_image/release/SDL_image-${PV}.tar.gz \
+SRC_URI = "https://www.libsdl.org/projects/SDL_image/release/SDL_image-${PV}.tar.gz \
            file://0001-png-img-Fix-prototypes-of-callbacks.patch \
            file://configure.patch"
 SRC_URI[sha256sum] = "0b90722984561004de84847744d566809dbb9daf732a9e503b91a1b5a84e5699"
diff --git a/meta-oe/recipes-graphics/libsdl/libsdl-mixer_1.2.12.bb b/meta-oe/recipes-graphics/libsdl/libsdl-mixer_1.2.12.bb
index 0e462ee416..9310c6e7a8 100644
--- a/meta-oe/recipes-graphics/libsdl/libsdl-mixer_1.2.12.bb
+++ b/meta-oe/recipes-graphics/libsdl/libsdl-mixer_1.2.12.bb
@@ -4,7 +4,7 @@ DEPENDS = "libsdl flac libmikmod libvorbis"
 LICENSE = "Zlib"
 LIC_FILES_CHKSUM = "file://COPYING;md5=a37a47a0e579e461474cd03b9e05199d"
 
-SRC_URI = "http://www.libsdl.org/projects/SDL_mixer/release/SDL_mixer-${PV}.tar.gz \
+SRC_URI = "https://www.libsdl.org/projects/SDL_mixer/release/SDL_mixer-${PV}.tar.gz \
            file://configure.patch \
 "
 
diff --git a/meta-oe/recipes-graphics/libsdl/libsdl-ttf_2.0.11.bb b/meta-oe/recipes-graphics/libsdl/libsdl-ttf_2.0.11.bb
index 68a001858b..e03e356e17 100644
--- a/meta-oe/recipes-graphics/libsdl/libsdl-ttf_2.0.11.bb
+++ b/meta-oe/recipes-graphics/libsdl/libsdl-ttf_2.0.11.bb
@@ -4,7 +4,7 @@ DEPENDS = "libsdl freetype"
 LICENSE = "Zlib"
 LIC_FILES_CHKSUM = "file://COPYING;md5=22800d1b3701377aae0b61ee36f5c303"
 
-SRC_URI = "http://www.libsdl.org/projects/SDL_ttf/release/SDL_ttf-${PV}.tar.gz \
+SRC_URI = "https://www.libsdl.org/projects/SDL_ttf/release/SDL_ttf-${PV}.tar.gz \
            file://use.pkg-config.for.freetype2.patch \
 "
 SRC_URI[sha256sum] = "724cd895ecf4da319a3ef164892b72078bd92632a5d812111261cde248ebcdb7"
diff --git a/meta-oe/recipes-graphics/libsdl/libsdl2-image_2.8.12.bb b/meta-oe/recipes-graphics/libsdl/libsdl2-image_2.8.12.bb
index 7bc2cc60cd..9f0c03e9e0 100644
--- a/meta-oe/recipes-graphics/libsdl/libsdl2-image_2.8.12.bb
+++ b/meta-oe/recipes-graphics/libsdl/libsdl2-image_2.8.12.bb
@@ -6,7 +6,7 @@ LIC_FILES_CHKSUM = "file://LICENSE.txt;md5=fbb0010b2f7cf6e8a13bcac1ef4d2455"
 
 DEPENDS = "tiff zlib libpng jpeg virtual/libsdl2 libwebp"
 
-SRC_URI = "http://www.libsdl.org/projects/SDL_image/release/SDL2_image-${PV}.tar.gz"
+SRC_URI = "https://www.libsdl.org/projects/SDL_image/release/SDL2_image-${PV}.tar.gz"
 SRC_URI[sha256sum] = "393f5efb50536ec13ca4f4affb69cc9966d3c3f969e6c5e701faddf9f9785381"
 
 S = "${UNPACKDIR}/SDL2_image-${PV}"
diff --git a/meta-oe/recipes-graphics/libsdl/libsdl2-mixer_2.8.2.bb b/meta-oe/recipes-graphics/libsdl/libsdl2-mixer_2.8.2.bb
index e7d85c6743..0cd3f0e50c 100644
--- a/meta-oe/recipes-graphics/libsdl/libsdl2-mixer_2.8.2.bb
+++ b/meta-oe/recipes-graphics/libsdl/libsdl2-mixer_2.8.2.bb
@@ -4,7 +4,7 @@ DEPENDS = "virtual/libsdl2"
 LICENSE = "Zlib"
 LIC_FILES_CHKSUM = "file://LICENSE.txt;md5=fbb0010b2f7cf6e8a13bcac1ef4d2455"
 
-SRC_URI = "http://www.libsdl.org/projects/SDL_mixer/release/SDL2_mixer-${PV}.tar.gz"
+SRC_URI = "https://www.libsdl.org/projects/SDL_mixer/release/SDL2_mixer-${PV}.tar.gz"
 SRC_URI[sha256sum] = "938dff531d00ace2296557a6599abe6f34599e2f34f0a4a08a397e2ccac8b8f7"
 
 S = "${UNPACKDIR}/SDL2_mixer-${PV}"
diff --git a/meta-oe/recipes-graphics/libsdl/libsdl2-ttf_2.24.0.bb b/meta-oe/recipes-graphics/libsdl/libsdl2-ttf_2.24.0.bb
index eee22ba703..79be5bd9c2 100644
--- a/meta-oe/recipes-graphics/libsdl/libsdl2-ttf_2.24.0.bb
+++ b/meta-oe/recipes-graphics/libsdl/libsdl2-ttf_2.24.0.bb
@@ -4,7 +4,7 @@ DEPENDS = "virtual/libsdl2 freetype"
 LICENSE = "Zlib"
 LIC_FILES_CHKSUM = "file://LICENSE.txt;md5=fbb0010b2f7cf6e8a13bcac1ef4d2455"
 
-SRC_URI = "http://www.libsdl.org/projects/SDL_ttf/release/SDL2_ttf-${PV}.tar.gz"
+SRC_URI = "https://www.libsdl.org/projects/SDL_ttf/release/SDL2_ttf-${PV}.tar.gz"
 SRC_URI[sha256sum] = "0b2bf1e7b6568adbdbc9bb924643f79d9dedafe061fa1ed687d1d9ac4e453bfd"
 
 inherit cmake pkgconfig
diff --git a/meta-oe/recipes-graphics/libsdl/libsdl_1.2.15.bb b/meta-oe/recipes-graphics/libsdl/libsdl_1.2.15.bb
index 330553ac9c..9e4db9241d 100644
--- a/meta-oe/recipes-graphics/libsdl/libsdl_1.2.15.bb
+++ b/meta-oe/recipes-graphics/libsdl/libsdl_1.2.15.bb
@@ -11,7 +11,7 @@ LICENSE = "LGPL-2.1-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=27818cd7fd83877a8e3ef82b82798ef4"
 
 
-SRC_URI = "http://www.libsdl.org/release/SDL-${PV}.tar.gz \
+SRC_URI = "https://www.libsdl.org/release/SDL-${PV}.tar.gz \
            file://libsdl-1.2.15-xdata32.patch \
            file://pkgconfig.patch \
            file://0001-build-Pass-tag-CC-explictly-when-using-libtool.patch \
diff --git a/meta-oe/recipes-graphics/libsdl3/libsdl2-compat_2.32.70.bb b/meta-oe/recipes-graphics/libsdl3/libsdl2-compat_2.32.70.bb
index ccc9f4e62f..8bfa261c9b 100644
--- a/meta-oe/recipes-graphics/libsdl3/libsdl2-compat_2.32.70.bb
+++ b/meta-oe/recipes-graphics/libsdl3/libsdl2-compat_2.32.70.bb
@@ -10,7 +10,7 @@ SECTION = "libs"
 LICENSE = "Zlib"
 LIC_FILES_CHKSUM = "file://LICENSE.txt;md5=ca6eaff208365238403badb97aa6b3d2"
 
-SRC_URI = "http://www.libsdl.org/release/sdl2-compat-${PV}.tar.gz"
+SRC_URI = "https://www.libsdl.org/release/sdl2-compat-${PV}.tar.gz"
 SRC_URI[sha256sum] = "998fa62557eb46ffe7e5c3e2c123bc332f7df9d9f593b3ceed88ed1158428a44"
 S = "${UNPACKDIR}/sdl2-compat-${PV}"
 
diff --git a/meta-oe/recipes-graphics/libsdl3/libsdl3-ttf_3.2.2.bb b/meta-oe/recipes-graphics/libsdl3/libsdl3-ttf_3.2.2.bb
index 1f82f95d65..41fab26cb8 100644
--- a/meta-oe/recipes-graphics/libsdl3/libsdl3-ttf_3.2.2.bb
+++ b/meta-oe/recipes-graphics/libsdl3/libsdl3-ttf_3.2.2.bb
@@ -4,7 +4,7 @@ DEPENDS = "libsdl3 freetype"
 LICENSE = "Zlib"
 LIC_FILES_CHKSUM = "file://LICENSE.txt;md5=fbb0010b2f7cf6e8a13bcac1ef4d2455"
 
-SRC_URI = "http://www.libsdl.org/projects/SDL_ttf/release/SDL3_ttf-${PV}.tar.gz \
+SRC_URI = "https://www.libsdl.org/projects/SDL_ttf/release/SDL3_ttf-${PV}.tar.gz \
 "
 SRC_URI[sha256sum] = "63547d58d0185c833213885b635a2c0548201cc8f301e6587c0be1a67e1e045d"
 
diff --git a/meta-oe/recipes-graphics/libsdl3/libsdl3_3.4.22.bb b/meta-oe/recipes-graphics/libsdl3/libsdl3_3.4.22.bb
index c35dc17f0c..e33808e96d 100644
--- a/meta-oe/recipes-graphics/libsdl3/libsdl3_3.4.22.bb
+++ b/meta-oe/recipes-graphics/libsdl3/libsdl3_3.4.22.bb
@@ -14,7 +14,7 @@ LIC_FILES_CHKSUM = "file://LICENSE.txt;md5=036a54229112040a743509a86b30c80c \
                     file://src/video/yuv2rgb/LICENSE;md5=79f8f3418d91531e05f0fc94ca67e071 \
                     "
 
-SRC_URI = "http://www.libsdl.org/release/SDL3-${PV}.tar.gz \
+SRC_URI = "https://www.libsdl.org/release/SDL3-${PV}.tar.gz \
            file://0001-cmake-Pass-_GNU_SOURCE-via-CMAKE_REQUIRED_DEFINITION.patch \
 "
 
diff --git a/meta-oe/recipes-graphics/numlockx/numlockx_1.2.bb b/meta-oe/recipes-graphics/numlockx/numlockx_1.2.bb
index beebbd5665..ad27fdf36e 100644
--- a/meta-oe/recipes-graphics/numlockx/numlockx_1.2.bb
+++ b/meta-oe/recipes-graphics/numlockx/numlockx_1.2.bb
@@ -5,7 +5,7 @@ LICENSE = "MIT"
 LIC_FILES_CHKSUM = "file://LICENSE;md5=dcb1cc75e21540a4a66b54e38d95b047"
 DEPENDS = "virtual/libx11 libxtst"
 
-SRC_URI = "http://pkgs.fedoraproject.org/repo/pkgs/numlockx/numlockx-${PV}.tar.gz/be9109370447eae23f6f3f8527bb1a67/numlockx-${PV}.tar.gz"
+SRC_URI = "https://pkgs.fedoraproject.org/repo/pkgs/numlockx/numlockx-${PV}.tar.gz/be9109370447eae23f6f3f8527bb1a67/numlockx-${PV}.tar.gz"
 
 SRC_URI[sha256sum] = "e468eb9121c94c9089dc6a287eeb347e900ce04a14be37da29d7696cbce772e4"
 
diff --git a/meta-oe/recipes-graphics/openbox/obconf_git.bb b/meta-oe/recipes-graphics/openbox/obconf_git.bb
index 04f10f138b..323085ac92 100644
--- a/meta-oe/recipes-graphics/openbox/obconf_git.bb
+++ b/meta-oe/recipes-graphics/openbox/obconf_git.bb
@@ -10,7 +10,7 @@ DEPENDS = " \
 "
 PV = "2.0.4+git"
 
-SRC_URI = "http://deb.debian.org/debian/pool/main/o/obconf/obconf_2.0.4+git20150213.orig.tar.xz \
+SRC_URI = "https://deb.debian.org/debian/pool/main/o/obconf/obconf_2.0.4+git20150213.orig.tar.xz \
            file://0001-Fix-function-protype-visibility.patch"
 SRC_URI[sha256sum] = "2c8837de833a4f2859ddf06e512d7d96d9a7623f90f95d1137779c69e9209feb"
 
diff --git a/meta-oe/recipes-graphics/openbox/openbox_3.6.1.bb b/meta-oe/recipes-graphics/openbox/openbox_3.6.1.bb
index 244df0e657..db283d24e3 100644
--- a/meta-oe/recipes-graphics/openbox/openbox_3.6.1.bb
+++ b/meta-oe/recipes-graphics/openbox/openbox_3.6.1.bb
@@ -5,7 +5,7 @@ LICENSE = "GPL-2.0-or-later"
 LIC_FILES_CHKSUM = "file://COPYING;md5=94d55d512a9ba36caa9b7df079bae19f"
 
 SRC_URI = " \
-    http://icculus.org/openbox/releases/openbox-${PV}.tar.gz \
+    https://icculus.org/openbox/releases/openbox-${PV}.tar.gz \
     file://0001-Makefile.am-avoid-race-when-creating-autostart-direc.patch \
     file://0001-openbox-xdg-autostart-convert-to-python3.patch \
     file://0001-Fix-list-traversal-issue-in-client_calc_layer.patch \
diff --git a/meta-oe/recipes-graphics/suckless/st_0.9.3.bb b/meta-oe/recipes-graphics/suckless/st_0.9.3.bb
index 12cc4bb877..90150625fd 100644
--- a/meta-oe/recipes-graphics/suckless/st_0.9.3.bb
+++ b/meta-oe/recipes-graphics/suckless/st_0.9.3.bb
@@ -1,7 +1,7 @@
 SECTION = "shadow"
 LICENSE = "MIT"
 LIC_FILES_CHKSUM = "file://LICENSE;md5=703e9835709f45ee7b81082277f1daec"
-SRC_URI = "http://dl.suckless.org/${BPN}/${BP}.tar.gz"
+SRC_URI = "https://dl.suckless.org/${BPN}/${BP}.tar.gz"
 
 inherit pkgconfig features_check
 
diff --git a/meta-oe/recipes-graphics/surf/surf_2.1.bb b/meta-oe/recipes-graphics/surf/surf_2.1.bb
index 6da7a0d93e..dc42f20485 100644
--- a/meta-oe/recipes-graphics/surf/surf_2.1.bb
+++ b/meta-oe/recipes-graphics/surf/surf_2.1.bb
@@ -10,7 +10,7 @@ DEPENDS = "webkitgtk3 gtk+3 glib-2.0 gcr3"
 REQUIRED_DISTRO_FEATURES = "x11 opengl"
 
 SRCREV = "48517e586cdc98bc1af7115674b554cc70c8bc2e"
-SRC_URI = "git://git.suckless.org/surf;branch=surf-webkit2 \
+SRC_URI = "git://git.suckless.org/surf;protocol=https;branch=surf-webkit2 \
            file://0001-config.mk-Fix-compiler-and-linker.patch \
            "
 inherit pkgconfig features_check
diff --git a/meta-oe/recipes-graphics/ttf-fonts/ttf-abyssinica_2.300.bb b/meta-oe/recipes-graphics/ttf-fonts/ttf-abyssinica_2.300.bb
index 4a3b8e471e..1fac203f7f 100644
--- a/meta-oe/recipes-graphics/ttf-fonts/ttf-abyssinica_2.300.bb
+++ b/meta-oe/recipes-graphics/ttf-fonts/ttf-abyssinica_2.300.bb
@@ -6,7 +6,7 @@ LICENSE = "OFL-1.1"
 LIC_FILES_CHKSUM = "file://OFL.txt;md5=6c56db018aa8803f8aff326829e3ce32"
 
 SRCNAME = "AbyssinicaSIL"
-SRC_URI = "http://software.sil.org/downloads/r/abyssinica/${SRCNAME}-${PV}.zip"
+SRC_URI = "https://software.sil.org/downloads/r/abyssinica/${SRCNAME}-${PV}.zip"
 S = "${UNPACKDIR}/${SRCNAME}-${PV}"
 
 UPSTREAM_CHECK_URI = "https://software.sil.org/abyssinica/download/"
diff --git a/meta-oe/recipes-graphics/ttf-fonts/ttf-inconsolata_20100526.bb b/meta-oe/recipes-graphics/ttf-fonts/ttf-inconsolata_20100526.bb
index 2c671840e2..bdbb931965 100644
--- a/meta-oe/recipes-graphics/ttf-fonts/ttf-inconsolata_20100526.bb
+++ b/meta-oe/recipes-graphics/ttf-fonts/ttf-inconsolata_20100526.bb
@@ -5,7 +5,7 @@ HOMEPAGE = "http://www.levien.com/type/myfonts/inconsolata.html"
 LICENSE = "OFL-1.1"
 LIC_FILES_CHKSUM = "file://${UNPACKDIR}/OFL.txt;md5=969851e3a70122069a4d9ee61dd5a2ed"
 
-SRC_URI = "http://levien.com/type/myfonts/Inconsolata.otf \
+SRC_URI = "https://levien.com/type/myfonts/Inconsolata.otf \
     file://OFL.txt"
 
 S = "${UNPACKDIR}"
diff --git a/meta-oe/recipes-graphics/ttf-fonts/ttf-pt-sans_1.1.bb b/meta-oe/recipes-graphics/ttf-fonts/ttf-pt-sans_1.1.bb
index 7084a9d475..4fd01fa6c5 100644
--- a/meta-oe/recipes-graphics/ttf-fonts/ttf-pt-sans_1.1.bb
+++ b/meta-oe/recipes-graphics/ttf-fonts/ttf-pt-sans_1.1.bb
@@ -11,7 +11,7 @@ inherit allarch fontcache
 
 # Downloading from fedora because upstream doesn't version its zip file
 # and causes hash build failures
-SRC_URI = "http://pkgs.fedoraproject.org/repo/pkgs/paratype-pt-sans-fonts/PTSans.zip/c3f5a0e20a75cf628387510a720924a7/PTSans.zip"
+SRC_URI = "https://pkgs.fedoraproject.org/repo/pkgs/paratype-pt-sans-fonts/PTSans.zip/c3f5a0e20a75cf628387510a720924a7/PTSans.zip"
 
 SRC_URI[sha256sum] = "0164f824e03c32c99e8a225853ec168893a04a09ade132e93a674e85ae033b2e"
 
diff --git a/meta-oe/recipes-graphics/ttf-fonts/ttf-tlwg_0.7.4.bb b/meta-oe/recipes-graphics/ttf-fonts/ttf-tlwg_0.7.4.bb
index 403231a483..fced400bd7 100644
--- a/meta-oe/recipes-graphics/ttf-fonts/ttf-tlwg_0.7.4.bb
+++ b/meta-oe/recipes-graphics/ttf-fonts/ttf-tlwg_0.7.4.bb
@@ -5,8 +5,8 @@ HOMEPAGE = "http://linux.thai.net/projects/fonts-tlwg"
 LICENSE = "GPL-2.0-only AND LicenseRef-TLWG"
 LIC_FILES_CHKSUM = "file://${UNPACKDIR}/fonts-tlwg-${PV}/COPYING;md5=166297e03f25f65003b290136b7287f7"
 
-SRC_URI = "http://linux.thai.net/pub/ThaiLinux/software/fonts-tlwg/fonts-tlwg-${PV}.tar.xz;name=source \
-           http://linux.thai.net/pub/ThaiLinux/software/fonts-tlwg/fonts/ttf-tlwg-${PV}.tar.xz;name=ttf"
+SRC_URI = "https://linux.thai.net/pub/ThaiLinux/software/fonts-tlwg/fonts-tlwg-${PV}.tar.xz;name=source \
+           https://linux.thai.net/pub/ThaiLinux/software/fonts-tlwg/fonts/ttf-tlwg-${PV}.tar.xz;name=ttf"
 SRC_URI[source.md5sum] = "dc05ef81ce6b9dd5edc87f83065dbbf4"
 SRC_URI[source.sha256sum] = "2531d3e02de1d293e4a9f8527ac4d3d044a845f49dc2d314c5766b4f68730735"
 SRC_URI[ttf.md5sum] = "621c0ecf4f7338e2390d3cd0deb00c00"
diff --git a/meta-oe/recipes-graphics/xbindkeys/xbindkeys_1.8.7.bb b/meta-oe/recipes-graphics/xbindkeys/xbindkeys_1.8.7.bb
index 5076b5a945..572ad7613b 100644
--- a/meta-oe/recipes-graphics/xbindkeys/xbindkeys_1.8.7.bb
+++ b/meta-oe/recipes-graphics/xbindkeys/xbindkeys_1.8.7.bb
@@ -11,7 +11,7 @@ inherit features_check autotools
 # depends on virtual/libx11
 REQUIRED_DISTRO_FEATURES = "x11"
 
-SRC_URI = "http://www.nongnu.org/xbindkeys/xbindkeys-${PV}.tar.gz"
+SRC_URI = "https://www.nongnu.org/xbindkeys/xbindkeys-${PV}.tar.gz"
 SRC_URI[sha256sum] = "a29b86a8ec91d4abc83b420e547da27470847d0efe808aa6e75147aa0adb82f2"
 
 EXTRA_OECONF = "--disable-guile"
diff --git a/meta-oe/recipes-graphics/xcursorgen/xcursorgen_1.0.9.bb b/meta-oe/recipes-graphics/xcursorgen/xcursorgen_1.0.9.bb
index 9e6db05daa..787e923f81 100644
--- a/meta-oe/recipes-graphics/xcursorgen/xcursorgen_1.0.9.bb
+++ b/meta-oe/recipes-graphics/xcursorgen/xcursorgen_1.0.9.bb
@@ -3,7 +3,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=bd1fb9ee90eead85f7b171807b3ab4f2"
 
 DEPENDS = "util-macros-native libpng libxcursor"
 
-SRC_URI = "http://xorg.freedesktop.org/archive/individual/app/${BPN}-${PV}.tar.xz"
+SRC_URI = "https://xorg.freedesktop.org/archive/individual/app/${BPN}-${PV}.tar.xz"
 SRC_URI[sha256sum] = "0cc9e156ac84ca16ea902710af35e0faffa51d13797071e3b4b6cc7cbd493bbc"
 
 inherit features_check autotools pkgconfig
diff --git a/meta-oe/recipes-graphics/xorg-app/xterm_414.bb b/meta-oe/recipes-graphics/xorg-app/xterm_414.bb
index 3eb25e40b3..49a571449e 100644
--- a/meta-oe/recipes-graphics/xorg-app/xterm_414.bb
+++ b/meta-oe/recipes-graphics/xorg-app/xterm_414.bb
@@ -4,7 +4,7 @@ DEPENDS = "libxaw xorgproto libxext libxau libxinerama libxpm ncurses desktop-fi
 
 LIC_FILES_CHKSUM = "file://xterm.h;beginline=3;endline=31;md5=413ff95100710d7a817c5257bf3940cb"
 
-SRC_URI = "http://invisible-mirror.net/archives/${BPN}/${BP}.tgz \
+SRC_URI = "https://invisible-mirror.net/archives/${BPN}/${BP}.tgz \
            file://0001-include-missing-pty.h-header-for-openpty.patch \
           "
 SRC_URI[sha256sum] = "1c51b31fa05e07cc4d9f18d72b1ceb5cb7bebb6575118f99e6fe2539467ad2b4"
diff --git a/meta-oe/recipes-graphics/xorg-lib/libxpresent_1.0.2.bb b/meta-oe/recipes-graphics/xorg-lib/libxpresent_1.0.2.bb
index 257173ecee..a2c025b0b9 100644
--- a/meta-oe/recipes-graphics/xorg-lib/libxpresent_1.0.2.bb
+++ b/meta-oe/recipes-graphics/xorg-lib/libxpresent_1.0.2.bb
@@ -6,7 +6,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=3c1ce42c334a6f5cccb0277556a053e0"
 
 XORG_EXT = "tar.bz2"
 
-SRC_URI = "http://xorg.freedesktop.org/archive/individual/lib/libXpresent-${PV}.tar.xz"
+SRC_URI = "https://xorg.freedesktop.org/archive/individual/lib/libXpresent-${PV}.tar.xz"
 SRC_URI[sha256sum] = "4e5b21b4812206a4b223013606ae31170502c1043038777a1ef8f70c09d37602"
 
 XORG_PN = "libXpresent"
diff --git a/meta-oe/recipes-kernel/agent-proxy/agent-proxy_1.97.bb b/meta-oe/recipes-kernel/agent-proxy/agent-proxy_1.97.bb
index 2ad41da957..79f5d533af 100644
--- a/meta-oe/recipes-kernel/agent-proxy/agent-proxy_1.97.bb
+++ b/meta-oe/recipes-kernel/agent-proxy/agent-proxy_1.97.bb
@@ -10,7 +10,7 @@ EXTRA_OEMAKE = "'CC=${CC}' 'CFLAGS=${CFLAGS}'"
 
 SRCREV = "468fe4c31e6c62c9bbb328b06ba71eaf7be0b76a"
 
-SRC_URI = "git://git.kernel.org/pub/scm/utils/kernel/kgdb/agent-proxy.git;protocol=git;branch=master \
+SRC_URI = "git://git.kernel.org/pub/scm/utils/kernel/kgdb/agent-proxy.git;protocol=https;branch=master \
            file://0001-Makefile-Add-LDFLAGS-variable.patch \
 "
 
diff --git a/meta-oe/recipes-multimedia/libopus/libopus_1.6.1.bb b/meta-oe/recipes-multimedia/libopus/libopus_1.6.1.bb
index 13469e15ee..57eb0cab50 100644
--- a/meta-oe/recipes-multimedia/libopus/libopus_1.6.1.bb
+++ b/meta-oe/recipes-multimedia/libopus/libopus_1.6.1.bb
@@ -8,7 +8,7 @@ SECTION = "libs/multimedia"
 LICENSE = "BSD-3-Clause"
 LIC_FILES_CHKSUM = "file://COPYING;md5=4b365c2155d66e550e1447075d6744a5"
 
-SRC_URI = "http://downloads.xiph.org/releases/opus/opus-${PV}.tar.gz \
+SRC_URI = "https://downloads.xiph.org/releases/opus/opus-${PV}.tar.gz \
            file://0001-Use-vcvtaq_s32_f32-with-clang-only.patch \
            "
 SRC_URI[sha256sum] = "6ffcb593207be92584df15b32466ed64bbec99109f007c82205f0194572411a1"
diff --git a/meta-oe/recipes-navigation/libspatialite/libspatialite_5.1.0.bb b/meta-oe/recipes-navigation/libspatialite/libspatialite_5.1.0.bb
index 4411379839..bd40e8c2e2 100644
--- a/meta-oe/recipes-navigation/libspatialite/libspatialite_5.1.0.bb
+++ b/meta-oe/recipes-navigation/libspatialite/libspatialite_5.1.0.bb
@@ -6,7 +6,7 @@ DEPENDS = "proj geos sqlite3 libxml2 zlib"
 LICENSE = "GPL-2.0-or-later AND LGPL-2.1-or-later AND MPL-1.1"
 LIC_FILES_CHKSUM = "file://COPYING;md5=0e92e1a36cc384b60f5b31dde0bdd39e"
 
-SRC_URI = "http://www.gaia-gis.it/gaia-sins/libspatialite-sources/libspatialite-${PV}.tar.gz \
+SRC_URI = "https://www.gaia-gis.it/gaia-sins/libspatialite-sources/libspatialite-${PV}.tar.gz \
            file://libspatialite_geos.patch \
            file://libspatialite_pkgconfig.patch \
            file://0001-wfs-Cover-xmlNanoHTTPCleanup-with-LIBXML_HTTP_ENABLE.patch \
diff --git a/meta-oe/recipes-security/nmap/nmap_7.993.bb b/meta-oe/recipes-security/nmap/nmap_7.993.bb
index 1d4ae175d4..648cc8a716 100644
--- a/meta-oe/recipes-security/nmap/nmap_7.993.bb
+++ b/meta-oe/recipes-security/nmap/nmap_7.993.bb
@@ -5,7 +5,7 @@ LICENSE = "LicenseRef-NPSL"
 
 LIC_FILES_CHKSUM = "file://LICENSE;md5=895af8527fe4bcb72f271fd1841fd2f6"
 
-SRC_URI = "http://nmap.org/dist/${BP}.tar.bz2 \
+SRC_URI = "https://nmap.org/dist/${BP}.tar.bz2 \
            file://nmap-replace-shtool-mkdir-with-coreutils-mkdir-command.patch \
            file://0001-fix-racing-between-build-ncat-and-build-lua.patch \
            "
diff --git a/meta-oe/recipes-support/atop/atop_2.13.0.bb b/meta-oe/recipes-support/atop/atop_2.13.0.bb
index 28292f244a..654b9468cc 100644
--- a/meta-oe/recipes-support/atop/atop_2.13.0.bb
+++ b/meta-oe/recipes-support/atop/atop_2.13.0.bb
@@ -17,7 +17,7 @@ inherit pkgconfig
 
 DEPENDS = "ncurses zlib glib-2.0"
 
-SRC_URI = "http://www.atoptool.nl/download/${BP}.tar.gz \
+SRC_URI = "https://www.atoptool.nl/download/${BP}.tar.gz \
            ${@bb.utils.contains('DISTRO_FEATURES', 'systemd', 'file://volatiles.atop.conf', 'file://volatiles.99_atop', d)} \
            file://fix-permissions.patch \
            file://sysvinit-implement-status.patch \
diff --git a/meta-oe/recipes-support/augeas/augeas_1.12.0.bb b/meta-oe/recipes-support/augeas/augeas_1.12.0.bb
index 14e818253b..4b35ef64d5 100644
--- a/meta-oe/recipes-support/augeas/augeas_1.12.0.bb
+++ b/meta-oe/recipes-support/augeas/augeas_1.12.0.bb
@@ -5,7 +5,7 @@ BUGTRACKER = "https://fedorahosted.org/augeas/report/1"
 LICENSE = "LGPL-2.1-or-later"
 LIC_FILES_CHKSUM = "file://COPYING;md5=bbb461211a33b134d42ed5ee802b37ff"
 
-SRC_URI = "http://download.augeas.net/${BP}.tar.gz \
+SRC_URI = "https://download.augeas.net/${BP}.tar.gz \
            file://sepbuildfix.patch \
            file://0001-src-internal-Use-__GLIBC__-to-check-for-GNU-extentio.patch \
           "
diff --git a/meta-oe/recipes-support/ckermit/ckermit_302.bb b/meta-oe/recipes-support/ckermit/ckermit_302.bb
index f5d6d9d4f8..c5038d30bb 100644
--- a/meta-oe/recipes-support/ckermit/ckermit_302.bb
+++ b/meta-oe/recipes-support/ckermit/ckermit_302.bb
@@ -8,7 +8,7 @@ SECTION = "console/network"
 LICENSE = "BSD-3-Clause"
 LIC_FILES_CHKSUM = "file://COPYING.TXT;md5=932ca542d6c6cb8a59a0bcd76ab67cc3"
 
-SRC_URI = "http://www.kermitproject.org/ftp/kermit/archives/cku${PV}.tar.gz;subdir=${BPN}-${PV} \
+SRC_URI = "https://www.kermitproject.org/ftp/kermit/archives/cku${PV}.tar.gz;subdir=${BPN}-${PV} \
            file://0001-Fix-function-prototype-errors.patch \
            "
 SRC_URI[sha256sum] = "0d5f2cd12bdab9401b4c836854ebbf241675051875557783c332a6a40dac0711"
diff --git a/meta-oe/recipes-support/daemontools/daemontools_0.76.bb b/meta-oe/recipes-support/daemontools/daemontools_0.76.bb
index 4cc294c31e..dcd29d621f 100644
--- a/meta-oe/recipes-support/daemontools/daemontools_0.76.bb
+++ b/meta-oe/recipes-support/daemontools/daemontools_0.76.bb
@@ -17,7 +17,7 @@ LICENSE = "LicenseRef-PD"
 
 DEPENDS += "coreutils"
 
-SRC_URI = "http://cr.yp.to/daemontools/${BPN}-${PV}.tar.gz \
+SRC_URI = "https://cr.yp.to/daemontools/${BPN}-${PV}.tar.gz \
     file://0001-error.h-include-errno.h-instead-of-extern-int.diff \
     file://0002-supervise.c-.-supervise-may-be-a-symlink-if-it-s-da.diff \
     file://cross-compile.patch \
diff --git a/meta-oe/recipes-support/dfu-util/dfu-util_0.11.bb b/meta-oe/recipes-support/dfu-util/dfu-util_0.11.bb
index 23913e31f7..d700709f1f 100644
--- a/meta-oe/recipes-support/dfu-util/dfu-util_0.11.bb
+++ b/meta-oe/recipes-support/dfu-util/dfu-util_0.11.bb
@@ -5,7 +5,7 @@ LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=94d55d512a9ba36caa9b7df079bae19f"
 DEPENDS = "libusb1"
 
-SRC_URI = "http://dfu-util.sourceforge.net/releases/${BP}.tar.gz"
+SRC_URI = "https://dfu-util.sourceforge.net/releases/${BP}.tar.gz"
 SRC_URI[sha256sum] = "b4b53ba21a82ef7e3d4c47df2952adf5fa494f499b6b0b57c58c5d04ae8ff19e"
 
 inherit autotools pkgconfig
diff --git a/meta-oe/recipes-support/dhex/dhex_0.69.bb b/meta-oe/recipes-support/dhex/dhex_0.69.bb
index f292cf8d4f..e7f98eb6c9 100644
--- a/meta-oe/recipes-support/dhex/dhex_0.69.bb
+++ b/meta-oe/recipes-support/dhex/dhex_0.69.bb
@@ -8,7 +8,7 @@ LICENSE = "GPL-2.0-or-later"
 LIC_FILES_CHKSUM = "file://README.txt;beginline=229;endline=241;md5=6f252a421b65bcecf624382ba3c899da"
 
 SRC_URI = " \
-	http://www.dettus.net/dhex/dhex_0.69.tar.gz \
+	https://www.dettus.net/dhex/dhex_0.69.tar.gz \
 	file://0001-Fix-function-declaration-conflict-error-with-empty-p.patch \
 "
 SRC_URI[sha256sum] = "52730bcd1cf16bd4dae0de42531be9a4057535ec61ca38c0804eb8246ea6c41b"
diff --git a/meta-oe/recipes-support/espeak/espeak_1.48.04.bb b/meta-oe/recipes-support/espeak/espeak_1.48.04.bb
index 5ac28585b0..1af12361ee 100644
--- a/meta-oe/recipes-support/espeak/espeak_1.48.04.bb
+++ b/meta-oe/recipes-support/espeak/espeak_1.48.04.bb
@@ -3,7 +3,7 @@ SECTION = "base"
 LICENSE = "GPL-3.0-only"
 LIC_FILES_CHKSUM = "file://License.txt;md5=cb7a20edb4c9f5f478de6523dcd7362c"
 
-SRC_URI = "http://downloads.sourceforge.net/espeak/espeak-1.48.04-source.zip \
+SRC_URI = "https://downloads.sourceforge.net/espeak/espeak-1.48.04-source.zip \
            file://0001-Fix-build-of-shared-library-on-architectures-needing.patch \
            file://0002-tr_languages-cast-string_ordinal-init-values.patch \
            file://0001-Drop-using-register-keyword-for-storage-classifier.patch \
diff --git a/meta-oe/recipes-support/fftw/fftw_3.3.11.bb b/meta-oe/recipes-support/fftw/fftw_3.3.11.bb
index 699ff56979..d76cfe5967 100644
--- a/meta-oe/recipes-support/fftw/fftw_3.3.11.bb
+++ b/meta-oe/recipes-support/fftw/fftw_3.3.11.bb
@@ -4,7 +4,7 @@ LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=59530bdf33659b29e73d4adb9f9f6552"
 
 SRC_URI = " \
-    http://www.fftw.org/fftw-${PV}.tar.gz \
+    https://www.fftw.org/fftw-${PV}.tar.gz \
     file://0001-NEON-autodetection-segfaults-assume-neon-present.patch \
     file://install-bench.patch \
     file://0001-cycle.h-Do-not-use-CLOCK_SGI_CYCLE-on-Linux.patch \
diff --git a/meta-oe/recipes-support/gradm/gradm_3.1-202111052217.bb b/meta-oe/recipes-support/gradm/gradm_3.1-202111052217.bb
index c0eb3e02d8..9708037748 100644
--- a/meta-oe/recipes-support/gradm/gradm_3.1-202111052217.bb
+++ b/meta-oe/recipes-support/gradm/gradm_3.1-202111052217.bb
@@ -11,7 +11,7 @@ LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://LICENSE;md5=4641e94ec96f98fabc56ff9cc48be14b"
 DEPENDS = "flex-native bison-native ${@bb.utils.contains('DISTRO_FEATURES', 'pam', 'libpam', '', d)}"
 
-SRC_URI = "http://grsecurity.net/stable/${BP}.tar.gz \
+SRC_URI = "https://grsecurity.net/stable/${BP}.tar.gz \
            file://0001-Makefile-remove-strip.patch \
            file://0001-Makefile-Append-instead-of-overriding-LDFLAGS.patch \
            file://0001-make-Define-SBINDIR-flag.patch \
diff --git a/meta-oe/recipes-support/libestr/libestr_0.1.11.bb b/meta-oe/recipes-support/libestr/libestr_0.1.11.bb
index 2490947f5d..a9ef065b6b 100644
--- a/meta-oe/recipes-support/libestr/libestr_0.1.11.bb
+++ b/meta-oe/recipes-support/libestr/libestr_0.1.11.bb
@@ -3,7 +3,7 @@ HOMEPAGE = "http://libestr.adiscon.com/"
 LICENSE = "LGPL-2.1-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=9d6c993486c18262afba4ca5bcb894d0"
 
-SRC_URI = "http://libestr.adiscon.com/files/download/${BP}.tar.gz"
+SRC_URI = "https://libestr.adiscon.com/files/download/${BP}.tar.gz"
 
 SRC_URI[sha256sum] = "46632b2785ff4a231dcf241eeb0dcb5fc0c7d4da8ee49cf5687722cdbe8b2024"
 
diff --git a/meta-oe/recipes-support/libftdi/libftdi_1.5.bb b/meta-oe/recipes-support/libftdi/libftdi_1.5.bb
index 7a2fa2d1d9..e1a08972b9 100644
--- a/meta-oe/recipes-support/libftdi/libftdi_1.5.bb
+++ b/meta-oe/recipes-support/libftdi/libftdi_1.5.bb
@@ -12,7 +12,7 @@ LIC_FILES_CHKSUM = "\
 DEPENDS = "libusb1 python3 swig-native"
 
 SRC_URI = "\
-    http://www.intra2net.com/en/developer/${BPN}/download/${BPN}1-${PV}.tar.bz2 \
+    https://www.intra2net.com/en/developer/${BPN}/download/${BPN}1-${PV}.tar.bz2 \
     file://CMakeLists-txt-fix-paths-when-FTDIPP-is-set.patch \
     file://0001-CMake-bump-the-minimal-required-version-to-2.8.12.patch \
     file://0002-CMake-require-2.8.12-for-cmake_example.patch \
diff --git a/meta-oe/recipes-support/libjs/libjs-jquery_3.3.1.bb b/meta-oe/recipes-support/libjs/libjs-jquery_3.3.1.bb
index 0e4a00bc2d..c1e5d92331 100644
--- a/meta-oe/recipes-support/libjs/libjs-jquery_3.3.1.bb
+++ b/meta-oe/recipes-support/libjs/libjs-jquery_3.3.1.bb
@@ -3,7 +3,7 @@ HOMEPAGE = "https://jquery.com/"
 LICENSE = "GPL-2.0-only OR MIT"
 LIC_FILES_CHKSUM = "file://usr/share/doc/libjs-jquery/copyright;md5=04bfd6e5b918af29f2f79ce44527da62"
 
-SRC_URI = "http://kr.archive.ubuntu.com/ubuntu/pool/main/j/jquery/${BPN}_${PV}~dfsg-3_all.deb"
+SRC_URI = "https://kr.archive.ubuntu.com/ubuntu/pool/main/j/jquery/${BPN}_${PV}~dfsg-3_all.deb"
 
 SRC_URI[sha256sum] = "e04d192c2356e9d4c2b2c7d83fde9408713212b53c4d106e5b9e46c1a56da33b"
 
diff --git a/meta-oe/recipes-support/libjs/libjs-sizzle_1.10.18.bb b/meta-oe/recipes-support/libjs/libjs-sizzle_1.10.18.bb
index 1f0320d5b6..490d545088 100644
--- a/meta-oe/recipes-support/libjs/libjs-sizzle_1.10.18.bb
+++ b/meta-oe/recipes-support/libjs/libjs-sizzle_1.10.18.bb
@@ -3,7 +3,7 @@ HOMEPAGE = "https://github.com/jquery/sizzle/wiki"
 LICENSE = "AFL-2.1 AND GPL-2.0-only AND MIT"
 LIC_FILES_CHKSUM = "file://MIT-LICENSE.txt;md5=e43aa437a6a1ba421653bd5034333bf9"
 
-SRC_URI = "http://kr.archive.ubuntu.com/ubuntu/pool/universe/s/sizzle/sizzle_1.10.18.orig.tar.gz"
+SRC_URI = "https://kr.archive.ubuntu.com/ubuntu/pool/universe/s/sizzle/sizzle_1.10.18.orig.tar.gz"
 SRC_URI[sha256sum] = "8e04ab84bb74b2e338dffc63cd2e52b007f1d8af01b3d25da4d2e07f2b5890f8"
 
 S = "${UNPACKDIR}/sizzle-${PV}"
diff --git a/meta-oe/recipes-support/libnice/libnice_0.1.24.bb b/meta-oe/recipes-support/libnice/libnice_0.1.24.bb
index 64c72b87e4..e2c20692cf 100644
--- a/meta-oe/recipes-support/libnice/libnice_0.1.24.bb
+++ b/meta-oe/recipes-support/libnice/libnice_0.1.24.bb
@@ -8,7 +8,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=963cc62096d5412ee9580043babb8b60 \
                     file://COPYING.MPL;md5=3c617710e51cdbe0fc00716f056dfb1a \
                     "
 
-SRC_URI = "http://nice.freedesktop.org/releases/${BP}.tar.gz"
+SRC_URI = "https://nice.freedesktop.org/releases/${BP}.tar.gz"
 SRC_URI[sha256sum] = "cfb5e8e778534f2f5b3c6f4958a1eb057c6b95c537c0f100817a537cf5d64fcc"
 
 UPSTREAM_CHECK_URI = "https://gitlab.freedesktop.org/libnice/libnice/-/tags"
diff --git a/meta-oe/recipes-support/liboop/liboop_1.0.1.bb b/meta-oe/recipes-support/liboop/liboop_1.0.1.bb
index 19da1d1aa9..9ca6fdddb9 100644
--- a/meta-oe/recipes-support/liboop/liboop_1.0.1.bb
+++ b/meta-oe/recipes-support/liboop/liboop_1.0.1.bb
@@ -3,7 +3,7 @@ HOMEPAGE = "http://www.lysator.liu.se/liboop/"
 LICENSE = "LGPL-2.1-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=8b54f38ccbd44feb80ab90e01af8b700"
 
-SRC_URI = "http://ftp.lysator.liu.se/pub/liboop/liboop-${PV}.tar.gz \
+SRC_URI = "https://ftp.lysator.liu.se/pub/liboop/liboop-${PV}.tar.gz \
            file://0001-Use-pkg-config-to-find-tcl.patch \
 "
 
diff --git a/meta-oe/recipes-support/libutempter/libutempter_1.2.3-alt1.bb b/meta-oe/recipes-support/libutempter/libutempter_1.2.3-alt1.bb
index e2569db630..a52e11a183 100644
--- a/meta-oe/recipes-support/libutempter/libutempter_1.2.3-alt1.bb
+++ b/meta-oe/recipes-support/libutempter/libutempter_1.2.3-alt1.bb
@@ -9,7 +9,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=2caced0b25dfefd4c601d92bd15116de"
 
 SRCREV = "63825e2244629d44dae21132b1065d7ecc0491c0"
 
-SRC_URI = "git://git.altlinux.org/people/ldv/packages/libutempter.git;branch=master \
+SRC_URI = "git://git.altlinux.org/people/ldv/packages/libutempter.git;protocol=https;branch=master \
            file://0001-Fix-macro-error.patch \
            file://0002-Proper-macro-path-generation.patch \
            "
diff --git a/meta-oe/recipes-support/links/links.inc b/meta-oe/recipes-support/links/links.inc
index 5946d8be91..e1a330aa85 100644
--- a/meta-oe/recipes-support/links/links.inc
+++ b/meta-oe/recipes-support/links/links.inc
@@ -6,7 +6,7 @@ LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=b0c80473f97008e42e29a9f80fcc55ff"
 DEPENDS = "jpeg libpng flex openssl zlib"
 
-SRC_URI = "http://links.twibright.com/download/links-${PV}.tar.bz2 \
+SRC_URI = "https://links.twibright.com/download/links-${PV}.tar.bz2 \
            file://ac-prog-cxx.patch \
            file://0001-Adjust-for-c23-prototype-for-strchr.patch \
 "
diff --git a/meta-oe/recipes-support/lockdev/lockdev_1.0.3.bb b/meta-oe/recipes-support/lockdev/lockdev_1.0.3.bb
index 5fe3006524..3b55011b09 100644
--- a/meta-oe/recipes-support/lockdev/lockdev_1.0.3.bb
+++ b/meta-oe/recipes-support/lockdev/lockdev_1.0.3.bb
@@ -4,7 +4,7 @@ LICENSE = "LGPL-2.1-only"
 LIC_FILES_CHKSUM = "file://LICENSE;md5=d8045f3b8f929c1cb29a1e3fd737b499"
 
 PE = "1"
-SRC_URI = "http://snapshot.debian.org/archive/debian/20141023T043132Z/pool/main/l/lockdev/lockdev_${PV}.orig.tar.gz \
+SRC_URI = "https://snapshot.debian.org/archive/debian/20141023T043132Z/pool/main/l/lockdev/lockdev_${PV}.orig.tar.gz \
            file://cross_compile.patch \
            file://build.patch \
            file://0001-lockdev-Define-MAJOR-MINOR-for-non-glibc-case.patch \
diff --git a/meta-oe/recipes-support/log4cpp/log4cpp_1.1.6.bb b/meta-oe/recipes-support/log4cpp/log4cpp_1.1.6.bb
index 40a12d106e..620ed7fb10 100644
--- a/meta-oe/recipes-support/log4cpp/log4cpp_1.1.6.bb
+++ b/meta-oe/recipes-support/log4cpp/log4cpp_1.1.6.bb
@@ -3,7 +3,7 @@ HOMEPAGE = "http://sourceforge.net/projects/log4cpp/"
 LICENSE = "LGPL-2.1-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=7fbc338309ac38fefcd64b04bb903e34"
 
-SRC_URI = "http://downloads.sourceforge.net/${BPN}/${BP}.tar.gz \
+SRC_URI = "https://downloads.sourceforge.net/${BPN}/${BP}.tar.gz \
            file://fix-pc.patch;striplevel=2 \
           "
 SRC_URI[sha256sum] = "a036bc6bd6044479e6c456de7edd042b060ea5c843e47beb75f59baea9b20e3a"
diff --git a/meta-oe/recipes-support/lvm2/lvm2.inc b/meta-oe/recipes-support/lvm2/lvm2.inc
index 6d32f9938b..00b1fdea24 100644
--- a/meta-oe/recipes-support/lvm2/lvm2.inc
+++ b/meta-oe/recipes-support/lvm2/lvm2.inc
@@ -7,7 +7,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=12713b4d9386533feeb07d6e4831765a \
 
 DEPENDS += "libaio"
 
-SRC_URI = "git://sourceware.org/git/lvm2.git;branch=main;tag=${PV_TAG} \
+SRC_URI = "git://sourceware.org/git/lvm2.git;protocol=https;branch=main;tag=${PV_TAG} \
            file://lvm.conf \
            file://0001-implement-libc-specific-reopen_stream.patch \
            file://0004-tweak-MODPROBE_CMD-for-cross-compile.patch \
diff --git a/meta-oe/recipes-support/mbuffer/mbuffer_20261024.bb b/meta-oe/recipes-support/mbuffer/mbuffer_20261024.bb
index 9174f5c0f6..0d3b634308 100644
--- a/meta-oe/recipes-support/mbuffer/mbuffer_20261024.bb
+++ b/meta-oe/recipes-support/mbuffer/mbuffer_20261024.bb
@@ -5,7 +5,7 @@ LIC_FILES_CHKSUM = "file://LICENSE;md5=d32239bcb673463ab874e80d47fae504"
 SECTION = "console/network"
 
 SRC_URI = " \
-    http://www.maier-komor.de/software/mbuffer/mbuffer-${PV}.tgz \
+    https://www.maier-komor.de/software/mbuffer/mbuffer-${PV}.tgz \
 "
 
 UPSTREAM_CHECK_URI = "http://www.maier-komor.de/mbuffer.html"
diff --git a/meta-oe/recipes-support/mcelog/mce-inject_git.bb b/meta-oe/recipes-support/mcelog/mce-inject_git.bb
index c8ffb65fa1..40b0406c7e 100644
--- a/meta-oe/recipes-support/mcelog/mce-inject_git.bb
+++ b/meta-oe/recipes-support/mcelog/mce-inject_git.bb
@@ -4,7 +4,7 @@ software level into a running Linux kernel. This is intended for \
 validation of the kernel machine check handler."
 SECTION = "System Environment/Base"
 
-SRC_URI = "git://git.kernel.org/pub/scm/utils/cpu/mce/mce-inject.git;branch=master"
+SRC_URI = "git://git.kernel.org/pub/scm/utils/cpu/mce/mce-inject.git;protocol=https;branch=master"
 
 SRCREV = "ca81c1dbed5c7e30fe79d44953ccfeaab98d2b4f"
 
diff --git a/meta-oe/recipes-support/mcelog/mce-test_git.bb b/meta-oe/recipes-support/mcelog/mce-test_git.bb
index a9946ec524..3f1e9621f4 100644
--- a/meta-oe/recipes-support/mcelog/mce-test_git.bb
+++ b/meta-oe/recipes-support/mcelog/mce-test_git.bb
@@ -10,7 +10,7 @@ containment and recovery, ACPI/APEI support etc."
 LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=0636e73ff0215e8d672dc4c32c317bb3"
 
-SRC_URI = "git://git.kernel.org/pub/scm/utils/cpu/mce/mce-test.git;protocol=git;branch=master \
+SRC_URI = "git://git.kernel.org/pub/scm/utils/cpu/mce/mce-test.git;protocol=https;branch=master \
     file://makefile-remove-ldflags.patch \
 "
 SRCREV = "32b92b80362f41fef065730500c139914f3a29cf"
diff --git a/meta-oe/recipes-support/mcelog/mcelog_213.bb b/meta-oe/recipes-support/mcelog/mcelog_213.bb
index 0e6a5c1418..0120c200e1 100644
--- a/meta-oe/recipes-support/mcelog/mcelog_213.bb
+++ b/meta-oe/recipes-support/mcelog/mcelog_213.bb
@@ -5,7 +5,7 @@ and should run on all Linux systems that need error handling."
 HOMEPAGE = "https://mcelog.org/"
 SECTION = "System Environment/Base"
 
-SRC_URI = "git://git.kernel.org/pub/scm/utils/cpu/mce/mcelog.git;protocol=http;;branch=master;tag=v${PV} \
+SRC_URI = "git://git.kernel.org/pub/scm/utils/cpu/mce/mcelog.git;protocol=https;;branch=master;tag=v${PV} \
            file://0001-client-Include-string.h-form-mem-function-prototypes.patch \
            file://run-ptest \
            "
diff --git a/meta-oe/recipes-support/mscgen/mscgen_0.20.bb b/meta-oe/recipes-support/mscgen/mscgen_0.20.bb
index 8b674db926..388c6fc0ba 100644
--- a/meta-oe/recipes-support/mscgen/mscgen_0.20.bb
+++ b/meta-oe/recipes-support/mscgen/mscgen_0.20.bb
@@ -4,7 +4,7 @@ HOMEPAGE = "http://www.mcternan.me.uk/mscgen/"
 LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=b1e6a340187c1cf716513439d07c1d79"
 
-SRC_URI = "http://www.mcternan.me.uk/mscgen/software/${BPN}-src-${PV}.tar.gz"
+SRC_URI = "https://www.mcternan.me.uk/mscgen/software/${BPN}-src-${PV}.tar.gz"
 
 SRC_URI[sha256sum] = "3c3481ae0599e1c2d30b7ed54ab45249127533ab2f20e768a0ae58d8551ddc23"
 
diff --git a/meta-oe/recipes-support/nspr/nspr_4.41.bb b/meta-oe/recipes-support/nspr/nspr_4.41.bb
index defa400c88..d6c1dc2856 100644
--- a/meta-oe/recipes-support/nspr/nspr_4.41.bb
+++ b/meta-oe/recipes-support/nspr/nspr_4.41.bb
@@ -5,7 +5,7 @@ LIC_FILES_CHKSUM = "file://configure.in;beginline=3;endline=6;md5=90c2fdee38e45d
                     file://Makefile.in;beginline=4;endline=38;md5=beda1dbb98a515f557d3e58ef06bca99"
 SECTION = "libs/network"
 
-SRC_URI = "http://ftp.mozilla.org/pub/nspr/releases/v${PV}/src/nspr-${PV}.tar.gz \
+SRC_URI = "https://ftp.mozilla.org/pub/nspr/releases/v${PV}/src/nspr-${PV}.tar.gz \
            file://0001-remove-rpath-from-tests.patch \
            file://0002-Fix-build-failure-on-x86_64.patch \
            file://0003-Add-nios2-support.patch \
diff --git a/meta-oe/recipes-support/openldap/openldap_2.7.2.bb b/meta-oe/recipes-support/openldap/openldap_2.7.2.bb
index efa2b4986f..2b5f341ac8 100644
--- a/meta-oe/recipes-support/openldap/openldap_2.7.2.bb
+++ b/meta-oe/recipes-support/openldap/openldap_2.7.2.bb
@@ -14,7 +14,7 @@ SECTION = "libs"
 
 LDAP_VER = "${@'.'.join(d.getVar('PV').split('.')[0:2])}"
 
-SRC_URI = "http://www.openldap.org/software/download/OpenLDAP/openldap-release/${BP}.tgz \
+SRC_URI = "https://www.openldap.org/software/download/OpenLDAP/openldap-release/${BP}.tgz \
     file://initscript \
     file://slapd.service \
     file://remove-user-host-pwd-from-version.patch \
diff --git a/meta-oe/recipes-support/pidgin/libotr_4.1.1.bb b/meta-oe/recipes-support/pidgin/libotr_4.1.1.bb
index b4f462de83..e1dadddaa7 100644
--- a/meta-oe/recipes-support/pidgin/libotr_4.1.1.bb
+++ b/meta-oe/recipes-support/pidgin/libotr_4.1.1.bb
@@ -4,7 +4,7 @@ LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=92fe174bad6da3763f6e9e9eaff6df24"
 DEPENDS = "libgcrypt libgpg-error"
 
-SRC_URI = "http://www.cypherpunks.ca/otr/${BP}.tar.gz \
+SRC_URI = "https://www.cypherpunks.ca/otr/${BP}.tar.gz \
            file://fix_qa-issue_include.patch \
            file://sepbuild.patch \
            file://0001-tests-Include-missing-sys-socket.h-header.patch \
diff --git a/meta-oe/recipes-support/pngcheck/pngcheck_3.0.3.bb b/meta-oe/recipes-support/pngcheck/pngcheck_3.0.3.bb
index 9542c6b1a8..2115d31fe3 100644
--- a/meta-oe/recipes-support/pngcheck/pngcheck_3.0.3.bb
+++ b/meta-oe/recipes-support/pngcheck/pngcheck_3.0.3.bb
@@ -4,7 +4,7 @@ LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://gpl/COPYING;md5=b234ee4d69f5fce4486a80fdaf4a4263"
 DEPENDS = "zlib libpng"
 
-SRC_URI = "http://www.libpng.org/pub/png/src/${BPN}-${PV}.tar.gz \
+SRC_URI = "https://www.libpng.org/pub/png/src/${BPN}-${PV}.tar.gz \
            file://10-pngsplit-format-strings.patch \
            file://0001-png-fix-IDAT-windowsize-Fix-format-string-errors-in-.patch \
            file://0001-make-Respect-variables-from-environement.patch \
diff --git a/meta-oe/recipes-support/poppler/poppler-data_0.4.12.bb b/meta-oe/recipes-support/poppler/poppler-data_0.4.12.bb
index 1f0190d054..75e4c2e978 100644
--- a/meta-oe/recipes-support/poppler/poppler-data_0.4.12.bb
+++ b/meta-oe/recipes-support/poppler/poppler-data_0.4.12.bb
@@ -14,7 +14,7 @@ INHIBIT_DEFAULT_DEPS = "1"
 
 CMAP_RESOURCES_BASE = "https://github.com/adobe-type-tools/cmap-resources/raw/0561ebca035813ed04c3485bca636a0aa7abdc1d/cmapresources_identity-0/CMap"
 
-SRC_URI = "http://poppler.freedesktop.org/${BP}.tar.gz \
+SRC_URI = "https://poppler.freedesktop.org/${BP}.tar.gz \
            ${CMAP_RESOURCES_BASE}/Identity-H;name=idh \
            ${CMAP_RESOURCES_BASE}/Identity-V;name=idv"
 
diff --git a/meta-oe/recipes-support/poppler/poppler_26.12.0.bb b/meta-oe/recipes-support/poppler/poppler_26.12.0.bb
index ccb8ff1987..cc221d4beb 100644
--- a/meta-oe/recipes-support/poppler/poppler_26.12.0.bb
+++ b/meta-oe/recipes-support/poppler/poppler_26.12.0.bb
@@ -3,7 +3,7 @@ HOMEPAGE = "https://poppler.freedesktop.org/"
 LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=751419260aa954499f7abaabaa882bbe"
 
-SRC_URI = "http://poppler.freedesktop.org/${BP}.tar.xz \
+SRC_URI = "https://poppler.freedesktop.org/${BP}.tar.xz \
            file://0001-Do-not-overwrite-all-our-build-flags.patch \
            file://basename-include.patch \
            file://0001-cmake-Do-not-use-isystem.patch \
diff --git a/meta-oe/recipes-support/raptor2/raptor2_2.0.16.bb b/meta-oe/recipes-support/raptor2/raptor2_2.0.16.bb
index fdadc3e064..acc4c4621e 100644
--- a/meta-oe/recipes-support/raptor2/raptor2_2.0.16.bb
+++ b/meta-oe/recipes-support/raptor2/raptor2_2.0.16.bb
@@ -10,7 +10,7 @@ LIC_FILES_CHKSUM = " \
 DEPENDS = "bison-native flex-native libxml2 libxslt curl yajl"
 
 SRC_URI = " \
-    http://download.librdf.org/source/${BPN}-${PV}.tar.gz \
+    https://download.librdf.org/source/${BPN}-${PV}.tar.gz \
     file://0001-Remove-the-access-to-entities-checked-private-symbol.patch \
     file://raptor-2.0.16-dont_use_curl-config.patch \
     file://CVE-2024-57822.patch \
diff --git a/meta-oe/recipes-support/reboot-mode/reboot-mode_git.bb b/meta-oe/recipes-support/reboot-mode/reboot-mode_git.bb
index b62ca0bf7f..0d4ad3116b 100644
--- a/meta-oe/recipes-support/reboot-mode/reboot-mode_git.bb
+++ b/meta-oe/recipes-support/reboot-mode/reboot-mode_git.bb
@@ -3,7 +3,7 @@ SUMMARY = "Reboot the device to a specific mode."
 LICENSE = "GPL-3.0-or-later"
 LIC_FILES_CHKSUM = "file://LICENSE;md5=84dcc94da3adb52b53ae4fa38fe49e5d"
 
-SRC_URI = "git://gitlab.com/postmarketOS/reboot-mode.git;protocol=http;branch=master"
+SRC_URI = "git://gitlab.com/postmarketOS/reboot-mode.git;protocol=https;branch=master"
 SRCREV = "79ee4bec82a910a29967b8608ab6750bcb0736ad"
 
 
diff --git a/meta-oe/recipes-support/ssiapi/ssiapi_1.3.0.bb b/meta-oe/recipes-support/ssiapi/ssiapi_1.3.0.bb
index d634ca1b6e..86ae16221d 100644
--- a/meta-oe/recipes-support/ssiapi/ssiapi_1.3.0.bb
+++ b/meta-oe/recipes-support/ssiapi/ssiapi_1.3.0.bb
@@ -10,7 +10,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=9d701a2fbb56039fd64afb2262008ddb"
 
 DEPENDS += "sg3-utils"
 
-SRC_URI = "http://sourceforge.net/projects/irstessi/files/${BPN}.${PV}.tgz \
+SRC_URI = "https://sourceforge.net/projects/irstessi/files/${BPN}.${PV}.tgz \
            file://0001-log-Avoid-shadowing-functions-from-std-lib.patch \
            file://0002-boost-Backport-clang-support.patch \
            file://0003-engine-Define-discover-const-String-path-in-base-cla.patch \
diff --git a/meta-oe/recipes-support/usb-modeswitch/usb-modeswitch-data_20261111.bb b/meta-oe/recipes-support/usb-modeswitch/usb-modeswitch-data_20261111.bb
index 5da108b67d..47e07814c7 100644
--- a/meta-oe/recipes-support/usb-modeswitch/usb-modeswitch-data_20261111.bb
+++ b/meta-oe/recipes-support/usb-modeswitch/usb-modeswitch-data_20261111.bb
@@ -6,7 +6,7 @@ inherit allarch
 
 DEPENDS += "tcl-native"
 
-SRC_URI = "http://www.draisberghof.de/usb_modeswitch/${BP}.tar.bz2"
+SRC_URI = "https://www.draisberghof.de/usb_modeswitch/${BP}.tar.bz2"
 SRC_URI[sha256sum] = "221507574da7d11debdba94e40cf164b59fb8b19be1a3ecbec76e348b7a4fa73"
 
 do_install() {
diff --git a/meta-oe/recipes-support/usb-modeswitch/usb-modeswitch_2.6.3.bb b/meta-oe/recipes-support/usb-modeswitch/usb-modeswitch_2.6.3.bb
index 67fc5cd1bd..c5093475a7 100644
--- a/meta-oe/recipes-support/usb-modeswitch/usb-modeswitch_2.6.3.bb
+++ b/meta-oe/recipes-support/usb-modeswitch/usb-modeswitch_2.6.3.bb
@@ -4,7 +4,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=091556bd6d0154cd4c2d17a1bfc7380a"
 
 DEPENDS = "libusb1"
 
-SRC_URI = "http://www.draisberghof.de/usb_modeswitch/${BP}.tar.bz2"
+SRC_URI = "https://www.draisberghof.de/usb_modeswitch/${BP}.tar.bz2"
 SRC_URI[sha256sum] = "cddb987af80eca5bc9c364dc0ccd0e2b788de4d28626d017277a48c06b0453b6"
 
 inherit pkgconfig systemd
diff --git a/meta-oe/recipes-support/utouch/utouch-evemu_git.bb b/meta-oe/recipes-support/utouch/utouch-evemu_git.bb
index 7ba33b7891..fdb717e8d9 100644
--- a/meta-oe/recipes-support/utouch/utouch-evemu_git.bb
+++ b/meta-oe/recipes-support/utouch/utouch-evemu_git.bb
@@ -7,7 +7,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=f27defe1e96c2e1ecd4e0c9be8967949"
 
 inherit autotools
 
-SRC_URI = "git://bitmath.org/git/evemu.git;protocol=http;branch=master \
+SRC_URI = "git://bitmath.org/git/evemu.git;protocol=https;branch=master \
            file://0001-Fix-build-on-32bit-arches-with-64bit-time_t.patch \
            "
 SRCREV = "9752b50e922572e4cd214ac45ed95e4ee410fe24"
diff --git a/meta-oe/recipes-support/utouch/utouch-frame_git.bb b/meta-oe/recipes-support/utouch/utouch-frame_git.bb
index 44994cafe0..1fb43958de 100644
--- a/meta-oe/recipes-support/utouch/utouch-frame_git.bb
+++ b/meta-oe/recipes-support/utouch/utouch-frame_git.bb
@@ -9,7 +9,7 @@ DEPENDS += "mtdev utouch-evemu"
 
 inherit autotools pkgconfig
 
-SRC_URI = "git://bitmath.org/git/frame.git;protocol=http;branch=master \
+SRC_URI = "git://bitmath.org/git/frame.git;protocol=https;branch=master \
            file://remove-man-page-creation.patch \
            file://0001-include-sys-stat.h-for-fixing-build-issue-on-musl.patch \
            file://0001-Fix-build-on-32bit-arches-with-64bit-time_t.patch \
diff --git a/meta-oe/recipes-support/utouch/utouch-mtview_git.bb b/meta-oe/recipes-support/utouch/utouch-mtview_git.bb
index eccaa81d18..e0689af132 100644
--- a/meta-oe/recipes-support/utouch/utouch-mtview_git.bb
+++ b/meta-oe/recipes-support/utouch/utouch-mtview_git.bb
@@ -9,7 +9,7 @@ inherit autotools pkgconfig features_check
 # depends on virtual/libx11
 REQUIRED_DISTRO_FEATURES = "x11"
 
-SRC_URI = "git://bitmath.org/git/mtview.git;protocol=http;branch=master"
+SRC_URI = "git://bitmath.org/git/mtview.git;protocol=https;branch=master"
 SRCREV = "ad437c38dc111cf3990a03abf14efe1b5d89604b"
 
 DEPENDS += "mtdev utouch-frame utouch-evemu libx11"
diff --git a/meta-oe/recipes-support/vboxguestdrivers/vboxguestdrivers_7.2.22.bb b/meta-oe/recipes-support/vboxguestdrivers/vboxguestdrivers_7.2.22.bb
index daedf17160..7c11f560eb 100644
--- a/meta-oe/recipes-support/vboxguestdrivers/vboxguestdrivers_7.2.22.bb
+++ b/meta-oe/recipes-support/vboxguestdrivers/vboxguestdrivers_7.2.22.bb
@@ -20,7 +20,7 @@ COMPATIBLE_MACHINE = "(qemux86|qemux86-64|qemuarm64)"
 
 VBOX_NAME = "VirtualBox-${PV}"
 
-SRC_URI = "http://download.virtualbox.org/virtualbox/${PV}/${VBOX_NAME}.tar.bz2 \
+SRC_URI = "https://download.virtualbox.org/virtualbox/${PV}/${VBOX_NAME}.tar.bz2 \
     file://Makefile.utils \
     file://0001-vboxvideo-let-the-build-decide-if-drm_fb_helper_alloc.patch \
 "
diff --git a/meta-oe/recipes-support/xdg-user-dirs/xdg-user-dirs_0.20.bb b/meta-oe/recipes-support/xdg-user-dirs/xdg-user-dirs_0.20.bb
index 3d122981ca..b9dad74266 100644
--- a/meta-oe/recipes-support/xdg-user-dirs/xdg-user-dirs_0.20.bb
+++ b/meta-oe/recipes-support/xdg-user-dirs/xdg-user-dirs_0.20.bb
@@ -2,7 +2,7 @@ DESCRIPTION = "xdg-user-dirs is a tool to help manage user directories like the
 LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=94d55d512a9ba36caa9b7df079bae19f"
 
-SRC_URI = "http://user-dirs.freedesktop.org/releases/${BPN}-${PV}.tar.xz"
+SRC_URI = "https://user-dirs.freedesktop.org/releases/${BPN}-${PV}.tar.xz"
 SRC_URI[sha256sum] = "b8e34286278f4fef3e1bfe9685c395ccc0eb50c14d3a2fb4953dd00fbfd3af39"
 
 inherit meson gettext pkgconfig
diff --git a/meta-oe/recipes-test/cppunit/cppunit_1.15.1.bb b/meta-oe/recipes-test/cppunit/cppunit_1.15.1.bb
index 193bfc000a..06266e556c 100644
--- a/meta-oe/recipes-test/cppunit/cppunit_1.15.1.bb
+++ b/meta-oe/recipes-test/cppunit/cppunit_1.15.1.bb
@@ -5,7 +5,7 @@ SECTION = "libs"
 LIC_FILES_CHKSUM = "file://COPYING;md5=b0e9ef921ff780eb328bdcaeebec3269"
 
 SRC_URI = " \
-    http://dev-www.libreoffice.org/src/cppunit-${PV}.tar.gz \
+    https://dev-www.libreoffice.org/src/cppunit-${PV}.tar.gz \
     file://0001-doc-Makefile.am-do-not-preserve-file-flags-when-copy.patch \
 "
 SRC_URI[sha256sum] = "89c5c6665337f56fd2db36bc3805a5619709d51fb136e51937072f63fcc717a7"
diff --git a/meta-oe/recipes-test/cxxtest/cxxtest_4.4.bb b/meta-oe/recipes-test/cxxtest/cxxtest_4.4.bb
index bd4cc62486..d928ab3201 100644
--- a/meta-oe/recipes-test/cxxtest/cxxtest_4.4.bb
+++ b/meta-oe/recipes-test/cxxtest/cxxtest_4.4.bb
@@ -4,7 +4,7 @@ SECTION = "devel"
 LICENSE = "LGPL-3.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=e6a600fd5e1d9cbde2d983680233ad02"
 
-SRC_URI = "http://downloads.sourceforge.net/project/cxxtest/cxxtest/${PV}/${BP}.tar.gz"
+SRC_URI = "https://downloads.sourceforge.net/project/cxxtest/cxxtest/${PV}/${BP}.tar.gz"
 SRC_URI[sha256sum] = "1c154fef91c65dbf1cd4519af7ade70a61d85a923b6e0c0b007dc7f4895cf7d8"
 
 UPSTREAM_CHECK_URI = "https://sourceforge.net/p/cxxtest/activity/"
diff --git a/meta-oe/recipes-test/testfloat/testfloat_3e.bb b/meta-oe/recipes-test/testfloat/testfloat_3e.bb
index 5000c7d106..7a1017f8c5 100644
--- a/meta-oe/recipes-test/testfloat/testfloat_3e.bb
+++ b/meta-oe/recipes-test/testfloat/testfloat_3e.bb
@@ -9,8 +9,8 @@ LICENSE = "BSD-3-Clause"
 LIC_FILES_CHKSUM = "file://TestFloat-${PV}/COPYING.txt;md5=d467c2d231054347e8fd885ac06e7b2b"
 
 SRC_URI = "\
-    http://www.jhauser.us/arithmetic/TestFloat-3e.zip;name=TestFloat \
-    http://www.jhauser.us/arithmetic/SoftFloat-3e.zip;name=SoftFloat \
+    https://www.jhauser.us/arithmetic/TestFloat-3e.zip;name=TestFloat \
+    https://www.jhauser.us/arithmetic/SoftFloat-3e.zip;name=SoftFloat \
     file://0001-Makefile-for-cross-compile-SoftFloat.patch \
     file://0002-Makefile-for-cross-compile-TestFloat.patch \
 "

-- 
2.43.0

