From: Suyuan Wang <shyckless@gmail.com>
Subject: [PATCH wpan v3 0/2] mac802154: Keep starting and stopping the
 device balanced
Date: Thu, 17 Dec 2026 18:34:22 +0000
Message-Id: <20261217-wpan-v3-0-dd4004475a78@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAC8rJGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyjHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0Nz3fKCxDxdS+OkFAND01RzY3MDJaDSgqLUtMwKsDHRSiAVSrEQ0eL
 SpKzU5BKQCUq1tQAANJo/bgAAAA==
X-Change-ID: 20261217-wpan-93bd015e7370
To: miquel.raynal@bootlin.com, alex.aring@gmail.com
Cc: davem@davemloft.net, linux-wpan@vger.kernel.org, 
 michael.hennerich@analog.com, linux-kernel@vger.kernel.org, 
 pabeni@redhat.com, horms@kernel.org, kuba@kernel.org, edumazet@kernel.org, 
 netdev@vger.kernel.org, andrew+netdev@lunn.ch
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797532463; l=2060;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=Ncy9JLx1wLMXzrXGqXV8apXIT7w8vYxhO39lfbltc4k=;
 b=C+HQtn9rSouhbX1LR6nD8mMx1t1b/SD+dbstGgkWlkHHM1ZoLi744NQVi4jmFzqoDmj8jnyVl
 tAFj2So0FQHAbp0OBsTb740zjDjgv2W6OKgp69fUrpf6AGcXl9LdapX
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Several drivers enable their interrupt in start() and disable it in
stop(). mac802154 does not always call the two in pairs, and then the
interrupt stays disabled or is enabled twice:

 - a scan that runs to its end stops the device twice (patch 1);
 - a failed start() is not undone when the interface is opened
   (patch 2).

Tested in QEMU with mac802154_hwsim. For the test I changed hwsim to
count enables and disables as a driver with an interrupt would, and to
fail start() on request. Without the series, the count is wrong after
a full scan and after a failed open. With the series, it is right in
both cases, and lockdep and KASAN report nothing. The changes to
at86rf230, adf7242 and mcr20a are only compile tested, because I don't
have the hardware.

Aborting a scan while the scan worker restarts the device can still
leave the count wrong. v2 tried to fix that by holding the RTNL in the
worker, but that is not the right approach, so it is dropped here.

Changes in v3:
- Drop patch 3 (Miquel).
- Add Miquel's Reviewed-by to patches 1 and 2.
- Rebase on next-20261211.
- Link to v2: https://lore.kernel.org/linux-wpan/20261214-wpan-v2-0-c4688fefa57a@gmail.com/

Changes in v2:
- Fix the repeated stop() in the core instead of adding a check to each
  driver.
- Keep the cleanup after a failed start() in the drivers, do the same
  for at86rf230, and tell the core that the device is not started.
- Add patch 3 for the race between the scan worker and an abort.
- Link to v1: https://lore.kernel.org/linux-wpan/20261212-ieee802154-start-v1-0-ef74692a0b69@gmail.com/

---
Suyuan Wang (2):
      mac802154: Do not stop a device that is already stopped
      mac802154: Fix the cleanup after a failed start

 drivers/net/ieee802154/adf7242.c   | 10 +++++++++-
 drivers/net/ieee802154/at86rf230.c |  7 ++++++-
 drivers/net/ieee802154/mcr20a.c    |  8 ++++++--
 include/net/mac802154.h            |  2 ++
 net/mac802154/driver-ops.h         |  8 ++++++++
 5 files changed, 31 insertions(+), 4 deletions(-)

