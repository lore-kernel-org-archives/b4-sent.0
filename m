From: Suyuan Wang <shyckless@gmail.com>
Subject: [PATCH wpan v2 0/3] mac802154: Keep starting and stopping the
 device balanced
Date: Mon, 14 Dec 2026 17:26:00 +0000
Message-Id: <20261214-wpan-v2-0-c4688fefa57a@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAKgmIGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyjHQUlJIzE
 vPSU3UzU4B8JSMDIzNDI0MT3fKCxDxdY9NkyzQjw8Q0c6MUJaDSgqLUtMwKsDHRSiAVSrEQ0eL
 SpKzU5BKQCUq1tQAcaXAZbgAAAA==
X-Change-ID: 20261214-wpan-35c9f21af72d
To: alex.aring@gmail.com, miquel.raynal@bootlin.com
Cc: linux-wpan@vger.kernel.org, pabeni@redhat.com, edumazet@kernel.org, 
 andrew+netdev@lunn.ch, davem@davemloft.net, linux-kernel@vger.kernel.org, 
 michael.hennerich@analog.com, horms@kernel.org, netdev@vger.kernel.org, 
 kuba@kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797269161; l=2192;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=+QgGOG/bjvHKKs2S6MDS4KGlLCo4uEU95kqcKXy8arc=;
 b=ePPbE7gUWiwO/kO28W2fo6A3yACyqoOZQFmcndpn/NF1h/gIG6mGCUtMQfeU5RVBrHUxFJqd3
 yDOuZboCDGQAGQV6ekNGfJM21al5B9Fj/QOTSnGweaVY70z5YVcGqlB
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Several drivers enable their interrupt in start() and disable it in
stop(). mac802154 does not always call the two in pairs, and then the
interrupt stays disabled or is enabled twice:

 - a scan that runs to its end stops the device twice (patch 1);
 - a failed start() is not undone when the interface is opened
   (patch 2);
 - aborting a scan can run at the same time as the scan worker
   (patch 3).

v1 tried to handle this in adf7242 and mcr20a alone. Review showed that
the repeated stop() comes from the core, and that the check added to
mcr20a_stop() could lead to a second enable_irq() when a scan is
aborted. v2 fixes these parts in the core.

Tested in QEMU with mac802154_hwsim. For the test I changed hwsim to
count enables and disables as a driver with an interrupt would, and to
fail or delay start() and stop() on request. Without the series, the
count is wrong after a full scan, after a failed open, and after some
aborted scans. With the series, it is right in all of these cases, and
lockdep and KASAN report nothing. This covers the core changes. The
changes to at86rf230, adf7242 and mcr20a are only compile tested,
because I don't have the hardware.

Changes in v2:
- Fix the repeated stop() in the core instead of adding a check to each
  driver.
- Keep the cleanup after a failed start() in the drivers, do the same
  for at86rf230, and tell the core that the device is not started.
- Add patch 3 for the race between the scan worker and an abort.
- Link to v1: https://lore.kernel.org/linux-wpan/20261212-ieee802154-start-v1-0-ef74692a0b69@gmail.com/

---
Suyuan Wang (3):
      mac802154: Do not stop a device that is already stopped
      mac802154: Fix the cleanup after a failed start
      mac802154: Hold the RTNL while the scan worker restarts the device

 drivers/net/ieee802154/adf7242.c   | 10 +++++++++-
 drivers/net/ieee802154/at86rf230.c |  7 ++++++-
 drivers/net/ieee802154/mcr20a.c    |  8 ++++++--
 include/net/mac802154.h            |  2 ++
 net/mac802154/driver-ops.h         |  8 ++++++++
 net/mac802154/scan.c               | 19 ++++++++++++++-----
 6 files changed, 45 insertions(+), 9 deletions(-)

