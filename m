From: Sebastian LUCAS <gomme600@gmail.com>
Subject: [PATCH wireless-next 0/7] wifi: mwifiex: host MLME fixes, WPA3
 support on SD8887
Date: Tue, 08 Dec 2026 16:41:27 +0100
Message-Id: <20261208-mwifiex-host-mlme-fixes-v1-0-ed6d16639549@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIACclGGsC/yWMwQrCMBAFf6Xs2YU0B0n9FfEQ46tdaVLJRhso/
 XejHodhZiNFFiiduo0y3qKypAb9oaMw+XQHy60xWWOPvTWO4yqjoPK0aOE4R/AoFcowfrBh8M7
 BUaufGT/R4jOtkjFDlRNqoctf6+v6QCjfO+37BxsVhL+KAAAA
X-Change-ID: 20261208-mwifiex-host-mlme-fixes-e0a92c9a88e8
To: Brian Norris <briannorris@chromium.org>, 
 Francesco Dolcini <francesco@dolcini.it>
Cc: David Lin <yu-hao.lin@nxp.com>, linux-wireless@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Sebastian LUCAS <sebastian.lucas@actia.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796744525; l=2493;
 i=gomme600@gmail.com; s=b4web; h=from:subject:message-id;
 bh=UopA4fZ4IOZRoasQ4Uli/r5/bJgMzzrqMaNMRq7nJTI=;
 b=Ap2eTa2qTlyeUcgQuvcbH99Fc5woE/AbnOAllvRHRvhMLEsiLsn+48OKTg4DM8hoM4ILEbU1/
 jytsEdw6J3QCqOM98FvrKbYCdUtW3hNeUN4C00gMTWfnujhWYVvC5Po
X-Developer-Key: i=gomme600@gmail.com; a=ed25519;
 pk=/HiazxZc9wDoTxBDZT9YkSdrk6MXUAFD28cKiEMk0Po=
X-Endpoint-Received: by B4 Relay for gomme600@gmail.com/b4web with auth_id=1801
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi,

Here are the mwifiex fixes we needed to get WPA3 (Personal and
Enterprise, STA and AP) and P2P working on an SD8887 board with host
MLME:

- Patch 1: support WPA-EAP-SHA256 (WPA3-Enterprise) in AP mode.
- Patches 2-3: fix P2P GO mgmt frame registration and pass the
  requested deauth reason code to firmware.
- Patches 4-5: fix device removal / iface work races and queuing on
  workqueues being destroyed during teardown.
- Patch 6: defer host MLME STA rx frames to the host MLME workqueue
  (avoiding 12s cmd timeouts) and report AP-initiated disconnects as
  deauth frames.
- Patch 7: enable host MLME and disable ext_scan on SD8887 (ext_scan
  can hang the firmware alongside host MLME).

Tested on a v6.6 kernel with host MLME backported (SD8887 firmware
W15.68.19.p75), and rebased / build-tested on wireless-next.

Patches 2 and 6 carry Fixes: tags; happy to send them separately to
wireless if you prefer.

Thanks,
Sebastian

Signed-off-by: Sebastian LUCAS <sebastian.lucas@actia.fr>
---
Sebastian LUCAS (7):
      wifi: mwifiex: support WPA3-Enterprise (WPA-EAP-SHA256) in AP mode
      wifi: mwifiex: fix P2P GO management frame registration with host MLME
      wifi: mwifiex: use the requested reason code when deauthenticating a station
      wifi: mwifiex: fix races between device removal and the iface work
      wifi: mwifiex: don't queue work on workqueues being destroyed
      wifi: mwifiex: fix host MLME STA disconnect handling
      wifi: mwifiex: enable host MLME and disable ext_scan on SD8887

 drivers/net/wireless/marvell/mwifiex/cfg80211.c  |  24 +++--
 drivers/net/wireless/marvell/mwifiex/cmdevt.c    |   4 +-
 drivers/net/wireless/marvell/mwifiex/init.c      |   3 +-
 drivers/net/wireless/marvell/mwifiex/main.c      | 106 ++++++++++++++++-------
 drivers/net/wireless/marvell/mwifiex/main.h      |   4 +-
 drivers/net/wireless/marvell/mwifiex/pcie.c      |  15 +++-
 drivers/net/wireless/marvell/mwifiex/scan.c      |   2 +-
 drivers/net/wireless/marvell/mwifiex/sdio.c      |  19 ++--
 drivers/net/wireless/marvell/mwifiex/sta_event.c |  15 +---
 drivers/net/wireless/marvell/mwifiex/uap_cmd.c   |  12 +--
 drivers/net/wireless/marvell/mwifiex/util.c      |  33 +++++--
 11 files changed, 159 insertions(+), 78 deletions(-)
---
base-commit: 59b2054f5e1d7f845a07df1504977a05a0c34e8a
change-id: 20261208-mwifiex-host-mlme-fixes-e0a92c9a88e8

Best regards,
--  
Sebastian LUCAS <gomme600@gmail.com>

