From: Daniel Turull <daniel.turull@ericsson.com>
Subject: [meta-networking][PATCH 0/2] recipes: use https instead of git://
 and http:// in SRC_URI
Date: Thu, 10 Dec 2026 09:35:03 +0000
Message-Id: <20261210-https_meta-networking-v1-0-6c4dfb7129b9@ericsson.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAEdyGmsC/13MywrCMBBG4VcpszaQBKmNr1KK9PLbjmJaMuMFS
 t/dqDuX3+KclQSJIXQsVkp4sPAcM9yuoH5q4wjDQzZ560vnbTCT6iKnG7Q1Efqc05XjaMo9qiq
 Eg3XdQLldEs78+n7r5me5dxf0+pnVf3lD2/YGty88cYoAAAA=
X-Change-ID: 20261209-https_meta-networking-64e8899701bd
To: openembedded-devel@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796895313; l=3467;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=FNLFJJDxL2sWdWfMMwzWDzpGrY0Nmuh2yRoku0CknBY=;
 b=hvGyMz7bb1bn9j0FeQHFXJ0JlzxdIlEYmhGDVBQnNUWqxHGThn+Gn/mEMaSY4pUnSQkQ5DyuR
 yT8R+s7cY4GDOW/6g2TmaSAuCVe+PDV+bhrW7x6y20z6920k6imFCAM
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Neither the git:// protocol nor plain http protects the integrity or
confidentiality of a download. Fetch from https instead where the
upstream host serves it. Each recipe was verified with 'bitbake -c
fetch' from an empty DL_DIR. Recipes whose hosts do not serve https
are left unchanged.

Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
Daniel Turull (2):
      recipes: use https for SRC_URI
      openconnect: use https for SRC_URI

 meta-networking/recipes-connectivity/lftp/lftp_4.9.3.bb               | 2 +-
 meta-networking/recipes-connectivity/mosquitto/mosquitto_2.1.4.bb     | 2 +-
 meta-networking/recipes-connectivity/openconnect/openconnect_9.21.bb  | 2 +-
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
 35 files changed, 36 insertions(+), 36 deletions(-)
---
base-commit: ff09a5f0e1d490fdaee69370dff55f6c0e706175
change-id: 20261209-https_meta-networking-64e8899701bd

Best regards,
--  
Daniel Turull <daniel.turull@ericsson.com>

