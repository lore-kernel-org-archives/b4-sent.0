From: Daniel Turull <daniel.turull@ericsson.com>
Date: Thu, 10 Dec 2026 09:35:04 +0000
Subject: [meta-networking][PATCH 1/2] recipes: use https for SRC_URI
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-https_meta-networking-v1-1-6c4dfb7129b9@ericsson.com>
References: <20261210-https_meta-networking-v1-0-6c4dfb7129b9@ericsson.com>
In-Reply-To: <20261210-https_meta-networking-v1-0-6c4dfb7129b9@ericsson.com>
To: openembedded-devel@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796895313; l=29875;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=ICQYkrcwkZ9tckhUY9gSXPNyHTWRcLzhxjc7ZPc/jes=;
 b=G77R0Nk3KvUEzKShhD2ZEaAgG3TLMFwxt+JjkFwTlEJyzWfVub3gO7Ka5gbRglqw57nswZS5G
 bSmN3RxROiGA+wnoE59piXr+YD8+uLMXamD7OfvZB6m5X8YUOkKQ2pe
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Neither the git:// protocol nor plain http protects the integrity or
confidentiality of a download. Use https instead, with protocol=https
for git sources.

Recipes: aoetools, arptables, bridge-utils, cifs-utils, cim-schema-docs,
cim-schema-exper, cim-schema-final, conntrack-tools, dnsmasq, ebtables,
fwknop, ifmetric, iftop, keepalived, lftp, libnetfilter-acct, memcached,
mosquitto, ndisc6, netcat-openbsd, nftables, nopoll, ntp, ptpd,
pure-ftpd, radiusclient-ng, ruli, samba, tcpdump, tcpslice, tsocks,
udpcast, yp-tools, zeroconf

Each was verified with 'bitbake -c fetch' from an empty DL_DIR.

AI-Generated: Uses Kiro
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 meta-networking/recipes-connectivity/lftp/lftp_4.9.3.bb               | 2 +-
 meta-networking/recipes-connectivity/mosquitto/mosquitto_2.1.4.bb     | 2 +-
 meta-networking/recipes-connectivity/samba/samba_4.25.2.bb            | 2 +-
 meta-networking/recipes-daemons/keepalived/keepalived_2.4.3.bb        | 2 +-
 meta-networking/recipes-daemons/ptpd/ptpd_2.3.1.bb                    | 2 +-
 meta-networking/recipes-daemons/pure-ftpd/pure-ftpd_1.0.54.bb         | 2 +-
 .../recipes-filter/conntrack-tools/conntrack-tools_1.4.9.bb           | 2 +-
 meta-networking/recipes-filter/ebtables/ebtables_2.0.11.bb            | 2 +-
 .../recipes-filter/libnetfilter/libnetfilter-acct_1.0.3.bb            | 2 +-
 meta-networking/recipes-filter/nftables/nftables_1.1.7.bb             | 2 +-
 meta-networking/recipes-protocols/nopoll/nopoll_0.4.9.b462.bb         | 2 +-
 .../recipes-protocols/radiusclient-ng/radiusclient-ng_0.5.6.bb        | 2 +-
 meta-networking/recipes-protocols/tsocks/tsocks_1.8beta5.bb           | 2 +-
 meta-networking/recipes-protocols/zeroconf/zeroconf_0.9.bb            | 2 +-
 meta-networking/recipes-support/aoetools/aoetools_36.bb               | 2 +-
 meta-networking/recipes-support/arptables/arptables_git.bb            | 2 +-
 meta-networking/recipes-support/bridge-utils/bridge-utils_1.7.1.bb    | 2 +-
 meta-networking/recipes-support/cifs/cifs-utils_7.9.bb                | 2 +-
 meta-networking/recipes-support/cim-schema/cim-schema-docs_2.56.0.bb  | 2 +-
 meta-networking/recipes-support/cim-schema/cim-schema-exper_2.56.0.bb | 2 +-
 meta-networking/recipes-support/cim-schema/cim-schema-final_2.56.0.bb | 2 +-
 meta-networking/recipes-support/dnsmasq/dnsmasq_2.93.bb               | 2 +-
 meta-networking/recipes-support/fwknop/fwknop_2.6.11.bb               | 2 +-
 meta-networking/recipes-support/ifmetric/ifmetric_0.3.bb              | 2 +-
 meta-networking/recipes-support/iftop/iftop_1.0pre4.bb                | 2 +-
 meta-networking/recipes-support/memcached/memcached_1.6.46.bb         | 2 +-
 meta-networking/recipes-support/ndisc6/ndisc6_1.0.9.bb                | 2 +-
 meta-networking/recipes-support/netcat/netcat-openbsd_1.238.bb        | 4 ++--
 meta-networking/recipes-support/nis/yp-tools_2.14.bb                  | 2 +-
 meta-networking/recipes-support/ntp/ntp_4.2.8p18.bb                   | 2 +-
 meta-networking/recipes-support/ruli/ruli_0.36.bb                     | 2 +-
 meta-networking/recipes-support/tcpdump/tcpdump_4.99.7.bb             | 2 +-
 meta-networking/recipes-support/tcpdump/tcpslice_1.9.bb               | 2 +-
 meta-networking/recipes-support/udpcast/udpcast_20250223.bb           | 2 +-
 34 files changed, 35 insertions(+), 35 deletions(-)

diff --git a/meta-networking/recipes-connectivity/lftp/lftp_4.9.3.bb b/meta-networking/recipes-connectivity/lftp/lftp_4.9.3.bb
index e46b5c7f10..695c2f925d 100644
--- a/meta-networking/recipes-connectivity/lftp/lftp_4.9.3.bb
+++ b/meta-networking/recipes-connectivity/lftp/lftp_4.9.3.bb
@@ -6,7 +6,7 @@ SECTION = "console/network"
 LICENSE = "GPL-3.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=d32239bcb673463ab874e80d47fae504"
 
-SRC_URI = "http://lftp.yar.ru/ftp/lftp-${PV}.tar.bz2 \
+SRC_URI = "https://lftp.yar.ru/ftp/lftp-${PV}.tar.bz2 \
            file://0001-gnulib-fix-lftp-build-with-clang-lld-and-gcc16.patch \
            file://0001-allow-build-with-OpenSSL-4.x.patch \
            "
diff --git a/meta-networking/recipes-connectivity/mosquitto/mosquitto_2.1.4.bb b/meta-networking/recipes-connectivity/mosquitto/mosquitto_2.1.4.bb
index c534a2415f..8541d23f9b 100644
--- a/meta-networking/recipes-connectivity/mosquitto/mosquitto_2.1.4.bb
+++ b/meta-networking/recipes-connectivity/mosquitto/mosquitto_2.1.4.bb
@@ -14,7 +14,7 @@ LIC_FILES_CHKSUM = "file://LICENSE.txt;md5=f6d64fd27a4071b14ef656a0e8a4f4cf \
 "
 DEPENDS = "uthash cjson"
 
-SRC_URI = "http://mosquitto.org/files/source/mosquitto-${PV}.tar.gz \
+SRC_URI = "https://mosquitto.org/files/source/mosquitto-${PV}.tar.gz \
            file://mosquitto.init \
 "
 
diff --git a/meta-networking/recipes-connectivity/samba/samba_4.25.2.bb b/meta-networking/recipes-connectivity/samba/samba_4.25.2.bb
index 6ab631fa74..8a23eacfd5 100644
--- a/meta-networking/recipes-connectivity/samba/samba_4.25.2.bb
+++ b/meta-networking/recipes-connectivity/samba/samba_4.25.2.bb
@@ -6,7 +6,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=d32239bcb673463ab874e80d47fae504 \
                     file://${COREBASE}/meta/files/common-licenses/LGPL-3.0-or-later;md5=c51d3eef3be114124d11349ca0d7e117 \
                     file://${COREBASE}/meta/files/common-licenses/GPL-2.0-or-later;md5=fed54355545ffd980b814dab4a3b312c"
 
-SAMBA_MIRROR = "http://samba.org/samba/ftp"
+SAMBA_MIRROR = "https://samba.org/samba/ftp"
 MIRRORS += "\
 ${SAMBA_MIRROR}    http://mirror.internode.on.net/pub/samba \n \
 ${SAMBA_MIRROR}    http://www.mirrorservice.org/sites/ftp.samba.org \n \
diff --git a/meta-networking/recipes-daemons/keepalived/keepalived_2.4.3.bb b/meta-networking/recipes-daemons/keepalived/keepalived_2.4.3.bb
index 07ddcc392f..31cd79adea 100644
--- a/meta-networking/recipes-daemons/keepalived/keepalived_2.4.3.bb
+++ b/meta-networking/recipes-daemons/keepalived/keepalived_2.4.3.bb
@@ -10,7 +10,7 @@ HOMEPAGE = "http://www.keepalived.org/"
 LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=b234ee4d69f5fce4486a80fdaf4a4263"
 
-SRC_URI = "http://www.keepalived.org/software/${BP}.tar.gz \
+SRC_URI = "https://www.keepalived.org/software/${BP}.tar.gz \
            file://0001-configure.ac-Do-not-emit-compiler-flags-into-object-.patch \
            "
 SRC_URI[sha256sum] = "a0faef8e401c143487b131b526df7541c1e33d9b8814642fa9dfe8bb250a9632"
diff --git a/meta-networking/recipes-daemons/ptpd/ptpd_2.3.1.bb b/meta-networking/recipes-daemons/ptpd/ptpd_2.3.1.bb
index ed57ea8962..56e2f3f31e 100644
--- a/meta-networking/recipes-daemons/ptpd/ptpd_2.3.1.bb
+++ b/meta-networking/recipes-daemons/ptpd/ptpd_2.3.1.bb
@@ -21,7 +21,7 @@ def get_sub(d):
     except:
         return parts[0]
 
-SRC_URI = "http://downloads.sourceforge.net/project/ptpd/ptpd/${@get_sub(d)}/ptpd-${PV}.tar.gz \
+SRC_URI = "https://downloads.sourceforge.net/project/ptpd/ptpd/${@get_sub(d)}/ptpd-${PV}.tar.gz \
            file://ptpd-use-pkgconfig.patch \
            file://Fixed-100-CPU-using-issue-by-adding-minimum-POSIX-ti.patch \
            file://0001-ptpd-Solve-memory-leak-for-function-NTPDCrequest.patch \
diff --git a/meta-networking/recipes-daemons/pure-ftpd/pure-ftpd_1.0.54.bb b/meta-networking/recipes-daemons/pure-ftpd/pure-ftpd_1.0.54.bb
index 222a0bb731..b0c568f703 100644
--- a/meta-networking/recipes-daemons/pure-ftpd/pure-ftpd_1.0.54.bb
+++ b/meta-networking/recipes-daemons/pure-ftpd/pure-ftpd_1.0.54.bb
@@ -7,7 +7,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=384872cb5bfd3a52956dc3743ed9fd48"
 
 DEPENDS = "libcap virtual/crypt"
 
-SRC_URI = "http://download.pureftpd.org/pub/pure-ftpd/releases/pure-ftpd-${PV}.tar.gz \
+SRC_URI = "https://download.pureftpd.org/pub/pure-ftpd/releases/pure-ftpd-${PV}.tar.gz \
            file://0001-Remove-hardcoded-usr-local-includes-from-configure.a.patch \
            file://nostrip.patch \
 "
diff --git a/meta-networking/recipes-filter/conntrack-tools/conntrack-tools_1.4.9.bb b/meta-networking/recipes-filter/conntrack-tools/conntrack-tools_1.4.9.bb
index 0c8e2bb69a..b3960b455c 100644
--- a/meta-networking/recipes-filter/conntrack-tools/conntrack-tools_1.4.9.bb
+++ b/meta-networking/recipes-filter/conntrack-tools/conntrack-tools_1.4.9.bb
@@ -8,7 +8,7 @@ DEPENDS = "libnfnetlink libnetfilter-conntrack libnetfilter-cttimeout \
 
 EXTRA_OECONF += "LIBS=-ltirpc CPPFLAGS=-I${STAGING_INCDIR}/tirpc"
 
-SRC_URI = "http://www.netfilter.org/projects/conntrack-tools/files/conntrack-tools-${PV}.tar.xz \
+SRC_URI = "https://www.netfilter.org/projects/conntrack-tools/files/conntrack-tools-${PV}.tar.xz \
     file://conntrack-failover \
     file://init \
     file://conntrackd.service \
diff --git a/meta-networking/recipes-filter/ebtables/ebtables_2.0.11.bb b/meta-networking/recipes-filter/ebtables/ebtables_2.0.11.bb
index 5e9f9ce070..c1d1710896 100644
--- a/meta-networking/recipes-filter/ebtables/ebtables_2.0.11.bb
+++ b/meta-networking/recipes-filter/ebtables/ebtables_2.0.11.bb
@@ -9,7 +9,7 @@ SECTION = "net"
 RRECOMMENDS:${PN} += "kernel-module-ebtables \
     "
 
-SRC_URI = "http://ftp.netfilter.org/pub/ebtables/ebtables-${PV}.tar.gz \
+SRC_URI = "https://ftp.netfilter.org/pub/ebtables/ebtables-${PV}.tar.gz \
            file://0001-Makefile.am-do-not-install-etc-ethertypes.patch \
            file://ebtables-legacy-save \
            file://ebtables.common \
diff --git a/meta-networking/recipes-filter/libnetfilter/libnetfilter-acct_1.0.3.bb b/meta-networking/recipes-filter/libnetfilter/libnetfilter-acct_1.0.3.bb
index 880d962eb3..a72960650c 100644
--- a/meta-networking/recipes-filter/libnetfilter/libnetfilter-acct_1.0.3.bb
+++ b/meta-networking/recipes-filter/libnetfilter/libnetfilter-acct_1.0.3.bb
@@ -6,7 +6,7 @@ LICENSE = "LGPL-2.1-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=4fbd65380cdd255951079008b364516c"
 DEPENDS = "libnfnetlink libmnl"
 
-SRC_URI = "http://ftp.netfilter.org/pub/libnetfilter_acct/libnetfilter_acct-1.0.3.tar.bz2 \
+SRC_URI = "https://ftp.netfilter.org/pub/libnetfilter_acct/libnetfilter_acct-1.0.3.tar.bz2 \
            file://0001-libnetfilter-acct-Declare-the-define-visivility-attribute-together.patch \
 "
 SRC_URI[md5sum] = "814b2972b2f5c740ff87510bc109168b"
diff --git a/meta-networking/recipes-filter/nftables/nftables_1.1.7.bb b/meta-networking/recipes-filter/nftables/nftables_1.1.7.bb
index d0ce19b742..0e752ea262 100644
--- a/meta-networking/recipes-filter/nftables/nftables_1.1.7.bb
+++ b/meta-networking/recipes-filter/nftables/nftables_1.1.7.bb
@@ -11,7 +11,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=81ec33bb3e47b460fc993ac768c74b62"
 DEPENDS = "libmnl libnftnl bison-native \
            ${@bb.utils.contains('PACKAGECONFIG', 'mini-gmp', '', 'gmp', d)}"
 
-SRC_URI = "http://www.netfilter.org/projects/nftables/files/${BP}.tar.xz \
+SRC_URI = "https://www.netfilter.org/projects/nftables/files/${BP}.tar.xz \
            file://run-ptest \
           "
 SRC_URI[sha256sum] = "a6fbf060d8d4fff001517a2b94f356bb4366bfbf0ba366366f9d27cc38caa58f"
diff --git a/meta-networking/recipes-protocols/nopoll/nopoll_0.4.9.b462.bb b/meta-networking/recipes-protocols/nopoll/nopoll_0.4.9.b462.bb
index c1a80bff95..9eda8aa7e4 100644
--- a/meta-networking/recipes-protocols/nopoll/nopoll_0.4.9.b462.bb
+++ b/meta-networking/recipes-protocols/nopoll/nopoll_0.4.9.b462.bb
@@ -11,7 +11,7 @@ LICENSE = "LGPL-2.1-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=f0504124678c1b3158146e0630229298 \
                    "
 DEPENDS = "openssl"
-SRC_URI = "http://www.aspl.es/nopoll/downloads/nopoll-${PV}.tar.gz \
+SRC_URI = "https://www.aspl.es/nopoll/downloads/nopoll-${PV}.tar.gz \
           "
 SRC_URI[sha256sum] = "80bfa3e0228e88e290dd23eb94d9bb1f4d726fb117c11cfb048cbdd1d71d379a"
 
diff --git a/meta-networking/recipes-protocols/radiusclient-ng/radiusclient-ng_0.5.6.bb b/meta-networking/recipes-protocols/radiusclient-ng/radiusclient-ng_0.5.6.bb
index 8f6a85b57e..78a96ce963 100644
--- a/meta-networking/recipes-protocols/radiusclient-ng/radiusclient-ng_0.5.6.bb
+++ b/meta-networking/recipes-protocols/radiusclient-ng/radiusclient-ng_0.5.6.bb
@@ -5,7 +5,7 @@ protocol (RFCs 2128 and 2139)."
 HOMEPAGE = "http://sourceforge.net/projects/radiusclient-ng.berlios/"
 SECTION = "net"
 
-SRC_URI = "http://archive.ubuntu.com/ubuntu/pool/universe/r/${BPN}/${BPN}_${PV}.orig.tar.gz \
+SRC_URI = "https://archive.ubuntu.com/ubuntu/pool/universe/r/${BPN}/${BPN}_${PV}.orig.tar.gz \
    file://Modify-configure.in-and-etc-Makefile.am.patch \
    file://config-site.radiusclient-ng-${PV}"
 
diff --git a/meta-networking/recipes-protocols/tsocks/tsocks_1.8beta5.bb b/meta-networking/recipes-protocols/tsocks/tsocks_1.8beta5.bb
index f8b0632a07..06b058b755 100644
--- a/meta-networking/recipes-protocols/tsocks/tsocks_1.8beta5.bb
+++ b/meta-networking/recipes-protocols/tsocks/tsocks_1.8beta5.bb
@@ -9,7 +9,7 @@ SECTION = "net"
 LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=18810669f13b87348459e611d31ab760"
 
-SRC_URI = "http://downloads.sourceforge.net/tsocks/tsocks-${PV}.tar.gz \
+SRC_URI = "https://downloads.sourceforge.net/tsocks/tsocks-${PV}.tar.gz \
            file://makefile-add-ldflags.patch \
           "
 
diff --git a/meta-networking/recipes-protocols/zeroconf/zeroconf_0.9.bb b/meta-networking/recipes-protocols/zeroconf/zeroconf_0.9.bb
index a9c19cb38f..db45c68508 100644
--- a/meta-networking/recipes-protocols/zeroconf/zeroconf_0.9.bb
+++ b/meta-networking/recipes-protocols/zeroconf/zeroconf_0.9.bb
@@ -14,7 +14,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=4325afd396febcb659c36b49533135d4 \
 SECTION = "net"
 
 
-SRC_URI = "http://www.progsoc.org/~wildfire/zeroconf/download/${BPN}-${PV}.tar.gz \
+SRC_URI = "https://www.progsoc.org/~wildfire/zeroconf/download/${BPN}-${PV}.tar.gz \
            file://compilefix.patch \
            file://makefile-add-ldflags.patch \
            file://zeroconf-default \
diff --git a/meta-networking/recipes-support/aoetools/aoetools_36.bb b/meta-networking/recipes-support/aoetools/aoetools_36.bb
index 9c9e5ca7ad..d404473a87 100644
--- a/meta-networking/recipes-support/aoetools/aoetools_36.bb
+++ b/meta-networking/recipes-support/aoetools/aoetools_36.bb
@@ -10,7 +10,7 @@ LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=94d55d512a9ba36caa9b7df079bae19f"
 RRECOMMENDS:${PN} = "kernel-module-aoe"
 
-SRC_URI = "http://sourceforge.net/projects/${BPN}/files/${BPN}/${BPN}-${PV}.tar.gz \
+SRC_URI = "https://sourceforge.net/projects/${BPN}/files/${BPN}/${BPN}-${PV}.tar.gz \
            file://aoe-stat-no-bashism.patch \
            file://makefile-add-ldflags.patch \
            file://reproducible-build.patch \
diff --git a/meta-networking/recipes-support/arptables/arptables_git.bb b/meta-networking/recipes-support/arptables/arptables_git.bb
index 201e9e16b4..a45389e4fb 100644
--- a/meta-networking/recipes-support/arptables/arptables_git.bb
+++ b/meta-networking/recipes-support/arptables/arptables_git.bb
@@ -6,7 +6,7 @@ SRCREV = "efae8949e31f8b2eb6290f377a28384cecaf105a"
 PV = "0.0.5+git"
 
 SRC_URI = " \
-    git://git.netfilter.org/arptables;branch=master \
+    git://git.netfilter.org/arptables;protocol=https;branch=master \
     file://0001-Use-ARPCFLAGS-for-package-specific-compiler-flags.patch \
     file://arptables-arpt-get-target-fix.patch \
     file://arptables.service \
diff --git a/meta-networking/recipes-support/bridge-utils/bridge-utils_1.7.1.bb b/meta-networking/recipes-support/bridge-utils/bridge-utils_1.7.1.bb
index ddb243105a..5d4ee03156 100644
--- a/meta-networking/recipes-support/bridge-utils/bridge-utils_1.7.1.bb
+++ b/meta-networking/recipes-support/bridge-utils/bridge-utils_1.7.1.bb
@@ -8,7 +8,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=f9d20a453221a1b7e32ae84694da2c37"
 SRCREV = "75d949b9fae9718201422f0bd3d1103e67dd597c"
 
 SRC_URI = "\
-    git://git.kernel.org/pub/scm/network/bridge/bridge-utils.git;branch=main \
+    git://git.kernel.org/pub/scm/network/bridge/bridge-utils.git;protocol=https;branch=main \
     file://0001-include-missing-kernel-header.patch \
     file://0002-build-don-t-ignore-CFLAGS-from-environment.patch \
     file://0003-libbridge-Modifying-the-AR-to-cross-toolchain.patch \
diff --git a/meta-networking/recipes-support/cifs/cifs-utils_7.9.bb b/meta-networking/recipes-support/cifs/cifs-utils_7.9.bb
index 6c6edf9f68..b122ece2ee 100644
--- a/meta-networking/recipes-support/cifs/cifs-utils_7.9.bb
+++ b/meta-networking/recipes-support/cifs/cifs-utils_7.9.bb
@@ -5,7 +5,7 @@ LICENSE = "GPL-3.0-only AND LGPL-3.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=d32239bcb673463ab874e80d47fae504"
 
 SRCREV = "0f211c3b9a7ebe326abea12d306f621067b62f29"
-SRC_URI = "git://git.samba.org/cifs-utils.git;branch=master;tag=${BP}"
+SRC_URI = "git://git.samba.org/cifs-utils.git;protocol=https;branch=master;tag=${BP}"
 
 DEPENDS += "libtalloc"
 
diff --git a/meta-networking/recipes-support/cim-schema/cim-schema-docs_2.56.0.bb b/meta-networking/recipes-support/cim-schema/cim-schema-docs_2.56.0.bb
index fb1b101fc7..af0aa0c9c7 100644
--- a/meta-networking/recipes-support/cim-schema/cim-schema-docs_2.56.0.bb
+++ b/meta-networking/recipes-support/cim-schema/cim-schema-docs_2.56.0.bb
@@ -4,7 +4,7 @@ SECTION = "doc"
 
 LICENSE = "LicenseRef-DMTF"
 
-SRC_URI = "http://dmtf.org/sites/default/files/cim/cim_schema_v${@d.getVar('PV').replace('.', '')}/cim_schema_${PV}Final-Doc.zip;subdir=${BP} \
+SRC_URI = "https://dmtf.org/sites/default/files/cim/cim_schema_v${@d.getVar('PV').replace('.', '')}/cim_schema_${PV}Final-Doc.zip;subdir=${BP} \
            file://LICENSE \
           "
 SRC_URI[sha256sum] = "1ed1ffee8e131dc06914b302c7d6753abc3205bb4d2047d428f1a1a2aeee7347"
diff --git a/meta-networking/recipes-support/cim-schema/cim-schema-exper_2.56.0.bb b/meta-networking/recipes-support/cim-schema/cim-schema-exper_2.56.0.bb
index bcbc47e0eb..27f66ef144 100644
--- a/meta-networking/recipes-support/cim-schema/cim-schema-exper_2.56.0.bb
+++ b/meta-networking/recipes-support/cim-schema/cim-schema-exper_2.56.0.bb
@@ -4,7 +4,7 @@ LICENSE = "LicenseRef-DMTF"
 
 RCONFLICTS:${PN} = "cim-schema-final"
 
-SRC_URI = "http://dmtf.org/sites/default/files/cim/cim_schema_v${@d.getVar('PV').replace('.', '')}/cim_schema_${PV}Experimental-MOFs.zip;subdir=${BPN}-${PV} \
+SRC_URI = "https://dmtf.org/sites/default/files/cim/cim_schema_v${@d.getVar('PV').replace('.', '')}/cim_schema_${PV}Experimental-MOFs.zip;subdir=${BPN}-${PV} \
     file://LICENSE \
 "
 SRC_URI[sha256sum] = "7891835bd21e18fca55a3405cf778a1d020ac7aa958647a2f9ee13c71f6d4a71"
diff --git a/meta-networking/recipes-support/cim-schema/cim-schema-final_2.56.0.bb b/meta-networking/recipes-support/cim-schema/cim-schema-final_2.56.0.bb
index 9b016c4dd8..9ef18bf3a1 100644
--- a/meta-networking/recipes-support/cim-schema/cim-schema-final_2.56.0.bb
+++ b/meta-networking/recipes-support/cim-schema/cim-schema-final_2.56.0.bb
@@ -4,7 +4,7 @@ LICENSE = "LicenseRef-DMTF"
 
 RCONFLICTS:${PN} = "cim-schema-exper"
 
-SRC_URI = "http://dmtf.org/sites/default/files/cim/cim_schema_v${@d.getVar('PV').replace('.', '')}/cim_schema_${PV}Final-MOFs.zip;subdir=${BP} \
+SRC_URI = "https://dmtf.org/sites/default/files/cim/cim_schema_v${@d.getVar('PV').replace('.', '')}/cim_schema_${PV}Final-MOFs.zip;subdir=${BP} \
     file://LICENSE \
 "
 SRC_URI[sha256sum] = "d9404fb8204e718da4b7e6a9216127b0f213b6caaed6d617e8f1cf3134c098ec"
diff --git a/meta-networking/recipes-support/dnsmasq/dnsmasq_2.93.bb b/meta-networking/recipes-support/dnsmasq/dnsmasq_2.93.bb
index 551b3884d6..42f789b588 100644
--- a/meta-networking/recipes-support/dnsmasq/dnsmasq_2.93.bb
+++ b/meta-networking/recipes-support/dnsmasq/dnsmasq_2.93.bb
@@ -10,7 +10,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=b234ee4d69f5fce4486a80fdaf4a4263 \
 DEPENDS += "gettext-native"
 
 #at least versions 2.69 and prior are moved to the archive folder on the server
-SRC_URI = "http://www.thekelleys.org.uk/dnsmasq/${@['archive/', ''][float(d.getVar('PV').split('.')[1]) > 69]}dnsmasq-${PV}.tar.gz \
+SRC_URI = "https://www.thekelleys.org.uk/dnsmasq/${@['archive/', ''][float(d.getVar('PV').split('.')[1]) > 69]}dnsmasq-${PV}.tar.gz \
            file://init \
            file://dnsmasq-resolvconf.service \
            file://dnsmasq-noresolvconf.service \
diff --git a/meta-networking/recipes-support/fwknop/fwknop_2.6.11.bb b/meta-networking/recipes-support/fwknop/fwknop_2.6.11.bb
index 7cc044d996..592d6ea5b0 100644
--- a/meta-networking/recipes-support/fwknop/fwknop_2.6.11.bb
+++ b/meta-networking/recipes-support/fwknop/fwknop_2.6.11.bb
@@ -5,7 +5,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=59530bdf33659b29e73d4adb9f9f6552"
 
 inherit autotools-brokensep pkgconfig
 
-SRC_URI = "http://www.cipherdyne.org/${BPN}/download/${BPN}-${PV}.tar.bz2 \
+SRC_URI = "https://www.cipherdyne.org/${BPN}/download/${BPN}-${PV}.tar.bz2 \
            file://0001-Use-pkg-config-to-find-gpgme.patch \
           "
 SRC_URI[sha256sum] = "a4ec7c22dd90dd684f9f7b96d3a901c4131ec8c7a3b9db26d0428513f6774c64"
diff --git a/meta-networking/recipes-support/ifmetric/ifmetric_0.3.bb b/meta-networking/recipes-support/ifmetric/ifmetric_0.3.bb
index 1e57a48970..6ea738581b 100644
--- a/meta-networking/recipes-support/ifmetric/ifmetric_0.3.bb
+++ b/meta-networking/recipes-support/ifmetric/ifmetric_0.3.bb
@@ -3,7 +3,7 @@ DESCRIPTION = "Set routing metrics for a network interface"
 LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://LICENSE;md5=94d55d512a9ba36caa9b7df079bae19f"
 
-SRC_URI = "http://0pointer.de/lennart/projects/ifmetric/ifmetric-${PV}.tar.gz \
+SRC_URI = "https://0pointer.de/lennart/projects/ifmetric/ifmetric-${PV}.tar.gz \
 	   file://ifmetric.8_typo.patch \
 	   file://ifmetric.c_netlink-invalid-arg.patch \
 	   file://ifmetric.c_typo.patch \
diff --git a/meta-networking/recipes-support/iftop/iftop_1.0pre4.bb b/meta-networking/recipes-support/iftop/iftop_1.0pre4.bb
index 4d9fea58e0..4cf45868e1 100644
--- a/meta-networking/recipes-support/iftop/iftop_1.0pre4.bb
+++ b/meta-networking/recipes-support/iftop/iftop_1.0pre4.bb
@@ -6,7 +6,7 @@ DEPENDS = "libpcap ncurses"
 LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=76498170798db0f4f0fb685a225f702f"
 
-SRC_URI = "http://www.ex-parrot.com/pdw/iftop/download/iftop-${PV}.tar.gz \
+SRC_URI = "https://www.ex-parrot.com/pdw/iftop/download/iftop-${PV}.tar.gz \
            file://iftop-1.0-gcc10.patch \
            file://0001-cfgfile-fix-build-with-gcc-15.patch \
           "
diff --git a/meta-networking/recipes-support/memcached/memcached_1.6.46.bb b/meta-networking/recipes-support/memcached/memcached_1.6.46.bb
index d213185db4..292865e0b9 100644
--- a/meta-networking/recipes-support/memcached/memcached_1.6.46.bb
+++ b/meta-networking/recipes-support/memcached/memcached_1.6.46.bb
@@ -19,7 +19,7 @@ RDEPENDS:${PN} += "perl perl-module-posix perl-module-autoloader \
     perl-module-tie-hash bash \
     "
 
-SRC_URI = "http://www.memcached.org/files/${BP}.tar.gz"
+SRC_URI = "https://www.memcached.org/files/${BP}.tar.gz"
 SRC_URI[sha256sum] = "a2a91689bfef6b773d7c7d4ddeaf9ceaf6b765e496fe62126db04c5251d0c33e"
 
 CVE_STATUS[CVE-2022-26635] = "disputed: this is a problem of applications using php-memcached inproperly"
diff --git a/meta-networking/recipes-support/ndisc6/ndisc6_1.0.9.bb b/meta-networking/recipes-support/ndisc6/ndisc6_1.0.9.bb
index 3d83b242e9..9daedc7754 100644
--- a/meta-networking/recipes-support/ndisc6/ndisc6_1.0.9.bb
+++ b/meta-networking/recipes-support/ndisc6/ndisc6_1.0.9.bb
@@ -6,7 +6,7 @@ LICENSE = "GPL-2.0-only"
 LIC_FILES_CHKSUM = "file://COPYING;md5=751419260aa954499f7abaabaa882bbe"
 
 SRCREV = "329ed9780676ad47903bcfdf1c32b2a53574ebeb"
-SRC_URI = "git://git.remlab.net/git/ndisc6.git;protocol=http;branch=master \
+SRC_URI = "git://git.remlab.net/git/ndisc6.git;protocol=https;branch=master \
            file://0001-autogen-Do-not-symlink-gettext.h-from-build-host.patch \
            file://0001-Remove-use-of-variables-indicating-buildtime-informa.patch \
            "
diff --git a/meta-networking/recipes-support/netcat/netcat-openbsd_1.238.bb b/meta-networking/recipes-support/netcat/netcat-openbsd_1.238.bb
index e7272dc0a9..bcb75408e0 100644
--- a/meta-networking/recipes-support/netcat/netcat-openbsd_1.238.bb
+++ b/meta-networking/recipes-support/netcat/netcat-openbsd_1.238.bb
@@ -7,8 +7,8 @@ LIC_FILES_CHKSUM = "file://debian/copyright;md5=258066eab695382a48c91d09e865d7c3
 DEPENDS += "glib-2.0 libbsd"
 do_patch[depends] = "quilt-native:do_populate_sysroot"
 
-SRC_URI = "http://snapshot.debian.org/archive/debian/20260519T203124Z/pool/main/n/netcat-openbsd/netcat-openbsd_${PV}.orig.tar.gz;name=netcat \
-           http://snapshot.debian.org/archive/debian/20260519T203124Z/pool/main/n/netcat-openbsd/netcat-openbsd_${PV}-1.debian.tar.xz;name=netcat-patch;subdir=${BP} \
+SRC_URI = "https://snapshot.debian.org/archive/debian/20260519T203124Z/pool/main/n/netcat-openbsd/netcat-openbsd_${PV}.orig.tar.gz;name=netcat \
+           https://snapshot.debian.org/archive/debian/20260519T203124Z/pool/main/n/netcat-openbsd/netcat-openbsd_${PV}-1.debian.tar.xz;name=netcat-patch;subdir=${BP} \
            file://0001-bundle-own-base64-encode-decode-functions.patch \
            file://0002-netcat-define-IPTOS_DSCP_VA-for-musl.patch \
            "
diff --git a/meta-networking/recipes-support/nis/yp-tools_2.14.bb b/meta-networking/recipes-support/nis/yp-tools_2.14.bb
index 0e147826f0..b3a443a4b3 100644
--- a/meta-networking/recipes-support/nis/yp-tools_2.14.bb
+++ b/meta-networking/recipes-support/nis/yp-tools_2.14.bb
@@ -13,7 +13,7 @@ and ypdomainname. \
 This is the final IPv4-only version of yp-tools. \
 "
 
-SRC_URI = "http://www.linux-nis.org/download/yp-tools/${BP}.tar.bz2 \
+SRC_URI = "https://www.linux-nis.org/download/yp-tools/${BP}.tar.bz2 \
            file://domainname.service \
 "
 SRC_URI[md5sum] = "ba1f121c17e3ad65368be173b977cd13"
diff --git a/meta-networking/recipes-support/ntp/ntp_4.2.8p18.bb b/meta-networking/recipes-support/ntp/ntp_4.2.8p18.bb
index 6fd5e528bf..b152712cf4 100644
--- a/meta-networking/recipes-support/ntp/ntp_4.2.8p18.bb
+++ b/meta-networking/recipes-support/ntp/ntp_4.2.8p18.bb
@@ -10,7 +10,7 @@ LIC_FILES_CHKSUM = "file://COPYRIGHT;md5=2311915f6d5142b06395231b0ffeaf29"
 
 DEPENDS = "libevent"
 
-SRC_URI = "http://www.eecis.udel.edu/~ntp/ntp_spool/ntp4/ntp-4.2/ntp-${PV}.tar.gz \
+SRC_URI = "https://www.eecis.udel.edu/~ntp/ntp_spool/ntp4/ntp-4.2/ntp-${PV}.tar.gz \
            file://ntp-4.2.4_p6-nano.patch \
            file://reproducibility-fixed-path-to-posix-shell.patch \
            file://0001-libntp-Do-not-use-PTHREAD_STACK_MIN-on-glibc.patch \
diff --git a/meta-networking/recipes-support/ruli/ruli_0.36.bb b/meta-networking/recipes-support/ruli/ruli_0.36.bb
index 972184ae2c..76e5e7e742 100644
--- a/meta-networking/recipes-support/ruli/ruli_0.36.bb
+++ b/meta-networking/recipes-support/ruli/ruli_0.36.bb
@@ -7,7 +7,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=0636e73ff0215e8d672dc4c32c317bb3"
 
 DEPENDS = "liboop"
 
-SRC_URI = "http://download.savannah.gnu.org/releases/ruli/ruli_${PV}.orig.tar.gz \
+SRC_URI = "https://download.savannah.gnu.org/releases/ruli/ruli_${PV}.orig.tar.gz \
            file://0001-Fix-build-with-format-string-checks.patch \
            file://0001-src-ruli_addr.c-Add-missing-format-string.patch \
            file://0001-ruli_srv-Mark-prev_addr_list_size-as-unused.patch \
diff --git a/meta-networking/recipes-support/tcpdump/tcpdump_4.99.7.bb b/meta-networking/recipes-support/tcpdump/tcpdump_4.99.7.bb
index 9199d184d2..33ddced6e8 100644
--- a/meta-networking/recipes-support/tcpdump/tcpdump_4.99.7.bb
+++ b/meta-networking/recipes-support/tcpdump/tcpdump_4.99.7.bb
@@ -21,7 +21,7 @@ RDEPENDS:${PN}-ptest += " make perl \
 "
 
 SRC_URI = " \
-    http://www.tcpdump.org/release/${BP}.tar.xz \
+    https://www.tcpdump.org/release/${BP}.tar.xz \
     file://add-ptest.patch \
     file://run-ptest \
 "
diff --git a/meta-networking/recipes-support/tcpdump/tcpslice_1.9.bb b/meta-networking/recipes-support/tcpdump/tcpslice_1.9.bb
index 7017dfa51c..0144b69d4a 100644
--- a/meta-networking/recipes-support/tcpdump/tcpslice_1.9.bb
+++ b/meta-networking/recipes-support/tcpdump/tcpslice_1.9.bb
@@ -6,7 +6,7 @@ SECTION = "net"
 LICENSE = "BSD-4-Clause-Shortened"
 LIC_FILES_CHKSUM = "file://tcpslice.c;endline=8;md5=581f80110b7551334693070de9a1f9a8"
 
-SRC_URI = "http://www.tcpdump.org/release/${BP}.tar.gz \
+SRC_URI = "https://www.tcpdump.org/release/${BP}.tar.gz \
            "
 SRC_URI[sha256sum] = "3d8c9964ecd3cf98310584f67de5530eb449e7a6bf4613599170ee102bbdd29f"
 
diff --git a/meta-networking/recipes-support/udpcast/udpcast_20250223.bb b/meta-networking/recipes-support/udpcast/udpcast_20250223.bb
index 90fcce52fe..be66be7aa5 100644
--- a/meta-networking/recipes-support/udpcast/udpcast_20250223.bb
+++ b/meta-networking/recipes-support/udpcast/udpcast_20250223.bb
@@ -10,7 +10,7 @@ SECTION = "console/network"
 LICENSE = "BSD-2-Clause AND GPL-2.0-or-later"
 LIC_FILES_CHKSUM = "file://COPYING;md5=e3cf524a29c8476be354bb329d36ff80"
 
-SRC_URI = "http://www.udpcast.linux.lu/download/${BP}.tar.gz \
+SRC_URI = "https://www.udpcast.linux.lu/download/${BP}.tar.gz \
            file://0001-include-stddef.h-for-ptrdiff_t.patch \
            "
 SRC_URI[sha256sum] = "cefd7554c877e1bc76987d2b96b23f7699a2e5340c254454f61b6e0dae370aa7"

-- 
2.51.0

