From: Suyuan Wang <shyckless@gmail.com>
Date: Mon, 14 Dec 2026 17:26:01 +0000
Subject: [PATCH wpan v2 1/3] mac802154: Do not stop a device that is
 already stopped
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-wpan-v2-1-c4688fefa57a@gmail.com>
References: <20261214-wpan-v2-0-c4688fefa57a@gmail.com>
In-Reply-To: <20261214-wpan-v2-0-c4688fefa57a@gmail.com>
To: alex.aring@gmail.com, miquel.raynal@bootlin.com
Cc: linux-wpan@vger.kernel.org, pabeni@redhat.com, edumazet@kernel.org, 
 andrew+netdev@lunn.ch, davem@davemloft.net, linux-kernel@vger.kernel.org, 
 michael.hennerich@analog.com, horms@kernel.org, netdev@vger.kernel.org, 
 kuba@kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797269161; l=1578;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=p4bzQ13XrkUT4fLZtapIgtSaiEiVbGlx8b+omhvZudY=;
 b=+q/LNQyQlPCQaQWa6FmdsKmHF18W4N4U7tJ6uwvrOvW9sUO+/GRx5qV71eKx+06QVl1YLcdyt
 uSMN4PzAqOVCQHcmoE855tGYWhVVbfh28g8mqj4rnij6DonvNon6j1V
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

mac802154_scan_worker() calls drv_stop() before it looks for the next
channel. When there is no channel left, it calls
mac802154_scan_cleanup_locked(), which calls drv_stop() again and then
drv_start() once. So every scan that runs to its end stops the device
twice and starts it once.

This matters for drivers whose stop() and start() must be balanced. The
at86rf230, adf7242 and mcr20a drivers call disable_irq() in stop() and
enable_irq() in start(), so their interrupt stays disabled after the
scan. fakelb calls list_del() twice on the same entry.

local->started already records whether the device is started, but
nothing reads it. Return early from drv_stop() if the device is not
started.

Found by reading the code.

Fixes: 57588c71177f ("mac802154: Handle passive scanning")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 net/mac802154/driver-ops.h | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/net/mac802154/driver-ops.h b/net/mac802154/driver-ops.h
index a7af3f0ddb3e..1f5fe1df3e10 100644
--- a/net/mac802154/driver-ops.h
+++ b/net/mac802154/driver-ops.h
@@ -216,6 +216,10 @@ static inline void drv_stop(struct ieee802154_local *local)
 {
 	might_sleep();
 
+	/* The scan code may stop a device that is already stopped */
+	if (!local->started)
+		return;
+
 	trace_802154_drv_stop(local);
 	local->ops->stop(&local->hw);
 	trace_802154_drv_return_void(local);

-- 
2.34.1

