From: Dawid Czaja <czaja52@gmail.com>
Subject: [PATCH net v3 0/2] net: phy: air_en8811h: fix CKO gating
Date: Thu, 24 Dec 2026 02:58:16 +0100
Message-Id: <20261224-en8811h-cko-v3-0-59f82241dd1b@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/22NSw6CMBRFt0I6tqY/oThyH8YB/UFVWtNioyHs3
 VInmJg3ujf3nDeDqIPVERyrGQSdbLTe5UB3FZBD53oNrcoZEERqTFANteMc4wHKm4dSNuZAFBa
 GUpCJR9DGvortDJyewOVbxqe4ajmtnnU22Dj58C4/Ey7jv/qEYT5BZaM4k6gVp37s7H0v/VjMi
 WxY3P6yJLPIMKrahimm+JZdluUDbPx92vkAAAA=
X-Change-ID: 20261206-en8811h-cko-cc7f52d1bf33
To: Andrew Lunn <andrew@lunn.ch>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, Lucien Jheng <lucienzx159@gmail.com>, 
 =?utf-8?q?Bj=C3=B8rn_Mork?= <bjorn@mork.no>, 
 Lucien Jheng <lucienx123@gmail.com>, Dawid Czaja <czaja52@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798077508; l=2572;
 i=czaja52@gmail.com; s=20261206; h=from:subject:message-id;
 bh=RIjtXKt/2jpq8OQYVGW6DNem46n02XXHVjdQraaidwo=;
 b=+rVLKf1qmWoKwNnJkbVpFfVa9bm3AHS0mkKDTBrgi2+WO9F/j9sw7xsobP8NLh0a3jKSCaOh5
 V88Nrib2MXfCE5YRBwzfneYdoB9FiDSNRPb/DYjBPTa/dF6MeOfm2SE
X-Developer-Key: i=czaja52@gmail.com; a=ed25519;
 pk=qSPf+kCeNzGA4u2826SQnm52MisXwixIIYOVeW2J54w=
X-Endpoint-Received: by B4 Relay for czaja52@gmail.com/20261206 with auth_id=1763
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CKO clock provider of the EN8811H and the AN8811HB has two
problems. Its gate ops reach the MDIO bus mutex but are called with
enable_lock held, and the clk_save_context()/clk_restore_context()
calls in the PHY resume and suspend paths gate CKO on the first PHY
attach. Patch 1 moves the gate to .prepare and .unprepare. Patch 2
keeps the CKO state per PHY across the MCU restart instead of saving
and restoring every clock in the system.

I reviewed the AI-assisted analysis and changes and ran the tests
below on my unit.

Tested with this series backported to an OpenWrt 6.18 kernel on a
Zyxel EE3301-00 (Airoha AN7581, two EN8811H): CKO of both PHYs
reads as enabled when the clock is registered, after the ports are
attached and after two link down/up cycles of each port.
On this tree the series is compile-tested (arm64, W=1, with and
without COMMON_CLK). AN8811HB is compile-tested only.

---
Changes in v3:
- New patch 1: move the CKO gate from .enable/.disable/.is_enabled to
  .prepare/.unprepare/.is_prepared. The ops take the MDIO bus mutex
  and must not run under enable_lock (Sashiko review of v2).
- Patch 2: serialise the ops and the check in .config_init() with a
  per-PHY mutex, so a concurrent clk_prepare() is not lost (Sashiko).
- Patch 2: return errors from reading CKO when the clock is registered
  and from gating it in .config_init() (Sashiko).
- Patch 2: fix the comment and the changelog. The initial state is
  read after the firmware load, not left by the bootloader (Sashiko,
  OpenWrt AI review).
- Link to v2: https://patch.msgid.link/20261219-en8811h-cko-v2-1-0f43d974d4d8@gmail.com

Changes in v2:
- Drop the system-wide clk_save_context()/clk_restore_context() calls
  and the save_context/restore_context ops. Track the CKO state in the
  .enable/.disable ops and gate CKO again in .config_init() after the
  MCU restart, so the state cannot go stale (Sashiko review).
- New subject, since the patch now changes more than the first attach.
- Link to v1: https://patch.msgid.link/20261206-en8811h-cko-v1-1-1b3c7d84c09b@gmail.com

---
Dawid Czaja (2):
      net: phy: air_en8811h: gate CKO in .prepare and .unprepare
      net: phy: air_en8811h: keep CKO state per PHY across MCU restart

 drivers/net/phy/air_en8811h.c | 190 +++++++++++++++++++++++-------------------
 1 file changed, 106 insertions(+), 84 deletions(-)
---
base-commit: eb71efcafb3c9422025a4c79fcb55afabd859e15
change-id: 20261206-en8811h-cko-cc7f52d1bf33

Best regards,
--  
Dawid Czaja <czaja52@gmail.com>

